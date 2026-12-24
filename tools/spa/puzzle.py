"""Sonic Pocket Adventure (GBC port): the Puzzle Room's Build and View screens, made at build time from the user's ROM
(the original's puzzle.c: Puzzle_*, PuzHeld_*, PuzzView_*; the engine: src/puz.s).

Build has 17 pages: the stock's 11 (3 x 3 places) and the 6 boards (4 x 4 places, 240 pixels wide: the tabs, then the
board; the camera slides). A page is a 32 x 19 cell map without its parts, drawn with three BG palettes:
  0 the page's own colours (4: the board's dashes take its dark line's);  1 the torn strip beside the tabs;
  2 the tabs, rewritten line by line (their hues follow each other down the screen);
and 3-7 the parts' five hues at a time: a part's cells hold exactly the four colours of its hue (6 hues), a row at most
4 (3) hues, so before each row at most one palette takes the hue the five do not hold (src/puz.s pz_hues). The line by
line program is scr.s's (hc_*: a piece of code for each H-Blank), with a whole palette's write before each row whose
index and colours the engine patches; two copies ($D000, $D800) for the page shown and the next one."""
import struct
from collections import Counter

import sonic
from screens import (rgb555, Composer, HC_EXIT, HC_ORG, HC_SHE, HC_SHP, HC_VEC, HC_W, blend, obj_pal)

BASE = 0x200000
STOCK_PAL, BOARD_PAL, PAL_LST = 0x1D5C81, 0x1D5C97, 0x1D5CAB    # Puzzle_StockPal, _BoardPal, _PalLst (the slots')
STOCK_TILES, STOCK_MAP = 0x056E9A, 0x05F968                     # Puzzle_StockSet: at $13F; plane 2 (2, 0)
BOARD_TILES, BOARD_MAP = 0x05755C, 0x06038C                     # Puzzle_BoardSet: at $13F; plane 2 (8, 0)
TABS_L, TABS_R, BOARD_PALS = 0x1D5D21, 0x1D5D63, 0x1D5CE5       # Puzzle_TabsL / R, off_3D5CE5
MAP_S, MAP_B = 0x1D5A9A, 0x1D5ABE                               # Puzzle_SlotMap1 / 2
HELD_PAL, PIC_LANG = 0x1D5CCD, 0x1D5D87                         # Puzzle_HeldPal, _PicLang (6 a language set)
OFS1, OFS2, TMAPS = 0x1D5D93, 0x1D5F13, 0x1D6093                # PuzParts_Ofs1 (sprites) / Ofs2 (tiles) / TMaps
CUR_S, CUR_B = 0x1D5AFE, 0x1D5BB4                               # the cursor's places: stock, boards
ARROW_B, ARROW_T, EXIT_S, EXIT_B = 0x0608B4, 0x0608C4, 0x05FFA4, 0x0608F0   # TMap_*: on the board / the tabs; pressed
SPR_HAND, SPR_FRAME, PAL_HAND = 0x3462, 0x347C, 0x2C7           # AniScr_3D5C6C, _3D5C7D
V_SET, V_PICS, V_PICIDX = 0x1E4649, 0x1E4694, 0x1E4688          # PuzzView_Set, _Pics, _PicIdx
V_SPRIDX, V_SPRS, V_BLANK = 0x1E46E5, 0x1E46F1, 0x060930        # _SprIdx, _Sprs; TMap_260930
NSTOCK, NBOARD = 11, 6
TOP = 6                                     # the NGPC line on the screen's first (152 lines; the rest: margins)
ROWS_S, ROWS_B = (52, 92), (48, 80, 112)    # the NGPC lines before which the next row's hue goes in
BUF2 = 0x800                                # the second program's distance
POOL_T, POOL_S = 128, 224                   # the parts' tiles: 16 each, from these on (the boards', the stock's)
HELD_T = 80                                 # a held part's tiles in its record (592 bytes)
HELD_BACK = 0


def p24(rom, a):
    return (rom.u16(a) | rom.b[a + 2] << 16) - BASE


def d0(a, b):
    return sum((((a >> s) & 15) - ((b >> s) & 15)) ** 2 for s in (0, 4, 8))


