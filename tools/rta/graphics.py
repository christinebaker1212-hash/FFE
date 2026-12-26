"""Redraws the Japanese lettering of the screen layouts in English (called by build.py).
Resource table 0x0fb40c: 383 x (pointer, u16 first tile / palette, u8 1 = sprite tiles, u8 1 = LZ77).
  tiles: u32 size + data (or LZ77 block)   palette: u32 size + colours   layout: u8 w, u8 h, u16 0, w*h map cells
Labels come from script/rta/gfx/maps.txt.  A label clears its rectangle to the screen's own background and draws the English; the new
tiles take the place of tiles that only the replaced lettering used."""
import os, re, struct
from collections import Counter
from extract_games import lz77
from font_en import N, C
from font_small import S
TABLE = 0xfb40c; COUNT = 383
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../script/rta/gfx/')
TILES = [0, 2, 4, 5, 6, 7, 8, 10, 11, 12, 14, 15, 70, 71, 127, 130, 137, 143, 150, 163, 169, 181, 188, 204, 206, 219, 227, 235, 237, 257, 258, 288, 291, 296, 306, 311, 339, 340, 341, 350, 354, 357, 360, 364, 368, 369, 379]
PALS = [1, 3, 72, 128, 131, 138, 151, 164, 182, 207, 220, 228, 236, 238, 241, 259, 325, 342, 351, 358, 361, 365, 370, 380]
RAW = {368: 0x1d80, 369: 0x1800, 370: 32}
class Res:
    def __init__(s, R): s.R = R; s.t = {}
    def ent(s, i):                                    # 368-370 have no size in front; 383 stands for a layout that is not in the table
        if i == 383: return 0x5cfdbc, 0, 0, 0
        if i in RAW: p, b, o, z = struct.unpack_from('<IHBB', s.R, TABLE + 8 * i); return p - 0x08000000, 0 if i == 370 else b, o, z
        p, b, o, z = struct.unpack_from('<IHBB', s.R, TABLE + 8 * i); return p - 0x08000000, b, o, z
    def tiles(s, i):
        if i not in s.t:
            p, b, o, z = s.ent(i)
            if i in RAW: s.t[i] = bytearray(s.R[p:p + RAW[i]]), b, z; return s.t[i]
            s.t[i] = (bytearray(lz77(s.R, p)[0] if z else s.R[p + 4:p + 4 + struct.unpack_from('<I', s.R, p)[0]]), b, z)
        return s.t[i]
    def pal(s, i):
        p, b, o, z = s.ent(i)
        if i in RAW: return struct.unpack_from('<16H', s.R, p), b
        n = struct.unpack_from('<I', s.R, p)[0] // 2; return struct.unpack_from('<%dH' % n, s.R, p + 4), b
    def map(s, i): p = s.ent(i)[0]; w, h = s.R[p], s.R[p + 1]; return w, h, list(struct.unpack_from('<%dH' % (w * h), s.R, p + 4))
def sets(m):
    """tile sets and palettes a layout is shown with"""
    r = lambda *a: any(x <= m <= y for x, y in a)
    if r((73, 96)): return [0, 71 if m == 96 else 70], [1, 72]
    if m == 129: return [0, 127], [1, 128]
    if r((371, 375)): return [368], [370]              # titles of the startup guide
    if m in (376, 377, 383): return [369], [370]
    if m in (381, 382): return [0, 379], [1, 380]
    if m in (366, 367): return [0, 364], [1, 365]
    if m == 239: return [0, 130, 235], [1, 131, 236]
    if m == 136: return [0, 130, 137], [1, 131, 138]
    if m in (250, 253): return [0, 237], [1, 131, 238]
    if m in (289, 290, 324): return [0, 288], [1, 131, 325]
    if r((244, 256)): return [0, 130, 235], [1, 131, 236, 241]
    if r((261, 287)): return [0, 258], [1, 131, 259]    # windows: their layer has no other set
    if m == 260: return [0, 130, 258, 257], [1, 131, 259]
    if r((292, 295), (301, 305), (319, 319), (322, 323), (303, 303)): return [0, 130, 291], [1, 131, 325]
    if r((297, 300), (307, 310)): return [0, 130, 296], [1, 131, 325]
    if r((312, 321)): return [0, 130, 306, 311], [1, 131, 325]
    if r((343, 347)): return [0, 130, 339], [1, 131, 342]
    if m in (132, 133, 134, 135): return [0, 130], [1, 131]
    t = max(i for i in TILES if i < m); p = min(i for i in PALS if i > t); return [0, 130, t], [1, 131, p]
