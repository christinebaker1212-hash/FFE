"""Sonic Pocket Adventure (Neo Geo Pocket Color): reading the user's ROM.

Every game byte the Game Boy Color port uses comes from the user's own ROM through this module,
at build time. Formats from Valley Bell's disassembly notes (other-material/ROMOffsets.txt) and
spa.asm; nothing from the game is kept in the repository.

ROM: 2 MB, mapped at $200000 on the NGPC (pointers in the data are absolute: subtract ROM_BASE).
"""
import hashlib
import os
import struct

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
DEFAULT_ROM = os.path.join(ROOT, 'roms', 'spa.ngc')
ROM_SHA1 = '5a881d8124d902b4a98d76362ad62566a86f0aba'   # (the owner's dump, World En/Ja)
ROM_BASE = 0x200000

PAL_COLLECTION = 0x03C748                               # 1024 palettes, 3 colours of 2 bytes
LEVEL_TABLE = 0x19DE1A                                   # 0x0E bytes an entry
LEVEL_NAMES = ['1-1 Neo South Island 1', '1-2 Neo South Island 2', '2-1 Secret Plant 1',
               '2-2 Secret Plant 2', '3-1 Cosmic Casino 1', '3-2 Cosmic Casino 2',
               '4-1 Aquatic Relix 1', '4-2 Aquatic Relix 2', '5 Sky Chase', '6 Aerobase',
               '7-1 Gigantic Angel 1', '7-2 Gigantic Angel 2', '8 Last Utopia']


