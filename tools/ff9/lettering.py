"""Draws the English lettering used in pictures and movies into assets/ff9/pics/*.png (white on black = coverage).
Run by hand after a change of script/ff9/pictures.json; the build only reads the PNG files.
Typefaces: GNU FreeSerif, Caladea, Carlito (all free licences)."""
import json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '..', '..'); OUT = ROOT + '/assets/ff9/pics/'
F = '/usr/share/fonts/truetype/'
FACE = {'serif': F + 'freefont/FreeSerif.ttf', 'bold': F + 'freefont/FreeSerifBold.ttf', 'caladea': F + 'crosextra/Caladea-Bold.ttf', 'sans': F + 'crosextra/Carlito-Regular.ttf', 'sansbold': F + 'crosextra/Carlito-Bold.ttf'}
T = {r['id']: r['en'] for r in json.load(open(ROOT + '/script/ff9/pictures.json'))}
K = 8
def line(text, face, size, sx=1.0, track=0.0):
    """coverage of one line: array [h, w], baseline row; size in pixels, sx = horizontal scale, track = extra pixels between letters"""
    f = ImageFont.truetype(FACE[face], round(size * K))
    asc, desc = f.getmetrics(); x = K * 4; im = Image.new('L', (int(f.getlength(text) + track * K * len(text)) + 12 * K, asc + desc + 4 * K)); d = ImageDraw.Draw(im)
    if track:
        for i, c in enumerate(text):
            d.text((x, 2 * K), c, 255, f); x += f.getlength(text[i:i + 2]) - f.getlength(text[i + 1:i + 2]) + track * K
    else: d.text((x, 2 * K), text, 255, f)
    w, h = round(im.width * sx / K), round(im.height / K); im = im.resize((w * 4, h * 4), Image.BOX).resize((w, h), Image.BOX)
    a = np.asarray(im).astype('f4') / 255; c = np.nonzero(a.max(0) > .03)[0]; r = np.nonzero(a.max(1) > .03)[0]
    return a[r[0]:r[-1] + 1, c[0]:c[-1] + 1], (asc + 2 * K) / K - r[0]
def save(name, a):
    os.makedirs(OUT, exist_ok=True); Image.fromarray(np.clip(a * 255 + .5, 0, 255).astype('u1')).save(OUT + name + '.png', optimize=True)

# the ending: seven lines, each on a 320 x 24 strip, baseline on row 16; places follow the Japanese lines
def ending():
    P = [('c', 159), ('l', 35), ('c', 222), ('c', 160), ('l', 68), ('c', 227), ('c', 160)]; a = np.zeros((7 * 24, 320), 'f4')
    for k, (how, x) in enumerate(P):
        z = 15
        while line(T['ending:%d' % k], 'serif', z, track=.3)[0].shape[1] > 284: z -= .25
        g, b = line(T['ending:%d' % k], 'serif', z, track=.3); x0 = x if how == 'l' else round(x - g.shape[1] / 2); y = k * 24 + 16 - round(b)
        assert x0 > 10 and x0 + g.shape[1] < 310; a[y:y + g.shape[0], x0:x0 + g.shape[1]] = g; print(T['ending:%d' % k], x0, g.shape)
    save('ending', np.clip(a * 1.25, 0, 1))

def place(a, text, face, size, x, base, how='l', **k):
    """x: left edge, middle or right edge; base: baseline row"""
    g, b = line(text, face, size, **k); w = g.shape[1]; x0 = {'l': x, 'c': round(x - w / 2), 'r': x - w}[how]; y0 = base - round(b); h, W = a.shape
    assert x0 >= 0 and x0 + w <= W and y0 >= 0 and y0 + g.shape[0] <= h, (text, x0, w, W, y0, g.shape[0], h)
    a[y0:y0 + g.shape[0], x0:x0 + w] = np.maximum(a[y0:y0 + g.shape[0], x0:x0 + w], g); return w

def continents():
    a = np.zeros((4 * 64, 128), 'f4')
    for k in range(4):
        u, l = T['continent:%d' % k].split('/'); s = 21
        while line(u, 'bold', s)[0].shape[1] > 118: s -= .25
        place(a[k * 64:k * 64 + 64], u, 'bold', s, 64, 29, 'c'); place(a[k * 64:k * 64 + 64], l, 'bold', 21, 64, 50, 'c')
    save('continents', np.clip(a * 1.1, 0, 1))
def small():
    a = np.zeros((18, 120), 'f4'); print('discard', place(a, T['discard'], 'caladea', 12.5, 60, 13, 'c', sx=.94)); save('discard', np.clip(a * 1.15, 0, 1))
    a = np.zeros((26, 120), 'f4'); print('disc', place(a, T['disc'], 'serif', 17, 1, 17, sx=.8)); save('disc', np.clip(a * 1.3, 0, 1))
    a = np.zeros((37, 90), 'f4')
    for i, t in enumerate(T['wrongdisc'].split('/')): print('wrongdisc', place(a, t, 'serif', 14, 45, 13 + 17 * i, 'c', sx=.96))
    save('wrongdisc', np.clip(a * 1.3, 0, 1))
#            title: x, baselines, side, size; quote: x, first baseline, side
CARDS = [('zidane', 12, 34, 'l', 32, 310, 24, 'r'), ('vivi', 310, 32, 'r', 30, 8, 96, 'l'), ('steiner', 10, 32, 'l', 28, 312, 22, 'r'), ('quina', 310, 32, 'r', 30, 8, 24, 'l'),
         ('dagger', 310, 32, 'r', 30, 8, 24, 'l'), ('freya', 12, 34, 'l', 30, 312, 24, 'r'), ('salamander', 312, 32, 'r', 24, 8, 58, 'l'), ('eiko', 10, 34, 'l', 30, 312, 60, 'r')]
def cards():
    a = np.zeros((8 * 224, 320), 'f4')
    for k, (n, x, y, how, size, qx, qy, qh) in enumerate(CARDS):
        c = a[k * 224:k * 224 + 224]; wt = [place(c, t, 'bold', size, x, y + 28 * i, how) for i, t in enumerate(T[n + ':title'].split('/'))]
        q = T[n + ':quote'].split('/'); W = [line(t, 'sansbold', 13.5)[0].shape[1] for t in q]; left = qx if qh == 'l' else qx - max(W)
        for i, t in enumerate(q): place(c, t, 'sansbold', 13.5, left, qy + 16 * i)
        print(n, wt, left, max(W))
    save('cards', np.clip(a * 1.1, 0, 1))
if __name__ == '__main__': ending(); continents(); small(); cards()
