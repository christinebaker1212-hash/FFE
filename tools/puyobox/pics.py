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

def bevel(a, m, x, y, outer, light, body, dark, edge):
    """letters (mask) with an outline, a lit upper left and a dark lower right side; edge = outline on the dark side"""
    sh = lambda q, dy, dx: np.roll(np.roll(q, dy, 0), dx, 1); q = a[y:y + m.shape[0], x:x + m.shape[1]]; r = L.grow(m, 1.5) & ~m; z = np.where(m, body, 0)
    z[r] = outer; z[r & (sh(m, 1, 1) | sh(m, 1, 0) | sh(m, 0, 1)) & ~(sh(m, -1, -1) | sh(m, -1, 0) | sh(m, 0, -1))] = edge
    z[m & ~sh(m, -1, -1)] = dark; z[m & ~sh(m, 1, 1)] = light; q[z > 0] = z[z > 0]


def soft(a, text, x, y, w, h, thin, full, font='baloo-2-800', size=15, dy=0, squeeze=1.):
    """a centred line with smooth edges: thin = colour of half covered pixels"""
    m = cover(hires(w, h, [(text, font, size, w / 2, h / 2 + dy, 0, squeeze)])); q = a[y:y + h, x:x + w]; q[:] = 0; q[m > .28] = thin; q[m > .6] = full; assert not (m[:, 0] > .28).any() and not (m[:, -1] > .28).any(), text


def bits(s): return np.array([[int(c) for c in r] for r in s.split()])


# Nomi is a flea: a dot, an arrow and lettering 8 pixels high in the tiles of the battle portrait
NOMI = {'I': '11 11 11 11 11 11 00 00', "'": '11 11 00 00 00 00 00 00', 'm': '00000000 11111110 11011011 11011011 11011011 11011011 00000000 00000000', 'h': '11000 11110 11011 11011 11011 11011 00000 00000',
        'e': '00000 01110 11011 11111 11000 01111 00000 00000', 'r': '0000 1101 1111 1100 1100 1100 0000 0000', 'a': '00000 01110 00011 01111 11011 01111 00000 00000', 'p': '00000 11110 11011 11011 11011 11110 11000 11000',
        'y': '00000 11011 11011 11011 11011 01111 00011 11110', 'U': '11011 11011 11011 11011 11011 01110 00000 00000', 'g': '00000 01111 11011 11011 11011 01111 00011 11110'}


def flea(a, text, x, y, fill):
    for c in text:
        if c == ' ': x += 3; continue
        g = bits(NOMI[c]); q = a[y:y + 8, x:x + g.shape[1]]; q[g > 0] = fill; x += g.shape[1] + 1
    return x - 1


def nomi(a, x, y, fill):
    """the portrait line at (x, y), then the tiles that replace it when something happens"""
    a[y:y + 8, x:x + 42] = 0; flea(a, T('NOMI:here'), x, y, fill); a[0:8, 160:200] = 0; flea(a, T('NOMI:here'), 160, 1, 10)
    for y, c in ((16, 6), (24, 10)): a[y:y + 8, 160:208] = 0; assert flea(a, T('NOMI:happy'), 160, y, c) < 208
    a[32:40, 160:177] = 0; assert T('NOMI:ugh')[3:] == '....!' and flea(a, 'Ugh', 160, 32, 9) <= 177
    for y, c in ((40, 8), (56, 6)): a[y:y + 16, 160:201] = 0; assert T('NOMI:yay')[3:] == '!'; mono(a, 'Yay', 164, y, 37, 16, c, 'baloo-2-800', 20, dy=-1)
    return a


@pic('PUYO2/PP2_GRP.VDD', 'NOMI', 128)
def nomi2(a, S): return nomi(a, 20, 9, 10)
@pic('PUYO1/PP1_GRP.VDD', 'NOMI', 128)
def nomi1(a, S): return nomi(a, 104, 24, 10)


@pic('PUYO2/PP2_GRP.VDD', 'MD_NOMI', 128)
def md_nomi(a, S):
    """the two signs of the flea in the entrance and result scenes"""
    for k, x, y, w, sizes, C in (('sign', 34, 7, 44, (19, 20), (1, 4, 8, 10)), ('lost', 82, 0, 45, (17, 17), (1, 2, 5, 6))):
        a[y:y + 33 - (k == 'lost'), x:x + w] = 0
        for i, t in enumerate(T('NOMI:' + k).split('\n')):
            h = 17; q = a[y + 16 * i:y + 16 * i + h, x:x + w]; f = sizes[i]; sq = min(1, (w - 3) / L.ImageFont.truetype(os.path.join(L.HERE, 'baloo-2-800.ttf'), f).getlength(t))
            m = cover(hires(w, h, [(t, 'baloo-2-800', f, w / 2, h / 2 + (1 if i == 0 else -.5), 0, sq)])); q[(L.grow(m > .3, 1.5)) & (q == 0)] = C[0]
            for v, c in ((.2, C[1]), (.45, C[2]), (.7, C[3])): q[m > v] = c
    return a


MENU2 = 'PUYO1/PP1_GRP.VDD', 'PUYO2/PP2_GRP.VDD'
SECRETS = 'controls over chain nuisance offset clear turn'.split()


@pic(MENU2[1], 'MENU201', 256)
def menu201(a, S):
    """the secrets again, as the attract mode shows them: the titles go to the empty right half (sheets() moves the sprites there)"""
    a[136:152, :64] = 0; assert not a[96:208, 256:448].any()
    for i, k in enumerate(SECRETS): mono(a, T('P2_INFO1:' + k), 256, 96 + 16 * i, 176, 16, 2, size=16)
    m = hires(72, 24, [(T('P2_INFO3:clear'), 'baloo-2-800', 20, 36, 12, 0, .88)]); z = np.zeros((24, 72), 'u1'); z[cover(m, 1.3) > .4] = 1; k = cover(m) > .5; z[k] = np.where(np.arange(24)[:, None] < 12, 10, 9).repeat(72, 1)[k]; a[64:88, 48:120] = z
    v = np.bincount(a[16:24, 120:136][a[16:24, 120:136] > 0]).argmax(); tiny(a, T('P2_SECRET:here'), 450, 96, v); return a


