"""Sonic Pocket Adventure (GBC port): Chaotic Space (level 13), worked out at build time from the owner's ROM.

The original's level is no block map: LvlCS_TileMap (32 x 42 cells) on scroll plane 2, repeated every 256 px, and
the boss's mech as a tile map on plane 1. On the Game Boy Color (src/chaos.s):

- the background's 229 tiles stay in VRAM (bank 0, tile numbers 0-228) and the 32 x 32 cell map is its rows 0-31, as
  the fight never shows lower ones (the ending puts rows 32-41 in place of rows 0-9): nothing is drawn as it scrolls;
- its five palettes lie in bands (rows 0-14, 15, 16, 17-24, 25-41): in the fight two background palettes do, reloaded
  between the bands by line interrupts, so the mech has six;
- the mech is drawn cell by cell over the map: for each of its 64 offsets against the cells its tiles (ROM) and the
  list of its cells; where a cell is not all the mech, its colour 0 is the main colour of the background's row (the
  line interrupts again)."""
from collections import Counter

import boss
import card

ROM_BASE = 0x200000
LEVEL = 13
TILES, MAP, PALS = 0x242B54, 0x250E5A, 0x39EC00
MECH, MECH2, MECH_PALS, MECH_CYC = 0x2518DE, 0x251A8A, 0x3D24DA, 0xD4       # (the first map's columns 2-7 get MECH2)
BACK = 207                                      # (the backdrop's palette)
TILE0 = 16
CAM = (0, 336 - 152 - 0x80)                     # LoadLevelCS's camera, top-down
START = (0xFFCE, 0xCC)                          # Plr_InitCS: X -$32, Y $CC
K, NP = 2, 6                                    # the mech's palettes
ROW0 = 0x2000                                   # the header bank: the map's rows (64 bytes: tile, attribute), the
TILE_AT = 0x1000                                #   background's tiles


def rgb555(c12):
    return card.rgb555(c12)


def le(v):
    return bytes([v & 255, v >> 8])


def ents(rom, o):
    o -= ROM_BASE
    w, h = rom.b[o], rom.b[o + 1]
    return w, h, [rom.u16(o + 4 + 2 * i) for i in range(w * h)]


class Space:
    """the background: as convert.Level for card.Card"""
    def __init__(self, rom):
        self.rom = rom
        self.w, self.h, self.map = ents(rom, MAP)
        assert (self.w, self.h) == (32, 42)
        self.tiles = rom.tile_data(TILES - ROM_BASE)
        self.lines = {d & 15: rom.palette(p) for d, p in rom.pal_list(PALS - ROM_BASE) if 32 <= d < 48}
        self.back = rom.palette(BACK)[0]
        order = [2, 1, 3, 5, 4]                 # the bands' lines from the top: palettes 0-4
        self.line_pal = {ln: i for i, ln in enumerate(order)}
        for y in range(42):
            want = 2 if y < 15 else 1 if y == 15 else 3 if y == 16 else 5 if y < 25 else 4
            assert {(e >> 9) & 15 for e in self.map[32 * y:32 * y + 32] if self._px(e, 0) != 0} <= {want}, y
        self.pals = [[self.back] + list(self.lines[ln]) for ln in order] + [[self.back] * 4] * 3
        self.lv = dict(size_x=8, size_y=11, start_y=0)
        self.cell_pal = {(0, e): self.line_pal.get((e >> 9) & 15, 0) for e in self.map}

    def _px(self, e, _):
        t = (e & 0x1FF) - TILE0
        return 0 if not 0 <= t < len(self.tiles) else sum(map(sum, self.tiles[t]))

    def cell_ix(self, e):
        t = (e & 0x1FF) - TILE0
        if not 0 <= t < len(self.tiles):
            return [[0] * 8 for _ in range(8)]
        px = self.tiles[t]
        px = [list(r[::-1]) if e & 0x8000 else list(r) for r in px]
        return px[::-1] if e & 0x4000 else px

    def entry(self, cx, cy):
        return (0, self.map[32 * (cy % 42) + (cx & 31)])

    def gbc_cell(self, key):
        pal = self.pals[self.cell_pal[key]]
        return [[pal[v] for v in row] for row in self.cell_ix(key[1])]

    def gb_map(self):
        """(the map: tile, attribute per cell; the tiles)"""
        num, tiles, out = {}, [], bytearray()
        for i, e in enumerate(self.map):
            y = i // 32
            blank = not self._px(e, 0)
            t = (e & 0x1FF) - TILE0
            key = -1 if blank else t
            if key not in num:
                num[key] = len(tiles)
                tiles.append(boss.gb_tile_rows([[0] * 8] * 8 if blank else self.tiles[t]))
            band = 0 if y < 15 else 1 if y == 15 else 2 if y == 16 else 3 if y < 25 else 4
            at = band if blank else self.line_pal[(e >> 9) & 15] | (0x20 if e & 0x8000 else 0) | (0x40 if e & 0x4000 else 0)
            out += bytes([num[key], at])
        assert len(tiles) <= 255
        return bytes(out), b''.join(tiles)

    def row_colour(self, y):
        n = Counter()
        for x in range(32):
            for row in self.gbc_cell((0, self.map[32 * y + x])):
                n.update(row)
        if y == 15:                             # (a tie of two dark blues: as the rows above)
            return self.lines[2][2]
        return n.most_common(1)[0][0]


