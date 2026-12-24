"""Palettes by region: a background palette whose cells stand in places more than a screen apart can have other colours in
each. The Color has 8 background palettes, the NGPC 32 lines of 3 colours: after convert.py's packing the cells of
some palettes are in many such places ("islands"), and each island here gets the four colours that draw it best, with the
cells round it that the level's palettes draw badly. regpal.s loads an island's colours as the camera comes near.

split(L, ...) after pack_palettes, before priority: the islands' palettes become more entries of L.pals (from L.nglob on;
L.vslot: the hardware palette of each), the cells take theirs (L.allow: what priority and ring_pals may choose), a cell in
several islands becomes a cell in each (a variant: its plane-2 entry with a number in the bits 40 up; L.under: the cell a
ring or a wall leaves). finish(L), after priority: L.pals the 8 again, each cell's own colours in L.pal_over.
The places where the title card, the act's results or a boss show use the level's palettes: every island there is one
(the default), whose colours are the header's.
The camera's places are looked at in squares of SQ px; an island's colours are there MARGIN px before its first cell shows."""
from collections import Counter, defaultdict
from itertools import combinations
import numpy as np
import convert

SQ, MARGIN = 64, 24
VAR = 40                                            # (the variant's number in the plane-2 entry)
W, H = 160, 144


