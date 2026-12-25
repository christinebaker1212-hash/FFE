"""Sonic Pocket Adventure (GBC port), build time: the Trial Room's screens (time_trial.c, best_times.c, name_entry.c,
rooms.c): their pictures from the owner's ROM."""
import struct
from collections import Counter

import screens
import sonic
from screens import Composer

FONT = 0x03F5CA                             # the font's tiles, by character code
B8, D8 = 0x100, 0x30                        # (PrintNum_8x8: ' at $100, " at $101, the digits)
APOS16, D16 = 0x130, 0x132                  # (PrintNum_16x8: the same two high, the lower half $10 on)
# the act select (ActSel_Load), the details (r07_Dtl_Load), the best times (r0C_Best_Load), an act's top five
SEL_TILES, SEL_PALS, SEL_HEAD, SEL_MAP = 0x04545A, 0x1CCC4C, 0x052E52, 0x0523CA
LST_TILES, LST_PALS, TOP_PALS = 0x06DF3E, 0x1D82A6, 0x1D9445
LST_HEAD = ((0x06F4F4, 0x06F5C0), (0x06F878, 0x06F944))      # [mode][page]
TOP_HEAD = ((0x06F68C, 0x06F730), (0x06FA10, 0x06FAB4))      # [mode][final]
TOP_DIG = 0x06FBFC                                           # (the zone's / act's digit: 8 bytes each)
MENU_TILES, MENU_PALS, MENU_MAP, MENU_DUEL = 0x04E7A2, 0x1D621A, 0x05545A, 0x05592A
MARKS, SPR_NONE, SPR_CUR, RANKS = 0x1CCC5C, 0x2F58, 0x2F5E, 0x03B6D4
ACTS = ['1-1', '1-2', '2-1', '2-2', '3-1', '3-2', '4-1', '4-2', '5-1', '5-2', '6-1', '6-2', 'FIN']


def glyph(c, code, cx, cy, line, inv=False):
    """a font tile (WriteFontTile) into plane 1; inv: LoadFontTiles' $FFF9 (its background filled)"""
    t = c.rom.tile_px(c.rom.b[FONT + 16 * code:FONT + 16 * code + 16])
    pal = c.lines[line]
    for y in range(8):
        for x in range(8):
            v = t[y][x]
            c.p1[8 * cy + y][8 * cx + x] = pal[v - 1] if v else pal[1] if inv else None


def text(c, s, cx, cy, line):
    for i, ch in enumerate(s):
        if ch != ' ':
            glyph(c, ord(ch), cx + i, cy, line)


def num8(c, t, cx, cy, line):
    """a time (BCD m ss hh) in the small digits (PrintNum_8x8)"""
    s = '%05X' % t
    for i, k in enumerate((D8 + int(s[0]), B8, D8 + int(s[1]), D8 + int(s[2]), B8 + 1, D8 + int(s[3]), D8 + int(s[4]))):
        glyph(c, k, cx + i, cy, line)


def num16(c, t, cx, cy, line):
    s = '%05X' % t
    for i, k in enumerate((D16 + int(s[0]), APOS16, D16 + int(s[1]), D16 + int(s[2]), APOS16 + 1, D16 + int(s[3]), D16 + int(s[4]))):
        glyph(c, k, cx + i, cy, line)
        glyph(c, k + 16, cx + i, cy + 1, line)


def sel_canvas(rom, final=True, last=12):
    c = Composer(rom)
    c.load_tiles(SEL_TILES)
    c.load_pals(SEL_PALS)
    c.plane(1, SEL_HEAD, 0, 0, h=3)
    c.plane(1, SEL_MAP, 0, 3 if final else 4, h=16)
    if not final:
        c.clear(1, 0, 17, 20, 1)
    return c


def list_canvas(rom, mode, page):
    c = Composer(rom)
    c.load_tiles(LST_TILES)
    c.load_pals(LST_PALS)
    c.plane(1, LST_HEAD[mode][page], 0, 0, h=5)
    for i, a in enumerate(x for x in range(13) if x != 8):
        cy, ln = 6 + i, 19 if i == 0 else 18
        x = 11 if page else 7
        num8(c, 0x95999, x, cy, ln)
        if page:
            text(c, 'SONIC', x - 6, cy, ln)
        text(c, ACTS[a], x - (10 if page else 4), cy, ln)
    return c


