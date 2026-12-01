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


def dist(a, b):
    """(a colour's bits 12+ tag the palette line of an animated one: screens.py; two colours of
    different tags never stand for each other)"""
    ra, ga, ba = rgb(a & 0xFFF)
    rb, gb, bb = rgb(b & 0xFFF)
    d = (ra - rb) ** 2 * 3 + (ga - gb) ** 2 * 4 + (ba - bb) ** 2 * 2
    return d if a >> 12 == b >> 12 else d + 1000000


def merged_cell(tiles, n, p1, p2, bg, e1, e2):
    """8x8 colours (12-bit) of plane-1 entry e1 over plane-2 entry e2"""
    t1, t2 = e1 & 0x1FF, e2 & 0x1FF
    c1, c2 = (e1 >> 9) & 15, (e2 >> 9) & 15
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


def reduce4(px, counts):
    """colours of a cell down to 4: the least used merged into their nearest kept colour"""
    cols = sorted(counts, key=lambda c: -counts[c])
    keep, drop = cols[:4], cols[4:]
    m = {c: c for c in keep}
    for c in drop:
        m[c] = min(keep, key=lambda k: dist(c, k))
    return [[m[c] for c in row] for row in px], keep


class Level:
    def __init__(self, rom, index):
        self.rom = rom
        self.lv = lv = rom.level(index)
        self.tiles, self.n = rom.level_tiles(lv)
        self.p1 = rom.level_pals(lv, 1)
        self.p2 = rom.level_pals(lv, 2)
        self.bg = rom.palette(lv['bg_pal'])[0]
        self.b1 = rom.block_ids(lv, 1)
        self.b2 = rom.block_ids(lv, 2)
        self._blk = {}
        self.cells = None                       # (e1, e2) -> merged 8x8 colours
        self.uses = Counter()

    def block(self, b):
        if b not in self._blk:
            self._blk[b] = self.rom.block(self.lv, b)
        return self._blk[b]

    def entry(self, cx, cy):
        """the plane-1 / plane-2 tile-map entries of cell (cx, cy)"""
        bx, by = cx >> 2, cy >> 2
        return (self.block(self.b1[by][bx])[cy & 3][cx & 3],
                self.block(self.b2[by][bx])[cy & 3][cx & 3])

    def merge(self, removable=()):
        """removable: cells (cx, cy) whose plane-1 tile an object can remove (the breakable walls,
        spa.asm sub_3986F5): each needs its (0, plane 2) variant too"""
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
        for k in self.walls:
            if (0, k[1]) not in self.uses:
                self.uses[(0, k[1])] += 1
        cb = getattr(self, 'cap_base', None)       # (the capsule's cells, build.py capsules: seen once,
        if cb is not None:                          #   at the act's end: weighted to keep their colours)
            for k in self.uses:
                if (k[1] & 0x1FF) >= cb:
                    self.uses[k] *= self.CAP_W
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
                px, keep = reduce4(px, cnt)
            self.cells[key] = px
            self.colsets[key] = frozenset(c for row in px for c in row)
        return self

    RING_PAL = False
    CAP_W = 300
    REFINE = 30                                 # refinement rounds (_refine)
    RING_W = 4                                  # (a ring pixel's error counts this much more)

    def pack_palettes(self, npal=8):
        """8 palettes of 4 colours, by agglomerative clustering of the cells' colour sets: each
        cluster weighs its colours by pixels drawn (cells x uses); two clusters whose colours fit 4
        merge for free (the most shared colours first); then, while more than npal remain, the pair
        whose merge costs least (its 4 most-drawn colours kept, the others' pixels x distance to
        the nearest kept)"""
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
            Level._refine(self)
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
            for row in self.cells[k]:
                for c in row:
                    W[r, ci[c]] += w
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

    def priority(self):
        """the GBC's BG priority for the foreground: a cell with plane-1 pixels gets it (its colours
        1-3 cover sprites, colour 0 does not); each palette's colour 0 becomes the colour most of its
        priority cells show behind the foreground, and a foreground pixel of that colour takes a copy
        of it at another index (or the nearest other colour when the palette is full)"""
        from collections import Counter
        self.prio = {k: any(any(r) for r in self.front[k]) for k in self.cells}
        back = [Counter() for _ in self.pals]   # behind the foreground, in priority cells
        frnt = [Counter() for _ in self.pals]   # in the foreground
        for k, pr in self.prio.items():
            if not pr:
                continue
            p = self.cell_pal[k]
            pal = self.pals[p]
            for y in range(8):
                for x in range(8):
                    c = pal[self._near(self.cells[k][y][x], pal)]
                    (frnt if self.front[k][y][x] else back)[p][c] += self.uses[k]
        for i, pal in enumerate(self.pals):
            if back[i]:
                full = len(pal) >= 4
                c0 = max(pal, key=lambda c: (back[i][c] - (frnt[i][c] if full else 0), -pal.index(c)))
                pal.remove(c0)
                pal.insert(0, c0)
        self.dup = {}                           # palette -> index of colour 0's copy
        for i, pal in enumerate(self.pals):
            if len(pal) < 4 and frnt[i][pal[0]]:
                pal.append(pal[0])
                self.dup[i] = len(pal) - 1
        for k, pr in self.prio.items():         # a foreground pixel left on colour 0: no priority
            if pr and self.cell_pal[k] not in self.dup:
                pal = self.pals[self.cell_pal[k]]
                if any(self.front[k][y][x] and self._near(self.cells[k][y][x], pal) == 0
                       for y in range(8) for x in range(8)):
                    self.prio[k] = False
        return self

    def _near(self, c, pal):
        return min(range(len(pal)), key=lambda i: (dist(c, pal[i]), i))

    def gbc_index(self, key):
        """the cell's 8 x 8 palette indices (0-3)"""
        p = self.cell_pal[key]
        pal = self.pals[p]
        pr = getattr(self, 'prio', {}).get(key, False)
        out = []
        for y, row in enumerate(self.cells[key]):
            r = []
            for x, c in enumerate(row):
                i = self._near(c, pal)
                if pr and i == 0 and self.front[key][y][x]:
                    i = self.dup[p]
                r.append(i)
            out.append(r)
        return out

    def ring_frames(self, key, frames):
        """the ring cell's 4 animation frames as 8 x 8 palette indices: RingTileData's frame f
        (4 tiles of 16 bytes: tiles 1-4) in place of plane 1's tile, over plane 2"""
        e1, e2 = key
        t1 = e1 & 0x1FF
        p = self.cell_pal[key]
        pal = self.pals[p]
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
                    if self.prio.get(key) and v and i == 0:
                        i = self.dup.get(p, i)
                    row.append(i)
                ix.append(row)
            out.append(ix)
        return out

    def gbc_cell(self, key):
        """the cell as the GBC shows it: each colour the nearest of its palette's"""
        pal = self.pals[self.cell_pal[key]]
        return [[pal[i] for i in row] for row in self.gbc_index(key)]

    def stats(self):
        exact = sum(1 for k, s in self.colsets.items() if s <= set(self.pals[self.cell_pal[k]]))
        return dict(cells=len(self.cells), palettes=len(self.pals), exact=exact,
                    remapped=len(self.cells) - exact)
