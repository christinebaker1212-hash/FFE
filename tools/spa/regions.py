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
        self.rw = set(L.rings) | set(L.walls)
        self.deflt = set()                          # the squares of the default islands
        for x, y in dcams:
            for gx in range(max(0, int(x - 40) // SQ), min(self.nx - 1, int(x + 40) // SQ) + 1):
                for gy in range(max(0, int(y - 40) // SQ), min(self.ny - 1, int(y + 40) // SQ) + 1):
                    self.deflt.add((gx, gy))
        for c in dcells:
            self.deflt |= set(self.squares(*c))
        self.cl = {}
        self.ct = [L.rom.u16(lv['coll'] + 2 * t) for t in range(L.n)]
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

    def refine(self, rounds=6):
        """the islands' colours again, each for all the cells that could take it (their best on the other hardware palettes
        given), round after round; the squares without an island first join the nearest"""
        L = self.L
        arena, ak = getattr(L, 'arena', ()), getattr(L, 'arena_k', 0)
        ina = np.array([k in arena for k in self.keys])[self.pk]
        n = len(self.pk)
        sqs = [[x + self.nx * y for x, y in self.squares(*c)] for c in self.pc]
        self.valid = np.zeros((self.nglob, n), np.int32)
        for s in range(self.nglob):
            if s not in self.isl:
                self.valid[s] = s
                continue
            lab = self.isl[s]
            if not lab:
                lab.update({q: s for q in self.deflt} or {(0, 0): s})
            q = list(lab)
            while q:
                nq = []
                for x, y in q:
                    for a, b in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        c = (x + a, y + b)
                        if 0 <= c[0] < self.nx and 0 <= c[1] < self.ny and c not in lab:
                            lab[c] = lab[x, y]
                            nq.append(c)
                q = nq
            g = np.array([lab[x, y] for y in range(self.ny) for x in range(self.nx)])
            self.valid[s] = [v if len(q) == 1 or (g[q] == v).all() else -1 for q in sqs for v in (g[q[0]],)]
        self.valid[:, ina] = np.where(np.arange(self.nglob)[:, None] < ak, self.valid[:, ina], -1) if ak else self.valid[:, ina]
        fixed = {v for v, p in enumerate(self.pals) if any(c >> 12 for c in p)}

        def es(s):
            v = self.valid[s]
            return np.where(v >= 0, np.stack(self.E)[np.maximum(v, 0), self.pk], 1e18)
        C = np.stack([es(s) for s in range(self.nglob)])
        last = float((C.min(axis=0) * self.pw).sum())
        for rnd in range(rounds):
            for s in range(self.nglob):
                e0 = np.minimum(np.delete(C, s, axis=0).min(axis=0), 1e9)
                for v in sorted(set(self.valid[s]) - {-1} - fixed):
                    it = np.nonzero(self.valid[s] == v)[0]
                    ks, inv = np.unique(self.pk[it], return_inverse=True)
                    # (a key's places differ in what the others offer: the mean)
                    w, ee = np.zeros(len(ks)), np.zeros(len(ks))
                    np.add.at(w, inv, self.pw[it])
                    np.add.at(ee, inv, (self.pw * e0)[it])
                    m = ee > 0
                    if not m.any():
                        continue
                    c, p = self.best4(ks[m], w[m], (ee / w)[m], self.pals[v])
                    p = (p + [p[0]] * 4)[:4]
                    E = self.err_pal(p)
                    o = np.minimum(e0[it], self.E[v][self.pk[it]])
                    if (np.minimum(e0[it], E[self.pk[it]]) * self.pw[it]).sum() < (o * self.pw[it]).sum() - 1:
                        self.pals[v], self.E[v] = p, E
                C[s] = es(s)
            t = float((C.min(axis=0) * self.pw).sum())
            if self.verbose > 1:
                print('    refined: %.1f M' % (t / 1e6))
            if t > last * .998:
                break
            last = t
        a = C.argmin(axis=0)
        self.cur = self.valid[a, np.arange(n)]
        self.err = C.min(axis=0)
        self.tot = (self.tot[0], float((self.err * self.pw).sum()))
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

    def pic(self, k, v):
        """key k's picture on palette v, for counting: (the hardware palette, the 64 indices)"""
        q = (k, v)
        if q not in self.pics:
            pal = self.pals[v]
            m = {c: min(range(len(pal)), key=lambda i: convert.dist(c, pal[i])) for c in self.hist[self.keys[k]]}
            self.pics[q] = (self.slot[v], bytes(m[c] for row in self.px[self.keys[k]] for c in row))
        return self.pics[q]

    def count(self):
        """(cells, merged blocks) as the build would make them, but for the priorities"""
        L = self.L
        self.pics = {}
        at, seen = {}, set()
        for i in range(len(self.pk)):
            k = self.keys[self.pk[i]]
            v = self.pic(self.pk[i], self.cur[i])
            if self.pu[i] or k not in self.rw:
                seen.add(v)
            else:
                v = (k, v)
                seen.add(v)
            if not self.pu[i]:
                at[self.pc[i]] = v
        num, pairs = {}, set()
        for y in range(L.lv['size_y']):
            for x in range(L.lv['size_x']):
                b1 = L.b1[y][x]
                b2 = L.b2[y][x]
                pairs.add((tuple(num.setdefault(at[4 * x + i, 4 * y + j], len(num)) for j in range(4) for i in range(4)),
                           self.coll(b1), self.coll(b2)))
        self.rings_n = len({v for v in seen if isinstance(v[0], tuple)})
        return len(seen), len(pairs)

    def coll(self, b):
        """(a block's collision lines: build.py's cline without the capsule's)"""
        if b not in self.cl:
            L = self.L
            self.cl[b] = tuple(2 * self.ct[e & 0x1FF] + (e >> 15 & 1) if (e & 0x1FF) < len(self.ct) and not e >> 16 else e >> 15 & 1
                               for r in L.block(b) for e in r)
        return self.cl[b]

    def fit(self, max_cells, max_pairs):
        """run with the smallest gain a variant (lam) whose cells and blocks the level's banks hold"""
        for lam in [0] + [1e6 * 1.5 ** k for k in range(-4, 24)]:
            self.run(lam)
            self.refine()
            n, m = self.count()
            if self.verbose > 1:
                print('  lam %.2f: %d cells, %d pairs (%d, %d), error %.1f M' % (lam / 1e6, n, m, max_cells, max_pairs, self.tot[1] / 1e6), self.rings_n)
            if n <= max_cells and m <= max_pairs:
                return self
        raise ValueError('regions')