def top_canvas(rom, mode, act):
    c = Composer(rom)
    c.load_tiles(LST_TILES)
    c.load_pals(TOP_PALS)
    c.plane(1, TOP_HEAD[mode][act == 12], 0, 0, h=4)
    if act < 12:
        c.clear(1, 7, 2, 1, 2)
        c.clear(1, 12, 2, 1, 2)
        c.plane(1, TOP_DIG + 8 * (act >> 1), 7, 2)
        c.plane(1, TOP_DIG + 8 * (act & 1), 12, 2)
    for i in range(5):
        text(c, str(i + 1), 1, 4 + 3 * i, 20)
        text(c, 'SONIC', 3, 4 + 3 * i, 20)
        num8(c, 0x95999, 3, 5 + 3 * i, 20)
        text(c, '/NO RANK', 10, 5 + 3 * i, 20)
    return c


def menu_canvas(rom, duel=False):
    c = Composer(rom)
    c.load_tiles(MENU_TILES)
    c.load_pals(MENU_PALS)
    c.plane(1, MENU_DUEL if duel else MENU_MAP, 1, 1)
    return c


# the act details: the zone's picture (ZSel_*: tiles, palettes, maps for 0 the last zones, 1-6), the words, the title
def dtl_tab(rom, a, z):
    return rom.u32(a - 0x200000 + 4 * z) - 0x200000


def dtl_canvas(rom, act):
    c = Composer(rom)
    z = 0 if act == 12 else act // 2 + 1
    for d, pid in rom.pal_list(0x1D71AE):
        c.lines[d] = rom.palette(pid)
    c.load_tiles(0x068ECA)
    c.load_tiles(dtl_tab(rom, 0x3D7425, z), 0x15E)
    c.load_pals(dtl_tab(rom, 0x3D74A1, z))
    c.plane(1, 0x06C072, 0, 0, h=19)
    c.clear(1, 1, 4, 9, 14)                     # (the picture's cells replace the map's)
    c.plane(1, dtl_tab(rom, 0x3D7445, z), 1, 4, h=14, w=9)
    c.plane(2, dtl_tab(rom, 0x3D7465, z), 1, 4, h=14, w=9)
    if z == 0:
        c.clear(1, 1, 0, 18, 3)
        c.plane(1, 0x06C45E, 1, 0, h=3)
    else:
        digit24(c, z, 9, 0)
        digit24(c, (act & 1) + 1, 17, 0)
    return c


def dtl_picture(rom, act):
    """the zone's picture and name alone (9 x 14 cells), for the act select's details"""
    c = dtl_canvas(rom, act)
    c.clear(1, 0, 0, 20, 4)
    c.clear(1, 10, 0, 10, 19)
    c.clear(1, 0, 18, 20, 1)
    c.clear(1, 0, 0, 1, 19)
    lb = rom.u32(0x1D73ED + 8 * act)
    n = {k: rom.u32(0x1D73ED + 4 * k) & 0xFFFF for k in range(13)}
    return c, n


