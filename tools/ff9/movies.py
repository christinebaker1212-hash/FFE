"""Lettering inside the movies: the poem of the ending (disc 4, FMV059) in English, the katakana under the logo
(disc 1 FMV002, end of FMV059) painted out.  Only macroblocks whose picture changes are encoded again; every
other code, the quantiser and all sound sectors stay as they are.  Frame numbers count from 0."""
import os, struct, sys
import numpy as np
from PIL import Image
sys.path.insert(1, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "ff8"))
import cdsector as cd, movie as M
PIC = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'ff9', 'pics') + '/'
LIMIT = 8 * M.DATA; CODES = 14208                              # sectors of a frame; most codes in any original frame

class Movie:
    def __init__(s, sec): s.m = sec; s.F = M.index(lambda k: s.m[k, :64].tobytes(), len(sec)); s.k = sorted(s.F); s.new = {}
    def load(s, j):
        e = s.F[s.k[j]]; q, co, _, _ = M.decode(M.frame(lambda k: s.m[k].tobytes(), e), e[1], e[2]); return q, co
    def planes(s, j): q, co = s.load(j); return np.stack(M.image(q, co)).astype('f4')
    def put(s, j, new):
        """new: Y (0 = grey), Cb, Cr planes"""
        q0, co = s.load(j); old = np.stack(M.image(q0, co)); a, b = M.blocks(old), M.blocks(new); ch = np.abs(a - b).max((2, 3, 4)) > .75
        if not ch.any(): return
        q = q0
        while True:
            c = co.copy() if q == q0 else M.coeffs(q, a); c[ch] = M.coeffs(q, b[ch]); x = M.encode(q, c)
            if len(x) <= LIMIT and struct.unpack_from('<H', x)[0] <= CODES: break
            q += 1; assert q < 12, ('frame', j)
        s.new[j] = q - q0; e = s.F[s.k[j]]; e[0] = len(x) // 4; y = x + bytes(LIMIT - len(x))
        b = np.array([s.m[e[3][k]] for k in range(2, 10)])
        for k in range(8):                                    # chunk 9 holds the start of the frame
            at = (7 - k) * M.DATA; assert struct.unpack_from('<H', b[k], 28)[0] == k + 2
            b[k, 36:40] = np.frombuffer(struct.pack('<I', e[0]), 'u1'); b[k, 44:52] = np.frombuffer(x[:8], 'u1'); b[k, 56:56 + M.DATA] = np.frombuffer(y[at:at + M.DATA], 'u1')
        z = np.zeros(8, 'u4')
        for i in range(16, 2348): z = cd.EDC[(z ^ b[:, i]) & 255] ^ (z >> 8)
        for i in range(4): b[:, 2348 + i] = z >> 8 * i & 255
        for k in range(8): s.m[e[3][k + 2]] = b[k]

def blur(a, r, n=3):
    for _ in range(n):
        for ax in (0, 1):
            p = [(0, 0), (0, 0)]; p[ax] = (r + 1, r); c = np.cumsum(np.pad(a, p, mode='edge'), ax)
            a = (np.take(c, range(2 * r + 1, c.shape[ax]), ax) - np.take(c, range(c.shape[ax] - 2 * r - 1), ax)) / (2 * r + 1)
    return a
def spread(d, m, top=0, it=300):
    """Fills d inside m smoothly from its surroundings (rows above top do not count)."""
    w = (~m).astype('f4'); w[:top] = 0; q = np.where(w > 0, d, 0).astype('f4'); s = lambda a: a[:-2, 1:-1] + a[2:, 1:-1] + a[1:-1, :-2] + a[1:-1, 2:]
    while (m & (w == 0)).any():
        n = s(np.pad(w, 1)); v = s(np.pad(q, 1)); f = m & (w == 0) & (n > 0); q[f] = v[f] / n[f]; w[f] = 1
    for _ in range(it):
        a = np.pad(q, 1, mode='edge'); up = a[:-2, 1:-1].copy()
        if top: up[top] = q[top]
        q = np.where(m, (up + a[2:, 1:-1] + a[1:-1, :-2] + a[1:-1, 2:]) / 4, q)
    return q

# ---------------------------------------------------------------- the logo of the opening
def slide(R, P, X, lo, hi, rows=slice(105, 126)):
    """Sideways shift of every part of the pictures P against R (matched below the lettering, smooth in x and in time)."""
    S = []; nd = hi - lo; norm = lambda a: (a - a.mean()) / (a.std() + 2); pen = .06 * np.abs(np.arange(nd)[:, None] - np.arange(nd)[None])
    for p in P:
        E = []
        for x in X:
            a = norm(p[0, rows, x - 14:min(320, x + 14)]); e = []
            for d in range(lo, hi):
                u = x - 14 + d; b = R[0, rows, max(u, 0):x + 14 + d]; e.append(float(((a - norm(b)) ** 2).mean()) if b.shape == a.shape else 9.)
            E.append(e)
        c = np.array(E[0]); back = []
        for e in E[1:]: k = c[:, None] + pen; back.append(k.argmin(0)); c = k.min(0) + np.array(e)
        path = [int(c.argmin())]
        for b in back[::-1]: path.append(int(b[path[-1]]))
        S.append(np.array(path[::-1]) + float(lo))
    n = len(S); S = np.array(S); S = np.array([np.median(S[max(0, k - 3):k + 4], 0) for k in range(n)]); return np.array([S[max(0, k - 3):k + 4].mean(0) for k in range(n)])

