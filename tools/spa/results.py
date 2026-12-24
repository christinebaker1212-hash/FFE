"""Sonic Pocket Adventure (GBC port): the act results (the end-of-act title card), worked out at build time from the
owner's ROM.

The NGPC prints the card on scroll plane 1 (in front, its camera at 0, 0) over the level's plane 2 at the act's end
(title_cards.c LoadTitleCard / TCard_Text / TCard_SlideIn ..): SONIC GOT / THROUGH (TCard_SonicPTS: three tile maps)
and the TIME BONUS / RING BONUS / TOTAL SCORE lines (font tiles, palette line 13), with their numbers (palette line
14) printed as the bands bring them in. The bands (TCard_BandsIn, SetScrlBands) slide plane 1's X per band of lines
(SlideBands_In, a step each game step) until all are at 0. The Game Boy Color has one background, so, as the zone
title card (card.py), the card's letters are drawn into the level's cells here, for the camera the act ends at:

- the slide's pictures (one per step until every band is in) each get the cells the letters cross; the numbers
  (font digits in white and black, drawn as the bands bring them in) are sprites (src/res.s);
- two spare palettes P and Q (the two fewest of those cell rows' cells use) are rewritten in H-Blank along the
  rows: on a band of letter lines two of the level's colours and the letters' two (P: SONIC's blue and orange, or
  the lines' yellow and black; Q: white and black), between them four of the level's; every row cell with letters
  or with P or Q is drawn in those colours (the level's pixels the nearest).
"""
import os
from collections import Counter
from itertools import combinations

import sonic

ROM_BASE = 0x200000
TCARD_PTS = 0x3CE98D                    # TCard_SonicPTS: palette list, then (tiles, first tile, maps)
BANDS_IN = 0x3CE9DD                     # TCard_BandsIn: the first line, then (delay, speed, X, lines)
BANDS_OUT = 0x3CE9F2                   # TCard_BandsOut: the first line, then (place, speed, X, lines)
TIME_BONUS, TIME_LIMS, COUNT_STEP = 0x3CEA0F, 0x3CEA33, 0x3CEA45
LVL_ANI, ANI_TAB = 0x3CEA58, 0x3CEA50   # TCard_LvlAni, off_3CEA50: the act sprite's script
FONT = 0x03F5CA                         # the font's tiles (ROM offset; code n at FONT + 16 n)
LABELS = ((10, list(range(0x110, 0x116))),          # TCard_Text1-3: the lines' font codes, at column 2
          (12, [0x116, 0x117, 0x118, 0x113, 0x114, 0x115]),
          (15, list(range(0x119, 0x11F))))
NUM_COL, NUM_LEN = 10, 8                # the numbers: plane-1 column 10, 8 digits (PrintBCDNum)
LBL_PAL, NUM_PAL = 13, 14
# the Trial Room's card (TrClr_*, time_trial.c): the same words, its own bands, TIME (16 lines high) and RANK; the
# time, the time to the next rank or RANK UP and the rank's name are sprites (tend.s; column, row of each below)
TR_BANDS, TR_PALS = 0x3D7CDB, 0x3D7CF0
TR_TIME, TR_RANK = (4, 10, 0x13C), (4, 15, b'RANK')
TR_NUMS = ((9, 10), (8, 12), (8, 15))
TR_NAMES = 0x3D7D0D                     # (RankList2: PLATINUM .. NO RANK, after a control byte)
TR_PAL, TR_PAL2 = 13, 10                # (palette lines: the time's, its blink's)
# an ADVANCED act ended with fewer than 50 rings (title_cards.c Need50_*): NOT ENOUGH RINGS slides in on plane 1, 12 px
# a step (Need50_Set: palette list, tiles, first tile, the map at column 2, row 6), then the small font's two lines
N5 = 'n50'
N5_SET, N5_FROM, N5_STEP = 0x3DE2CC, 132, 12
N5_TEXT = ((4, 10, b'YOU MUST GET'), (6, 12, b'50 RINGS.'))


def p24(rom, o):
    return (rom.u16(o) | rom.u8(o + 2) << 16) - ROM_BASE


def dist0(a, b):
    ra, ga, ba = a & 15, (a >> 4) & 15, (a >> 8) & 15
    rb, gb, bb = b & 15, (b >> 4) & 15, (b >> 8) & 15
    return (ra - rb) ** 2 * 3 + (ga - gb) ** 2 * 4 + (ba - bb) ** 2 * 2


def bands_in(rom, tr=False):
    """(first line, [(delay, speed, X, lines)])"""
    o = (TR_BANDS if tr else BANDS_IN) - ROM_BASE
    first, out = rom.u8(o), []
    o += 1
    while True:
        d, s, x, n = rom.b[o:o + 4]
        out.append([d, s, x, n])
        o += 4
        if n == 0xFF:
            return first, out


def slide(rom, tr=False):
    """the bands' X after each step of SlideBands_In, until all are 0 (the last state: all 0)"""
    _, bands = bands_in(rom, tr)
    bands = [list(b) for b in bands]
    out = []
    while True:
        moved = False
        for b in bands:
            if b[0]:
                b[0] -= 1
                moved = True
            elif b[2]:
                s = b[1]
                x = (b[2] + s) & 255
                if s >= 128:                # (negative: past 0 when the sum is not below the speed)
                    if x >= s:
                        x = 0
                elif x < s:                 # (positive: past 255)
                    x = 0
                b[2] = x
                moved = True
        out.append([b[2] for b in bands])
        if not moved:
            return out


def bands_out(rom):
    o = BANDS_OUT - ROM_BASE
    assert rom.u8(o) == bands_in(rom)[0]
    out = [list(rom.b[o + 1 + 4 * i:o + 5 + 4 * i]) for i in range(len(bands_in(rom)[1]))]
    assert out[-1][3] == 0xFF and [b[3] for b in out] == [b[3] for b in bands_in(rom)[1]]
    return out


def slide_out(rom):
    """the bands' X after each step of SlideBands_Out (TCardOut_Slide), until all are at their places"""
    bands, out = bands_out(rom), []
    while any(b[2] != b[0] for b in bands):
        for b in bands:
            if b[2] != b[0]:
                x = (b[2] + b[1]) & 255
                b[2] = max(x, b[0]) if b[1] >= 128 else min(x, b[0])
        out.append([b[2] for b in bands])
    return out


