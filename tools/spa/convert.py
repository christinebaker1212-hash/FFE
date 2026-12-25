"""Sonic Pocket Adventure -> Game Boy Color: build-time conversion of a level's two planes.

On the NGPC both scroll planes of a level follow one camera (spa.asm SomeLvlDraw2 sets plane 1 and
plane 2 to the same position), so the GBC draws them as one background: every 8x8 cell becomes the
merge of its plane-1 tile over its plane-2 tile (plane 1's colour 0 shows plane 2, plane 2's colour 0
the level's backdrop). A merged cell keeps at most 4 colours (the GBC's BG palettes have 4): cells
with more lose their least-used colours to their nearest kept ones. The level's cells then share 8
BG palettes of 4 colours, packed greedily by use; a cell whose colours no palette holds takes the
palette that draws it closest.
"""
from collections import Counter, defaultdict

from rom import Rom, rgb


TRAJ = {}                   # a level's cycle tags (set by Level._use): tag -> (cycle, colours by palette, shares)
ANIM = 2                    # (a cycling colour drawn still: its mean distance over the states, ANIM times)
NEVER = 1.6                 # (and that much more when the colour is right in none of them, FAR from each)
FAR = 12000
BLINK = 2                   # (a still colour drawn with a cycling one weighs double: it would blink)


def dist0(a, b):
    ra, ga, ba = rgb(a & 0xFFF)
    rb, gb, bb = rgb(b & 0xFFF)
    return (ra - rb) ** 2 * 3 + (ga - gb) ** 2 * 4 + (ba - bb) ** 2 * 2


def dist(a, b):
    """how far colour b is from a when it stands for it. A colour's bits 12+ tag an animated one. A level's
    palette cycles (TRAJ): the distance is the mean over the cycle's time (a cycling colour drawn still is
    wrong in some states only; a still one drawn with a cycling colour blinks: the worst state, BLINK times).
    Other tags (screens.py: the palette line of an animated one): two colours of different tags never stand
    for each other"""
    ta, tb = a >> 12, b >> 12
    if ta == tb:
        return dist0(a, b)
    A, B = TRAJ.get(ta), TRAJ.get(tb)
    if (ta and not A) or (tb and not B):
        return dist0(a, b) + 1000000
    if A and B:
        if A[0] == B[0]:                    # (two phases of one cycle as one: they would move together, ANIM times)
            return ANIM * sum(w * dist0(x, y) for x, y, w in zip(A[1], B[1], A[2]))
        return sum(u * w * dist0(x, y) for x, u in zip(A[1], A[2]) for y, w in zip(B[1], B[2]))
    if A:
        d = [dist0(x, b) for x in A[1]]     # (a colour right in none of the states: NEVER times)
        return ANIM * (NEVER if min(d) > FAR else 1) * sum(w * x for x, w in zip(d, A[2]))
    return BLINK * max(dist0(a, y) for y in B[1])


def merged_cell(tiles, n, p1, p2, bg, e1, e2):
    """8x8 colours (12-bit) of plane-1 entry e1 over plane-2 entry e2"""
    t1, t2 = e1 & 0x1FF, e2 & 0x1FF
    c1, c2 = (e1 >> 9) & 15, (e2 >> 9) & 31          # (plane 2's bit 13, unused by the levels: build.py capsules)
    out = []
    for y in range(8):
        row = []
        for x in range(8):
            v = 0
            if t1 < n:
                sy = 7 - y if e1 & 0x4000 else y
                sx = 7 - x if e1 & 0x8000 else x
                v = tiles[t1][sy][sx]
            if v:
                row.append(p1[c1][v - 1] if c1 < len(p1) else 0)
                continue
            if t2 < n:
                sy = 7 - y if e2 & 0x4000 else y
                sx = 7 - x if e2 & 0x8000 else x
                v = tiles[t2][sy][sx]
            row.append((p2[c2][v - 1] if c2 < len(p2) else 0) if v else bg)
        out.append(row)
    return out


