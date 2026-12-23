"""Redraws lettering inside pictures in the style of the original letters, from palette indices alone.

learn()  reads a region: background index, outline layers from the outside in, and the fill colour of every row
draw()   English letters of the largest size that fits, with the same outline and the same fill"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from font import HERE

SS = 4                                  # drawn 4 times as large, then reduced


def unpack(b, stride, bpp):
    a = np.frombuffer(bytes(b[:len(b) // stride * stride]), 'u1').reshape(-1, stride)
    if bpp == 8: return a.copy()
    r = np.zeros((a.shape[0], stride * 2), 'u1'); r[:, 0::2] = a & 15; r[:, 1::2] = a >> 4; return r


def pack(a, bpp): return a.tobytes() if bpp == 8 else (a[:, 0::2] | a[:, 1::2] << 4).astype('u1').tobytes()


def mode(v): return int(np.bincount(v).argmax())


def grow(m, r):
    """m dilated by a disc of radius r"""
    n = int(np.ceil(r)); p = np.pad(m, n); o = np.zeros_like(p)
    for y in range(-n, n + 1):
        for x in range(-n, n + 1):
            if x * x + y * y <= r * r + .3: o |= np.roll(np.roll(p, y, 0), x, 1)
    return o[n:-n or None, n:-n or None]


def learn(a, bg=None, layers=None):
    """-> (background, [index of each outline layer], [fill index of each row])"""
    h, w = a.shape
    if bg is None: bg = mode(np.concatenate([a[0], a[-1], a[:, 0], a[:, -1]]))
    p = np.pad(a, 1, constant_values=bg); left = p != bg; O = []
    while left.any() and len(O) < (3 if layers is None else layers):
        edge = left & grow(~left, 1); v = p[edge]; m = mode(v); inner = p[left & ~edge]
        if layers is None and ((v == m).mean() < .55 or not len(inner) or (inner == m).mean() > .5): break
        O.append(m); left &= ~edge
    F = [None] * h; core = left[1:-1, 1:-1]
    for y in range(h):
        v = a[y][core[y]]; v = v[~np.isin(v, O)]
        if len(v): F[y] = mode(v)
    known = [y for y in range(h) if F[y] is not None]
    if not known: F = [O.pop()] * h if O else [bg] * h
    else: F = [F[min(known, key=lambda k: abs(k - y))] for y in range(h)]
    return bg, O, F


def shape(text, w, h, font, size=None, gap=0, align='c', squeeze=1.0, bold=0, tall=1.0):
    """boolean picture of the letters, SS times as large; the size is the largest one that fits into w x h"""
    path = os.path.join(HERE, font + '.ttf'); L = text.split('\n')
    def make(s):
        F = ImageFont.truetype(path, round(s * SS)); H = F.getbbox('HEpqgyj(')[3] - F.getbbox('H')[1] if any(c in 'gjpqy,()' for c in text) else F.getbbox('H')[3] - F.getbbox('H')[1]
        lh = (h - gap * (len(L) - 1)) / len(L); W = [F.getlength(t) * squeeze + bold * 2 * SS for t in L]; return F, H + bold * 2 * SS, lh, W
    s = size or 99; h0 = h; h = round(h / tall)
    while 1:
        F, H, lh, W = make(s)
        if size or H <= lh * SS + 1 and max(W) <= w * SS + 1: break
        s -= .25
    o = Image.new('L', (w * SS, h * SS), 0)
    for i, t in enumerate(L):
        n = Image.new('L', (int(F.getlength(t)) + 8 * SS, h * SS * 2), 0); top = F.getbbox('H')[1]
        ImageDraw.Draw(n).text((4 * SS, SS * 4 - top), t, font=F, fill=255, stroke_width=round(bold * SS))
        if squeeze != 1: n = n.resize((round(n.width * squeeze), n.height), Image.LANCZOS)
        x = {'c': (w * SS - W[i]) / 2, 'l': 0, 'r': w * SS - W[i]}[align]; y = i * (lh + gap) * SS + (lh * SS - H) / 2
        o.paste(255, (round(x - 4 * SS * squeeze + bold * SS), round(y - 4 * SS + bold * SS)), n)
    if tall != 1: o = o.crop((0, 0, w * SS, h * SS)).resize((w * SS, h0 * SS), Image.LANCZOS)
    return np.asarray(o), s


def reduce(m):
    h, w = m.shape; return m.reshape(h // SS, SS, w // SS, SS).mean((1, 3)) / 255


def draw(a, text, font='lilita-one', bg=None, layers=None, style=None, pad=0, mono=False, keep=None, **k):
    """the region a (indices) with its letters replaced by text"""
    h, w = a.shape; K = None
    if keep is not None:                                # the corners of a plate: index `keep` connected to the border
        K = np.zeros((h, w), bool); K[0] = K[-1] = K[:, 0] = K[:, -1] = True; K &= a == keep; n = 0
        while K.sum() != n: n = K.sum(); K = grow(K, 1) & (a == keep)
        src = a; a = np.where(K, mode(a[~K]) if bg is None else bg, a)
    B, O, F = style or learn(a, bg, layers); t = len(O) + pad
    if mono:
        L = text.split('\n'); lh = h / len(L); m = np.zeros((h, w), bool)
        if 'size' in k:                                 # another size: hinted black and white letters
            f = ImageFont.truetype(os.path.join(HERE, font + '.ttf'), k['size']); im = Image.new('1', (w, h), 0); d = ImageDraw.Draw(im); d.fontmode = '1'
            for i, q in enumerate(L): assert f.getlength(q) <= w - 2 * len(O) + 1, q; d.text((round((w - f.getlength(q)) / 2), round(i * lh + lh / 2 + k.get('drop', 0))), q, font=f, fill=1, anchor='lm')
            m = np.asarray(im); L = []
        import fftext                                   # else the 14 pixel letters of the text engine, without grey
        wid = lambda c: fftext.SPACE if c == ' ' else fftext.WID[c]; sp = k.get('space', 0)
        for i, q in enumerate(L):
            W = sum(wid(c) + sp for c in q) - sp; assert W <= w - 2 * len(O) + 1, (q, W, w); x = round({'c': (w - W) / 2, 'l': len(O), 'r': w - W - len(O)}[k.get('align', 'c')]); y = round(i * lh + (lh - 16) / 2) + k.get('drop', 0)
            for c in q:
                if c != ' ':
                    z = np.asarray(fftext.G[c][1]).astype(int)[:, :wid(c)] > k.get('cut', 105); X0 = max(0, -x); y0 = max(0, -y); y1 = min(16, h - y); m[y + y0:y + y1, x:x + z.shape[1]] |= z[y0:y1, :w - x]
                x += wid(c) + sp
    else:
        g, s = shape(text, w - 2 * t, h - 2 * t, font, **k); m = np.zeros((h, w), bool); c = np.zeros((h, w)); c[t:h - t, t:w - t] = reduce(g); m = c > .5
    o = np.full_like(a, B)
    for i in range(len(O)): o[grow(m, len(O) - i)] = O[i]
    for y in range(h): o[y][m[y]] = F[y]
    if K is not None: o[K] = src[K]
    return o


# ---- colour pictures (8 bits per pixel with a palette, or 4 bits with their 16 colours) ----
def rgb(p):
    p = np.asarray(p).astype(int); return np.stack([p & 31, p >> 5 & 31, p >> 10 & 31], -1) * 255 / 31


class Paint:
    """Edits a picture of palette indices in colour; only pixels touched are written back, as the nearest palette colour."""
    def __init__(self, a, pal, avoid=()):
        self.a = a; self.pal = np.asarray(pal); self.c = rgb(self.pal)[a]; self.touched = np.zeros(a.shape, bool)
        self.ok = np.array([i for i, v in enumerate(self.pal) if v and i not in avoid])

    def erase(self, box, mask, more=1, keep=None):
        """fills the masked pixels of box from their surroundings; keep = pixels that must not feed the fill"""
        x, y, w, h = box; s = np.s_[y:y + h, x:x + w]; c = self.c[s].copy(); m = grow(mask, more) if more else mask.copy()
        good = ~m if keep is None else ~m & ~keep; f = np.where(good[..., None], c, 0.); n = good.astype(float); lev = [(f, n)]
        while min(n.shape) > 1:                         # push-pull: averages at coarser and coarser scales
            H, W = (n.shape[0] + 1) // 2 * 2, (n.shape[1] + 1) // 2 * 2; f = np.pad(f, ((0, H - f.shape[0]), (0, W - f.shape[1]), (0, 0))); n = np.pad(n, ((0, H - n.shape[0]), (0, W - n.shape[1])))
            f = f.reshape(H // 2, 2, W // 2, 2, 3).sum((1, 3)); n = n.reshape(H // 2, 2, W // 2, 2).sum((1, 3)); k = np.where(n > 0, np.minimum(n, 1) / np.maximum(n, 1e-9), 0); f = f * k[..., None]; n = n * k; lev.append((f, n))
        v = lev[-1][0] / np.maximum(lev[-1][1], 1e-9)[..., None]
        for f, n in lev[-2::-1]:
            v = v.repeat(2, 0).repeat(2, 1)[:n.shape[0], :n.shape[1]]; n = np.minimum(n, 1)[..., None]; v = f + v * (1 - n)
        g = np.where(good[..., None], c, v)
        for _ in range(60):                             # smooth the filled part
            p = np.pad(g, ((1, 1), (1, 1), (0, 0)), 'edge'); q = (p[:-2, 1:-1] + p[2:, 1:-1] + 2 * p[1:-1, :-2] + 2 * p[1:-1, 2:]) / 6; g = np.where(good[..., None], c, q)
        out = np.where(m[..., None], g, c); self.c[s] = out; self.touched[s] |= m

    def layer(self, text, font, size, cx, cy, angle=0, fill=((255, 255, 255), (200, 235, 255)), lines=((1.6, (0, 0, 0), (16, 72, 200)),), pitch=.9, dx=(), squeeze=1.0, tall=1.0):
        """-> (colour, alpha) of the whole picture's size: text centred on (cx, cy); lines = outlines from the innermost, (radius, colour at the top, colour at the bottom)"""
        H, W = self.a.shape; S = SS; T = text.split('\n'); f = ImageFont.truetype(os.path.join(HERE, font + '.ttf'), size * S); R = max([l[0] for l in lines] + [0]); pit = pitch * size
        w = int(max(f.getlength(t) for t in T) * squeeze / S + 2 * R + 40); h = int(pit * len(T) + size + 2 * R + 40); im = Image.new('L', (w * S, h * S), 0); mid = (f.getbbox('H')[1] + f.getbbox('H')[3]) / 2
        for i, t in enumerate(T):
            L = f.getlength(t); g = Image.new('L', (int(L) + 20 * S, h * S), 0); ImageDraw.Draw(g).text((10 * S, h * S / 2 + (i - (len(T) - 1) / 2) * pit * S - mid), t, font=f, fill=255)
            if squeeze != 1: g = g.resize((int(g.width * squeeze), g.height), Image.LANCZOS)
            im.paste(255, (int(w * S / 2 - g.width / 2 + (dx[i] if dx else 0) * S), 0), g)
        if tall != 1: z = im.resize((im.width, round(im.height * tall)), Image.LANCZOS); im = z.crop((0, (z.height - h * S) // 2, im.width, (z.height - h * S) // 2 + h * S))
        im = im.rotate(angle, Image.BICUBIC); big = Image.new('L', (W * S, H * S), 0); big.paste(im, (round((cx - w / 2) * S), round((cy - h / 2) * S)))
        X0, Y0 = max(0, int(cx - w / 2)), max(0, int(cy - h / 2)); X1, Y1 = min(W, X0 + w + 2), min(H, Y0 + h + 2); m = np.asarray(big.crop((X0 * S, Y0 * S, X1 * S, Y1 * S))) > 127
        ys = np.arange(Y0, Y1) + .5; half = (pit * (len(T) - 1) + size * .72) / 2 * tall; t = np.clip((ys - (cy - half)) / (2 * half), 0, 1)[:, None, None]
        col = np.zeros((Y1 - Y0, X1 - X0, 3)); al = np.zeros((Y1 - Y0, X1 - X0)); shape_ = lambda q: q.reshape(Y1 - Y0, S, X1 - X0, S).mean((1, 3))
        for r, top, bot in sorted(lines, key=lambda l: -l[0]):
            c = np.array(top) * (1 - t) + np.array(bot) * t; k = shape_(dilate(m, r * S))[..., None]; col = col * (1 - k) + c * k; al = al * (1 - k[..., 0]) + k[..., 0]
        c = np.array(fill[0]) * (1 - t) + np.array(fill[1]) * t; k = shape_(m)[..., None]; col = col * (1 - k) + c * k; al = al * (1 - k[..., 0]) + k[..., 0]
        C = np.zeros((H, W, 3)); A = np.zeros((H, W)); C[Y0:Y1, X0:X1] = col; A[Y0:Y1, X0:X1] = al; return C, A

    def put(self, layer, clip=None, shade=None, hard=False):
        """composites a layer (premultiplied colour, alpha); clip = box; shade = picture of factors for the letters' colour; hard = no half-transparent pixels over index 0"""
        C, A = layer; A = A.copy(); m = np.ones(A.shape, bool)
        if clip: m[:] = False; m[clip[1]:clip[1] + clip[3], clip[0]:clip[0] + clip[2]] = True
        A[~m] = 0; empty = (self.pal[self.a] == 0) & ~self.touched
        if shade is not None: C = C * shade[..., None]
        out = C + self.c * (1 - A[..., None]) if not hard else np.where(empty[..., None], C / np.maximum(A, 1e-6)[..., None], C + self.c * (1 - A[..., None]))
        t = (A > .02) & (~empty | (A >= .5)); self.c[t] = out[t]; self.touched |= t

    def done(self):
        y, x = np.nonzero(self.touched); q = self.c[y, x]; P = rgb(self.pal)[self.ok]; r = np.empty(len(q), int)
        for i in range(0, len(q), 4096): d = q[i:i + 4096, None] - P[None]; r[i:i + 4096] = self.ok[(d * d * [2, 4, 3]).sum(-1).argmin(1)]
        self.a[y, x] = r; return self.a


def dilate(m, r):
    """disc dilation by distance, row by row (quick for large r)"""
    o = m.copy(); n = int(r)
    for dy in range(-n, n + 1):
        w = int((r * r - dy * dy) ** .5); s = np.zeros_like(m)
        if dy >= 0: s[dy:] = m[:m.shape[0] - dy]
        else: s[:dy] = m[-dy:]
        if w:
            c = np.pad(np.cumsum(s, 1, dtype=int), ((0, 0), (w + 1, w)), 'edge'); c[:, :w + 1] = 0; s = c[:, 2 * w + 1:] - c[:, :-2 * w - 1] > 0
        o |= s
    return o


def jelly(mask, dark=(200, 25, 45), body=(224, 48, 62), light=(255, 170, 160), shine=(255, 255, 255), fat=5.0):
    """colours of glossy, swollen letters lit from the upper left; mask is SS times as large, the result too"""
    d = np.zeros(mask.shape); m = mask.copy(); n = int(fat * SS)
    for i in range(n):                                  # distance to the edge, up to `fat` pixels
        d += m; m = m & ~grow(~m, 1)
    r = np.clip(d / n, 0, 1); h = np.sqrt(np.clip(1 - (1 - r) ** 2, 0, 1)) * fat * SS
    for _ in range(10): h = (np.roll(h, 1, 0) + np.roll(h, -1, 0) + np.roll(h, 1, 1) + np.roll(h, -1, 1) + 2 * h) / 6
    gy, gx = np.gradient(h); q = 1 / np.sqrt(gx * gx + gy * gy + .35); N = np.stack([-gx * q, -gy * q, q * .6], -1); lit = lambda x, y, z: np.clip((N * (np.array([x, y, z]) / (x * x + y * y + z * z) ** .5)).sum(-1), 0, 1)
    a = lit(-.6, -.65, .5); b = lit(.7, .55, .45); c = np.array(body, float)[None, None] * np.ones(mask.shape + (1,)); f = lambda c, k, t: c * (1 - t[..., None]) + np.array(k, float) * t[..., None]
    c = f(c, dark, np.clip(lit(.6, -.2, .2) * .9, 0, 1)); c = f(c, light, np.clip(a * 2.2 - 1.0, 0, 1) * .8); c = f(c, shine, np.clip(a * 7 - 5.7, 0, 1)); c = f(c, light, np.clip(b * 6 - 5.0, 0, 1) * .7); return c


def glyph(im, ch, font, x0, x1, y0, y1, bold=0.):
    """draws one letter (or word) into the boolean picture im (SS times as large) so that its ink fills the box exactly"""
    f = ImageFont.truetype(os.path.join(HERE, font + '.ttf'), 400); b = f.getbbox(ch, stroke_width=round(bold * 400)); g = Image.new('L', (b[2] - b[0], b[3] - b[1]), 0)
    ImageDraw.Draw(g).text((-b[0], -b[1]), ch, font=f, fill=255, stroke_width=round(bold * 400)); g = np.asarray(g.resize((round((x1 - x0) * SS), round((y1 - y0) * SS)), Image.LANCZOS)) > 127
    y, x = round(y0 * SS), round(x0 * SS); im[y:y + g.shape[0], x:x + g.shape[1]] |= g
