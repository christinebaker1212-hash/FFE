"""Sonic Pocket Adventure (GBC port): Chaotic Space (level 13), worked out at build time from the owner's ROM.

The original's level is no block map: LvlCS_TileMap (32 x 42 cells) on scroll plane 2, repeated every 256 px, and
the boss's mech as a tile map on plane 1. On the Game Boy Color (src/chaos.s):

- the background's 229 tiles stay in VRAM (bank 0, tile numbers 0-228) and the 32 x 32 cell map is its rows 0-31, as
  the fight never shows lower ones (the ending puts rows 32-41 in place of rows 0-9): nothing is drawn as it scrolls;
- its five palettes lie in bands (rows 0-14, 15, 16, 17-24, 25-41): in the fight two background palettes do, reloaded
  between the bands by line interrupts, so the mech has six;
- the mech is drawn cell by cell over the map: for each of its 64 offsets against the cells its tiles (ROM) and the
  list of its cells; where a cell is not all the mech, its colour 0 is the main colour of the background's row (the
  line interrupts again);
- the end: the act results' words over the space and Tails's plane are drawn over the map in the same way (text, tornado)."""
from collections import Counter
from itertools import combinations

import boss
import card
import results
import sonic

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


# ---- the act's results over the moving space: the card's letters (results.py text_layer: scroll plane 1), five bands
# that slide apart (SONIC GOT, THROUGH, the three lines), each drawn over the map for the 8 X offsets it can have; the
# camera's Y stands still then (CARD_CY)
CARD_CY = 0xB8 - 134
TEXT0 = 148                                     # (the tiles' first number, VRAM bank 1: after the digits)
MV_SKY, MV_CLOUD = 0xB00, 0xDDC


