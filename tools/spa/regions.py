"""Palettes by region: a background palette whose cells stand in places more than a screen apart can have other colours in
each. The Color has 8 background palettes, the NGPC 32 lines of 3 colours: after convert.py's packing the cells of
some palettes are in many such places ("islands"), and each island here gets the four colours that draw it best, with the
cells round it that the level's palettes draw badly. regpal.s loads an island's colours as the camera comes near.

split(L, ...) after pack_palettes, before priority: the islands' palettes become more entries of L.pals (from L.nglob on;
L.vslot: the hardware palette of each), the cells take theirs (L.allow: what priority and ring_pals may choose), a cell in
several islands becomes a cell in each (a variant: its plane-2 entry with a number in the bits 40 up; L.under: the cell a
ring or a wall leaves). finish(L), after priority: L.pals the 8 again, each cell's own colours in L.pal_over.
The places where the act's results or a boss show use the level's palettes: every island there is one (the default),
whose colours are the header's. The title cards (the start, the star posts) fade in the colours of their place
(L.pals_at, card.py).
The camera's places are looked at in squares of SQ px; an island's colours are there MARGIN px before its first cell shows."""
from collections import Counter, defaultdict
from itertools import combinations
import numpy as np
import convert

SQ, MARGIN = 64, 24
VAR = 40                                            # (the variant's number in the plane-2 entry)
W, H = 160, 144
BAD = 1e7                                           # (bad(): twice as bad from here)
SEAM = 3                                            # (seams())
CAP = 8                                             # (the capsule's cells)
SEEDS = {}                                          # level: the search's random start (the best of a few tried)
FEAT = {1: ((0x00E,), 8)}                           # level: the colours of its features, how much their cells count (NSI 2's red totem poles)
START_W, START_X = 4, 720                           # (how much more, how far right of the first camera)


def bad(e):
    """a cell's error as it looks: a few cells in wrong colours are worse than many a shade off"""
    return e * (1 + e / BAD)


