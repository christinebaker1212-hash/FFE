"""Sonic Pocket Adventure -> Game Boy Color: the game's full-screen pictures (SEGA screen, title,
menus...) composed at build time from the owner's ROM.

The NGPC draws such a screen with two scroll planes (plane 1 in front of plane 2) and sprites; the
GBC has one background. A screen here is: the two planes merged cell by cell into one background
(as the levels: convert.py), static sprites (text, the copyright line) drawn into it, the cells
deduplicated (flips too) and sharing 8 BG palettes of 4 colours (convert.Level's packing); the
moving sprites (animated parts, the menu's cursor) stay sprites, cut into 8 x 16 cells with their
own OBJ palettes. The NGPC screen is 152 lines; the GBC's 144 show lines y0 .. y0 + 143.

Output of a screen (scr.s reads it): BG tiles, a 20 x 18 map and attributes, 8 BG palettes; OBJ
tiles, a frame table (per frame: cells (dy, dx, tile)), OBJ palettes.
"""
import struct
from collections import Counter

import sonic
from convert import Level, reduce4
from rom import Rom


def rgb555(c12):
    r, g, b = c12 & 15, (c12 >> 4) & 15, (c12 >> 8) & 15
    f = lambda v: v * 2 + (v >> 3)
    return f(r) | f(g) << 5 | f(b) << 10


def tmap(rom, o):
    """a tile map block: width, height (bytes 0, 1; 2 more), then the entries row by row"""
    w, h = rom.b[o], rom.b[o + 1]
    return [[rom.u16(o + 4 + 2 * (y * w + x)) for x in range(w)] for y in range(h)]


