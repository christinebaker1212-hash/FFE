"""Lettering in the pictures of battle effects (directory 13).

An effect file starts with a table of its parts. Picture parts begin at a sector: u32 a, u32 b; at a: u32 t, u32 n and
n rectangles (x, y, w, h) in VRAM words; at b: the rectangle of the palettes, then the palettes; the pictures follow
at part + t, row by row. Where a part ends inside the pictures, filler 55 runs to the end of the sector and the rest
starts in the next one. Files 226 and a few others also have a part of plain 64 x 256 word pages without a header.

apply(file id, contents) -> new contents (same size) or None.
`python3 effects.py draw JP_DISC.bin FONTDIR` draws the pictures in assets/ff9/pics/effects again (needs scipy).

What is there: 黙 ("silence") in the two effects of that kind, sixteen bubbles with one letter each that spell
りょうたろうたかはしはてんさいだ (a developer's joke), and placeholders with handwritten notes, most of which the game
paints over with a copy of the screen before anybody sees them."""
import os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont
DIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'ff9', 'pics', 'effects') + os.sep
# name: (bytes per pixel, .5 = 4 bits, x, y, w, h in pixels, files); x and y count from the first word of the picture's first page
ART = {
 'silence_white': (.5, 448, 256, 112, 112, {42: 0}), 'silence_glow': (.5, 532, 256, 112, 112, {42: 0}), 'silence_shade': (1, 476, 256, 112, 112, {42: 0}),
 'silence2_glow': (.5, 736, 256, 128, 128, {127: 0}), 'silence2_white': (.5, 736, 384, 128, 128, {127: 0}), 'silence_stone': (1, 448, 256, 256, 256, {127: 0}),
 'bubbles': (1, 448, 256, 256, 256, {35: 0}),
 'target64': (2, 448, 448, 64, 64, {79: 0}), 'target128': (2, 640, 336, 64, 128, {87: 0, 129: 0}), 'trust': (2, 640, 448, 64, 64, {127: 0}),
 'toshie': (2, 576, 448, 64, 64, {134: 0, 143: 0}), 'rie': (2, 512, 448, 64, 64, {251: 1, 378: 0}), 'directions': (2, 736, 448, 64, 64, {381: 8, 447: 2}),
 'dummy59': (1, 448, 256, 128, 128, {59: 0}), 'dummy179': (.5, 448, 256, 256, 256, {179: 0}), 'dummy406': (.5, 448, 256, 256, 256, {406: 0}),
 'dummy186': (1, 576, 256, 240, 256, {186: 0}), 'dummy437': (.5, 448, 256, 256, 150, {437: 0}), 'dummy226': (2, 0, 128, 128, 128, {226: 0x40800})}
FILES = {f for a in ART.values() for f in a[5]}

def part(x, o, n):
    """bytes of picture data from o up to the filler that ends this part; n if it does not end before"""
    b = (o + 0x7ff) & ~0x7ff
    while b < min(o + n + 0x800, len(x)):
        if x[b - 4:b] == b'UUUU':
            e = b
            while x[e - 1] == 0x55: e -= 1
            r = o + (e - o + 127) // 128 * 128
            if r - e <= 8 and r < b and r - o < n: return r - o
        b += 0x800
    return n