def text(rom, L):
    """the bank (the tiles), the table ([o][band]: the list, the tiles' number and address), the lists, the most tiles
    of a picture, the palettes, the line interrupts' records"""
    px = results.text_layer(rom)[0]
    bands = [{} for _ in range(5)]
    for (x, y), (c, _) in px.items():
        bands[results.band_of(rom, y)][x, y + (CARD_CY & 7)] = c
    pals = [[None, 0xD00, 0x08F, 0x000], [None, 0xFFF, 0x000, 0x0FF], [None, 0xD00, 0x000, 0xFFF],
            [None, 0xD00, 0x08F, 0xFFF]]        # (SONIC, GOT / the lines, where the two meet)
    assert {c for c, _ in px.values()} == {0xD00, 0x08F, 0x000, 0xFFF, 0x0FF}
    bank, tab, lists, most = bytearray(), bytearray(), bytearray(), 0
    for o in range(8):
        n = 0
        for b in bands:
            cells = {}
            for (x, y), c in b.items():
                cells.setdefault((y >> 3, (x + o) >> 3), {})[(x + o) & 7, y & 7] = c
            tab += le(len(lists)) + bytes([len(cells)]) + le(0x4000 + len(bank))
            last = None
            for r, c in sorted(cells):
                cell = cells[r, c]
                i = min(range(4), key=lambda i: (sum(v not in pals[i] for v in cell.values()), i != 1 and r > 8, i))
                ix = {v: min(range(1, 4), key=lambda j: (card.dist0(pals[i][j], v), j)) for v in set(cell.values())}
                bank += boss.gb_tile_rows([[ix[cell[xx, yy]] if (xx, yy) in cell else 0 for xx in range(8)]
                                           for yy in range(8)])
                if last != (r, c - 1):
                    at = len(lists)
                    lists += bytes([r, c, 0])
                lists[at + 2] += 1
                lists.append(K + i | 0x88)      # (in front of the sprites: he flies behind the words)
                last = r, c
            lists.append(0xFF)
            n += len(cells)
        most = max(most, n)
    assert len(bank) <= 0x4000 and TEXT0 + 2 * most <= 256 + 128, 'the results: %d tiles' % most
    # the line interrupts then (as `ev` below): the first map line, the colours of palette 0 / 1, the words' colour 0
    # (what is behind the lines: TIME BONUS on the map's lines 130-137, RING BONUS 146-153, TOTAL SCORE 170-177)
    c3 = lambda ln: L.lines[ln]
    ev = [(120, (0x82, c3(3)), 0xDDC), (131, None, 0xFA0), (133, (0x8A, c3(5)), None), (136, None, 0xF70),
          (140, (0x82, c3(4)), 0xF30), (149, None, 0xB00)]
    recs = b''
    for i, (y, pal, c0) in enumerate(ev):
        w = b''
        if pal:
            w += b''.join(bytes([pal[0] + 2 * j]) + le(rgb555(c)) for j, c in enumerate(pal[1]))
        if c0 is not None:
            w += bytes([0x80 | 8 * (K + 1)]) + le(rgb555(c0))
        nx = ev[i + 1][0] - y if i + 1 < len(ev) else 0
        recs += (bytes([len(w) // 3]) + w).ljust(15, b'\0') + bytes([nx])
    pb = b''.join(pal_bytes([0x400 if c is None else c for c in p]) for p in pals)
    return bytes(bank), bytes(tab), bytes(lists), most, pb, recs


# ---- Tails's plane at the end (TlsPln_CS*: the map of Sky Chase, boss.py Plane) over the clouds: map rows 25-41, whose
# four colours are the clouds' light two and the sky's dark two. A cell the plane fills has a palette of four of its
# colours; one on its edge the sky's blue, the clouds' white and two of its own, and what is behind it is put in as it
# goes (chaos.s cp_mrg: from ROWM, each cell's light pixels). The propeller's blades are sprites
ROWM = 0x2C00


def tornado(rom):
    """the banks (per offset sy x 8 + sx: the cells (row, column, attribute), the full ones first; the full tiles; the
    edges' (a mask, two bytes a row)), the table, the palettes, the most cells, the blades' tiles"""
    P = boss.Plane(rom)
    ims = [[[P.lines[p[0]][p[1] - 1] if p else None for p in row] for row in P.image(frame=f)] for f in range(3)]
    im = ims[2]
    for (x, y), v in sonic.sprite_px(rom, 0x610C).items():      # (Spr_03BD_610C, the plane's own sprite, in the map)
        if im[y + 2][x + 48] is None:
            im[y + 2][x + 48] = rom.palette(0x20D)[v - 1]
    h, w = len(im), len(im[0])
    cols = [0x000, 0x03F, 0x00A, 0x0CF, 0x9AA, 0xFFF]
    near = {c: min(cols, key=lambda q: card.dist0(c, q)) for r in im for c in r if c is not None}
    im = [[None if c is None else near[c] for c in r] for r in im]
    cells = []                                  # (per offset: (row, column, px))
    for sy in range(8):
        for sx in range(8):
            l = []
            for r in range(h // 8 + 1):
                for c in range(w // 8 + 1):
                    px = [[im[y][x] if 0 <= y < h and 0 <= x < w else None for x in range(8 * c - sx, 8 * c - sx + 8)]
                          for y in range(8 * r - sy, 8 * r - sy + 8)]
                    if any(p is not None for q in px for p in q):
                        l.append((r, c, px, all(p is not None for q in px for p in q)))
            cells.append(l)
    def dist(c, q):                             # (the grey as white is hardly seen, the yellow as another colour is: its
        d = card.dist0(c, q)                    #   stripe must not come and go as the plane's place on the cells changes)
        return d // 4 if {c, q} == {0x9AA, 0xFFF} or {c, q} == {0x9AA, MV_CLOUD} else 3 * d if c == 0x0CF else d
    use = [Counter(), Counter()]
    for l in cells:
        for _, _, px, full in l:
            n = Counter(p for q in px for p in q if p is not None)
            use[full][tuple(sorted(n.items()))] += 1

    def best(use, cand, n):
        err = {t: [k * sum(m * min(dist(c, q) for q in t) for c, m in cs) for cs, k in use.items()] for t in cand}
        return min((sum(map(min, zip(*(err[t] for t in s)))), s) for s in combinations(cand, n))
    full = list(combinations(cols, 4))
    edge = [(MV_SKY, MV_CLOUD) + t for t in combinations(cols[:5], 2)]
    # (an edge's palette: the plane's colours only: never the sky's blue)
    e2 = {t: t[1:] for t in edge}
    opts = []
    for n in range(1, 6):
        eu = best(use[0], [t[1:] for t in edge], n) if n <= len(edge) else None
        fu = best(use[1], full, 6 - n)
        opts.append((eu[0] + fu[0], [(MV_SKY,) + t for t in eu[1]], list(fu[1])))
    err, ep, fp = min(opts)
    pals = ep + fp
    print('  the plane: %d edge palettes, colour error %d' % (len(ep), err))
    banks, tab, most = [bytearray()], [], 0
    for l in cells:
        lst, ft, et = bytearray(), bytearray(), bytearray()
        for want in (True, False):
            for r, c, px, isf in l:
                if isf != want:
                    continue
                cnt = Counter(p for q in px for p in q if p is not None)
                rng = range(len(ep), 6) if isf else range(len(ep))
                js = range(4) if isf else range(1, 4)
                q = lambda i, v: min((dist(pals[i][j], v), j) for j in js)
                i = min(rng, key=lambda i: sum(q(i, v)[0] * m for v, m in cnt.items()))
                ix = {v: q(i, v)[1] for v in cnt}
                t = boss.gb_tile_rows([[0 if p is None else ix[p] for p in row] for row in px])
                lst += bytes([r, c, K + i | 8])
                if isf:
                    ft += t
                else:
                    et += b''.join(bytes([sum(0x80 >> x for x in range(8) if px[y][x] is None)]) + t[2 * y:2 * y + 2]
                                   for y in range(8))
        nf, ne = len(ft) // 16, len(et) // 24
        most = max(most, nf + ne)
        size = 16 + 2 + len(lst) + len(ft) + len(et)
        if len(banks[-1]) + size > 0x4000:
            banks.append(bytearray())
        b = banks[-1]
        b += bytes(-len(b) % 16)
        fa = len(b)
        b += ft
        ea = len(b)
        b += et
        la = len(b)
        b += lst
        tab.append((len(banks) - 1, nf, ne, 0x4000 + fa, 0x4000 + ea, 0x4000 + la))
    maxe = max(t[2] for t in tab)
    assert maxe <= 40 and most <= 63, (maxe, most)
    blades = bytearray()                        # (three 8 x 16 sprites from (60, 9) of the map on, two pictures)
    for f in range(2):
        for k in range(3):
            px = [[0] * 8 for _ in range(16)]
            for y in range(16):
                for x in range(8):
                    yy, xx = 9 + 16 * k + y, 60 + x
                    if yy < h and ims[f][yy][xx] != ims[2][yy][xx] and ims[f][yy][xx] == 0xFFF:
                        px[y][x] = 1
            blades += boss.gb_tile_rows(px[:8]) + boss.gb_tile_rows(px[8:])
    return [bytes(b) for b in banks], tab, b''.join(pal_bytes(p) for p in pals), most, bytes(blades)


EMR_PALS, EMR_SPR = 0x39B20F - ROM_BASE, 0x77B4


def emeralds(rom):
    """the seven emeralds (CSEmeraldPals) in six object palettes: the pink and the grey one share theirs (their light
    colour is the white's then): (the three pictures' tiles, 4 each; per emerald its palette's number and picture; the
    palettes)"""
    px = sonic.sprite_px(rom, EMR_SPR)          # (15 x 14 from (-7, -3))
    pals = [list(rom.palette(rom.u16(EMR_PALS + 2 * i))) for i in range(7)]
    kinds = [{1: 1, 2: 2, 3: 3}, {1: 1, 2: 1, 3: 2}, {1: 1, 2: 1, 3: 3}]
    tiles = b''
    for m in kinds:
        for c in range(2):
            t = [[m[px[-7 + 8 * c + x, -3 + y]] if (-7 + 8 * c + x, -3 + y) in px else 0 for x in range(8)] for y in range(16)]
            tiles += boss.gb_tile_rows(t[:8]) + boss.gb_tile_rows(t[8:])
    assert pals[4][2] == 0x97E and pals[5][2] == 0x999
    six = pals[:4] + [[0xFFF, 0x97E, 0x999]] + [pals[6]]
    tab = [(0, 0), (1, 0), (2, 0), (3, 0), (4, 1), (4, 2), (5, 0)]
    return tiles, tab, six


def build(rom, lut, obj_pals):
    """everything: the header's bytes, the card's banks (relative), the mech's lists and tile banks (relative), the
    low banks (the end's tiles: relative numbers in the tables), the symbols for src/chaos.s"""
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
    assert ROW0 + len(m) <= ROWM
    for y in range(25, 42):                     # each cell's light pixels (colours 0, 1), the rows as the map has them
        for x in range(32):
            ix = L.cell_ix(L.map[32 * y + x])
            assert L._px(L.map[32 * y + x], 0) == 0 or (L.map[32 * y + x] >> 9) & 15 == 4
            hdr[ROWM + 256 * (y - 25) + 8 * x:ROWM + 256 * (y - 25) + 8 * x + 8] = bytes(
                sum(0x80 >> i for i, v in enumerate(r) if v < 2) for r in ix)
    assert ROWM + 256 * 17 <= 0x4000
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
    # the end
    tx, xtab, xlists, xmax, xpals, xev = text(rom, L)
    pb, ptab, ppals, pmax, blades = tornado(rom)
    et, etab, epals = emeralds(rom)
    tx += bytes(-len(tx) % 16)
    ema = 0x4000 + len(tx)                      # (the emeralds' and the blades' tiles after the words')
    tx += et + blades
    assert len(tx) <= 0x4000
    low = [tx] + pb                             # (low banks: build.py)
    ptb = b''.join(bytes([1 + k, nf, ne]) + le(fa) + le(ea) + le(la) for k, nf, ne, fa, ea, la in ptab)
    six = b''.join(pal_bytes([p[0]] + list(p)) for p in epals)
    son = b''.join(pal_bytes([c[0]] + list(c)) for c in (rom.palette(0), rom.palette(1)))
    ani = rom.b[results.LVL_ANI - ROM_BASE + LEVEL]
    act = results.ANI_TAB + rom.u16(results.ANI_TAB - ROM_BASE + 2 * ani)
    end = dict(CS_XTAB=xtab, CS_XLST=xlists, CS_XMAX=xmax, CS_XPALS=xpals, CS_XEV=xev, CS_X0=TEXT0, CS_XCY=CARD_CY,
               CS_PTAB=ptb, CS_PPALS=ppals, CS_PMAX=pmax, CS_ROWM=0x4000 + ROWM, CS_ACT=act & 0xFFFF,
               CS_BTOP=c3(4) + c3(5), CS_EMA=ema, CS_NEM=len(et + blades) // 16, CS_EMTAB=b''.join(bytes([p, v]) for p, v in etab),
               CS_RED=pal_bytes([0xFFF] + list(rom.palette(0x15D))) + pal_bytes([0xFFF] + list(obj_pals[0])),
               CS_OBE=six[:8] + son + six[8:])  # (object palettes 0-7: 1, 2 are his)
    syms = dict(end, CS_TAB=bytes(tab), CS_LISTS=bytes(lists), CS_EVD=evb, CS_NEV=len(ev), CS_CYC=cyc,
                CS_BACK=rgb555(L.back), CS_NTILE=len(tiles) // 16, CS_ROWS=0x4000 + ROW0, CS_TILES=0x4000 + TILE_AT,
                CS_NMAX=nmax, CS_K=K, CS_OBPALS=obp)
    return bytes(hdr), cards, [bytes(t) for t in tb], low, syms