class Composer:
    """one screen: the planes' pixels (12-bit colours, None = transparent) on a 160 x 152 canvas"""

    def __init__(self, rom, backdrop=0):
        self.rom = rom
        self.tiles = {}                             # VRAM tile number -> 8x8 indices
        self.lines = {}                             # palette line (0-63) -> 3 colours
        self.p1 = [[None] * 160 for _ in range(152)]
        self.p2 = [[None] * 160 for _ in range(152)]
        self.backdrop = backdrop

    def load_tiles(self, o, base=0):
        for i, t in enumerate(self.rom.tile_data(o)):
            self.tiles[base + i] = t

    def load_pals(self, o):
        for d, pid in self.rom.pal_list(o):
            self.lines[d] = self.rom.palette(pid)

    def set_pal(self, line, pid):
        self.lines[line] = self.rom.palette(pid)

    def plane(self, n, o, cx0=0, cy0=0, dy=0):
        """tile map block o into plane n (1 / 2) from cell (cx0, cy0), dy pixels down"""
        m = tmap(self.rom, o)
        dst, base = (self.p1, 16) if n == 1 else (self.p2, 32)
        for cy, row in enumerate(m):
            for cx, e in enumerate(row):
                X, Y = (cx0 + cx) * 8, (cy0 + cy) * 8 + dy
                t = self.tiles.get(e & 0x1FF)
                if t is None or X >= 160 or Y >= 152:
                    continue
                pal = self.lines.get(base + ((e >> 9) & 15))
                for y in range(8):
                    for x in range(8):
                        sy = 7 - y if e & 0x4000 else y
                        sx = 7 - x if e & 0x8000 else x
                        v = t[sy][sx]
                        if v and pal and 0 <= Y + y < 152 and X + x < 160:
                            dst[Y + y][X + x] = pal[v - 1]

    def sprite(self, o, x, y, pid, plane=1):
        """a sprite frame (collection offset o) at (x, y) drawn into a plane, palette pid"""
        pal = self.rom.palette(pid)
        dst = self.p1 if plane == 1 else self.p2
        for t, dx, dy in sonic.sprite_list(self.rom, o):
            tp = self.rom.tile_px(self.rom.b[sonic.SPR_TILES + 16 * t:sonic.SPR_TILES + 16 * t + 16])
            for yy in range(8):
                for xx in range(8):
                    v = tp[yy][xx]
                    X, Y = x + dx + xx, y + dy + yy
                    if v and 0 <= X < 160 and 0 <= Y < 152:
                        dst[Y][X] = pal[v - 1]

    def pixel(self, x, y):
        v = self.p1[y][x]
        if v is None:
            v = self.p2[y][x]
        return self.backdrop if v is None else v

    def copy(self):
        c = Composer.__new__(Composer)
        c.__dict__.update(self.__dict__)
        c.p1 = [r[:] for r in self.p1]
        c.p2 = [r[:] for r in self.p2]
        return c

    def build(self, y0=0, variants=()):
        """the GBC background of lines y0 .. y0 + 143 (and of other canvases, variants: one tile
        set and palette set for all; a map / attributes for each)"""
        bg = _Bg()
        allkeys = []
        for cv in (self,) + tuple(variants):
            keys = []
            for cy in range(18):
                for cx in range(20):
                    px = tuple(tuple(cv.pixel(cx * 8 + x, y0 + cy * 8 + y) for x in range(8))
                               for y in range(8))
                    keys.append(px)
                    bg.uses[px] += 1
            allkeys.append(keys)
        for key in bg.uses:
            px = [list(r) for r in key]
            cnt = Counter(c for r in px for c in r)
            if len(cnt) > 4:
                px, _ = reduce4(px, cnt)
            bg.cells[key] = px
            bg.colsets[key] = frozenset(c for r in px for c in r)
        Level.pack_palettes(bg)
        # tiles, deduplicated with flips (a cell is its palette's indices)
        tiles, tid = [], {}
        maps = []
        for keys in allkeys:
            mp, at = bytearray(), bytearray()
            self._map(bg, keys, tiles, tid, mp, at)
            maps.append(bytes(mp) + bytes(at))
        tb = bytearray()
        for t in tiles:
            for row in t:
                lo = hi = 0
                for x, v in enumerate(row):
                    lo |= (v & 1) << (7 - x)
                    hi |= (v >> 1 & 1) << (7 - x)
                tb += bytes([lo, hi])
        pals = bytearray()
        for i in range(8):
            pal = bg.pals[i] if i < len(bg.pals) else [0]
            pal = (list(pal) + [pal[-1]] * 4)[:4]
            for c in pal:
                pals += struct.pack('<H', rgb555(c))
        return dict(tiles=bytes(tb), ntiles=len(tiles), maps=maps, pals=bytes(pals))

    @staticmethod
    def _map(bg, keys, tiles, tid, mp, at):
        for key in keys:
            p = bg.cell_pal[key]
            ix = tuple(tuple(r) for r in Level.gbc_index(bg, key))
            found = None
            for fl, f in ((0, ix), (0x20, tuple(r[::-1] for r in ix)), (0x40, ix[::-1]),
                          (0x60, tuple(r[::-1] for r in ix[::-1]))):
                if f in tid:
                    found = (tid[f], fl)
                    break
            if found is None:
                tid[ix] = len(tiles)
                tiles.append(ix)
                found = (tid[ix], 0)
            n, fl = found
            assert n < 512, 'a screen has more than 512 tiles'
            mp.append(n & 255 ^ 0x80)               # (tiles from $8800: 128-255 then 0-127; see scr.s)
            at.append(p | (8 if n >= 256 else 0) | fl)


class _Bg:
    """what convert.Level's palette packing reads"""

    def __init__(self):
        self.uses = Counter()
        self.cells = {}
        self.colsets = {}

    def _near(self, c, pal):
        return Level._near(self, c, pal)