@pic(MENU2[1], 'MENU202', 384)
def menu202(a, S):
    """mode select: the mouths are open wide, half open, nearly shut"""
    sets = ((104, 0, 80, 48), (184, 0, 64, 32), (184, 96, 64, 24))
    for n, (x, y, w, h) in enumerate(sets):
        P = [a[y + i * h:y + i * h + h, x:x + w] for i in range(3)]; b = np.minimum(np.minimum(*P[:2]), P[2]); e = np.ones_like(b, bool); e[1:-1, 1:-1] = False
        for _ in range(w): e = L.grow(e, 1) & (b > 4) | e; e &= b > 4        # the face around the mouth, from the edge inwards
        inner = ~L.grow(e, (3, 2.2, 2.2)[n]); inner[:(11, 5, 5)[n], :(20, 14, 14)[n]] = False; inner[:(11, 5, 5)[n], -(20, 14, 14)[n]:] = False; inner[(43, 28, 19)[n]:] = False; yy = np.arange(h)[:, None].repeat(w, 1); b[inner] = np.where(yy < h * .38, 3, 4)[inner]
        for i, k in enumerate(('solo', 'duo', 'options')):
            t = T('P2_MODE:' + k).split('\n'); s = (14.5, 11, 9)[n]; c = ((26, 0), (16.5, 0), (12.2, 0))[n][0]; p = ((14, 9.5, 6.5))[n]
            I = [(l, 'baloo-2-800', s if len(t) > 1 else s * 1.25, w / 2, c + (j - (len(t) - 1) / 2) * p, 0, .86 if n == 0 else .8) for j, l in enumerate(t)]
            m = cover(hires(w, h, I)); z = b.copy(); top = np.arange(h)[:, None].repeat(w, 1) < c - (p if len(t) > 1 else 0); z[m > .2] = 5; hi = (15, 11, 11)[n], (9, 10, 10)[n]; z[m > .5] = np.where(top, *hi)[m > .5]; a[y + i * h:y + i * h + h, x:x + w] = z
    c = np.zeros((24, 264), 'u1'); bevel(c, cover(hires(264, 24, [(T('P2_MODE:title'), 'baloo-2-800', 27, 132, 13, 0, 1.)])) > .5, 0, 0, 12, 11, 10, 9, 8); a[200:224, 152:248] = c[:, :96]; a[224:248, 80:248] = c[:, 96:]; return a


# rule select of Puyo Puyo Tsu: sprites (key, colour) of the line at the bottom, laid out one after another by the program
RULES = {21: ('its', 15), 20: ('normal', 11), 22: ('point', 11), 24: ('hard', 11), 23: ('puyo', 11), 26: ('clear', 11), 28: ('edit', 11), 25: ('two', 11), 27: ('six', 11)}
RULE_LINES = {0x800122b8: (21, 20), 0x800122c8: (21, 22, 23), 0x800122d8: (21, 24, 23), 0x800122e8: (21, 26, 27), 0x800122f8: (21, 26, 25), 0x80012308: (21, 28)}


def rule_rects():
    f = L.ImageFont.truetype(os.path.join(L.HERE, 'roboto-condensed-500.ttf'), 16); R = {25: (112, 0, 12, 16), 27: (112, 16, 12, 16)}; x, y = 0, 32
    for n, (k, c) in RULES.items():
        w = int(np.ceil(f.getlength(T('P2_RULE:' + k)))) + 1
        if n in R: continue
        if x + w > (224 if y == 32 else 144): x, y = 0, y + 16
        assert y < 64; R[n] = (x, y, w, 16); x += w
    return R


@pic(MENU2[1], 'MENU203', 128)
def menu203(a, S):
    a[32:48, :224] = 0; a[48:64, :144] = 0; a[:32, 112:128] = 0
    for n, (x, y, w, h) in rule_rects().items(): k, c = RULES[n]; q = np.zeros((h, w), 'u1'); d = L.ImageDraw.Draw(im := L.Image.new('1', (w, h), 0)); d.fontmode = '1'; d.text((0, 8), T('P2_RULE:' + k), font=L.ImageFont.truetype(os.path.join(L.HERE, 'roboto-condensed-500.ttf'), 16), fill=1, anchor='lm'); q[np.asarray(im)] = c; a[y:y + h, x:x + w] = q
    c = np.zeros((24, 264), 'u1'); bevel(c, cover(hires(264, 24, [(T('P2_RULE:title'), 'baloo-2-800', 27, 132, 13, 0, 1.)])) > .5, 0, 0, 8, 9, 10, 11, 12); a[88:112, 152:224] = c[:, :72]; a[112:136, 56:248] = c[:, 72:]; return a


