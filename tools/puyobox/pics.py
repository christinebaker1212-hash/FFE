"""Pictures with Japanese lettering, redrawn in English (script/puyobox/pics.json).

Every function below redraws one picture; it is applied to each archive member that holds exactly this picture
(several programs carry copies), and gets the picture as an array of palette indices."""
import hashlib, importlib, os, struct
import numpy as np
import fftext, lettering as L
from common import rows

PICS = []; TEXT = {}
ARCHIVES = ['FIL_GRP.VDD', 'GOCHA1/TUU_GRP.VDD', 'GOCHA2/GOTY_GRP.VDD', 'HORI2/HORI2GRP.VDD', 'HORI4/HORI4GRP.VDD', 'KOUSIKI/KOU_GRP.VDD', 'MINPUYO/MIN_GRP.VDD',
            'PCOMI/PC1_GRP.VDD', 'PUYO1/PP1_GRP.VDD', 'PUYO2/PP2_GRP.VDD', 'QUEST/RPG_GRP.VDD']


def pic(arc, name, stride, bpp=4):
    """marks the function that redraws member `name` of archive `arc` (and every identical copy)"""
    def f(fn): PICS.append((arc, name, stride, bpp, fn)); return fn
    return f


def T(key): return TEXT[key]['en']
def pal(*w): return np.array(w, 'u2')


class Source:
    """palettes read from the original programs"""
    def __init__(s, C): s.C = C
    def pal(s, exe, off, n=256):
        d = s.C.D.get('SLPS_031.14' if exe == 'SLPS' else '%s/%s.EXE' % (exe, exe)); return np.frombuffer(d, '<u2', n, off)


def squeeze(text, font, size, w, most=.92):
    """horizontal factor that fits the letters into w pixels"""
    f = L.ImageFont.truetype(os.path.join(L.HERE, font + '.ttf'), size * 8); return min(most, w * 8 / max(f.getlength(t) for t in text.split('\n')))


def width(s): return sum(fftext.SPACE if c == ' ' else fftext.WID[c] for c in s)