class Regions:
    def __init__(self, L, dcams, dcells=(), under=(), keep=(), at0=(), verbose=0):
        """dcams: cameras (X, Y top-down) and dcells: cells whose places keep the level's palettes; under: cells whose
        plane 1 can be cleared (the title cards'), keep: cells (keys) that stay one, their places among dcells; at0: the level's first camera"""
        self.L, self.verbose = L, verbose
        lv = L.lv
        self.w, self.h = lv['size_x'] * 4, lv['size_y'] * 4
        self.nx = max(1, (lv['size_x'] * 32 - W) // SQ + 1)
        self.ny = max(1, (lv['size_y'] * 32 - H) // SQ + 1)
        self.under_at, self.keep, self.dcells = set(under), set(keep), set(dcells)
        L._use()
        self.pos = defaultdict(list)
        self.key_at = {}
        for cy in range(self.h):
            for cx in range(self.w):
                k = L.entry(cx, cy)
                self.pos[k].append((cx, cy))
                self.key_at[cx, cy] = k
        self.rw = set(L.rings) | set(L.walls)
        self.at0 = list(at0)                        # (the level's opening)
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
        self.slots = list(range(self.nglob))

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
            if k[0] >> 16 or k in self.keep:
                px = L.cells[k]
            else:
                px = convert.merged_cell(L.tiles, len(L.tiles), L.p1, L.p2, L.bg, k[0], k[1])
            self.px[k] = px
            fm, ring = L.front[k], k in set(L.rings)
            c = Counter()
            for y in range(8):
                for x in range(8):
                    c[px[y][x]] += 1 if not ring else L.RING_W if fm[y][x] else L.BACK_W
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
        if SEAM:
            self.seams(M)
        cb = getattr(L, 'cap_base', None)           # what a player looks at, in few cells: more (the act-end capsule; FEAT)
        ft, w = FEAT.get(L.index, ((), 1))
        for i, k in enumerate(self.keys):
            if cb is not None and (k[1] & 0x1FF) >= cb:
                M[i] *= CAP
            elif any(q & 0xFFF in ft for q in self.hist[k]):
                M[i] *= w
        self.D = np.array([[convert.dist(a, b) for b in self.clist] for a in self.clist], np.float32)

    def seams(self, M):
        """a colour that goes on over a cell's border counts more: drawn in another it shows the cell as a square. For each
        key the border's pixels with the next cell's pixel of the same colour, the mean of its places, SEAM times"""
        ids = {k: np.array([[self.cols.setdefault(c, len(self.cols)) for c in r] for r in p]) for k, p in self.px.items()}
        g = np.zeros((self.h * 8, self.w * 8), np.int32)
        for (cx, cy), k in self.key_at.items():
            g[8 * cy:8 * cy + 8, 8 * cx:8 * cx + 8] = ids[k]
        n = M.shape[1]
        assert len(self.cols) == n
        acc = np.zeros_like(M)
        for k, ps in self.pos.items():
            i = self.kix[k]
            for cx, cy in ps:
                x, y = 8 * cx, 8 * cy
                b = g[y:y + 8, x:x + 8]
                for own, oy, ox in ((b[0], y - 1, None), (b[7], y + 8, None), (b[:, 0], None, x - 1), (b[:, 7], None, x + 8)):
                    if oy is not None:
                        if not 0 <= oy < g.shape[0]:
                            continue
                        o = g[oy, x:x + 8]
                    else:
                        if not 0 <= ox < g.shape[1]:
                            continue
                        o = g[y:y + 8, ox]
                    np.add.at(acc[i], own[own == o], 1)
            acc[i] /= len(ps)
        M += SEAM * acc

    def err_pal(self, pal):
        """every key's error with a palette"""
        d = np.array([[convert.dist(a, b) for b in pal] for a in self.clist], np.float32).min(axis=1)
        return bad(self.M @ d)

    def best4(self, ks, n, e0, seed=None):
        """the four colours that take most off sum n x min(e0, error) over the keys ks"""
        M = self.M[ks]
        w = (M * n[:, None]).sum(axis=0)
        cand = [i for i in np.argsort(-w) if w[i] > 0][:24]
        if seed:
            cand += [self.cols[c] for c in seed if c in self.cols and self.cols[c] not in cand]
        D = self.D

        def cost(p):
            return float((n * np.minimum(e0, bad(M @ D[:, p].min(axis=1)))).sum())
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
                if k in self.rw or c in self.under_at and k[0] and (0, k[1]) in self.kix:
                    pk.append(self.kix[0, k[1]]); pc.append(c); pw.append(.5); pu.append(1)
        for x, y in self.at0:                       # (everyone sees a level's opening: its places weigh more)
            pw = [w * (START_W if x - 40 <= 8 * c[0] < x + START_X and y - 72 <= 8 * c[1] < y + 216 else 1) for w, c in zip(pw, pc)]
        self.pk, self.pw, self.pc, self.pu = np.array(pk), np.array(pw), pc, pu
        E = [self.err_pal(p) for p in self.pals]    # (palette -> every key's error)
        self.E = E
        cur = np.array([L.cell_pal[self.keys[i]] for i in self.pk])
        ak = getattr(L, 'arena_k', 0)               # (a boss's arena: its places on the first palettes only)
        ina = np.array([c in self.dcells for c in pc]) if ak else np.zeros(len(pc), bool)
        err = np.array([E[v][k] for v, k in zip(cur, self.pk)])
        tot0 = float((err * self.pw).sum())
        sqs = [self.squares(*c) for c in pc]
        done = []
        for s in order or self.slots:
            glob = [g for g in range(self.nglob) if g not in done and g != s]
            if not glob:
                break
            Eg = np.stack([np.where(ina, E[g][self.pk] if g < ak else 1e18, E[g][self.pk]) for g in glob])
            fb, fe = Eg.argmin(axis=0), Eg.min(axis=0)
            on = cur == s
            e0 = np.where(on, fe, err)
            ok = np.ones(len(self.pk), bool)
            if ak and s >= ak:
                ok &= ~ina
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
            new[on] = np.array(glob)[fb[on]]
            ne = np.where(on, e0, err)
            sq = {}
            for l, it in comp.items():
                it = np.array(it)
                ks, inv = np.unique(self.pk[it], return_inverse=True)
                n = np.zeros(len(ks))
                np.add.at(n, inv, self.pw[it])
                ee = np.zeros(len(ks))
                np.add.at(ee, inv, (self.pw * e0)[it])
                c, p = self.best4(ks, n, ee / n, L.pals[s])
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
                        new[it] = np.where(on[it], np.array(glob)[fb[it]], cur[it])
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
            for q in self.deflt:
                sq.setdefault(q, s)
            self.isl[s] = sq
            done.append(s)
        self.cur, self.err, self.done = cur, err, done
        self.tot = (tot0, float((err * self.pw).sum()))
        return self

    def refine(self, rounds=6):
        """the islands' colours again, each for all the cells that could take it (their best on the other hardware palettes
        given), round after round; the squares without an island first join the nearest"""
        L = self.L
        ak = getattr(L, 'arena_k', 0)
        ina = np.array([c in self.dcells for c in self.pc]) if ak else np.zeros(len(self.pk), bool)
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

        def es(s):
            v = self.valid[s]
            return np.where(v >= 0, np.stack(self.E)[np.maximum(v, 0), self.pk], 1e18)
        C = np.stack([es(s) for s in range(self.nglob)])
        last = float((C.min(axis=0) * self.pw).sum())
        for rnd in range(rounds):
            for s in range(self.nglob):
                e0 = np.minimum(np.delete(C, s, axis=0).min(axis=0), 1e9)
                for v in sorted(set(self.valid[s]) - {-1}):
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
        assert (self.cur >= 0).all(), 'regions: a cell without a palette'
        self.tot = (self.tot[0], float((self.err * self.pw).sum()))
        return self

    seed, TRIES = 1, 8

    def search(self, passes=3, tries=0):
        """the islands' borders, a local search on the squares: a square on a neighbour's palette, a whole island on a
        neighbour's, two hardware palettes changed over within an area; each kept if the level's error drops"""
        nx, ny, ng = self.nx, self.ny, self.nglob
        G = np.array([[self.isl[s][x, y] if s in self.isl else s for y in range(ny) for x in range(nx)] for s in range(ng)])
        same = {}                                   # (palettes of the same colours: one label)
        for v, p in enumerate(self.pals):
            same.setdefault(tuple(sorted(p)), v)
        G = np.array([same[tuple(sorted(p))] for p in self.pals])[G]
        fixed = np.zeros(nx * ny, bool)
        for x, y in self.deflt:
            fixed[x + nx * y] = True
        # the places by cell and by the squares they are seen from
        rid, rects, key = {}, [], {}
        ak = getattr(self.L, 'arena_k', 0)
        for i, c in enumerate(self.pc):
            sq = tuple(x + nx * y for x, y in self.squares(*c))
            if sq not in rid:
                rid[sq] = len(rects)
                rects.append(sq)
            q = (self.pk[i], rid[sq], bool(ak and c in self.dcells))
            key[q] = key.get(q, 0) + self.pw[i]
        m = max(map(len, rects))
        RS = np.array([list(r) + [r[0]] * (m - len(r)) for r in rects])
        uk, ur, ui = (np.array(a) for a in zip(*key))
        uw = np.array(list(key.values()))
        o = np.argsort(ur, kind='stable')
        uk, ur, ui, uw = uk[o], ur[o], ui[o], uw[o]
        lo = np.searchsorted(ur, np.arange(len(rects)))
        hi = np.searchsorted(ur, np.arange(len(rects)), side='right')
        inr = [[] for _ in range(nx * ny)]
        for r, sq in enumerate(rects):
            for q in sq:
                inr[q].append(r)
        E = np.stack(self.E)
        slots = np.arange(ng)

        def rows(sl, rs, pl, at):                   # (the error of the places pl, seen from the rectangles rs, by slot)
            t = G[sl][:, RS[rs]]
            f = t[:, :, 0]
            ok = (t == f[:, :, None]).all(axis=2)
            c = np.where(ok[:, at], E[f[:, at], uk[pl]], 1e12)
            if ak:
                c = np.where(ui[pl] & (slots[sl][:, None] >= ak), 1e12, c)
            return c
        A0 = np.zeros((ng, len(uk)))                # (kept for each place and slot)

        def fresh():
            A0[:] = rows(slots, np.arange(len(rects)), np.arange(len(uk)), ur)
        fresh()
        memo, kept = {}, [0]

        def affected(q):
            q = tuple(q)
            if q not in memo:
                rs = np.unique(np.concatenate([inr[a] for a in q]).astype(np.int64))
                n = hi[rs] - lo[rs]
                o = np.repeat(lo[rs] - np.concatenate(([0], np.cumsum(n)[:-1])), n) if len(rs) else np.zeros(0, np.int64)
                memo[q] = rs, o + np.arange(len(o)), np.repeat(np.arange(len(rs)), n)
                kept[0] += len(o)
                if kept[0] > 6000000:               # (some 100 MB)
                    v, kept[0] = memo[q], 0
                    memo.clear()
                    return v
            return memo[q]

        def attempt(sl, q, new):
            """slot sl's squares q (a list) to new (a label or an array of them; several slots: lists)"""
            rs, pl, at = affected(q)
            if not len(pl):
                return 0
            c = A0[:, pl]
            w = uw[pl]
            c0 = float(c.min(axis=0) @ w)
            old = [G[a, q].copy() for a in sl]
            for a, v in zip(sl, new):
                G[a, q] = v
            c[sl] = rows(sl, rs, pl, at)
            c1 = float(c.min(axis=0) @ w)
            if c1 < c0 - 1:
                A0[np.array(sl)[:, None], pl] = c[sl]
                return c0 - c1
            for a, v in zip(sl, old):
                G[a, q] = v
            return 0

        def comps(lab):
            seen, out = set(np.nonzero(fixed)[0].tolist()), []
            for a in range(nx * ny):
                if a in seen:
                    continue
                st, c = [a], []
                seen.add(a)
                while st:
                    b = st.pop()
                    c.append(b)
                    for d in nb[b]:
                        if d not in seen and (lab[:, d] == lab[:, b]).all():
                            seen.add(d)
                            st.append(d)
                out.append(c)
            return out
        nb = [[b for b in ((a - 1 if a % nx else -1), (a + 1 if a % nx < nx - 1 else -1), a - nx, a + nx) if 0 <= b < nx * ny]
              for a in range(nx * ny)]
        def seeds():
            """where cells are drawn badly: any palette of the level, or one made for them, in any hardware palette's place"""
            nonlocal E
            e = A0.min(axis=0)
            pe = dict(zip(zip(uk.tolist(), ur.tolist()), e.tolist()))
            at = {}                                 # (cell -> key, its error)
            for i, q in enumerate(self.pc):
                if not self.pu[i]:
                    k = int(self.pk[i]), rid[tuple(x + nx * y for x, y in self.squares(*q))]
                    at[q] = k[0], pe[k], k[1]
            bad = sorted((q for q, v in at.items() if v[1] > 64 * 3000), key=lambda q: (-at[q][1], q))
            gain, seen = 0, set()
            for q in bad:
                if q in seen:
                    continue
                grp, st = [], [q]                   # (the bad cells round it)
                seen.add(q)
                while st and len(grp) < 60:
                    a = st.pop(0)
                    grp.append(a)
                    for dx in range(-2, 3):
                        for dy in range(-2, 3):
                            b = a[0] + dx, a[1] + dy
                            if b not in seen and b in at and at[b][1] > 64 * 3000:
                                seen.add(b)
                                st.append(b)
                if sum(at[a][1] for a in grp) < 3e6:
                    continue
                ks, inv = np.unique([at[a][0] for a in grp], return_inverse=True)
                w, ee = np.zeros(len(ks)), np.zeros(len(ks))
                np.add.at(w, inv, 1)
                np.add.at(ee, inv, [at[a][1] for a in grp])
                _, p = self.best4(ks, w, ee / w)
                sq = sorted({b for a in grp for b in rects[at[a][2]]})
                if fixed[sq].all():
                    continue
                sq = [b for b in sq if not fixed[b]]
                el = np.minimum(E[:, ks], ee / w) @ w
                ls = [int(v) for v in np.argsort(el, kind='stable')[:8] if el[v] < ee.sum() * .7]
                self.pals.append(list(p))
                self.E.append(self.err_pal(p))
                E = np.concatenate([E, self.E[-1][None]])
                ls = [len(E) - 1] + ls
                rs, pl, at_ = affected(sq)
                C = A0[:, pl]
                insq = np.zeros(nx * ny, bool)
                insq[sq] = True
                part = insq[RS[rs]].any(axis=1)[at_]             # (the others keep what they have)
                pl, C = pl[part], C[:, part]
                whole = insq[RS[rs]].all(axis=1)[at_][part]
                o1 = np.partition(C, 1, axis=0)[:2]
                c0, best = float(o1[0] @ uw[pl]), None
                for s in range(ng):
                    ex = np.where(C[s] == o1[0], o1[1], o1[0])
                    av = whole & ~(ui[pl] if ak and s >= ak else False)
                    for v in ls:
                        d = c0 - float(np.where(av, np.minimum(ex, E[v, uk[pl]]), ex) @ uw[pl])
                        if d > (best[0] if best else 1.5e6 * (v == len(E) - 1) + 1):
                            best = d, s, v
                if best:
                    gain += best[0]
                    G[best[1], sq] = best[2]
                    A0[best[1]:best[1] + 1, affected(sq)[1]] = rows([best[1]], *affected(sq))
                if not best or best[2] != len(E) - 1:
                    self.pals.pop()
                    self.E.pop()
                    E = E[:-1]
            return gain

        for ps in range(passes):
            sg = seeds()
            g = [0, 0, 0]
            for s in range(ng):                     # whole islands
                for c in comps(G[s:s + 1]):
                    v = G[s, c[0]]
                    for w in {int(G[s, d]) for b in c for d in nb[b]} - {int(v)}:
                        d = attempt([s], c, [w])
                        g[0] += d
                        if d:
                            break
            for s in range(ng):                     # two palettes changed over
                for t in range(s + 1, ng):
                    if ak and s < ak <= t:
                        pass
                    for c in comps(G[[s, t]]):
                        a, b = int(G[s, c[0]]), int(G[t, c[0]])
                        if a == b:
                            continue
                        near = {(int(G[s, d]), int(G[t, d])) for e in c for d in nb[e]} - {(a, b)}
                        for v, w in [(b, a)] + [q for x, y in near for q in ((x, a), (b, y)) if q != (a, b)]:
                            d = attempt([s, t], c, [v, w])
                            g[1] += d
                            if d:
                                break
            for s in range(ng):                     # the borders, a square at a time
                for rnd in range(6):
                    mv = 0
                    for a in range(nx * ny):
                        if not fixed[a]:
                            for w in {int(G[s, b]) for b in nb[a]} - {int(G[s, a])}:
                                d = attempt([s], [a], [w])
                                mv += d
                                if d:
                                    break
                    g[2] += mv
                    if not mv:
                        break
            if self.verbose > 1:
                print('    searched: new %.1f, islands %.1f, changed over %.1f, borders %.1f M' % tuple(v / 1e6 for v in [sg] + g))
            if sg + sum(g) < max(2e6, .004 * float(A0.min(axis=0) @ uw)):
                break
        def ruin(n):
            """n tries: round a badly drawn cell the area's squares, one to three hardware palettes cleared there and filled
            again one after the other (four colours for what the others draw badly there, a neighbour's palette, or what it
            had); kept if the error drops"""
            nonlocal E
            rng = np.random.RandomState(self.seed)
            place, tot = {}, 0
            cells = [(i, rid[tuple(x + nx * y for x, y in self.squares(*c))]) for i, c in enumerate(self.pc) if not self.pu[i]]
            ci = np.array([i for i, _ in cells])
            cr = np.array([r for _, r in cells])
            for i, q in enumerate(zip(uk.tolist(), ur.tolist())):
                place.setdefault(q, i)
            cp = np.array([place[int(self.pk[i]), int(r)] for i, r in cells])
            won, last = 0, 0
            pr = None
            for it in range(n):
                if pr is None:
                    e = np.minimum(A0.min(axis=0)[cp], 1e8)
                    e = np.where(e > 64 * 1000, e, 0)
                    if not e.any():
                        break
                    pr = np.cumsum(e)
                j = int(np.searchsorted(pr, rng.rand() * pr[-1]))
                x0, y0 = self.squares(*self.pc[ci[j]])[0]
                x1, y1 = self.squares(*self.pc[ci[j]])[-1]
                g = rng.randint(0, 3, 4)
                sq = [x + nx * y for y in range(max(0, y0 - g[0] // 2), min(ny, y1 + 1 + g[1] // 2))
                      for x in range(max(0, x0 - g[2]), min(nx, x1 + 1 + g[3]))]
                if fixed[sq].any():
                    sq = [q for q in sq if not fixed[q]]
                    if not sq:
                        continue
                m = [1, 1, 2, 2, 3][rng.randint(5)]
                sl = rng.permutation(ng)[:m]
                rs, pl, at_ = affected(sq)
                w = uw[pl]
                insq = np.zeros(nx * ny, bool)
                insq[sq] = True
                whole = insq[RS[rs]].all(axis=1)[at_]
                C = A0[:, pl].copy()
                c0 = float(C.min(axis=0) @ w)
                old = G[np.ix_(sl, sq)].copy()
                np0 = len(self.pals)
                C[sl] = 1e12
                for s in sl:
                    o = np.minimum(C.min(axis=0), 1e8)
                    av = whole & ~(ui[pl] if ak and s >= ak else False)
                    ks, inv = np.unique(uk[pl][av], return_inverse=True)
                    ls = {int(v) for v in old[list(sl).index(s)]} | {int(G[s, d]) for q in sq for d in nb[q] if not insq[d]}
                    if len(ks):
                        ww, ee = np.zeros(len(ks)), np.zeros(len(ks))
                        np.add.at(ww, inv, w[av])
                        np.add.at(ee, inv, (w * o)[av])
                        top = np.argsort(-ee)[:40]
                        top = top[ee[top] > 0]
                        if len(top):
                            _, p = self.best4(ks[top], ww[top], (ee / ww)[top])
                            self.pals.append(list(p))
                            self.E.append(self.err_pal(p))
                            E = np.concatenate([E, self.E[-1][None]])
                            ls.add(len(E) - 1)
                    best = None
                    for v in sorted(ls):
                        G[s, sq] = v
                        r = rows([s], rs, pl, at_)[0]
                        c = float(np.minimum(o, r) @ w)
                        if best is None or c < best[0]:
                            best = c, v, r
                    G[s, sq] = best[1]
                    C[s] = best[2]
                c1 = float(C.min(axis=0) @ w)
                if c1 < c0 - 1e5:
                    won += c0 - c1
                    A0[:, pl] = C
                    pr = None
                else:
                    G[np.ix_(sl, sq)] = old
                    del self.pals[np0:], self.E[np0:]
                    E = E[:np0]
            if self.verbose > 1:
                print('    cleared and filled again (%d): %.1f M' % (n, won / 1e6), flush=True)
            return won
        if tries:
            ruin(tries)
        # each palette in one slot again
        pals, slot, E, num = [list(self.pals[s]) for s in range(ng)], list(range(ng)), [self.E[s] for s in range(ng)], {}
        self.isl = {}
        for s in range(ng):
            num[s, same[tuple(sorted(self.pals[s]))]] = s
            lab = {}
            for a in range(nx * ny):
                v = int(G[s, a])
                if (s, v) not in num:
                    num[s, v] = len(pals)
                    pals.append(list(self.pals[v]))
                    slot.append(s)
                    E.append(self.E[v])
                lab[a % nx, a // nx] = num[s, v]
            self.isl[s] = lab
        self.pals, self.slot, self.E = pals, slot, E
        return self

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
        self.run()
        self.refine()
        for i in range(3):
            t = self.tot[1]
            self.search().refine()
            if self.tot[1] > t * .99:
                break
        for i in range(self.TRIES):
            self.seed = i + 1 + 100 * SEEDS.get(self.L.index, 0)
            self.search(1, 200).refine()
        self.pics = {}
        self.thin_set()
        lams = [0] + [1e5 * 1.5 ** k for k in range(32)]
        lo, hi = 0, len(lams)                       # (the smallest that fits)
        while lo < hi:
            i = (lo + hi) // 2
            self.thin(lams[i])
            n, m = self.count()
            if self.verbose > 1:
                print('  lam %.2f: %d cells, %d pairs (%d, %d), error %.1f M' % (lams[i] / 1e6, n, m, max_cells, max_pairs, self.tot[1] / 1e6), self.rings_n)
            if n <= max_cells and m <= max_pairs:
                hi = i
            else:
                lo = i + 1
        if hi == len(lams):
            raise ValueError('regions')
        self.thin(lams[hi])
        return self

    def thin_set(self):
        """for each key: its places by the palettes they may have: [the pictures a place can take: error, palette], the places"""
        val, inv = np.unique(self.valid, axis=1, return_inverse=True)
        inv = inv.reshape(-1)
        grp = defaultdict(list)
        for i, (k, c) in enumerate(zip(self.pk.tolist(), inv.tolist())):
            grp[k, c].append(i)
        self.by_key = defaultdict(list)
        for (k, c), it in grp.items():
            o = {}
            for v in val[:, c].tolist():
                if v >= 0:
                    e, q = float(self.E[v][k]), self.pic(k, v)
                    if q not in o or e < o[q][0]:
                        o[q] = e, v
            self.by_key[k].append((o, it, float(self.pw[it].sum())))

    def thin(self, lam):
        """each place its best palette, a cell's picture kept only if it wins at least lam over the cell's others"""
        cur, err = np.zeros(len(self.pk), np.int64), np.zeros(len(self.pk))
        for k, gs in self.by_key.items():
            use = {min(o, key=lambda q: (o[q][0], q)) for o, it, w in gs}
            while len(use) > 1:
                best = None
                for q in sorted(use):
                    c = 0
                    for o, it, w in gs:
                        if q in o and min(((o[r][0], r) for r in use if r in o))[1] == q:
                            rest = [o[r][0] for r in use if r in o and r != q]
                            if not rest:
                                c = 1e30
                                break
                            c += w * (min(rest) - o[q][0])
                    if best is None or c < best[0]:
                        best = c, q
                if best[0] >= lam or best[0] >= 1e30:
                    break
                use.discard(best[1])
            for o, it, w in gs:
                e, r = min((o[r][0], r) for r in use if r in o)
                cur[it], err[it] = o[r][1], e
        self.cur, self.err = cur, err
        self.tot = (self.tot[0], float((err * self.pw).sum()))

    def cap(self, keys, most):
        """the rings' (walls') variants down to most: the one that wins least joins another of its cell's palettes"""
        ks = {self.kix[k] for k in keys}
        grp = defaultdict(list)
        for i in range(len(self.pk) - 1):
            if self.pk[i] in ks and not self.pu[i] and self.pu[i + 1]:
                grp[self.pk[i], self.cur[i], self.cur[i + 1]].append(i)
        al = {}
        for g, it in grp.items():
            va = self.valid[:, it]
            al[g] = {int(a[0]) for a in va if a[0] >= 0 and (a == a[0]).all()}

        def cost(k, v, u):
            return self.E[v][k] + .5 * self.E[u][self.kix[0, self.keys[k][1]]]
        while len(grp) > most:                      # (two of one cell's together on what both may have)
            best = None
            by = defaultdict(list)
            for g in grp:
                by[g[0]].append(g)
            for k, gs in by.items():
                for g, h in combinations(gs, 2):
                    both = al[g] & al[h]
                    if both:
                        w = min(both, key=lambda w: self.E[w][k])
                        x = min(both, key=lambda x: self.E[x][self.kix[0, self.keys[k][1]]])
                        c = sum(len(grp[q]) * (cost(k, w, x) - cost(*q)) for q in (g, h))
                        if best is None or c < best[0]:
                            best = (c, g, h, (k, w, x), both)
            assert best, 'regions: too many ring cells: %d, at most %d' % (len(grp), most)
            c, g, h, q, both = best
            it = grp.pop(g) + grp.pop(h)
            if q in grp:
                it += grp[q]
                both = both & al[q]
            grp[q], al[q] = it, both
            for i in it:
                self.cur[i], self.cur[i + 1] = q[1:]
        return self

    def apply(self):
        """the level with its variants: the cells' places, palettes, uses; what palettes each may have (L.allow)"""
        L = self.L
        L._use()
        self.cap(L.rings, 184)
        self.cap(L.walls, 26 if self.keep else 72)
        L.pals = [list(p) for p in self.pals]
        old = {k: L.front[k] for k in L.cells}
        ringset, wallset = set(L.rings), set(L.walls)
        grp = defaultdict(list)                     # (key, palette, its leftover's) -> places
        i = 0
        while i < len(self.pk):
            u = self.cur[i + 1] if i + 1 < len(self.pk) and self.pu[i + 1] else None
            grp[self.pk[i], self.cur[i], u].append(i)
            i += 1 if u is None else 2
        cells, pal, uses, front, allow, new = {}, {}, Counter(), {}, {}, {}
        rings, walls = [], []
        dv = {s: s for s in range(self.nglob)}
        arena, ak = getattr(L, 'arena', ()), getattr(L, 'arena_k', 0)

        def put(k, k0, v, n, al):
            assert k not in cells, k
            cells[k], front[k], uses[k], pal[k], allow[k] = self.px[k0], old[k0], n, v, al
        num, seen = 0, set()
        for (ki, v, u), it in sorted(grp.items(), key=lambda t: (t[0][0], -len(t[1]))):
            k = self.keys[ki]
            va = self.valid[:, it]
            al = {int(a[0]) for a in va if a[0] >= 0 and (a == a[0]).all()}
            assert v in al and (u is None or u in al)
            if k in self.keep:
                continue
            if u is None and k not in seen:
                q = k
                seen.add(k)
            else:
                num += 1
                q = k[0], k[1] | num << VAR
            put(q, k, v, len(it), al)
            if u is not None:
                put((0, q[1]), (0, k[1]), u, 1, al)
                if k in ringset:
                    rings.append(q)
                elif k in wallset:
                    walls.append(q)
            for i in it:
                new[self.pc[i]] = q
        for k in self.keys:                         # (those only shown by a routine: the level's palettes there)
            if k not in cells and (k in self.keep or k not in self.pos and not any(k == (0, q[1]) for q in ringset | wallset)):
                al = {g for g in range(self.nglob) if k not in arena or g < ak}
                put(k, k, min(al, key=lambda g: self.E[g][self.kix[k]]), L.uses[k], al)
        # the map: the plane-2 blocks with variants are blocks of their own
        for by in range(L.lv['size_y']):
            for bx in range(L.lv['size_x']):
                rows = [[new.get((4 * bx + i, 4 * by + j), (0, None))[1] for i in range(4)] for j in range(4)]
                b2 = L.block(L.b2[by][bx])
                rows = tuple(tuple(b2[j][i] if e is None else e for i, e in enumerate(r)) for j, r in enumerate(rows))
                if rows != tuple(tuple(r) for r in b2):
                    bid = ('var', rows)
                    L._blk[bid] = rows
                    L.b2[by][bx] = bid
        L.cells, L.cell_pal, L.uses, L.front, L.allow = cells, pal, uses, front, allow
        L.colsets = {k: frozenset(c for r in px for c in r) for k, px in cells.items()}
        L.rings, L.walls = sorted(rings), sorted(walls)
        assert len(L.rings) <= 184 and len(L.walls) <= 72
        L.regions = self
        return self

    def finish(self):
        """after priority: the 8 hardware palettes again, the cells on an island's told its colours; self.table: the
        run-time data"""
        L = self.L
        vof, rw = dict(L.cell_pal), set(L.rings) | set(L.walls)
        L.pal_over, L.dup_over = dict(getattr(L, 'pal_over', {})), {}
        for k, v in L.cell_pal.items():
            if v >= self.nglob:
                L.pal_over[k] = L.pals[v]
                L.cell_pal[k] = self.slot[v]
                L.dup_over[k] = L.dup.get(v, 0)
        self.fpals = [(list(p) + [p[0]] * 4)[:4] for p in L.pals]
        L.pals = L.pals[:self.nglob]
        L.dup = {v: i for v, i in L.dup.items() if v < self.nglob}
        # the squares: a number for each set of 8 palettes; a palette none of a square's cells use may be any, so squares
        # share a set where they can
        need = {q: list(range(self.nglob)) if q in self.deflt else [None] * self.nglob for y in range(self.ny) for q in
                ((x, y) for x in range(self.nx))}
        for cy in range(self.h):
            for cx in range(self.w):
                k = L.entry(cx, cy)
                for v in {vof[k], vof.get((0, k[1]), vof[k]) if k in rw else vof[k]}:
                    for q in self.squares(cx, cy):
                        n = need[q]
                        assert n[self.slot[v]] in (None, v), 'regions: two palettes in one'
                        n[self.slot[v]] = v
        zones, at = [], {}
        for q in sorted(need, key=lambda q: (need[q].count(None), q)):
            n = need[q]
            i = next((i for i, z in enumerate(zones) if all(a is None or b is None or a == b for a, b in zip(z, n))), None)
            if i is None:
                i = len(zones)
                zones.append(list(n))
            else:
                zones[i] = [b if a is None else a for a, b in zip(zones[i], n)]
            at[q] = i
        zones = [tuple(s if v is None else v for s, v in enumerate(z)) for z in zones]
        rows = [bytes(at[x, y] for x in range(self.nx)) for y in range(self.ny)]
        assert len(zones) <= 256, 'regions: %d zones' % len(zones)
        self.zones, self.rows = zones, rows

        def pals_at(x, y):
            q = min(max(0, x) // SQ, self.nx - 1), min(max(0, y) // SQ, self.ny - 1)
            return [self.fpals[v] for v in zones[at[q]]]
        L.pals_at = pals_at
        return self

    def table(self):
        """what data() needs, for the build's cache"""
        L = self.L
        return {'cyc': L.cyc_states, 'tags': L.cyc_tags, 'nx': self.nx, 'ny': self.ny, 'zones': self.zones, 'pals': self.fpals,
                'rows': self.rows}


def data(t, rgb, at):
    """the level's run-time data (regpal.s) at address at: db cycles, squares across, squares down; dw zones, palettes,
    rows; dw each cycle; a cycle: db states, then (steps, palette number) each; a zone: the 8 palettes; a palette:
    db the cycles (bits; 0: none), the first's palettes, dw its colours (8 bytes for each palette number of the
    first cycle, then again for each of the second's); a row of squares: a zone each"""
    out = bytearray(9 + 2 * len(t['cyc']))
    out[0:3] = bytes([len(t['cyc']), t['nx'], t['ny']])

    def w(o, v):
        out[o:o + 2] = bytes([v & 255, v >> 8])
    for c, st in enumerate(t['cyc']):
        w(9 + 2 * c, at + len(out))
        out += bytes([len(st)]) + b''.join(bytes(x) for x in st)
    w(3, at + len(out))
    for z in t['zones']:
        out += bytes(z)
    w(5, at + len(out))
    pt = len(out)
    out += bytes(4 * len(t['pals']))
    seen = {}
    for v, p in enumerate(t['pals']):
        cs = sorted({t['tags'][(c >> 12) - 1][0] for c in p if c >> 12})
        assert len(cs) <= 2, 'regions: a palette of three cycles'
        n = [1 + max(q for _, q in t['cyc'][c]) for c in cs]
        b = bytearray()
        for j2 in range(n[1] if len(n) > 1 else 1):
            for j in range(n[0] if n else 1):
                for c in p:
                    if c >> 12:
                        g, traj = t['tags'][(c >> 12) - 1]
                        c = traj[j if g == cs[0] else j2]
                    x = rgb(c)
                    b += bytes([x & 255, x >> 8])
        b = bytes(b)
        if b not in seen:
            seen[b] = at + len(out)
            out += b
        out[pt + 4 * v:pt + 4 * v + 4] = bytes([sum(1 << c for c in cs), n[0] if n else 1, seen[b] & 255, seen[b] >> 8])
    w(7, at + len(out))
    rt = len(out)
    out += bytes(2 * t['ny'])
    seen = {}
    for y, r in enumerate(t['rows']):
        if r not in seen:
            seen[r] = at + len(out)
            out += r
        w(rt + 2 * y, seen[r])
    return bytes(out)
