"""Sonic Pocket Adventure for Game Boy Color: the endings and the docking scene as pictures ready for the hardware.

ending.py gives each scene as the original's steps (planes, sprites, palettes, fades, sounds). Here every V-Blank's work
is made from them at build time, 60 pictures a second (the step's picture and one half way before it), for the player
src/mov.s: a record per picture with the OAM page, the palettes, the scroll, the copies to VRAM (tiles ahead of time, map
rows with their picture) within what a V-Blank has time for. The data lies in the high ROM banks.
"""
import hashlib
import inspect
import itertools
import math
import multiprocessing
import os
import pickle
import random

import numpy as np

import ending
import sonic

ANY = 0xFFFF                                        # a pixel that nobody sees
SNDLINE = 32                                        # the sound's line (HUD_TOP)
Y0 = 4                                              # (the NGPC's 152 lines: 4 off at the top and the bottom)
H = 144
VB = 1950                                           # a V-Blank's room (M-cycles at double speed, the interrupt's own off)
C_OAM, C_PAL, C_REG, C_RUN, C_BLK = 230, 300, 40, 64, 16
CACHE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'build', 'spa_cache')


def f5(v):                                          # a colour's 4 bits -> 5
    return v << 1 | v >> 3


def gb555(c, fade):
    k, lv = fade
    o = 0
    for i, sh in enumerate((0, 4, 8)):
        v = c >> sh & 15
        v = min(15, v + lv) if k else max(0, v - lv)
        o |= f5(v) << 5 * i
    return o


def dist(a, b):
    """two colours (12 bits; tuples of them, one per palette state): the squared distance, green weighted"""
    d = 0
    for x, y in zip(a, b):
        for sh, w in ((0, 3), (4, 6), (8, 1)):
            e = (x >> sh & 15) - (y >> sh & 15)
            d += w * e * e
    return d


def pack(sets, npal, size, fixed=()):
    """sets: {frozenset(colours): {colour: pixels}}: npal palettes of `size` colours for all of them, the least error.
    fixed: colours that every palette starts with -> the palettes (lists), each set's palette, the error"""
    room = size - len(fixed)
    pals = []

    def need(w):
        return {c: n for c, n in w.items() if c not in fixed}

    def best(w):
        """the colours kept of w (Counter): the least used merged into the nearest"""
        w = dict(w)
        cost = 0
        m = {}
        while len(w) > room:
            c = min(w, key=lambda c: w[c] * min(dist(c, d) for d in list(w) + list(fixed) if d != c))
            d = min((d for d in list(w) + list(fixed) if d != c), key=lambda d: dist(c, d))
            cost += w[c] * dist(c, d)
            if d in w:
                w[d] += w[c]
            del w[c]
        return list(w), cost
    groups = []                                     # [weights, members]
    for s, w in sorted(sets.items(), key=lambda t: (-len(t[0]), -sum(t[1].values()), sorted(t[0]))):
        n = need(w)
        for g in groups:                            # (inside one: free)
            if all(c in g[0] for c in n):
                for c in n:
                    g[0][c] += n[c]
                g[1].append(s)
                break
        else:
            groups.append([dict(n), [s]])

    def err(g):
        cols = best(g[0])[0] + list(fixed)
        return sum(n * min(dist(c, d) for d in cols) for c, n in g[0].items()) if cols else 0
    E = [err(g) for g in groups]
    pc = {}
    while len(groups) > 1:
        bst = None
        for i in range(len(groups)):
            for j in range(i):
                k = (id(groups[i]), id(groups[j]))
                if k not in pc:
                    w = dict(groups[i][0])
                    for c, n in groups[j][0].items():
                        w[c] = w.get(c, 0) + n
                    pc[k] = err([w]) - E[i] - E[j]
                if bst is None or pc[k] < bst[0]:
                    bst = (pc[k], i, j)
        if len(groups) <= npal and bst[0] > 0:
            break
        _, i, j = bst
        w = dict(groups[i][0])
        for c, n in groups[j][0].items():
            w[c] = w.get(c, 0) + n
        g = [w, groups[i][1] + groups[j][1]]
        for k in (i, j):
            del groups[k], E[k]
        groups.append(g)
        E.append(err(g))
        pc = {k: v for k, v in pc.items() if k[0] in {id(x) for x in groups} and k[1] in {id(x) for x in groups}}
        KEEP.append(groups[-1])                     # (ids not used again)
    pals = [best(g[0])[0] for g in groups]

    def cost(w, p):
        cols = p + list(fixed)
        return sum(n * min(dist(c, d) for d in cols) for c, n in w.items()) if cols else 1 << 60
    for _ in range(6):                              # (each set to its best palette, the palettes made again)
        at = {s: min(range(len(pals)), key=lambda i: cost(w, pals[i])) for s, w in sets.items()}
        new = []
        for i in range(len(pals)):
            w = {}
            for s, a in at.items():
                if a == i:
                    for c, n in need(sets[s]).items():
                        w[c] = w.get(c, 0) + n
            new.append(best(w)[0] if w else pals[i])
        if new == pals:
            break
        if sum(min(cost(w, p) for p in new) for w in sets.values()) > sum(min(cost(w, p) for p in pals) for w in sets.values()):
            break
        pals = new
    at = {s: min(range(len(pals)), key=lambda i: cost(w, pals[i])) for s, w in sets.items()}
    return [list(fixed) + p for p in pals], at, sum(min(cost(w, p) for p in pals) for w in sets.values())


KEEP = []


def refine(sets, pals, at, e):
    """pack's palettes made better by a search over their colours (nothing to do without an error)"""
    if not e:
        return pals, at, e
    cols = sorted({q for s in sets for q in s})
    ci = {c: i for i, c in enumerate(cols)}
    D = np.array([[dist(a, b) for b in cols] for a in cols], float)
    W = np.zeros((len(sets), len(cols)))
    for i, w in enumerate(sets.values()):
        for c, n in w.items():
            W[i, ci[c]] = n
    P0 = [([ci[c] for c in p] * 4)[:4] for p in pals]
    best = None
    for seed in range(4):
        r = np.random.default_rng(seed)
        P = [list(p) for p in P0]
        E = np.array([W @ D[:, p].min(axis=1) for p in P])
        c = E.min(axis=0).sum()
        T0, its = c * .004, 40000
        if best is None:
            best = c, P0
        for it in range(its):
            i, j, n = r.integers(len(P)), r.integers(4), r.integers(len(cols))
            o = P[i][j]
            if n in P[i]:
                continue
            P[i][j] = n
            old = E[i].copy()
            E[i] = W @ D[:, P[i]].min(axis=1)
            d = E.min(axis=0).sum()
            if d <= c or r.random() < math.exp((c - d) / (T0 * (1 - it / its) + 1)):
                c = d
                if c < best[0]:
                    best = c, [list(p) for p in P]
            else:
                P[i][j], E[i] = o, old
    pals = [[cols[i] for i in dict.fromkeys(p)] for p in best[1]]
    at = {s: min(range(len(pals)), key=lambda i: sum(n * min(dist(c, d) for d in pals[i]) for c, n in w.items()))
          for s, w in sets.items()}
    return pals, at, int(best[0])


# palettes by rows: two of the 8 rewritten in the H-Blank before each row of cells from 2 to 17 (mov.s mv_stat), so each
# pair holds for four rows: (the pair's number, its rows from, to)
BANDS = [(p, max(0, r), min(19, r + 4)) for r in range(-2, 18, 1) for p in (r + 2 & 3,)]
BANDS = [(p, a if a > 1 else 0, 19 if b > 17 else b) for p, a, b in BANDS if b > 1]


def rowed(sets):
    """sets: (colours, row of cells) -> weights: palettes by BANDS, as refine -> [4 colours] two a band, each set's own"""
    cols = sorted({q for s, r in sets for q in s})
    ci = {c: i for i, c in enumerate(cols)}
    D = np.array([[dist(a, b) for b in cols] for a in cols], float)
    row = np.array([r for s, r in sets])
    W = np.zeros((len(sets), len(cols)))
    for i, w in enumerate(sets.values()):
        for c, n in w.items():
            W[i, ci[c]] = n
    rows = [[i for i in range(len(sets)) if a <= row[i] < b] for p, a, b in BANDS for k in (0, 1)]
    with multiprocessing.Pool() as p:
        best = min(p.map(_rowed, [(seed, rows, W, D) for seed in range(8)], 1), key=lambda t: t[0])
    return [[cols[i] for i in p] for p in best[1]], dict(zip(sets, best[2])), int(best[0])


