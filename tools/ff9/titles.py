"""Title cards: the name of a place shown when it is first entered.

They are layers of 16 x 16 tiles in the scene object (type 0xA) of a field file; the tile pictures and palettes sit in
the raw pictures that the field copies to VRAM. Usually one layer adds white letters and a second one subtracts a
blurred shadow. assets/ff9/pics/titles/F_Q.png holds the new picture of layer Q of field F, titles.json its place.

apply(field id, contents) -> new contents or None; size, number of tiles and layers never change.
`python3 titles.py draw JP_DISC.bin... FONTDIR` draws the pictures again (needs the Japanese discs for the places of
the old letters, and the typefaces listed in FACES: all from Google Fonts, SIL Open Font License)."""
import json, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); DIR = os.path.join(HERE, '..', '..', 'assets', 'ff9', 'pics', 'titles') + os.sep

class Field:
    """VRAM as a field file fills it, with the file offset of every word, and the layers of its scene"""
    def __init__(s, x, objects):
        s.x = bytearray(x); s.at = np.full((512, 1024), -1, 'i4'); s.v = np.zeros((512, 1024), '<u2')
        for _, t, _, a, b in objects(x):
            if t == 0xA: s.o, s.end = a, b
            if t != 4: continue
            q = a + 8
            for _ in range(1 + (struct.unpack_from('<I', x, a + 4)[0] >> 3 & 1)):
                n, vx, vy, w, h = struct.unpack_from('<I4H', x, q); W = min(w, 1024 - vx); H = min(h, 512 - vy)
                s.at[vy:vy + H, vx:vx + W] = (q + 12 + 2 * np.arange(w * h)).reshape(h, w)[:H, :W]; s.v[vy:vy + H, vx:vx + W] = np.frombuffer(bytes(x[q + 12:q + 12 + w * h * 2]), '<u2').reshape(h, w)[:H, :W]; q += n
        n, = struct.unpack_from('<H', x, s.o + 6); k, = struct.unpack_from('<I', x, s.o + 16); s.layers = []
        for q in range(n):
            r = s.o + k + 56 * q; ox, oy = struct.unpack_from('<2h', x, r + 8); m, = struct.unpack_from('<H', x, r + 38); a, b = struct.unpack_from('<2I', x, r + 40); T = []
            for j in range(m):
                l, = struct.unpack_from('<I', x, s.o + a + 4 * j); p, u = struct.unpack_from('<2I', x, s.o + b + 8 * j); T.append(dict(a=s.o + a + 4 * j, b=s.o + b + 8 * j, l=l, p=p, u=u, x=ox + (l >> 22), y=oy + (l >> 12 & 1023), semi=u >> 28 & 1, spot=(p >> 15 & 63, u & 255, p >> 24)))
            s.layers.append((ox, oy, T))
    def words(s, t):
        """VRAM row, first word, words per row of a tile's picture"""
        deep = t['p'] >> 20 & 3; u = t['u'] & 255; return (t['p'] >> 15 & 1) * 256 + (t['p'] >> 24), (t['p'] >> 16 & 15) * 64 + (u >> (1 if deep else 2)), 8 if deep else 4
    def pal(s, t): p = t['p']; n = 256 if p >> 20 & 3 else 16; return s.v[p & 511, (p >> 9 & 63) * 16:][:n]
    def pixels(s, t):
        y, x, w = s.words(t); b = s.v[y:y + 16, x:x + w].copy().view('u1').reshape(16, -1); return b if w == 8 else np.stack([b & 15, b >> 4], -1).reshape(16, 16)
    def picture(s, q):
        """15 bit colours of a layer, x, y"""
        _, _, T = s.layers[q]; x0 = min(t['x'] for t in T); y0 = min(t['y'] for t in T); a = np.zeros((max(t['y'] for t in T) - y0 + 16, max(t['x'] for t in T) - x0 + 16), 'u2')
        for t in T: z = a[t['y'] - y0:t['y'] - y0 + 16, t['x'] - x0:t['x'] - x0 + 16]; c = np.pad(s.pal(t), (0, 256))[:256][s.pixels(t)]; z[c > 0] = c[c > 0]
        return a, x0, y0