def logo(v, first=731, last=863, box=(88, 105, 167, 297), mix=14):
    """The sky and towers behind the katakana only slide sideways, so they come from the first clean frame after the
    logo; at the start the last clean frame before it is mixed in."""
    y0, y1, x0, x1 = box; m = np.zeros((224, 320), bool); m[y0:y1, x0:x1] = True; P = [v.planes(j) for j in range(first, last)]
    X = np.arange(x0 - 1, 300, 8); x = np.arange(320); R, R0 = v.planes(last), v.planes(first - 1); S = slide(R, P, X, -3, 47); S0 = slide(R0, P[:mix], X, -26, 4)
    def moved(R, p, s):
        sx = np.clip(x + np.interp(x, X, s), 0, 319); i = np.floor(sx).astype(int); f = (sx - i).astype('f4'); W = R[:, :, i] * (1 - f) + R[:, :, np.minimum(i + 1, 319)] * f
        Z = slice(105, 126), slice(160, 300); a, b = W[0][Z], p[0][Z]; return W * np.clip(((a - a.mean()) * (b - b.mean())).sum() / ((a - a.mean()) ** 2).sum(), .8, 2)
    for j, (p, s) in enumerate(zip(P, S)):
        W = moved(R, p, s)
        if s[0] > 40 or j < 16: W[:, :, :206] = W[:, :, 206:210].mean(2, keepdims=True)   # ship and masts are still left of the box: plain sky
        W = np.stack([w + spread(z - w, m, y0) for w, z in zip(W, p)])
        if j < mix: V = moved(R0, p, S0[j]); V = np.stack([w + spread(z - w, m, y0) for w, z in zip(V, p)]); k = j / mix; W = W * k + V * (1 - k)
        v.put(first + j, np.where(m, W, p))

# ---------------------------------------------------------------- the ending
#        first row of the strip, frames: begins to show, full, begins to fade, gone
POEM = [(105, 1820, 1850, 1880, 1910), (69, 1880, 1909, 1950, 1980), (135, 1895, 1917, 1950, 1980), (102, 1950, 1984, 2016, 2049),
        (75, 2050, 2080, 2110, 2140), (140, 2065, 2095, 2124, 2153), (103, 2120, 2150, 0, 0)]
LAST = [2120, 2150, 2160, 2175, 2222, 2247], [0, 1, .9, .75, .75, 0]           # the last line thins out over the castle
def level(p, t):
    if p is POEM[6]: return float(np.interp(t, *LAST))
    _, a, b, c, d = p; return float(np.interp(t, [a, b, c, d], [0, 1, 1, 0]))
GREY = 210.
def ending(v):
    A = np.asarray(Image.open(PIC + 'ending.png')).astype('f4') / 255; T = []
    for k, p in enumerate(POEM):
        a = np.zeros((224, 320), 'f4'); y = p[0] - 1; a[y:y + 24] = A[k * 24:k * 24 + 24]; g = blur(a, 5); T.append((a * .9, g * 6 / g.max()))
    def text(B, t, only=range(7)):
        for k in only:
            l = level(POEM[k], t); a, g = T[k]
            if l: B = np.stack([(B[0] + 128) * (1 - l * a) + l * (GREY * a + g) - 128, B[1] * (1 - l * a) + l * g * .6, B[2] * (1 - l * a)])
        return B
    old6 = v.planes(2110)[0] + 128; old6 = np.where(np.add.outer(np.arange(224), np.zeros(320)) > 128, old6, 0) * (np.arange(320) > 170); old6[old6 < 2] = 0
    old7 = np.clip(v.planes(2145)[0] + 128, 0, 255) / level(POEM[6], 2145); old7[:98] = 0; old7[126:] = 0; old7[:, :115] = 0; old7[:, 206:] = 0
    black = np.zeros((3, 224, 320), 'f4'); black[0] = -128
    for t in range(1818, 2149): v.put(t, text(black, t))      # white on black: drawn anew
    for t in range(2149, 2247):                               # over the castle: take the old line off, then lay the new one on
        p = v.planes(t); l = level(POEM[6], t); a = l * old7 / GREY; m = a > .55
        B = np.stack([(p[0] + 128 - l * old7 - level(POEM[5], t) * old6) / np.maximum(1 - a, .5) - 128, p[1] / np.maximum(1 - a, .5), p[2] / np.maximum(1 - a, .5)])
        B = np.clip(B, -128, 127); near = a > .02; B = np.where(near | (old6 * level(POEM[5], t) > 0), B, p); m2 = blur(m.astype('f4'), 1, 1) > .3
        B[0] = spread(B[0], m2, it=60); f = np.clip(blur(a, 1, 1) * 2, 0, 1); B[0] = B[0] * (1 - f) + blur(B[0], 1, 1) * f; v.put(t, text(B, t))
    for t in range(8812, len(v.k)):                           # last logo, on black
        p = v.planes(t)
        if t > 8921: break
        p[0, 140:172, 156:316] = -128; p[1:, 140:172, 156:316] = 0; p[0, 139, 156:316] = np.minimum(p[0, 139, 156:316], -70); v.put(t, p)

JOBS = {'FMV002': logo, 'FMV059': ending}
def patch(d, dst, moves):
    """d: the original disc, dst: the new image, moves: [(old lba, new lba, sectors)]"""
    out = np.memmap(dst, 'u1', 'r+').reshape(-1, 2352)
    for name, lba, size in d.iso.walk():
        for k, f in JOBS.items():
            if k not in name: continue
            at = next(b + lba - a for a, b, n in moves if a <= lba < a + n); v = Movie(out[at:at + size // 2048]); f(v)
            print('movie', name, len(v.new), 'frames encoded again, coarser:', sum(q > 0 for q in v.new.values()), 'by', max(v.new.values()))
    out.flush()