def _rowed(a):
    """one search of rowed's -> its error, the palettes, each set's"""
    seed, rows, W, D = a
    r = np.random.default_rng(seed)
    P = []
    for g in rows:
        w = W[g].sum(axis=0) + 1e-9
        P.append([int(c) for c in r.choice(len(D), 4, p=w / w.sum())])
    E = np.full((len(P), len(W)), 1e12)
    for i, g in enumerate(rows):
        E[i, g] = W[g] @ D[:, P[i]].min(axis=1)
    c = E.min(axis=0).sum()
    its, T0 = 400000, 60000
    has = [np.flatnonzero(w) for w in W]
    for it in range(its):
        i, j = r.integers(len(P)), r.integers(4)
        g = rows[i]
        if not g:
            continue
        u = has[g[r.integers(len(g))]]              # (a colour of one of its sets)
        n, o = int(u[r.integers(len(u))]), P[i][j]
        if n in P[i]:
            continue
        P[i][j] = n
        old = E[i].copy()
        E[i, g] = W[g] @ D[:, P[i]].min(axis=1)
        d = E.min(axis=0).sum()
        if d <= c or r.random() < math.exp((c - d) / (T0 * (1 - it / its) ** 4 + 1)):
            c = d
        else:
            P[i][j], E[i] = o, old
    return c, P, [int(i) for i in E.argmin(axis=0)]


def pack_more(sets, base, more):
    """the palettes `base` as they are and `more` new ones (4 colours) for the sets the first ones do not hold"""
    rnd = random.Random(1)

    def cost(w, p):
        return sum(n * min(dist(c, d) for d in p) for c, n in w.items())
    c0 = {s: min(cost(w, p) for p in base) for s, w in sets.items()}
    bad = [s for s in sets if c0[s]]
    cols = sorted({c for s in bad for c in s})

    def total(P):
        return sum(min([c0[s]] + [cost(sets[s], p) for p in P]) for s in bad)
    best = None
    for start in range(6):
        P = [rnd.sample(cols, min(4, len(cols))) for _ in range(more)]
        c = total(P)
        ch = True
        while ch:
            ch = False
            for p in P:
                for i in range(len(p)):
                    for d in cols:
                        o = p[i]
                        if d in p:
                            continue
                        p[i] = d
                        e = total(P)
                        if e < c:
                            c, ch = e, True
                        else:
                            p[i] = o
        if best is None or c < best[0]:
            best = (c, [list(p) for p in P])
    pals = base + best[1]
    at = {s: min(range(len(pals)), key=lambda i: cost(w, pals[i])) for s, w in sets.items()}
    return pals, at, best[0]


class Figure:
    """a figure's pixels {(x, y): colour}: its columns of 8, each column's boxes 16 high from its own first line: per
    column and way the boxes [(first line, the colours' pixels)]"""

    def __init__(self, px, ci):
        self.px = px
        self.x0, self.y0 = min(x for x, y in px), min(y for x, y in px)
        self.h = max(y for x, y in px) - self.y0 + 1
        self.w = (max(x for x, y in px) - self.x0) // 8 + 1
        A = np.full((self.h + 32, self.w * 8), -1)
        for (x, y), c in px.items():
            A[y - self.y0 + 16, x - self.x0] = ci[c]
        self.H = []
        for k in range(self.w):
            ways = []
            for o in range(16):
                L, seen = [], None
                for y in range(16 - o, self.h + 16, 16):
                    b = A[y:y + 16, k * 8:k * 8 + 8]
                    h = np.bincount(b[b >= 0], minlength=len(ci))
                    if h.any():
                        L.append((y - 16, h))
                ways.append(L)
            self.H.append(ways)


class Pals:
    """a try's palettes (3 colour numbers each): what a box costs with 1, 2 or 3 of them"""

    def __init__(self, P, D):
        self.P, self.sub = P, []
        for m in (1, 2, 3):
            for cb in itertools.combinations(range(len(P)), min(m, len(P))):
                self.sub.append((m, cb, D[:, sorted(set().union(*(P[i] for i in cb)))].min(axis=1)))
        self.M = [(np.array([u[2] for u in self.sub if u[0] == m]), [u[1] for u in self.sub if u[0] == m]) for m in (1, 2, 3)]
        self.memo = {}

    def box(self, h):
        """[(error, the palettes)] for 1, 2, 3 of them"""
        k = h.tobytes()
        if k not in self.memo:
            r = []
            for M, cb in self.M:
                e = M @ h
                i = int(np.argmin(e))
                r.append((int(e[i]), cb[i]))
            self.memo[k] = r
        return self.memo[k]


def fit(figs, pl, limit=10):
    """figs: a picture's figures [(Figure, y)] -> (cost, error, the most objects on a line, per figure and column the
    (way, the boxes' palettes)): the least colour error with at most `limit` objects a line"""
    top = min(y for f, y in figs)
    hh = max(y + f.h for f, y in figs) - top + 48
    ch = []
    for n, (f, y) in enumerate(figs):
        for k in range(f.w):
            V, E, W = [], [], []
            for o in range(16):
                r = [(yy, pl.box(h)) for yy, h in f.H[k][o]]
                for ms in itertools.product((0, 1, 2), repeat=len(r)):
                    v = np.zeros(hh, np.int64)
                    e = 0
                    for (yy, b), m in zip(r, ms):
                        a = y - top + yy + 16
                        v[a:a + 16] += m + 1
                        e += b[m][0]
                    V.append(v)
                    E.append(e)
                    W.append((o, ms))
            ch.append((np.array(V), np.array(E), W, n, k))
    cur = [int(np.argmin(E + 20 * V.sum(axis=1))) for V, E, W, n, k in ch]
    tot = sum(c[0][i] for c, i in zip(ch, cur))
    for lam in (300, 3000, 100000):
        for _ in range(2):
            for j, (V, E, W, n, k) in enumerate(ch):
                rest = tot - V[cur[j]]
                c = E + V.sum(axis=1) // 16 + lam * (np.maximum(0, rest + V - limit) ** 2).sum(axis=1)
                cur[j] = int(np.argmin(c))
                tot = rest + V[cur[j]]
    e = sum(int(c[1][i]) for c, i in zip(ch, cur))
    out = {}
    for (V, E, W, n, k), i in zip(ch, cur):
        o, ms = W[i]
        out[n, k] = (o, [pl.box(h)[m][1] for (yy, h), m in zip(figs[n][0].H[k][o], ms)])
    return e + 100000 * int((np.maximum(0, tot - limit) ** 2).sum()), e, int(tot.max()), out


def _search(a):
    figs, n, ncol, D, seed, its = a
    rnd = random.Random(seed)

    def ev(P):
        pl = Pals(P, D)
        return sum(w * fit(f, pl)[0] for f, w in figs)
    P = [frozenset(rnd.sample(range(ncol), 3)) for _ in range(n)]
    c = ev(P)
    best = (c, P)
    for it in range(its):
        i = rnd.randrange(n)
        q = set(P[i])
        q.discard(rnd.choice(sorted(q)))
        while len(q) < 3:
            q.add(rnd.randrange(ncol))
        R = P[:i] + [frozenset(q)] + P[i + 1:]
        d = ev(R)
        if d <= c or rnd.random() < math.exp((c - d) / (c * .03 * (1 - it / its) + 1)):
            P, c = R, d
        if c < best[0]:
            best = (c, P)
    return best