def rgb5(c): c = np.asarray(c).astype('i4'); return np.stack([c & 31, c >> 5 & 31, c >> 10 & 31], -1)
def cover(m):
    """16 x 16 squares (y, x) that cover the marked pixels: rows of squares from the top, each filled from the left"""
    m = m.copy(); out = []; H, W = m.shape
    while m.any():
        y = min(int(np.nonzero(m.any(1))[0][0]), H - 16)
        while m[y:y + 16].any(): x = min(int(np.nonzero(m[y:y + 16].any(0))[0][0]), W - 16); out.append((y, x)); m[y:y + 16, x:x + 16] = False
    return out
def put(F, q, im, x0, y0):
    """new picture (h, w, 4) of layer q with its corner at x0, y0; returns (tiles used, tiles there are)"""
    ox, oy, T = F.layers[q]; others = {t['spot'] for i, l in enumerate(F.layers) if i != q for t in l[2]}; pool = {}
    for t in T: pool.setdefault(t['spot'], []).append(t)
    pool = [l for k, l in pool.items() if k not in others and all((F.at[y:y + 16, x:x + w] >= 0).all() for y, x, w in [F.words(l[0])])]
    semi = T[0]['semi']; assert all(t['semi'] == semi for t in T); c = np.floor(im[..., :3].astype('f4') / 8 + 1e-3); on = im[..., 3] > 127 if not semi else c.max(-1) >= 1
    h, w = on.shape; H = -(-h // 16) * 16 + 16; W = -(-w // 16) * 16 + 16; pad = np.zeros((H, W, 3), 'f4'); pad[:h, :w] = c; pon = np.zeros((H, W), bool); pon[:h, :w] = on
    S = cover(pon); assert len(S) <= len(pool), ('layer %d: %d tiles needed, %d there' % (q, len(S), len(pool)))
    pals = {t['p'] >> 9 & 63 | (t['p'] & 511) << 6: F.pal(t) for t in T}; none = lambda P: (P & (0x7FFF if semi else 0xFFFF)) == 0; pals = {k: v for k, v in pals.items() if none(v).any()}; zero = min(pals); low = T[0]['l'] & 0xFFF if len({t['l'] & 0xFFF for t in T}) == 1 else 0; keep = []
    for l, s in zip(pool, S + [None] * len(pool)):
        t = l[0]
        if s is None: key, i = zero, np.full((16, 16), int(np.nonzero(none(pals[zero]))[0][0])); y, x = S[0]
        else:
            y, x = s; z = pad[y:y + 16, x:x + 16]; o = pon[y:y + 16, x:x + 16]; best = None
            for key, P in pals.items():
                d = ((rgb5(P)[None, None] - z[:, :, None]) ** 2 * np.array([2, 4, 1.])).sum(-1)
                if not semi: d = np.where(o[..., None], np.where(P == 0, 1e6, d), np.where(P == 0, 0, 1e6))      # solid layer: colour 0000 = see-through
                i = d.argmin(-1); e = d.min(-1).sum()
                if best is None or e < best[0]: best = e, key, i
            _, key, i = best
        X, Y = x0 + x, y0 + y; assert 0 <= X - ox < 1024 and 0 <= Y - oy < 1024
        for t in l:
            struct.pack_into('<I', F.x, t['a'], (X - ox) << 22 | (Y - oy) << 12 | low); struct.pack_into('<I', F.x, t['b'], t['p'] & ~0x7FFF | (key & 63) << 9 | key >> 6)
        ty, tx, tw = F.words(t); b = i.astype('u1') if tw == 8 else (i[:, ::2] | i[:, 1::2] << 4).astype('u1')
        for r in range(16): a = int(F.at[ty + r, tx]); assert (np.diff(F.at[ty + r, tx:tx + tw]) == 2).all(); F.x[a:a + 2 * tw] = b[r].tobytes()
    return len(S), len(pool)

INFO = json.load(open(DIR + 'titles.json')) if os.path.exists(DIR + 'titles.json') else {}
SAME = {1213: 150, 1803: 150, 1908: 908, 3050: 1450}               # later visits: the same layers in another field file
FILES = {int(k) for k in INFO} | set(SAME)
def apply(n, x, objects):
    n = SAME.get(n, n)
    if str(n) not in INFO: return None
    F = Field(x, objects)
    for q, (px, py) in INFO[str(n)].items(): F.used = put(F, int(q), np.asarray(Image.open(DIR + '%s_%s.png' % (n, q)).convert('RGBA')), px, py)
    return bytes(F.x)

# ---------------------------------------------------------------- drawing (by hand, not part of a build)
FACES = dict(berkshire='berkshire-swash-latin-400', almendra='almendra-latin-700', merienda='merienda-latin-700', grenze='grenze-gotisch-latin-700', philo='philosopher-latin-700', uncial='uncial-antiqua-latin-400', fell='im-fell-english-sc-latin-400',
    pirata='pirata-one-latin-400', cinzel='cinzel-latin-700', cinzel4='cinzel-latin-500', deco='cinzel-decorative-latin-700', elite='special-elite-latin-400', kalam='kalam-latin-700', cormorant='cormorant-sc-latin-700', quint='quintessential-latin-400',
    sriracha='sriracha-latin-400', marcellus='marcellus-sc-latin-400', eagle='eagle-lake-latin-400', titan='titan-one-latin-400', lilita='lilita-one-latin-400', meta='metamorphous-latin-400')
# field: letter layer, shadow layer, typeface, sizes of the lines, shadow (kind, what)
CARDS = {100: (11, 12, 'berkshire', (32, 32), 'blur'), 150: (12, 13, 'berkshire', (30, 30), 'blur'), 250: (5, 6, 'meta', (30, 30), 'blur'), 359: (22, 23, 'merienda', (15, 32), 'blur'), 614: (16, 17, 'grenze', (30, 34), 'blur'),
    650: (0, 1, 'philo', (32, 32), 'blur'), 701: (3, 4, 'uncial', (28, 28), 'blur'), 800: (23, 24, 'grenze', (18, 38), 'blur'), 908: (11, 12, 'fell', (16, 36), 'blur'), 950: (4, 5, 'pirata', (17, 38), 'zoom'),
    1000: (12, 13, 'almendra', (32,), 'blur'), 1051: (13, 14, 'almendra', (30, 30), 'blur'), 1201: (25, 26, 'berkshire', (28, 32), 'blur'), 1251: (8, 9, 'cinzel', (15, 26), 'blur'), 1422: (16, 17, 'pirata', (17, 38), 'zoom'),
    1450: (16, 17, 'elite', (28, 28), 'blur'), 1500: (5, 6, 'kalam', (15, 32), 'blur'), 1550: (6, 7, 'kalam', (28, 28), 'blur'), 1600: (2, 3, 'cormorant', (18, 32), 'blur'), 1650: (10, 11, 'quint', (36, 26), 'blur'),
    1757: (2, 3, 'quint', (36,), 'blur'), 1950: (16, 17, 'sriracha', (17, 32), 'halo'), 2250: (5, 6, 'philo', (16, 34), 'glow'), 2300: (30, 31, 'marcellus', (16, 30), 'zoom'), 2502: (22, 23, 'quint', (32, 34), 'wide'),
    2550: (2, 3, 'philo', (26, 26), 'blur'), 2651: (5, 6, 'marcellus', (15, 34), 'blur'), 2701: (3, 4, 'cinzel4', (12, 28), 'wide'), 2800: (11, 12, 'eagle', (14, 26), 'zoom'), 3100: (46, 47, 'lilita', (28, 28), 'ring'),
    750: (2, 3, 'uncial', (16, 34), 'blur'), 2213: (7, 8, 'deco', (15, 26), 'tall'), 2350: (7, 8, 'almendra', (30,), 'fire'), 300: (2, 3, 'almendra', (34,), 'fire'), 2600: (14, 15, 'marcellus', (44,), 'terra'),
    2950: (3, None, 'titan', (26, 28), 'toy'), 2951: (6, None, 'titan', (26, 28), 'toy'), 2952: (6, None, 'titan', (26, 26), 'toy'), 2953: (26, None, 'titan', (22, 26), 'toy'), 2954: (9, None, 'titan', (26, 28), 'toy')}
def ramp(v, *stops):
    """0..1 -> colour through (value, r, g, b) stops, 0..31"""
    s = np.array(stops, 'f4'); return np.stack([np.interp(v, s[:, 0], s[:, k]) for k in (1, 2, 3)], -1)
def draw(discs, fonts, only=()):
    from scipy.ndimage import gaussian_filter as G, grey_dilation, map_coordinates
    import glob, img, build9
    disk = lambda r: np.add(*(v ** 2 for v in np.ogrid[-int(r):int(r) + 1, -int(r):int(r) + 1])) <= r * r + .5
    M = lambda a, r: grey_dilation(a, footprint=disk(r)); T = {r['id']: r for r in json.load(open(os.path.join(HERE, '..', '..', 'script', 'ff9', 'pictures.json')))}; os.makedirs(DIR, exist_ok=True); info = dict(INFO); D = [img.FF9Disc(d) for d in discs]; K = 6
    def line(t, face, size, sx=1.):
        f = ImageFont.truetype(glob.glob('%s/**/%s-normal.woff' % (fonts, FACES[face]), recursive=True)[0], round(size * K)); l, u, r, b = f.getbbox(t); im = Image.new('L', (-(-(r - l + 2 * K) // K) * K, -(-(b - u + 2 * K) // K) * K)); ImageDraw.Draw(im).text((K - l, K - u), t, 255, f)
        a = np.asarray(im.resize((max(1, round(im.width * sx / K)), im.height // K), Image.BOX)).astype('f4') / 255; return a, f.getbbox('H')[3] / K - u / K + 1      # picture, baseline
    for f, (q, z, face, sizes, kind) in CARDS.items():
        if only and f not in only: continue
        d, i = next((d, i) for d in D for i, e in d.dirs[4][2].items() if e[0] == f); x = d.file(4, i); F = Field(x, build9.objects); text = T['title:%d' % f]['en'].split('/'); qs = (14, 16) if kind == 'terra' else (q,); box = []
        for k in qs + ((z,) if kind != 'terra' and z is not None else ()):
            a, px, py = F.picture(k); on = rgb5(a).max(-1) > 8; ys, xs = np.nonzero(on.any(1))[0], np.nonzero(on.any(0))[0]; box.append((px + xs[0], py + ys[0], px + xs[-1] + 1, py + ys[-1] + 1))
        b0 = box[0] if kind != 'terra' else (min(b[0] for b in box), min(b[1] for b in box), max(b[2] for b in box), max(b[3] for b in box)); cx, cy = (b0[0] + b0[2]) / 2, (b0[1] + b0[3]) / 2; ox, oy = round(cx) - 180, round(cy) - 100; W, H = 360, 200     # canvas around the old letters
        allx = [t['x'] for l in F.layers for t in l[2]]; lo, hi = min(allx), max(allx) + 16
        for shrink in np.arange(1, .5, -.02):
            L = np.zeros((H, W), 'f4'); parts = []; rows = []
            for t, s in zip(text, sizes):
                s = s * shrink; a, base = line(t, face, s); lim = max(b0[2] - b0[0], 150) + 8
                if a.shape[1] > lim: a, base = line(t, face, s * max(.8, lim / a.shape[1]), min(1, lim / a.shape[1] / max(.8, lim / a.shape[1])))
                rows.append((a, base, s))
            gap = 1 if len(rows) > 1 else 0; h = sum(r[0].shape[0] for r in rows) + gap * (len(rows) - 1); y = 100 - h // 2
            for a, base, s in rows: x0 = 180 - a.shape[1] // 2; L[y:y + a.shape[0], x0:x0 + a.shape[1]] = np.maximum(L[y:y + a.shape[0], x0:x0 + a.shape[1]], a); parts.append((x0, y, a)); y += a.shape[0] + gap
            L = np.clip(L * 1.15, 0, 1); mx = lambda k: rgb5(F.picture(k)[0]).max() / 31; gray = lambda v: np.repeat((np.clip(v, 0, 1) * 31)[..., None], 3, -1); out = {}
            blur = lambda g, s, k: np.clip(G(M(L, g), s) * k, 0, 1)
            def streak(ax, ay, n=16, fall=1.):
                """light streaming outwards: the letters enlarged step by step around the middle, fading"""
                yy, xx = np.mgrid[:H, :W]; r = np.zeros((H, W), 'f4'); base = M(L, 1)
                for k in range(n): e = k / n; r = np.maximum(r, map_coordinates(base, [100 + (yy - 100) / (1 + ay * e), 180 + (xx - 180) / (1 + ax * e)], order=1) * (1 - e) ** fall)
                return G(r, 1.2)
            def smear(rx, ry):
                r = np.zeros((H, W), 'f4'); base = M(L, 2)
                for k in range(-10, 11): r = np.maximum(r, np.roll(np.roll(base, round(k * rx / 10), 1), round(k * ry / 10), 0) * (1 - abs(k) / 11) ** .8)
                return G(r, (1.5 if ry else .8, 1.5 if rx else .8))
            if kind == 'terra':
                A, B = np.zeros_like(L), np.zeros_like(L); fnt = [line(c, face, sizes[0] * shrink) for c in 'Terra']; x0 = 180 - (sum(a.shape[1] for a, _ in fnt) + 4 * 3) // 2
                for k, (a, base) in enumerate(fnt): t = (A, B)[(0, 1, 0, 1, 0)[k]]; yy = 115 - round(base); t[yy:yy + a.shape[0], x0:x0 + a.shape[1]] = a; x0 += a.shape[1] + 3
                sh = lambda a: np.clip(G(M(a, 2), 2) * 1.3, 0, 1); out = {14: gray(A), 16: gray(B), 15: gray(sh(A) * mx(15)), 17: gray(sh(B) * mx(17))}
            elif kind == 'toy':
                E = np.zeros((H, W, 4), 'f4'); C = [((31, 30, 11), (30, 19, 0)), {2950: ((29, 31, 20), (13, 17, 4)), 2951: ((21, 27, 30), (6, 11, 31)), 2952: ((30, 31, 31), (0, 20, 27)), 2953: ((29, 21, 31), (15, 3, 18)), 2954: ((31, 28, 28), (30, 13, 12))}[f]]
                if f == 2953: C = C[::-1]
                for (x0, y0, a), (hi_, lo_) in zip(parts, C):
                    a = np.pad(a, 5); s = M(a, 1.5); s = np.maximum(s, np.roll(np.roll(s, 1, 0), 1, 1)); s = np.maximum(s, np.roll(np.roll(s, 1, 0), 1, 1)); v = E[y0 - 5:y0 - 5 + a.shape[0], x0 - 5:x0 - 5 + a.shape[1]]
                    col = np.array(lo_)[None, None] * (1 - a[..., None]) + np.array(hi_)[None, None] * a[..., None]; m = s > .5; v[m, :3] = col[m]; v[m, 3] = 31
                out = {q: E}
            else:
                out[q] = gray(L * mx(q))
                if kind == 'blur': g, s, k = {250: (1, 1, 1.3), 359: (2, .7, 3), 800: (3, 3, 1.3), 1600: (3, 2.5, 1.2), 1650: (3, 3, 1.6), 650: (2, 2, 1.1), 1450: (2, 2, 1.1), 750: (2, 2, 1.1), 2550: (2, 2, 1.5)}.get(f, (2, 2.4, 1.6)); out[z] = gray(blur(g, s, k) * mx(z))
                if kind == 'zoom': out[z] = gray(np.maximum(streak(.18 if f != 2300 else .3, .5 if f != 2800 else .25), blur(1, 1.2, 1.2)) * mx(z))
                if kind == 'wide':
                    v = np.maximum(smear(16 if f == 2502 else 24, 0), blur(2, 1.5, 1.5)); out[z] = gray(v * mx(z)) if f == 2701 else ramp(v, (0, 0, 0, 0), (.25, 2, 8, 13), (.5, 12, 19, 25), (.8, 25, 28, 28), (1, 30, 30, 31))
                if kind == 'tall': out[z] = gray(np.maximum(smear(0, 12), blur(2, 1.5, 1.5)) * mx(z))
                if kind == 'ring': ring = np.clip(M(L, 3.2) - M(L, 1.8), 0, 1); out[q] = gray(np.maximum(L, ring) * mx(q)); out[z] = gray(np.clip(G(M(L, 3.6), .8) * 1.5, 0, 1) * mx(z))
                if kind == 'halo': out[q] = gray(np.clip(M(L, 2.5) - L, 0, 1) * mx(q)); out[z] = gray(np.maximum(L, np.clip(G(M(L, 3.6), 1) * 1.3, 0, 1)) * mx(z))
                if kind == 'glow':
                    v = blur(2.2, 1.6, 1.15); out[q] = ramp(v, (0, 0, 0, 0), (.1, 8, 0, 0), (.4, 20, 0, 0), (.65, 26, 6, 1), (.85, 30, 20, 12), (1, 31, 29, 23)) * (1 - L[..., None]); out[z] = ramp(blur(2, 3, 1.2), (0, 0, 0, 0), (.2, 5, 8, 8), (.5, 18, 23, 22), (1, 31, 31, 31))
                if kind == 'fire':
                    yy, xx = np.mgrid[:H, :W]; an = np.arctan2((yy - 100) * 1.6, xx - 180); rng = np.random.default_rng(9); n = sum(np.sin(an * k + rng.uniform(0, 6.3)) / k ** .5 for k in (5, 9, 14, 23)); n = np.clip(.55 + n / 3.2, 0, 1); v = np.maximum(streak(.4, 2.6, 24, .6) * (.3 + .7 * n), blur(2, 1.8, 1.4))
                    out[z] = ramp(np.clip(v, 0, 1), (0, 0, 0, 0), (.12, 11, 1, 0), (.35, 21, 7, 0), (.5, 27, 17, 0), (.68, 29, 25, 6), (.85, 31, 28, 16), (1, 31, 31, 30)) if f == 300 else ramp(np.clip(v, 0, 1), (0, 0, 0, 0), (.2, 7, 3, 1), (.5, 20, 10, 5), (.8, 27, 16, 9), (1, 31, 24, 11))
                    if f == 300: v = np.maximum(L, blur(1.5, 2.2, 1.3) * .5); out[q] = ramp(v, (0, 0, 0, 0), (.25, 8, 9, 9), (.5, 15, 18, 18), (.75, 22, 26, 26), (1, 30, 31, 30))
                    else: out[q] = ramp(L, (0, 0, 0, 0), (.5, 13, 19, 19), (1, 28, 31, 31))
                if f == 750:                                                       # eight stages: rain drops that light up parts of the letters
                    rng = np.random.default_rng(7); P = np.argwhere(L > .8); yy, xx = np.mgrid[:H, :W]
                    for k, (n, r) in enumerate([(16, 3), (12, 3), (12, 3.5), (16, 4), (13, 4), (30, 4), (48, 4.5), (75, 5)]):
                        m = np.zeros((H, W), bool)
                        for a, b in P[rng.choice(len(P), n, replace=False)]: m |= ((yy - a) * .8) ** 2 + (xx - b) ** 2 < rng.uniform(.5, 1) * r * r
                        out[4 + k] = gray(L * m * mx(2))
            try:
                res = {}
                for k, v in out.items():
                    im = np.clip(np.rint(v), 0, 31); im = np.dstack([im[..., :3] * 8, np.where(im[..., 3] > 0, 255, 0) if im.shape[2] > 3 else np.full(im.shape[:2], 255)]).astype('u1'); use = im[..., 3] > 0 if kind == 'toy' else im[..., :3].max(-1) >= 24; im[~use] = 0 if kind == 'toy' else (0, 0, 0, 255)
                    if f == 750 and k > 3: assert len(cover(use)) <= len({t['spot'] for t in F.layers[k][2]})
                    ys, xs = np.nonzero(use.any(1))[0], np.nonzero(use.any(0))[0]; im = im[ys[0]:ys[-1] + 1, xs[0]:xs[-1] + 1]; px, py = ox + int(xs[0]), oy + int(ys[0]); assert px >= lo - 8 and px + im.shape[1] <= hi + 8, 'outside'
                    res[k] = im, px, py, put(F, k, im, px, py)
            except AssertionError as e: why = e; continue
            for k, (im, px, py, _) in res.items(): Image.fromarray(im).save(DIR + '%d_%d.png' % (f, k), optimize=True)
            info[str(f)] = {str(k): [px, py] for k, (_, px, py, _) in res.items()}; print(f, 'size %.2f' % shrink, {k: v[3] for k, v in res.items()}); break
        else: print(f, 'DOES NOT FIT', why)
    json.dump(info, open(DIR + 'titles.json', 'w'), indent=0, sort_keys=True)
if __name__ == '__main__' and sys.argv[1:2] == ['draw']: draw([a for a in sys.argv[2:] if a.endswith('.bin')], next(a for a in sys.argv[2:] if os.path.isdir(a)), {int(a) for a in sys.argv[2:] if a.isdigit()})