def page_px(rom, v, p):
    """the page's 256 x 152 pixels (12-bit colours) without parts; v 0 stock, 1 boards; and its variants' cells:
    {name: (cx, cy, w, h, pixels function)}"""
    def make(dx, arrow=None, press=False):
        c = Composer(rom, backdrop=0x777)
        c.load_pals(PAL_LST)
        if v == 0:
            c.load_pals(STOCK_PAL)
            c.load_tiles(STOCK_TILES, 0x13F)
            c.plane(2, STOCK_MAP, 2, 0, w=20, h=19)
            t, cx, w1 = TABS_L + 6 * p, 0, 3
            if press:
                c.plane(2, EXIT_S, 13, 17, w=6, h=2)
        else:
            c.load_pals(BOARD_PAL)
            c.load_pals(rom.u32(BOARD_PALS + 4 * p) - BASE)
            c.load_tiles(BOARD_TILES, 0x13F)
            c.plane(2, BOARD_MAP, 8, 0, w=22, h=19, dx=dx)
            t, cx, w1 = TABS_R + 6 * p, 6, 4
            c.plane(2, arrow or ARROW_T, 10, 8, w=2, h=3, dx=dx)
            if press:
                c.plane(2, EXIT_B, 23, 17, w=6, h=2, dx=dx)
        c.plane(2, p24(rom, t), cx, 0, w=2, h=20, dx=dx)
        c.plane(1, p24(rom, t + 3), cx, 0, w=w1, h=20, dx=dx)
        return c

    def full(**k):
        a = make(0, **k)
        if v == 0:
            return [[a.pixel(x, y) & 0xFFF for x in range(160)] for y in range(152)]
        b = make(-80, **k)
        return [[a.pixel(x, y) & 0xFFF for x in range(160)] + [b.pixel(x, y) & 0xFFF for x in range(80, 160)]
                for y in range(152)]
    out = {'base': full(), 'exit': full(press=True)}
    if v:
        out['arrow'] = full(arrow=ARROW_B)
    return out


def region(v, cx):
    """the BG palette of the page's column"""
    if v == 0:
        return 2 if cx == 0 else 1 if cx < 3 else 0
    return 2 if cx < 8 else 1 if cx < 10 else 0


def line4(px):
    """a line's pixels in at most 4 colours: the least used to the nearest"""
    cnt = Counter(px)
    while len(cnt) > 4:
        c = min(cnt, key=lambda k: (cnt[k], k))
        n = min((k for k in cnt if k != c), key=lambda k: d0(k, c))
        px = [n if q == c else q for q in px]
        cnt = Counter(px)
    return px