class Regions:
    def __init__(self, L, dcams, dcells=(), max_cells=2000, max_pairs=1 << 30, slots=None, verbose=False):
        self.L, self.verbose = L, verbose
        lv = L.lv
        self.w, self.h = lv['size_x'] * 4, lv['size_y'] * 4
        self.nx = max(1, (lv['size_x'] * 32 - W) // SQ + 1)
        self.ny = max(1, (lv['size_y'] * 32 - H) // SQ + 1)
        self.max_cells, self.max_pairs = max_cells, max_pairs
        L._use()
        self.pos = defaultdict(list)
        self.key_at = {}
        for cy in range(self.h):
            for cx in range(self.w):
                k = L.entry(cx, cy)
                self.pos[k].append((cx, cy))
                self.key_at[cx, cy] = k
        self.pairs0 = len({(L.b1[y][x], L.b2[y][x]) for y in range(lv['size_y']) for x in range(lv['size_x'])})
        self.rw = set(L.rings) | set(L.walls)
        self.deflt = set()                          # the squares of the default islands
        for x, y in dcams:
            for gx in range(max(0, int(x - 40) // SQ), min(self.nx - 1, int(x + 40) // SQ) + 1):
                for gy in range(max(0, int(y - 40) // SQ), min(self.ny - 1, int(y + 40) // SQ) + 1):
                    self.deflt.add((gx, gy))
        for c in dcells:
            self.deflt |= set(self.squares(*c))
        self.setup()
        self.nglob = len(L.pals)
        self.slots = [s for s in range(self.nglob) if len(L.pals[s]) == 4]
        if slots is not None:
            self.slots = [s for s in self.slots if s in slots]

    def squares(self, cx, cy):
        """the camera's squares a cell can be seen from (with the margin)"""
        x0 = max(0, 8 * cx - W - MARGIN) // SQ
        x1 = min(self.nx - 1, (8 * cx + 8 + MARGIN) // SQ)
        y0 = max(0, 8 * cy - H - MARGIN) // SQ
        y1 = min(self.ny - 1, (8 * cy + 8 + MARGIN) // SQ)
        return [(x, y) for y in range(min(y0, y1), y1 + 1) for x in range(min(x0, x1), x1 + 1)]

    def setup(self):
        """each cell's colours counted (a ring's own pixels more): the untagged ones a column each"""
        L = self.L
        self.px = {}
        cols = {}
        self.hist = {}
        for k in L.cells:
            if k[0] >> 16:
                px = L.cells[k]
            else:
                px = convert.merged_cell(L.tiles, len(L.tiles), L.p1, L.p2, L.bg, k[0], k[1])
            self.px[k] = px
            fm, ring = L.front[k], k in set(L.rings)
            c = Counter()
            for y in range(8):
                for x in range(8):
                    c[px[y][x]] += L.RING_W if ring and fm[y][x] else 1
            self.hist[k] = c
            for q in c:
                cols.setdefault(q, len(cols))
        self.cols = cols
        self.clist = sorted(cols, key=cols.get)
        self.keys = list(L.cells)
        self.kix = {k: i for i, k in enumerate(self.keys)}
        M = np.zeros((len(self.keys), len(cols)), np.float32)
        for k, c in self.hist.items():
            for q, n in c.items():
                M[self.kix[k], cols[q]] = n
        self.M = M
        self.D = np.array([[convert.dist(a, b) for b in self.clist] for a in self.clist], np.float32)
        self.tagged = np.array([any(q >> 12 for q in self.hist[k]) for k in self.keys])

    def err_pal(self, pal):
        """every key's error with a palette"""
        d = np.array([[convert.dist(a, b) for b in pal] for a in self.clist], np.float32).min(axis=1)
        return self.M @ d

    def best4(self, ks, n, e0, seed=None):
        """the four colours that take most off sum n x min(e0, error) over the keys ks"""
        M = self.M[ks]
        w = (M * n[:, None]).sum(axis=0)
        w[[i for i, c in enumerate(self.clist) if c >> 12]] = 0
        cand = [i for i in np.argsort(-w) if w[i] > 0][:24]
        if seed:
            cand += [self.cols[c] for c in seed if c in self.cols and self.cols[c] not in cand]
        D = self.D

        def cost(p):
            return float((n * np.minimum(e0, M @ D[:, p].min(axis=1))).sum())
        best = None
        for start in ([], [self.cols[c] for c in (seed or []) if c in self.cols]):
            p = list(start)
            while len(p) < min(4, len(cand)):
                c, q = min((cost(p + [q]), q) for q in cand if q not in p)
                p.append(q)
            c = cost(p)
            while True:
                t = min(((cost(p[:i] + [q] + p[i + 1:]), i, q) for i in range(len(p)) for q in cand if q not in p), default=None)
                if not t or t[0] >= c - 1:
                    break
                c, i, q = t
                p[i] = q
            if best is None or c < best[0]:
                best = (c, p)
        return best[0], [self.clist[i] for i in best[1]]

    def run(self, lam=0, order=None, thr=64 * 1500):
        """the islands and the cells' places: self.main (cx, cy) -> index in self.pals, self.under the same for the cell
        under a ring or a wall there; lam: what another variant of a cell must win at least"""
        L = self.L
        self.pals = [list(p) for p in L.pals]
        self.slot = list(range(self.nglob))         # (each palette's hardware one)
        self.isl = {}                               # slot -> {square: palette index}
        # the places: [key index, cell, weight, squares], a ring's or wall's leftover cell as one more
        pk, pc, pw, pu = [], [], [], []
        for k, ps in self.pos.items():
            for c in ps:
                pk.append(self.kix[k]); pc.append(c); pw.append(1.0); pu.append(0)
                if k in self.rw:
                    pk.append(self.kix[0, k[1]]); pc.append(c); pw.append(.5); pu.append(1)
        self.pk, self.pw, self.pc, self.pu = np.array(pk), np.array(pw), pc, pu
        E = [self.err_pal(p) for p in self.pals]    # (palette -> every key's error)
        self.E = E
        cur = np.array([L.cell_pal[self.keys[i]] for i in self.pk])
        arena, ak = getattr(L, 'arena', ()), getattr(L, 'arena_k', 0)
        ina = np.array([k in arena for k in self.keys])
        err = np.array([E[v][k] for v, k in zip(cur, self.pk)])
        tot0 = float((err * self.pw).sum())
        sqs = [self.squares(*c) for c in pc]
        done = []
        for s in order or self.slots:
            glob = [g for g in range(self.nglob) if g not in done and g != s]
            if not glob:
                break
            Eg = np.stack([np.where(ina, E[g] if g < ak else 1e18, E[g]) if ak else E[g] for g in glob])
            fb, fe = Eg.argmin(axis=0), Eg.min(axis=0)
            on = cur == s
            e0 = np.where(on, fe[self.pk], err)
            ok = ~self.tagged[self.pk] | on
            if ak and s >= ak:
                ok &= ~ina[self.pk]
            # the islands: the cells that need this palette, joined where a square sees both
            par = {}

            def find(a):
                while par.setdefault(a, a) != a:
                    par[a] = par[par[a]]
                    a = par[a]
                return a
            for q in self.deflt:
                par[find(q)] = find('d')
            must = np.nonzero(on & (e0 * self.pw > thr))[0]
            for i in must:
                a = find(sqs[i][0])
                for q in sqs[i][1:]:
                    b = find(q)
                    if a != b:
                        par[b] = a
            lab = {q: find(q) for q in par if q != 'd'}
            dl = find('d')
            comp = defaultdict(list)
            for i in must:
                comp[lab[sqs[i][0]]].append(i)
            # then the others that some island can take, the worst first; those far from all start new ones
            rest = np.nonzero((e0 * self.pw > thr) & ok & ~(on & (e0 * self.pw > thr)))[0]
            rest = rest[np.argsort(-(e0 * self.pw)[rest])]
            seeds = []
            for i in rest:
                ls = {lab.get(q) for q in sqs[i]} - {None}
                if len(ls) > 1:
                    continue
                if ls:
                    l = ls.pop()
                    if isinstance(l, tuple) and l[0] == 'n':
                        x0, y0, x1, y1 = l[1:]
                        if not all(x0 <= q[0] <= x1 and y0 <= q[1] <= y1 for q in sqs[i]):
                            continue
                else:
                    gx, gy = sqs[i][len(sqs[i]) // 2]
                    l = ('n', gx - 4, gy - 3, gx + 4, gy + 3)
                    seeds.append(l)
                for q in sqs[i]:
                    lab[q] = l
                comp[l].append(i)
            if self.verbose > 1:
                print('  slot %d: %d islands of its own, %d new' % (s, len(comp) - len(seeds), len(seeds)))
            new, npal, nE = cur.copy(), [], []
            tag = any(c >> 12 for c in L.pals[s])
            new[on] = np.array(glob)[fb[self.pk[on]]]
            ne = np.where(on, e0, err)
            sq = {}
            for l, it in comp.items():
                it = np.array(it)
                ks, inv = np.unique(self.pk[it], return_inverse=True)
                n = np.zeros(len(ks))
                np.add.at(n, inv, self.pw[it])
                ee = np.zeros(len(ks))
                np.add.at(ee, inv, (self.pw * e0)[it])
                if tag and (l == dl or any(self.tagged[self.pk[i]] and on[i] for i in it)):
                    comp[l] = (s, E[s])             # (cycling colours: the level's own palette)
                    for q, m in lab.items():
                        if m == l:
                            sq[q] = s
                    continue
                c, p = self.best4(ks, n, ee / n, () if tag else L.pals[s])
                p = (p + [p[0]] * 4)[:4]
                if l == dl:
                    v = s
                    self.pals[s] = p
                    E[s] = self.err_pal(p)
                else:
                    v = len(self.pals) + len(npal)
                    npal.append(p)
                    nE.append(self.err_pal(p))
                ev = E[s] if l == dl else nE[-1]
                for q, m in lab.items():
                    if m == l:
                        sq[q] = v
                # (every cell all of whose squares are the island's: also those with little to gain)
                comp[l] = (v, ev)
            lv = {l: q for l, q in comp.items() if not isinstance(q, list)}
            for i in np.nonzero(ok)[0]:
                ls = {lab.get(q) for q in sqs[i]}
                if len(ls) == 1:
                    l = ls.pop()
                    if l in lv and lv[l][1][self.pk[i]] < ne[i] - 1:
                        new[i], ne[i] = lv[l][0], lv[l][1][self.pk[i]]
            if lam:                                 # (a cell on an island for too little: as it was)
                grp = defaultdict(list)
                for i in np.nonzero(new != cur)[0]:
                    if new[i] >= self.nglob:
                        grp[self.pk[i], new[i]].append(i)
                for (k, v), it in grp.items():
                    it = np.array(it)
                    o = np.where(on[it], e0[it], err[it])
                    if ((o - ne[it]) * self.pw[it]).sum() < lam:
                        new[it] = np.where(on[it], np.array(glob)[fb[self.pk[it]]], cur[it])
                        ne[it] = o
            t1 = float((ne * self.pw).sum())
            t0 = float((err * self.pw).sum())
            nv = [len(set(zip(self.pk, a))) for a in (cur, new)]
            if self.verbose > 1:
                print('    error %.1f -> %.1f M' % (t0 / 1e6, t1 / 1e6))
            if t1 > t0 * .995 or t0 - t1 < lam * (nv[1] - nv[0]):                      # (not worth it: left as it was)
                self.pals[s] = list(L.pals[s])
                E[s] = self.err_pal(self.pals[s])
                continue
            cur, err = new, ne
            self.pals += npal
            E += nE
            self.slot += [s] * len(npal)
            self.isl[s] = sq
            done.append(s)
        self.cur, self.err, self.done = cur, err, done
        self.tot = (tot0, float((err * self.pw).sum()))
        return self

    def variants(self):
        """{key index: {(palette, the leftover's palette): places}}"""
        by = defaultdict(lambda: defaultdict(list))
        i = 0
        while i < len(self.pk):
            u = self.cur[i + 1] if i + 1 < len(self.pk) and self.pu[i + 1] else None
            by[self.pk[i]][self.cur[i], u].append(i)
            i += 2 if u is not None else 1
        return by

    def count(self):
        """(cells, block pairs) with the places as they are"""
        by = self.variants()
        self.by = by
        n = sum(len(v) for v in by.values()) + sum(1 for k in self.keys if self.kix[k] not in by)
        L = self.L
        at = {}
        num = {}
        for ki, vs in by.items():
            for j, (a, it) in enumerate(sorted(vs.items(), key=lambda t: -len(t[1]))):
                for i in it:
                    at[self.pc[i]] = j
        pairs = set()
        for y in range(L.lv['size_y']):
            for x in range(L.lv['size_x']):
                pairs.add((L.b1[y][x], L.b2[y][x], tuple(at[4 * x + i, 4 * y + j] for j in range(4) for i in range(4))))
        return n, len(pairs)

    def fit(self, max_cells, max_pairs):
        """run with the smallest gain a variant (lam) whose cells and blocks the level's banks hold"""
        for lam in [0] + [1e6 * 1.5 ** k for k in range(-4, 24)]:
            self.run(lam)
            n, m = self.count()
            if self.verbose > 1:
                print('  lam %.2f: %d cells, %d pairs (%d, %d), error %.1f M' % (lam / 1e6, n, m, max_cells, max_pairs, self.tot[1] / 1e6))
            if n <= max_cells and m <= max_pairs:
                return self
        raise ValueError('regions')