SAME = [(306, 311)]                                   # two versions of one set: labels must be good in both
BOXSETS = (137, 150, 163, 181, 206, 235); BOXTILES = (0x2e0, *range(0x2e2, 0x2e8))      # window 136 opens on six screens
def rgb(v): return (v & 31, v >> 5 & 31, v >> 10 & 31)
def lay(s, f):
    """[(x, y, colour 0/1)] of the letters, width"""
    out = []; x = 0; c = 0
    for ch in s:
        if ch in '{}': c = ch == '{'; continue
        top, rows = f[ch]
        for j, r in enumerate(rows):
            for i, k in enumerate(r):
                if k == '#': out.append((x + i, top + j, c))
        x += len(rows[0]) + (ch != ' ')
    return out, x - 1
def labels(name='maps.txt'):
    for n, l in enumerate(open(ROOT + name), 1):
        l = l.rstrip('\n')
        if not l or l[0] == '#': continue
        ms, x, y, w, h, st, t = l.split(' ', 6)
        for m in ms.split(','): yield int(m), int(x), int(y), int(w), int(h), st, t, n
def apply(R, JP, at, end, lzcomp, err):
    Q = Res(JP); JQ = Res(JP); L = {}
    for l in labels(): L.setdefault(l[0], []).append(l)
    maps = [m for m in range(COUNT + 1) if m > 72 and m not in TILES and m not in PALS and (lambda p: JP[p + 2] == 0 == JP[p + 3] and 0 < JP[p] <= 32 and 0 < JP[p + 1] <= 32)(Q.ent(m)[0])]
    def where(m, e):
        for t in reversed(sets(m)[0]):
            d, b, z = Q.tiles(t)
            if b <= e < b + len(d) // 32: return t, e - b
        return None, e
    use = {}; seen = {}
    for m in maps:
        w, h, c = Q.map(m)
        for i, e in enumerate(c):
            r = any(l[1] <= i % w < l[1] + l[3] and l[2] <= i // w < l[2] + l[4] for l in L.get(m, ()))
            t = where(m, e & 0x3ff); u = use.setdefault(t, [0, 0]); u[r] += 1
    for u in BOXSETS:                                 # tiles of the "Load Sample" title: the same numbers in all its sets
        for n in BOXTILES: use[u, n - Q.tiles(u)[1]] = [1, 0]
    free = {}                                         # set -> tiles used by the replaced lettering only
    for (t, i), (keep, gone) in use.items():
        if gone and not keep and t not in (None, 0): free.setdefault(t, []).append(i)
    for a, b in SAME:
        f = sorted(set(free.get(a, [])) | set(free.get(b, []))); f = [i for i in f if not use.get((a, i), [0])[0] and not use.get((b, i), [0])[0]]; free[a] = free[b] = f
    for t, rs in SPARE.items():
        for a, b in rs: free.setdefault(t, []).extend(i - Q.tiles(t)[1] for i in range(a, b + 1))
    free[306] = free[311]
    own = {(w[0], i - Q.tiles(w[0])[1]) for w in WORDS for i in w[3]} | {(t, i) for t, i, *_ in FIXED for i in (i, i + 1)}
    for t in free: free[t] = sorted({i for i in free[t] if (t, i) not in own}, reverse=True)
    for t, i, ink, bg, text in FIXED:                 # two tiles the code places by number
        A, n = lay(text, S); assert n <= 16, (text, n); A = {(x, y) for x, y, _ in A}
        for k in (0, 1):
            px = [ink if (k * 8 + x, y) in A else bg for y in range(8) for x in range(8)]; Q.tiles(t)[0][(i + k) * 32:(i + k) * 32 + 32] = bytes(px[j] | px[j + 1] << 4 for j in range(0, 64, 2))
    grown = {}; used = {(t, i + k) for t, i, *_ in FIXED for k in (0, 1)}
    def tile(e, m):
        t, i = where(m, e & 0x3ff); d = Q.tiles(t)[0] if t is not None else bytes(32) * (i + 1); q = d[i * 32:i * 32 + 32]
        p = [q[y * 4 + x // 2] >> 4 * (x & 1) & 15 for y in range(8) for x in range(8)]
        if e & 0x400: p = [p[y * 8 + 7 - x] for y in range(8) for x in range(8)]
        if e & 0x800: p = [p[(7 - y) * 8 + x] for y in range(8) for x in range(8)]
        return p
    plan = []                                         # work from a snapshot: tiles are overwritten while labels are drawn
    for m, ls in L.items():
        w, h, c = Q.map(m); P = {}
        for q in sets(m)[1]:
            v, b = Q.pal(q)
            for k, x in enumerate(v): P[b * 16 + k] = rgb(x)
        col = lambda e, v: P.get((e >> 12) * 16 + v) if v else None
        clean = lambda mm: (lambda w, h, c: [e for i, e in enumerate(c) if not any(l[1] <= i % w < l[1] + l[3] and l[2] <= i // w < l[2] + l[4] for l in L.get(mm, ()))])(*Q.map(mm))
        blank = [e for e, n in Counter(clean(m)).most_common() if n >= 2]; common = Counter()
        for mm in maps:
            if sets(mm)[0][-1] == sets(m)[0][-1] or m in (132, 133, 134, 135): common.update(clean(mm))
        blank += [e for e, n in common.most_common(120) if e not in blank and n >= 8]
        blank = [e for e in blank if where(m, e & 0x3ff)[0] is not None and (len(set(tile(e, m))) <= 5 or e & 0x3ff == 0)]; assert blank, m
        if m == 77: blank = [e for e in blank if e not in Q.map(80)[2]]     # crowns
        pix = lambda e: [col(e, v) for v in tile(e, m)]
        bpix = {e: pix(e) for e in blank}
        for _, x0, y0, lw, lh, st, text, ln in ls:
            cells = [(x, y) for y in range(y0, y0 + lh) for x in range(x0, x0 + lw) if x < w and y < h]; bg = {}; hist = Counter(); old = {}; bank = Counter()
            seen_ = Counter(); weak = []
            for x, y in cells:
                e = c[y * w + x]; o = old[x, y] = pix(e); cand = bpix
                if '=' in st: bg[x, y] = o; bank[e >> 12] += 1; hist.update(o); continue
                rest = lambda js: {k for k, n in Counter(c[j] for j in js if not any(l[1] <= j % w < l[1] + l[3] and l[2] <= j // w < l[2] + l[4] for l in ls)).items() if n >= 2}
                near_ = rest(range(y * w, y * w + w))
                if '~' in st: cand = {k: pix(k) for k in near_}
                else: near_ |= rest(range(x, w * h, w)); cand = {k: v for k, v in bpix.items() if k in near_ or not any(line(q, m) for q in v)}
                def score(b):                          # frame lines count only where the old picture really has them
                    n = [p == q for p, q in zip(cand[b], o) if line(p, m)]
                    return sum(p == q for p, q in zip(cand[b], o)) - (0 if not n or '~' in st else 5 if sum(n) >= .97 * len(n) else 64)
                b = max(cand, key=score); n = score(b)
                if n < 8 and '~' not in st: weak.append((x, y, n, {k: score(k) for k in cand}, cand))
                else: seen_[b, y] += n
                bg[x, y] = cand[b]
                for j in range(64):
                    if o[j] != cand[b][j]: hist[o[j]] += 1; bank[e >> 12] += 1
            for x, y, n, sc, cand in weak:             # letters cover nearly the whole cell: go by the rest of the row
                k = [b for (b, yy), _ in seen_.most_common() if yy == y and sc.get(b, -99) >= n - 2]
                if k: bg[x, y] = cand[k[0]]
            plan.append((m, ln, x0, y0, lw, lh, st, text, cells, bg, hist, old, P, c, w, h, bank.most_common(1)[0][0] if bank else 14))
    newmap = {}; made = {}; short = Counter()
    w, h, c = Q.map(136); assert [e & 0x3ff for e in c[w + 1:w + 9]] == [0x2e0, 0x2c5, 0x2e2, 0x2e3, 0x2e5, 0x2e4, 0x2e6, 0x2e7]
    A, n = lay('Load Sample', S); assert n <= 56; A = {(x, y) for x, y, _ in A}
    for k, t in enumerate(BOXTILES):
        px = [12 if (k * 8 + x, y) in A else 10 for y in range(8) for x in range(8)]; q = bytes(px[i] | px[i + 1] << 4 for i in range(0, 64, 2))
        for u in BOXSETS: i = (t - Q.tiles(u)[1]) * 32; Q.tiles(u)[0][i:i + 32] = q; used.add((u, i // 32))
        c[w + 1 + k] = 0xe000 | t
    c[w + 8] = c[w + 9]; newmap[136] = (w, h, c)
    # "?: By Event" on the patterned number window: layout 135 and the table of the same words share their tiles
    w, h, c = Q.map(135); assert [e & 0x3ff for e in c[5 * w + 3:5 * w + 11]] == [*range(0x2cc, 0x2d4)]
    A, n = lay('By Event', S); assert n <= 40; A = {(x, y) for x, y, _ in A}; d, b, z = Q.tiles(130); g = tile(0xe241, 135)
    for k in range(8):
        px = [12 if (k * 8 + x, y) in A else g[y * 8 + x] for y in range(8) for x in range(8)]; t = 0x2cc + k if k < 5 else 0x241
        if k < 5: i = t - b; d[i * 32:i * 32 + 32] = bytes(px[j] | px[j + 1] << 4 for j in range(0, 64, 2)); used.add((130, i))
        c[5 * w + 3 + k] = 0xe000 | t; struct.pack_into('<H', R, 0x11b816 + 2 * k, t)
    newmap[135] = (w, h, c)
    for m, ln, x0, y0, lw, lh, st, text, cells, bg, hist, old, P, c, w, h, bank in plan:
        c = newmap.setdefault(m, (w, h, list(c)))[2]
        inv = {}
        for k in range(15, 0, -1):
            if bank * 16 + k in P: inv[P[bank * 16 + k]] = k
        near = lambda q: 0 if q is None else inv[q] if q in inv else min(inv.items(), key=lambda t: sum((a - b) ** 2 for a, b in zip(t[0], q)))[1]
        pick = lambda *o: near(max(o, key=lambda q: (hist[q], -o.index(q))))
        W, H = lw * 8, lh * 8; img = [[near(bg[x0 + x // 8, y0 + y // 8][y % 8 * 8 + x % 8]) if (x0 + x // 8, y0 + y // 8) in bg else 0 for x in range(W)] for y in range(H)]
        k = st[0]; dx = int((re.findall(r'\+(\d+)', st) or [0])[0]); o = k in 'TS'
        pts = None
        for f in {'s': (S,), 'S': (S,), 't': (N, C), 'T': (N, C), 'B': (bold(N), bold(C)), 'M': (bold(N), bold(C), N), 'D': (LOGO(),), 'G': (LOGO(),)}[k][-('n' in st):]:
            q, n = lay(text, f) if k not in 'DG' else ([(x, y, 0) for x, y in f[text]], max(x for x, y in f[text]) + 1)
            if n + 2 * (k not in 'st') <= W - dx or pts is None: pts, n0 = q, n
            if n + 2 * (k not in 'st') <= W - dx: break
        if n0 + 2 * (k not in 'st') > W - dx: err.append(('layout %d' % m, text, n0 + 2 * (k not in 'st'), W - dx))
        X = dx + (k not in 'st'); X = (W - n0) // 2 if 'c' in st else W - n0 - (k not in 'st') if 'r' in st else X
        Y = (H - (8 if k in 'sS' else 12 if k not in 'DG' else 20)) // 2 if H > 8 else 0
        Y -= int((re.findall(r'\^(\d+)', st) or [0])[0])
        if k == 'D': Y = 1
        if k == 'G': Y = 2
        A = {}
        for x, y, z in pts: A[X + x, Y + y] = z
        def put(x, y, v):
            if 0 <= x < W and 0 <= y < H: img[y][x] = v
        ring = lambda n=1: {(x + i, y + j) for x, y in A for i in range(-n, n + 1) for j in range(-n, n + 1)}
        blue = m <= 96
        if '=' in st:
            f = Counter(v for x, y in cells for v in old[x, y]).most_common(1)[0][0]
            for y in range(1, 14):
                for x in range(3, W - 5): put(x, y, near(f))
        if k in 'st':
            a, b = (near((31, 31, 29)), near((28, 15, 20))) if blue else (near((11, 15, 11)), near((19, 13, 4)))
            if m == 129: a = near(hist.most_common(1)[0][0])
            if m == 305 and '=' in st: a, b = 12, 14         # the white and red of the Japanese label; this page changes its colours
            for (x, y), z in A.items(): put(x, y, b if z else a)
        elif k in 'TSM':
            if blue: a, b, r, r2 = near((30, 26, 18)), near((31, 31, 29)), near((18, 14, 8)), near((13, 14, 29))
            elif m in (381, 382): a, b, r = pick((15, 27, 31), (29, 26, 21)), near((31, 14, 14)), near((9, 13, 9)); r2 = r
            elif m == 129: t = [q for q, n in hist.most_common(8)]['=' in st:]; dark = min(t[:3], key=sum); r = r2 = near(dark); a = b = near(max((q for q in t if q != dark), key=lambda q: hist[q] * (q[0] - q[2] > 5)))
            else: a, r = pick((31, 26, 14), (18, 27, 31)), pick((19, 13, 4), (17, 16, 11), (21, 17, 11)); b, r2 = a, r
            for z in (0, 1):
                for (x, y), q in A.items():
                    if q == z:
                        for i in (0, 1) if text == 'Left' else (-1, 0, 1):
                            for j in (0, 1) if text == 'Left' else (-1, 0, 1): put(x + i, y + j, r2 if z else r)
            for (x, y), z in A.items(): put(x, y, b if z else a)
        elif k == 'G':
            for x, y in ring(2): put(x, y, near((21, 15, 6)))
            for x, y in ring(): put(x, y, near((31, 26, 14)))
            for x, y in A: j = y - Y; put(x, y, near(((18, 26, 31), (16, 24, 28), (14, 21, 25), (13, 18, 22), (11, 16, 19))[min(4, max(0, j - 1) // 3)]))
        elif k == 'B' and m < 381:
            for x, y in ring(): put(x, y, near((31, 30, 22)))
            for x, y in A: put(x + 1, y + 1, near((22, 21, 17))); 
            for x, y in A:
                if (x + 1, y) not in A: put(x + 1, y, near((19, 17, 13)))
                if (x, y + 1) not in A: put(x, y + 1, near((21, 17, 11)))
            for x, y in A: put(x, y, near((11, 9, 4)))
        else:
            if k == 'B': rim, shade = [(9, 13, 9)], (19, 23, 16)
            else: rim = [q for q, n in hist.most_common() if q and q[0] - q[2] > 20][:1] + [q for q, n in hist.most_common() if q and max(q) - min(q) < 6 and sum(q) < 45][:1]; shade = None
            skip = set(rim) | {shade, None}; rows = []
            for y in range(H):
                t = Counter(q for x, yy in cells if yy == y0 + y // 8 for q, z in zip(old[x, yy][y % 8 * 8:][:8], bg[x, yy][y % 8 * 8:][:8]) if q != z and q not in skip and (k == 'B' or q[2] >= q[0] + 3))
                rows.append(t.most_common(1)[0][0] if t else None)
            for y in range(1, H): rows[y] = rows[y] or rows[y - 1]
            for y in range(H - 2, -1, -1): rows[y] = rows[y] or rows[y + 1]
            if shade:
                for x, y in ring(): put(x + 1, y + 1, near(shade))
            for n in range(len(rim), 0, -1):
                for x, y in ring(n): put(x, y, near(rim[n - 1]))
            for x, y in A: put(x, y, near(rows[min(max(y, 0), H - 1)]))
        for x, y in cells:
            i, j = (x - x0) * 8, (y - y0) * 8; q = [img[j + b][i + a] for b in range(8) for a in range(8)]
            d = bytes(q[t] | q[t + 1] << 4 for t in range(0, 64, 2)); e = c[y * w + x]
            t = where(m, e & 0x3ff)[0]; ss = sets(m)[0]; own = [u for u in ss if u not in (0, 306)]
            t = 130 if st + text in ('SLeft', 's: Change') and y in (0, 19) and m not in (129, 250, 289, 290, 324, 343, 344, 345) else own[-1]
            if (t, d) not in made:
                hit = None
                for u in ss:
                    if u == 306: continue
                    z = Q.tiles(u)[0]
                    for n in range(0, len(z), 32):
                        if z[n:n + 32] == d and not (u != 0 and n // 32 in free.get(u, ())): hit = (u, n // 32); break
                    if hit and u == 311 and Q.tiles(306)[0][hit[1] * 32:hit[1] * 32 + 32] != d: hit = None
                    if hit: break
                if not hit:
                    if free.get(t): n = free[t].pop(); free[306] = free[311] if t == 311 else free.get(306)
                    else:
                        n = len(Q.tiles(t)[0]) // 32
                        if Q.tiles(t)[1] + n >= LIMIT.get(t, 0x400): short[t] += 1; n = 0
                        else: grown[t] = grown.get(t, 0) + 1; Q.tiles(t)[0].extend(bytes(32))
                    for u in (306, 311) if t == 311 else (t,): Q.tiles(u)[0][n * 32:n * 32 + 32] = d
                    hit = (t, n); used.add((t, n))
                made[t, d] = hit
            u, n = made[t, d]; c[y * w + x] = bank << 12 | Q.tiles(u)[1] + n
    def store(b):
        nonlocal at
        a = at; at = at + len(b) + 3 & ~3; assert at <= end and set(R[a:at]) <= {255}; R[a:a + len(b)] = b; return a + 0x08000000
    def put(n, b, room):                              # same size: in place, because the play screen reads some of them by address
        a = Q.ent(n)[0]
        if len(b) <= room: R[a:a + len(b)] = b
        else: struct.pack_into('<I', R, TABLE + 8 * n, store(b))
    keyboard(R, Q, tile, free, used); wordtables(R, Q, free, used, err, store); savewords(R, store)
    if short: err.append(('no room for label tiles', dict(short)))
    print('labels: free tiles left', {t: len(f) for t, f in free.items()}, 'grown', grown)
    for t in {t for t, n in used} | ({306} if any(t == 311 for t, n in used) else set()):
        d, b, z = Q.tiles(t)
        if t in RAW: a = Q.ent(t)[0]; assert len(d) == RAW[t]; R[a:a + len(d)] = d; continue
        put(t, lzcomp(bytes(d)) if z else struct.pack('<I', len(d)) + d, 4 + len(JQ.tiles(t)[0]) if not z else 0)
    assert all(e & 0x3ff < 0xe0 for m in (289, 290) for e in newmap[m][2])          # the play screen loads 64 tiles of set 288 only
    for m, (w, h, c) in newmap.items(): put(m, struct.pack('<BBH%dH' % len(c), w, h, 0, *c), 4 + 2 * len(JQ.map(m)[2]))
    return at
KEYS = ('Enter', 'Erase', 'Hira.', 'Kata.', 'ABC', 'Kanji', 'Change', 'Done')
def keyboard(R, Q, tile, free, used):
    """button help of the text entry screen: table 0x12d004, entry = 4 tiles; tile set 339"""
    d, b, z = Q.tiles(339); T = [list(struct.unpack_from('<4H', R, 0x12d004 + 8 * i)) for i in range(8)]
    pool = sorted({x for t in T for x in t if x >= b}) + list(range(0x2ea, 0x2f3)); bg = tile(0xe241, 343); made = {}
    v, pb = Q.pal(131); P = {}
    for q in (131, 342):
        v, pb = Q.pal(q)
        for k, x in enumerate(v): P[pb * 16 + k] = rgb(x)
    ink = min((k for k in range(1, 16) if 14 * 16 + k in P), key=lambda k: sum((a - c) ** 2 for a, c in zip(P[14 * 16 + k], (11, 15, 11))))
    for i, text in enumerate(KEYS):
        A, n = lay(text, S); assert n <= 31, (text, n); A = {(x + 1, y) for x, y, _ in A}
        for c in range(4):
            px = [ink if (c * 8 + x, y) in A else bg[y * 8 + x] for y in range(8) for x in range(8)]; q = bytes(px[k] | px[k + 1] << 4 for k in range(0, 64, 2))
            if not any(c * 8 <= x < c * 8 + 8 for x, y in A): t = 0
            elif q in made: t = made[q]
            else: t = made[q] = pool.pop(0); d[(t - b) * 32:(t - b) * 32 + 32] = q; used.add((339, t - b))
            struct.pack_into('<H', R, 0x12d004 + 8 * i + 2 * c, t)
# drawn by code (0x8016da0) as two consecutive tiles: (tile set, first tile, ink, background, text): event list of the map, sound list
FIXED = [(288, 0x55, 2, 1, 'Left'), (257, 0x5a, 12, 10, 'Play')]
# words the code places tile by tile: (tile set, ink, background tile or colour, own tiles, blank cell, [(tables, cells, text)]); cells 0: pointer, new list ended by 0
WORDS = [(70, 2, 0x201, (*range(0x2a0, 0x2ab),), 0x201, [((0x12a628,), 5, 'Normal'), ((0x12a634,), 5, 'Dead'), ((0x12a640,), 5, 'Paralyzed'), ((0x12a64c,), 5, 'Poison'), ((0x12a658,), 5, 'Critical')]),
         (71, 1, 0x201, (*range(0x380, 0x399),), 0x201, [((0x12c1b4,), 7, 'Game'), ((0x12c1c4,), 7, 'Sample'), ((0x12c1d4,), 7, 'Maker'), ((0x12c1e4,), 7, 'Tutorial'), ((0x12c1f4,), 7, 'Can save')]),
         (379, 2, -1, (*range(0x30a, 0x313), *range(0x316, 0x31b)), 0x201, [((0x110b44, 0x110cbc), 7, 'Save Point'), ((0x110b5a, 0x110cd2), 4, 'User'), ((0x110b64, 0x110cdc), 4, 'Sample'), ((0x110b6e, 0x110ce6), 4, 'Maker')]),
         (311, 2, -1, (*range(0x3e9, 0x3f5),), 0x201, [((0x124870 + 4 * i,), -4, t) for i, t in enumerate(('None', 'Yes', '', 'Normal', 'Fast', 'Slow'))]),
         (360, 12, -10, (*range(0x3dc, 0x3e5),), 0x201, [((0x111810,), 4, 'User'), ((0x111818,), 4, 'Sample'), ((0x111820,), 4, 'Maker')]),
         (130, 12, -10, (*range(0x2c3, 0x2c8),), 0x201, [((0x11b800,), 8, 'By Event')]), 
         (0, 2, -1, (*range(0x238, 0x23d),), 0x201, [((0x11b828,), 5, 'Edit')]),
         (258, 12, -10, (*range(0x1d7, 0x1f5), 0x1c1, 0x1c2, 0x1c3), 0, [((0x1230d4 + 4 * i,), 0, t) for i, t in enumerate(('Words', 'Party Status', 'Party Moves', 'Event', 'Other Events', 'Screen', 'Screen  Change', 'Sound', 'Game Control', 'By Event'))])]
SHIFT = {'Game Control': 1, 'By Event': 4}              # pixels these headings (set 258) start further right, so that they share tiles with the others
def savewords(R, store):
    """the raw strip 0x5d0270 (19 tiles) of the save point window and of the load list: English words on a longer strip.
    LV and NEW stay at their places; the save point window gets the strip at tile 0xc0 (unused there), its own tables follow"""
    d = bytearray(R[0x5d0270:0x5d0270 + 19 * 32]); pool = [*range(0, 9), *range(12, 17)]; made = {}; N = 28
    d += bytes([0x11]) * 32 * (N - 19); pool += range(19, N)
    def words(at, base, blank, was):
        for a, cells, text in at:
            A, n = lay(text, S); A = {(x + 1, y) for x, y, _ in A}; assert n < 8 * cells, text; cs = []
            for c in range(cells):
                if not any(c * 8 <= x < c * 8 + 8 for x, y in A): cs.append(blank); continue
                px = [2 if (c * 8 + x, y) in A else 1 for y in range(8) for x in range(8)]; q = bytes(px[k] | px[k + 1] << 4 for k in range(0, 64, 2))
                if q not in made: made[q] = pool.pop(0); d[made[q] * 32:made[q] * 32 + 32] = q
                cs.append(base + made[q])
            struct.pack_into('<%dH' % cells, R, a, *cs)
        for a, n in was:
            v = struct.unpack_from('<%dH' % n, R, a); struct.pack_into('<%dH' % n, R, a, *(x + base - (0x39 if base == 0xc0 else 0x100) if x > 1 else x for x in v))
    T = ('Save Point', 'User', 'Sample', 'Maker')
    words(zip((0x10fe2a, 0x10fe40, 0x10fe4a, 0x10fe54), (7, 4, 4, 4), T), 0xc0, 1, ((0x10fe3a, 2), (0x10fe5e, 4)))
    words(zip((0x110910, 0x110926, 0x110930, 0x11093a), (7, 4, 4, 4), T), 0x100, 0, ())
    at = store(bytes(d)) ; n = 0
    for lit in range(0x50000, 0x70000, 4):
        if struct.unpack_from('<I', R, lit)[0] == 0x085d0270: struct.pack_into('<I', R, lit, at); n += 1
    assert n == 2 and struct.unpack_from('<I', R, 0x5a094)[0] == 0x06008720; struct.pack_into('<I', R, 0x5a094, 0x06008000 + 0xc0 * 32)
    for a in (0x5a038, 0x617f2):
        assert R[a] == 0x98; R[a] = N * 32 // 4
def wordtables(R, Q, free, used, err, store):
    for s, ink, back, pool, blank, rows in WORDS:
        d, b, z = Q.tiles(s); pool = list(pool); made = {}
        bg = [(d[(back - b) * 32 + j // 2] if back >= b else Q.tiles(0)[0][(back - Q.tiles(0)[1]) * 32 + j // 2]) >> 4 * (j & 1) & 15 for j in range(64)] if back > 0 else [-back] * 64
        for at, cells, text in rows:
            A, n = lay(text, S) if text else ([], 0); o = SHIFT.get(text, 0) if s == 258 else 1; A = {(x + o, y) for x, y, _ in A}; n += o; cs = []
            for c in range(abs(cells) or (n + 7) // 8):
                if not any(c * 8 <= x < c * 8 + 8 for x, y in A): cs.append(blank); continue
                px = [ink if (c * 8 + x, y) in A else bg[y * 8 + x] for y in range(8) for x in range(8)]; q = bytes(px[k] | px[k + 1] << 4 for k in range(0, 64, 2))
                if q not in made:
                    if pool: made[q] = pool.pop(0)
                    elif free.get(s): made[q] = b + free[s].pop()
                    else: err.append(('no tile for', text, s, 0)); made[q] = blank
                    t = made[q] - b; d[t * 32:t * 32 + 32] = q; used.add((s, t))
                cs.append(made[q])
            if n > 8 * len(cs): err.append(('word tiles', text, n, 8 * len(cs)))
            for a in at:
                if cells > 0:
                    struct.pack_into('<%dH' % cells, R, a, *cs)
                else: struct.pack_into('<I', R, a, store(struct.pack('<%dH' % (len(cs) + 1), *cs, 0)))
    if struct.unpack_from('<H', R, 0x98472)[0] == 0x2303: struct.pack_into('<H', R, 0x98472, 0x2304)
# left-over tiles that no layout shows and no code names (checked against every constant of the menu and editor code)
SPARE = {70: [(0x2ed, 0x2f2), (0x22d, 0x22f), (0x25d, 0x25f), (0x36b, 0x36c)], 71: [(0x2ed, 0x2f2), (0x3c2, 0x3ed)], 130: [(0x2b3, 0x2b3), (0x2bf, 0x2bf), (0x2c1, 0x2c1), (0x2c8, 0x2ca), (0x2d1, 0x2d3)], 291: [(0x306, 0x30b)],
         311: [(0x365, 0x368), (0x370, 0x373), (0x3a7, 0x3b6), (0x3f5, 0x3fa)], 143: [(0x30a, 0x30b), (0x391, 0x394), (0x39a, 0x39d), (0x3cf, 0x3df)],
         150: [(0x2e2, 0x2ff), (0x316, 0x316), (0x37a, 0x37f)], 188: [(0x388, 0x38b), (0x392, 0x39f)], 288: [(0xf7, 0xff)], 257: [(0x33c, 0x33f)], 258: [(0x1f5, 0x1fb)], 364: [(0x28c, 0x2b1), (0x2c3, 0x2ca)]}
LIMIT = {70: 0x400, 71: 0x400, 130: 0x2e0, 127: 0x3c0, 288: 0x140, 257: 0x400, 368: 0x3cc, 369: 0x3a0}
line = lambda q, m: q is not None and (sum(q) < 45 or q[0] > 24 if m <= 96 else q[2] < 16 or sum(q) < 58)
def bold(f):
    q = {c: (t, tuple(''.join('#' if a == '#' or b == '#' else '.' for a, b in zip(r + '.', '.' + r)) for r in rows)) for c, (t, rows) in f.items()}
    n = len(f['m'][1]); q['m'] = f['m'][0], ('#######.', '########') + ('##.##.##',) * (n - 2); n = len(f['w'][1]); q['w'] = f['w'][0], ('##.##.##',) * (n - 2) + ('########', '.##.###.')
    return q
def LOGO():
    from sprites import shapes
    return shapes()