class Page:
    def __init__(self, rom, v, p, tid, tiles):
        self.v, self.p = v, p
        px = page_px(rom, v, p)
        W = 20 if v == 0 else 30
        # palette 0: the page's colours; a board's darkest shares the entry of the second (its dashes): the
        # dashes' over the lines that have them (the left edge's too), the darkest above and below
        c0 = Counter(c for r in px['base'][TOP:TOP + 144] for x, c in enumerate(r) if region(v, x // 8) == 0)
        c0 += Counter(c for r in px['exit'][TOP:TOP + 144] for x, c in enumerate(r) if region(v, x // 8) == 0)
        lum = lambda c: (c & 15) * 3 + (c >> 4 & 15) * 6 + (c >> 8)
        cols = sorted(c0, key=lum)
        self.as_ = {}
        swap = None
        if len(cols) == 5:
            swap = cols[:2]
            self.as_[cols[1]] = cols[0]
            del cols[1]
        assert len(cols) <= 4, (v, p, ['%03X' % c for c in cols])
        c1 = sorted({c for r in px['base'][TOP:TOP + 144] for x, c in enumerate(r) if region(v, x // 8) == 1},
                    key=lambda c: (c in c0, lum(c)))          # (the page's own last: the same tiles for every hue)
        assert len(c1) <= 4, (v, p, ['%03X' % c for c in c1])
        self.pal0, self.pal1 = (cols + [0] * 4)[:4], (c1 + [0] * 4)[:4]
        # palette 2 down the screen (lines TOP ..)
        x0, x1 = (0, 8) if v == 0 else (40, 64)
        tab = [line4(px['base'][min(y + TOP, 151)][x0:x1]) for y in range(144)]
        need = [frozenset(t) for t in tab]
        self.tabl = tab
        ent, last, fresh, self.init, loads = [None] * 4, [-1] * 4, [True] * 4, [0] * 4, []

        def nextuse(c, y):
            return next((yy for yy in range(y, 144) if c in need[yy]), 999)
        shade = {c: i for n in list(range(0x2C1, 0x2C7)) for i, c in enumerate(rom.palette(n))}
        for d, pid in (rom.pal_list(PAL_LST) + (rom.pal_list(BOARD_PAL) if v else [])):
            for i, c in enumerate(rom.palette(pid)):
                shade.setdefault(c, i)
        role = lambda c: 3 if c == 0x777 else shade.get(c, 0)
        self.state = []
        for y in range(144):
            for c in sorted(need[y], key=lum):
                if c in ent:
                    continue
                e = role(c)                         # (its shade's own entry when free: the same tiles for every tab)
                if ent[e] in need[y]:
                    e = max((e for e in range(4) if ent[e] not in need[y]),
                            key=lambda e: (1000 if ent[e] is None else nextuse(ent[e], y), -e))
                if fresh[e]:
                    self.init[e] = c
                else:
                    loads.append((y, last[e] + 1, e, c))
                ent[e], fresh[e] = c, False
            for e in range(4):
                if ent[e] in need[y]:
                    last[e] = y
            self.state.append(list(ent))
        # the loads' H-Blanks: before their line, not in a row's
        self.rows = [y - TOP for y in (ROWS_S if v == 0 else ROWS_B)]
        self.prog, pend = [[] for _ in range(145)], sorted(loads)
        for b in range(1, 144):
            sel = []
            if b not in self.rows:
                sel = [ld for ld in pend if ld[1] <= b][:6]
            self.prog[b] = [(e, c) for _, _, e, c in sel]
            pend = [ld for ld in pend if ld not in sel]
            assert not any(ld[0] <= b for ld in pend), ('a tab colour late', v, p, b)
        if swap:
            dl = [y for y in range(144) if swap[1] in [c for n in ('base', 'arrow')
                  for x, c in enumerate(px[n][y + TOP]) if region(v, x // 8) == 0]]
            free = lambda b: b not in self.rows and len(self.prog[b]) < 6
            top = next(b for b in range(dl[0], 0, -1) if free(b)) if dl[0] else 0
            bot = next(b for b in range(dl[-1] + 1, 144) if free(b))
            assert top >= dl[0] - 1 and bot <= dl[-1] + 2, (top, bot, dl[0], dl[-1])
            if top:
                self.prog[top].append((-8, swap[1]))
            else:
                self.pal0[0] = swap[1]
            self.prog[bot].append((-8, swap[0]))
            self.dash = top, bot
        # the cells
        self.tid, self.tiles = tid, tiles
        self.px = px
        self.map = [[self.cell('base', cx, cy) if cx < W else self.map0(cx) for cx in range(32)] for cy in range(19)]

        def patch(name):
            d = [(cy, cx, self.cell(name, cx, cy)) for cy in range(19) for cx in range(W)
                 if any(px[name][8 * cy + y][8 * cx + x] != px['base'][8 * cy + y][8 * cx + x]
                        for y in range(8) for x in range(8) if 8 * cy + y < 152)]
            return d
        self.exit = patch('exit')
        self.arrow = patch('arrow') if v else []

    def map0(self, cx):
        return (0, 0)

    def cell(self, name, cx, cy):
        s = region(self.v, cx)
        rows = []
        for y in range(8 * cy, 8 * cy + 8):
            if not TOP <= y < TOP + 144:                # (off the screen)
                rows.append((0,) * 8)
                continue
            r = self.px[name][y][8 * cx:8 * cx + 8]
            if s == 2:
                q = min(max(y - TOP, 0), 143)
                pal = self.state[q]
                if TOP <= y < TOP + 144:
                    m = {}
                    o = self.px[name][y][0:8] if self.v == 0 else self.px[name][y][40:64]
                    for a, b in zip(o, self.tabl[q]):
                        m[a] = b
                    r = [m.get(c, c) for c in r]
            else:
                pal = (self.pal0, self.pal1)[s]
                r = [self.as_.get(c, c) for c in r]
            pal = [0xFFF if c is None else c for c in pal]
            rows.append(tuple(pal.index(c) if c in pal else pal.index(min(pal, key=lambda k: d0(k, c))) for c in r))
        rows = tuple(rows)
        fx = tuple(r[::-1] for r in rows)
        if rows in self.tid:
            n, fl = self.tid[rows], 0
        elif fx in self.tid:
            n, fl = self.tid[fx], 0x20
        else:
            n, fl = len(self.tiles), 0
            self.tid[rows] = n
            self.tiles.append(rows)
        return (n & 255 ^ 0x80, s | fl | (8 if n >= 256 else 0))

    def program(self, org):
        """(the V-Blank's start: 67 bytes, the pieces, the rows' index bytes' offsets, the colours' low bytes'
        offsets), the pieces at org"""
        VEC = HC_VEC + 10
        V1 = [(VEC + 1) & 255, (VEC + 1) >> 8]
        lb = [b for b in range(1, 144) if self.prog[b] or b in self.rows]

        def runs(b):
            out = []
            for e, c in sorted(self.prog[b]):
                if out and out[-1][0] + len(out[-1][1]) == e:
                    out[-1][1].append(c)
                else:
                    out.append((e, [c]))
            return [(8 + e, cs) for e, cs in out]

        def first(k):
            nx = next((x for x in lb if x > k), None)
            return 0x80 | (0 if nx is None or nx in self.rows else runs(nx)[0][0] * 2)

        def piece(b, n, far):
            if b == 144:
                return bytes([0xC3, HC_EXIT & 255, HC_EXIT >> 8]), [], None
            c, st, ix = bytearray(), [], None
            row = b in self.rows
            rs = [(12, [0] * 4)] if row else runs(b)
            if rs:
                c += bytes([0xE5, 0x21, 0x69, 0xFF])
                for i, (ad, cs) in enumerate(rs):
                    if i or row:
                        if row:
                            ix = len(c) + 1
                        c += bytes([0x3E, 0x80 | ad * 2, 0xE0, 0x68])
                    for col in cs:
                        v = rgb555(col)
                        st.append(len(c) + 1)
                        c += bytes([0x36, v & 255, 0x36, v >> 8])
                assert 5 + 6 * sum(len(cs) for _, cs in rs) + 5 * len(rs) <= HC_W
                if any(x > b for x in lb):
                    c += bytes([0x3E, first(b), 0xE0, 0x68])
            if far:
                c += bytes([0x3E, n >> 8, 0xEA] + V1)
            t = HC_SHP if rs else HC_SHE
            return bytes(c + bytes([0x3E, n & 255, 0xC3, t & 255, t >> 8])), st, ix
        far = set()
        while True:
            addr, pos = {}, org
            for b in range(1, 145):
                addr[b] = pos
                pos += len(piece(b, 0, b in far)[0])
            new = far | {b for b in range(1, 144) if addr[b + 1] >> 8 != addr[b] >> 8}
            if new == far:
                break
            far = new
        img, sites, idx = bytearray(), [], []
        for b in range(1, 145):
            c, st, ix = piece(b, addr.get(b + 1, 0), b in far)
            sites += [len(img) + s for s in st]
            if ix is not None:
                idx.append(len(img) + ix)
            img += c
        assert len(img) <= BUF2, len(img)
        start = b''.join(struct.pack('<H', rgb555(c or 0)) for c in self.pal0 + self.pal1 + self.init + [0] * 20)
        start += bytes([first(0), addr[1] & 255, addr[1] >> 8])
        return start, bytes(img), idx, sites


def tile_bytes(t):
    return b''.join(bytes([sum((v & 1) << (7 - x) for x, v in enumerate(r)),
                           sum((v >> 1 & 1) << (7 - x) for x, v in enumerate(r))]) for r in t)


def parts(rom):
    """each part (0-95; its picture by the English table): its 32 x 32 indices on the board (0 the hue's dark one,
    1-3 its shades) and as the held sprite"""
    lang = rom.b[PIC_LANG + 6:PIC_LANG + 12]
    out = []
    for p in range(96):
        q = lang[p >> 4] * 16 + (p & 15)
        t = rom.tile_data(p24(rom, OFS2 + 3 * q)) + [[[0] * 8] * 8] * 16
        o = p24(rom, TMAPS + 3 * q) + 4
        bg = [[0] * 32 for _ in range(32)]
        for i in range(16):
            e = rom.u16(o + 2 * i)
            for y in range(8):
                for x in range(8):
                    bg[8 * (i // 4) + y][8 * (i % 4) + x] = \
                        t[e & 0x1FF][7 - y if e & 0x4000 else y][7 - x if e & 0x8000 else x]
        sp = [[0] * 32 for _ in range(32)]
        for n, dx, dy in sonic.sprite_list(rom, p24(rom, OFS1 + 3 * q)):
            tp = rom.tile_px(rom.b[sonic.SPR_TILES + 16 * n:sonic.SPR_TILES + 16 * n + 16])
            for y in range(8):
                for x in range(8):
                    if tp[y][x]:
                        sp[dy + 26 + y][dx + 18 + x] = tp[y][x]
        out.append((bg, sp))
    return out


HELD_SETS = [(1, 2, 3), (0, 2, 3), (0, 1, 3), (0, 1, 2)]        # a held part's OBJ palettes: which of its hue's colours


def held(sp, tile0):
    """a held part's 8 x 16 cells [(dy, dx, tile, palette 1-4)] (from the hand's place), their tiles, the most on a
    line"""
    cells = []
    for cy in range(2):
        for cx in range(4):
            cell = [[sp[16 * cy + y][8 * cx + x] for x in range(8)] for y in range(16)]
            left = {c for r in cell for c in r}
            for k in ((0,), (1,), (2,), (3,), (0, 1)):              # (four colours: two sprites)
                if left <= set().union(*(HELD_SETS[i] for i in k)):
                    break
            for i in k:
                s = [c for c in HELD_SETS[i] if c in left]
                rows = [[HELD_SETS[i].index(c) + 1 if c in s else 0 for c in r] for r in cell]
                left -= set(s)
                cells.append((16 * cy - 26, 8 * cx - 18, i, rows))
    line = max(Counter(dy for dy, *_ in cells).values())
    tb, out = bytearray(), []
    for dy, dx, p, rows in cells:
        t = bytes(sonic.gb_rows(rows))
        at = next((i for i in range(0, len(tb), 32) if tb[i:i + 32] == t), None)
        if at is None:
            at = len(tb)
            tb += t
        out.append((dy, dx, tile0 + at // 16, 1 + p))
    return out, bytes(tb), line


def pal_tile_set(rom, c, o):
    """CopyPalTileSet: a palette list, then tile blocks, each with its tile maps"""
    c.load_pals(p24(rom, o))
    o += 3
    while rom.u16(o) != 0xFFFF:
        c.load_tiles(p24(rom, o), rom.u16(o + 3))
        o += 5
        while rom.u16(o) != 0xFFFF:
            d = rom.u16(o + 3)
            a = (d & 0x7FF) // 2
            c.plane(1 if d < 0x9800 else 2, p24(rom, o), a % 32, a // 32, w=rom.b[o + 5], h=rom.b[o + 6])
            o += 7
        o += 2


def view_canvas(rom, pic, done):
    """the viewer's screen with picture pic, finished or not (PuzzView_DrwPic; the English pictures)"""
    c = Composer(rom, backdrop=0)
    pal_tile_set(rom, c, V_SET)
    e = V_PICS + 9 * rom.b[V_PICIDX + 6 + pic]
    if not done:
        c.load_pals(p24(rom, e + 6))
        full = Composer(rom, backdrop=0)                        # (its cells from the block's column 4, row 17: blank)
        full.tiles, full.lines = c.tiles, c.lines
        full.plane(2, V_BLANK)
        for y in range(152):
            for x in range(160):
                c.p2[y][x] = full.p2[y][x]
        return c
    c.load_tiles(p24(rom, e), 0x14E)
    c.load_pals(p24(rom, e + 6))
    c.plane(2, V_BLANK)
    c.clear(2, 4, 17, 12, 2)
    c.plane(2, p24(rom, e + 3), 4, 17, w=12, h=2)
    s = p24(rom, V_SPRS + 3 * rom.b[V_SPRIDX + 6 + pic])
    pal_tile_set(rom, c, p24(rom, s))
    n, s = rom.b[s + 3], s + 4
    subs = [(p24(rom, s + 5 * i), rom.u16(s + 5 * i + 3)) for i in range(n)]
    for o, pid in reversed(subs):                               # (the first on top)
        c.sprite(o, 80, 136, pid)
    return c


def view_screens(rom):
    """the 12 screens (scr.s scr_load): the 6 pictures, then their empty frames; the pictures with the places of
    their programs' colours (hcp, for the fades)"""
    out = []
    for k in range(12):
        c = view_canvas(rom, k % 6, k < 6)
        rows = Composer.fit_rows([c])
        d = c.build_hc(rows=rows, states=(lambda v: 0x000, lambda v: 0xFFF))
        nh, n = struct.unpack_from('<BH', d['hcp'])
        d['sites'] = d['hcp'][3 + 2 * nh:]
        assert n < 224 and len(d['hc']) - 67 <= 0xC00, (k, n, len(d['hc']))
        for x in ('hcp', 'hcv', 'hcl'):
            del d[x]
        out.append(d)
    return out


def cut(px, x0, y0, tile0, tb):
    """pixels {(x, y): index} as 8 x 16 cells on the grid from (x0, y0): [(dy, dx, tile)], their tiles onto tb"""
    d = {}
    for (x, y), v in px.items():
        d.setdefault(((y - y0) // 16, (x - x0) // 8), {})[(x - x0) % 8, (y - y0) % 16] = v
    out = []
    for (cy, cx), c in sorted(d.items()):
        out.append((y0 + 16 * cy, x0 + 8 * cx, tile0 + len(tb) // 16))
        tb += sonic.gb_rows([[c.get((x, y), 0) for x in range(8)] for y in range(16)])
    return out


INFO, SITES, PROG = 1350, 1440, 1552        # a page's data: the map (608) and its attributes, the starts (67 x 2), ...


def build(rom):
    """what build.py packs: see src/puz.s"""
    pages, sets = [], []
    for v, n in ((0, NSTOCK), (1, NBOARD)):
        tid, tiles = {}, []
        ps = [Page(rom, v, p, tid, tiles) for p in range(n)]
        sets.append(b''.join(map(tile_bytes, tiles)))
        assert len(tiles) <= (POOL_S, POOL_T)[v], (v, len(tiles))
        for g in ps:
            m = b''.join(bytes(c[k] for r in g.map for c in r) for k in (0, 1))
            sa, a, idx, sites = g.program(HC_ORG)
            sb, b, i2, s2 = g.program(HC_ORG + BUF2)
            assert len(a) == len(b) and idx == i2 and sites == s2 and len(sites) <= 56
            pad = (-len(a)) % 4
            cells = lambda c, k: b''.join(struct.pack('<HBB', cy * 32 + cx, *t) for cy, cx, t in c).ljust(4 * k, b'\0')
            assert len(g.exit) == 12 and len(g.arrow) == (0, 6)[v]
            info = struct.pack('<HBB3H', len(a) + pad, len(sites), len(idx), *(idx + [0] * 3)[:3]) + \
                cells(g.exit, 12) + cells(g.arrow, 6)
            d = (m + sa + sb + info).ljust(SITES, b'\0') + b''.join(struct.pack('<H', HC_ORG + s) for s in sites)
            assert len(m + sa + sb) == INFO and len(info) <= SITES - INFO
            pages.append(d.ljust(PROG, b'\0') + a + bytes(pad) + b + bytes(pad))
    pp = parts(rom)
    chunks = [b''.join(b''.join(tile_bytes([r[8 * cx:8 * cx + 8] for r in bg[8 * cy:8 * cy + 8]])
                                for cy in range(4) for cx in range(4)) for bg, _ in pp[k:k + 64]) for k in (0, 64)]
    obj = bytearray()
    hand = []
    for dy, dx, rows in sonic.sprite_cells(rom, SPR_HAND):
        hand.append((dy, dx, len(obj) // 16))
        obj += sonic.gb_rows(rows)
    fpx = {}
    for n, dx, dy in sonic.sprite_list(rom, SPR_FRAME):
        tp = rom.tile_px(rom.b[sonic.SPR_TILES + 16 * n:sonic.SPR_TILES + 16 * n + 16])
        for y in range(8):
            for x in range(8):
                if tp[y][x] and not (-18 <= dx + x < 14 and -26 <= dy + y < 6):      # (round the part, not under it)
                    fpx[dx + x, dy + y] = tp[y][x]
    xs = [x for x, _ in fpx]
    frame = cut({k: v for k, v in fpx.items() if k[1] < -26}, min(xs), -42, 0, obj)
    frame += cut({k: v for k, v in fpx.items() if k[1] >= 6}, min(xs), 6, 0, obj)
    frame += cut({k: v for k, v in fpx.items() if k[0] < -18 and -26 <= k[1] < 6}, -26, -26, 0, obj)
    frame += cut({k: v for k, v in fpx.items() if k[0] >= 14 and -26 <= k[1] < 6}, 14, -26, 0, obj)
    assert len(obj) <= 64 * 16
    recs = []
    for _, sp in pp:
        cells, tb, line = held(sp, 64)
        r = bytes([len(cells), len(tb) // 16] + [q & 255 for dy, dx, t, p in cells for q in (dy + 10, dx + 8, t, p)])
        assert len(r) <= HELD_T
        recs.append(r.ljust(HELD_T, b'\0') + tb.ljust(512, b'\0'))
    hues = [[rom.palette(rom.u16(HELD_PAL + 4 * h + 2))[HELD_BACK]] + rom.palette(rom.u16(HELD_PAL + 4 * h))
            for h in range(6)]
    pal = lambda cs: b''.join(struct.pack('<H', rgb555(c)) for c in cs)
    slots = b''.join(struct.pack('<H', (m & 0x3F) // 2 + (m >> 6) * 32)
                     for o, n in ((MAP_S, 9), (MAP_B, 16)) for m in [rom.u32(o + 4 * i) for i in range(n)])
    cur = [b''.join(rom.b[o + rom.u16(o + 2 * i):o + rom.u16(o + 2 * i) + 6] for i in range(n))
           for o, n in ((CUR_S, 17 + NSTOCK), (CUR_B, 17 + NBOARD))]
    f = lambda v: v * 2 + (v >> 3)                      # the fades' levels: to black 0-15, to white 1-15
    fade = b''.join(bytes(f(max(0, (v >> 1) + k - 15)) for v in range(32)) for k in range(16)) + \
        b''.join(bytes(f(min(15, (v >> 1) + k)) for v in range(32)) for k in range(1, 16))
    blend_ = b''.join(b''.join(struct.pack('<H', rgb555(c & 0xFFF)) for h in hues
                               for c in blend(rom, h, [0xFFF] * 4, min(255, 10 * k) if 10 * k < 240 else 255))
                      for k in range(1, 25))            # (Puzzle_FadePals: 10 a step, the end at 240)
    cells = lambda cs: bytes([len(cs)] + [q & 255 for dy, dx, t in cs for q in (dy + 10, dx + 8, t, 0)])
    return dict(pages=pages, sets=sets, chunks=chunks, held=recs, obj=bytes(obj), hand=cells(hand), frame=cells(frame),
                hues=b''.join(pal(h) for h in hues), slots=slots, cur=cur,
                hpal=b''.join(pal([0] + [h[i] for i in s]) for h in hues for s in HELD_SETS),
                cpal=obj_pal(rom, PAL_HAND), fade=fade, blend=blend_)