class SpaceCard(card.Card):
    def __init__(self, rom, L, lut):
        self.rom, self.L, self.index, self.lut = rom, L, LEVEL, lut
        self.hgt = 336
        self.places = [(0xFF,) + START + (0,)]
        self.cams = [CAM]


class Mech:
    def __init__(self, rom):
        w, h, e = ents(rom, MECH)
        w2, h2, e2 = ents(rom, MECH2)
        for y in range(h2):
            for x in range(w2):
                e[y * w + x + 2] = e2[y * w2 + x]
        tiles = rom.tile_data(TILES - ROM_BASE)
        im = boss.map_image(e, w, h, tiles, TILE0)
        self.w, self.h = 8 * w, 8 * h
        pl = {d - 16: rom.palette(p) for d, p in rom.pal_list(MECH_PALS - ROM_BASE)}
        self.im = [[None if not p else ('f', p[1] - 1) if p[0] == 4 else pl[p[0]][p[1] - 1] for p in row] for row in im]
        self.cyc = [rom.palette(MECH_CYC + i) for i in range(3)]
        red, yel, wht, gry, blk = 0x00F, 0x0FF, 0xFFF, 0xAAA, 0x000
        assert {p for r in self.im for p in r if p is not None and not isinstance(p, tuple)} == {red, yel, wht, gry, blk}
        f = [('f', i) for i in range(3)]
        self.pals = [[None, red, blk, wht], [None, gry, blk, wht], [None] + f, [None, red, blk, f[0]],
                     [gry, red, blk, wht], [gry, red, blk, yel]]

    def rgb(self, c, state=0):
        return self.cyc[state][c[1]] if isinstance(c, tuple) else c

    def cell(self, cr, cc, sx, sy):
        """the mech's cell at map row cr, column cc: (palette, tile) or None"""
        px = [[self.im[y][x] if 0 <= y < self.h and 0 <= x < self.w else None
               for x in range(8 * cc - sx, 8 * cc - sx + 8)] for y in range(8 * cr - sy, 8 * cr - sy + 8)]
        n = Counter(p for r in px for p in r)
        if set(n) == {None}:
            return None
        best = None
        for i, pal in enumerate(self.pals):
            if n[None] and pal[0] is not None:
                continue
            ix, err = {None: 0}, 0
            for c, k in n.items():
                if c is None:
                    continue
                j = min((j for j in range(4) if pal[j] is not None),
                        key=lambda j: (0 if pal[j] == c else 1 + card.dist0(self.rgb(pal[j]), self.rgb(c)), j))
                ix[c] = j
                err += 0 if pal[j] == c else k * (1 + card.dist0(self.rgb(pal[j]), self.rgb(c)))
            if best is None or err < best[0]:
                best = (err, i, ix)
        _, i, ix = best
        return i, boss.gb_tile_rows([[ix[p] for p in r] for r in px])

    def data(self):
        """per offset (sy x 8 + sx): the runs (row, column, cells' attributes), the tiles"""
        out = []
        for sy in range(8):
            for sx in range(8):
                runs, tiles = [], []
                for cr in range(self.h // 8 + 1):
                    last = -2
                    for cc in range(self.w // 8 + 1):
                        v = self.cell(cr, cc, sx, sy)
                        if v is None:
                            continue
                        if cc != last + 1:
                            runs.append((cr, cc, []))
                        last = cc
                        runs[-1][2].append(K + v[0] | 8)
                        tiles.append(v[1])
                out.append((runs, tiles))
        return out


def pal_bytes(cols):
    return b''.join(le(rgb555(c)) for c in cols)


def build(rom, lut, obj_pals):
    """everything: the header's bytes, the card's banks (relative), the mech's lists and tile banks (relative), the
    symbols for src/chaos.s"""
    L = Space(rom)
    m, tiles = L.gb_map()
    cards = card.pack(SpaceCard(rom, L, lut), {}, obj_pals)
    mech = Mech(rom)
    data = mech.data()
    nmax = max(len(t) for _, t in data)
    assert nmax <= 86, 'the mech: %d cells' % nmax
    qb = 0x4000 // (16 * nmax)
    tb = [bytearray(0x4000) for _ in range(-(-64 // qb))]
    tab, lists = bytearray(), bytearray()       # per offset: the list, the tiles' bank, address; a list: the cells'
    for j, (runs, t) in enumerate(data):        #   count, then per run row, column, count, attributes; $FF
        a = (j % qb) * 16 * nmax
        blob = b''.join(t)
        tb[j // qb][a:a + len(blob)] = blob
        tab += le(len(lists)) + bytes([j // qb]) + le(0x4000 + a)
        lists += bytes([len(t)]) + b''.join(bytes([r, c, len(at)] + at) for r, c, at in runs) + b'\xff'
    hdr = bytearray(0x4000)
    hdr[2] = 11
    hdr[0x0C:0x10] = le(336) + le(START[0])
    hdr[0x10:0x50] = b''.join(pal_bytes(p) for p in L.pals)
    hdr[0x50:0x52] = le(START[1])
    hdr[0x55] = 0xFF
    hdr[TILE_AT:TILE_AT + len(tiles)] = tiles
    assert TILE_AT + len(tiles) <= ROW0
    hdr[ROW0:ROW0 + len(m)] = m
    # the mech's directory in the bosses' form (boss.s bo_init), without their lists, arenas and frames
    d = bytearray(0xF0)
    d[1:9] = bytes([mech.w, mech.h, mech.w // 8 + 1, mech.h // 8 + 1, 0, 0, K, NP])
    d[0x0C], d[0x0D], d[0x0E] = nmax, 1, nmax
    norm = [[mech.rgb(c) if c is not None else L.row_colour(0) for c in p] for p in mech.pals]
    d[0x10:0x40] = b''.join(pal_bytes(p) for p in norm)
    dead = [[(0xFFF if c == 0 and not isinstance(q, tuple) and q is not None else c) for c, q in zip(p, pq)]
            for p, pq in zip(norm, mech.pals)]
    d[0x50:0x80] = b''.join(pal_bytes(p) for p in dead)
    hdr[0xF00:0xFF0] = d
    # the line interrupts' events (chaos.s cs_isr), 8 bytes each: lines to the next (0 none), 0 the mech's colour 0
    # or BCPS, the colours; from map line 120 on. Before them the top's: palettes 0 and 1's colours 1-3, the mech's
    # colour 0 (chaos.s cs_arm)
    c3 = lambda ln: pal_bytes(L.lines[ln])
    ev = [(120, 0x82, c3(3)), (128, 0, None), (130, 0x8A, c3(5)), (136, 0, None), (138, 0x82, c3(4)),
          (144, 0, None), (152, 0, None), (224, 0, None)]
    evb = c3(2) + c3(1) + pal_bytes([L.row_colour(0)])
    for i, (y, k, v) in enumerate(ev):
        nx = ev[i + 1][0] - y if i + 1 < len(ev) else 0
        evb += bytes([nx, k]) + (v if k else pal_bytes([L.row_colour(y // 8)] * 3))
    # the object palettes 1-3 in the fight: Super Sonic's two, the flames' and explosions' (one for the ids $11B, $116,
    # $11C); then Sonic's own again
    obp = b''.join(pal_bytes([c[0]] + c) for c in (rom.palette(0x110), rom.palette(0x112), [0xFFF, 0x0FF, 0x08D]))
    obp += b''.join(pal_bytes([c[0]] + list(c)) for c in (rom.palette(0), rom.palette(1), [0xFFF, 0x0FF, 0x08D]))
    cyc = b''.join(pal_bytes(c) for c in mech.cyc)
    syms = dict(CS_TAB=bytes(tab), CS_LISTS=bytes(lists), CS_EVD=evb, CS_NEV=len(ev), CS_CYC=cyc,
                CS_BACK=rgb555(L.back), CS_NTILE=len(tiles) // 16, CS_ROWS=0x4000 + ROW0, CS_TILES=0x4000 + TILE_AT,
                CS_NMAX=nmax, CS_K=K, CS_OBPALS=obp)
    return bytes(hdr), cards, [bytes(t) for t in tb], syms