def fig_pals(pics, D, n=8, seeds=8, its=200):
    """pics: [(a picture's figures, weight)]: the best n palettes of 3 colour numbers for them (a search)"""
    nc = len(D)
    if nc <= 3:
        return [frozenset(range(nc))]
    if nc <= 6:                                     # (few colours: every set of 3 that fits)
        al = [frozenset(q) for q in itertools.combinations(range(nc), 3)]
        if len(al) <= n:
            return al
    k = hashlib.sha1(repr((n, seeds, its, D.tolist(), [(w, [(y, f.x0, f.y0, sorted((z, int(c)) for z, c in f.px.items()))
                                                             for f, y in q]) for q, w in pics])).encode()
                     + inspect.getsource(fit).encode() + inspect.getsource(_search).encode()).hexdigest()
    at = os.path.join(CACHE, 'objpal_%s.pk' % k[:20])
    if os.path.exists(at):                          # (the search takes minutes: kept with the build's other work)
        with open(at, 'rb') as h:
            return pickle.load(h)
    with multiprocessing.Pool() as p:
        r = min(p.map(_search, [(pics, n, nc, D, s, its) for s in range(seeds)], 1), key=lambda t: t[0])[1]
    os.makedirs(CACHE, exist_ok=True)
    with open(at, 'wb') as h:
        pickle.dump(r, h)
    return r


def tile16(px):
    """8 x 8 colour numbers -> 16 bytes"""
    b = bytearray()
    for r in px:
        lo = hi = 0
        for v in r:
            lo, hi = lo << 1 | int(v) & 1, hi << 1 | int(v) >> 1
        b += bytes((lo, hi))
    return bytes(b)