def band_of(rom, y, tr=False):
    if tr == N5:                            # (the message, the lines below it)
        return int(y >= 72)
    """the band whose X a screen line shows (lines above the first band: the last band's, set last)"""
    first, bands = bands_in(rom, tr)
    first -= 1                              # (the timer's count: its interrupt at the end of line first - 1)
    if y < first:
        return len(bands) - 1
    for i, b in enumerate(bands):
        if b[3] == 0xFF or y < first + b[3]:
            return i
        first += b[3]
    return len(bands) - 1


def text_layer(rom, tr=False):
    """the card's letters on plane 1 at rest: {(x, y): (12-bit colour, kind)} (kind 'P' / 'Q'); and the numbers'
    places [(x, y)] (8 digits from x)"""
    o = (N5_SET if tr == N5 else TCARD_PTS) - ROM_BASE
    pl = p24(rom, o)
    pal = {ln - 16: rom.palette(pid) for ln, pid in rom.pal_list(pl)}
    o += 3
    px = {}
    while rom.u16(o) != 0xFFFF:
        t = p24(rom, o)
        base = rom.u16(o + 3)
        tiles = rom.tile_data(t)
        o += 5
        while rom.u16(o) != 0xFFFF:
            m = p24(rom, o)
            va = rom.u16(o + 3)
            o += 7
            c0, r0 = ((va - 0x9000) // 2) % 32, ((va - 0x9000) // 2) // 32
            bw, bh = rom.u8(m), rom.u8(m + 1)
            for y in range(bh):
                for x in range(bw):
                    v = rom.u16(m + 4 + 2 * (y * bw + x))
                    tn = (v & 0x1FF) - base
                    if not 0 <= tn < len(tiles):
                        continue
                    pn = (v >> 9) & 15
                    for yy in range(8):
                        for xx in range(8):
                            sx = 7 - xx if v & 0x8000 else xx
                            sy = 7 - yy if v & 0x4000 else yy
                            c = tiles[tn][sy][sx]
                            if c:
                                px[((c0 + x) * 8 + xx, (r0 + y) * 8 + yy)] = (pal[pn][c - 1], 'P' if pn == 15 else 'Q')
        o += 2
    if tr == N5:
        for c0, r0, tx in N5_TEXT:
            for k, c in enumerate(tx):
                g = rom.tile_px(rom.b[FONT + 16 * c:FONT + 16 * c + 16])
                for yy in range(8):
                    for xx in range(8):
                        if g[yy][xx]:
                            px[((c0 + k) * 8 + xx, r0 * 8 + yy)] = (0xFFF if g[yy][xx] == 1 else 0, 'Q')
        return px, [], pal
    if tr:
        pal.update({ln - 16: rom.palette(pid) for ln, pid in rom.pal_list(TR_PALS - ROM_BASE)})
        c0, r0, t0 = TR_TIME
        tx = [(c0 + i % 4, r0 + i // 4, t0 + i % 4 + 16 * (i // 4), TR_PAL) for i in range(8)]
        tx += [(TR_RANK[0] + i, TR_RANK[1], c, 11) for i, c in enumerate(TR_RANK[2])]
        for c, r, code, pn in tx:
            g = rom.tile_px(rom.b[FONT + 16 * code:FONT + 16 * code + 16])
            for yy in range(8):
                for xx in range(8):
                    if g[yy][xx]:
                        v = g[yy][xx]           # (TIME's third colour, a light blue at a few edges: white here)
                        px[(c * 8 + xx, r * 8 + yy)] = (pal[pn][0 if v == 2 else v - 1], 'P')
        return px, [(c * 8, r * 8) for c, r in TR_NUMS], pal
    for row, codes in LABELS:
        for k, code in enumerate(codes):
            g = rom.tile_px(rom.b[FONT + 16 * code:FONT + 16 * code + 16])
            for yy in range(8):
                for xx in range(8):
                    if g[yy][xx]:
                        px[((2 + k) * 8 + xx, row * 8 + yy)] = (pal[LBL_PAL][g[yy][xx] - 1], 'P')
    nums = [(NUM_COL * 8, row * 8) for row, _ in LABELS]
    return px, nums, pal


def digits(rom, pal):
    """the digits 0-9 as font tiles in palette 14's colours: [8 x 8 of 12-bit colour or None]"""
    out = []
    for d in range(10):
        g = rom.tile_px(rom.b[FONT + 16 * (0x30 + d):FONT + 16 * (0x30 + d) + 16])
        out.append([[pal[NUM_PAL][v - 1] if v else None for v in row] for row in g])
    return out


SKIP = 2        # the slide's first pictures left out: over before the original's screen shows its plane (res.s RS_SKIP)


class Results:
    def __init__(self, rom, L, cam, sign=None, out=False, tr=False, split=False):
        self.rom, self.L, self.tr, self.split = rom, L, tr, split
        self.cx, self.cy = cam
        # the signpost at rest (sign: its object's place on the screen), drawn into the pictures: with Sonic beside it
        # its sprites are up to 13 on a line, and the Color shows 10 (objs.s takes them off once a picture is up)
        fx, fy = self.cx & 7, self.cy & 7
        self.sign = {}
        for (x, y), c in (sign_px(rom).items() if sign else ()):
            x, y = x + sign[0], y + sign[1]
            if x < sign[0] + 16:            # (without its black edge on the right, a cell of its own)
                self.sign[(x, y)] = c
        self.scells = {}                    # its cells: the hand's half in P, the face's in Q, the pole in P
        for (x, y) in self.sign:
            cl = (y + fy) // 8, (x + fx) // 8
            self.scells[cl] = 'P' if y > sign[1] - 8 or x < sign[0] else 'Q'
        for (x, y) in self.sign:
            if y <= sign[1] - 8:
                self.scells[((y + fy) // 8, (x + fx) // 8)] = 'P' if x < sign[0] else 'Q'
        self.slines = (sign[1] - 23, sign[1] - 16, sign[1] - 9) if sign else ()     # (colour lines of its own)
        self.px, self.nums, self.pal = text_layer(rom, tr)
        if tr == N5:                        # (its map drawn for good when its edge is on the screen: no wrap round)
            self.px = {k: (c & 0xFFF, 'Q') for k, (c, _) in self.px.items()}
            assert {c for c, _ in self.px.values()} == {0, 0xFFF}
            self.states = [[-x, None] for x in range(N5_FROM, -1, -N5_STEP)] + [[0, 0]]
        else:
            self.states = slide(rom, tr)[SKIP:]
        self.force = {}
        self.nin = len(self.states)         # (then, for the card that slides out again (Silver Sonic's act), those,
        if out:                             #   the last with nothing left: the level's own cells)
            self.states += slide_out(rom)

    def bgcell(self, r, c):
        """the level's cell in 12-bit colours, the signpost on it"""
        g = [[v & 0xFFF for v in row] for row in self.L.gbc_cell(self.key(r, c))]
        if (r, c) in self.scells:
            for yy in range(8):
                for xx in range(8):
                    v = self.sign.get((c * 8 - (self.cx & 7) + xx, r * 8 - (self.cy & 7) + yy))
                    if v is not None:
                        g[yy][xx] = v
        return g

    def key(self, r, c):
        L = self.L
        cx, cy = (self.cx >> 3) + c, (self.cy >> 3) + r
        lv = L.lv
        if not (0 <= cx < lv['size_x'] * 4 and 0 <= cy < lv['size_y'] * 4):
            return None
        k = L.entry(cx, cy)
        if k[0] & 0x1FF or k[0] >> 16:      # (plane 1 is cleared at the act clear: DoActClear)
            if (0, k[1]) in L.cell_pal:     # (not a cell of the level's own: a front tile that changes nothing,
                k = (0, k[1])               #   Aerobase's arena)
        return k

    def screen(self, xs):
        """a state's letters on the screen {(x, y): (colour, kind)} and the numbers' screen x (None: off)"""
        out = {}
        for (x, y), v in self.px.items():
            b = xs[band_of(self.rom, y, self.tr)]
            if b is None:
                continue
            sx = x - b if self.tr == N5 else (x - b) & 255
            if sx < 160 and y < 144:
                out[(sx, y)] = v
        nx = []
        for (x, y) in self.nums:
            sx = (x - xs[band_of(self.rom, y, self.tr)]) & 255
            nx.append(sx if sx < 160 or sx > 256 - 64 else None)
        return out, nx

    def build(self):
        """the pictures (per state the cells drawn, P or Q) and the palettes' segments, for the spare palettes
        P, Q that lose the least colour"""
        best = None
        free = [p for p in range(8) if p >= len(self.L.pals) or not any(c >> 12 for c in self.L.pals[p])]
        for P in free:                      # (not a palette with cycled colours: bgc.s writes those)
            for Q in free:
                if P != Q:
                    self.pics_for(P, Q)
                    err = (self.colours(), sum(len(c) for c in self.pics))    # (a tie: the fewer cells drawn;
                    if best is None or err < best[0]:                          #   Sky Chase's sky as Q: all of it)
                        best = (err, P, Q)
        self.pics_for(best[1], best[2])
        self.colours()
        if self.tr == N5:                   # (both palettes have the letters' two colours: each cell the one whose two
            for _ in range(4):              #   of the level's fit it better)
                self.refit()
                self.pics_for(best[1], best[2])
                self.colours()
        return self.pics

    def refit(self):
        fx, fy = self.cx & 7, self.cy & 7
        s = self.scr[-1][0]
        for cl in set().union(*self.letters):
            g, e = self.bgcell(*cl), {}
            for X in 'PQ':
                e[X] = 0
                for yy in range(8):
                    y = cl[0] * 8 - fy + yy
                    sg = next((sg for sg in self.segs[X] if sg[0] <= y < sg[1]), None)
                    if sg:
                        e[X] += sum(min(dist0(g[yy][xx], c) for c in sg[2]) for xx in range(8)
                                    if (cl[1] * 8 - fx + xx, y) not in s)
            if not self.force:                          # (at first alike: the worse half to P)
                e['P'] = None
            self.force2 = getattr(self, 'force2', {})
            self.force2[cl] = e
        if not self.force:
            w = sorted(self.force2, key=lambda c: -self.force2[c]['Q'])
            self.force = {cl: 'P' if i < len(w) // 2 and self.force2[cl]['Q'] else 'Q' for i, cl in enumerate(w)}
        else:
            self.force = {cl: 'P' if e['P'] < e['Q'] else 'Q' for cl, e in self.force2.items()}

    def pics_for(self, P, Q):
        rom, L = self.rom, self.L
        fx, fy = self.cx & 7, self.cy & 7
        # the numbers show from the step their band brings them to x 176-188 on (TCard_ChkBand: printed then)
        shown, scr = [False] * len(self.nums), []
        for xs in self.states:
            s, nx = self.screen(xs)
            for i, (x, y) in enumerate(self.nums):
                if 0xB0 <= xs[band_of(rom, y, self.tr)] < 0xBD:
                    shown[i] = True
            scr.append((s, [x if shown[i] else None for i, x in enumerate(nx)]))
        self.scr = scr
        # the letter lines (any state) -> the rows they cross
        lines = {y for s, _ in scr for (_, y) in s}         # (the numbers: sprites, src/res.s)
        rows = {(y + fy) // 8 for y in lines}               # (and those between: the colour lines cross them too)
        rows = list(range(min(rows), max(rows) + 1))
        self.rows = rows
        self.P, self.Q = P, Q
        stat = {(r, c) for r in rows for c in range(21) if self.key(r, c) is not None and
                L.cell_pal[self.key(r, c)] in (P, Q)}
        # the cells of each state: kind P or Q (the letters' most pixels; numbers Q)
        pics, lets = [], []
        for s, nx in scr:
            cnt = {}
            for (x, y), (col, kind) in s.items():
                cl = ((y + fy) // 8, (x + fx) // 8)
                cnt.setdefault(cl, Counter())[kind] += 1
            cells = {}
            for cl in stat:
                cells[cl] = 'P' if L.cell_pal[self.key(*cl)] == P else 'Q'
            cells.update(self.scells)
            for cl, n in cnt.items():
                if cl[1] < 21 and self.key(*cl) is not None:
                    cells[cl] = self.force.get(cl) or n.most_common(1)[0][0]
            pics.append(cells)
            lets.append({cl for cl in cnt if cl[1] < 21 and self.key(*cl) is not None})
        self.pics = pics
        self.letters = lets
        return pics

    def colours(self):
        """per palette (P, Q) the line segments: [(first line, last + 1, colours (4, 12-bit), text kind)], text
        lines: two of the level's colours then the letters' two"""
        rom, L = self.rom, self.L
        fy = self.cy & 7
        top, bot = self.rows[0] * 8 - fy, (self.rows[-1] + 1) * 8 - fy
        self.top, self.bot = max(top, 0), min(bot, 144)
        tcol = {'P': {}, 'Q': {}}                  # line -> the letters' colours (any state)
        for s, nx in self.scr:
            for (x, y), (c, kind) in s.items():
                for k in 'PQ' if self.tr == N5 else kind:
                    tcol[k].setdefault(y, set()).add(c)
        segs = {}
        for X, pn in (('P', self.P), ('Q', self.Q)):
            out = []
            for y in range(self.top, self.bot):
                t = tuple(sorted(tcol[X].get(y, ())))
                assert len(t) <= 2, 'results: palette %s line %d: colours %s' % (X, y, t)
                if out and out[-1][3] == t and (y not in self.slines or t):
                    out[-1][1] = y + 1
                else:
                    out.append([y, y + 1, None, t])
            # a line with one of a neighbour's letter colours joins it (fewer palette writes)
            k = 0
            while k < len(out):
                sg = out[k]
                if len(sg[3]) == 1:
                    for j in (k - 1, k + 1):
                        if 0 <= j < len(out) and len(out[j][3]) == 2 and sg[3][0] in out[j][3]:
                            out[j][0], out[j][1] = min(out[j][0], sg[0]), max(out[j][1], sg[1])
                            del out[k]
                            k -= 1
                            break
                k += 1
            # lines above HUD_TOP + 2 (a camera a line or more below a cell's top: the first letter row starts there)
            # keep the palette's own colours: no colour line before the HUD's (res.s rsisr; the letters from 34)
            # When no cell outside the rows uses P or Q, the colour lines wrap round the frame instead (the last
            # line's write sets the first segment's colours for the next frame's top: self.wrap).
            lim = HUD_TOP + 2
            self.wrap = False
            if self.top < lim:
                outside = [(r, c) for r in range((143 + fy) // 8 + 1) if r not in self.rows for c in range(21)
                           if self.key(r, c) is not None and L.cell_pal[self.key(r, c)] in (self.P, self.Q)]
                self.wrap = not outside
                if self.wrap:
                    assert not out[0][3] or out[0][0] >= lim
                    out[0][0] = self.top
                else:
                    pals = self.L.pals + [self.L.pals[0]] * (8 - len(self.L.pals))
                    own = (list(pals[pn]) + [pals[pn][0]] * 4)[:4]
                    cut = []
                    for sg in out:
                        if sg[1] <= lim:
                            assert not sg[3], 'results: letters above line %d' % lim
                            continue
                        if sg[0] < lim:
                            assert not sg[3] or min(y for (_, y) in tcol[X]) >= lim
                            sg[0] = lim
                        cut.append(sg)
                    out = [[self.top, lim, [c & 0xFFF for c in own], (), True]] + cut
            segs[X] = out
            if X == 'P' and self.tr is True:
                y = TR_TIME[1] * 8 + 4
                sg = next(sg for sg in out if sg[0] <= y < sg[1])
                self.time_seg = sg[:2]
                if self.split:                  # (in two where the level behind changes: water, then grass)
                    y = self.split_at(sg)
                    out[out.index(sg):out.index(sg) + 1] = [[sg[0], y] + sg[2:], [y, sg[1]] + sg[2:]]
        # the level's colours: the pixels each segment draws (all states), the nearest kept
        fx = self.cx & 7
        if not hasattr(self, 'gcache'):
            self.gcache = {}
        hist = {X: [Counter() for _ in segs[X]] for X in segs}
        lvl = {X: [Counter() for _ in segs[X]] for X in segs}   # (without the sign's)
        for k, (cells, (s, nx)) in enumerate(zip(self.pics, self.scr)):
            for (r, c), X in cells.items():
                if (r, c) not in self.gcache:
                    self.gcache[(r, c)] = self.bgcell(r, c)
                g = self.gcache[(r, c)]
                for yy in range(8):
                    y = r * 8 - fy + yy
                    if not self.top <= y < self.bot:
                        continue
                    si = next(i for i, sg in enumerate(segs[X]) if sg[0] <= y < sg[1])
                    for xx in range(8):
                        if (c * 8 - fx + xx, y) not in s:
                            sg = (c * 8 - fx + xx, y) in self.sign
                            hist[X][si][g[yy][xx]] += 6 if sg else 1
                            if not sg:
                                lvl[X][si][g[yy][xx]] += 1
        err = 0
        for X in segs:
            for sg, h, hl in zip(segs[X], hist[X], lvl[X]):
                if len(sg) > 4:                 # (the palette's own colours)
                    err += sum(w * min(dist0(c, x) for x in sg[2]) for c, w in h.items())
                    continue
                n = 2 if sg[3] else 4
                cand = [c for c, _ in h.most_common(10)] or [0]
                while len(cand) < n:
                    cand.append(cand[-1])
                t = list(sg[3]) + [sg[3][-1]] * (2 - len(sg[3])) if sg[3] else []
                # (the level's colour behind most of the letters' cells beside the sign stays: a near one would show
                #   as a bar as wide as the words)
                must = None
                if n == 4 and any(sg[0] <= y < sg[1] for (_, y) in self.sign) and hl:
                    c, w = hl.most_common(1)[0]
                    if os.environ.get('SPA_RSTAT'):
                        print('seg', X, sg[0], sg[1], ['%03X:%d' % v for v in h.most_common(6)], ['%03X:%d' % v for v in hl.most_common(3)])
                    if w >= 60 * len(self.pics):
                        must = c
                best = min((s for s in combinations(cand + ([must] if must is not None and must not in cand else []), n)
                            if must is None or must in s),
                           key=lambda s: sum(w * min(dist0(c, x) for x in s + tuple(t)) for c, w in h.items()))
                use = Counter()                 # (the most used first: colour 0, which a sprite behind covers,
                for c, w in (hl or h).items():  #   res.s rs_sbx: Sonic between the letters)
                    use[min(best, key=lambda x: dist0(c, x))] += w
                sg[2] = sorted(best, key=lambda x: -use[x]) + t
                err += sum(w * min(dist0(c, x) for x in sg[2]) for c, w in h.items())
        self.segs = segs
        return err

    def split_at(self, sg):
        """the line where two sets of the level's colours beside the letters' in P's segment sg fit best"""
        fx, fy = self.cx & 7, self.cy & 7
        lines = {y: Counter() for y in range(*sg[:2])}
        s = self.scr[self.nin - 1][0]
        for (r, c), X in self.pics[self.nin - 1].items():
            if X != 'P':
                continue
            g = self.bgcell(r, c)
            for yy in range(8):
                y = r * 8 - fy + yy
                if y in lines:
                    lines[y].update(g[yy][xx] for xx in range(8) if (c * 8 - fx + xx, y) not in s)

        def cost(a, b):
            h = sum((lines[y] for y in range(a, b)), Counter())
            cand = [c for c, _ in h.most_common(8)] or [0]
            return min(sum(w * min(dist0(c, x) for x in s2 + tuple(sg[3])) for c, w in h.items())
                       for s2 in combinations(cand + cand[:1], 2))
        return min(range(sg[0] + 1, sg[1]), key=lambda y: cost(sg[0], y) + cost(y, sg[1]))

    def tiles(self):
        """per state {(r, c): (kind, 16 bytes GB tile)}"""
        L = self.L
        fx, fy = self.cx & 7, self.cy & 7
        out = []
        for cells, (s, nx) in zip(self.pics, self.scr):
            d = {}
            for (r, c), X in cells.items():
                g = self.bgcell(r, c)
                rows = []
                for yy in range(8):
                    y = r * 8 - fy + yy
                    sg = next((sg for sg in self.segs[X] if sg[0] <= y < sg[1]), None)
                    row = []
                    for xx in range(8):
                        if sg is None:
                            row.append(0)
                            continue
                        cols = sg[2]
                        p = (c * 8 - fx + xx, y)
                        if p in s:
                            v = s[p][0]
                            row.append(cols.index(v, 2) if sg[3] and v in cols[2:] else
                                       min(range(4), key=lambda i: (dist0(v, cols[i]), i)))
                        else:
                            row.append(min(range(4), key=lambda i: (dist0(g[yy][xx], cols[i]), i)))
                    rows.append(row)
                b = bytearray()
                for row in rows:
                    lo = hi = 0
                    for x, v in enumerate(row):
                        lo |= (v & 1) << (7 - x)
                        hi |= (v >> 1) << (7 - x)
                    b += bytes([lo, hi])
                d[(r, c)] = (X, bytes(b), rows)
            out.append(d)
        self.tl = out
        return out

    def alloc(self):
        """slots of the pool per state: a tile shown in a state keeps its slot while one of the next two shows it too (same
        bytes: bands of 12 px a step show the same cells every second one); the new tiles take a block of slots neither the state before nor this one shows (state k+1's tiles go up while
        state k, or k - 1 when the map is a step late, shows). Per state: the cells [(cell, kind, slot)] and the uploads [(slot, bytes)]"""
        held, held2 = {}, {}                        # bytes -> slot (the state before's, the one before that)
        states, peak = [], 0
        for k, d in enumerate(self.tl):
            need = sorted({b for (X, b, _) in d.values()})
            now = {b: held[b] if b in held else held2[b] for b in need if b in held or b in held2}
            busy = set(held.values()) | set(held2.values())     # (the map can show a step late)
            new = [b for b in need if b not in now]            # the new ones in the largest free gaps under
            top = max(busy, default=-1) + 1                    #   the slots in use, then above them (few
            gaps, g = [], []                                   #   runs to upload: res.s rs_ups)
            for s in range(top + 1):
                if s < top and s not in busy:
                    g.append(s)
                elif g:
                    gaps.append(g)
                    g = []
            gaps.sort(key=lambda g: (-len(g), g[0]))
            slots = sorted(s for g in gaps for s in g)[:0]
            for g in gaps:
                take = g[:len(new) - len(slots)]
                slots += take
            slots += range(top, top + len(new) - len(slots))
            slots.sort()
            ups = []
            for b, s in zip(new, slots):
                now[b] = s
                ups.append((s, b))
            peak = max(peak, len(busy | set(now.values())), max(now.values(), default=-1) + 1)
            cells = [(cl, X, now[b]) for cl, (X, b, _) in sorted(d.items())]
            states.append(dict(cells=cells, ups=ups))
            held2, held = held, now
        k = self.nin                                # (the way out's first picture: half its tiles with the resting one's)
        if k < len(states) and len(states[k]['ups']) > 60:
            rest = [{b for (_, b, _) in d.values()} for d in self.tl[k - 3:k]]
            assert not states[k - 1]['ups'] and rest[0] >= rest[1] == rest[2]
            u = states[k]['ups']
            states[k - 1]['ups'], states[k]['ups'] = u[:len(u) // 2], u[len(u) // 2:]
        self.pool = peak
        self.alloc_states = states
        return states

    @staticmethod
    def c15(c):
        r, g, b = c & 15, (c >> 4) & 15, (c >> 8) & 15
        f = lambda v: v * 2 + (v >> 3)
        return f(r) | f(g) << 5 | f(b) << 10

    def events(self):
        """the palette writes along the lines: [(line, [(palette, first colour, [RGB555 ..])])] from the first
        band's line to the last's end (the level's colours back there): at most one run of colours a palette"""
        c15 = self.c15
        pals = self.L.pals + [self.L.pals[0]] * (8 - len(self.L.pals))
        orig = {X: [c15(c) for c in (list(pals[pn]) + [pals[pn][0]] * 4)[:4]]
                for X, pn in (('P', self.P), ('Q', self.Q))}
        if self.wrap:                           # (from the last line to the next frame's first: the top's)
            orig = {X: [c15(c) for c in self.segs[X][0][2]] for X in ('P', 'Q')}
        cur = {X: list(v) for X, v in orig.items()}
        out = []
        self._evcols = {}
        for y in range(self.top, self.bot + 1):
            ws = []
            for X, pn in (('P', self.P), ('Q', self.Q)):
                sg = next((sg for sg in self.segs[X] if sg[0] <= y < sg[1]), None)
                want = orig[X] if sg is None else [c15(c) for c in sg[2]]
                ch = [i for i in range(4) if want[i] != cur[X][i]]
                if ch:
                    ws.append((pn, ch[0], want[ch[0]:ch[-1] + 1]))
                    cur[X] = want
            if ws:
                out.append((y, ws))
                self._evcols[y] = (list(cur['P']), list(cur['Q']))
        self.evs = out
        return out


SIGN_OBJ = 0x0F
SIGN_END = 0x1CE5ED                     # AniScr_3CE5ED: the sign at rest (two sprites, the first in front)


def sign_px(rom):
    """the signpost at rest: {(x, y from its object's place, down): 12-bit colour}"""
    out, o = {}, SIGN_END
    ents = []
    while rom.b[o] in (0x07, 0x0E):
        if rom.b[o] == 0x0E:
            ents.append((rom.u16(o + 2), rom.b[o + 1] & 1))
            o += 4
        else:
            o += 6
    for spr, slot in reversed(ents):
        pal = rom.palette(4 + slot)         # (objs.s: palettes 4 and 5)
        for k, v in sonic.sprite_px(rom, spr).items():
            out[k] = pal[v - 1] & 0xFFF
    return out
RES_LEVELS = (0, 2, 4, 6, 10)           # (the signpost acts checked so far; Sky Chase's camera is its own)
EV_LEN = 24
ACT_PID = 0x4D                          # (the ACT sprite's palette: TCard_SetAni, res.s rs_load)
HUD_TOP, ATTR_LINE, HUD_BOT = 32, 72, 128


def signpost(rom, lvlobjlist, index):
    """the act's signpost (Obj0F): (X, Y) or None"""
    o = rom.ptr(lvlobjlist + 4 * index)
    if o < 0:
        return None
    w, h = rom.b[o], rom.b[o + 1]
    seen = set()
    for k in range(w * h):
        off = rom.u16(o + 2 + 2 * k)
        if not off or off in seen:
            continue
        seen.add(off)
        p = o + 2 + off
        for j in range(rom.b[p + 1]):
            e = p + 2 + 10 * j
            if rom.b[e] == SIGN_OBJ:
                return rom.u16(e + 2), rom.u16(e + 4)
    return None


# the capsule acts' cameras at the results (measured in play: DoActClear's X, the boss arena's Y, which the
# one-way camera keeps while Sonic stands on the capsule; levels 3 and 5 when their bosses are in)
CAP_CAMS = {1: (5920, 550), 3: (5280, 740), 5: (5280, 1435)}


# (the boss acts' Y varies with the jumps of the fight, the camera one-way: from the act's clear on res.s rs_pull
# moves it here, a pixel or two a step)
# Knuckles' act (Aquatic Relix 2): the camera at his KO (Knux_LockCam holds X in [$18C0, $18D0], Y by the one-way
# camera at screen Y $7B; measured in play: the right end, where the fight mostly ends)
# Sky Chase: the camera stops at the level's right end (X width - 224), Y where TlsPln_ToEnd's plane holds
# it (measured in play, the original and the port alike); the plane has flown off (bo_off) before the results
BOSS_CAMS = {7: (6352, 497), 8: (3744, 107), 9: (4304, 230), 11: (3872, 230), 12: (880, 64)}
OUT_LEVELS = (9, 12)                     # (the card slides out again: TCardOut_Load)


def end_camera(rom, L, lvlobjlist, index):
    """the camera the act ends at (sign_end: the left limit = width - 224; Y where the signpost leaves it)"""
    if index in BOSS_CAMS:
        return BOSS_CAMS[index]
    if index in CAP_CAMS:
        assert CAP_CAMS[index][0] == L.lv['size_x'] * 32 - 224
        return CAP_CAMS[index]
    s = signpost(rom, lvlobjlist, index)
    if s is None or index not in RES_LEVELS:
        return None
    w, h = L.lv['size_x'] * 32, L.lv['size_y'] * 32
    return w - 224, h - 1 - (s[1] + 13) - 76


def gb_tile(rows):
    """an 8x8 tile of colour numbers in Game Boy form"""
    out = bytearray()
    for row in rows:
        lo = hi = 0
        for x, v in enumerate(row):
            lo |= (v & 1) << (7 - x)
            hi |= (v >> 1 & 1) << (7 - x)
        out += bytes([lo, hi])
    return bytes(out)


def line_events(recs, tr=False):
    """the colour lines' records with the HUD's and the digits' (res.s rsisr): the attributes' copy merged into a
    colour line's at 65-80 if any; the HUD's bottom; the digits' OAM jobs (kind 3: entries at most, one a line,
    and the phase: 0 from line 34 the HUD rows' entries, 1 from line 64 any) in the lines no other record needs"""
    lines = [r[0] for r in recs]
    near = [i for i, ln in enumerate(lines) if 65 <= ln <= 80]
    extra = [(ATTR_LINE, 1)] if not near else []
    if near:
        recs[near[0]][1] |= 0x10                # (kind 0 with the copy after the colours)
    extra.append((HUD_BOT, 2))
    for ln, kind in extra:
        r = bytearray(EV_LEN)
        r[0], r[1] = ln, kind
        recs.append(r)
    taken = sorted({r[0] for r in recs})
    # (digits from line 80: the jobs end before; the trial's rank from line 120: one more)
    for lo, hi, ph in () if tr == N5 else ((34, 47, 0), (64, 80, 1)) + (((97, 118, 1),) if tr else ()):
        pts = [lo] + [ln for ln in taken if lo < ln < hi] + [hi]
        for a, b in zip(pts, pts[1:]):
            if b - a - 2 >= 1:
                r = bytearray(EV_LEN)
                r[0], r[1], r[2], r[3] = a, 3, b - a - 2, ph
                recs.append(r)
    recs.sort(key=lambda r: (r[0], r[1] == 3, r[1]))         # (colours first: an OAM job takes its lines)
    end = bytearray(EV_LEN)
    end[0], end[1] = 0xFF, 0xFF
    recs.append(end)
    return recs


def pack(rom, L, index, lvlobjlist):
    """the act results' banks {relative bank: bytes} (src/res.s), or {} for an act without them. Bank 0:
    $4000 the header (states, pool, P, Q, camera x, y, events, the first saved row, rows, the digits' palette
    id, the act sprite's script); $4010 the bands (TCard_BandsIn: the first line, then delay, speed, X, lines);
    $4040 the line events (EV_LEN bytes: line - 1, kind (0 colours: then the palettes written (bit 0 P, bit 1
    Q), P's BCPS and 4 colours, Q's; 1 the attributes' copy, 2 the HUD's bottom, $FF the end)); $4200 the
    states (10 bytes: tiles' bank, address, uploads, their pool numbers' address, cells' address, the level's
    cells back); then the lists (cells: P's new ones, Q's, the level's back: see below)"""
    return make(rom, L, index, end_camera(rom, L, lvlobjlist, index), lvlobjlist)


def pack_trial(rom, L, index, lvlobjlist):
    """the same for the Trial Room's card: no numbers' tiles, no tally's tables; at $4028 (the way out's bands there) the
    places in the events ($4040 on) of TIME's white, which blinks (words, $FFFF the end)"""
    return make(rom, L, index, end_camera(rom, L, lvlobjlist, index), lvlobjlist, True, True)


def pack_n50(rom, L, index, lvlobjlist):
    """the same for NOT ENOUGH RINGS (tend.s te_n5): no bands, no numbers"""
    return make(rom, L, index, end_camera(rom, L, lvlobjlist, index), lvlobjlist, N5)


def bare(rom, index):
    """an act without pictures: bank 0 alone"""
    return make(rom, None, index, None, None)[0]


def make(rom, L, index, cam, lvlobjlist, tr=False, split=False):
    o = TCARD_PTS - ROM_BASE
    pl = p24(rom, o)
    digit_pid = dict(rom.pal_list(pl))[16 + NUM_PAL]
    # the digits use the font's colours 1 and 3 only: where the ACT sprite's palette ($4D, res.s rs_load) has the
    # same there, they share it (one object palette slot of the four, not two: the boss acts' objects keep theirs)
    used = {v for d in range(10) for row in rom.tile_px(rom.b[FONT + 16 * (0x30 + d):FONT + 16 * (0x30 + d) + 16])
            for v in row} - {0}
    dp, ap = rom.palette(digit_pid), rom.palette(ACT_PID)
    if all(dp[v - 1] & 0xFFF == ap[v - 1] & 0xFFF for v in used):
        digit_pid = ACT_PID
    ani = rom.b[LVL_ANI - ROM_BASE + index]
    script = ANI_TAB + rom.u16(ANI_TAB - ROM_BASE + 2 * ani)
    first, bands = bands_in(rom, tr is True)
    bb = bytes([first]) + b''.join(bytes(b) for b in bands)
    assert len(bb) <= 0x18
    bb = bb.ljust(0x18, b'\0') + (b'' if tr else b''.join(bytes(b) for b in bands_out(rom)))    # ($4028: the way out)
    assert len(bb) <= 0x2C
    # the time bonus tables (TCard_TimeLims to $FFFF, TCard_TimeBonus: bonus, step) at $43A0 / $43C0
    lims = bytearray()
    k = 0
    while True:
        v = rom.u16(TIME_LIMS - ROM_BASE + 2 * k)
        lims += v.to_bytes(2, 'little')
        k += 1
        if v == 0xFFFF:
            break
    assert len(lims) <= 0x20
    tbon = rom.b[TIME_BONUS - ROM_BASE:TIME_BONUS - ROM_BASE + 4 * (k - 1)]
    assert len(tbon) <= 0x40
    # the digits' tiles at $4400 (res.s rs_digs: 8x16 sprites, the font's tile and a blank one)
    dg = b''.join(gb_tile(rom.tile_px(rom.b[FONT + 16 * (0x30 + d):FONT + 16 * (0x30 + d) + 16]))
                  + bytes(16) for d in range(10))
    if tr:
        digit_pid, dg, lims, tbon = dict(rom.pal_list(TR_PALS - ROM_BASE))[16 + TR_PAL], b'', b'', b''
    if tr == N5:
        digit_pid = ACT_PID
    if cam is None:                             # (no picture: the numbers and the act sprite only)
        b0 = bytearray(0x4400)
        b0[0:16] = bytes([0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, digit_pid & 255, digit_pid >> 8, script & 255,
                          (script >> 8) & 255, 0])
        b0[0x10:0x10 + len(bb)] = bb
        recs = line_events([])
        b0[0x40:0x40 + EV_LEN * len(recs)] = b''.join(recs)
        b0[0x3A0:0x3A0 + len(lims)] = lims
        b0[0x3C0:0x3C0 + len(tbon)] = tbon
        return {0: bytes(b0[:0x400]) + dg}
    s = signpost(rom, lvlobjlist, index) if index in RES_LEVELS and tr != N5 else None  # (no sign there: objs.s)
    res = Results(rom, L, cam, s and (s[0] - cam[0], L.lv['size_y'] * 32 - 1 - cam[1] - s[1]), index in OUT_LEVELS and not tr, tr, split)
    res.build()
    res.tiles()
    sts = res.alloc()
    evs = res.events()
    assert max(len(st['cells']) for st in sts) <= 170, 'results: cells'
    assert len(res.rows) * 21 * 2 <= 0x800 and res.rows[-1] - res.rows[0] + 1 <= 24
    assert res.pool <= 256 and len(sts) <= 40, 'results: pool %d, states %d' % (res.pool, len(sts))
    if os.environ.get('SPA_RSTAT'): print('rstat pool', res.pool, max(len(s['ups']) for s in sts))
    # the line events with the HUD's: the attributes' copy merged into a colour line's at 65-80 if any
    recs = []
    for y, ws in evs:
        assert y - 1 > HUD_TOP and y - 1 < 143, 'results: event line %d' % y
        r = bytearray(EV_LEN)
        r[0] = y - 1
        for pn, i0, cols in ws:
            r[2] |= 1 << (0 if pn == res.P else 1)
        cur = res._evcols[y]
        for X in (0, 1):
            pn = (res.P, res.Q)[X]
            o = 3 + 9 * X
            r[o] = 0x80 | 8 * pn
            for i, v in enumerate(cur[X]):
                r[o + 1 + 2 * i:o + 3 + 2 * i] = bytes([v & 255, v >> 8])
        recs.append(r)
    recs = line_events(recs, tr)
    if len(recs) * EV_LEN > 0x1C0 and split:    # (no room for the split of TIME's colours)
        return make(rom, L, index, cam, lvlobjlist, tr)
    assert len(recs) * EV_LEN <= 0x1C0
    if tr is True:                              # (TIME's white, colour 1 of its line of palettes)
        w15 = res.c15(res.pal[TR_PAL][0])
        places = [EV_LEN * n + 4 + 2 * i | (0x8000 if r[0] + 1 >= TR_TIME[1] * 8 + 8 else 0) for n, r in enumerate(recs) if r[1] & 15 == 0 and r[2] & 1
                  and r[0] + 1 < TR_TIME[1] * 8 + 16 for i in range(4)
                  if res.time_seg[0] <= r[0] + 1 < res.time_seg[1] and r[4 + 2 * i] | r[5 + 2 * i] << 8 == w15]
        assert 1 <= len(places) <= 8, 'results: TIME'
        bb = bb[:0x18] + b''.join(bytes([v & 255, v >> 8]) for v in places) + b'\xff\xff'
    # the header
    rt = res.rows[0]
    nrows = res.rows[-1] - rt + 1
    b0 = bytearray(0x4000)
    cx, cy = cam
    b0[0x3C] = len(sts)                         # (with the way out's)
    b0[0:16] = bytes([res.nin, res.pool, res.P, res.Q, cx & 255, cx >> 8, cy & 255, cy >> 8, len(recs), rt, nrows,
                      digit_pid & 255, digit_pid >> 8, script & 255, (script >> 8) & 255, 0])
    b0[0x10:0x10 + len(bb)] = bb
    b0[0x40:0x40 + EV_LEN * len(recs)] = b''.join(recs)
    assert 0x200 + 10 * len(sts) <= 0x3A0
    b0[0x3A0:0x3A0 + len(lims)] = lims
    b0[0x3C0:0x3C0 + len(tbon)] = tbon
    b0[0x400:0x400 + len(dg)] = dg
    banks = {0: b0}
    used = {0: 0x400 + len(dg)}

    def put(blob, align=1):
        for k in sorted(used):
            a = -(-used[k] // align) * align
            if a + len(blob) <= 0x4000:
                break
        else:
            k = max(used) + 1
            banks[k] = bytearray(0x4000)
            used[k] = 0
            a = 0
        banks[k][a:a + len(blob)] = blob
        used[k] = a + len(blob)
        return k, 0x4000 + a
    lists, prev, ncl = [], {}, []
    for k, st in enumerate(sts):                # (the lists in bank 0: res.s reads them from there)
        # the cells that change from the state before (res.s rs_picd: never skipped), the mirror cell at the
        # record's camera: P's new ones (offset low, its page + 1 | $80 with letters, pool number; then a 0 page), Q's the same
        # (res.s rspq), then the level's cells back (offset low, page | $40 | its index's bit 8 << 5, the level's cell's index: res.s RS_SAVE)
        now = {(r, c): (X, slot, (r, c) in res.letters[k]) for (r, c), X, slot in st['cells']}
        grp = {'P': bytearray(), 'Q': bytearray(), 'L': bytearray()}
        for (r, c) in sorted(set(now) | set(prev)):
            off = ((cy >> 3) + r & 31) * 32 + ((cx >> 3) + c & 31)
            if (r, c) not in now:
                i = (r - rt) * 21 + c
                assert 0 <= i < 512 and c < 21, 'results: a level cell past the saved rows'
                grp['L'] += bytes([off & 255, off >> 8 | 0x40 | (i >> 8) << 5, i & 255])
            elif prev.get((r, c)) != now[(r, c)]:
                X, slot, lt = now[(r, c)]
                grp[X] += bytes([off & 255, (off >> 8) + 1 | (0x80 if lt else 0), slot])
        prev = now
        cl = grp['P'] + bytes(2) + grp['Q'] + bytes(2) + grp['L']
        assert len(grp['L']) // 3 <= 255, 'results: a picture of more than 255 level cells back'
        ncl.append(len(grp['L']) // 3)
        ub, ua = put(bytes(s for s, _ in st['ups']))
        cb, ca = put(bytes(cl))
        assert ub == 0 and cb == 0, 'results: the lists past bank 0'
        lists.append((ua, ca))
    # the palettes P, Q's own colours (RGB555) at $4390: the card taken down (res.s rs_gone) puts them back
    pals = L.pals + [L.pals[0]] * (8 - len(L.pals))
    for X, pn in enumerate((res.P, res.Q)):
        for i, c in enumerate((list(pals[pn]) + [pals[pn][0]] * 4)[:4]):
            f = lambda v: v * 2 + (v >> 3)
            v = f(c & 15) | f((c >> 4) & 15) << 5 | f((c >> 8) & 15) << 10
            b0[0x390 + 8 * X + 2 * i:0x392 + 8 * X + 2 * i] = bytes([v & 255, v >> 8])
    assert len(sts) <= 40
    # the digits' tiles go up after one picture's (res.s rs_ups): the one with the fewest runs of those well before the
    # first number shows
    first_num = next((k for k, (_, nx) in enumerate(res.scr) if any(x is not None for x in nx)), len(sts))
    dgs = min((k for k in range(1, max(2, min(first_num - 2, len(sts)))) if k < len(sts) and sts[k]['ups']),
              key=lambda k: len(sts[k]['ups']), default=0)
    b0[15] = 0xFF if tr else dgs
    dgs = None if tr else dgs
    for k, st in enumerate(sts):
        tiles = b''.join(b for _, b in st['ups']) + (dg if k == dgs else b'')
        tb, ta = put(tiles, 16) if tiles else (0, 0x4000)
        ua, ca = lists[k]
        assert len(st['ups']) + (10 if k == dgs else 0) <= 88, 'results: more than 88 runs (res.s RS_RUN, $DD00-$DDAF)'
        b0[0x200 + 10 * k:0x20A + 10 * k] = bytes([tb, ta & 255, ta >> 8, len(st['ups']), ua & 255, ua >> 8,
                                                   ca & 255, ca >> 8, ncl[k], 0])
    n = max(banks) + 1
    return {k: bytes(banks[k][:used[k]] if k == n - 1 else banks[k]) for k in range(n)}


def trial_text(rom):
    """tend.s: the ranks' names (RankList2, 8 letters each), the font: ASCII $20-$5F ($22, $27: the times' marks, letters
    $101 and $100), the high digits (letters $132 + d, their lower halves $10 on); TE_BLK the blink's white"""
    names = b''.join(rom.b[p24(rom, TR_NAMES - ROM_BASE + 4 * i) - ROM_BASE:][:9] for i in range(5))
    assert all(names[9 * i] == 4 for i in range(5)), 'results: the ranks\' names'
    names = b''.join(names[9 * i + 1:9 * i + 9] for i in range(5))

    def g(c):
        return gb_tile(rom.tile_px(rom.b[FONT + 16 * c:FONT + 16 * c + 16]))
    font = b''.join(g({0x22: 0x101, 0x27: 0x100}.get(c, c)) for c in range(0x20, 0x60))
    font += b''.join(g(0x132 + d) + g(0x142 + d) for d in range(10))
    bl = rom.palette(dict(rom.pal_list(TR_PALS - ROM_BASE))[16 + TR_PAL2])   # (the blink: also the ring's, 8)
    return {'TE_NAMES': names, 'TE_FONTD': font,
            **{'TE_PB%d' % (i + 1): Results.c15(c) for i, c in enumerate(bl)},
            **{'TE_PR%d' % (i + 1): Results.c15(c) for i, c in enumerate(rom.palette(8))},
            'TE_BLK': Results.c15(bl[0]), 'TE_BLK2': Results.c15(bl[1])}
