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


# per-line palettes (build_hc; scr.s): the program's place in WRAM, the entry in fixed RAM, the exits
# (scr.s hc_stub, copied to HC_RAM), the cycles of palette writes an H-Blank has room for
HC_ORG, HC_VEC, HC_RAM = 0xD000, 0xC0A4, 0xC980
HC_EXIT, HC_EXS = HC_RAM, HC_RAM + 6
HC_FIRST = HC_ORG + 78                         # (the first H-Blank's piece)
HC_W = 96                                      # (SameBoy: writes reach line drawing from about 118 on)


class Composer:
    """one screen: the planes' pixels (12-bit colours, None = transparent) on a 160 x 152 canvas.
    Palette lines listed in anim (a highlight, a blend: their colours change at run time) tag their
    pixels (colour | (line + 1) << 12): the packing keeps them apart from every other line's, so a
    palette state (build: states) can recolour them alone"""

    def __init__(self, rom, backdrop=0, anim=()):
        self.rom = rom
        self.tiles = {}                             # VRAM tile number -> 8x8 indices
        self.lines = {}                             # palette line (0-63) -> 3 colours
        self.p1 = [[None] * 160 for _ in range(152)]
        self.p2 = [[None] * 160 for _ in range(152)]
        self.anim = set(anim)
        self.backdrop = self._tag(backdrop, 48)

    def _tag(self, c, line):
        return c | (line + 1) << 12 if line in self.anim else c

    def load_tiles(self, o, base=0):
        for i, t in enumerate(self.rom.tile_data(o)):
            self.tiles[base + i] = t

    def load_pals(self, o):
        for d, pid in self.rom.pal_list(o):
            if d == 48:
                self.backdrop = self._tag(self.rom.palette(pid)[0], 48)
            self.lines[d] = self.rom.palette(pid)

    def set_pal(self, line, pid):
        self.lines[line] = self.rom.palette(pid)

    def clear(self, n, cx0, cy0, w, h):
        """cells of plane n made empty (FillTileMap with the blank tile $1FF)"""
        dst = self.p1 if n == 1 else self.p2
        for y in range(cy0 * 8, min(152, (cy0 + h) * 8)):
            for x in range(cx0 * 8, min(160, (cx0 + w) * 8)):
                dst[y][x] = None

    def plane(self, n, o, cx0=0, cy0=0, dy=0, dx=0, w=None, h=None):
        """tile map block o into plane n (1 / 2) from cell (cx0, cy0), dy / dx pixels down / right
        (CopyTileMapBlk: its first h rows, w columns)"""
        m = tmap(self.rom, o)
        m = [r[:w] for r in m[:h]]
        dst, base = (self.p1, 16) if n == 1 else (self.p2, 32)
        for cy, row in enumerate(m):
            for cx, e in enumerate(row):
                X, Y = (cx0 + cx) * 8 + dx, (cy0 + cy) * 8 + dy
                t = self.tiles.get(e & 0x1FF)
                if t is None or X >= 160 or Y >= 152:
                    continue
                line = base + ((e >> 9) & 15)
                pal = self.lines.get(line)
                for y in range(8):
                    for x in range(8):
                        sy = 7 - y if e & 0x4000 else y
                        sx = 7 - x if e & 0x8000 else x
                        v = t[sy][sx]
                        if v and pal and 0 <= Y + y < 152 and 0 <= X + x < 160:
                            dst[Y + y][X + x] = self._tag(pal[v - 1], line)

    def sprite(self, o, x, y, pid, plane=1, line=None):
        """a sprite frame (collection offset o) at (x, y) drawn into a plane, palette pid (its line,
        for a palette state, when given)"""
        pal = self.rom.palette(pid)
        dst = self.p1 if plane == 1 else self.p2
        for t, dx, dy in sonic.sprite_list(self.rom, o):
            tp = self.rom.tile_px(self.rom.b[sonic.SPR_TILES + 16 * t:sonic.SPR_TILES + 16 * t + 16])
            for yy in range(8):
                for xx in range(8):
                    v = tp[yy][xx]
                    X, Y = x + dx + xx, y + dy + yy
                    if v and 0 <= X < 160 and 0 <= Y < 152:
                        dst[Y][X] = self._tag(pal[v - 1], line) if line is not None else pal[v - 1]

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
        c.lines = dict(self.lines)
        return c

    @staticmethod
    def fit_rows(canvases, h=152):
        """the 144 of h lines kept: the h - 144 lines most like the line above them (in every canvas)
        left out, so nothing is cut (152 NGPC lines on the 144 of the GBC)"""
        if h <= 144:
            return list(range(h))
        sc = []
        for y in range(1, h):
            d = sum(1 for cv in canvases for x in range(160) if cv.pixel(x, y) != cv.pixel(x, y - 1))
            sc.append((d, y))
        drop = {y for _, y in sorted(sc)[:h - 144]}
        return [y for y in range(h) if y not in drop]

    def build_groups(self, groups, rows=None, states=()):
        """a screen whose parts (groups) each have states: groups = [[apply(canvas), ...], ...]
        (state 0 the composed one). For each GBC row, the groups touching it and a variant of the
        row for every combination of their states (all packed with the screen). -> build()'s dict,
        rowvars: [(row, [(group, multiplier)], [map row + attribute row of each combination])]"""
        from itertools import product
        one = []
        for g in groups:
            cs = []
            for f in g:
                c = self.copy()
                f(c)
                cs.append(c)
            one.append(cs)
        rows = rows or Composer.fit_rows([self] + [c for cs in one for c in cs])

        def rowpx(c, r):
            return [c.pixel(x, rows[8 * r + y]) for y in range(8) for x in range(160)]
        basepx = [rowpx(self, r) for r in range(18)]
        touch = [[gi for gi, cs in enumerate(one) if any(rowpx(c, r) != basepx[r] for c in cs[1:])]
                 for r in range(18)]
        combos, canv = [], []
        for r in range(18):
            gs = touch[r]
            if not gs:
                continue
            lst = []
            for st in product(*[range(len(groups[g])) for g in reversed(gs)]):
                st = st[::-1]                       # (the first group's state varies fastest)
                c = self.copy()
                for g, k in zip(gs, st):
                    groups[g][k](c)
                lst.append(len(canv))
                canv.append(c)
            combos.append((r, gs, lst))
        d = self.build(variants=tuple(canv), states=states, rows=rows)
        maps = d['maps']
        out = []
        for r, gs, lst in combos:
            mult, m = [], 1
            for g in gs:
                mult.append((g, m))
                m *= len(groups[g])
            data = b''.join(maps[1 + i][r * 20:r * 20 + 20] + maps[1 + i][360 + r * 20:360 + r * 20 + 20]
                            for i in lst)
            out.append((r, mult, data))
        d['maps'] = [maps[0]]
        d['rowvars'] = out
        return d

    def build(self, y0=0, variants=(), states=(), rows=None):
        """the GBC background of lines y0 .. y0 + 143 (or of the 144 NGPC lines in rows) and of the
        other canvases, variants: one tile set and palette set for all; a map / attributes for each.
        states: palette states ({line: 3 colours}; the first, {}, the composed one): 64 bytes of
        BG palettes each, the animated lines' colours replaced"""
        rows = rows or list(range(y0, y0 + 144))
        bg = _Bg()
        allkeys = []
        for cv in (self,) + tuple(variants):
            keys = []
            for cy in range(18):
                for cx in range(20):
                    px = tuple(tuple(cv.pixel(cx * 8 + x, rows[cy * 8 + y]) for x in range(8))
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
        base = {ln: list(cs) for ln, cs in self.lines.items()}
        base[48] = [self.backdrop & 0xFFF] * 3
        out_states = []
        for st in (({},) + tuple(states)):
            pals = bytearray()
            for i in range(8):
                pal = bg.pals[i] if i < len(bg.pals) else [0]
                pal = (list(pal) + [pal[-1]] * 4)[:4]
                for c in pal:
                    ln = (c >> 12) - 1
                    c12 = c & 0xFFF
                    if ln in st:
                        k = base[ln].index(c12) if c12 in base[ln] else 0
                        c12 = st[ln][k]
                    pals += struct.pack('<H', rgb555(c12))
            out_states.append(bytes(pals))
        return dict(tiles=bytes(tb), ntiles=len(tiles), maps=maps, pals=out_states[0],
                    states=out_states, rows=rows)

    def build_hc(self, variants=(), rows=None, W=HC_W, snd_line=40, weights=None):
        """as build(), with the BG palettes rewritten line by line (scr.s hc_*): 'hc' is the program,
        an image for WRAM $D000: the 64 bytes of line 0's palettes, the BCPS index of the first
        write, then a piece of code for each H-Blank that loads the colours the next line needs
        (at most W cycles of writes: HC_W). Cells keep one palette number; what colours it holds
        changes down the screen, so a cell can show more than four colours and the screen more
        than 32: the NGPC's two planes and sprites, each with its own palette.
          - a line of a cell with more than 4 colours: its least used merged into the nearest;
          - the cells of a row share 8 palettes: a local search for the split with the smallest
            error (per line the colours of a palette's cells, 4 kept);
          - the palettes' 4 entries down the screen: a colour replaces the entry needed latest
            again; loads go in the H-Blanks between the entry's last use and the colour's first,
            earliest deadline first."""
        from itertools import combinations
        rows = rows or list(range(144))
        canv = (self,) + tuple(variants)

        def d0(a, b):
            return sum((((a >> s) & 15) - ((b >> s) & 15)) ** 2 for s in (0, 4, 8))

        def line4(seg):
            cnt = Counter(seg)
            if len(cnt) <= 4:
                return seg
            keep = min(combinations(sorted(cnt), 4), key=lambda k: sum(
                n * min(d0(c, x) for x in k) for c, n in cnt.items() if c not in k))
            m = {c: min(keep, key=lambda k: d0(c, k)) for c in cnt}
            return tuple(m[c] for c in seg)
        cells = [[[tuple(line4(tuple(cv.pixel(cx * 8 + x, rows[cy * 8 + y]) & 0xFFF for x in range(8)))
                         for y in range(8)) for cx in range(20)] for cy in range(18)] for cv in canv]
        memo = {}

        def keep4(h):
            if h not in memo:
                cols = sorted(h, key=lambda cw: (-cw[1], cw[0]))
                if len(cols) <= 4:
                    memo[h] = (frozenset(c for c, _ in cols), 0)
                else:
                    memo[h] = min(((frozenset(k), sum(w * min(d0(c, x) for x in k) for c, w in cols
                                                      if c not in k))
                                   for k in combinations([c for c, _ in cols[:7]], 4)),
                                  key=lambda r: (r[1], sorted(r[0])))
            return memo[h]
        need = [[frozenset()] * 144 for _ in range(8)]
        slot_of = []
        for cy in range(18):
            wt = Counter()
            for i, ck in enumerate(cells):
                for k in ck[cy]:
                    wt[k] += weights[i] if weights else 4 if i == 0 else 1
            items = sorted(wt, key=lambda k: (-sum(len(set(r)) for r in k), k))
            hist = {k: [Counter(r) for r in k] for k in items}
            prev = [need[s][cy * 8 - 1] if cy else frozenset() for s in range(8)]

            def lines(members):
                out = []
                for y in range(8):
                    h = Counter()
                    for k in members:
                        for c, n in hist[k][y].items():
                            h[c] += n * wt[k]
                    out.append(keep4(frozenset(h.items())))
                return out

            def err(members, s):
                ls = lines(members)
                return sum(e for _, e in ls) + 30 * sum(len(ls[y][0] - prev[s]) for y in range(2))
            mem, errs, asg = [[] for _ in range(8)], [0] * 8, {}
            for k in items:
                d, s = min((err(mem[s] + [k], s) - errs[s], s) for s in range(8))
                mem[s].append(k)
                errs[s] += d
                asg[k] = s
            for _ in range(6):
                moved = False
                for k in items:
                    s0 = asg[k]
                    m0 = [x for x in mem[s0] if x != k]
                    e0 = err(m0, s0)
                    d, s = min([(errs[s0] - e0, s0)] + [(err(mem[s] + [k], s) - errs[s], s)
                                                         for s in range(8) if s != s0],
                               key=lambda r: (r[0], r[1] != s0, r[1]))
                    if s != s0:
                        mem[s0], errs[s0] = m0, e0
                        mem[s].append(k)
                        errs[s] += d
                        asg[k] = s
                        moved = True
                if not moved:
                    break
            for s in range(8):
                for y, (kept, _) in enumerate(lines(mem[s])):
                    need[s][cy * 8 + y] = kept
            slot_of.append(asg)
        # the entries down the screen
        loads, init = [], [[0] * 4 for _ in range(8)]
        for s in range(8):
            ent, last, fresh = [None] * 4, [-1] * 4, [True] * 4

            def nextuse(c, y):
                return next((yy for yy in range(y, 144) if c in need[s][yy]), 999)
            for y in range(144):
                for c in sorted(need[s][y]):
                    if c in ent:
                        continue
                    e = max((e for e in range(4) if ent[e] not in need[s][y]),
                            key=lambda e: (1000 if ent[e] is None else nextuse(ent[e], y), -e))
                    if fresh[e]:
                        init[s][e] = c
                    else:
                        loads.append((y, last[e] + 1, s, e, c))
                    ent[e], fresh[e] = c, False
                for e in range(4):
                    if ent[e] in need[s][y]:
                        last[e] = y

        def runs(sel):
            a = sorted((4 * s + e, c) for _, _, s, e, c in sel)
            out = []
            for i, (ad, c) in enumerate(a):
                if i and a[i - 1][0] == ad - 1:
                    out[-1][1].append(c)
                else:
                    out.append((ad, [c]))
            return out

        def cost(sel):
            return sum(5 + 6 * len(cs) for _, cs in runs(sel))
        prog, pend, late = [[] for _ in range(145)], sorted(loads), 0
        for b in range(1, 144):
            sel, rest = [], []
            for ld in pend:
                if ld[1] <= b and cost(sel + [ld]) <= W:
                    sel.append(ld)
                else:
                    rest.append(ld)
            pend = rest
            late += sum(1 for ld in pend if ld[0] <= b)
            prog[b] = sel
        state, cur = [], [r[:] for r in init]
        for y in range(144):
            for _, _, s, e, c in prog[y]:
                cur[s][e] = c
            state.append([r[:] for r in cur])
        # tiles (deduplicated, left-right flips too), maps
        tiles, tid, maps, wrong = [], {}, [], 0
        for ci, ck in enumerate(cells):
            mp, at = bytearray(), bytearray()
            for cy in range(18):
                for cx in range(20):
                    k = ck[cy][cx]
                    s = slot_of[cy][k]
                    ix = []
                    for y in range(8):
                        pal = state[cy * 8 + y][s]
                        r = []
                        for c in k[y]:
                            if c not in pal:
                                wrong += ci == 0
                                c = min(pal, key=lambda p: d0(p, c))
                            r.append(pal.index(c))
                        ix.append(tuple(r))
                    ix = tuple(ix)
                    fx = tuple(r[::-1] for r in ix)
                    if ix in tid:
                        n, fl = tid[ix], 0
                    elif fx in tid:
                        n, fl = tid[fx], 0x20
                    else:
                        n, fl = len(tiles), 0
                        tid[ix] = n
                        tiles.append(ix)
                    assert n < 512, 'a screen has more than 512 tiles'
                    mp.append(n & 255 ^ 0x80)
                    at.append(s | (8 if n >= 256 else 0) | fl)
            maps.append(bytes(mp) + bytes(at))
        tb = bytearray()
        for t in tiles:
            for row in t:
                tb += bytes([sum((v & 1) << (7 - x) for x, v in enumerate(row)),
                             sum((v >> 1 & 1) << (7 - x) for x, v in enumerate(row))])
        # the program
        VEC = HC_VEC + 10                               # (the entry's jump operand: scr.s stat_vec)
        img = bytearray(b''.join(struct.pack('<H', rgb555(c)) for p in init for c in p))
        lb = [b for b in range(1, 144) if prog[b]]
        img.append(0x80 | (runs(prog[lb[0]])[0][0] * 2 if lb else 0))
        she = HC_ORG + len(img)                         # shared ends: the next piece's low byte in A
        img += bytes([0xEA, VEC & 255, VEC >> 8, 0xC3, HC_EXIT & 255, HC_EXIT >> 8])
        shp = HC_ORG + len(img)
        img += bytes([0xEA, VEC & 255, VEC >> 8, 0xE1, 0xC3, HC_EXIT & 255, HC_EXIT >> 8])
        V0, V1 = [VEC & 255, VEC >> 8], [(VEC + 1) & 255, (VEC + 1) >> 8]

        def piece(b, n, far):
            """the code of H-Blank b (the one before line b); n: the next piece's address"""
            if b == 144:                                # (line 143's: nothing; the V-Blank starts over)
                return bytes([0xC3, HC_EXIT & 255, HC_EXIT >> 8])
            c, rs = bytearray(), runs(prog[b])
            if rs:
                c += bytes([0xE5, 0x21, 0x69, 0xFF])    # push hl / ld hl, rBCPD
                for i, (ad, cs) in enumerate(rs):
                    if i:
                        c += bytes([0x3E, 0x80 | ad * 2, 0xE0, 0x68])
                    for col in cs:
                        v = rgb555(col)
                        c += bytes([0x36, v & 255, 0x36, v >> 8])
                nx = next((x for x in lb if x > b), None)
                if nx:                                  # (the next writes' index: set here, out of
                    c += bytes([0x3E, 0x80 | runs(prog[nx])[0][0] * 2, 0xE0, 0x68])   # their window)
            if far or b == snd_line:
                c += bytes([0x3E, n >> 8, 0xEA] + V1)
            c += bytes([0x3E, n & 255])
            if b == snd_line:                           # (the frame's sound after this one)
                c += bytes([0xEA] + V0 + ([0xE1] if rs else []) + [0xC3, HC_EXS & 255, HC_EXS >> 8])
            else:
                t = shp if rs else she
                c += bytes([0xC3, t & 255, t >> 8])
            return bytes(c)
        far = set()                                     # (pieces whose next one is in another page)
        while True:
            addr, pos = {}, HC_ORG + len(img)
            for b in range(1, 145):
                addr[b] = pos
                pos += len(piece(b, 0, b in far))
            new = far | {b for b in range(1, 144) if addr[b + 1] >> 8 != addr[b] >> 8}
            if new == far:
                break
            far = new
        assert addr[1] == HC_FIRST
        for b in range(1, 145):
            img += piece(b, addr.get(b + 1, 0), b in far)
        assert len(img) <= 0x1000, 'a screen\'s palette program is over 4 KB'
        pals = bytes(img[:64])
        return dict(tiles=bytes(tb), ntiles=len(tiles), maps=maps, pals=pals, states=[pals], rows=rows,
                    hc=bytes(img), hc_stat=dict(loads=len(loads), late=late, wrong=wrong, most=max(cost(p) for p in prog)))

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
SEGA_TILES, SEGA_MAP = 0x04D648, 0x054B06                       # SegaScr_Tiles, _ScrMap
SEGA_PAL0, SEGA_PAL, SEGA_BACK = 0x30, 0x7C, 3                  # PalLst_SegaScr; the fade's target
PAL_BLEND = 0x03DF48                                            # PalBlendLUT
TITLE_TILES, TITLE_PALS = 0x08BD98, 0x1E369E                    # TitleScr_Tiles, TitleScr_PalLst
TITLE_MAP1, TITLE_MAP2, TITLE_COPY = 0x08F5C8, 0x08F2CC, 0x08F8C4  # TitleScr_TMap1 / 2, TMap_28F8C4
SPR_START, SPR_CONT, SPR_ROOM, SPR_PRESS = 0x9248, 0x925E, 0x9280, 0x920E   # Spr_0533 .. 0535, 0532
SPR_CURSOR = 0x2F5E                                             # Spr_0200_2F5E
TITLE_SONIC_A = [0x92A6, 0x92D4, 0x9302, 0x9330]                # Spr_0536 .. 0539 (palette $25C)
TITLE_SONIC_B = [0x935E, 0x93B8, 0x9412, 0x946C]                # Spr_053A .. 053D (palette $25B)
MENU_X, MENU_Y = 0x28, (0x7B, 0x85, 0x8F)                       # loc_3E39CD; word_3E36C0
ROOM_TILES, ROOM_PALS = 0x044368, 0x1CCB4E                      # stru_3CCB62: TDat_244368, word_3CCB4E
ROOM_MAP1, ROOM_MAP2 = 0x051E4A, 0x051B4E                       # TMap_251E4A, TMap_251B4E
# Room Select's items (off_3CCB7C: highlight / normal palette, the room, up / right / down / left)
ROOM_ITEMS = [(32, 0x70, 0x02, (3, 4, 1, None)), (33, 0x71, 0x13, (0, 4, 2, None)),
              (34, 0x72, 0x1D, (1, 4, 3, None)), (35, 0x73, 0x1B, (2, 4, 0, None)),
              (18, 0x6F, 0xFF, (None, None, None, 0))]


def blend(rom, src, dst, state):
    """BlendPalette: colours src -> dst at fade state (0-255): each channel + PalBlendLUT"""
    out = []
    for a, b in zip(src, dst):
        c = 0
        for sh in (0, 4, 8):
            ea, eb = (a >> sh) & 15, (b >> sh) & 15
            d = rom.b[PAL_BLEND + 16 * (eb - ea + 15) + (state >> 4)]
            c |= ((ea + (d - 256 if d > 127 else d)) & 15) << sh
        out.append(c)
    return out


def all_screens(rom):
    """{name: data}: the BG of each screen (maps: its variants; states: palette sets) and OBJ parts"""
    out = {}
    # SEGA (LoadSegaScreen: plane 2; line 32 palette $30 then blended to $7C, 16 a step: FadeToTitle)
    c = Composer(rom, backdrop=rom.palette(SEGA_BACK)[0], anim={32})
    c.load_tiles(SEGA_TILES)
    c.set_pal(32, SEGA_PAL)
    c.plane(2, SEGA_MAP)
    src, dst = rom.palette(SEGA_PAL0), rom.palette(SEGA_PAL)
    states = [{32: src}] + [{32: blend(rom, src, dst, 16 * k)} for k in range(1, 15)]
    out['sega'] = c.build(states=states, rows=Composer.fit_rows([c]))
    # the title (SwitchToTitle; backdrop line 48); variants: 0-3 Sonic's finger (AniScr_3E3B2A /
    # 3E3B66: Spr_0536-0539 over Spr_053A-053D at (80, 76), baked in: as sprites they would need 11
    # on a line); 4 the copyright line (TMap_28F8C4, rows 17-18); 5 it and PRESS "A" BUTTON (blinking
    # every 10 steps, loc_3E37C0); 6 the menu: START, GO TO ROOM; 7 with a save: START, CONTINUE,
    # GO TO ROOM (loc_3E39CD); the screen's 152 lines on 144: Composer.fit_rows
    c = Composer(rom, backdrop=rom.palette(591)[0])
    c.load_tiles(TITLE_TILES)
    c.load_pals(TITLE_PALS)
    c.plane(2, TITLE_MAP2)
    c.plane(1, TITLE_MAP1)
    var = []
    for k in range(4):
        v = c.copy()
        v.sprite(TITLE_SONIC_B[k], 80, 76, 0x25B)
        v.sprite(TITLE_SONIC_A[k], 80, 76, 0x25C)
        var.append(v)
    blank = var[0].copy()                   # (the texts' variants: on finger frame 0, so their
    blank.plane(1, TITLE_COPY, 0, 17)       #   rows alone differ)
    press = blank.copy()
    press.sprite(SPR_PRESS, 0x20, 0x88, 0x25F)
    menu = var[0].copy()
    menu.sprite(SPR_START, MENU_X, MENU_Y[1], 0x25F)
    menu.sprite(SPR_ROOM, MENU_X, MENU_Y[2], 0x25F)
    menus = var[0].copy()
    menus.sprite(SPR_START, MENU_X, MENU_Y[0], 0x25F)
    menus.sprite(SPR_CONT, MENU_X, MENU_Y[1], 0x25F)
    menus.sprite(SPR_ROOM, MENU_X, MENU_Y[2], 0x25F)
    cvs = var + [blank, press, menu, menus]
    rows = Composer.fit_rows(cvs)
    out['title'] = var[0].build_hc(variants=tuple(cvs[1:]), rows=rows,       # (the picture's weights: the
                                   weights=(1, 1, 1, 1, 3, 3, 3, 3))          #   text rows always show a text)
    tb, fr = obj_frames(rom, [SPR_CURSOR])
    out['title_obj'] = dict(tiles=tb, frames=fr, pals=obj_pal(rom, 0x78),
                            ys=[gby(rows, y) for y in MENU_Y])
    # Room Select (loc_3CCBF4: its palette list, planes; Spr_01DE at (96, 152), palette $6E; the
    # items' highlights: palette states 1-5)
    c = Composer(rom, anim={ln for ln, *_ in ROOM_ITEMS})
    c.load_tiles(ROOM_TILES)
    c.load_pals(ROOM_PALS)
    c.plane(2, ROOM_MAP2)
    c.plane(1, ROOM_MAP1)
    c.sprite(0x2E1E, 0x60, 0x98, 0x6E)
    states = [{ln: rom.palette(hp)} for ln, hp, *_ in ROOM_ITEMS]
    out['room'] = c.build(states=states, rows=Composer.fit_rows([c]))
    out['room_items'] = ROOM_ITEMS
    out['opt'] = options_screen(rom)
    # Puzzle Room (loc_3E414E: stru_3E42C7; the two Sonics: Spr_053E / 053F at (80, 152), palettes
    # $A7 / $A8, baked in; the items' highlights (off_3E4243): palette states 1-3)
    c = Composer(rom, anim={ln for st, *_ in PUZ_ITEMS for ln in st})
    c.load_tiles(PUZ_TILES)
    c.load_pals(PUZ_PALS)
    c.plane(2, PUZ_MAP2)
    c.plane(1, PUZ_MAP1)
    c.sprite(0x94C6, 0x50, 0x98, 0xA7)
    c.sprite(0x9514, 0x50, 0x98, 0xA8)
    out['puz'] = c.build(states=[{ln: rom.palette(p) for ln, p in st.items()} for st, *_ in PUZ_ITEMS],
                         rows=Composer.fit_rows([c]))
    out['puz_items'] = PUZ_ITEMS
    return out


PUZ_TILES, PUZ_PALS, PUZ_MAP1, PUZ_MAP2 = 0x04AA32, 0x1D4BD0, 0x05446E, 0x054172
# (highlight palettes, the room, up / right / down / left): BUILD, VIEW, PUZZLE INITIALIZE
PUZ_ITEMS = [({33: 0xAB, 34: 0xAC, 36: 0xAE}, 0x04, (None, 1, 2, None)),
             ({35: 0xAD, 36: 0xAF}, 0x1E, (None, None, 2, 0)),
             ({16: 0xB0}, 0x25, (0, None, None, None))]


# ---- Game Option (loc_3CC52A: OptScr_*; ShowVal_*, OptScr_ShowLife, OptScr_ShowSel)
OPT_TILES, OPT_PALS, OPT_MAP1, OPT_MAP2 = 0x0791D2, 0x1CC4D2, 0x079C04, 0x079F00
OPT_NORM, OPT_EASY, OPT_ON, OPT_OFF = 0x07A224, 0x07A234, 0x07A240, 0x07A248
OPT_LIVES = {1: 0x07A252, 3: 0x07A258, 5: 0x07A25E}
OPT_SNTST, OPT_SPCST = 0x07A264, 0x07A2B0
OPT_SEL_Y = (0x1F, 0x2F, 0x3F, 0x4F, 0x5F, 0x6F, 0x8F)          # OptScr_SelPos
OPT_SEL_SPR, OPT_SEL_PAL = 0x77C6, 0x21F                       # Spr_048A_77C6 at x $48


def options_screen(rom):
    """the base (no row values drawn) and its rows' variants: groups 0-6 the lines (difficulty,
    time out, player, auto power off, sound test, special stage, exit), each value x unselected /
    selected (the selection bar: a sprite between the planes)"""
    def base():
        c = Composer(rom)
        c.load_tiles(OPT_TILES)
        c.load_pals(OPT_PALS)
        c.plane(2, OPT_MAP2, dy=4)                  # (plane 2's camera at Y -4: OptScr_SetCam)
        c.plane(1, OPT_MAP1)
        return c

    def diff(c, v):                                 # ShowVal_Diffclt: 1 normal, 0 easy
        if v:
            c.plane(1, OPT_NORM, 13, 3)
        else:
            c.clear(1, 13, 3, 2, 1)
            c.plane(1, OPT_EASY, 15, 3)

    def onoff(c, v, row):                           # ShowVal_TmOver / _AutoPO: 1 on
        if v:
            c.clear(1, 16, row, 1, 1)
            c.plane(1, OPT_ON, 17, row)
        else:
            c.plane(1, OPT_OFF, 16, row)
    b = base()
    for c in (b,):
        diff(c, 1)
        onoff(c, 1, 5)
        c.plane(1, OPT_LIVES[3], 18, 7, w=1, h=1)
        onoff(c, 1, 9)
    lines = [
        [lambda c, v=v: diff(c, v) for v in (1, 0)],
        [lambda c, v=v: onoff(c, v, 5) for v in (1, 0)],
        [lambda c, v=v: c.plane(1, OPT_LIVES[v], 18, 7, w=1, h=1) for v in (3, 1, 5)],
        [lambda c, v=v: onoff(c, v, 9) for v in (1, 0)],
        [lambda c: None, lambda c: c.plane(1, OPT_SNTST, 1, 11, w=10, h=1)],
        [lambda c: None, lambda c: c.plane(1, OPT_SPCST, 1, 13, w=18, h=1)],
        [lambda c: None]]
    groups = []
    for i, vals in enumerate(lines):                # state = value + values x selected
        def sel(c, i=i):
            c.sprite(OPT_SEL_SPR, 0x48, OPT_SEL_Y[i], OPT_SEL_PAL, plane=2)
        groups.append(list(vals) + [lambda c, f=f, s=sel: (f(c), s(c)) for f in vals])
    d = b.build_groups(groups)
    d['nvals'] = [len(v) for v in lines]
    return d



def gby(rows, y):
    """the GBC line showing NGPC line y (the nearest kept one)"""
    return min(range(len(rows)), key=lambda i: abs(rows[i] - y))