def sections(x):
    out = []
    for s in range(0, len(x) - 0x800, 0x800):
        a, b = struct.unpack_from('<2I', x, s)
        if not (8 <= a <= 0x200 and a % 4 == 0 and a + 8 <= b <= a + 0x60): continue
        t, n = struct.unpack_from('<2I', x, s + a)
        if not (0 < n <= 24 and t < 0x4000): continue
        r = [struct.unpack_from('<4H', x, s + a + 8 + 8 * k) for k in range(n)]; todo = sum(w * h * 2 for _, _, w, h in r)
        if any(not 0 < w <= 64 or not 0 < h <= 256 or X > 1023 or Y > 511 for X, Y, w, h in r) or s + t + todo > len(x): continue
        o = s + t; left = part(x, o, todo); L = []
        for X, Y, w, h in r:
            while h:
                k = min(h, left // (w * 2))
                if k: L.append((X, Y, w, k, o)); o += w * k * 2; left -= w * k * 2; todo -= w * k * 2; Y += k; h -= k
                if h: o = (o + 0x7ff) & ~0x7ff; left = part(x, o, todo)
        out.append(L)
    return out
def places(x, where):
    """file offset of every VRAM word"""
    at = np.full((512, 1024), -1, 'i4'); L = sections(x)[where] if where < 100 else [(64 * p, 0, 64, 256, where + 0x8000 * p) for p in range(4)]
    for X, Y, w, h, o in L: at[Y:Y + h, X:X + w] = (o + 2 * np.arange(w * h)).reshape(h, w)
    return at
def spot(x, name, f):
    size, X, Y, w, h, F = ART[name]; at = places(x, F[f])[Y:Y + h, X:X + int(w * size / 2)]; assert at.shape == (h, w * size / 2) and (at >= 0).all(), name; return at
def words(name):
    a = np.array(Image.open(DIR + name + '.png')).astype('i4')
    if ART[name][0] == .5: a = (a + 8) // 17; a = a[:, ::2] | a[:, 1::2] << 4       # the grey pictures hold 17 x the colour number
    if ART[name][0] < 2: return a[:, ::2] | a[:, 1::2] << 8
    a >>= 3; return a[..., 0] | a[..., 1] << 5 | a[..., 2] << 10
def apply(f, x):
    x = bytearray(x); done = 0
    for name, (size, _, _, _, _, F) in ART.items():
        if f not in F: continue
        at = spot(x, name, f); new = words(name); b = np.frombuffer(x, 'u1').copy()
        if size == 2: new = new | (b[at + 1].astype('i4') & 128) << 8
        b[at] = new & 255; b[at + 1] = new >> 8; x = bytearray(b.tobytes()); done = 1
    return bytes(x) if done else None

def old(x, name, f):
    at = spot(x, name, f); b = np.frombuffer(bytes(x), 'u1'); lo = b[at].astype('i4'); hi = b[at + 1].astype('i4')
    if ART[name][0] == .5: return np.stack([lo & 15, lo >> 4, hi & 15, hi >> 4], -1).reshape(at.shape[0], -1).astype('u1') * 17
    if ART[name][0] == 1: return np.stack([lo, hi], -1).reshape(at.shape[0], -1).astype('u1')
    c = lo | hi << 8; return (np.stack([c & 31, c >> 5 & 31, c >> 10 & 31], -1) << 3).astype('u1')
def draw(disc, fonts):
    from scipy.ndimage import gaussian_filter, binary_dilation
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import img
    d = img.FF9Disc(disc); get = lambda f: bytes(d.file(13, f)); put = lambda n, a: Image.fromarray(np.clip(a, 0, 255).astype('u1')).save(DIR + n + '.png')
    face = lambda n, s, w=400: ImageFont.truetype('%s/%s-5.3.1/package/files/%s-latin-%d-normal.woff' % (fonts, n, n, w), s)
    def word(t, F, w, h):
        """a word stretched to w x h, 0..1"""
        b = F.getbbox(t); im = Image.new('L', (b[2] - b[0], b[3] - b[1])); ImageDraw.Draw(im).text((-b[0], -b[1]), t, font=F, fill=255); return np.array(im.resize((w, h), Image.LANCZOS)) / 255.
    def centred(a, H, W, dy=0): o = np.zeros((H, W)); y = (H - a.shape[0]) // 2 + dy; x = (W - a.shape[1]) // 2; o[y:y + a.shape[0], x:x + a.shape[1]] = a; return o
    def lines(size, L, z=8):
        """handwriting: (x, y of the middle, text, size, slope), drawn large and made smaller, 0..1"""
        w, h = size; o = np.zeros((h, w))
        for x, y, t, s, slope in L:
            im = Image.new('L', (w * z, h * z)); ImageDraw.Draw(im).text((x * z, y * z), t, font=face('kalam', s * z), fill=255, anchor='mm'); im = im.rotate(slope, Image.BICUBIC, center=(x * z, y * z)); o = np.maximum(o, np.array(im.resize((w, h), Image.LANCZOS)) / 255.)
        return o
    def heal(a, hole, seed=1):
        """fill the hole with pieces from the rest of the picture, from its edge inwards"""
        a = a.astype('f4').copy(); hole = hole.copy(); R = np.random.default_rng(seed); r = 5; H, W = hole.shape; p = np.pad(a, r, mode='reflect'); q = np.pad(hole, r, constant_values=False); clean = ~binary_dilation(hole, iterations=r + 3); cy, cx = np.nonzero(clean[r:H - r, r:W - r]); cy += r; cx += r
        while q.any():
            k = np.argwhere(q & ~(np.roll(q, 1, 0) & np.roll(q, -1, 0) & np.roll(q, 1, 1) & np.roll(q, -1, 1))); y, x = k[R.integers(len(k))]
            box = np.s_[y - r:y + r + 1, x - r:x + r + 1]
            if p[box].shape != (2 * r + 1, 2 * r + 1): y = min(max(y, r), H + r - 1); x = min(max(x, r), W + r - 1); box = np.s_[y - r:y + r + 1, x - r:x + r + 1]
            know = ~q[box]; n = R.integers(len(cy), size=600); near = np.hypot(cy[n] - (y - r), cx[n] - (x - r)); best = None
            for j in n[np.argsort(near)[:300]]:
                c = p[cy[j]:cy[j] + 2 * r + 1, cx[j]:cx[j] + 2 * r + 1]; e = ((c - p[box])[know] ** 2).mean() if know.any() else 0
                if best is None or e < best[0]: best = e, c
            m = q[box]; z = p[box].copy(); z[m] = best[1][m]; p[box] = z; q[box] = False
        return p[r:-r, r:-r]
    M = face('merienda', 400, 900)
    def spaced(t, F, w, h, gap):
        """a word with extra space between the letters (gap = share of the letter height)"""
        W = 0; H = F.getbbox('E')[3] - F.getbbox('E')[1]; L = []
        for c in t: b = F.getbbox(c); L.append((W - b[0], c)); W += b[2] - b[0] + int(H * gap)
        im = Image.new('L', (W - int(H * gap), H + H // 10)); y = -F.getbbox('E')[1] + H // 20
        for x, c in L: ImageDraw.Draw(im).text((x, y), c, font=F, fill=255)
        return np.array(im.resize((w, h), Image.LANCZOS)) / 255.
    # the word for 黙: white letters, their glow and their shade
    for n, W, w, h in (('silence', 112, 108, 46), ('silence2', 128, 122, 52)):
        a = centred(spaced('SILENCE', M, w, h, .16), W, W); put(n + '_white', a * 255); g = np.clip(gaussian_filter(a, 1.9) * 1.5, 0, 1); put(n + '_glow', g * (1 - a) * 235)
    put('silence_shade', 255 * (1 - np.clip(gaussian_filter(centred(spaced('SILENCE', M, 108, 46, .16), 112, 112), 3) * 1.8, 0, 1)))
    # the word cut into stone
    a = old(get(127), 'silence_stone', 127).astype('f4'); m = np.abs(a - 82) < 2; near = sum(np.roll(m, s, (0, 1)) for s in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= 3; m = binary_dilation(m & near, iterations=8); m[:40] = m[226:] = False; stone = heal(a, m)
    w = centred(spaced('SILENCE', M, 196, 84, .16), 256, 256, 6); hi = np.clip(np.roll(w, (2, 2), (0, 1)) - w, 0, 1); lo = np.clip(np.roll(w, (-3, -3), (0, 1)) - w, 0, 1); s = stone * (1 - lo * .85); s = s * (1 - hi) + 255 * hi; put('silence_stone', s * (1 - w) + 82 * w)
    # bubbles
    a = old(get(35), 'bubbles', 35).astype('f4'); c = a.reshape(4, 64, 4, 64).transpose(0, 2, 1, 3).reshape(16, 64, 64); base = np.median(c, 0); o = []
    for k, t in enumerate('R y o ta r o Ta ka ha shi is a ge ni us !'.split()):
        z = Image.new('L', (512, 512)); s = 256 if len(t) < 3 else 208; ImageDraw.Draw(z).text((262 + (k % 3 - 1) * 12, 268 + (k % 2) * 16), t, font=face('kalam', s), fill=255, anchor='mm'); z = z.rotate((k * 7 % 5 - 2) * 4, Image.BICUBIC); z = gaussian_filter(np.array(z.resize((64, 64), Image.LANCZOS)) / 255., .7); o.append(base + np.clip(z * 1.25, 0, 1) * 62 * (base > 0))
    put('bubbles', np.array(o).reshape(4, 4, 64, 64).transpose(0, 2, 1, 3).reshape(256, 256))
    # notes on white
    def ink(a, m, c): return a * (1 - m[..., None]) + np.array(c) * m[..., None]
    white = np.full((64, 64, 3), 248.); up = [('U', 0, 0), ('p', 1, 0), ('D', 0, 1), ('n', 1, 1)]
    a = old(get(79), 'target64', 79).astype('f4')
    for y0, y1, x0, x1 in ((1, 16, 7, 18), (0, 15, 44, 56), (50, 64, 9, 23), (51, 64, 44, 57)): a[y0:y1, x0:x1] = 248
    put('target64', ink(a, lines((64, 64), [(12 + 38 * x, 9 + 48 * y, t, 15, 0) for t, x, y in up]), (0, 0, 0)))
    a = old(get(87), 'target128', 87).astype('f4')
    for y0, y1, x0, x1 in ((2, 30, 6, 17), (0, 27, 43, 56), (106, 126, 8, 22), (106, 127, 42, 54)): a[y0:y1, x0:x1] = 248
    m = lines((128, 128), [(24 + 76 * x, 16 + 100 * y, t, 28, 0) for t, x, y in up]).reshape(128, 64, 2).mean(-1); put('target128', ink(a, m, (0, 0, 0)))
    put('trust', ink(white, lines((64, 64), [(31, 20, 'Trust', 22, 0), (31, 45, 'me!', 22, 0)]), (70, 70, 70)))
    put('toshie', ink(white, lines((64, 64), [(31, 9, 'Toshie, when', 11, 0), (31, 24, "I'm back in", 11, 0), (31, 39, "Japan, it's", 11, 0), (31, 54, 'a date!', 12, 0)]), (0, 0, 0)))
    put('rie', ink(white, lines((64, 64), [(24, 14, 'I love', 17, 0), (36, 32, 'you,', 17, 0), (32, 51, 'Rie-pyon!', 14, 0)]), (0, 0, 0)))
    put('directions', ink(white, lines((64, 64), [(31, 8, 'Up', 15, 0), (13, 33, 'Left', 14, 0), (49, 33, 'Right', 13, 0), (31, 56, 'Down', 14, 0)]), (0, 0, 0)))
    # "dummy" scrawled over a texture
    a = np.full((128, 128), 0xE4); a[lines((128, 128), [(64, 64, 'dummy', 40, 12)]) > .5] = int(np.median((lambda z: z[z < 0x60])(old(get(59), 'dummy59', 59)))); put('dummy59', a)
    for f, z in ((179, 38), (406, 44)):                       # the right half is the same texture without the writing
        n = 'dummy%d' % f; a = old(get(f), n, f).astype('f4'); a[:, :128] = a[:, 128:]
        for y, v in ((64, 255), (192, 204 if f == 179 else 255)):
            m = lines((256, 256), [(62, y, 'dummy', z, 50)]); m = np.clip(gaussian_filter(m, .8) * 2.2, 0, 1) if f == 406 else m; a = a * (1 - m) + v * m
        put(n, a)
    a = old(get(186), 'dummy186', 186).astype('f4'); v = int(np.bincount(a[100:, :112].astype(int).ravel())[30:60].argmax() + 30)
    for x0, x1 in ((0, 112), (128, 240)):
        z = a[:, x0:x1]; b = gaussian_filter(z, 1.); m = (z == v) & (sum(np.roll(z == v, s, (0, 1)) for s in ((1, 0), (-1, 0), (0, 1), (0, -1))) >= 2); m[:108] = False; z = heal(z, binary_dilation(m, iterations=2)); z[lines((112, 256), [(56, 165, 'dummy', 35, -20)]) > .45] = v; a[:, x0:x1] = z
    put('dummy186', a)
    a = old(get(437), 'dummy437', 437).astype('f4'); a[84:] = 0
    im = Image.new('L', (2560, 660)); ImageDraw.Draw(im).text((1200, 330), 'Dummy~~', font=face('titan-one', 460), fill=255, anchor='mm'); im = im.transform(im.size, Image.AFFINE, (1, .25, -80, 0, 1, 0), Image.BICUBIC); a[84:150] = np.array(im.resize((256, 66), Image.LANCZOS)); put('dummy437', a)
    a = old(get(226), 'dummy226', 226).astype('f4'); put('dummy226', ink(np.zeros_like(a) + a[0, 0], gaussian_filter(lines((128, 128), [(64, 62, 'dummy', 42, 15)]), 1), a[91, 53]))
if __name__ == '__main__' and sys.argv[1:2] == ['draw']: draw(*sys.argv[2:4])