class Rom:
    def __init__(self, path=DEFAULT_ROM, check=True):
        self.b = open(path, 'rb').read()
        if check:
            h = hashlib.sha1(self.b).hexdigest()
            if h != ROM_SHA1:
                raise SystemExit('ROM %s: SHA-1 %s, expected %s (Sonic Pocket Adventure, World)'
                                 % (path, h, ROM_SHA1))

    # ---- raw access
    def u8(self, o): return self.b[o]
    def u16(self, o): return struct.unpack_from('<H', self.b, o)[0]
    def u32(self, o): return struct.unpack_from('<I', self.b, o)[0]
    def ptr(self, o):
        """an absolute NGPC pointer at o -> ROM offset"""
        return self.u32(o) - ROM_BASE

    # ---- palettes: 12-bit colours (bits 0-3 red, 4-7 green, 8-11 blue); colour 0 of each
    # palette line is transparent (sprites, plane 1, plane 2) and not stored
    def palette(self, pid):
        o = PAL_COLLECTION + 6 * pid
        return [self.u16(o + 2 * k) & 0xFFF for k in range(3)]

    def pal_list(self, o):
        """[(destination line 0-63, palette id)]: 0-15 sprites, 16-31 plane 1, 32-47 plane 2"""
        out = []
        while True:
            v = self.u16(o)
            if v == 0xFFFF:
                return out
            out.append((v >> 10, v & 0x3FF))
            o += 2

    # ---- tiles: 16 bytes, 8 rows of a little-endian word, 2 bits a pixel
    def tiles(self, o, n):
        return [self.tile_px(self.b[o + 16 * i:o + 16 * i + 16]) for i in range(n)]

    @staticmethod
    def tile_px(t):
        rows = []
        for y in range(8):
            w = t[2 * y] | t[2 * y + 1] << 8
            rows.append([(w >> (14 - 2 * x)) & 3 for x in range(8)])
        return rows

    def tile_data(self, o):
        """[TileData]: a count then the tiles"""
        n = self.u16(o)
        return self.tiles(o + 2, n)

    # ---- levels
    def level(self, i):
        e = LEVEL_TABLE + 14 * i
        hdr = self.ptr(e)
        lv = dict(index=i, header=hdr, post=self.u32(e + 4), start_y=self.u16(e + 8),
                  bg_pal=self.u16(e + 10), water=self.u16(e + 12))
        h = hdr
        lv.update(size_x=self.u16(h), size_y=self.u16(h + 2), rings=self.u16(h + 4),
                  coll=self.ptr(h + 6), blk2=self.ptr(h + 10), blkmap=self.ptr(h + 14),
                  pal2=self.ptr(h + 18), pal1=self.ptr(h + 22), blk1=self.ptr(h + 26),
                  tiledata=self.ptr(h + 30))
        return lv

    def level_tiles(self, lv):
        """the level's tiles (base tile 0): the count from the collision list (ends at FFFF)"""
        o = lv['coll']
        n = 0
        while self.u16(o + 2 * n) != 0xFFFF:
            n += 1
        return self.tiles(lv['tiledata'], n), n

    def level_pals(self, lv, plane):
        """the plane's 16 palette lines: plain palette ids in order (LoadLevelPal), FFFF ends"""
        o = lv['pal1'] if plane == 1 else lv['pal2']
        out = []
        while self.u16(o) != 0xFFFF and len(out) < 16:
            out.append(self.palette(self.u16(o)))
            o += 2
        return out

    def level_pal_ids(self, lv, plane):
        """the plane's palette ids, as level_pals lists their colours"""
        o = lv['pal1'] if plane == 1 else lv['pal2']
        out = []
        while self.u16(o) != 0xFFFF and len(out) < 16:
            out.append(self.u16(o))
            o += 2
        return out

    # ---- a level's palette cycles: LevelTable's init routine (LvlInit_*) sets up one or two objects that each
    # change up to two background palettes in turn (spa.asm loc_39E83D, sub_39E86D, sub_39E892): LD WA, id /
    # LD XIX, list / LD BC, id (FFFF: none) / LD XIY, list; a list: words (steps, palette id), FFFF ends
    def _cyc_list(self, o):
        out = []
        while self.u16(o) != 0xFFFF and len(out) < 16:
            out.append((self.u16(o), self.u16(o + 2)))
            o += 4
        return out

    def _cyc_pair(self, o):
        b = self.b
        if not (0 <= o < len(b) - 16 and b[o] == 0x30 and b[o + 3] == 0x44 and b[o + 8] == 0x31):
            return None
        out = [(self.u16(o + 1), self._cyc_list(self.u32(o + 4) - ROM_BASE), None)]
        if b[o + 11] == 0x45 and self.u16(o + 9) != 0xFFFF:
            out.append((self.u16(o + 9), self._cyc_list(self.u32(o + 12) - ROM_BASE), None))
        return out

    def _cyc_timer(self, o):
        """Aerobase's timer object (spa.asm loc_3E3F68: the rocket flames): a counter 1 .. period - 1, 0, each
        step; below a threshold the palette is table[counter mod 3], from it on one of two by the counter's
        bit 0; onto one palette slot ($22: plane 2's line 2). As a cycle of one-step states from step 1 on"""
        b = self.b
        if not (0 <= o < len(b) - 96 and b[o + 33:o + 35] == b'\xd8\xcf' and b[o + 43:o + 45] == b'\xd8\xcf' and
                b[o + 56] == 0x30 and b[o + 61] == 0x30 and b[o + 64] == 0x23 and b[o + 74:o + 76] == b'\xc9\x0a'):
            return None
        period, thr, odd, even = self.u16(o + 35), self.u16(o + 45), self.u16(o + 57), self.u16(o + 62)
        slot, div, tab = b[o + 65], b[o + 76], self.u32(o + 84) - ROM_BASE
        pal = lambda t: self.u16(tab + 2 * (t % div)) if t < thr else (odd if (t - thr) & 1 else even)
        return [(None, [(1, pal((j + 1) % period)) for j in range(period)], slot)]

    def pal_cycles(self, lv):
        """[(the palette id cycled, [(steps, palette id), ..], None), ..]: up to 4 (two objects of two); and
        (None, the list, the palette slot) for a cycle onto one slot ($10 + n: plane 1's line n, $20 + n: plane
        2's), whatever it holds; its first state stands from the level's start"""
        b, o, out = self.b, lv['post'] - ROM_BASE, []
        for _ in range(16):
            if b[o] == 0x0E:                        # RET
                break
            if b[o] == 0x1D:                        # CALL
                o += 4
            elif b[o] == 0x40 and b[o + 5] == 0x1D:  # LD XWA, object / CALL AddObjToGblList: a second pair?
                a = self.u32(o + 1) - ROM_BASE
                out += self._cyc_pair(a) or self._cyc_timer(a) or []
                o += 9
            else:
                out += self._cyc_pair(o) or []
                break
        return out

    def block_ids(self, lv, plane):
        o = lv['blk1'] if plane == 1 else lv['blk2']
        sx, sy = lv['size_x'], lv['size_y']
        return [[self.u16(o + 2 * (y * sx + x)) for x in range(sx)] for y in range(sy)]

    def block(self, lv, bid):
        """a 32 x 32 block: 4 x 4 tile-map words (bits 0-8 tile, 9-12 palette, 14 V flip,
        15 H flip)"""
        o = lv['blkmap'] + 32 * bid
        return [[self.u16(o + 2 * (4 * r + c)) for c in range(4)] for r in range(4)]


def rgb(c12):
    r, g, b = c12 & 15, (c12 >> 4) & 15, (c12 >> 8) & 15
    return (r * 17, g * 17, b * 17)
