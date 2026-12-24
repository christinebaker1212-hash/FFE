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
from itertools import permutations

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
HC_SHP, HC_SHE, HC_EXIT = HC_RAM, HC_RAM + 1, HC_RAM + 4   # (scr.s hc_stub: pop hl / ld [VEC], a / the end)
HC_ST = 0xCF80                                  # (the V-Blank's start as it is: scr.s hc_st)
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

    def plane(self, n, o, cx0=0, cy0=0, dy=0, dx=0, w=None, h=None, line=None, cells=None):
        """tile map block o into plane n (1 / 2) from cell (cx0, cy0), dy / dx pixels down / right
        (CopyTileMapBlk: its first h rows, w columns; or its columns `cells`)"""
        m = tmap(self.rom, o)
        m = [r[slice(*cells)] if cells else r[:w] for r in m[:h]]
        dst, base = (self.p1, 16) if n == 1 else (self.p2, 32)
        for cy, row in enumerate(m):
            for cx, e in enumerate(row):
                X, Y = (cx0 + cx) * 8 + dx, (cy0 + cy) * 8 + dy
                t = self.tiles.get(e & 0x1FF)
                if t is None or X >= 160 or Y >= 152:
                    continue
                ln = base + (((e >> 9) & 15) if line is None else line)
                pal = self.lines.get(ln)
                for y in range(8):
                    for x in range(8):
                        sy = 7 - y if e & 0x4000 else y
                        sx = 7 - x if e & 0x8000 else x
                        v = t[sy][sx]
                        if v and pal and 0 <= Y + y < 152 and 0 <= X + x < 160:
                            dst[Y + y][X + x] = self._tag(pal[v - 1], ln)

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

    def build_groups(self, groups, rows=None, states=(), hc=None, ok=None):
        """a screen whose parts (groups) each have states: groups = [[apply(canvas), ...], ...]
        (state 0 the composed one). For each GBC row, the groups touching it and a variant of the
        row for every combination of their states (all packed with the screen). -> build()'s dict,
        rowvars: [(row, [(group, multiplier)], [map row + attribute row of each combination])]; hc: build_hc's
        arguments (its palettes line by line) instead of build's; ok({group: state}): False for a combination
        that is never shown (no picture made for it)"""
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
                if ok and not ok(dict(zip(gs, st))):
                    lst.append(-1)
                    continue
                c = self.copy()
                for g, k in zip(gs, st):
                    groups[g][k](c)
                lst.append(len(canv))
                canv.append(c)
            combos.append((r, gs, lst))
        d = (self.build_hc(variants=tuple(canv), states=states, rows=rows, **hc) if hc is not None else
             self.build(variants=tuple(canv), states=states, rows=rows))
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
        self._share_tiles(bg)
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

    def build_hc(self, variants=(), rows=None, W=HC_W, weights=None, key=None, states=(), scroll=0):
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
            earliest deadline first.
        key: a pixel's value -> its colour's key (default its 12 bits; a tag above them keeps colours
        apart that only end up equal). states: functions key -> 12-bit colour, the program's colours
        at each state of a fade: 'hcp': the colours that change (the count of those in the start's
        palettes: a byte; of those in the pieces: a word; then each one's address: its low byte's,
        the high byte's the next or, in a piece, the one after; the start's in its copy at HC_ST),
        'hcv': their values at each state, then in the program as it is (scr.s hc_patch). scroll: K > 0: 'hcs', the stream that takes
        the V-Blank's start (palettes, index, piece) from the picture's line K up to line 0, a line a
        step (scr.s hc_scr), for a picture that comes down from above the screen; 'blank': a cell
        (map, attribute byte) that is the backdrop below the picture."""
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
        key = key or (lambda v: v & 0xFFF)
        cells = [[[tuple(line4(tuple(key(cv.pixel(cx * 8 + x, rows[cy * 8 + y])) for x in range(8)))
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
            mp, at = [], []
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
                    mp.append(n)
                    at.append(s | fl)
            maps.append((mp, at))
        if len(tiles) > 512:
            tiles = Composer._merge_tiles(tiles, maps, state, d0)
        maps = [bytes(n & 255 ^ 0x80 for n in mp) + bytes(a | (8 if n >= 256 else 0) for n, a in zip(mp, at)) for mp, at in maps]
        tb = bytearray()
        for t in tiles:
            for row in t:
                tb += bytes([sum((v & 1) << (7 - x) for x, v in enumerate(row)),
                             sum((v >> 1 & 1) << (7 - x) for x, v in enumerate(row))])
        # the program: the V-Blank's start (line 0's palettes, the first write's index, the first piece),
        # the shared ends, a piece for each H-Blank
        VEC = HC_VEC + 10                               # (the entry's jump operand: scr.s stat_vec)
        V0, V1 = [VEC & 255, VEC >> 8], [(VEC + 1) & 255, (VEC + 1) >> 8]
        lb = [b for b in range(1, 144) if prog[b]]
        she, shp = HC_SHE, HC_SHP

        def first(k):
            """the BCPS index of the first write after line k"""
            nx = next((x for x in lb if x > k), None)
            return 0x80 | (runs(prog[nx])[0][0] * 2 if nx else 0)

        def piece(b, n, far, colf, sites=None):
            """the code of H-Blank b (the one before line b); n: the next piece's address; sites: the
            places of its colours' low bytes"""
            if b == 144:                                # (line 143's: nothing; the V-Blank starts over)
                return bytes([0xC3, HC_EXIT & 255, HC_EXIT >> 8])
            c, rs = bytearray(), runs(prog[b])
            if rs:
                c += bytes([0xE5, 0x21, 0x69, 0xFF])    # push hl / ld hl, rBCPD
                for i, (ad, cs) in enumerate(rs):
                    if i:
                        c += bytes([0x3E, 0x80 | ad * 2, 0xE0, 0x68])
                    for col in cs:
                        v = rgb555(colf(col))
                        if sites is not None:
                            sites.append(len(c) + 1)
                            skeys.append(col)
                        c += bytes([0x36, v & 255, 0x36, v >> 8])
                if any(x > b for x in lb):              # (the next writes' index: set here, out of
                    c += bytes([0x3E, first(b), 0xE0, 0x68])                           # their window)
            if far:
                c += bytes([0x3E, n >> 8, 0xEA] + V1)
            t = shp if rs else she
            return bytes(c + bytes([0x3E, n & 255, 0xC3, t & 255, t >> 8]))
        far = set()                                     # (pieces whose next one is in another page)
        while True:
            addr, pos = {}, HC_ORG
            for b in range(1, 145):
                addr[b] = pos
                pos += len(piece(b, 0, b in far, lambda c: 0))
            new = far | {b for b in range(1, 144) if addr[b + 1] >> 8 != addr[b] >> 8}
            if new == far:
                break
            far = new

        def head(k, colf):
            return (b''.join(struct.pack('<H', rgb555(colf(c))) for p in state[k] for c in p) +
                    bytes([first(k), addr[k + 1] & 255, addr[k + 1] >> 8]))

        def image(colf, sites=None):
            """the V-Blank's start (67 bytes: to HC_ST), then the pieces (to HC_ORG)"""
            img = bytearray(head(0, colf))
            for b in range(1, 145):
                assert HC_ORG + len(img) - 67 == addr[b]
                ps = []
                img += piece(b, addr.get(b + 1, 0), b in far, colf, ps)
                if sites is not None:
                    sites += [addr[b] + x for x in ps]
                    line_of.update({addr[b] + x: b for x in ps})
            assert len(img) - 67 <= 0x1000, 'a screen\'s palette program is over 4 KB: %d' % (len(img) - 67)
            return bytes(img)
        final = lambda c: c & 0xFFF
        sites, line_of, skeys = [], {}, []
        img = image(final, sites)
        skeys = skeys[:len(sites)]
        out = dict(tiles=bytes(tb), ntiles=len(tiles), maps=maps, pals=img[:64], states=[img[:64]], rows=rows,
                   hc=img, state=state, slot_of=slot_of, sites=sites, skeys=skeys, hc_stat=dict(loads=len(loads), late=late, wrong=wrong, most=max(cost(p) for p in prog)))
        if states:
            ims = [image(f) for f in states] + [img]
            ch = lambda o, d: any(m[o] != img[o] or m[o + d] != img[o + d] for m in ims)
            hs = [2 * i for i in range(32) if ch(2 * i, 1)]                 # (image offsets)
            ps = [a - HC_ORG + 67 for a in sites if ch(a - HC_ORG + 67, 2)]
            out['hcp'] = struct.pack('<BH', len(hs), len(ps)) + b''.join(struct.pack('<H', a) for a in
                                                                         [HC_ST + o for o in hs] + [HC_ORG + o - 67 for o in ps])
            out['hcv'] = [bytes(m[o + d] for o, dd in [(o, 1) for o in hs] + [(o, 2) for o in ps]
                                for d in (0, dd)) for m in ims]
            out['hcl'] = [line_of[HC_ORG + o - 67] for o in ps]     # (each piece site's H-Blank)
        if scroll:
            # line K's start; then, for each line up (k = K .. 1): line k - 1's index and piece, the
            # count of entries that the H-Blank before line k loaded, and for each its byte in the
            # palettes and the colour it held before
            st = bytearray(head(scroll, final))
            for k in range(scroll, 0, -1):
                st += head(k - 1, final)[64:]
                st.append(len(prog[k]))
                for _, _, sl, e, _ in prog[k]:
                    st += bytes([2 * (4 * sl + e)]) + struct.pack('<H', rgb555(final(state[k - 1][sl][e])))
            out['hcs'] = bytes(st)
            back = key(self.backdrop)                   # a cell that is the backdrop below the picture
            for cx in range(20):
                k = cells[0][17][cx]
                if all(c == back for r in k for c in r):
                    sl = slot_of[17][k]
                    if back in state[143][sl]:
                        out['blank'] = (maps[0][17 * 20 + cx], maps[0][360 + 17 * 20 + cx])
                        break
            assert 'blank' in out, 'no backdrop cell in the last row'
        return out

    @staticmethod
    def _merge_tiles(tiles, maps, state, d0):
        """build_hc's tiles brought down to 512: the ones nearest another (over the places they stand in, with the
        palettes there) take that one's picture; maps: (tiles, attributes) of each, changed"""
        import numpy as np
        T = np.array(tiles, np.uint8)                   # (n, 8, 8)
        n = len(T)
        ctx = {}                                        # tile -> {(row, palette, flip): places}
        for i, (mp, at) in enumerate(maps):
            for q, (t, a) in enumerate(zip(mp, at)):
                k = (q // 20, a & 7)
                ctx.setdefault(t, Counter())[k] += 4 if i == 0 else 1
        lut = {}
        for c in ctx.values():
            for cy, p in c:
                if (cy, p) not in lut:                  # (line, index, other index -> distance)
                    lut[cy, p] = np.array([[[d0(a & 0xFFF, b & 0xFFF) for b in state[8 * cy + y][p]] for a in state[8 * cy + y][p]]
                                           for y in range(8)], np.float32)
        M = np.full((n, 2, n), 1e12, np.float32)
        yy = np.arange(8)[:, None]
        for a in range(n):
            for f in range(2):
                B = T[:, :, ::-1] if f else T
                M[a, f] = sum(w * lut[k][yy, T[a], B].sum((1, 2)) for k, w in ctx.get(a, {}).items())
            M[a, :, a] = 1e12
        to, alive = {}, set(range(n))
        cost = 0
        while len(alive) > 512:
            fixed = {b for b, _ in to.values()}         # (a tile another one took stays)
            best = min(((M[a, f, b], a, int(b), f) for a in alive - fixed for f in range(2) for b in [M[a, f].argmin()]))
            c, a, b, f = best
            cost += c
            to[a] = (b, f)
            alive.discard(a)
            M[:, :, a] = 1e12
        ix = {t: i for i, t in enumerate(sorted(alive))}
        for mp, at in maps:
            for q, t in enumerate(mp):
                if t in to:
                    t, f = to[t]
                    at[q] ^= 0x20 * f
                mp[q] = ix[t]
        Composer.merged = (n, float(cost))
        return [tiles[t] for t in sorted(alive)]

    @staticmethod
    def _share_tiles(bg):
        """more than 512 tiles: the palettes' colours in the order that lets the most cells of different palettes
        share a tile"""
        cells = [set() for _ in bg.pals]
        for key in bg.uses:
            ix = tuple(v for r in Level.gbc_index(bg, key) for v in r)
            cells[bg.cell_pal[key]].add(ix)

        def tiles(i, perm):
            out = set()
            for ix in cells[i]:
                t = bytes(perm[v] for v in ix)
                h = b''.join(t[8 * y:8 * y + 8][::-1] for y in range(8))
                out.add(min(t, t[::-1], h, h[::-1]))
            return out
        order = [tuple(range(4)) for _ in bg.pals]
        now = [tiles(i, o) for i, o in enumerate(order)]
        if len(set().union(*now)) <= 512:
            return
        forms = [{q: tiles(i, q) for q in permutations(range(4))} for i in range(len(cells))]
        best, again = len(set().union(*now)), True
        while again:
            again = False
            for i, f in enumerate(forms):
                rest = set().union(*(t for j, t in enumerate(now) if j != i))
                for q, t in f.items():
                    n = len(rest) + len(t - rest)
                    if n < best:
                        best, again, order[i], now[i] = n, True, q, t
        for i, q in enumerate(order):                # (colour v at place q[v])
            pal = (list(bg.pals[i]) + [bg.pals[i][-1]] * 4)[:4]
            bg.pals[i] = [pal[q.index(k)] for k in range(4)]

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
# the title animation (ShowTitleAnim): the ring (its tiles, palette list, planes; three sparkles), the
# logo rising under it (six frames: their tiles at $83, planes), Sonic bursting out (six pictures of
# 9 x 8 cells at (5, 0) of plane 1, tiles at 0 / $32 in turn, each from the step its sprites change
# (1, 4, 7, 10, 13); three sprites' scripts at (80, 76): (frame, steps); the third made with the third
# picture, from step 5), the title's lines faded in from black (word_3E78FA)
TA_TILES, TA_PALS, TA_MAP1, TA_MAP2 = 0x08A3FA, 0x1E78D8, 0x08EC58, 0x08E95C
TA_LOGO = 0x08D75A
TA_LOGO1 = [0x08FAD4, 0x08FE4C, 0x0901C4, 0x09053C, 0x0908B4, 0x090D6C]     # off_3E7926
TA_LOGO2 = [0x08F918, 0x08FC90, 0x090008, 0x090380, 0x0906F8, 0x090A70]     # off_3E7956
TA_SONIC = [0x08AC2C, 0x08AEBE, 0x08B1A0, 0x08B462, 0x08B704, 0x08BA06]     # off_3E790E
TA_SMAP = [0x08EF54, 0x08EFE8, 0x08F07C, 0x08F110, 0x08F1A4, 0x08F238]      # off_3E793E
TA_S1 = [(0xC3F8, 1), (0xC3FE, 3), (0xC414, 3), (0xC436, 3), (0xC440, 3), (0xC44E, 3)]              # palette $25D
TA_S2 = [(0xC45C, 1), (0xC462, 3), (0xC468, 3), (0xC46E, 3), (0xC478, 3), (0xC48E, 3), (0xC4B4, 8),
         (0xC4E2, 4), (0xC508, 2)]                                                                   # $25C
TA_S3 = [(0xC52E, 2), (0xC538, 3), (0xC54A, 3), (0xC564, 3), (0xC582, 8), (0xC5D8, 4), (0xC626, 2)]  # $25B
TA_SPARK = [0x02D8, 0x02DE, 0x02E8, 0x02F2, 0x02FC, 0x0306]     # AniScr_3E7D82: Spr_000B .. 0010, palette $1B
TA_SPARK_AT = [(0x28, 0x22), (0x52, 0x11), (0x86, 0x14)]        # (where they end: 80 lines below their start)
TA_SCROLL = 80
TA_FADE = (16, 17, 18, 19, 20, 21, 32, 33, 48)                  # word_3E78FA's lines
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


def ta_frame(script, t):
    for o, n in script:
        if t < n:
            return o
        t -= n
    return None


def ta_sprites(c, t):
    """the title animation's sprites at its step t (from Sonic's first picture) drawn into c"""
    for scr, pal, t0 in ((TA_S3, 0x25B, 6), (TA_S2, 0x25C, 1), (TA_S1, 0x25D, 1)):
        o = ta_frame(scr, t - t0) if t >= t0 else None
        if o is not None:
            c.sprite(o, 80, 76, pal)
    return c


def title_anim(rom):
    """the title animation's pictures in order: the ring, the six of the logo, Sonic's sixteen steps"""
    out = []
    a = Composer(rom, backdrop=0)
    a.load_tiles(TA_TILES)
    a.load_pals(TA_PALS)
    a.plane(2, TA_MAP2)
    a.plane(1, TA_MAP1)
    out.append(a.copy())
    a.load_tiles(TA_LOGO, 0x83)
    for i in range(6):
        cy, h = (8, 11) if i < 5 else (0, 19)
        a.clear(1, 0, cy, 20, h)
        a.clear(2, 0, cy, 20, h)
        a.plane(1, TA_LOGO1[i], 0, cy, w=20, h=h)
        a.plane(2, TA_LOGO2[i], 0, cy, w=20, h=h)
        out.append(a.copy())
    shown = None
    for t in range(16):                             # (picture i from step 3i - 1: with the sprites' frames)
        i = (t + 1) // 3
        if i != shown:
            shown = i
            a.load_tiles(TA_SONIC[i], 0x32 if i & 1 else 0)
            a.clear(1, 5, 0, 9, 8)
            a.plane(1, TA_SMAP[i], 5, 0, w=9, h=8)
        out.append(ta_sprites(a.copy(), t))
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
    c = Composer(rom, backdrop=rom.palette(591)[0], anim=TA_FADE)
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
    # 8-10: the end of the animation (its steps 17-30: the sprites' last frames while the lines fade in
    # from black, 14 states and the colours themselves: FadePalLine, 16 a step); the animation's own
    # pictures: the screen 'tanim' (the same lines left out in both, so nothing jumps between them)
    ends = [ta_sprites(c.copy(), t) for t in (18, 25, 29)]  # (29: the last frames, held: asEnd)
    cvs = var + [blank, press, menu, menus] + ends
    ta = title_anim(rom)
    rows = Composer.fit_rows(cvs + ta)
    key = lambda v: (v & 0xFFF) | (0x1000 if v >> 12 else 0)
    fade = lambda k: (lambda c: blend(rom, [0], [c & 0xFFF], 16 * k)[0] if c >> 12 else c)
    out['title'] = var[0].build_hc(variants=tuple(cvs[1:]), rows=rows, key=key,   # (the picture's weights: the
                                   weights=(1, 1, 1, 1, 3, 3, 3, 3) + (1,) * 3,   #   text rows always show a text)
                                   states=[fade(k) for k in range(1, 15)])
    sig, seq, tv = {}, [], []                       # (the animation's pictures: each once)
    for cv in ta:
        k = tuple(cv.pixel(x, y) for y in rows for x in range(160))
        if k not in sig:
            sig[k] = len(tv)
            tv.append(cv)
        seq.append(sig[k])
    out['tanim'] = tv[0].build_hc(variants=tuple(tv[1:]), rows=rows, scroll=TA_SCROLL)
    out['tanim']['seq'] = seq[1:]
    tb, fr = obj_frames(rom, TA_SPARK)
    out['tanim_obj'] = dict(tiles=tb, frames=[fr[o] for o in TA_SPARK], pals=obj_pal(rom, 0x1B),
                            at=[(x, gby(rows, y)) for x, y in TA_SPARK_AT])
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
    out['room'] = menu_screen(c, states)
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
    out['puz'] = menu_screen(c, [{ln: rom.palette(p) for ln, p in st.items()} for st, *_ in PUZ_ITEMS])
    out['puz_items'] = PUZ_ITEMS
    # the Trial Room's menu (TrialRoom_Load: its Sonic with it), RANKING (rank_room: RankRoom_Set, no sprite)
    c = Composer(rom, anim={ln for st, *_ in TRL_ITEMS for ln in st})
    tile_set(c, TRL_SET)
    c.sprite(0x32DA, 0x50, 0x4C, 0xA7)
    c.sprite(0x3340, 0x50, 0x4C, 0xA8)
    out['trl'] = menu_screen(c, [{ln: rom.palette(p) for ln, p in st.items()} for st, *_ in TRL_ITEMS])
    c = Composer(rom, anim={ln for st, *_ in RNK_ITEMS for ln in st})
    tile_set(c, RNK_SET)
    out['rnk'] = menu_screen(c, [{ln: rom.palette(p) for ln, p in st.items()} for st, *_ in RNK_ITEMS])
    for i, lv in enumerate(ZS_PAGES):
        out['zs%d' % i] = zone_page(rom, lv)
    out['zs0_obj'] = out['zs0']['obj']
    for i in range(1, len(ZS_PAGES)):
        out['zs%d_obj' % i] = out['zs0_obj']
    out['snt'], out['snt_obj'] = sound_test(rom)
    out['clr'], out['clr_obj'] = all_clear(rom)
    out['nam'], out['nam_obj'] = name_entry(rom)
    out['cont'] = continue_screen(rom)
    out['cont_obj'] = dict(tiles=b'', pals=out['cont']['fpals'])
    return out


def tile_set(c, o):
    """a palette and tile set (CopyPalTileSet): the palette list, then tiles with their maps (VDP addresses)"""
    r = c.rom
    p24 = lambda a: (r.u16(a) | r.b[a + 2] << 16) - 0x200000
    c.load_pals(p24(o))
    o += 3
    while r.u16(o) != 0xFFFF:
        c.load_tiles(p24(o), r.u16(o + 3))
        o += 5
        while r.u16(o) != 0xFFFF:
            d = r.u16(o + 3)
            c.plane(1 if d < 0x9800 else 2, p24(o), (d & 0x7FF) // 2 % 32, (d & 0x7FF) // 64, w=r.b[o + 5], h=r.b[o + 6])
            o += 7
        o += 2


# ---- Zone Select (CONTINUE: ContSel_*): a page for each zone's level (ContSel_Draw), the act lines (cells 12,4 and
# 12,6: palettes 2 lit, 1 dim) as variants; the act cursor a sprite (Spr_0540 at x $58, palettes $DF / $DB)
ZS_PAGES = (0, 2, 4, 6, 8, 9, 10, 12, 13)
ZS_ONE = (8, 9, 12, 13)
ZS_SET = 0x1E498A                                                # ContSel_Set
ZS_CUR = 0x956A                                                  # Spr_0540
# variants of a page: 0 act 1 lit, act 2 dim; 1 both dim; 2 act 2 lit; 3, 4 act 1 alone, lit / dim; 5-7: 0-2 without the
# arrows (NSI, act 2 the last one reached)


def zone_page(rom, lv):
    from itertools import product
    b = Composer(rom)
    tile_set(b, ZS_SET)
    if lv == 8:
        td, pl, m1, m2 = 0x06A854, 0x1D721C, 0x06D13E, 0x06D33E  # ZSel_SC_*, ZSel_AB_PalLst
    elif lv == 13:
        td, pl, m1, m2 = 0x06B25A, 0x1D724E, 0x06DA3E, 0x06DB3E  # ZSel_CS_*
    else:                                                        # ZSel_TDAddrs, _TMAddrs1, _TMAddrs2a, _PLAddrs
        k = 4 * ((lv >> 1) + 1)
        td, m1, m2, pl = (rom.u32(a + k) - 0x200000 for a in (0x1D7425, 0x1D7445, 0x1D7481, 0x1D74A1))

    def rest(c):
        c.load_tiles(td, 0x15E)
        c.load_pals(pl)
        c.plane(1, m1, 1, 4, w=9, h=14)
        c.plane(2, m2, 1, 4, w=9, h=14)
        c.sprite(rom.u32(0x1E4932 + 4 * lv) & 0xFFFF, 8, 0x78, 0x34)       # (off_3E4932: the zone's sprite)
        lb = rom.u32(0x1E496A + 4 * (lv >> 1))                             # (off_3E496A: its label)
        if lb:
            c.sprite(lb & 0xFFFF, 0x32, 0x22, 0x34)
            c.sprite(0xCAD0, 10, 0x22, 0x34)
        else:
            c.sprite(0xCAF8 if lv == 12 else 0xCAE2, 10, 0x22, 0x34)

    def act(c, n, lit):
        c.clear(1, 12, 4 if n == 0 else 6, 8, 2 if n == 0 else 3)
        c.plane(1, 0x07AF26 if n == 0 else 0x07AF4A, 12, 4 if n == 0 else 6, w=8, h=2 if n == 0 else 3, line=2 if lit else 1)
    vs = []
    if lv in ZS_ONE:
        rest(b)
        vs = [b]
    else:
        for noarr in ((0, 1) if lv == 0 else (0,)):
            for acts in ((1, 0), (0, 0), (0, 1)) + (((1,), (0,)) if not noarr else ()):
                c = b.copy()
                if noarr:
                    c.clear(1, 0, 0, 20, 3)
                    c.plane(1, 0x07AEAA, 0, 0, w=20, h=3)                  # TMap_27AEAA
                for n, lit in enumerate(acts):
                    act(c, n, lit)
                rest(c)
                vs.append(c)
    rows = Composer.fit_rows(vs)
    d = vs[0].build_hc(variants=tuple(vs[1:]), rows=rows)
    d['hma'] = line_colours(d)
    if lv == 0:
        tb, fr = obj_frames(rom, [ZS_CUR])
        d['obj'] = dict(tiles=tb, frames=fr, pals=(obj_pal(rom, 0xDF) + obj_pal(rom, 0xDB)).ljust(64, b'\0'))
    d['cy'] = [gby(rows, rom.u16(0x1E4986 + 2 * i)) for i in range(2)]     # ContSel_ActY
    return d


# ---- the continue screen (ContScr_*): the countdown's digit, the continues' and Sonic's poses as row variants; his
# run-off as sprites
CS_SET, CS_BLANK = 0x1DB4B9, 0x054E5A                            # ContScr_Set, TMap_254E5A
CS_POS = (0x4A, 0x7E, 0x7C)                                      # Sonic's X, Y; worried / timed out: Y
CS_WAIT = ((0x7860, 0x78E8, 30), (0x789E, 0x7906, 30))           # AniScr_3DB5A4: palettes $360 / $362 ($362 on slot 1)
CS_WAIT2 = ((0x792C, None, 6), (0x7952, 0x7996, 3), (0x7974, 0x7BAC, 6), (0x7952, 0x7996, 3))    # off_3DB4DA's first
CS_WORRY = ((0x7A5E, 0x7B86, 0x7AFE, 6), (0x7A18, 0x7B60, 0x7AE0, 2), (0x79DA, 0x7B3A, 0x7AC2, 2), (0x79A0, 0x7B1C, 0x7AA4, 4),
            (0x79DA, 0x7B3A, 0x7AC2, 1), (0x7A18, 0x7B60, 0x7AE0, 1))      # AniScr_3DB5E4, _3DB624
CS_OUT = (0x8E10, 0x8E6C, 0x8E52)                                # AniScr_3DB640, _3DB64A


def cs_scripts(rom):
    """the poses above as the ROM's scripts have them (checked)"""
    def seq(a, n):
        out, cur, o = [], {}, a
        while len(out) < n:
            k = rom.b[o]
            if k == 0x0E:
                cur[rom.b[o + 1]] = rom.u16(o + 2)
                o += 4
            elif k == 3:
                out.append((cur.get(0), cur.get(1), rom.b[o + 1]))
                cur, o = {}, o + 2
            elif k == 1:
                out.append((rom.u16(o + 2), None, rom.b[o + 1]))
                o += 4
            elif k == 6:
                o += 4
            else:
                assert k == 2, hex(o)
                o = (rom.u16(o + 1) | rom.b[o + 3] << 16) - 0x200000
        return tuple(out)
    assert seq(0x1DB5A4, 2) == CS_WAIT and seq(0x1DB5BC, 4) == CS_WAIT2
    assert tuple((a, b, c, n) for (a, b, n), (c, _, m) in zip(seq(0x1DB5E4, 6), seq(0x1DB624, 6)) if n == m) == CS_WORRY
    assert seq(0x1DB640, 1)[0][:2] == CS_OUT[:2] and seq(0x1DB64A, 1)[0][0] == CS_OUT[2]
    return seq


def continue_canvases(rom):
    c = Composer(rom)
    c.load_tiles(0x042542)                                       # DebugTileData
    tile_set(c, CS_SET)
    g = lambda k: rom.tile_px(rom.b[0x03F5CA + 16 * k:0x03F5CA + 16 * k + 16])

    def glyph(c, k, cx, cy):
        pal, t = c.lines[16], g(k)
        for y in range(8):
            for x in range(8):
                c.p1[8 * cy + y][8 * cx + x] = pal[t[y][x] - 1] if t[y][x] else None
    glyph(c, 0x1B4, 7, 16)
    glyph(c, 0x1B4, 12, 16)

    def digit(c, d):                                             # Draw16x24Num (TimeTr_NumL)
        c.clear(1, 8, 4, 4, 3)
        if d < 10:
            k = rom.u16(0x1CEBB9 + 2 * d)
            for y in range(3):
                for x in range(2):
                    glyph(c, k + 16 * y + x, 9 + x, 4 + y)

    def conts(c, d):                                             # WriteBigDigit
        glyph(c, 0x1A0 + 2 * d, 9, 16)
        glyph(c, 0x1A1 + 2 * d, 10, 16)

    def sonic_(c, m0, m1, s0, s1, y):
        for o, p in ((s1, 0x363), (s0, 0x361), (m1, 0x362), (m0, 0x360)):
            if o is not None:
                c.sprite(o, CS_POS[0], y, p)
    poses = [(a[0], a[1], b[0], b[1], CS_POS[1]) for a in CS_WAIT for b in CS_WAIT2[:3]]
    poses += [(a[0], a[1], a[2], None, CS_POS[2]) for a in CS_WORRY[:4]]
    poses += [(CS_OUT[0], CS_OUT[1], CS_OUT[2], None, CS_POS[2])]
    return c, digit, conts, sonic_, poses


# the OBJ palettes: 0 the colours laid over the standing Sonic (skin, gold, green: his cells hold four colours with the
# floor's), the others for the run-off
CS_OPAL = ((0xADF, 0x1EF, 0x070), (0xE50, 0x000, 0xB20), (0xFFF, 0x00F, 0x000), (0xADF, 0xFFF, 0x000),
           (0xE50, 0x000, 0xFFF), (0xE50, 0x000, 0xADF), (0xE50, 0xFFF, 0xADF), (0xE50, 0x000, 0x00F))


def cover_cells(P, ox, oy, pals):
    """pixels {(x, y): colour} as 8 x 16 cells from (ox, oy) on, each in as few of the palettes as hold its colours
    (a pixel or two may take another): [(y, x, palette, 16 rows of 8 indices)], (most cells on a line, cells, lost)"""
    from itertools import combinations
    cells = {}
    for (x, y), c in P.items():
        cells.setdefault(((y - oy) // 16, (x - ox) // 8), {})[(x - ox) % 8, (y - oy) % 16] = c
    out, line, lost = [], Counter(), 0
    for (cy, cx), px in sorted(cells.items()):
        cn, best = Counter(px.values()), None
        for n in (1, 2, 3):
            for ps in combinations(range(len(pals)), n):
                u = set().union(*(pals[p] for p in ps))
                miss = sum(v for c, v in cn.items() if c not in u)
                if best is None or miss < best[0] - 3 * (n - len(best[1])):
                    best = (miss, ps)
            if best[0] <= 2:
                break
        lost += best[0]
        line[cy] += len(best[1])
        d0 = lambda a, b: sum((((a >> s) & 15) - ((b >> s) & 15)) ** 2 for s in (0, 4, 8))
        rows = {p: [[0] * 8 for _ in range(16)] for p in best[1]}
        u = sorted(set().union(*(pals[p] for p in best[1])))
        for (x, y), c in px.items():
            c = c if c in u else min(u, key=lambda k: d0(k, c))
            p = next(p for p in best[1] if c in pals[p])
            rows[p][y][x] = pals[p].index(c) + 1
        out += [(oy + 16 * cy, ox + 8 * cx, p, rows[p]) for p in best[1] if any(map(any, rows[p]))]
    return out, (max(line.values()) if line else 0, len(out), lost)


def continue_screen(rom):
    """groups: 0 the countdown's digit (10: blank), 1 the continues (0-9), 2 Sonic (6 waiting: the breath's 2 x the
    hands' 3; 4 worried; timed out; gone); 'frames': the sprites of each pose, then of the run-off's 8 frames (scr.s
    cs_frame: cells, then y, x (OAM's, Sonic at his place), palette for each; 16-aligned, their tiles)"""
    seq = cs_scripts(rom)
    c, digit, conts, son, poses = continue_canvases(rom)
    over = set(CS_OPAL[0])

    def floor_son(c, p):
        """Sonic without the colours the sprites bring (white there)"""
        s = Composer(rom)
        son(s, *p)
        for y in range(152):
            for x in range(160):
                v = s.p1[y][x]
                if v is not None:
                    c.p1[y][x] = 0xFFF if v in over else v
    groups = [[lambda c, d=d: digit(c, d) for d in range(11)], [lambda c, d=d: conts(c, d) for d in range(10)],
              [lambda c, p=p: floor_son(c, p) for p in poses] + [lambda c: None]]
    d = c.build_groups(groups)
    at = {y: i for i, y in enumerate(d['rows'])}
    a, b = seq(0x1DB64E, 16), seq(0x1DB6CC, 16)                   # AniScr_3DB64E, _3DB6CC: 8 frames, then again faster
    assert [v[:2] for v in a[:8]] == [v[:2] for v in a[8:]] and [v[2] for v in a] == [v[2] for v in b]
    # his poses' steps: waiting (the breath, 60 steps, the hands, 18), worried (16)
    ex = lambda ts: [k for k, n in ts for _ in range(n)]
    br, hd = ex((i, s[2]) for i, s in enumerate(CS_WAIT)), ex((i, s[2]) for i, s in zip((0, 1, 2, 1), CS_WAIT2))
    d['wait'] = [3 * br[t % 60] + hd[t % 18] for t in range(180)]
    d['worry'] = ex((6 + i, s[3]) for i, s in zip((0, 1, 2, 3, 2, 1), CS_WORRY))
    d['out'] = 10
    # the run-off, a place for each of the 60 frames a second: (frame, x from his place) until x $C8 (AniScr_3DB64E:
    # its speeds; Obj_AddSpeedXY, then the script)
    o, sp, x, left, cur, run, end = 0x1DB64E, 0, CS_POS[0] << 8, 0, -1, [], False
    while x >> 8 < 0xC8:
        x0, x = x, x + sp
        if cur >= 0:
            run.append((len(poses) + cur % 8, ((x0 + x) >> 9) - CS_POS[0]))
        if left == 0:
            while True:
                k = rom.b[o]
                if k == 6:
                    assert rom.b[o + 1] == 0x1A
                    sp, o = rom.u16(o + 2), o + 4
                elif k == 0x0E:
                    o += 4
                elif k == 3:
                    left, cur, o = rom.b[o + 1], cur + 1, o + 2
                    break
                else:
                    assert k == 2, hex(o)
                    o = (rom.u16(o + 1) | rom.b[o + 3] << 16) - 0x200000
        left -= 1
        run.append((len(poses) + cur % 8, (x >> 8) - CS_POS[0]))
    d['run'] = run
    fr = []
    for k, p in enumerate(poses + [(x[0], x[1], y[0], y[1], CS_POS[1]) for x, y in zip(a[:8], b)]):
        s = Composer(rom)
        son(s, *p)
        run = k >= len(poses)
        P = {(x, at[y]): s.p1[y][x] for y in range(152) if y in at for x in range(160)
             if s.p1[y][x] is not None and (run or s.p1[y][x] in over)}
        ps = CS_OPAL if run else CS_OPAL[:1]
        cells, st = min((cover_cells(P, ox, oy, ps) for ox in range(-8, 0) for oy in range(-16, 0, 1 if not run else 2)),
                        key=lambda r: (r[1][0] > 10, r[1][2] * 2 + r[1][1]))
        assert st[0] <= 10 and st[1] <= 40, st
        o = bytearray([len(cells)])
        for y, x, pl, _ in cells:
            o += bytes([y + 16, x + 8, pl])
        o += bytes(-len(o) % 16)
        for *_, rows in cells:
            o += sonic.gb_rows(rows)
        fr.append(bytes(o))
    d['frames'] = fr
    d['fpals'] = b''.join(struct.pack('<H', rgb555(v)) for p in CS_OPAL for v in (p[0],) + p)
    return d


PUZ_TILES, PUZ_PALS, PUZ_MAP1, PUZ_MAP2 = 0x04AA32, 0x1D4BD0, 0x05446E, 0x054172
# (highlight palettes, the room, up / right / down / left): BUILD, VIEW, PUZZLE INITIALIZE
PUZ_ITEMS = [({33: 0xAB, 34: 0xAC, 36: 0xAE}, 0x04, (None, 1, 2, None)),
             ({35: 0xAD, 36: 0xAF}, 0x1E, (None, None, 2, 0)),
             ({16: 0xB0}, 0x25, (0, None, None, None))]


# TIME TRIAL, ADVANCED, RANKING; the best times by trial, TOP 5 UPDATE, DATA INITIALIZE (off_3E4273, off_3D4C32; the
# codes: troom.s's own)
TRL_SET, RNK_SET = 0x1D4BE6, 0x1D4C18
TRL_ITEMS = [(st, k + 1, d) for k, (st, _, d) in enumerate(PUZ_ITEMS)]
RNK_ITEMS = [({32: 0xB7, 35: 0xBB}, 1, (None, 1, 2, None)), ({33: 0xB8, 35: 0xBB}, 2, (None, None, 2, 0)),
             ({18: 0xB9}, 3, (0, None, 3, None)), ({19: 0xBA}, 4, (2, None, None, None))]


# ---- Game Option (loc_3CC52A: OptScr_*; ShowVal_*, OptScr_ShowLife, OptScr_ShowSel)
OPT_TILES, OPT_PALS, OPT_MAP1, OPT_MAP2 = 0x0791D2, 0x1CC4D2, 0x079C04, 0x079F00
OPT_NORM, OPT_EASY, OPT_ON, OPT_OFF = 0x07A224, 0x07A234, 0x07A240, 0x07A248
OPT_LIVES = {1: 0x07A252, 3: 0x07A258, 5: 0x07A25E}
OPT_SNTST, OPT_SPCST = 0x07A264, 0x07A2B0
OPT_SEL_Y = (0x1F, 0x2F, 0x3F, 0x4F, 0x5F, 0x6F, 0x8F)          # OptScr_SelPos
OPT_SEL_SPR, OPT_SEL_PAL = 0x77C6, 0x21F                       # Spr_048A_77C6 at x $48


def line_colours(d, nst=1, colf=lambda k, s: k & 0xFFF):
    """what changes the colours of a screen with per-line palettes (menu.s hm_comp: fades, its states' colours colf(key,
    state)): how many colours, how many places of the program they stand in, the 32 of line 0 (2 x the colour), the places
    (address, 2 x the colour), then each state's colours"""
    start = [k for p in d['state'][0] for k in p]
    cols = sorted(set(start) | set(d['skeys']))
    assert len(cols) <= 64 and len(d['sites']) < 256 and len(d['hc']) - 67 <= 0xA00, (len(cols), len(d['sites']), len(d['hc']))
    ix = {k: 2 * i for i, k in enumerate(cols)}
    hm = bytes([len(cols), len(d['sites'])] + [ix[k] for k in start])
    hm += b''.join(struct.pack('<HB', a, ix[k]) for a, k in zip(d['sites'], d['skeys']))
    for s in range(nst):
        hm += b''.join(struct.pack('<H', rgb555(colf(k, s))) for k in cols)
    assert len(hm) <= 0x500, len(hm)
    return hm


def menu_screen(c, states):
    """a rooms' menu (menu.s): the canvas with its palettes line by line (build_hc), and 'hm', what changes its colours
    (fades; states: the items' highlights, {line: 3 colours}): how many colours, how many places of the program they
    stand in, the 32 of line 0 (2 x the colour), the places (address, 2 x the colour), then each state's colours"""
    base = {ln: list(cs) for ln, cs in c.lines.items()}
    ids = {}

    def acts(v):                                    # a tagged pixel's colours in the states
        ln, col = (v >> 12) - 1, v & 0xFFF
        return tuple(st[ln][base[ln].index(col)] if ln in st and col in base[ln] else col for st in states)

    def key(v):
        a = acts(v)
        return v & 0xFFF | (0 if all(x == v & 0xFFF for x in a) else ids.setdefault(a, len(ids) + 1)) << 12
    rows = Composer.fit_rows([c])
    d = c.build_hc(rows=rows, key=key)
    back = {i: a for a, i in ids.items()}
    d['hm'] = line_colours(d, len(states) + 1, lambda k, s: back[k >> 12][s - 1] if s and k >> 12 else k & 0xFFF)
    return d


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
        [lambda c: None, lambda c: c.plane(1, OPT_SNTST, 1, 11, w=10, h=1),            # (new: MenuFlash_*)
         lambda c: c.plane(1, OPT_SNTST, 1, 11, w=10, h=1, line=4)],
        [lambda c: None, lambda c: c.plane(1, OPT_SPCST, 1, 13, w=18, h=1),
         lambda c: c.plane(1, OPT_SPCST, 1, 13, w=18, h=1, line=4)],
        [lambda c: None]]
    groups = []
    for i, vals in enumerate(lines):                # state = value + values x selected
        def sel(c, i=i):
            c.sprite(OPT_SEL_SPR, 0x48, OPT_SEL_Y[i], OPT_SEL_PAL, plane=2)
        groups.append(list(vals) + [lambda c, f=f, s=sel: (f(c), s(c)) for f in vals])
    nv = [len(v) for v in lines]                    # (one line selected at a time)
    d = b.build_groups(groups, hc={}, ok=lambda st: sum(k >= nv[g] for g, k in st.items()) < 2)
    d['nvals'] = nv
    return d



def gby(rows, y):
    """the GBC line showing NGPC line y (the nearest kept one)"""
    return min(range(len(rows)), key=lambda i: abs(rows[i] - y))


# ---- the sound test (SndTest_*): the song's title in the bubble, Sonic at the turntable, five buttons
ST_TILES, ST_MAP2, ST_MAP1 = 0x07AF7E, 0x07C6A0, 0x07C99C       # TDat_27AF7E
ST_PALS, ST_PALS2, ST_CURX = 0x1E57E2, 0x1E580E, 0x1E5812       # MusRoom_*
ST_TITLES, ST_SONGS, ST_FRAMES, ST_CHARS = 0x1E5834, 0x1E58B8, 0x1E58D9, 0x1E591B
ST_GROUPS, ST_HAND, ST_HPAL = 0x1E593C, 0x3462, 0xC7
ST_N = 33
FONT = 0x03F5CA                                                 # (the font's tiles, by character code)
ST_BODY = ((0xA7C0, 0x212), (0xA7DE, 0x211), (0xA7F4, 0x219))   # (SndTest_Load: back to front)
ST_ARM = ((0xA89C, 0xA812), (0xA8A6, 0xA848), (0xA8B0, 0xA87A))  # (AniScr_3E603F's three)


def sound_test(rom):
    """groups: 0 the song's title, 1 the arm, 2 the buttons (+ 6 x the one pressed: the last one lit, its sign orange;
    0 none); states: the backdrop when playing, stopped (the program's own); and the hand"""
    c = Composer(rom, anim={48})
    c.load_tiles(ST_TILES)
    c.load_pals(ST_PALS)
    c.load_pals(ST_PALS2)
    c.plane(2, ST_MAP2)
    c.plane(1, ST_MAP1)
    for o, p in ST_BODY:
        c.sprite(o, 0x50, 0x4C, p)

    def title(c, k):
        o, x, y, s = rom.u32(ST_TITLES + 4 * k) - 0x200000, 5, 1, []
        while rom.b[o]:
            s.append(rom.b[o])
            o += 1
        if k == 26:                                 # (EXTRA's logo: DrawLargeNumber's $1B5, 7 letters)
            s += [1] + list(range(0x1B5, 0x1BC))
        for ch in s:
            if ch == 1:
                x, y = 5, y + 1
                continue
            t = rom.tile_px(rom.b[FONT + 16 * ch:FONT + 16 * ch + 16])
            for j in range(8):
                for i in range(8):
                    c.p1[8 * y + j][8 * x + i] = c.lines[25][t[j][i] - 1] if t[j][i] else None
            x += 1

    def arm(c, k):
        c.sprite(ST_ARM[k][1], 0x50, 0x4C, 0x218)
        c.sprite(ST_ARM[k][0], 0x50, 0x4C, 0x217)

    def recol(c, n, m, line, pid):
        """the cells of plane n's map in a palette line drawn with palette pid"""
        dst, base, pal = (c.p1, 16, rom.palette(pid)) if n == 1 else (c.p2, 32, rom.palette(pid))
        for cy, row in enumerate(tmap(rom, m)):
            for cx, e in enumerate(row):
                if (e >> 9 & 15) + base == line:
                    t = c.tiles[e & 0x1FF]
                    for y in range(8):
                        for x in range(8):
                            v = t[7 - y if e & 0x4000 else y][7 - x if e & 0x8000 else x]
                            if v and 8 * cy + y < 152:
                                dst[8 * cy + y][8 * cx + x] = pal[v - 1]

    def but(c, k):
        if k % 6:
            recol(c, 2, ST_MAP2, 35 + k % 6, 0x23A)
        if k // 6:
            recol(c, 1, ST_MAP1, 19 + k // 6, 0x23B)
    title(c, 0)
    arm(c, 0)
    d = c.build_groups([[lambda c, k=k: title(c, k) for k in range(ST_N)], [lambda c, k=k: arm(c, k) for k in range(3)],
                        [lambda c, k=k: but(c, k) for k in range(36)]],
                       states=[lambda v: rom.palette(0x23D)[0] if v >> 12 else v & 0xFFF],
                       hc=dict(key=lambda v: (v & 0xFFF) | (0x1000 if v >> 12 else 0)))
    tb, fr = obj_frames(rom, [ST_HAND])
    y = gby(d['rows'], 0x84)
    d['hand'] = bytes([len(fr[ST_HAND])]) + bytes(v & 255 for dy, dx, t in fr[ST_HAND] for v in (y + dy + 16, dx + 8, t))
    d['curx'] = bytes(rom.b[ST_CURX + 2 * i] for i in range(5))
    d['songs'] = b''.join(bytes([rom.b[ST_GROUPS + i], rom.b[ST_SONGS + i], rom.b[ST_CHARS + i], 0]) +
                          rom.b[ST_FRAMES + 2 * i:ST_FRAMES + 2 * i + 2] for i in range(ST_N))
    return d, dict(tiles=tb, pals=obj_pal(rom, ST_HPAL))


# ---- ALL CLEAR! (AllClear_*): Sonic, the seven emeralds round him (angle + 2 a step; behind him on the upper half)
AC_PALS, AC_ANGLES, AC_EPALS = 0x1E55D6, 0x1E55EE, 0x1E55F5
AC_TILES1, AC_MAP2, AC_TILES2, AC_MAP1 = 0x042542, 0x050B36, 0x04FB26, 0x056966
AC_EMR, AC_SON = 0x77B4, ((0xBFAC, 0x362), (0xBF9A, 0x361))


def all_clear(rom):
    """-> the screen, its sprites: 'at': for each of the 128 steps of a turn the emerald's y, x (OAM's) and tile (behind
    Sonic: cut to the front plane and his sprites), 'start' the seven's first steps, 'extra' cells for colours the background lacks"""
    c = Composer(rom)
    c.load_tiles(AC_TILES1)
    c.load_tiles(AC_TILES2, 0x96)
    c.load_pals(AC_PALS)
    c.plane(2, AC_MAP2, dy=4)
    c.plane(1, AC_MAP1)
    for o, p in AC_SON:
        c.sprite(o, 0x4C, 0x88, p)
    rows = Composer.fit_rows([c])
    d = c.build_hc(rows=rows)
    d['hma'] = line_colours(d)
    at = {y: i for i, y in enumerate(rows)}
    e = Composer(rom)                               # the emerald, by its palette's indices
    e.sprite(AC_EMR, 80, 80, 0x1A0)
    idx = {v: i + 1 for i, v in enumerate(rom.palette(0x1A0))}
    E = {(x - 80, y - 80): idx[e.p1[y][x]] for y in range(152) for x in range(160) if e.p1[y][x] is not None}
    x0, y0 = min(x for x, _ in E), min(y for _, y in E)
    assert max(x for x, _ in E) - x0 < 16 and max(y for _, y in E) - y0 < 16
    tiles, tid, pos = [], {}, bytearray()
    for k in range(128):
        sin = lambda a: struct.unpack_from('<h', rom.b, sonic.SINE + 2 * a)[0]
        px, py = 0x50 + (sin(2 * k + 64) * 0x3000 >> 16), 0x60 - (sin(2 * k) * 0x1000 >> 16)
        t = tuple(tuple(0 if k < 64 and c.p1[py + y0 + y][px + x0 + x] is not None else E.get((x + x0, y + y0), 0)
                        for x in range(16)) for y in range(16))
        if t not in tid:
            tid[t] = 4 * len(tiles)
            tiles.append(t)
        assert at[py + y0] + 15 == at[py + y0 + 15]
        pos += bytes([at[py + y0] + 16, px + x0 + 8, tid[t] & 255, tid[t] >> 8 << 3])
    tb = b''.join(sonic.gb_rows([r[8 * h:8 * h + 8] for r in t]) for t in tiles for h in range(2))
    miss = (0xB20, 0x070, 0xADF)                    # (Sonic's colours the background's eight palettes leave out)
    P = {(x, at[y]): c.p1[y][x] for y in rows for x in range(160) if c.p1[y][x] == 0x070}         # (his eye)
    cells, _ = min((cover_cells(P, ox, oy, [miss]) for ox in range(-8, 0) for oy in range(-16, 0)),
                   key=lambda r: (len(r[0]), r[1]))
    ex = bytearray([len(cells)])
    for y, x, _, r in cells:
        ex += bytes([y + 16, x + 8, len(tb) // 16])
        tb += sonic.gb_rows(r)
    d['extra'] = bytes(ex)
    d['maps'] = [bytes(m[:360]) + bytes(a | 8 for a in m[360:]) for m in d['maps']]    # (VRAM bank 1: scr.s, after the
    assert d['ntiles'] <= 256 and len(tb) <= 4096                                       #   sprites' in bank 0)
    d['bank1'] = True
    d['at'], d['start'] = bytes(pos), bytes(rom.b[AC_ANGLES + i] // 2 for i in range(7))
    return d, dict(tiles=tb, pals=b''.join(obj_pal(rom, rom.u16(AC_EPALS + 2 * i)) for i in range(7)) +
                   struct.pack('<4H', *(rgb555(v) for v in (0,) + miss)))


# ---- the trials' name entry in English (NameEnt_*): the letters' grid, DELETE, OK (each pressed too); the letters typed,
# the line under the one chosen and the hand on a button: sprites
NE_TILES, NE_PALS, NE_BACK, NE_PAGE, NE_HEAD = 0x073150, 0x1DBC02, 0x07407E, 0x0743F6, 0x073ACE
NE_ALPHA, NE_AX, NE_AY, NE_KX = 0x1DBA76, 0x1DBCC1, 0x1DBCE1, 0x1DBCEC
NE_LINE, NE_HAND, NE_HANDY = 0x46AE, 0x3462, 0x89
NE_BUTS = [(0x471A, 0x58, 0x13C, 0x152, (8, 14)), (0x46F0, 0x88, 0x13D, 0x153, (16, 18))]    # (NameEnt_KeyDel2, _KeyEnd2)
NE_NAMEY = 24


def name_entry(rom):
    import trialroom
    c = Composer(rom)
    c.load_tiles(NE_TILES)
    c.load_pals(NE_PALS)
    c.plane(2, NE_BACK)
    c.plane(1, NE_PAGE, 0, 4)
    c.plane(1, NE_HEAD, 0, 0, h=3)

    def buttons(c, k):                              # k: 0, the one pressed (its letters in palette 1)
        for i, (sp, x, p0, p1, (a, b)) in enumerate(NE_BUTS):
            c.sprite(sp, x, 0x90, p1 if k == i + 1 else p0, plane=2)
            if k == i + 1:
                q = dict(zip(rom.palette(0x138), rom.palette(0x13F)))
                for y in range(136, 144):
                    c.p1[y][8 * a:8 * b] = [q.get(v, v) for v in c.p1[y][8 * a:8 * b]]
    buttons(c, 0)
    d = c.build_groups([[lambda c, k=k: buttons(c, k) for k in range(3)]], hc={})
    d['hma'] = line_colours(d)
    al = [rom.b[NE_ALPHA + 2 * i] for i in range(48)]
    tb = bytearray()
    for k in al:
        o = trialroom.FONT + 16 * k
        t = rom.tile_px(rom.b[o:o + 16]) if k else [[0] * 8] * 8
        for r in t + [[0] * 8] * 8:
            tb += bytes(sum((v >> b & 1) << (7 - x) for x, v in enumerate(r)) for b in (0, 1))
    t2, fr = obj_frames(rom, [NE_LINE, NE_HAND], len(tb) // 16)
    tb += t2
    assert len(tb) <= 0x800, len(tb)
    d['alpha'] = bytes(al)
    d['ys'] = bytes([gby(d['rows'], NE_NAMEY) + 16] + [gby(d['rows'], rom.u16(NE_AY + 2 * i)) + 16 for i in range(3)])
    x = [rom.u16(NE_AX + 2 * i) for i in range(16)]
    (dy, dx, t), = fr[NE_LINE]
    assert dy == 0 and all(v == x[0] + 8 * i for i, v in enumerate(x))
    d['x0'], d['lt'] = x[0] + dx + 8, t
    y = gby(d['rows'], NE_HANDY)
    d['hand'] = bytes([len(fr[NE_HAND])]) + bytes(v & 255 for dy, dx, t in fr[NE_HAND] for v in (y + dy + 16, dx + 8, t))
    d['kx'] = bytes(rom.b[NE_KX:NE_KX + 2])
    return d, dict(tiles=bytes(tb), pals=(obj_pal(rom, 0x138) + obj_pal(rom, 0x2C7)).ljust(64, b'\0'))