# ---- the boards: words over the moving checkerboard, as tiles drawn for every phase
# A cell's tile has two planes: one holds the squares (cut out where the words are) and moves, the other stays. A block
# is a cell's moving plane for the 16 phases (8 bytes each) and its still plane; a cell of the board is a block's
# number, its palette group (A / B) and, with nothing on it, the plain checkerboard's.
INK, BLUE, BLACK = 3, 2, 0
CHARS = [ord(c) for c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789-/&!?.()'] + [0x85, B8, B8 + 1]
FONTB = [ord(c) for c in '0123456789()'] + [B8, B8 + 1]
FLG_B, FLG_P = 0x80, 0x40                       # (in the cell's high byte: palette group B, plain)


def shade(ck, d, t):
    """the squares over a cell: d (cx - cy) & 3, t (8 cx + the phase) & 15 -> 8 rows of booleans"""
    cx = t >> 3
    cy = (cx - d) & 3
    return [[bool(ck(t & 7, 8 * cx + x, 8 * cy + y)) for x in range(8)] for y in range(8)]


class Boards:
    def __init__(self, rom):
        import trial
        self.rom = rom
        self.ck = trial.checker(rom)
        self.sh = {(d, t): shade(self.ck, d, t) for d in range(4) for t in range(16)}
        self.ids, self.mov, self.still = {}, [], []
        for d in range(4):                      # blocks 0-3: nothing
            self.block([[None] * 8] * 8, d)
        self.font = len(self.ids)
        for k in CHARS:                         # then the letters, for each d
            for d in range(4):
                self.block(self.glyph(k), d, True)

    def glyph(self, k):
        t = self.rom.tile_px(self.rom.b[FONT + 16 * k:FONT + 16 * k + 16])
        return [[None if not v else INK if v == 1 else BLACK for v in r] for r in t]

    def block(self, px, d, new=False):
        k = (tuple(map(tuple, px)), d)
        if k in self.ids and not new:
            return self.ids[k]
        n = len(self.mov)
        self.ids[k] = n
        m = bytearray()
        for t in range(16):
            for y in range(8):
                m.append(sum((v == INK or v is None and self.sh[d, t][y][x]) << 7 - x for x, v in enumerate(px[y])))
        self.mov.append(bytes(m))
        self.still.append(bytes(sum((v in (INK, BLUE)) << 7 - x for x, v in enumerate(r)) for r in px))
        return n

    def cells(self, c, rows, grp, w=20, x0=0):
        """a canvas's plane 1 -> its cells (words): rows the source's cell rows, grp(row) the palette group"""
        out = []
        for gy, cy in enumerate(rows):
            for cx in range(x0, x0 + w):
                d = (cx - gy) & 3
                px = [c.p1[8 * cy + y][8 * cx:8 * cx + 8] for y in range(8)]
                if all(v is None for r in px for v in r):
                    out.append(FLG_P << 8 | d)
                    continue
                q = [[None if v is None else BLUE if v == 0xF00 else BLACK if v == 0 else INK for v in r] for r in px]
                out.append(self.block(q, d) | (FLG_B << 8 if grp(gy) else 0))
        return out

    def at(self, c, x, y, w, h):
        """a piece of the title's (group B): its cells"""
        out = []
        for cy in range(y, y + h):
            for cx in range(x, x + w):
                px = [c.p1[8 * cy + i][8 * cx:8 * cx + 8] for i in range(8)]
                out.append(self.block([[None if v is None else BLUE if v == 0xF00 else INK for v in r] for r in px],
                                      (cx - cy) & 3) | FLG_B << 8)
        return out

    @staticmethod
    def inks(c, n):
        """the title's colour on each of the first n lines (its two yellows mixed as the line mixes them)"""
        out, last = [], None
        for y in range(n):
            k = Counter(v for v in c.p1[y] if v in (0x5FF, 0x0BF))
            if k:
                s = sum(k.values())
                last = tuple(sum(((v >> b & 15) * 31 / 15) * m for v, m in k.items()) / s for b in (0, 4, 8))
            out.append(last)
        first = next(v for v in out if v)
        return [v or first for v in out]


def digit24(c, d, cx, cy):
    """Draw16x24Num (TimeTr_NumL), in the title's colours"""
    k = c.rom.u16(0x1CEBB9 + 2 * d)
    for y in range(3):
        for x in range(2):
            glyph(c, k + 16 * y + x, cx + x, cy + y, 17)


def boards(rom):
    b = Boards(rom)
    d = dict(font=b.font)
    # the act select: with FINAL, without
    d['sel'] = [b.cells(sel_canvas(rom, f), range(18), lambda r: r < 3) for f in (True, False)]
    ink = dict(sel=b.inks(sel_canvas(rom), 24))

    def bare(c, y0):                            # (the title alone)
        c.clear(1, 0, y0, 20, 19 - y0)
        return c
    d['lst'] = [b.cells(bare(list_canvas(rom, m, p), 5), [0, 1, 2, 3, 4], lambda r: 1) for m in range(2) for p in range(2)]
    ink['lst'] = b.inks(list_canvas(rom, 0, 0), 40)
    d['top'] = [b.cells(bare(top_canvas(rom, m, 12 * f), 4), range(4), lambda r: 1) for m in range(2) for f in range(2)]
    ink['top'] = b.inks(top_canvas(rom, 0, 0), 32)
    dg = []                                     # (its digits 1-6: the zone's two cells, the act's)
    for x in (7, 12):
        for n in range(6 if x == 7 else 2):
            c = bare(top_canvas(rom, 0, 2 * n if x == 7 else n), 4)
            dg += b.at(c, x, 2, 1, 2)
    d['topd'] = dg
    return b, d, ink


# ---- the details' pictures: four palettes, two of them given new colours in the H-Blank before each cell row
def _d(a, b):
    return sum((((a >> s) & 15) - ((b >> s) & 15)) ** 2 for s in (0, 4, 8))


def picture(rom, act, seed=0):
    """-> tiles, 14 x 9 cells (tile, palette 0-3 | flips), the palettes' versions: [row] -> the two that change there
    (0, 1 in the even rows, 2, 3 in the odd ones; row 0: all four)"""
    import random
    from itertools import combinations
    c, nm = dtl_picture(rom, act)
    c.sprite(nm[act], 8, 0x20, 0x34)
    cells = {}
    for r in range(14):
        for x in range(9):
            cells[r, x] = [[c.pixel(8 * (x + 1) + i, 8 * (r + 4) + y) & 0xFFF for i in range(8)] for y in range(8)]
    cnt = {k: Counter(v for r in px for v in r) for k, px in cells.items()}
    ver = lambda r, s: (s, r // 2 if s < 2 else (r + 1) // 2)
    cost = lambda cn, p: sum(n * min(_d(v, q) for q in p) for v, n in cn.items())

    def best(cns):
        """the 4 colours for a version's cells"""
        t = Counter()
        for cn in cns:
            t.update(cn)
        cols = [v for v, _ in t.most_common(9)]
        if len(cols) <= 4:
            return tuple(cols)
        return min(combinations(cols, 4), key=lambda p: cost(t, p))
    rnd = random.Random(seed)
    top = None
    for _ in range(60):
        asg = {k: rnd.randrange(4) for k in cells}
        last = None
        for it in range(25):
            g = {}
            for (r, x), s in asg.items():
                g.setdefault(ver(r, s), []).append(cnt[r, x])
            pal = {v: best(g[v]) for v in g}
            e = 0
            for (r, x) in asg:
                o = [(cost(cnt[r, x], pal[ver(r, s)]), rnd.random(), s) for s in range(4) if ver(r, s) in pal]
                m = min(o)
                asg[r, x] = m[2]
                e += m[0]
            if e == last:
                break
            last = e
        if top is None or e < top[0]:
            top = (e, dict(asg), dict(pal))
        if e == 0:
            break
    e, asg, pal = top
    full = lambda s, n: tuple((list(pal.get((s, n), (0,))) + [0] * 4)[:4])
    tiles, tid, mp = [], {}, []
    for r in range(14):
        for x in range(9):
            s = asg[r, x]
            p = full(*ver(r, s))
            t = tuple(tuple(min(range(4), key=lambda i: _d(v, p[i])) for v in row) for row in cells[r, x])
            for f, q in ((0, t), (0x20, tuple(w[::-1] for w in t)), (0x40, t[::-1]), (0x60, tuple(w[::-1] for w in t[::-1]))):
                if q in tid:
                    break
            else:
                f, tid[t] = 0, len(tiles)
                q = t
                tiles.append(t)
            mp.append((tid[q], s | f))
    vers = [[full(s, 0) for s in range(4)]] + [
        [full(*ver(r, s)) for s in ((2, 3) if r & 1 else (0, 1))] for r in range(1, 14)]
    return e, tiles, mp, vers


# ---- the boards' data for the engine (troom.s)
LEVELS = [[(lambda v: v * 2 + (v >> 3))(max(0, (c >> 1) + lv - 15)) for c in range(32)] for lv in range(16)]   # (S_FADETAB)
W5 = lambda c12: tuple(int((c12 >> s & 15) * 31 / 15 + .5) for s in (0, 4, 8))
P5 = lambda c: c[0] | c[1] << 5 | c[2] << 10
RED = lambda v: P5((min(31, int(v * 31 / 15 + .5)), 0, 0))


def faded(cols):
    """5-bit colours at each of the fade's 16 levels (scr.s fade_set)"""
    return b''.join(struct.pack('<H', P5(tuple(LEVELS[lv][int(v + .5)] for v in c))) for lv in range(16) for c in cols)


def reds(ck):
    """the squares' reds for each of the 96 steps: by the diagonal's 24 cells, 6 groups of 4, then 2 of 12"""
    lev, n = [0] * 192, [0] * 192
    for y in range(144):
        for x in range(160):
            v = ck(0, x, y)
            if v:
                lev[(x + y) % 192] += v & 15
                n[(x + y) % 192] += 1
    have = [i for i in range(192) if n[i]]
    lv = [lev[i] / n[i] if n[i] else lev[j] / n[j] for i in range(192)
          for j in [min(have, key=lambda j: min((i - j) % 192, (j - i) % 192))]]
    grp = lambda a, b, p: sum(lv[(8 * k + o + 2 * p) % 192] for k in range(a, b) for o in range(0, 16, 2)) / (8 * (b - a))
    return b''.join(struct.pack('<8H', *[RED(grp(a, b, p)) for a, b in
                                         [(4 * i, 4 * i + 4) for i in range(6)] + [(0, 12), (12, 24)]]) for p in range(96))


def board_data(rom):
    b, d, ink = boards(rom)
    # the details: the title without its digits, FINAL ZONE; the digits; the words, the times' digits
    words = dtl_canvas(rom, 0)
    marks = [[[c[8 * cy + y][8 * cx:8 * cx + 8] for y in range(8)] for cx in (13, 16)] for cy in (6, 7)
             for c in (words.p1,)]              # (the map's own ' and ")
    words.clear(1, 1, 4, 9, 14)
    words.clear(1, 9, 0, 2, 3)
    words.clear(1, 17, 0, 2, 3)
    fin = dtl_canvas(rom, 12)
    fin.clear(1, 1, 4, 9, 14)
    for c in (words, fin):
        c.clear(1, 11, 6, 9, 2)
        c.clear(1, 11, 12, 9, 2)
    # (a cell's group by its colour: white A, cyan B)
    out = []
    for c in (words, fin):
        cl = []
        for gy in range(19):
            for cx in range(20):
                px = [c.p1[8 * gy + y][8 * cx:8 * cx + 8] for y in range(8)]
                k = Counter(v for r in px for v in r)
                g = gy < 3 or k[0xFF6] > k[0xFFF]
                cl.append(b_cell(b, c, cx, gy, g))
        out.append(cl)
    d['dtl'] = out
    ink['dtl'] = b.inks(dtl_canvas(rom, 0), 24)[4:]     # (shown from line 4 on: troom.s bd_open)
    zd = []
    for n in range(1, 7):
        c = dtl_canvas(rom, 2 * n - 2)
        zd += b.at(c, 9, 0, 2, 3)
    for n in range(2):
        zd += b.at(dtl_canvas(rom, n), 17, 0, 2, 3)
    d['dtld'] = zd
    td = []                                     # (the times' digits (PrintNum_16x8) 0-9 ' ": the upper halves, the lower)
    for h in (0, 1):
        ts = [[[None if not v else BLUE if v == 3 else INK for v in r] for r in
               rom.tile_px(rom.b[FONT + 16 * (D16 + i + 16 * h):FONT + 16 * (D16 + i + 16 * h) + 16])] for i in range(10)]
        for t in ts + [[[None if v is None else BLUE if v == 0xF00 else INK for v in r] for r in t] for t in marks[h]]:
            for q in range(4):
                td.append(b.block(t, q, True) | (FLG_B << 8 if h else 0))
    d['dtlt'] = td
    while len(b.mov) & 3:
        b.block([[None] * 8] * 8, 0, True)
    fb = len(b.mov)                             # (the line under them: the small font, its edges blue)
    for k in FONTB:
        for q in range(4):
            b.block([[BLUE if v == BLACK else v for v in r] for r in b.glyph(k)], q, True)
    nb = len(b.mov)
    assert nb <= 1024, nb
    import duel                                 # (the duel's act selects, on the same board: 12, 13, 14)
    d['dsel'] = [b.cells(duel.sel_canvas(rom, SEL_HEAD, r, a), range(18), lambda y: y < 3) for r, a in ((1, 12), (1, 11), (0, 12))]
    nb = len(b.mov)
    assert nb <= 1024, nb
    w = lambda c: b''.join(struct.pack('<H', v) for v in c)
    plain = lambda r0: [FLG_P << 8 | (x - y) & 3 for y in range(r0, 19) for x in range(20)]
    o = dict(nblk=nb, font=b.font, fontb=fb)
    d['sel'] = [c + plain(18) for c in d['sel']]
    d['dsel'] = [c + plain(18) for c in d['dsel']]
    o['mov'] = b''.join(b.mov)
    o['still'] = b''.join(b.still)
    d['lst'] = [c + plain(5) for c in d['lst']]
    d['top'] = [c + plain(4) for c in d['top']]
    o['cells'] = b''.join(w(c) for k in ('sel', 'lst', 'top', 'dtl', 'dsel') for c in d[k])         # (760 bytes each: 2, 4, 4, 2, 3)
    o['topd'], o['dtld'], o['dtlt'] = w(d['topd']), w(zd), w(td)
    o['ink'] = {}
    for k, v in ink.items():
        o['ink'][k] = (len(v), faded(v))
    o['reds'] = reds(b.ck)
    # the palettes: A, B at the title (black, red, its blue, its colour), 4 bytes each of the body's B (OBJ palette 7)
    bl, zero = P5(W5(0xF00)), 0
    o['pals'] = {}
    for k, (ng, a, bb) in dict(sel=(3, 0xFFF, 0xF9C), lst=(3, 0xFF8, 0x8FF), top=(3, 0xFFF, 0x8FF),
                               dtl=(2, 0xFFF, 0xFF6)).items():
        t = P5(tuple(int(v + .5) for v in ink[k][0]))
        pa = [zero, 0, 0 if ng == 3 else bl, P5(W5(a))] * ng + [zero, 0, bl, t] * ng
        o['pals'][k] = struct.pack('<32H', *(pa + [0] * (32 - len(pa)))), struct.pack(
            '<4H', *([0] * 3 if ng == 3 else [bl] * 3), P5(W5(bb)))
    # the pictures: by zone 0 (the final), 1-6 (5: Aerobase); tiles, cells, row 0's palettes, the bands' faded
    pics = []
    for a in (12, 0, 2, 4, 6, 9, 10):
        e, tl, mp, ver = picture(rom, a)
        tb = b''.join(sonic.gb_rows(t) for t in tl)
        r0 = b''.join(struct.pack('<H', P5(W5(v))) for p in ver[0] for v in p)
        bn = faded([W5(v) for r in ver[1:] for p in r for v in p])
        pics.append((tb, bytes(128 + n for n, _ in mp), bytes(8 | 4 + (q & 3) | q & 0x60 for _, q in mp), r0, bn))
    o['pics'] = pics
    # the sprites: the rank marks (8 frames each: platinum, gold, silver, bronze), no rank's, the cursor; their palettes
    # (OBJ 0-4: gold, platinum and silver, bronze, none, a closed act's); the tables
    fo = [rom.u32(MARKS + 32 * k + 4 * i) & 0xFFFF for k in range(4) for i in range(8)]
    o['obj'], fr = screens.obj_frames(rom, fo + [SPR_NONE, SPR_CUR], 0x80)
    assert len(o['obj']) <= 0x800 and all(c[0][:2] == (-15, 0) and (len(c) == 1 or c[1][:2] == (-15, 8)) for c in fr.values())
    o['fr'] = bytes(v for f in fo for v in [fr[f][0][2], fr[f][1][2] if len(fr[f]) > 1 else 0])
    o['tno'], o['tcur'] = fr[SPR_NONE][0][2], fr[SPR_CUR][0][2]
    o['opal'] = b''.join(screens.obj_pal(rom, p) for p in (0x78, 0x79, 0x7A, 0x76, 0x77, 0x78, 0x78))
    ci = bytearray([0xFF] * 96)
    for i, k in enumerate(CHARS):
        ci[{0x100: ord("'"), 0x101: ord('"'), 0x85: ord('#')}.get(k, k) - 0x20] = i
    o['ci'] = bytes(ci)
    cb = bytearray([0xFF] * 96)
    for i, k in enumerate(FONTB):
        cb[{0x100: ord("'"), 0x101: ord('"')}.get(k, k) - 0x20] = i
    o['cb'] = bytes(cb)
    # each act's next: up, down, with FINAL there: up, down (ActSel_MoveCur)
    mv = bytearray()
    for a in range(13):
        row = []
        for fin in (False, True):
            up = {0: 12 if fin else 10, 1: 12 if fin else 11, 9: 6, 10: 9, 11: 9}.get(a, a - 2)
            dn = {6: 9, 7: 9, 9: 10, 10: 12 if fin else 0, 11: 12 if fin else 1, 12: 0}.get(a, a + 2)
            row += [up, dn]
        mv += bytes(row)
    o['mv'] = bytes(mv)
    goal = b''                                  # (RankTimeList: [trial][act] platinum .. bronze, 3 bytes each)
    for m in range(2):
        for a in range(14):
            q = rom.u32(RANKS + 8 * min(a, 12) + 4 * m) - 0x200000
            goal += b''.join(struct.pack('<I', rom.u32(q + 4 * i))[:3] for i in range(4))
    o['goal'] = goal
    return o


def b_cell(b, c, cx, gy, g):
    d = (cx - gy) & 3
    px = [c.p1[8 * gy + y][8 * cx:8 * cx + 8] for y in range(8)]
    if all(v is None for r in px for v in r):
        return FLG_P << 8 | d
    q = [[None if v is None else BLUE if v == 0xF00 else BLACK if v == 0 else INK for v in r] for r in px]
    return b.block(q, d) | (FLG_B << 8 if g else 0)