class Scene:
    """a scene's pictures for the hardware: per picture its 32 x 19 cells wanted (tile, palette) or None, scroll, objects,
    palettes"""

    def __init__(self, rom, sc, mid=True, bgspr=(), midbg=True, under=False):
        """bgspr: palettes of the sprites drawn into the background (in front of the others); under: the others stand
        still: what they cover may be anything"""
        self.under = under
        self.rom, self.sc = rom, sc
        self.pics = []
        self.cells = []                             # the cells' pictures: (colour key grid) -> number
        self.build(mid, bgspr, midbg)

    def colour(self, code):
        """a pixel's colour in every palette state (code 0: the backdrop, line 48's first)"""
        if code == 0:
            return tuple(st.get(48, (0,))[0] for st in self.sc['states'])
        if code >= 0x8000:
            return (int(code) & 0xFFF,) * len(self.sc['states'])
        return tuple(st.get(int(code) // 4, (0, 0, 0))[int(code) % 4 - 1] for st in self.sc['states'])

    def build(self, mid, bgspr, midbg):
        rom, sc = self.rom, self.sc
        steps = sc['steps']
        cellsets, cellpx = {}, {}                   # a cell's code picture -> its colours' counts
        plane_cache = {}
        objs = []
        prev = None
        for n, s in enumerate(steps):
            bspr = [q for q in s['spr'] if q[3] in bgspr]
            ospr = [q for q in s['spr'] if q[3] not in bgspr]
            sx = sy = 0
            if s['p2'] is not None:
                sx, sy = s['p2'][1], s['p2'][2]
            dark = s.get('blank') or s['fade'][1] == 15
            cells = None if dark else self.grid(s, bspr, sx, sy, plane_cache, ospr)
            m = None
            if mid and prev is not None:
                a = prev[2]
                if len(a) == len(ospr) and all(p[3] == q[3] and abs(p[1] - q[1]) <= 6 and abs(p[2] - q[2]) <= 6
                                               for p, q in zip(a, ospr)):
                    m = [(q[0], (p[1] + q[1]) >> 1, (p[2] + q[2]) >> 1) + tuple(q[3:]) for p, q in zip(a, ospr)]
            keep = midbg and prev is not None and prev[5] and s['p1'] is None and prev[0]['p1'] is None
            for half in (0, 1):
                p = dict(cells=cells, scx=sx & 255, scy=(sy + Y0) & 255, spr=ospr, fade=s['fade'], st=s['st'], dark=dark, blank=s.get('blank'), bspr=bspr,
                         snd=s['snd'] if half == 0 else [], step=n, s=s)
                if half == 0:
                    if m is not None:
                        p['spr'] = m
                    if keep:
                        d = sx - prev[3]
                        d = (d + 128) % 256 - 128
                        p['scx'] = prev[3] + (d >> 1) & 255
                if 'panel' in s:
                    w = s['panel']
                    p['wx'] = 91 - w                 # (WX: 7 more than its first column)
                    p['roll'] = s['roll']
                    if half == 0 and prev is not None and 'panel' in prev[0]:
                        p['wx'] = 91 - ((prev[0]['panel'] + w) >> 1)
                        p['roll'] = (prev[0]['roll'] + s['roll']) >> 1
                self.pics.append(p)
            prev = (s, None, ospr, sx, sy, True)
        self.plane_cache = plane_cache

    def grid(self, s, bspr, sx, sy, cache, ospr=()):
        """the 32 x 19 cells of the map (its origin: the back plane's) as code pictures; None: not on screen"""
        code = np.zeros((152, 256), np.uint16)
        p2, p1 = s['p2'], s['p1']
        base = p2
        k = (id(p2[0]) if p2 else 0, id(p1[0]) if p1 else 0, p1 and p1[1], p1 and p1[2], sx if p1 or bspr else 0,
             tuple(bspr), sx // 8 if not (p1 or bspr) else 0)
        if k in cache:
            return cache[k]
        if p2:
            P = p2[0].px
            assert P.shape[1] in (160, 256)
            code[:, :P.shape[1]] = P[:152]
        if not p2:
            code[:] = 0
        view = np.zeros((152, 160), np.uint16)
        if p1:
            P, x, y = p1
            q = P.px[np.ix_((np.arange(152) + y) % P.px.shape[0], (np.arange(160) + x) % P.px.shape[1])]
            view = np.where(q > 0, q, view)
        if self.under:
            for o, x, y, pid, fl in ospr:
                for (dx, dy), v in sonic.sprite_px(self.rom, o).items():
                    X, Y = x + (-dx - 1 if fl else dx), y + dy
                    if 0 <= X < 160 and Y0 <= Y < Y0 + H:
                        view[Y, X] = ANY
        for o, x, y, pid, fl in reversed(bspr):
            cs = self.rom.palette(pid)
            for (dx, dy), v in sonic.sprite_px(self.rom, o).items():
                X, Y = x + (-dx - 1 if fl else dx), y + dy
                if 0 <= X < 160 and 0 <= Y < 152:
                    view[Y, X] = 0x8000 | cs[v - 1]
        xs = (np.arange(160) + sx) % 256
        t = code[:, xs]
        code[:, xs] = np.where(view > 0, view, t)
        out = {}
        for c in range(21):
            mx = (sx // 8 + c) % 32
            if c == 20 and sx % 8 == 0:
                continue
            for my in range(19):
                b = code[my * 8:my * 8 + 8, mx * 8:mx * 8 + 8].tobytes()
                out[mx, my] = b
        cache[k] = out
        KEEP.append((p2, p1))
        return out


class Movie:
    def __init__(self, rom):
        self.rom = rom
        self.pics = []
        self.scenes = []

    def group(self, scenes, opts=None):
        """scenes shown one after the other with the same object palettes"""
        ob = self.objects(scenes)
        for n, sc in enumerate(scenes):
            self.add(sc, ob=ob, **((opts or {}).get(n, {})))

    def add(self, scene, ob=None, **opt):
        """the scene's cells and objects in 8 + 8 palettes; its pictures after the ones before"""
        rom, sc = self.rom, scene.sc
        sets, keyw = {}, {}
        use = {}
        for p in scene.pics:
            if p['cells']:
                k = id(p['cells'])
                use[k] = (p['cells'], use.get(k, (0, 0))[1] + 1)
        info = {}
        rowof = lambda q: 0
        if opt.get('bands'):                        # (the palettes by rows: a cell picture by its row on the screen)
            sy = {p['scy'] for p in scene.pics if p['cells']}
            assert len(sy) == 1 and min(sy) % 8 == Y0
            rowof = lambda q, o=min(sy) // 8: (q[1] - o) & 31
        for cells, n in use.values():
            for b in {(b, rowof(q)) for q, b in cells.items()}:
                if b not in info:
                    v, c = np.unique(np.frombuffer(b[0], np.uint16), return_counts=True)
                    w = {}
                    for x, y in zip(v, c):
                        if x != ANY:
                            q = scene.colour(int(x))
                            w[q] = w.get(q, 0) + int(y)
                    info[b] = [w or {scene.colour(0): 1}, 0]
                info[b][1] += n
        bands = opt.get('bands')
        for b, (w, n) in info.items():
            s = (frozenset(w), b[1]) if bands else frozenset(w)
            d = sets.setdefault(s, {})
            for c, y in w.items():
                d[c] = d.get(c, 0) + y * min(n, 60)
        npal = opt.get('npal', 8)
        if 'base' in opt:                           # (palettes kept from the scene before, and `more` new ones)
            pals, at, e = pack_more(sets, [list(p) for p in opt['base']], opt['more'])
        elif bands:
            pals, at, e = rowed(sets)
        else:
            pals, at, e = refine(sets, *pack(sets, npal, 4))
        for p in pals:
            if 'base' not in opt:
                p.sort()
            p += [p[-1] if p else (0,) * len(sc['states'])] * (4 - len(p))
        self.err, self.pals = e, pals
        if 'last' in opt:                           # (palette 7: the credits' names)
            pals = pals + [[(0,) * len(sc['states'])] * 4] * (7 - len(pals)) + [opt['last']]
        tile = {}
        for b, (w, n) in info.items():
            i = at[(frozenset(w), b[1]) if bands else frozenset(w)]
            mp = {}
            px = np.frombuffer(b[0], np.uint16)
            for x in np.unique(px):
                q = scene.colour(int(x) if x != ANY else 0)
                mp[int(x)] = min(range(4), key=lambda j: dist(q, pals[i][j]))
            t = tile16(np.array([mp[int(v)] for v in px]).reshape(8, 8))
            tile[b] = (t, 2 * BANDS[i >> 1][0] + (i & 1) if bands else i)
        gr = {}
        for k, (cells, n) in use.items():
            gr[k] = {q: tile[b, rowof(q)] for q, b in cells.items()}
        opals, objf = ob or self.objects([scene])
        first = len(self.pics)
        for p in scene.pics:
            q = dict(p)
            q['cells'] = gr[id(p['cells'])] if p['cells'] else None
            q['obj'] = [] if p['dark'] else objf(p)
            lv = p['fade']
            raw = [b''.join(gb555(c[p['st']], lv).to_bytes(2, 'little') for c in pl) for pl in pals]
            q['bgp'] = b''.join(raw).ljust(64, b'\0')
            if bands:                               # (the first ones; the others' lines, places and colours)
                q['bgp'] = b''.join(b''.join(raw[2 * k:2 * k + 2]) for k in sorted(range(4), key=lambda k: BANDS[k][0]))
                v = [(8 * a - 5, bytes((0x80 | 16 * pr,)) + raw[2 * k] + raw[2 * k + 1])
                     for k, (pr, a, b) in enumerate(BANDS) if a]
                v = sorted(v + [(SNDLINE, b'\xff')])
                q['bands'] = b''.join(bytes((a,)) + d for a, d in v) + bytes((v[0][0],))
            q['obp'] = b''.join(gb555(c[0], lv).to_bytes(2, 'little') for pl in opals for c in pl).ljust(64, b'\0')
            if p['dark']:
                q.pop('bands', None)
                v = 0x7FFF if lv[0] and lv[1] == 15 or p['blank'] else 0
                q['bgp'] = q['obp'] = v.to_bytes(2, 'little') * 32
            for k in ('fade', 'st', 's', 'spr', 'blank', 'bspr'):
                q.pop(k, None)
            q['scene'] = sc['name']
            self.pics.append(q)
        self.scenes.append((sc['name'], first, len(self.pics)))
        print('%s: %d pictures, %d cell pictures, %d colour sets, error %d; %d object palettes' % (
            sc['name'], len(scene.pics), len(info), len(sets), e, len(opals)))
        return first

    def dark(self, steps, white, snd=()):
        """steps with nothing to see: the screen white or black"""
        for n in range(2 * steps):
            c = (b'\xff\x7f' if white else b'\0\0') * 32
            self.pics.append(dict(cells=None, scx=0, scy=Y0, dark=True, snd=list(snd) if n == 0 else [], obj=[], bgp=c, obp=c,
                                  scene='dark'))

    def objects(self, scenes):
        """the scenes' sprites as 8 x 16 objects: the sprites of one figure (the same place, or Sonic on the plane) drawn
        together, its pixels covered by boxes, each box by as few palettes of 3 colours as do; at most 10 objects a
        line (else the least wrong colours) -> the palettes, a function: a picture's objects
        [(y, x, 32 bytes, palette)] front first"""
        rom = self.rom
        figs = {}

        def figures(p):
            """the sprites by figure: [(x, y, ((sprite, dx, dy, palette, flip) ...))]"""
            g = []
            for o, x, y, pid, fl in p['spr']:
                for f in g:
                    if f[0] == x and abs(f[1] - y) <= 13:
                        f[2].append((o, 0, y - f[1], pid, fl))
                        break
                else:
                    g.append((x, y, [(o, 0, 0, pid, fl)]))
            return [(x, y, tuple(q)) for x, y, q in g]

        def pixels(q):
            px = {}
            for o, x, y, pid, fl in reversed(q):
                cs = rom.palette(pid)
                for (dx, dy), v in sonic.sprite_px(rom, o).items():
                    px[x + (-dx - 1 if fl else dx), y + dy] = cs[v - 1]
            return px
        allp = [p for sc in scenes for p in sc.pics if not p['dark'] and p['spr']]
        shp = {}
        for p in allp:
            for x, y, q in figures(p):
                if q not in shp:
                    shp[q] = pixels(q)
        if not shp:
            return [], lambda p: []
        cols = sorted({c for px in shp.values() for c in px.values()})
        ci = {c: i for i, c in enumerate(cols)}
        D = np.array([[dist((a,), (b,)) for b in cols] for a in cols])
        shp = {q: Figure(px, ci) for q, px in shp.items()}

        def key(p):
            """a picture's figures in view, their places to one another"""
            g = [(q, y + shp[q].y0, x) for x, y, q in figures(p)
                 if x + shp[q].x0 < 160 and x + shp[q].x0 + 8 * shp[q].w > 0 and y + shp[q].y0 - Y0 < H
                 and y + shp[q].y0 + shp[q].h > Y0]
            if len(g) > 1:                          # (one that shares no line with the others: by itself)
                t = min(y for q, y, x in g)
                return tuple((q, y - t) for q, y, x in g)
            return tuple((q, 0) for q, y, x in g)
        cnt = {}
        for p in allp:
            k = key(p)
            if k:
                cnt[k] = cnt.get(k, 0) + 1
        main = sorted(cnt, key=lambda k: -cnt[k])
        pick, seen = [], set()
        for k in main:                              # (the pictures the search looks at: the most seen, each figure once)
            if any(q not in seen for q, y in k) and len(pick) < 6:
                seen |= {q for q, y in k}
                pick.append(k)
        P = fig_pals([([(shp[q], y) for q, y in k], min(8, 1 + cnt[k] // 60)) for k in pick], D)
        pl = Pals(P, D)
        fits = {k: fit([(shp[q], y) for q, y in k], pl) for k in cnt}
        full = [[(0,)] + [(cols[i],) for i in sorted(q)] for q in P]
        for q in full:
            q += [(0,)] * (4 - len(q))
        print('  objects: %d palettes, %d arrangements, at most %d a line, colour error %d' % (
            len(P), len(fits), max(f[2] for f in fits.values()), max(f[1] for f in fits.values())))
        tcache = {}

        def f(p):
            out = []
            bk = None
            s = p['s']
            if s.get('back') and s['p1']:           # (behind the words: their pixels cut out)
                L, x, y = s['p1']
                bk = L.px[np.ix_((np.arange(152) + y) % L.px.shape[0], (np.arange(160) + x) % L.px.shape[1])] > 0
            only = s['back'] if bk is not None and isinstance(s['back'], set) else None  # (these palettes' sprites alone)
            if p['bspr']:                           # (behind the sprites in the background)
                bk = np.zeros((152, 160), bool) if bk is None else bk
                for o, x, y, pid, fl in p['bspr']:
                    for (dx, dy), v in sonic.sprite_px(rom, o).items():
                        X_, Y_ = x + (-dx - 1 if fl else dx), y + dy
                        if 0 <= X_ < 160 and 0 <= Y_ < 152:
                            bk[Y_, X_] = True
            kk = key(p)
            place = {}
            for x, y, q in figures(p):
                place.setdefault(q, (x, y))
            for n, (q, _) in enumerate(kk):
                F = shp[q]
                x, y = place[q]
                cut = bk if only is None or q[0][3] in only else None
                for k in range(F.w):
                    o, ps = fits[kk][3][n, k]
                    for (yy, h), cb in zip(F.H[k][o], ps):
                        X, Y = x + F.x0 + 8 * k, y + F.y0 + yy
                        if X <= -8 or X >= 160 or Y - Y0 <= -16 or Y - Y0 >= H:
                            continue
                        c2 = {}
                        for r in range(16):
                            for c in range(8):
                                v = F.px.get((F.x0 + 8 * k + c, F.y0 + yy + r))
                                if v is not None and not (cut is not None and 0 <= X + c < 160 and 0 <= Y + r < 152
                                                          and cut[Y + r, X + c]):
                                    c2[c, r] = v
                        t = (frozenset(c2.items()), cb)
                        if t not in tcache:
                            tl, pt = [], {}
                            for z, v in c2.items():
                                i = min(cb, key=lambda i: min(D[ci[v], j] for j in P[i]))
                                pt.setdefault(i, {})[z] = v
                            for i, b in pt.items():
                                tl.append((self.otile({z: (v,) for z, v in b.items()}, full[i]), i))
                            tcache[t] = tl
                        for tl, i in tcache[t]:
                            out.append((Y - Y0 + 16, X + 8, tl, i))
            return out
        return full, f

    def otile(self, b, pal):
        g = np.zeros((16, 8), int)
        for (x, y), c in b.items():
            g[y, x] = 1 + min(range(3), key=lambda j: dist(c, pal[1 + j]))
        return tile16(g)


# ---- the V-Blanks' work
FAR = 1 << 30
ROLLB = 256                                         # the names' tiles: all of VRAM bank 0's background slots
WMAP = 0x9C00


class Store:
    """the data in the high ROM banks: blobs by bank, the same bytes once"""

    def __init__(self, banks, part=()):
        """part: [(bank, bytes taken)] whose ends are free too"""
        self.part = dict(part)
        self.banks = [(b, bytearray(n)) for b, n in part] + [(b, bytearray()) for b in banks]
        self.gaps = []                              # (bank index, offset, room)
        self.at = {}

    def put(self, data, align=16):
        """-> (bank, address $4000-$7FFF)"""
        data = bytes(data)
        if data in self.at and self.at[data][1] % align == 0:
            return self.at[data]
        n = len(data)
        for k, (i, o, room) in enumerate(self.gaps):
            a = -o % align
            if room >= a + n:
                b, buf = self.banks[i]
                buf[o + a:o + a + n] = data
                self.gaps[k] = (i, o + a + n, room - a - n)
                r = b, 0x4000 + o + a
                break
        else:
            for i, (b, buf) in enumerate(self.banks):
                a = -len(buf) % align
                if len(buf) + a + n <= 0x4000:
                    if a >= 16:
                        self.gaps.append((i, len(buf), a))
                    buf += bytes(a) + data
                    r = b, 0x4000 + len(buf) - n
                    break
            else:
                raise SystemExit('movie: no room in the banks for %d bytes' % n)
        self.at[data] = r
        self.gaps = [g for g in self.gaps if g[2] >= 16]
        return r

    def size(self):
        return sum(len(b) for _, b in self.banks) - sum(self.part.values())


class Pool:
    """a kind of tiles' slots (the background's 2 x 256, the objects' 2 x 64 of 8 x 16)"""

    def __init__(self, n, bank):
        self.n, self.bank = n, bank                 # (bank: slots per VRAM bank)
        self.has = [None] * n
        self.at = {}
        self.use = {}                               # tile -> the pictures that show it (sorted)
        self.ptr = {}

    def next(self, t, j):
        """the next picture from j on that shows tile t"""
        u = self.use.get(t)
        if u is None:
            return FAR
        p = self.ptr.get(t, 0)
        while p < len(u) and u[p] < j:
            p += 1
        self.ptr[t] = p
        return u[p] if p < len(u) else FAR

    def free(self, j, due, ok):
        """the slots a tile due at picture `due` may take at V-Blank j"""
        out = []
        for s in range(self.n):
            if ok(s, j, due):
                t = self.has[s]
                if t is None or self.next(t, j) > due:
                    out.append(s)
        return out

    def set(self, s, t):
        o = self.has[s]
        if o is not None:
            del self.at[o]
        if t in self.at:
            self.has[self.at[t]] = None
        self.has[s] = t
        self.at[t] = s


def runs_of(slots, bank):
    """sorted slots -> runs [first, number] (within a VRAM bank)"""
    r = []
    for s in sorted(slots):
        if r and r[-1][0] + r[-1][1] == s and s % bank:
            r[-1][1] += 1
        else:
            r.append([s, 1])
    return r


def choose(free, n, bank):
    """n of the free slots in few runs"""
    r = sorted(runs_of(free, bank), key=lambda t: t[1])
    out = []
    while n and r:
        fit_ = [t for t in r if t[1] >= n]
        t = fit_[0] if fit_ else r[-1]
        r.remove(t)
        k = min(n, t[1])
        out += list(range(t[0], t[0] + k))
        n -= k
    return out


class Names:
    """the credits' names, rolled in the window by their tiles: for each roll (pixels) the tiles to see, each phase of
    8 with its own buffer in WRAM (kept: only what is new gets copied), the odd and the even rolls' tiles in the two
    halves of VRAM bank 0"""

    def __init__(self, strip, code, last):
        g = np.vectorize(lambda v: code[int(v)])(strip).astype(np.uint8)
        H_ = g.shape[0]
        self.tiles, num = [], {}

        def tile(y, x):
            b = g[y:y + 8, x:x + 8] if y + 8 <= H_ else np.zeros((8, 8), np.uint8)
            k = tile16(b)
            if k not in num:
                num[k] = len(self.tiles)
                self.tiles.append(k)
            return num[k]
        blank = tile(H_, 0)
        self.rows = {}                              # a pixel row: the 10 tile numbers in the window's map
        self.copies = {}                            # a roll: [(slot, tile)] new in its phase's buffer
        self.n = {}                                 # a roll: slots in use (from 0)
        for p in range(8):
            slot = {blank: 0}
            free, top = [], 1
            for r in range(p, last + 1, 8):
                rows = {r + Y0 + 8 * i: [tile(r + Y0 + 8 * i, 8 * c) for c in range(10)] for i in range(18)}
                u = {t for q in rows.values() for t in q} | {blank}
                for t in list(slot):
                    if t not in u:
                        free.append(slot.pop(t))
                cp = [(0, blank)] if r == p else []
                for t in sorted(u):
                    if t not in slot:
                        free.sort()
                        if free:
                            slot[t] = free.pop(0)
                        else:
                            slot[t], top = top, top + 1
                        cp.append((slot[t], t))
                assert top <= 128, 'the names: %d tiles at once' % top
                self.copies[r], self.n[r] = cp, max(slot.values()) + 1
                for y, q in rows.items():
                    v = bytes(slot[t] + (0 if p & 1 else 128) for t in q)
                    assert self.rows.get(y, v) == v
                    self.rows[y] = v

    def buf(self, r):
        """the phase's buffer: WRAM bank, address"""
        return 2 + (r & 7) // 2, 0xD000 + (r & 1) * 0x800

    def dst(self, r):
        return 0x9000 if r & 1 else 0x8800


NAMES_AT = (0xCB00, 0xCD40)                         # (the window's map being made, by the roll's parity: mov.s)


def schedule(pics, store, names=None, skip=()):
    """each picture's V-Blank -> records (dicts): runs [(vbk, bank, src, dst, blocks)], oam, bgp, obp, regs ..; what
    does not fit in its V-Blank is reported"""
    N = len(pics)
    bg, ob = Pool(512, 256), Pool(128, 64)
    for j, p in enumerate(pics):
        if p['cells']:
            for t in {t for t, i in p['cells'].values()}:
                bg.use.setdefault(t, []).append(j)
        for t in {o[2] for o in p['obj']}:
            ob.use.setdefault(t, []).append(j)
    firsts = []                                     # (picture, pool, its tiles) in order
    for j, p in enumerate(pics):
        a = [t for t in dict.fromkeys(t for t, i in p['cells'].values())] if p['cells'] else []
        b = list(dict.fromkeys(o[2] for o in p['obj']))
        firsts.append((b, a))
    chg = [j for j, p in enumerate(pics) if 'roll' in p and pics[j - 1].get('roll') != p['roll']]
    rolls = [pics[j]['roll'] for j in chg]          # (the names' rolls, the pictures they come with)
    ri, left = 0, None
    snaps = {}
    rollpic = [bool(chg) and chg[0] - 30 <= j <= chg[-1] + 1 for j in range(N)]
    nextroll = [FAR] * (N + 1)
    for j in range(N - 1, -1, -1):
        nextroll[j] = j if rollpic[j] else nextroll[j + 1]

    def okb(s, j, due):
        """the names' tiles take VRAM bank 0 from 8 pictures before the first of them"""
        if s >= 256 or not chg or nextroll[j] - 8 > due and nextroll[j] != FAR:
            return True
        return nextroll[j] == FAR and s != (0 if rolls[-1] % 2 == 0 else 128)       # (the empty panel's tile)
    oko = lambda s, j, due: True
    vmap = {}                                       # what the map holds: (mx, my) -> (slot, palette)
    smap = np.zeros((2, 32, 32), np.uint8)
    recs, late = [], []
    page = 0xD0
    last = dict(bands=None, oam=None, bgp=None, obp=None, scx=None, scy=None, wx=None)
    ahead = 0
    peak = []
    for j, p in enumerate(pics):
        if nextroll[j] - 8 == j:                    # (the names' from here on: what was there is gone)
            for q in range(256):
                if bg.has[q] is not None:
                    del bg.at[bg.has[q]]
                    bg.has[q] = None
        if j in skip:
            live = {(x // 256, 0x8800 + 16 * (x % 256)) for x, t in enumerate(bg.has) if t and bg.next(t, j) < FAR}
            for x, t in enumerate(ob.has):
                if t and ob.next(t, j) < FAR:
                    live |= {(x // 64, 0x8000 + 32 * (x % 64) + d) for d in (0, 16)}
            snaps[j] = (dict(last), smap.copy(), live)
        rec = dict(runs=[])
        cost = C_REG
        # the palettes
        for k in ('bgp', 'obp'):
            if p[k] != last[k]:
                rec[k] = store.put(p[k])
                last[k] = p[k]
                cost += C_PAL
        if 'bands' in p:                            # (the first rows' palettes again at each picture)
            if 'bgp' not in rec:
                rec['bgp'] = store.put(p['bgp'])
                cost += C_PAL
        if p.get('bands') != last['bands']:
            rec['bands'] = p.get('bands') and store.put(p['bands'])
            last['bands'] = p.get('bands')
            page ^= 2
            rec['page'] = page if 'bands' in p else 0

        def load(pool, tiles, due, ok, room):
            """the tiles' uploads at V-Blank j into `room` M-cycles at most (None: all of them) -> the cycles"""
            unit = 1 if pool is bg else 2
            spent = 0
            tiles = [t for t in tiles if t not in pool.at]
            if not tiles:
                return 0
            fr = pool.free(j, due, ok)
            n = min(len(tiles), len(fr))
            if room is not None:
                n = min(n, max(0, (room - C_RUN) // (C_BLK * unit)))
            while n > 0:
                sl = choose(fr, n, pool.bank)
                rr = runs_of(sl, pool.bank)
                c = len(rr) * C_RUN + n * C_BLK * unit
                if room is None or c <= room:
                    break
                n -= max(1, (c - room) // (C_BLK * unit + 8))
            if n <= 0:
                return 0
            if room is None and n < len(tiles):
                late.append((j, 'no slots', len(tiles) - n))
            i = 0
            for s, k in rr:
                while k:
                    m = min(k, 128 // unit)
                    q = tiles[i:i + m]
                    bk, a = store.put(b''.join(q))
                    if pool is bg:
                        x = s % 256
                        dst = 0x8800 + 16 * x
                    else:
                        dst = 0x8000 + 32 * (s % 64)
                    rec['runs'].append((s // pool.bank, bk, a, dst, m * unit))
                    for z, t in enumerate(q):
                        pool.set(s + z, t)
                    i += m
                    s += m
                    k -= m
            return c
        # this picture's own tiles still missing
        o0, b0 = firsts[j]
        cost += load(ob, o0, j, oko, None)
        cost += load(bg, b0, j, okb, None)
        # the map (with nothing to see: the next picture's, once its tiles are there)
        nx = j
        if not p['cells']:
            cost0 = cost
            while nx < N and not pics[nx]['cells']:
                nx += 1
            if nx < N:
                cost += load(bg, firsts[nx][1], nx, okb, VB - cost - C_OAM)
                cost += load(ob, firsts[nx][0], nx, oko, VB - cost - C_OAM)
            if nx == N or VB - cost < 1400 + C_OAM or any(t not in bg.at for t in firsts[nx][1]):
                nx = None
        if nx is not None:
            p0, p = p, pics[nx]
            dirty = {}
            for (mx, my), (t, i) in p['cells'].items():
                if t not in bg.at:
                    continue
                s = bg.at[t]
                v = (s % 256 ^ 0x80, i | (s >> 8) << 3)
                if vmap.get((mx, my)) != v:
                    d = dirty.setdefault(my, [False, False])
                    o = vmap.get((mx, my), (None, None))
                    d[0] |= o[0] != v[0]
                    d[1] |= o[1] != v[1]
                    vmap[mx, my] = v
                    smap[0, my, mx], smap[1, my, mx] = v
            if dirty:                               # (the cells out of view in those rows: what comes next there)
                for q in pics[nx + 1:nx + 60]:
                    if not q['cells'] or q['scene'] != p['scene']:
                        break
                    if q['cells'] is p['cells']:
                        continue
                    for (mx, my), (t, i) in q['cells'].items():
                        if my in dirty and (mx, my) not in p['cells'] and t in bg.at:
                            s = bg.at[t]
                            v = (s % 256 ^ 0x80, i | (s >> 8) << 3)
                            o = vmap.get((mx, my), (None, None))
                            if o != v:
                                dirty[my][0] |= o[0] != v[0]
                                dirty[my][1] |= o[1] != v[1]
                                vmap[mx, my] = v
                                smap[0, my, mx], smap[1, my, mx] = v
                    break
                for b in (0, 1):
                    rows = sorted(r for r, d in dirty.items() if d[b])
                    g = []
                    for r in rows:
                        if g and r - g[-1][1] <= 3:
                            g[-1][1] = r
                        else:
                            g.append([r, r])
                    for r0, r1 in g:
                        bk, a = store.put(smap[b, r0:r1 + 1].tobytes())
                        rec['runs'].append((b, bk, a, 0x9800 + 32 * r0, 2 * (r1 - r0 + 1)))
                        cost += C_RUN + C_BLK * 2 * (r1 - r0 + 1)
            p = p0
        # the objects
        pg = bytearray()
        for y, x, t, i in p['obj'][:40]:
            if t in ob.at:
                s = ob.at[t]
                pg += bytes((y & 255, x & 255, 2 * (s % 64), i | (s >> 6) << 3))
        pg = bytes(pg.ljust(160, b'\0'))
        if pg != last['oam']:
            rec['oam'] = store.put(pg, 256)
            last['oam'] = pg
            cost += C_OAM
        for k in ('scx', 'scy'):
            if p[k] != last[k]:
                rec[k] = last[k] = p[k]
        wx = p.get('wx', 255)
        if wx != last['wx']:
            rec['wx'] = last['wx'] = wx
        if p['snd']:
            rec['snd'] = p['snd']
        # the names: the roll's map, then the next roll's tiles
        if chg:
            if j == chg[0] - 32:                    # (the window's palettes, once)
                bk, a = store.put(b'\x07' * 576)
                rec['runs'].append((1, bk, a, WMAP, 36))
                cost += C_RUN + 36 * C_BLK
            if ri < len(chg) and j == chg[ri]:
                assert left is not None and left[1] == 0, 'the names: roll %d late' % rolls[ri]
                rec['runs'].append((0, -1, NAMES_AT[rolls[ri] & 1], WMAP, 36))
                cost += C_RUN + 36 * C_BLK
                ri += 1
                left = None
            if ri < len(chg) and j >= chg[0] - 8 and j < chg[ri]:
                r = rolls[ri]
                if left is None:
                    left = [0, names.n[r]]
                    rec['first'] = r
                if left[1]:
                    k = min(left[1], (VB - cost - C_RUN) // C_BLK, 64 if j < chg[0] else 128)
                    if k > 0:
                        b, a = names.buf(r)
                        rec['runs'].append((0, -b, a + 16 * left[0], names.dst(r) + 16 * left[0], k))
                        cost += C_RUN + k * C_BLK
                        left = [left[0] + k, left[1] - k]
        rec['must'] = cost
        if cost > VB:
            late.append((j, p['scene'], cost))
        # the tiles of the pictures to come
        else:
            for q in range(j + 1, min(N, j + 400)):
                room = VB - cost
                if room < C_RUN + 2 * C_BLK or len(rec['runs']) > 22:
                    break
                a, b = firsts[q]
                a = [t for t in a if t not in ob.at]
                b = [t for t in b if t not in bg.at]
                if a:
                    c = load(ob, a, q, oko, room)
                    cost += c
                    if not c:
                        pass
                if b:
                    c = load(bg, b, q, okb, VB - cost)
                    cost += c
                    if not c and VB - cost > 400:
                        break
        rec['cost'] = cost
        recs.append(rec)
    return recs, late, snaps, (chg, rolls)


def names_pal(c):
    """the names' palette in the credits: code -> number, the 4 colours (the same in every palette state)"""
    st = c['states'][c['steps'][c['marks']['roll']]['st']]
    n = len(c['states'])
    code, cols = {0: 0}, [(0,) * n]
    for v in np.unique(c['strip']):
        if v:
            q = (st[int(v) // 4][int(v) % 4 - 1],) * n
            if q not in cols:
                cols.append(q)
            code[int(v)] = cols.index(q)
    assert len(cols) <= 4
    return code, cols + [cols[0]] * (4 - len(cols))


def endings(rom):
    """the bad ending; the good one as if it were the same up to the pose; its own start"""
    c = [ending.credits(rom, k) for k in (0, 1)]
    S, k = c[0]['steps'], c[0]['marks']

    def part(n, a, b, name):
        return dict(c[n], steps=c[n]['steps'][a:b], name=name)
    m = Movie(rom)
    m.dark(6, True, [(0, 0x1F), 0x42])
    for p, n in zip(ending.pictures(rom, False), (2, 2, 1)):
        m.add(Scene(rom, p))
        m.dark(n, False)                            # (the original loads the next one)
    for p in ending.falling(rom):
        m.add(Scene(rom, p))
    m.dark(30, False)
    roll = Scene(rom, part(0, 0, k['cong'] - 1, 'roll'))
    cur, at = 0, -9                                 # (a pixel at a time, two pictures apart at the least: Names' halves)
    for j, p in enumerate(roll.pics):
        if 'roll' in p:
            if p['roll'] > cur and j - at >= 2:
                cur, at = cur + 1, j
            p['roll'] = cur
    cong = Scene(rom, part(0, k['cong'] - 1, k['pose'], 'cong'), midbg=False)
    ob = m.objects([roll, cong])
    m.add(roll, ob=ob, npal=7, last=names_pal(c[0])[1])
    m.add(cong, ob=ob, base=m.pals, more=8 - len(m.pals))
    g = Movie(rom)
    g.pics, g.scenes = list(m.pics), list(m.scenes)
    for n, q in enumerate((m, g)):
        q.add(Scene(rom, part(n, k['pose'], len(c[n]['steps']), 'pose'), bgspr=(0x29F,), under=True), bands=True)
    gm = ending.get_more(rom)
    gm['steps'][0]['snd'] = [(0, 1)]                # (GetMore: sound group 1)
    m.add(Scene(rom, gm))
    m.dark(4, False)
    g.dark(4, False, [(0, 1)])
    i = Movie(rom)
    i.dark(2, True, [(0, 0x20), 0x43])
    for p, n in zip(ending.pictures(rom, True), (1, 1, 0)):
        i.add(Scene(rom, p))
        if n:
            i.dark(n, False)
    d = Movie(rom)                                  # (the docking scene, before Chaotic Space)
    d.dark(10, False)
    d.add(Scene(rom, ending.docking(rom)), bands=True)
    d.dark(1, False)
    return m, g, i, d


# ---- the records the player reads (src/mov.s)
def run8(r):
    v, bk, src, dst, n = r
    if bk < 0:                                      # (from WRAM: bank 1 the fixed part)
        a, b = -bk, 0x80
    else:
        a, b = bk & 255, bk >> 8
    return bytes((a, b | v << 1, src >> 8, src & 0xF0, dst >> 8 & 0x1F, dst & 0xF0, n - 1))


def vpart(rec):
    """the V-Blank's part of a record"""
    f, out = 0, b''
    for i, k in enumerate(('oam', 'bgp', 'obp')):
        if k in rec:
            b, a = rec[k]
            f |= 1 << i
            out += bytes((b & 255, b >> 8)) + (bytes((a >> 8,)) if k == 'oam' else bytes((a & 255, a >> 8)))
    for i, k in enumerate(('scx', 'scy', 'wx')):
        if k in rec:
            f |= 8 << i
            out += bytes((rec[k],))
    if 'page' in rec:
        f |= 0x40
        out += bytes((rec['page'],))
    if rec['runs']:
        f |= 0x80
        out += bytes((len(rec['runs']),)) + b''.join(run8(r) for r in rec['runs'])
    return bytes((f,)) + out


def vram_at(recs, b, live):
    """what the runs of the records before b have left in VRAM where a later picture needs it (the names' and the maps
    left out) -> runs"""
    has = {}
    for r in recs[:b]:
        for v, bk, src, dst, n in r['runs']:
            if bk < 0 or dst >= 0x9800:
                continue
            for i in range(n):
                has[v, dst + 16 * i] = (bk, src + 16 * i)
    out = []
    for (v, dst), (bk, src) in sorted(has.items()):
        if (v, dst) not in live:
            continue
        o = out[-1] if out else None
        if o and o[0] == v and o[1] == bk and o[3] + 16 * o[4] == dst and o[2] + 16 * o[4] == src and o[4] < 128:
            o[4] += 1
        else:
            out.append([v, bk, src, dst, 1])
    return [tuple(o) for o in out]


def bridge(recs, snap, b, store):
    """records that leave VRAM, the maps, palettes and objects as they are before picture b (from anywhere else)"""
    last, smap, live = snap
    first = dict(runs=[], scx=last['scx'], scy=last['scy'], wx=255, page=0, bands=None)
    out = [first, dict(runs=[])]
    for v in (0, 1):
        bk, at = store.put(smap[v].tobytes())
        out[v]['runs'].append((v, bk, at, 0x9800, 64))
    cost = VB
    for q in vram_at(recs, b, live):
        q = list(q)
        while q[4]:
            n = min(q[4], (VB - cost - C_RUN) // C_BLK)
            if n < min(q[4], 8) or len(out[-1]['runs']) > 22:
                out.append(dict(runs=[]))
                cost = C_REG
                continue
            out[-1]['runs'].append((q[0], q[1], q[2], q[3], n))
            cost += C_RUN + n * C_BLK
            q[2], q[3], q[4] = q[2] + 16 * n, q[3] + 16 * n, q[4] - n
    for k in ('bgp', 'obp', 'oam'):                 # (as the picture before leaves them)
        out.append(dict(runs=[]))
        if last[k] is not None:
            out[-1][k] = store.at[last[k]]
    out[-1]['wx'] = last['wx']
    return out


class Reel:
    """a movie's records: r (its V-Blanks), main (what comes before each), snaps"""

    def __init__(self, m, store, names=None, snaps=()):
        self.pics = m.pics
        self.r, late, self.snaps, (chg, rolls) = schedule(m.pics, store, names, set(snaps))
        for q in late:
            print('  late:', q)
        self.main = main = [dict() for _ in self.r]
        for j, r in enumerate(self.r):
            if 'snd' in r:
                main[j]['snd'] = r['snd']
        if chg:
            fst = {r['first']: j for j, r in enumerate(self.r) if 'first' in r}
            for i, r in enumerate(rolls):           # each roll's new tiles, copied before its first DMA
                lo = fst[r - 8] + 8 if r - 8 in fst else chg[0] - 60
                hi = fst[r]
                if r - 8 in fst:
                    lo = max(lo, chg[rolls.index(r - 8)] + 1)
                cp = list(names.copies[r])
                j = hi
                while cp:                           # (as late as there is room for: 16 at most a picture)
                    if 'copy' not in main[j]:
                        main[j]['copy'] = (r, cp[:16])
                        cp = cp[16:]
                    j -= 1
                    assert j >= lo or not cp, 'the names: roll %d, its tiles too late' % r
                main[chg[i - 1] if i else chg[0] - 40]['map'] = r


def stream(order, store, names):
    """[(key, V-Blank's part, what comes before)] -> the store's banks after the data; the addresses by key"""
    bank0 = max(i for i, (b, buf) in enumerate(store.banks) if buf) + 1

    def build(addr):
        banks, where = [bytearray()], {}
        for key, r, mp in order:
            f, o = 0, b''
            if 'snd' in mp:
                f |= 1
                n = [(0xFF00 | q[1]) if isinstance(q, tuple) else q for q in mp['snd']]
                o += bytes((len(n),)) + b''.join(q.to_bytes(2, 'little') for q in n)
            if 'copy' in mp:
                rr, cp = mp['copy']
                f |= 2
                b, a = names.buf(rr)
                o += bytes((len(cp), b, a >> 8)) + b''.join(bytes((q, t & 255, t >> 8)) for q, t in cp)
            if 'map' in mp:
                f |= 4
                rr = mp['map']
                o += (rr + Y0).to_bytes(2, 'little') + bytes((NAMES_AT[rr & 1] & 255, NAMES_AT[rr & 1] >> 8))
            if 'skip' in mp:                        # (0 no more; to where in the bad ending, in the good one)
                f |= 8
                c, k = mp['skip']
                o += bytes((c,)) + b''.join(bytes((b, a & 255, a >> 8)) for b, a in (addr.get(q, (0, 0)) for q in k))
            if 'jump' in mp:                        # (the second: in the good ending only)
                f |= 16
                k, good = mp['jump']
                b, a = addr.get(k, (0, 0))
                o += bytes((good, b, a & 255, a >> 8))
            if r.get('bands'):
                f |= 64
                b, a = r['bands']
                o += bytes((b & 255, a & 255, a >> 8, r['page']))
            if 'end' in mp:
                f |= 32
            d = bytes((f,)) + o + vpart(r)
            assert len(d) < 255, 'movie: a record of %d bytes' % len(d)
            if len(banks[-1]) + len(d) + 2 > 0x4000:
                banks[-1].append(0)                 # (0: on in the next bank)
                banks.append(bytearray())
                assert store.banks[bank0 + len(banks) - 1][0] == store.banks[bank0 + len(banks) - 2][0] + 1
            where[key] = (store.banks[bank0 + len(banks) - 1][0] & 255, 0x4000 + len(banks[-1]))
            banks[-1] += bytes((len(d),)) + d
        return banks, where
    _, addr = build({})
    banks, a2 = build(addr)
    assert a2 == addr
    for i, b in enumerate(banks):
        store.banks[bank0 + i][1][:] = b
    print('  records: %d in %d banks (from %d); the most runs %d' % (
        len(order), len(banks), store.banks[bank0][0], max(len(r['runs']) for _, r, _ in order)))
    return addr


def names_data(names, store):
    """the names' rows (16 bytes each from a bank's start) and tiles -> their first banks (low bytes)"""
    r = []
    for data in (b''.join(names.rows.get(y, bytes(10)).ljust(16, b'\0') for y in range(max(names.rows) + 1)), b''.join(names.tiles)):
        i = next(i for i, (b, buf) in enumerate(store.banks) if not buf and b > 336)       # (after the single banks)
        r.append(store.banks[i][0] & 255)
        for o in range(0, len(data), 0x4000):
            assert store.banks[i][0] & 255 == r[-1] + o // 0x4000 and not store.banks[i][1]
            store.banks[i][1][:] = data[o:o + 0x4000]
            i += 1
    return r


def build(rom, banks, part=()):
    """the movies (part: banks with room at their end, Store) -> {bank: data}, the names for the assembler. The good ending: its three pictures, then the bad one's
    records from the credits on (the same but the pose), its own again from shortly before the pose"""
    store = Store(banks, part)
    m, g, gi, dk = endings(rom)
    c = ending.credits(rom, 0)
    names = Names(c['strip'], names_pal(c)[0], max(s['roll'] for s in c['steps'] if 'roll' in s))
    rb, tb = names_data(names, store)
    at = {n: a for n, a, b in m.scenes}
    roll, cong, get = at['roll'], at['cong'], at['getmore']
    join = roll - 60                                # (the black before the credits)
    bad = Reel(m, store, names, (join, cong, get + 238))
    good = Reel(g, store, names, (cong,))
    intro = Reel(gi, store)
    dock = Reel(dk, store)
    dock.main[-1]['end'] = 1
    fork = next(j for j in range(len(m.pics)) if bad.r[j] != good.r[j] or bad.main[j] != good.main[j])
    assert roll + 400 < fork <= at['pose'], 'movie: the good ending leaves the bad one at %d' % fork
    br = {}
    own = 'cg' if fork <= cong else 'cb'
    for n, (r, b) in dict(cb=(bad, cong), cg=(good, cong), g=(bad, get + 238), r=(bad, join)).items():
        br[n] = bridge(r.r, r.snaps[b], b, store)
    to = dict(cb=('b', cong), cg=('g', cong), g=('b', get + 238), r=('b', join))
    bad.main[roll + 400]['skip'] = 1, [('cb', 0), (own, 0)]
    for r in (bad, good):
        r.main[cong]['skip'] = 0, [None, None]
    bad.main[get + 120]['skip'] = 2, [('g', 0), ('g', 0)]
    bad.main[get + 238]['skip'] = 0, [None, None]
    for r in (bad, good):
        r.main[-1]['end'] = 1
    bad.main[fork - 1]['jump'] = ('g', fork), 1
    print('  bridges:', {k: len(v) for k, v in br.items()})
    order = [(('b', j), q, h) for j, (q, h) in enumerate(zip(bad.r, bad.main))]
    order += [(('g', j), q, h) for j, (q, h) in enumerate(zip(good.r, good.main)) if j >= fork]
    order += [((k, j), q, h) for k, l in (('i', intro), ('d', dock)) for j, (q, h) in enumerate(zip(l.r, l.main))]
    for k in ('r', 'g') + (('cb', 'cg') if own == 'cg' else ('cb',)):
        for i, q in enumerate(br[k]):
            order.append(((k, i), q, dict(jump=(to[k], 0)) if i == len(br[k]) - 1 else {}))
    addr = stream(order, store, names)
    print('movies: %d KB in %d banks, the last %d; the good ending leaves the bad one %d pictures before the pose' % (
        store.size() // 1024, sum(1 for b_, q in store.banks if q), max(b_ for b_, q in store.banks if q), at['pose'] - fork))
    t = b''.join(bytes((b, a & 255, a >> 8)) for b, a in (addr['b', 0], addr['i', 0], addr['d', 0]))
    return {b_: (store.part.get(b_, 0), bytes(q[store.part.get(b_, 0):])) for b_, q in store.banks if len(q) > store.part.get(b_, 0)}, dict(MV_LISTB=t, MV_ROWB=rb, MV_TILB=tb)