def reduce4(px, counts, wcnt=None):
    """colours of a cell down to 4: the least used merged into their nearest kept colour"""
    cols = sorted(counts, key=lambda c: -counts[c])
    keep, drop = cols[:4], cols[4:]
    if drop and any(c >> 12 in TRAJ for c in cols):     # (with a level's cycling colours: the four that leave
        from itertools import combinations             #   the smallest error, by dist's rules for them; wcnt:
        wc = wcnt or counts                             #   the pixels' weights, a ring's count more)
        keep = list(min(combinations(cols, 4), key=lambda k: sum(n * min(dist(c, x) for x in k)
                                                                  for c, n in wc.items() if c not in k)))
        drop = [c for c in cols if c not in keep]
    m = {c: c for c in keep}
    for c in drop:
        m[c] = min(keep, key=lambda k: dist(c, k))
    return [[m[c] for c in row] for row in px], keep


class Level:
    def __init__(self, rom, index):
        self.rom = rom
        self.index = index
        self.lv = lv = rom.level(index)
        self.tiles, self.n = rom.level_tiles(lv)
        self.p1 = rom.level_pals(lv, 1)
        self.p2 = rom.level_pals(lv, 2)
        self.bg = rom.palette(lv['bg_pal'])[0]
        self.b1 = rom.block_ids(lv, 1)
        self.b2 = rom.block_ids(lv, 2)
        # the level's palette cycles (rom.pal_cycles): a colour that changes carries a tag in its bits 12+ (its
        # number + 1 in cyc_tags: the cycle and the colour's values in the cycle's palettes), so the packing
        # keeps it apart from every other colour and the build can list where it ended up. The NGPC changes
        # the last palette line holding the id, in each plane (GetBGPalIDs), or one slot.
        # cyc_states: per cycle [(steps, palette number)]; cyc_w: the palettes' shares of the cycle's time
        self.cyc = rom.pal_cycles(lv)[:4]
        self.cyc_tags, self.cyc_states, self.cyc_w = [], [], []
        for k, (base, lst, slot) in enumerate(self.cyc):
            pids = []
            for _, pid in lst:
                if pid not in pids:
                    pids.append(pid)
            tot = sum(n for n, _ in lst)
            self.cyc_states.append([(n, pids.index(pid)) for n, pid in lst])
            self.cyc_w.append(tuple(sum(n for n, q in lst if q == pid) / tot for pid in pids))
            for plane, pl in ((1, self.p1), (2, self.p2)):
                if slot is None:
                    ids = rom.level_pal_ids(lv, plane)
                    at = [i for i, v in enumerate(ids) if v == base]
                    if not at:
                        continue
                    ln = at[-1]
                elif slot >> 4 == plane and (slot & 15) < len(pl):
                    ln = slot & 15
                else:
                    continue
                line = list(rom.palette(pids[0]))
                for i in range(3):
                    traj = tuple(rom.palette(pid)[i] for pid in pids)
                    if len(set(traj)) > 1:
                        if (k, traj) not in self.cyc_tags:
                            self.cyc_tags.append((k, traj))
                        line[i] = traj[0] | (self.cyc_tags.index((k, traj)) + 1) << 12
                pl[ln] = line
        assert len(self.cyc_tags) < 16
        Level._use(self)
        self._blk = {}
        self.cells = None                       # (e1, e2) -> merged 8x8 colours
        self.uses = Counter()

    def _use(self):
        """this level's cycle tags for dist (one level is converted at a time)"""
        TRAJ.clear()                                # (other users of the packing, without cycles: none)
        TRAJ.update({n + 1: (k, t, self.cyc_w[k]) for n, (k, t) in enumerate(getattr(self, 'cyc_tags', ()))})

    def block(self, b):
        if b not in self._blk:
            self._blk[b] = self.rom.block(self.lv, b)
        return self._blk[b]

    def entry(self, cx, cy):
        """the plane-1 / plane-2 tile-map entries of cell (cx, cy)"""
        bx, by = cx >> 2, cy >> 2
        return (self.block(self.b1[by][bx])[cy & 3][cx & 3],
                self.block(self.b2[by][bx])[cy & 3][cx & 3])

    def merge(self, removable=(), extra=()):
        """removable: cells (cx, cy) whose plane-1 tile an object can remove (the breakable walls,
        spa.asm sub_3986F5): each needs its (0, plane 2) variant too; extra: more cells (keys) to make
        (card.py: the title cards' plane-2 variants)"""
        Level._use(self)
        lv = self.lv
        for by in range(lv['size_y']):
            for bx in range(lv['size_x']):
                k1, k2 = self.block(self.b1[by][bx]), self.block(self.b2[by][bx])
                for ry in range(4):
                    for rx in range(4):
                        self.uses[(k1[ry][rx], k2[ry][rx])] += 1
        # rings: plane-1 tiles 1-4 (spa.asm sub_3986A5); a collected ring leaves map entry 0 in
        # plane 1, so each ring cell has a variant (0, plane 2) that must exist as a cell
        self.rings = sorted(k for k in self.uses if 1 <= (k[0] & 0x1FF) <= 4)
        for k in self.rings:
            if (0, k[1]) not in self.uses:
                self.uses[(0, k[1])] += 1
        walls = set()
        for cx, cy in removable:
            if 0 <= cx < lv['size_x'] * 4 and 0 <= cy < lv['size_y'] * 4:
                key = self.entry(cx, cy)
                if (key[0] & 0x1FF or key[0] >> 16) and key not in self.rings:
                    walls.add(key)
        self.walls = sorted(walls)
        for k in extra:
            if k not in self.uses:
                self.uses[k] += 1
        for k in self.walls:
            if (0, k[1]) not in self.uses:
                self.uses[(0, k[1])] += 1
        for x0, x1, y0, y1, w in getattr(self, 'keep_areas', ()):     # (build.py KEEP_AREAS: places looked at long,
            h = lv['size_y'] * 32                                       #   a boss's arena: their cells weighted;
            ks = {self.entry(cx, cy) for cy in range((h - y1) // 8, (h - y0) // 8 + 1)   #   X, Y bottom-up as the
                  for cx in range(x0 // 8, x1 // 8 + 1)}                                  #   objects')
            for k in ks:
                self.uses[k] *= w
        for k, w in getattr(self, 'keep_cells', {}).items():    # (cells of their own weight: build.py slot_keys)
            self.uses[k] = max(self.uses[k], w)
        cb = getattr(self, 'cap_base', None)       # (the capsule's cells, build.py capsules: seen once,
        if cb is not None:                          #   at the act's end: weighted to keep their colours)
            for k in self.uses:
                if (k[1] & 0x1FF) >= cb:
                    self.uses[k] *= self.CAP_W
        ringset = set(self.rings)
        self.cells = {}
        self.colsets = {}
        self.front = {}                         # plane 1's opaque pixels (the NGPC draws plane 1
        for key in self.uses:                   #   in front of the player, plane 2 behind)
            px = merged_cell(self.tiles, len(self.tiles), self.p1, self.p2, self.bg, key[0] & 0xFFFF, key[1])
            if key[0] >> 16:                    # (build.py capsules: sprite pixels over the cell)
                g = self.ovl[key[0] >> 16]
                px = [[g[y][x] if g[y][x] is not None else px[y][x] for x in range(8)] for y in range(8)]
            e1 = key[0]
            t1 = e1 & 0x1FF
            fm = [[False] * 8 for _ in range(8)]
            if t1 < len(self.tiles):
                for y in range(8):
                    for x in range(8):
                        sy = 7 - y if e1 & 0x4000 else y
                        sx = 7 - x if e1 & 0x8000 else x
                        fm[y][x] = self.tiles[t1][sy][sx] != 0
            self.front[key] = fm
            cnt = Counter(c for row in px for c in row)
            if len(cnt) > 4:
                wc = None
                if key in ringset:
                    wc = Counter()
                    for y in range(8):
                        for x in range(8):
                            wc[px[y][x]] += self.RING_C if fm[y][x] else 1
                px, keep = reduce4(px, cnt, wc)
            self.cells[key] = px
            self.colsets[key] = frozenset(c for row in px for c in row)
        return self

    RING_PAL = False
    PR_W = {}                                   # (plane-1 entries, flips off: Sonic is held behind them, their priority
                                                #   weighs more: build.py)
    CAP_W = 300
    REFINE = 30                                 # refinement rounds (_refine)
    RING_W = 5                                  # (a ring pixel's error counts this much more)
    RING_WS = {0: 16, 1: 16, 2: 8, 3: 16, 4: 8, 5: 16, 6: 16, 7: 16, 9: 8, 10: 8, 11: 8}   # (measured: every
                                                #   ring golden, the background as good as with the others)
    BACK_W = 1                                  # (what is behind a ring in its cell: regions.py)
    BACK_WS = {0: 4, 2: 4, 3: 4, 4: 4, 5: 4, 7: 8, 9: 4, 10: 4, 11: 4}         # (measured with them: fewer rings
                                                #   in squares of another colour)
    STARTS = (1, 4, 18, 60)                     # (the search begun from the palettes of these ring weights: the best kept)
    RING_C = 3                                  # (and, in a cell with cycling colours, the ring itself this much
                                                #   more than what is behind it: a ring keeps its colours there,
                                                #   the cell may stand still)

    def pack_palettes(self, npal=8):
        """8 palettes of 4 colours, by agglomerative clustering of the cells' colour sets: each
        cluster weighs its colours by pixels drawn (cells x uses); two clusters whose colours fit 4
        merge for free (the most shared colours first); then, while more than npal remain, the pair
        whose merge costs least (its 4 most-drawn colours kept, the others' pixels x distance to
        the nearest kept)"""
        Level._use(self)
        # the rings (as the NGPC: white, yellow, dark gold) get a palette of their own with the colour
        # most often behind them; the ring cells over it alone then show exactly
        ringpal = None
        rings = getattr(self, 'rings', ())
        if rings and getattr(self, 'RING_PAL', False):
            rc = set(self.p1[(rings[0][0] >> 9) & 15])
            bg = Counter()
            for k in rings:
                for row in self.cells[k]:
                    for c in row:
                        if c not in rc:
                            bg[c] += self.uses[k]
            if bg:
                ringpal = sorted(rc | {bg.most_common(1)[0][0]})
                npal -= 1
        # rings over cycling colours (a waterfall): the search below does not find a palette with the ring's and
        # the cycle's colours by single swaps, so it starts with the four colours that draw those cells best
        rcyc = None
        rk = [k for k in rings if any(c >> 12 in TRAJ for c in self.colsets[k])]
        if rk and npal > 4 and not getattr(self, 'arena', ()):
            from itertools import combinations
            rw = Counter()
            for k in rk:
                fm = self.front[k]
                for y, row in enumerate(self.cells[k]):
                    for x, c in enumerate(row):
                        rw[c] += self.uses[k] * (self.RING_C if fm[y][x] else 1)
            cols = [c for c, _ in rw.most_common(10)]
            rcyc = sorted(min(combinations(cols, min(4, len(cols))), key=lambda p: sum(
                n * min(dist(c, x) for x in p) for c, n in rw.items())))
            npal -= 1
        cw = defaultdict(Counter)                  # colour set -> colour -> pixels drawn
        for key, px in self.cells.items():
            s = self.colsets[key]
            if ringpal and s <= set(ringpal):
                continue
            for row in px:
                for c in row:
                    cw[s][c] += self.uses[key]
        clusters = [Counter(v) for v in cw.values()]

        def cost(w):
            if len(w) <= 4:
                return 0
            keep = [c for c, _ in w.most_common(4)]
            return sum(n * min(dist(c, k) for k in keep) for c, n in w.items() if c not in keep)

        def free_pair():
            best = None
            for i in range(len(clusters)):
                for j in range(i + 1, len(clusters)):
                    u = set(clusters[i]) | set(clusters[j])
                    if len(u) <= 4:
                        sh = len(set(clusters[i]) & set(clusters[j]))
                        if best is None or sh > best[0]:
                            best = (sh, i, j)
            return best
        while True:
            fp = free_pair()
            if fp is None:
                break
            _, i, j = fp
            clusters[i] = clusters[i] + clusters[j]
            del clusters[j]
        while len(clusters) > npal:
            best = None
            for i in range(len(clusters)):
                for j in range(i + 1, len(clusters)):
                    c = cost(clusters[i] + clusters[j]) - cost(clusters[i]) - cost(clusters[j])
                    if best is None or c < best[0]:
                        best = (c, i, j)
            _, i, j = best
            clusters[i] = clusters[i] + clusters[j]
            del clusters[j]
        self.pals = [sorted(c for c, _ in w.most_common(4)) for w in clusters]
        if ringpal:
            self.pals.append(ringpal)
        if rcyc:
            self.pals.append(rcyc)
        arena, ak = getattr(self, 'arena', ()), getattr(self, 'arena_k', 8)
        if arena:                                   # (a boss's arena: its cells on palettes 0 .. arena_k - 1,
            import copy                             #   the others free for the boss: palettes 0 .. arena_k - 1
                                                    #   packed for the arena alone, the rest for the other cells)
            def sub(keys, n):
                S = copy.copy(self)
                S.arena, S.REFINE = (), 0
                S.cells = {k: self.cells[k] for k in keys}
                S.colsets = {k: self.colsets[k] for k in keys}
                S.uses = Counter({k: self.uses[k] for k in keys})
                S.rings = []
                S.pack_palettes(n)
                return S.pals
            ka = [k for k in self.cells if k in arena]
            self.pals = sub(ka, ak)
            self.pals += sub([k for k in self.cells if k not in arena], npal - len(self.pals))
        self.cell_pal = {}
        for key, s in self.colsets.items():
            exact = [i for i, p in enumerate(self.pals) if s <= set(p) and (key not in arena or i < ak)]
            if exact:
                self.cell_pal[key] = exact[0]
            else:                                   # (the palette drawing the cell's pixels closest)
                cnt = Counter(c for row in self.cells[key] for c in row)
                self.cell_pal[key] = min(range(min(ak, len(self.pals)) if key in arena else len(self.pals)), key=lambda i: sum(
                    n * min(dist(c, k) for k in self.pals[i]) for c, n in cnt.items()))
        if getattr(self, 'REFINE', Level.REFINE):
            w = Level.RING_WS.get(getattr(self, 'index', None), Level.RING_W)
            self.BACK_W = Level.BACK_WS.get(getattr(self, 'index', None), Level.BACK_W)
            pals, best = self.pals, None
            for w0 in Level.STARTS:
                self.pals, self.RING_W = [list(p) for p in pals], w0
                Level._refine(self)
                self.RING_W = w
                t = Level._refine(self)
                if best is None or t < best[0]:
                    best = (t, self.pals, self.cell_pal)
            _, self.pals, self.cell_pal = best
        return self

    def _refine(self):
        """the packed palettes improved: a local search (one colour of one palette swapped for another
        colour the level uses, kept when the level's total error drops; cells then on the palette
        drawing them closest), k-means rounds between. Error: pixels x uses x the colour distance; a
        ring's pixels weigh RING_W more (the NGPC's ring colours where a cell allows)"""
        import numpy as np
        from itertools import combinations
        rings = set(getattr(self, 'rings', ()))
        keys = list(self.cells)
        cols = sorted({c for k in keys for c in self.colsets[k]} | {c for p in self.pals for c in p})
        ci = {c: i for i, c in enumerate(cols)}
        D = np.array([[dist(a, b) for b in cols] for a in cols], dtype=np.float64)
        W = np.zeros((len(keys), len(cols)))
        for r, k in enumerate(keys):
            w = self.uses[k] * (getattr(self, 'RING_W', 1) if k in rings else 1) * \
                (getattr(self, 'ARENA_W', 1) if k in getattr(self, 'arena', ()) else 1)
            fm = self.front[k] if k in rings and any(c >> 12 in TRAJ for c in self.colsets[k]) else None
            for y, row in enumerate(self.cells[k]):
                for x, c in enumerate(row):
                    W[r, ci[c]] += w * self.RING_C if fm and fm[y][x] else w
        pals = [[ci[c] for c in p] for p in self.pals]

        arena, ak = getattr(self, 'arena', ()), getattr(self, 'arena_k', 8)
        amask = np.array([k in arena for k in keys])

        def perr(p, i=0):                           # each cell's error drawn by palette p (number i: an
            e = W @ D[:, p].min(axis=1)             #   arena cell never on a boss palette)
            if i >= ak:
                e = np.where(amask, 1e18, e)
            return e
        E = np.stack([perr(p, i) for i, p in enumerate(pals)], axis=1)
        total = E.min(axis=1).sum()
        used = np.nonzero(W.sum(axis=0))[0]
        improved = True
        rounds = 0
        while improved and rounds < getattr(self, 'REFINE', Level.REFINE):
            improved = False
            rounds += 1
            for i in range(len(pals)):
                others = np.delete(E, i, axis=1).min(axis=1) if len(pals) > 1 else np.full(len(keys), np.inf)
                for slot in range(len(pals[i])):
                    best = None
                    for c in used:
                        if c in pals[i]:
                            continue
                        p = pals[i][:slot] + [c] + pals[i][slot + 1:]
                        e = perr(p, i)
                        t = np.minimum(others, e).sum()
                        if t < total - 1e-6 and (best is None or t < best[0]):
                            best = (t, p, e)
                    if best:
                        total, pals[i], E[:, i] = best[0], best[1], best[2]
                        improved = True
            # k-means: each palette's best 4 colours for the cells it now draws
            a = E.argmin(axis=1)
            for i in range(len(pals)):
                m = a == i
                if not m.any():
                    continue
                agg = W[m].sum(axis=0)
                cand = list(np.argsort(-agg)[:12])
                cand = [c for c in cand if agg[c] > 0] or pals[i]
                k = min(4, len(cand))
                bp = min(combinations(cand, k), key=lambda p: agg @ D[:, list(p)].min(axis=1))
                e = perr(list(bp), i)
                E2 = E.copy()
                E2[:, i] = e
                t = E2.min(axis=1).sum()
                if t < total - 1e-6:
                    total, pals[i], E = t, list(bp), E2
                    improved = True
        self.pals = [sorted(cols[c] for c in p) for p in pals]
        self.cell_pal = {}
        for r, key in enumerate(keys):
            s = self.colsets[key]
            exact = [i for i, p in enumerate(self.pals) if s <= set(p) and (key not in arena or i < ak)]
            self.cell_pal[key] = exact[0] if exact else int(E[r].argmin())
        return total

    def ring_pals(self):
        """each ring cell on the palette that draws the whole cell best, the ring's own pixels first (the packing saw it
        cut down to 4 colours, often without one of the ring's)"""
        arena, ak = getattr(self, 'arena', ()), getattr(self, 'arena_k', 0)
        for k in getattr(self, 'rings', ()):
            px = merged_cell(self.tiles, len(self.tiles), self.p1, self.p2, self.bg, k[0], k[1])
            fm = self.front[k]
            w = Counter()
            for y in range(8):
                for x in range(8):
                    w[px[y][x]] += self.RING_W if fm[y][x] else 1
            e = [sum(n * min(dist(c, q) for q in pal) for c, n in w.items()) if k not in arena or i < ak else 1e18
                 for i, pal in enumerate(self.pals)]
            p = self.cell_pal[k]
            q = min(getattr(self, 'allow', {}).get(k, range(len(e))), key=lambda i: (e[i], i != p))
            if e[q] < e[p]:
                self.cell_pal[k] = q
                self.cells[k] = px

    def priority(self):
        """the GBC's BG priority for the foreground: a cell with plane-1 pixels gets it (its colours
        1-3 cover sprites, colour 0 does not), if that shows less wrong than the sprites in front of it"""
        Level._use(self)
        self.ring_pals()
        self.prio = {k: any(any(r) for r in self.front[k]) for k in self.cells}
        # each palette's colour 0 the one that shows the least wrong over its cells, each cell with priority or without,
        # whichever is better (_pr_cost); then a cell whose colours several palettes hold on the one where it is
        # best; and again. (A palette of 3 colours takes colour 0's copy: its foreground is never on colour 0)
        rings = set(getattr(self, 'rings', ()))
        arena, ak = getattr(self, 'arena', ()), getattr(self, 'arena_k', 0)
        al = getattr(self, 'allow', {})             # (regions.py: the palettes a cell may have)
        keys = [k for k, pr in self.prio.items() if pr and k not in rings]
        cc = {}

        def cost(k, p, c0):
            pal = self.pals[p]
            q = (k, tuple(pal), c0, len(pal) >= 4)
            if q not in cc:
                fr = bk = f0 = 0
                for y in range(8):
                    for x in range(8):
                        c = pal[self._near(self.cells[k][y][x], pal)]
                        if self.front[k][y][x]:
                            fr += 1
                            f0 += c == c0 and len(pal) >= 4
                        else:
                            bk += c != c0
                cc[q] = min(fr, 2 * bk + f0) * self.uses[k] * self.PR_W.get(k[0] & 0x1FFF, 1)
            return cc[q]
        for rnd in range(4):
            for i, pal in enumerate(self.pals):
                mine = [k for k in keys if self.cell_pal[k] == i]
                if mine:
                    c0 = min(pal, key=lambda c: (sum(cost(k, i, c) for k in mine), pal.index(c)))
                    pal.remove(c0)
                    pal.insert(0, c0)
            mv = 0
            for k in keys:
                p = self.cell_pal[k]
                if self.colsets[k] <= set(self.pals[p]):
                    ok = [i for i, pal in enumerate(self.pals) if self.colsets[k] <= set(pal) and
                          (i in al[k] if k in al else k not in arena or i < ak)]
                    q = min(ok, key=lambda i: (cost(k, i, self.pals[i][0]), i != p))
                    mv += q != p
                    self.cell_pal[k] = q
            if not mv:
                break
        self.dup = {}                           # palette -> index of colour 0's copy
        for i, pal in enumerate(self.pals):
            if len(pal) < 4 and any(self.cell_pal[k] == i for k in keys):
                pal.append(pal[0])
                self.dup[i] = len(pal) - 1
        # a priority cell's pixels off colour 0 cover the sprites whole, also those of the background behind the
        # foreground (a flower before the hills cut an 8 x 8 hole into Sonic); the foreground's on colour 0 let them
        # through. No priority where that would show worse than the sprites passing in front of the cell, and none for
        # the rings (taken as Sonic gets to them)
        for k, pr in self.prio.items():
            if pr:
                p, pal = self.cell_pal[k], self.pals[self.cell_pal[k]]
                fr = bk = f0 = 0
                for y in range(8):
                    for x in range(8):
                        i = self._near(self.cells[k][y][x], pal)
                        if self.front[k][y][x]:
                            fr += 1
                            f0 += i == 0 and p not in self.dup
                        else:
                            bk += i != 0
                if k in rings or 2 * bk + f0 >= fr:
                    self.prio[k] = False
        return self

    def _near(self, c, pal):
        return min(range(len(pal)), key=lambda i: (dist(c, pal[i]), i))

    def pal_of(self, key):
        """the colours the cell is drawn with (its palette, or the palette swapped in where it shows: pal_merge)"""
        return getattr(self, 'pal_over', {}).get(key) or self.pals[self.cell_pal[key]]

    def pal_merge(self, src, dst):
        """palette src's cells onto palette dst (after priority()): where they show, dst holds src's colours
        (a palette swapped by the camera's place: build.py, bgc.s); the palettes after src move down one"""
        assert src > dst and len(self.pals[src]) == len(self.pals[dst]) == 4
        self.pal_over = getattr(self, 'pal_over', {})
        alt = self.pals[src]
        moved = [k for k, p in self.cell_pal.items() if p == src]
        assert not any(self.prio.get(k) for k in moved) or (src in self.dup) == (dst in self.dup)
        for k, p in list(self.cell_pal.items()):
            if p == src:
                self.cell_pal[k] = dst
                self.pal_over[k] = alt
            elif p > src:
                self.cell_pal[k] = p - 1
        del self.pals[src]
        self.dup = {(i - 1 if i > src else i): v for i, v in self.dup.items() if i != src}
        self.pal_alt = (dst, alt, moved)
        return self

    def gbc_index(self, key):
        """the cell's 8 x 8 palette indices (0-3)"""
        p = self.cell_pal[key]
        pal = Level.pal_of(self, key)          # (also screens.py's _Bg)
        pr = getattr(self, 'prio', {}).get(key, False)
        out = []
        for y, row in enumerate(self.cells[key]):
            r = []
            for x, c in enumerate(row):
                i = self._near(c, pal)
                if pr and i == 0 and self.front[key][y][x]:
                    i = getattr(self, 'dup_over', {}).get(key, self.dup.get(p, 0))
                r.append(i)
            out.append(r)
        return out

    def ring_frames(self, key, frames):
        """the ring cell's 4 animation frames as 8 x 8 palette indices: RingTileData's frame f
        (4 tiles of 16 bytes: tiles 1-4) in place of plane 1's tile, over plane 2"""
        e1, e2 = key
        t1 = e1 & 0x1FF
        pal = self.pal_of(key)
        out = []
        for f in range(4):
            tp = self.rom.tile_px(frames[64 * f + 16 * (t1 - 1):64 * f + 16 * t1])
            c1 = (e1 >> 9) & 15
            base = merged_cell(self.tiles, len(self.tiles), self.p1, self.p2, self.bg, 0x1FF, e2)
            ix = []
            for y in range(8):
                row = []
                for x in range(8):
                    sy = 7 - y if e1 & 0x4000 else y
                    sx = 7 - x if e1 & 0x8000 else x
                    v = tp[sy][sx]
                    c = (self.p1[c1][v - 1] if c1 < len(self.p1) else 0) if v else base[y][x]
                    i = self._near(c, pal)
                    row.append(i)
                ix.append(row)
            out.append(ix)
        return out

    def gbc_cell(self, key):
        """the cell as the GBC shows it: each colour the nearest of its palette's"""
        pal = Level.pal_of(self, key)
        return [[pal[i] for i in row] for row in self.gbc_index(key)]

    def stats(self):
        exact = sum(1 for k, s in self.colsets.items() if s <= set(self.pal_of(k)))
        return dict(cells=len(self.cells), palettes=len(self.pals), exact=exact,
                    remapped=len(self.cells) - exact)
