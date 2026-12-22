"""Draws the English lettering used in pictures and movies into assets/ff9/pics/*.png (white on black = coverage).
Run by hand after a change of script/ff9/pictures.json; the build only reads the PNG files.
Typefaces: GNU FreeSerif, Caladea (both free licences)."""
import json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '..', '..'); OUT = ROOT + '/assets/ff9/pics/'
F = '/usr/share/fonts/truetype/'
FACE = {'serif': F + 'freefont/FreeSerif.ttf', 'bold': F + 'freefont/FreeSerifBold.ttf', 'caladea': F + 'crosextra/Caladea-Bold.ttf', 'italic': F + 'freefont/FreeSerifItalic.ttf'}
T = {r['id']: r['en'] for r in json.load(open(ROOT + '/script/ff9/pictures.json'))}
K = 8
def line(text, face, size, sx=1.0, track=0.0):
    """coverage of one line: array [h, w], baseline row; size in pixels, sx = horizontal scale, track = extra pixels between letters"""
    f = ImageFont.truetype(FACE[face], round(size * K)); f.set_variation_by_name if 0 else None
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
        g, b = line(T['ending:%d' % k], 'serif', 15, track=.3); x0 = x if how == 'l' else round(x - g.shape[1] / 2); y = k * 24 + 16 - round(b)
        assert x0 > 10 and x0 + g.shape[1] < 310; a[y:y + g.shape[0], x0:x0 + g.shape[1]] = g; print(T['ending:%d' % k], x0, g.shape)
    save('ending', np.clip(a * 1.25, 0, 1))
if __name__ == '__main__': ending()