# rule editor: sprite (Japanese rectangle) -> key, new rectangle, distance to the left; the words that start several lines become empty
EDITOR = {(160, 0, 32, 16): ('from', 160, 0, 32, 44), (192, 0, 48, 16): ('type', 192, 0, 48, 0), (112, 16, 48, 16): ('normal', 112, 16, 48, 0), (160, 16, 48, 16): ('hard', 160, 16, 48, 0), (112, 32, 64, 16): ('lid', 112, 32, 64, 0), (176, 32, 48, 16): ('finish', 176, 32, 40, 0),
          (208, 16, 16, 16): ('pieces', 208, 16, 16, 0), (224, 16, 16, 16): ('points', 224, 16, 22, 0), (112, 48, 96, 16): ('hardness', 0, 96, 174, 64), (0, 64, 112, 16): ('what', 0, 160, 108, 0), (112, 64, 48, 16): (None, 240, 32, 8, 0), (160, 64, 64, 16): ('make', 174, 96, 72, 48),
          (0, 80, 96, 16): ('back', 136, 144, 118, 48), (96, 80, 48, 16): ('making', 112, 48, 84, 41), (144, 80, 96, 16): ('copy', 162, 112, 70, 48), (0, 96, 176, 16): ('needed', 0, 144, 136, 0), (176, 96, 64, 16): (None, 240, 32, 8, 0), (0, 112, 128, 16): ('send', 0, 80, 194, 64),
          (128, 112, 112, 16): ('kill', 0, 64, 218, 64), (0, 128, 176, 16): ('chain', 0, 112, 162, 0), (0, 144, 160, 16): ('allclear', 0, 128, 160, 0), (0, 160, 128, 16): ('start', 160, 128, 92, 0), (128, 160, 96, 16): ('cutin', 112, 160, 108, 6)}


@pic(MENU2[1], 'P2RULED1', 128)
def p2ruled1(a, S):
    a[64:176] = 0; a[48:64, 112:208] = 0; a[16:32, 208:248] = 0; a[32:48, 176:248] = 0
    for old, (k, x, y, w, d) in EDITOR.items():
        if k and k not in ('normal', 'hard', 'lid') and T('P2_EDIT:' + k): rword(a, 'P2_EDIT:' + k, x, y, w)
        elif k in ('normal', 'hard', 'lid'): a[y:y + 16, x:x + w] = 0; n = 48 if w == 48 else 56; rword(a, 'P2_EDIT:' + k, x + w - n, y, n)
    return a


def rword(a, key, x, y, w): word(a, key, x, y, w, 16, 15, 1, 15, 'roboto-condensed-700')


@pic(MENU2[1], 'P2EMYD1', 256)
def p2emyd1(a, S):
    """background tile with the small logo, "choose your opponent" and the icon of Arle's place"""
    def flat(q, m):
        q[cover(m, 1.4) > .5] = 8; k = cover(m) > .45; g = np.linspace(14, 9, q.shape[0]).round().astype('u1')[:, None].repeat(q.shape[1], 1); q[k] = g[k]
    q = a[21:51, :152]; ring = q[:, 52:90].copy(); q[:] = 14; b = a[0:64, :168]; yy, xx = np.mgrid[:64, :168]; far = (xx - 71) ** 2 + (yy - 28) ** 2 > 29.5 ** 2; t = b[:, :152]; t[far[:, :152]] = 14
    w = T('P2_FOE:logo').split(); m = np.zeros((30 * L.SS, 152 * L.SS), bool)
    q[:, 43:99] = np.where(far[21:51, 43:99], 14, ringfill(b)[21:51, 43:99])
    for t, x0, x1 in ((w[0], 2, 52), (w[1], 57, 107)): L.glyph(m, t, 'baloo-2-800', x0, x1, 5, 26, .01)
    flat(q, m); e = np.zeros((36 * L.SS, 40 * L.SS), bool); L.glyph(e, T('P2_FOE:tsu'), 'baloo-2-800', 4, 36, 6, 30, .03); e2 = np.ones((36, 40), bool); e2[[0, 0, -1, -1], [0, -1, 0, -1]] = False
    z = np.full((36, 40), 14, 'u1'); z[e2] = 8; z[1:-1, 1:-1] = 12; z[cover(e, 1.2) > .5] = 8; z[cover(e) > .45] = 14; a[14:50, 111:151] = z
    a[64:96, 136:216] = 0; I = [(l, 'baloo-2-800', 16.5, 40, 8.6 + 15.5 * i, 0, .8) for i, l in enumerate(T('P2_FOE:choose').split('\n'))]; c = np.zeros((32, 80), 'u1'); bevel(c, cover(hires(80, 32, I)) > .5, 0, 0, 7, 13, 8, 4, 7); a[64:96, 136:216] = c
    q = a[121:143, 97:119]; k = np.isin(q, (4, 10, 13)); q[:] = 1; q[9:21, 1:21] = 3; q[:, 0] = 1; q[0] = q[21] = 1; q[:, 21] = 1
    for i, l in enumerate(T('P2_FOE:icon').split('\n')): mono(q, l, 0, 1 + 10 * i, 22, 10, 10, 'roboto-condensed-700', 11)
    return a


def ringfill(b):
    """the ring with the 2 behind the small logo, with the letters that covered it taken out: the colours follow the distance from the middle"""
    yy, xx = np.mgrid[:64, :168]; r = np.hypot(xx - 71, yy - 28); q = np.full(b.shape, 14, 'u1')
    for k in range(0, 31):
        up = (r >= k) & (r < k + 1) & (yy < 17)
        if up.any(): q[(r >= k) & (r < k + 1)] = np.bincount(b[up]).argmax()
    q[r < 17] = 14; q[:21] = b[:21]; q[51:] = b[51:]; return q


@pic(MENU2[1], 'P2EMYD2', 128)
def p2emyd2(a, S):
    a[76:90, 100:148] = 0; mono(a, T('P2_FOE:over'), 84, 76, 72, 14, 10, 'roboto-condensed-500', 13); return a


@pic(MENU2[1], 'P_LVSEL1', 128)
def p_lvsel1(a, S):
    for k, x, y in zip(LEVELS, (40, 80, 120, 96, 136), (32, 32, 32, 48, 48)): word(a, 'LEVEL:' + k, x, y, 40, 16, 7)
    return a


# main menu of Puyo Puyo: sprite -> key (None = empty), rectangle, distance to the left
MENU1 = {20: (None, 248, 240, 8, 0), 21: ('solo', 136, 16, 112, 0), 22: ('duo', 112, 48, 112, 0), 23: ('endless', 0, 16, 136, 0), 24: ('options', 144, 0, 80, 0), 33: (None, 248, 240, 8, 0), 34: ('mode', 0, 240, 144, -16), 35: ('level', 0, 0, 144, -24), 36: ('easy', 0, 32, 64, 0), 37: ('normal', 64, 32, 48, 0), 38: ('hard', 112, 32, 48, 0)}