def small(a, text, x, y, w, align='l', h=16, clear=True):
    """a line in the 14 pixel font with its outline (values 1, 2..13) in an array of 4 bit values"""
    n = width(text); assert n <= w, (text, n, w); x0 = x; x += {'l': 0, 'c': (w - n) // 2, 'r': w - n}[align]
    if clear: a[y:y + h, x0:x0 + w] = 0
    d = bytearray(16 * 512)
    for c in text:
        if c != ' ': fftext.draw(d, 512, c, x, 0)
        x += fftext.SPACE if c == ' ' else fftext.WID[c]
    g = L.unpack(d, 512, 4)[:h]; k = g[:, x0:x0 + w]; a[y:y + h, x0:x0 + w][k > 0] = k[k > 0]


# ---- main menu ----
ORANGE = lambda c: (c[..., 0] > c[..., 2] + 40) & (c[..., 1] > .55 * c[..., 0]) & (c[..., 1] < c[..., 0])


@pic('FIL_GRP.VDD', 'MMENU', 640, 8)
def mmenu(a, S):
    """the shelf with six boards, the six cubes that pop out of it, and pieces of the shelf in the cubes' shadows"""
    P = L.Paint(a, S.pal('SLPS', 0x1aff8))
    def sub(b): return P.c[b[1]:b[1] + b[3], b[0]:b[0] + b[2]]
    def letters(b): c = sub(b); return (c[..., 2] > c[..., 0] - 45) | (c.max(-1) < 95)
    boards = dict(pp=(52, 38, 64, 48), pt=(126, 38, 64, 48), op=(200, 59, 38, 28), kou=(74, 104, 64, 46), box=(146, 104, 64, 46), com=(219, 104, 64, 46))
    text = dict(pp=(21.5, 85, 63, (-7, 7)), pt=(22.5, 157, 63, (-7, 9)), op=(11.5, 219.5, 73, ()), kou=(18, 106, 127, (-2, 5)), box=(22.5, 178, 127, (-4, 3)), com=(21, 251, 127, (-5, 3)))
    cubes = [('pp', (324, 14, 70, 50), 358, 39), ('pt', (323, 102, 70, 54), 359, 129), ('com', (329, 194, 72, 50), 364, 219), ('kou', (425, 12, 70, 48), 459, 35), ('box', (522, 10, 66, 50), 555, 35), ('op', (430, 83, 44, 34), 451, 99),
             ('pp', (5, 199, 66, 48), 38, 223), ('pt', (84, 190, 66, 52), 117, 215), ('kou', (158, 196, 68, 48), 190, 219), ('op', (266, 194, 39, 30), 285, 210), ('box', (436, 130, 64, 52), 468, 155), ('com', (441, 195, 66, 50), 474, 221)]
    pieces = [(320, 0, 88, 96, 40, 25, 'pp'), (320, 96, 88, 88, 120, 33, 'pt'), (320, 184, 104, 72, 208, 97, 'com'), (416, 0, 96, 72, 64, 97, 'kou'), (512, 0, 96, 72, 136, 97, 'box')]
    def layer(n, cx, cy, k=1.): s, _, _, dx = text[n]; return P.layer(T('MMENU:' + n), 'baloo-2-800', s * k, cx, cy, 8, dx=[d * k for d in dx], pitch=.8, squeeze=.92)
    for b in boards.values(): P.erase(b, letters(b))
    clean = P.c.copy(); lum = lambda q: q.sum(-1) / 765
    for x, y, w, h, bx, by, own in pieces:
        for n, (X, Y, W, H) in boards.items():
            x0, y0, x1, y1 = max(X - 1, bx), max(Y, by), min(X + W + 1, bx + w), min(Y + H, by + h)
            if n == own or x1 - x0 < 2 or y1 - y0 < 2 or ORANGE(sub(b := (x + x0 - bx, y + y0 - by, x1 - x0, y1 - y0))).mean() < .2: continue
            c = sub(b); green = (c[..., 1] > c[..., 0] * 1.2) & (c[..., 1] > c[..., 2]); m = letters(b) & ~green; z = np.s_[b[1]:b[1] + b[3], b[0]:b[0] + b[2]]
            if m.any(): P.erase(b, m, 1, green)
            s = np.ones(a.shape); s[z] = np.clip(lum(P.c[z]) / np.maximum(lum(clean[y0:y1, x0:x1]), .05), .5, 1); k = np.zeros(a.shape, bool); k[z] = ORANGE(P.c[z])
            C, A = layer(n, text[n][1] - bx + x, text[n][2] - by + y); P.put((C * k[..., None], A * k), b, s)
    for n in boards: P.put(layer(n, *text[n][1:3]))
    for n, b, cx, cy in cubes:
        c = sub(b); P.erase(b, letters(b) & ~((c[..., 1] > c[..., 0] * 1.2) & (c[..., 1] > c[..., 2] * 1.15))); P.put(layer(n, cx, cy, 1.05))
    return P.done()


@pic('FIL_GRP.VDD', 'MM_SPR', 512)
def mm_spr(a, S):
    """the sentences under the main menu (centred, 256 wide) and in the speech bubble of the BOX menu (two lines of 208)"""
    for i in range(6): small(a, T('MM_SPR:main%d' % i), 512, i * 16, 256, 'c')
    for k, x, n in (('sign', 512, 4), ('mode', 768, 8)):
        for i in range(n):
            y = i * 32 + (128 if k == 'sign' else 0); t = T('MM_SPR:%s%d' % (k, i)).split('\n'); assert len(t) <= 2
            for j in range(2): small(a, t[j] if j < len(t) else '', x, y + 16 * j, 208)
    return a


@pic('FIL_GRP.VDD', 'BOXPARTS', 256, 8)
def boxparts(a, S):
    P = L.Paint(a, S.pal('SLPS', 0x1bac0)); W = ((1.5, (30, 20, 10), (30, 20, 10)),); near = L.grow(P.pal[a] == 0, 2.4)
    def wipe(b, green=False):
        c = P.c[b[1]:b[1] + b[3], b[0]:b[0] + b[2]]; m = (c.max(-1) < 110) | (c[..., 2] > 170) | (c[..., 2] > c[..., 0] - 30) | (c[..., 1] > c[..., 0] - 5 if green else False)
        P.erase(b, m & ~near[b[1]:b[1] + b[3], b[0]:b[0] + b[2]])
    wipe((12, 4, 56, 27), True); P.put(P.layer(T('BOXPARTS:title'), 'baloo-2-800', 27, 40, 15, 0, ((150, 220, 60), (30, 130, 20)), ((1.6, (30, 40, 10), (20, 40, 10)),), squeeze=.86))
    for k, b, cx, cy, r in (('one', (44, 39, 58, 17), 72, 48, 0), ('one', (18, 211, 60, 17), 47, 220, 0), ('two', (40, 62, 58, 17), 69, 71, 0), ('two', (26, 234, 58, 17), 55, 243, 0),
                            ('all', (34, 87, 56, 17), 62, 95, 3), ('all', (151, 203, 57, 20), 181, 214, 3), ('rank', (34, 115, 74, 16), 71, 121, -3), ('rank', (144, 235, 74, 16), 181, 242, -3)):
        wipe(b); P.put(P.layer(T('BOXPARTS:' + k), 'baloo-2-800', 16.5 if r == 0 else 15, cx, cy, r, ((255, 255, 255), (255, 255, 255)), W))
    return P.done()


@pic('FIL_GRP.VDD', 'BOXCUBE', 128, 8)
def boxcube(a, S):
    P = L.Paint(a, S.pal('SLPS', 0x1b834)); o = P.c.copy(); base = a.copy()
    for i, k in enumerate('jumble quest endless dig bomb - training'.split()):
        if k == '-': continue
        x, y = i % 2 * 64, i // 2 * 48; x = 0 if k == 'training' else x; y = 144 if k == 'training' else y; w = 80 if k == 'training' else 64; cx = x + (40 if k == 'training' else 32)
        b = (x, y + 13, w, 20); c = P.c[y:y + 48, x:x + w]; idx = base[y:y + 48, x:x + w]
        # the cube's outline is the hexagon that the clear rows above and below show; letters stick out of it on both sides
        hx = np.zeros((48, w), bool); L0, R0 = cx - x - 27, cx - x + 27
        hx[:, L0:R0] = True; z = c[13:33]; m = (z.max(-1) < 90) | (z.min(-1) > 150) | (z.max(-1) - z.min(-1) < 70)
        out = ~hx[13:33]; m &= ~out; P.erase(b, m)
        q = P.a[y + 13:y + 33, x:x + w]; q[out] = 0; P.c[y + 13:y + 33, x:x + w][out] = 0; P.touched[y + 13:y + 33, x:x + w][out] = False
        for e in (L0 - 1, R0): q[:, e] = base[y + 11, x + e]; P.c[y + 13:y + 33, x + e] = L.rgb(P.pal)[base[y + 11, x + e]]
        P.put(P.layer(T('BOXCUBE:' + k), 'baloo-2-800', float(TEXT['BOXCUBE:' + k].get('size', 15)), cx, y + 23, 0, ((255, 255, 255), (255, 255, 255)), ((1.5, (20, 20, 20), (20, 20, 20)),), pitch=.75), hard=True)
    return P.done()


@pic('FIL_GRP.VDD', 'RANK_S', 128)
def rank_s(a, S):
    """names of the modes and courses on the ranking board"""
    A = a.copy(); one = lambda p: L.Paint(a, p); out = ((1.7, (24, 16, 16), (24, 16, 16)),)
    P = one(S.pal('SLPS', 0x1cec0, 16)); F = ((214, 165, 255), (190, 150, 245))
    for k, x, y, w in (('mild', 0, 0, 96), ('medium', 96, 0, 96), ('spicy', 0, 24, 96), ('normal', 96, 24, 96), ('trial3', 0, 48, 160), ('trial1', 0, 72, 160)):
        a[y:y + 24, x:x + w] = 0; t = T('RANK_S:' + k); P.put(P.layer(t, 'baloo-2-800', 18, x + w / 2, y + 12, 0, F, out, squeeze=squeeze(t, 'baloo-2-800', 18, w - 6)), (x, y, w, 24), hard=True)
    P.done(); P = one(S.pal('SLPS', 0x1cee0, 16)); red = ((240, 120, 110), (230, 100, 90)); green = ((70, 215, 110), (50, 190, 90))
    for k, y in (('jumble', 96), ('endless', 120)):
        a[y:y + 24, :176] = 0; t = T('RANK_S:' + k); u, v = t.rsplit(' ', 1) if k == 'endless' else (t, ''); f = L.ImageFont.truetype(os.path.join(L.HERE, 'baloo-2-800.ttf'), 72); g = lambda s: f.getlength(s) / 4 * .92
        x = 88 - g(t) / 2; P.put(P.layer(u, 'baloo-2-800', 18, x + g(u) / 2, y + 12, 0, red, out, squeeze=.92), hard=True)
        if v: P.put(P.layer(v, 'baloo-2-800', 18, x + g(u + ' ') + g(v) / 2, y + 12, 0, green, out, squeeze=.92), hard=True)
    return P.done()


@pic('FIL_GRP.VDD', 'MOPT', 128)
def mopt(a, S):
    """words of the option screen, each in its own sprite; values are set flush right"""
    sym = [a[17:32, x:x + 15].copy() for x in (0, 39, 79)]
    for k, (x, y, w, h, al) in MOPT.items():
        t = T('MOPT:' + k).split('\n'); assert len(t) * 16 <= h, k; a[y:y + h, x:x + w] = 0
        if k[:4] == 'turn':                              # square, cross and circle stay pictures
            q = t[0].split(); assert len(q) == 6
            for i in range(3): X = x + w - 112 + 38 * i; a[y + 1:y + 16, X:X + 15] = sym[i]; small(a, q[2 * i + 1], X + 17, y, 14)
        else:
            for j, s in enumerate(t): small(a, s, x, y + 16 * j, w, al)
    return a


MOPT = dict(title=(0, 0, 80, 16, 'l'), rot=(80, 0, 112, 16, 'l'), turn1=(0, 16, 112, 16, 'r'), turn2=(112, 16, 112, 16, 'r'), sound=(0, 32, 64, 16, 'l'), stereo=(64, 32, 64, 16, 'r'), mono=(128, 32, 64, 16, 'r'),
            save=(192, 32, 48, 16, 'l'), pads=(0, 48, 192, 16, 'l'), load=(192, 48, 48, 16, 'l'), each=(0, 64, 80, 16, 'r'), pair=(80, 64, 80, 16, 'r'), staff=(160, 64, 64, 16, 'l'),
            h_rot=(0, 80, 240, 16, 'l'), h_sound=(0, 96, 224, 16, 'l'), h_pads=(0, 112, 240, 32, 'l'), h_save=(0, 144, 176, 16, 'l'), h_load=(0, 160, 176, 16, 'l'), h_staff=(0, 176, 240, 32, 'l'))


@pic('FIL_GRP.VDD', 'TITLEA', 384, 8)
def titlea(a, S):
    """the title: four glossy letters twice, with a white border and shadow above and plain below; a small Puyo of its own sprite sits at (27..51, 24..48) and 88 further right"""
    P = L.Paint(a, S.pal('SLPS', 0x1be18)); H, W = a.shape; K = L.SS; t = T('TITLEA:logo'); assert len(t) == 4
    edge = lambda y: 168.5 + (y - 8) * 8.5 / 42           # left side of the B cube
    def letters(dy):
        m = np.zeros((72 * K, 180 * K), bool)
        for i in (0, 88):
            for c, x0, x1, y0, y1 in zip(t, (3, 27, 47, 63), (28, 51, 69, 86), (27, 45, 28, 35), (65, 65, 65, 65)): L.glyph(m, c, 'baloo-2-800', i + x0, i + x1, y0, y1, .012)
        return m
    m = letters(0); c = L.jelly(m); down = lambda q: q.reshape(72, K, 180, K, -1).mean((1, 3))
    def put(y, rgb, al, x1=180):
        A = np.zeros((H, W)); C = np.zeros((H, W, 3)); A[y:y + 72, :x1] = al[:, :x1]; C[y:y + 72, :x1] = (rgb * al[..., None])[:, :x1]; P.put((C, A), hard=True)
    ink = down(m.astype(float))[..., 0]; col = down(c * m[..., None]) / np.maximum(ink, 1e-6)[..., None]
    for y in range(20, 70):                              # above: up to the cube, whose white border is drawn again
        e = int(round(edge(y))) if y < 51 else 180
        if y >= 51: e = 183 if y < 54 else 181
        a[y, :min(e, 184)] = 0; P.c[y, :e] = 0
    a[96:140, :176] = 0; P.c[96:140, :176] = 0
    flat = lambda r, v: np.ones((72, 180, 3)) * v
    halo = down(L.dilate(m, 2.6 * K).astype(float))[..., 0]; sh = np.zeros_like(halo); sh[3:, 2:] = halo[:-3, :-2]
    put(0, flat(0, (92, 72, 32)), sh, 169); put(0, flat(0, (240, 240, 240)), halo, 176); put(0, col, ink, 176)
    for y in range(20, 51):
        e = int(round(edge(y))); a[y, e - 1:e + 1] = 0; P.c[y, e - 1:e + 1] = 240; P.touched[y, e - 1:e + 1] = True
    put(73, flat(0, (250, 200, 195)), down(L.dilate(m, 1.2 * K).astype(float))[..., 0], 176); put(73, col, ink, 176)
    return P.done()


def ramp(a, text, x, y, w, h, levels, font='roboto-condensed-700', size=13, dy=0):
    """fills a box with levels[0] and writes text centred in it, from levels[0] to levels[-1]"""
    f = L.ImageFont.truetype(os.path.join(L.HERE, font + '.ttf'), size); im = L.Image.new('L', (w, h), 0); assert f.getlength(text) <= w, text
    L.ImageDraw.Draw(im).text((round((w - f.getlength(text)) / 2), h // 2 + dy), text, font=f, fill=255, anchor='lm'); a[y:y + h, x:x + w] = np.array(levels)[np.round(np.asarray(im) / 255 * (len(levels) - 1)).astype(int)]


@pic('FIL_GRP.VDD', 'MCRD01', 128)
@pic('PCOMI/PC1_GRP.VDD', 'MCRD01', 128)
def mcrd01(a, S):
    """the tags of the memory card window (the letters of its texts are done in fftext.py)"""
    for k, x, w in (('load', 4, 40), ('save', 52, 40), ('slot', 100, 44)): ramp(a, T('MCRD01:' + k), x, 99, w, 10, [2, 2, 4, 6, 9, 0xb, 0xd, 0xf])
    return a


@pic('MINPUYO/MIN_GRP.VDD', 'KANBAN', 200, 8)
def kanban(a, S):
    """four wooden boards above the option menus"""
    P = L.Paint(a, S.pal('MINPUYO', 0x4af58)); K = ('training', 'dig', 'jumble', 'bomb'); Z = [np.s_[64 * i + 9:64 * i + 55, 20:180] for i in range(4)]; c = np.stack([P.c[z] for z in Z])
    m = np.stack([L.grow(q, 1.5) for q in (c[..., 0] > 200) | (c.max(-1) < 60) | (c[..., 1] > 130)]); n = (~m).sum(0)
    wood = (c * ~m[..., None]).sum(0) / np.maximum(n, 1)[..., None]       # the same wood shows between the letters of the other boards
    for i, z in enumerate(Z):
        k = m[i] & (n > 0); P.c[z][k] = wood[k]; P.touched[z] |= m[i]; P.erase((20, 64 * i + 9, 160, 46), n == 0, 0)
        t = T('KANBAN:' + K[i]); q = squeeze(t, 'lilita-one', 30, 156, 1.); P.put(P.layer(t, 'lilita-one', 30, 100, 64 * i + 32, 0, ((255, 255, 255), (255, 150, 0)), ((2.2, (20, 10, 5), (20, 10, 5)),), squeeze=q, tall=1.25))
    return P.done()


def build(C, only=None):
    TEXT.update({r['id']: r for r in rows('pics')}); S = Source(C); done = {}; src = {}
    for arc, name, stride, bpp, fn in PICS:
        if only and name not in only: continue
        o = C.arc(arc).get(name); src[hashlib.sha1(o).digest()] = (name, stride, bpp, fn)
    for p in ARCHIVES:
        A = C.arc(p)
        for i in range(len(A.M)):
            o = A.get(i); h = hashlib.sha1(o).digest()
            if h not in src: continue
            if h not in done:
                name, stride, bpp, fn = src[h]; n = len(o) // stride * stride; r = fn(L.unpack(o, stride, bpp), S); done[h] = L.pack(np.asarray(r), bpp) + o[n:]; assert len(done[h]) == len(o)
            A.set(i, done[h])
    return done
