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
    f = L.ImageFont.truetype(os.path.join(L.HERE, font + '.ttf'), size); im = L.Image.new('L', (w, h), 0); n = f.getlength(text)
    if n <= w: L.ImageDraw.Draw(im).text((round((w - n) / 2), h // 2 + dy), text, font=f, fill=255, anchor='lm')
    else: z = L.Image.new('L', (int(n) + 1, h), 0); L.ImageDraw.Draw(z).text((0, h // 2 + dy), text, font=f, fill=255, anchor='lm'); assert n < w * 1.4, text; im = z.resize((w, h), L.Image.LANCZOS)
    im = im.point(lambda v: min(255, int(v * 1.15))); a[y:y + h, x:x + w] = np.array(levels)[np.round(np.asarray(im) / 255 * (len(levels) - 1)).astype(int)]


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


# ---- pictures redrawn from their indices alone: outline layers and fill are read from the Japanese letters ----
BIG = dict(font='baloo-2-800'); LINE = dict(font='roboto-condensed-500', mono=True); PLATE = dict(LINE, keep=0); SOFT = dict(font='baloo-2-800', bg=0)
WIN = ('win', dict(BIG, tall=1.15)); LOSE = ('lose', dict(BIG, tall=1.1)); ALL = ('all', dict(BIG, bg=0, tall=1.3)); BREAK = ('break', dict(BIG, bg=0, layers=1, tall=1.2))


def table(name, stride, items, *arcs):
    """registers a picture whose words stand in the given boxes: (key, x, y, w, h, options); keys are looked up as WORD:key"""
    def f(a, S):
        for key, x, y, w, h, k in items:
            k = dict(k); post = k.pop('post', None); a[y:y + h, x:x + w] = L.draw(a[y:y + h, x:x + w].copy(), T('WORD:' + key), **k)
        return a
    for arc in arcs: PICS.append((arc, name, stride, 4, f))


RULES = [('normal', 80, 64, 80, 16, PLATE), ('point', 160, 64, 64, 16, PLATE), ('hard2', 80, 88, 80, 16, PLATE), ('offset', 160, 88, 32, 16, dict(PLATE, size=12))]
FACES = [(WIN[0], 0, 0, 96, 48, WIN[1]), (LOSE[0], 96, 0, 96, 60, LOSE[1]), (ALL[0], 0, 64, 80, 24, ALL[1])]
table('BATAN2', 128, FACES + RULES + [(BREAK[0], 80, 104, 64, 24, BREAK[1]), ('hard1', 0, 112, 80, 16, PLATE)], 'PUYO2/PP2_GRP.VDD')
table('BATAN2', 128, FACES + RULES + [(BREAK[0], 80, 104, 64, 24, BREAK[1])], 'PUYO1/PP1_GRP.VDD')
table('BATAN2', 128, FACES + RULES, 'QUEST/RPG_GRP.VDD')
table('BATAN2', 128, FACES + [(BREAK[0], 80, 64, 64, 24, BREAK[1]), ('offset', 48, 88, 32, 16, dict(PLATE, size=12))], 'GOCHA1/TUU_GRP.VDD')
table('BATAN', 128, [('win', 0, 8, 96, 56, WIN[1]), ('lose', 96, 8, 96, 64, LOSE[1]), ('wins', 96, 72, 64, 16, LINE), ('break', 160, 72, 48, 16, BREAK[1])], 'PUYO1/PP1_GRP.VDD')
table('BATAN', 128, [('win', 0, 8, 96, 56, WIN[1]), ('lose', 96, 8, 96, 64, LOSE[1]), ('wins', 96, 72, 64, 16, LINE)], 'PUYO2/PP2_GRP.VDD')
table('BATAM', 84, [('win', 0, 0, 64, 32, WIN[1]), ('lose', 64, 0, 64, 40, LOSE[1]), ('all', 0, 48, 56, 16, dict(ALL[1], tall=1.1)), ('break', 56, 40, 64, 24, BREAK[1]), ('offset', 0, 64, 32, 16, dict(PLATE, size=12))], 'MINPUYO/MIN_GRP.VDD', 'HORI4/HORI4GRP.VDD')


def com_font(name_arc, small_break=None, chain=(), hint=False, big_break=None):
    """the common letters: the tiny word under a chain counter, "break" and the hint of the first stages"""
    def f(a, S):
        for bx in (small_break, big_break):
            if bx: x, y, w, h = bx; a[y:y + h, x:x + w] = L.draw(a[y:y + h, x:x + w].copy(), T('WORD:break'), **BREAK[1])
        for x, w in chain:
            g = CHAINS[w]; a[0:8 if w == 24 else 8, x:x + w] = np.where(np.isin(a[0:8, x:x + w], range(16)), 0, 0); h = len(g); y0 = 1 if w == 24 else 2
            for y, r in enumerate(g):
                for i, c in enumerate(r):
                    if c == '#':
                        a[y0 + y, x + i] = 6 if w == 24 else 5
            for y in range(7, 0, -1):                    # shadow one pixel down and right
                for i in range(w - 1, 0, -1):
                    if a[y, x + i] == 0 and a[y - 1, x + i - 1] in (5, 6): a[y, x + i] = 2 if w == 24 else 1
        if hint:
            for i, t in enumerate(T('WORD:hint').split('\n')): a[64 + 16 * i:80 + 16 * i, :96] = L.draw(a[64 + 16 * i:80 + 16 * i, :96].copy(), t, **dict(LINE, align='l'))
        return a
    PICS.append((name_arc, 'COM_FONT', 128, 4, f))


CHAINS = {24: ['....#........#.....', '....#..............', '.##.##...##..#.##..', '#...#.#.#.#..#.#.#.', '#...#.#.#.#..#.#.#.', '.##.#.#..###.#.#.#.'],
          16: ['..#.......#.....', '..#.............', '##.##..##.#.##..', '#.#.#.#.#.#.#.#.', '#.#.#.#.#.#.#.#.', '##.#.#.##.#.#.#.']}
com_font('PUYO1/PP1_GRP.VDD', (206, 64, 50, 16), [(216, 24)], True); com_font('PUYO2/PP2_GRP.VDD', (206, 64, 50, 16), [(216, 24)], True)
com_font('QUEST/RPG_GRP.VDD', (206, 64, 50, 16), [(216, 24)], big_break=(0, 64, 64, 24)); com_font('GOCHA1/TUU_GRP.VDD', None, [(176, 24), (152, 16)]); com_font('GOCHA2/GOTY_GRP.VDD', None, [(176, 24), (152, 16)])
com_font('MINPUYO/MIN_GRP.VDD', None, [(152, 16)])


def word(a, key, x, y, w, h, fill, edge=1, size=12, font='roboto-condensed-500', dy=0):
    """one word in a single colour with an outline, centred"""
    f = L.ImageFont.truetype(os.path.join(L.HERE, font + '.ttf'), size); im = L.Image.new('1', (w, h), 0); d = L.ImageDraw.Draw(im); d.fontmode = '1'; t = T(key); n = f.getlength(t); assert n <= w, (t, n, w)
    d.text((round((w - n) / 2), h // 2 + dy), t, font=f, fill=1, anchor='lm'); m = np.asarray(im); z = np.zeros((h, w), 'u1'); z[L.grow(m, 1.5)] = edge; z[m] = fill; a[y:y + h, x:x + w] = z


LEVELS = 'mildest mild medium spicy spiciest'.split(); STYLES = 'puyo tsu - yon'.split()


def logos(a, y):
    """the small logos of the three styles written in kana (the third, SUN, is in Latin letters)"""
    for i, (k, c) in enumerate((('puyo', 3), ('tsu', 8), ('-', 0), ('yon', 3))):
        if c: word(a, 'STYLE:' + k, 72 if y == 80 else 0, y + 16 * i, 32, 16, c, 1, 13, 'baloo-2-800', 1)


@pic('GOCHA1/TUU_GRP.VDD', 'LV_MENU2', 120)
def lv_menu2(a, S):
    for i, k in enumerate(LEVELS): word(a, 'LEVEL:' + k, 112, 16 * i, 40, 16, 9); word(a, 'LEVEL:' + k, 152, 16 * i, 40, 16, 7)
    for i, k in enumerate(STYLES):
        if k != '-': word(a, 'STYLE:' + k, 104, 80 + 16 * i, 48, 16, 5, size=15); word(a, 'STYLE:' + k, 152, 80 + 16 * i, 48, 16, 15, size=15)
    logos(a, 80); return a


@pic('MINPUYO/MIN_GRP.VDD', 'LV_MENU', 108)
def lv_menu(a, S):
    """as above for four players; the levels get wider sprites: see WIDER"""
    a[0:80, 88:136] = 0
    for i, k in enumerate(LEVELS): (x, y), (u, v) = WIDER[0][i], WIDER[1][i]; word(a, 'LEVEL:' + k, x, y, 40, 16, 9); word(a, 'LEVEL:' + k, u, v, 40, 15, 7)
    for i, k in enumerate('ABCDR'): word(a, 'TEAM:' + k, 136, 16 * i, 40, 16, 7); word(a, 'TEAM:' + k, 176, 16 * i, 40, 16, 15)
    for i, k in enumerate(STYLES):
        if k != '-': word(a, 'STYLE:' + k, 32, 104 + 16 * i, 40, 16, 5); word(a, 'STYLE:' + k, 72, 104 + 16 * i, 40, 16, 15)
    logos(a, 104); return a


WIDER = [[(88, 16 * i) for i in range(5)], [(112, 108 + 15 * i) for i in range(4)] + [(152, 108)]]


def widen(C):
    """the level names of the four player games: sprites of 40 instead of 24 pixels, same centre"""
    for e in ('MINPUYO', 'HORI4'):
        d = C.exe(e).d
        for u, new, h in ((88, WIDER[0], 16), (112, WIDER[1], 15)):
            old = b''.join(struct.pack('<4H2h', u, 16 * i, 24, 16, 0, 0) for i in range(5)); assert d.count(old) == 1, e; o = d.find(old)
            d[o:o + 60] = b''.join(struct.pack('<4H2h', x, y, 40, h, 8, 0) for x, y in new)


@pic('GOCHA1/TUU_GRP.VDD', 'ED_MODE', 16)
def ed_mode(a, S):
    for i, k in enumerate(('mild', 'medium', 'spicy')): ramp(a, T('LEVEL:' + k), 0, 16 * i, 32, 16, [1, 1, 3, 5, 7, 9, 0xc, 0xf], size=12)
    return a


@pic('GOCHA1/TUU_GRP.VDD', 'G_MESS', 256)
def g_mess(a, S):
    """Arle's lines after the three courses, one sprite of 256 pixels per line"""
    for i in range(21): small(a, T('G_MESS:%02d' % i), i // 16 * 256, i % 16 * 16, 256)
    return a


@pic('GOCHA1/TUU_GRP.VDD', 'G_FACE', 188)
def g_face(a, S):
    """beside the faces of the tournament: the plates of the three courses and the word "start" in two spellings"""
    for i, k in enumerate(('spicy', 'medium', 'mild')): ramp(a, T('G_FACE:' + k), 267, 4 + 32 * i, 99, 21, [2, 2, 4, 5, 7, 9, 9], 'baloo-2-800', 15, 1)
    for k, y in (('start1', 96), ('start2', 136)): a[y:y + 40, 256:336] = L.draw(a[y:y + 40, 256:336].copy(), T('G_FACE:' + k), 'baloo-2-800', style=(0, [6, 2, 10, 3], [int(11 + 4 * min(1, max(0, (j - 8) / 10 if j < 18 else (34 - j) / 14)) + .5) for j in range(40)]), tall=1.1)
    return a


def red(p): return np.array([r | g << 5 | b << 10 for r, g, b in p], 'u2')


def gloss(a, items, w, h, P16, font='baloo-2-800', bold=.012, fat=5.0, sl=None):
    """glossy letters (letter, x0, x1, y0, y1) on an empty 16 colour picture of w x h"""
    K = L.SS; m = np.zeros((h * K, w * K), bool)
    for c, x0, x1, y0, y1 in items: L.glyph(m, c, font, x0, x1, y0, y1, bold)
    P = L.Paint(a, P16); a[:h, :w] = 0; P.c[:h, :w] = 0; down = lambda q: q.reshape(h, K, w, K, -1).mean((1, 3)); c = L.jelly(m, fat=fat, dark=(140, 0, 0), body=(222, 6, 16), light=(236, 90, 110))
    ink = down(m.astype(float))[..., 0]; col = down(c * m[..., None]) / np.maximum(ink, 1e-6)[..., None]; A = np.zeros(a.shape); C = np.zeros(a.shape + (3,))
    rim = down(L.dilate(m, 1.1 * K).astype(float))[..., 0]; A[:h, :w] = rim; C[:h, :w] = np.array([100, 0, 0]) * rim[..., None]; P.put((C, A), hard=True)
    A[:h, :w] = ink; C[:h, :w] = col * ink[..., None]; P.put((C, A), hard=True); return P


P1RED = red([(0, 0, 0), (0, 0, 0), (12, 0, 0), (16, 0, 0), (20, 0, 0), (24, 0, 0), (24, 0, 0), (28, 0, 0), (28, 0, 4), (28, 4, 4), (28, 8, 8), (28, 12, 12), (28, 20, 16), (28, 24, 24), (20, 24, 24), (28, 28, 28)])
P2RED = red([(0, 0, 0), (1, 1, 1), (12, 0, 0), (16, 0, 0), (20, 0, 0), (24, 0, 0), (28, 0, 0), (28, 0, 4), (28, 0, 8), (28, 4, 12), (28, 8, 12), (28, 12, 16), (28, 16, 24), (28, 24, 24), (20, 24, 24), (28, 28, 28)])


@pic('PUYO1/PP1_GRP.VDD', 'P1_OP4', 128)
def p1_op4(a, S):
    """title of Puyo Puyo: the word twice, 128 x 56 each; the program puts a small Puyo at (40..72, 0..24) of each (the ring of the Japanese letter)"""
    t = T('P1_OP4:logo'); assert len(t) == 4; I = [(c, x0 + d, x1 + d, y0, 53) for d in (0, 128) for c, x0, x1, y0 in zip(t, (3, 38, 67, 94), (36, 70, 97, 125), (3, 24, 3, 11))]
    P = gloss(a, I, 256, 56, P1RED); P.ok = np.array([i for i in P.ok if i != 14]); return P.done()


@pic('PUYO2/PP2_GRP.VDD', 'P2_OP13', 120)
def p2_op13(a, S):
    """title of Puyo Puyo Tsu: two halves of the word, 56 x 48 each (a small Puyo sits at (32..64, 0..24) of the first), and the emblem"""
    t = T('P2_OP13:logo'); I = [(c, x0, x1, y0, 46) for c, x0, x1, y0 in zip(t, (2, 30, 57, 83), (30, 55, 84, 110), (3, 23, 3, 11))]
    P = gloss(a, I, 112, 48, P2RED, fat=4.0); P.ok = np.array([i for i in P.ok if i != 14]); P.done()
    K = L.SS; w, h = 88, 72; m = np.zeros((h * K, w * K), bool)
    for c, x0, x1 in zip(T('P2_OP13:tsu'), (5, 31, 56), (31, 55, 82)): L.glyph(m, c, 'baloo-2-800', x0, x1, 7, 65, .02)
    area = lambda r: (L.dilate(m, r * K) if r else m).reshape(h, K, w, K).mean((1, 3)); z = np.zeros((h, w), 'u1'); y, x = np.mgrid[:h, :w]; g = 2 + np.round(7 * (.5 + .5 * np.cos(2 * np.pi * (x / w * 1.4 + y / h * .9 - .1)))).astype(int)
    z[area(4.4) > .5] = 1; k = area(3.4) > .5; z[k] = g[k]; z[area(1.2) > .5] = 13; k = area(0); z[k > .35] = 12; z[k > .7] = 11; a[48:120, :88] = z; return a


def hires(w, h, items):
    """letters as a mask SS times as large: (text, font, size, centre x, centre y, angle, squeeze)"""
    K = L.SS; o = np.zeros((h * K, w * K), bool)
    for t, font, size, cx, cy, ang, sq in items:
        f = L.ImageFont.truetype(os.path.join(L.HERE, font + '.ttf'), round(size * K)); n = int(f.getlength(t)) + 8 * K; im = L.Image.new('L', (n, h * K * 2), 0); L.ImageDraw.Draw(im).text((n / 2, h * K), t, font=f, fill=255, anchor='mm')
        im = im.resize((round(n * sq), im.height), L.Image.LANCZOS).rotate(ang, L.Image.BICUBIC, expand=True); b = L.Image.new('L', (w * K, h * K), 0); b.paste(im, (round(cx * K - im.width / 2), round(cy * K - im.height / 2)), im); o |= np.asarray(b) > 127
    return o


def cover(m, r=0):
    """share of every pixel inside the mask grown by r pixels"""
    K = L.SS; h, w = m.shape; return (L.dilate(m, r * K) if r > 0 else m).reshape(h // K, K, w // K, K).mean((1, 3))


def mono(a, text, x, y, w, h, fill, font='roboto-condensed-700', size=15, dy=0, gap=0):
    """a centred line in one colour, no background; gap = extra pixels between the letters"""
    f = L.ImageFont.truetype(os.path.join(L.HERE, font + '.ttf'), size); im = L.Image.new('1', (w, h), 0); d = L.ImageDraw.Draw(im); d.fontmode = '1'; n = sum(f.getlength(c) + gap for c in text) - gap if gap else f.getlength(text); assert n <= w, (text, n, w); X = round((w - n) / 2)
    if gap:
        for c in text: d.text((round(X), h // 2 + dy), c, font=f, fill=1, anchor='lm'); X += f.getlength(c) + gap
    else: d.text((X, h // 2 + dy), text, font=f, fill=1, anchor='lm')
    a[y:y + h, x:x + w][np.asarray(im)] = fill


@pic('PUYO2/PP2_GRP.VDD', 'P2_OP1', 128)
def p2_op1(a, S):
    a[151:172, 74:240] = 15; mono(a, T('P2_OP1:courage'), 74, 151, 166, 21, 0, 'roboto-condensed-500', 18, 0, 1.5); return a


TINY = {'T': '11111 00100 00100 00100 00100 00100 00100', 'H': '1001 1001 1001 1111 1001 1001 1001', 'h': '1000 1000 1110 1001 1001 1001 1001', 'i': '1 0 1 1 1 1 1',
        's': '000 000 011 100 010 001 110', 'e': '0000 0000 0110 1001 1111 1000 0111', 'r': '000 000 101 110 100 100 100'}


def tiny(a, text, x, y, fill):
    for c in text:
        g = np.array([[int(v) for v in r] for r in TINY[c].split()], bool); a[y:y + 7, x:x + g.shape[1]][g] = fill; x += g.shape[1] + 1


@pic('PUYO2/PP2_GRP.VDD', 'P2_INFO1', 128)
def p2_info1(a, S):
    """titles of the secrets, and the two words beside the arrows (the second in a sprite that sheets() widens)"""
    a[136:248, :176] = 0; a[192:216, 224:248] = 0
    for i, k in enumerate('controls over chain nuisance offset clear turn'.split()): mono(a, T('P2_INFO1:' + k), 0, 136 + 16 * i, 176, 16, 2, size=16, dy=0)
    tiny(a, T('P2_INFO1:this'), 228, 196, 1); tiny(a, T('P2_INFO1:here'), 226, 208, 1); return a


@pic('PUYO2/PP2_GRP.VDD', 'P2_INFO3', 60)
def p2_info3(a, S):
    m = hires(72, 24, [(T('P2_INFO3:clear'), 'baloo-2-800', 20, 36, 12, 0, .88)]); z = np.zeros((24, 72), 'u1'); z[cover(m, 1.3) > .4] = 1; k = cover(m) > .5; z[k] = np.where(np.arange(24)[:, None] < 12, 10, 9).repeat(72, 1)[k]; a[56:80, :72] = z; return a


@pic('PUYO2/PP2_GRP.VDD', 'P2_OVER4', 96)
def p2_over4(a, S): word(a, 'OVER:continue', 0, 0, 192, 16, 15, 1, 16, dy=0); return a


@pic('PUYO1/PP1_GRP.VDD', 'P1_OVER3', 128)
def p1_over3(a, S): word(a, 'OVER:continue', 0, 168, 192, 16, 15, 1, 16, dy=0); return a


# names in the credits of Puyo Puyo Tsu: sprite -> (key, u, v, width); the table at 0x80010f58 centres them
CREDITS = {6: ('moo', 0, 64, 80), 7: ('jemini', 80, 64, 96), 8: ('akiyama', 0, 80, 132), 9: ('aya', 180, 64, 72), 10: ('matsushima', 0, 96, 236), 11: ('bam', 0, 112, 116), 12: ('kido', 120, 112, 118), 13: ('shime', 144, 144, 112), 14: ('kitade', 136, 80, 112), 15: ('morita', 0, 128, 148)}
CREDIT_TABLE = 0x80010f58


@pic('PUYO2/PP2_GRP.VDD', 'P2_END10', 128)
def p2_end10(a, S):
    face = a[128:144, 218:240].copy(); a[64:144] = 0; a[144:160, 144:] = 0
    for k, u, v, w in CREDITS.values():
        mono(a, T('P2_END10:' + k), u, v, w - (24 if k == 'morita' else 0), 16, 15, 'roboto-condensed-500', 15)
        if k == 'morita': a[v:v + 16, u + w - 22:u + w] = face
    return a


@pic('PUYO2/PP2_GRP.VDD', 'P2_END15', 128)
def p2_end15(a, S):
    def wipe(x, y, w, h, vals):
        q = a[y:y + h, x:x + w]; m = np.isin(q, vals); m |= L.grow(m, 1.5) & (q == 1); q[m] = 0
    wipe(108, 12, 76, 28, (4, 13, 7, 8)); wipe(66, 187, 110, 30, (4, 8)); wipe(151, 116, 96, 68, (10, 11, 12, 15))
    def put(m, rings, fill, shine=None):
        for r, v in rings: a[cover(m, r) > .5] = v
        a[cover(m) > .5] = fill
        if shine is not None:
            K = L.SS; e = ~L.dilate(~m, 1.7 * K); f = e & ~np.roll(np.roll(e, int(1.3 * K), 0), int(.8 * K), 1); a[cover(f) > .5] = shine
    put(hires(256, 224, [(T('P2_END15:top'), 'baloo-2-800', 24, 145, 26, 0, .95)]), ((2, 1), (1, 4)), 13)
    put(hires(256, 224, [(T('P2_END15:spit'), 'baloo-2-800', 46, 201, 149, 14, .9)]), ((2.6, 1), (1.6, 12), (.8, 11)), 10, 15)
    put(hires(256, 224, [(T('P2_END15:end'), 'baloo-2-800', 34, 120, 203, 0, .95)]), ((2, 1), (1, 8)), 4)
    return a


@pic('PUYO2/PP2_GRP.VDD', 'P2_END16', 128)
def p2_end16(a, S):
    """the banner is two sprites of 160 x 128 side by side, over a corner of the tower"""
    b = np.concatenate([a[:128, :160], a[128:256, :160]], 1); m = np.isin(b, (13, 14)); m |= L.grow(m, 1.5) & (b == 1); q = b.copy(); b[m] = 7; b[:104] = 7; b[:, :300] = 7; keep = b != 7
    m = hires(320, 128, [(T('P2_END16:aim'), 'baloo-2-800', 40, 153, 42, 6, .8), (T('P2_END16:satan'), 'baloo-2-800', 46, 200, 96, 3, .92)]); K = L.SS; s = np.zeros_like(m)
    for i in range(0, 5): s |= np.roll(np.roll(L.dilate(m, K), i * K, 0), i * K, 1)
    z = b.copy(); z[cover(s) > .5] = 14; z[cover(m, 1.1) > .5] = 1; z[cover(m) > .5] = 13; z[keep] = b[keep]; a[:128, :160] = z[:, :160]; a[128:256, :160] = z[:, 160:]; return a


def sheets(C):
    """sprite rectangles in the scene file of the opening that change with their pictures"""
    A = C.arc('PUYO2/PP2_SEQ.VDD'); s = bytearray(A.get('PP2_TTL')); x = C.exe('PUYO2')
    def rect(sheet, n, old, new): o = sheet + 12 + n * 12; assert struct.unpack_from('<4H', s, o) == old, (hex(sheet), n, struct.unpack_from('<4H', s, o)); struct.pack_into('<4H2h', s, o, *new)
    rect(0x17a8, 26, (224, 208, 16, 8), (224, 208, 24, 8, 4, 0)); rect(0x1a44, 1, (0, 56, 56, 24), (0, 56, 72, 24, 8, 0))
    old = [struct.unpack_from('<4H', s, 0x3aa8 + 12 + 12 * i) for i in range(17)]; t = x.off(CREDIT_TABLE)
    for n, (k, u, v, w) in CREDITS.items(): rect(0x3aa8, n, old[n], (u, v, w, 16, 0, 0))
    for i in range(17):
        n = x.d[t + i * 3]
        if n in CREDITS: x.d[t + i * 3 + 1] = 160 - CREDITS[n][3] // 2
    A.set('PP2_TTL', s)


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
    if not only: widen(C); sheets(C)
    return done