@pic(MENU2[1], 'MENU01', 256)
def menu01(a, S):
    assert not a[:48, 240:256].any() and not a[240:, :256].any(); a[:48, :240] = 0; a[48:64, 112:240] = 0
    for k, x, y, w, d in MENU1.values():
        if k in ('solo', 'duo', 'endless', 'options'): n = {'options': 60, 'endless': 134}.get(k, 112); soft(a, T('P1_MENU:' + k), x, y, n, 16, 6, 7)
        elif k: mono(a, T('P1_MENU:' + k), x, y, w, 16, 6, 'roboto-condensed-500', 16)
    q = a[0:56, 256:336]; q[1:-1, 1:-1] = 7
    for i, (l, y0, y1, g) in enumerate(zip(T('P1_MENU:practice').split('\n'), (5, 32), (30, 53), ((15, 15, 2, 2, 9, 9, 8, 8, 12, 12, 3, 3, 4, 4, 5), (14, 9, 11, 11, 6, 6, 10)))):
        m = np.zeros((56 * L.SS, 80 * L.SS), bool); L.glyph(m, l, 'baloo-2-800', 5 if i == 0 else 17, 75 if i == 0 else 63, y0, y1, .02); q[cover(m, 1.5) > .5] = 1; k = cover(m) > .5; z = np.array(g)[np.clip((np.arange(56) - y0) * len(g) // (y1 - y0), 0, len(g) - 1)][:, None].repeat(80, 1); q[k] = z[k]
    q = a[66:118, 258:373]; q[q == 15] = 1
    for i, l in enumerate(T('P1_MENU:ends').split('\n')): mono(a, l, 262, 71 + 21 * i, 108, 18, 15, 'roboto-condensed-500', 17)
    return a


@pic(MENU2[1], 'MENU02', 128)
def menu02(a, S):
    """headings of the records, in empty space"""
    a[48:64, :192] = 0; assert not a[128:160, :160].any()
    for k, y, w in (('solo', 128, 128), ('endless', 144, 144)):
        m = hires(w, 16, [(T('P1_MENU:' + k), 'baloo-2-800', 15, w / 2, 8.3, 0, 1.)]); z = np.zeros((16, w), 'u1'); z[cover(m, 1.2) > .35] = 1; k = cover(m); g = np.array([15, 15, 15, 6, 5, 5, 5, 5, 5, 4, 4, 4, 4, 3, 3, 3])[:, None].repeat(w, 1); z[k > .3] = 3; z[k > .55] = g[k > .55]; a[y:y + 16, :w] = z
    return a


# closing words of Puyo Puyo, typed by the program sprite by sprite (16 pixels further each time, with pauses after some):
# line -> x of its first sprite, x where the English starts (None = centred), pieces (key, number of sprites)
TYPED = [(44, 44, [('won1', 5)]), (60, 60, [('won2', 6)]), (128, None, [('so', 4)]), (88, None, [('reason', 6), ('at_all', 4)]), (72, None, [('hell', 7), ('over', 4), ('stop', 1)])]


def typed():
    """-> for the 37 sprites: letters, x and y in the picture, width, distance to the left"""
    f = L.ImageFont.truetype(os.path.join(L.HERE, 'roboto-condensed-500.ttf'), 16); W = lambda t: int(round(f.getlength(t))); R = []; X = Y = 0
    for x0, x1, parts in TYPED:
        line = ''.join(T('P1_ED3:' + k) for k, _ in parts); at = 160 - W(line) // 2 if x1 is None else x1; done = 0; n = 0
        for k, c in parts:
            t = T('P1_ED3:' + k); P = [i for i in range(1, len(t)) if t[i - 1] != ' ' or i == 1 and 0]; assert len(P) >= c - 1; cuts = [0]
            for i in range(1, c): want = W(t) * i / c; cuts.append(min((q for q in P if q > cuts[-1] and sum(p > q for p in P) >= c - 1 - i), key=lambda q: abs(W(t[:q]) - want)))
            for a, b in zip(cuts, cuts[1:] + [len(t)]):
                px, w = W(line[:done + a]), W(line[:done + b]) - W(line[:done + a])
                if X + w + 1 > 176: X = 0; Y += 16
                assert Y < 64; R.append((line, px, X, Y, w, x0 + 16 * n - at - px)); X += w + 1; n += 1
            done += len(t)
    assert len(R) == 37; return R


@pic('PUYO1/PP1_GRP.VDD', 'P1_ED3', 88)
def p1_ed3(a, S):
    a[:] = 0; f = L.ImageFont.truetype(os.path.join(L.HERE, 'roboto-condensed-500.ttf'), 16)
    for line, px, x, y, w, _ in typed(): im = L.Image.new('1', (240, 16), 0); d = L.ImageDraw.Draw(im); d.fontmode = '1'; d.text((0, 8), line, font=f, fill=1, anchor='lm'); a[y:y + 16, x:x + w] = np.asarray(im)[:, px:px + w] * 15
    return a


WHITE, INK = (248, 248, 248), (8, 8, 24)


class Part:
    """a box of a picture, edited with its own palette"""
    def __init__(s, a, box, pal, avoid=()): s.a = a; x, y, w, h = s.b = box; s.P = L.Paint(a[y:y + h, x:x + w].copy(), pal, avoid); s.w, s.h = w, h
    def wipe(s, box, test, r=1.6, more=1):
        x, y, w, h = box; c = s.P.c[y:y + h, x:x + w]; m = test(c.min(-1), c.max(-1)); s.P.erase(box, L.grow(m, r), more)
    def text(s, t, font, size, cx, cy, fill=(WHITE, WHITE), line=((1.3, INK, INK),), angle=0, squeeze=1., pitch=.9): s.P.layer; s.P.put(s.P.layer(t, font, size, cx, cy, angle, fill, line, pitch, squeeze=squeeze), hard=True)
    def done(s): x, y, w, h = s.b; s.a[y:y + h, x:x + w] = s.P.done()


@pic('KOUSIKI/KOU_GRP.VDD', 'KS_SPR', 640)
def ks_spr(a, S):
    """boards, signs and sentences of the official match"""
    pal = lambda n: S.pal('KOUSIKI', 0x3c9c8 + 32 * n, 16); black = lambda lo, hi: hi < 75; white = lambda lo, hi: lo > 200; B = 'baloo-2-800'
    for i, k in enumerate(('match', 'data', 'view', 'make')):       # upright boards: letters below each other, as on the Japanese ones
        q = Part(a, (64 * (i & 1), 104 * (i >> 1), 64, 104), pal(0)); q.wipe((8, 5, 44, 91), black, 2.2); t = T('KS:' + k); n = len(t); z = 21 if n == 5 else 26
        for j, c in enumerate(t): q.text(c, 'lilita-one', z * 1.12, 29, 51 + (j - (n - 1) / 2) * z * .84, ((0, 0, 8),) * 2, ())
        q.done()
    for i, k in enumerate(('up', 'down')):                           # stamps
        z = a[:64, 128 + 64 * i:192 + 64 * i]; v = np.bincount(z[z > 0]).argmax(); y, x = np.mgrid[:64, :64]; r = np.hypot(x - 31.5, y - 31.5); z[r < 27.2] = 0
        z[cover(hires(64, 64, [(l, B, (19, 21)[j], 31.5 + (-1, 2)[j], (22, 41)[j], 14, .9) for j, l in enumerate(T('KS:' + k).split('\n'))])) > .45] = v
    q = Part(a, (256, 32, 112, 88), pal(14)); q.wipe((6, 6, 98, 72), white, 2.3)
    q.text(T('KS:skill'), B, 14.5, 45, 17); q.text(T('KS:kyu'), B, 13, 95, 40, squeeze=.84); q.text(T('KS:won'), B, 12.5, 48, 64, squeeze=.86); q.text(T('KS:lost'), B, 12.5, 93, 64, squeeze=.86); q.done()
    q = Part(a, (256, 120, 96, 40), pal(14)); c = q.P.c[10:30]; v = c[:, 14:30].copy(); c[:, 30:88] = np.concatenate([v[:, ::-1], v] * 2, 1)[:, :58]; q.P.touched[10:30, 30:88] = True; q.wipe((30, 9, 57, 22), white, 1.6); q.text(T('KS:streak'), B, 14, 58, 21); q.done()
    for k, y, h, t in (('fight', 0, 32, 15), ('data2', 40, 40, 19.5), ('matches', 80, 64, 23)): q = Part(a, (368, y, 56, h), pal(1)); q.wipe((4, int(t) - 11, 45, 23), lambda lo, hi: (lo > 215) | (hi < 70), 1.6); v = slice(int(t) - 11, int(t) + 12); q.P.c[v, 43:48] = q.P.c[v, 38:43][:, ::-1]; q.P.touched[v, 43:48] = True; q.text(T('KS:' + k), B, 16 if k != 'matches' else 13.5, 25.5, t, squeeze=1. if k != 'matches' else .8); q.done()
    q = Part(a, (512, 0, 200, 160), pal(14)); q.wipe((8, 6, 184, 44), white, 2.3)
    c = q.P.c[60:160]; c[:, 30:110] = c[:, 110:190][:, ::-1].copy(); c[:, 12:30] = c[:, 30:48][:, ::-1].copy(); q.P.touched[60:160, 12:110] = a[60:160, 524:622] > 0      # the right half has no letters
    left = lambda t, z, x, y: q.text(t, B, z, x + L.ImageFont.truetype(os.path.join(L.HERE, B + '.ttf'), 100).getlength(t) * z / 200, y)
    left(T('KS:skill'), 15, 15, 18.5); q.text(T('KS:kyu'), B, 13, 177, 18.5, squeeze=.95)
    for k, x in (('games', 68), ('won', 122), ('lost', 178)): q.text(T('KS:' + k), B, 12.5, x, 40, squeeze=.8 if k == 'games' else .86)
    for k, y in (('maxchain', 74), ('row', 107)): left(T('KS:' + k), 15, 15, y)
    n = L.ImageFont.truetype(os.path.join(L.HERE, B + '.ttf'), 100).getlength(T('KS:shortest')) * .135; q.text(T('KS:shortest'), B, 13.5, 15 + 46.5, 140.5, squeeze=93 / n)      # the clock starts at 112
    q.done(); q = Part(a, (512, 160, 224, 56), pal(14)); q.wipe((32, 5, 184, 46), white, 2.3); q.text(T('KS:vs'), B, 14, 47, 17)
    for k, x in (('games', 92), ('won', 146), ('lost', 202)): q.text(T('KS:' + k), B, 12.5, x, 40, squeeze=.8 if k == 'games' else .86)
    q.done(); q = Part(a, (256, 160, 160, 48), pal(7)); q.P.c[8:35, 11:142] = q.P.c[9, 12]; q.P.touched[8:35, 11:142] = True; q.text(T('KS:sign'), 'lilita-one', 18.5, 76, 22, ((0, 0, 8),) * 2, (), squeeze=.9); q.done()
    z = a[218:238, 290:349]; dark = z <= 2; q = Part(a, (288, 216, 64, 40), pal(0), (6, 10, 13)); q.wipe((3, 3, 56, 18), lambda lo, hi: hi < 90, 1.4); q.text(T('KS:back'), 'lilita-one', 17, 31, 12, ((0, 0, 8),) * 2, ()); q.done()
    for k, x, y, w in (('begin', 768, 0, 144), ('canmake', 768, 16, 144), ('cansee', 768, 32, 224)): speech(a, T('KS:' + k), x, y, w, pal(15))
    z = (T('KS:name1'), 1184, 48), (T('KS:name2').split()[0], 1232, 32); assert not a[240:256, 1184:1264].any()                # the players' names before they have data: five free places of the letters' page
    for t, x, w in z: n = L.ImageFont.truetype(os.path.join(L.HERE, B + '.ttf'), 100).getlength(t) * .15; q = Part(a, (x, 240, w, 16), pal(15)); q.text(t, B, 15, (w - (1 if w > 40 else 4)) / 2, 7.4, squeeze=min(1, (w - (3 if w > 40 else 5)) / n)); q.done()
    for i, l in enumerate(T('KS:canboth').split('\n')): speech(a, l, 128, 224 + 16 * i, 128, pal(15))
    return a


@pic('KOUSIKI/KOU_GRP.VDD', 'OFF_F0', 256)
def off_f0(a, S):
    """the plate in the middle of the field of the official match"""
    q = Part(a, (72, 40, 16, 64), np.frombuffer(S.C.arc('KOUSIKI/KOU_SEQ.VDD').get('OFFICIAL'), '<u2', 16, 0x3a84)); q.wipe((0, 5, 16, 54), lambda lo, hi: hi < 110, 1.5); q.text(T('OFF_F0:plate'), 'lilita-one', 12, 8, 32, ((16, 8, 0),) * 2, (), angle=-90, squeeze=.96); q.done(); return a


def speech(a, t, x, y, w, pal, font='roboto-condensed-700', size=15, align='l'):
    """a line of white letters with a thin dark outline on nothing"""
    a[y:y + 16, x:x + w] = 0; n = L.ImageFont.truetype(os.path.join(L.HERE, font + '.ttf'), 100).getlength(t) * size / 100; sq = min(1, (w - 3) / n); assert sq > .85, (t, n, w); q = Part(a, (x, y, w, 16), pal); q.text(t, font, size, n * sq / 2 + 1.5 if align == 'l' else w / 2, 8, squeeze=sq, line=((1.05, (0, 16, 24), (0, 16, 24)),)); q.done()


def keys(a, S, x0=448):
    """the function keys of the name entry"""
    for k, x, y in (('hira', 0, 0), ('kata', 0, 16), ('abc', 0, 32), ('back', 32, 0), ('next', 32, 16), ('ins', 32, 32), ('del', 32, 48), ('end', 32, 96)): speech(a, T('KEY:' + k), x0 + x, y, 32, S.pal('KOUSIKI', 0x3e0a4, 16), 'roboto-condensed-500', 12.5, 'r')
    return a


pic('KOUSIKI/KOU_GRP.VDD', 'STREDIT2', 384)(keys)


def comipal(S, o, n=16): return np.frombuffer(S.C.D and S.C.arc('PCOMI/PC1_SEQ.VDD').get('PCOMI1'), '<u2', n, o)


def rings(text, font, size, w, h, cx, cy, squeeze=1., r=2.):
    """coverage of the letters and of the letters with a border of r pixels"""
    K = 8; f = L.ImageFont.truetype(os.path.join(L.HERE, font + '.ttf'), size * K); im = L.Image.new('L', (int(f.getlength(text)) + 8 * K, h * K), 0); t = f.getbbox('H'); L.ImageDraw.Draw(im).text((4 * K, cy * K - (t[1] + t[3]) / 2), text, font=f, fill=255)
    im = im.resize((int(im.width * squeeze), im.height), L.Image.LANCZOS); o = L.Image.new('L', (w * K, h * K), 0); o.paste(im, (int(cx * K - im.width / 2), 0)); m = np.array(o) > 127
    down = lambda q: q.reshape(h, K, w, K).mean((1, 3)); return down(m), down(L.grow(m, r * K))


@pic('PCOMI/PC1_GRP.VDD', 'PCOMI01', 256)
def pcomi01(a, S):
    """menu lines, the wallpaper sign and the pattern of the background"""
    for i, w in enumerate((128, 128, 120, 120, 104, 96, 120, 128, 96)):
        t = T('COMI:%d' % i); y = 32 + 24 * i; f = L.ImageFont.truetype(os.path.join(L.HERE, 'lilita-one.ttf'), 160); q = min(1, (w - 8) / (f.getlength(t) / 10)); n = f.getlength(t) / 10 * q
        m, o = rings(t, 'lilita-one', 16, w, 24, 3 + n / 2, 11, q)
        a[y:y + 24, :w] = np.where(m > .06, 6 + np.round(9 * m), np.where(o > .55, 6, np.where(o > .12, np.clip(np.round(6 - (.55 - o) * 9), 2, 5), 0)))
    a[0:16, 176:240] = 0; m, o = rings(T('COMI:wall'), 'roboto-condensed-700', 13, 64, 14, 32, 7, .98, 1.2); a[0:14, 176:240] = np.where(m > .45, 15, np.where(o > .5, 6, 0))
    b = a[0:24, 256:320]; k = np.isin(b, (6, 11)); b[k] = 10; m, o = rings(T('COMI:logo'), 'lilita-one', 14, 64, 24, 32, 10, .93, 1.5); p = b == 10; b[p] = np.where(m > .45, 6, np.where(o > .5, 11, 10))[p]
    return a


@pic('PCOMI/PC1_GRP.VDD', 'PCOMI02', 256, 8)
def pcomi02(a, S):
    q = Part(a, (0, 0, 176, 40), comipal(S, 0x6ef4, 128)); t = T('COMI:logo'); q.P.c[:, 21:155] = q.P.c[:, 21:22]; q.P.touched[:, 21:155] = True; s = dict(squeeze=.95)
    q.text(t, 'lilita-one', 28, 90, 20.5, ((170, 88, 16),) * 2, ((2, (170, 88, 16), (170, 88, 16)),), **s); q.text(t, 'lilita-one', 28, 88, 19.5, ((255, 255, 96), (246, 80, 72)), ((2, (24, 8, 0), (24, 8, 0)),), **s); q.done(); return a


@pic('PCOMI/PC1_GRP.VDD', 'PCOMI03', 384)
def pcomi03(a, S):
    """function keys, the word "me" of the cards, and three characters the Japanese set lacks"""
    pal = S.pal('KOUSIKI', 0x3e0a4, 16); keys(a, S)
    for k, y in (('auto', 64), ('wall', 80)): speech(a, T('KEY:' + k), 480, y, 32, pal, 'roboto-condensed-500', 12.5, 'r')
    speech(a, T('COMI:me'), 256, 0, 32, pal, 'roboto-condensed-500', 13, 'c')
    for i, c in enumerate('\'"&'):
        m, o = rings(c, 'roboto-condensed-500', 14, 16, 16, 8, 8, 1.15, 1.1); g = np.where(m > .1, np.clip(np.round(3 + 10 * m), 5, 13), np.where(o > .5, 1, 0))
        for x, y in ((0, 96 + 48 * i), (256 + 176 + 16 * i, 192)): assert not np.isin(a[y:y + 16, x:x + 16], range(1, 16)).any(), (c, x, y); a[y:y + 16, x:x + 16] = g
    import comi
    for n, p in comi.PAIR.items():
        m, o = rings(p, 'roboto-condensed-500', 17, 16, 16, 8, 7.5, .88, 1.1); a[n // 16 * 16:n // 16 * 16 + 16, n % 16 * 16:n % 16 * 16 + 16] = np.where(m > .1, np.clip(np.round(3 + 10 * m), 5, 13), np.where(o > .5, 1, 0))
    return a



QMINI = {'P': '110 101 110 100 100', 'u': '101 101 101 101 111', 'y': '101 101 111 001 110', 'o': '111 101 101 101 111', 'M': '10001 11011 10101 10001 10001', 'a': '010 101 111 101 101', 'n': '1001 1101 1011 1001 1001', 'j': '001 001 001 101 111'}
ICON = {'F': '111 100 100 110 100 100 100', 'O': '111 101 101 101 101 101 111', 'E': '111 100 100 110 100 100 111', 'A': '010 101 101 111 101 101 101', 'L': '100 100 100 100 100 100 111'}


@pic('QUEST/RPG_GRP.VDD', 'RPG_SYS1', 128)
def rpg_sys1(a, S):
    """level up (96 x 24 at (128, 104)) and the battle tiles for "the opponent" and "everyone" """
    w, h = 96, 24; q = a[104:128, 128:224]; P = S.pal('QUEST', 0x7c3d8, 16); q[:] = 0; m = hires(w, h, [(T('QUEST:levelup'), 'lilita-one', 22, 46.5, 11, 0, 1.)])
    ink, rim, shade = cover(m), cover(m, 1.3), cover(np.roll(np.roll(m, 2 * L.SS, 0), 2 * L.SS, 1), 1.3); q[shade > .5] = 15
    R = np.array([(255, 16, 8), (255, 107, 57), (255, 156, 49), (255, 206, 25), (238, 238, 49), (156, 230, 25), (82, 206, 82)], float); c = L.rgb(P); ok = np.array([2, 5, 8, 10, 12, 9, 6, 13, 14])
    for y in range(h):
        for x in range(w):
            if rim[y, x] < .5: continue
            t = np.clip((x - 3) / 86, 0, 1) * (len(R) - 1); i = min(int(t), len(R) - 2); v = R[i] + (R[i + 1] - R[i]) * (t - i); k = np.clip(ink[y, x] * 1.15, 0, 1); v = v * k + c[14] * (1 - k); q[y, x] = ok[((c[ok] - v) ** 2 * [2, 4, 3]).sum(1).argmin()]
    for k, x in (('QUEST:foe', 114), ('QUEST:all', 130)):
        q = a[44:53, x:x + 12]; assert set(np.unique(q)) <= {0, 1, 3, 9, 12}, np.unique(q); q[q != 1] = 3; b = np.concatenate([np.pad(bits(ICON[c]), ((0, 0), (0, 1))) for c in T(k)], 1); q[1:8][b > 0] = 12
    return a




@pic('QUEST/RPG_GRP.VDD', 'TOWN0_E', 128)
def town0_e(a, S):
    """banner of the stall that sells Puyo Manju: written along the banner, which leans to the right"""
    for y in range(48, 87):                                 # cloth without letters: light on the left, dark on the right
        r = a[y, 64:84]; i = 7 + round((y - 48) * 4 / 39); e = max([x for x in range(i, 18) if r[x] == 3], default=i + 8); n = e - i
        for x in range(i, e): k = (x - i) / n; r[x] = 9 if k < .2 else 7 if k < .55 else 6
        r[i - 2:i][np.isin(r[i - 2:i], (12, 13, 14, 15))] = 9
    t = np.concatenate([np.pad(bits(QMINI[c]), ((0, 0), (0, 1))) if c != ' ' else np.zeros((5, 1), int) for c in T('QUEST:manju')], 1); n = t.shape[1] - 1; assert n <= 39, n
    for i in range(n):
        y = 48 + i; x = 72 + round(i * 3 / 38)
        for j in range(5):
            if t[4 - j, i]: a[y, x + j] = 15
    return a


@pic('QUEST/RPG_GRP.VDD', 'MAP11', 384, 8)
def map11(a, S):
    """wedding hall: the pink writing on the white board, left of the cake"""
    a[27:47, 70:195] = 1; a[47:53, 70:189] = 1; a[46:50, 188:191][a[46:50, 188:191] >= 199] = 1; w, h = 124, 26; b = a[27:53, 70:70 + w]
    m = cover(hires(w, h, [(t, 'baloo-2-800', 14.5, 60, 7 + 12.5 * i, 0, .95) for i, t in enumerate(T('QUEST:wedding').split('\n'))]))
    for lo, v in ((.12, 251), (.3, 242), (.5, 225), (.75, 199)): b[m > lo] = v
    return a



HO = [bits(g) for g in ('1101100000 1101100000 1101100000 1111100000 1111100110 1101101001 1101101001 1101101001 1101100110',
                        '1010000 1010000 1010111 1110101 1010101 1010111', '1010000 1010000 1010000 1110111 1010101 1010101 1010111')]


@pic('PUYO2/PP2_GRP.VDD', 'KUDAKE', 128)
def kudake(a, S):
    """flying laughter, three sizes in two colours"""
    assert T('KUDAKE:ho') == 'Ho'
    for x, y, c in ((128, 16, (5, 3, 2)), (168, 16, (11, 9, 8)), (208, 16, (5, 3, 2)), (0, 32, (11, 9, 8)), (40, 32, (5, 3, 2))):
        a[y:y + 11, x + 2:x + 14] = 0; a[y:y + 11, x + 19:x + 29] = 0; a[y:y + 11, x + 32:x + 39] = 0
        for g, dx, w in ((HO[0], 2, 12), (HO[1], 19, 10)):
            m = np.zeros((11, w), bool); n, k = g.shape; x0 = (w - k) // 2; y0 = 1; m[y0:y0 + n, x0:x0 + k] = g > 0; q = a[y:y + 11, x + dx:x + dx + w]; q[L.grow(m, 1.5)] = 1
            for i in range(w): q[m[:, i], i] = c[0] if i < w * .4 else c[1] if i < w * .75 else c[2]
        a[y + 1:y + 8, x + 32:x + 39][HO[2] > 0] = c[2]
    return a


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
    A = C.arc('PUYO1/PP1_SEQ.VDD'); s = bytearray(A.get('PP1_TTL'))
    for i, (_, _, u, v, w, xo) in enumerate(typed()): assert struct.unpack_from('<2h', s, 0xb50 + 16 + 12 * i) == (16, 16); struct.pack_into('<4H2h', s, 0xb50 + 12 + 12 * i, u, v, w, 16, xo, 0)
    A.set('PP1_TTL', s)
    for e in 'PUYO1/PP1_SEQ.VDD', 'PUYO2/PP2_SEQ.VDD':
        A = C.arc(e); d = 0x1c if 'PUYO1' in e else 0; s = bytearray(A.get('MENU2'))
        for i, xo in enumerate((8, 0, 0, 8, 24, 24, 0)): rect(0x4c50 + d, 149 + i, ((0, 152, 96, 16), (0, 168, 112, 16), (0, 184, 112, 16), (0, 200, 96, 16), (0, 216, 64, 16), (80, 216, 64, 16), (0, 232, 112, 16))[i], (256, 96 + 16 * i, 176, 16, xo, 0))
        rect(0x4c50 + d, 143, (48, 64, 56, 24), (48, 64, 72, 24, 8, 0)); here = [i for i in range(148) if struct.unpack_from('<4H', s, 0x4c50 + d + 12 + 12 * i) == (120, 16, 16, 8)]; assert len(here) == 1; rect(0x4c50 + d, here[0], (120, 16, 16, 8), (448, 96, 24, 8, 4, 0))
        o = findsheet(s, (152, 88, 72, 24), 18)
        for n, r in rule_rects().items(): rect(o, n, struct.unpack_from('<4H', s, o + 12 + 12 * n), r + (0, 0))
        o = 0x6234 + d; seen = set()
        for i in range(60):
            q = struct.unpack_from('<4H', s, o + 12 + 12 * i)
            if q in EDITOR and q not in seen: k, u, v, w, xo = EDITOR[q]; seen.add(q); rect(o, i, q, (u, v, w, 16, xo, 0))
        assert len(seen) == len(EDITOR), set(EDITOR) - seen; A.set('MENU2', s)
        s = bytearray(A.get('MENU1'))
        for n, (k, u, v, w, xo) in MENU1.items(): rect(0x30d8, n, struct.unpack_from('<4H', s, 0x30d8 + 12 + 12 * n), (u, v, w, 16, xo, 0))
        for n, r in ((13, (0, 128, 128, 16, 0, 0)), (14, (0, 144, 144, 16, 8, 0)), (15, (0, 48, 8, 8, 0, 0))): rect(0x32dc, n, (n * 64 - 832, 48, 64, 16), r)
        A.set('MENU1', s)
    k = C.exe('KOUSIKI'); o = k.off(0x80010774)                      # default names: column and row of every letter, two players of eight
    for i, n in enumerate(((250, 251, 252), (253, 254, 253, 254))): n += (255,) * (8 - len(n)); struct.pack_into('<8i', k.d, o + 32 * i, *[v & 15 for v in n]); struct.pack_into('<8i', k.d, o + 64 + 32 * i, *[v >> 4 for v in n])
    # lines of the rule select: "It's" first, then the rule, centred on 160
    R = rule_rects()
    for va, n in RULE_LINES.items(): o = x.off(va); assert struct.unpack_from('<h', x.d, o)[0] == -15; w = sum(R[i][2] for i in n); struct.pack_into('<%dh' % (len(n) + 3), x.d, o + 2, 160 - w // 2, 184, *n, -1)


def findsheet(s, r, n):
    """start of the sprite list whose sprite n has rectangle r"""
    i = [o for o in range(0, len(s) - 12, 2) if struct.unpack_from('<4H', s, o) == r]; assert len(i) == 1, i; return i[0] - 12 - 12 * n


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