def obj_frames(rom, offsets, base_tile=0):
    """sprite frames (collection offsets) cut into 8 x 16 cells: (tiles, {offset: [(dy, dx, tile)]})"""
    tb, frames = bytearray(), {}
    for o in offsets:
        cells = []
        for dy, dx, rows in sonic.sprite_cells(rom, o):
            t = base_tile + len(tb) // 16
            tb += sonic.gb_rows(rows)
            cells.append((dy, dx, t))
        frames[o] = cells
    return bytes(tb), frames


def obj_pal(rom, pid):
    c = rom.palette(pid)
    return b''.join(struct.pack('<H', rgb555(v)) for v in [c[0]] + c)


# ---- the screens of the game (ROM offsets: Valley Bell's disassembly, ArtTiles.asm / spa.asm)
SEGA_TILES, SEGA_MAP, SEGA_PAL = 0x04D648, 0x054B06, 0x7C      # SegaScr_Tiles, _ScrMap; the fade's palette
TITLE_TILES, TITLE_PALS = 0x08BD98, 0x1E369E                    # TitleScr_Tiles, TitleScr_PalLst
TITLE_MAP1, TITLE_MAP2, TITLE_COPY = 0x08F5C8, 0x08F2CC, 0x08F8C4  # TitleScr_TMap1 / 2, TMap_28F8C4
SPR_START, SPR_CONT, SPR_ROOM, SPR_PRESS = 0x9248, 0x925E, 0x9280, 0x920E   # Spr_0533 .. 0535, 0532
SPR_CURSOR = 0x2F5E                                             # Spr_0200_2F5E
TITLE_SONIC_A = [0x92A6, 0x92D4, 0x9302, 0x9330]                # Spr_0536 .. 0539 (palette $25C)
TITLE_SONIC_B = [0x935E, 0x93B8, 0x9412, 0x946C]                # Spr_053A .. 053D (palette $25B)


def all_screens(rom):
    """{name: data}: the BG of each screen (maps: its variants) and the OBJ parts"""
    out = {}
    c = Composer(rom)                       # SEGA (LoadSegaScreen: plane 2; the palette its fade reaches)
    c.load_tiles(SEGA_TILES)
    c.set_pal(32, SEGA_PAL)
    c.plane(2, SEGA_MAP)
    out['sega'] = c.build(0)
    c = Composer(rom, backdrop=rom.palette(591)[0])     # the title (SwitchToTitle; backdrop line 48)
    c.load_tiles(TITLE_TILES)
    c.load_pals(TITLE_PALS)
    c.plane(2, TITLE_MAP2)
    c.plane(1, TITLE_MAP1)
    # the variants (scr.s takes rows 0-14 from an animation one, rows 15-17 from a text one):
    # 0-3 Sonic's finger (AniScr_3E3B2A / 3E3B66: Spr_0536-0539 over Spr_053A-053D at (80, 76),
    # baked in: as sprites they would need 11 on a line); 4 the menu (START; no save: y 133,
    # word_3E36C6); 5 the copyright line (TMap_28F8C4, rows 17-18); 6 it and PRESS "A" BUTTON
    # (blinking every 10 steps, loc_3E37C0)
    var = []
    for k in range(4):
        v = c.copy()
        v.sprite(TITLE_SONIC_B[k], 80, 76, 0x25B)
        v.sprite(TITLE_SONIC_A[k], 80, 76, 0x25C)
        var.append(v)
    menu = c.copy()
    menu.sprite(SPR_START, 40, 133, 0x25F)
    blank = c.copy()                        # (the GBC's 144 lines: the copyright 4 px up, lines
    blank.plane(1, TITLE_COPY, 0, 17, -4)   #   136-143; the text 2 px up, a line between them)
    press = blank.copy()
    press.sprite(SPR_PRESS, 32, 134, 0x25F)
    out['title'] = var[0].build(0, tuple(var[1:]) + (menu, blank, press))
    tb, fr = obj_frames(rom, [SPR_CURSOR])
    out['title_obj'] = dict(tiles=tb, frames=fr, pals=obj_pal(rom, 0x78))
    return out
