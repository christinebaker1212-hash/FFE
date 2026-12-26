"""Development helper: drew the big letter shapes of script/rta/gfx/logo.txt except the hand-drawn ones (needs PIL and the Inter font; the build itself only reads
the text file).  Each shape is a 1-bit letter mask; colours, rims and shading are added by graphics.py from the original artwork."""
import sys
from PIL import Image, ImageDraw, ImageFont
F = '/usr/share/fonts/opentype/inter/InterDisplay-Black.otf'; K = 8
def mask(text, cap, w, gap=2, slant=0.0, desc=3, font=F, thr=118):
    """letters cap rows high, squeezed to w columns, gap columns between them, desc rows for tails"""
    f = ImageFont.truetype(font, 400); a = f.getbbox('H'); s = cap * K / (a[3] - a[1]); g = []
    for c in text:
        if c == ' ': g.append(None); continue
        b = f.getbbox(c); im = Image.new('L', (b[2] - b[0] + 4, int((a[3] - a[1]) * 1.6)), 0); ImageDraw.Draw(im).text((2 - b[0], -a[1] + 40), c, font=f, fill=255); g.append((im, b[2] - b[0], c))
    n = len(text) - 1; sp = sum(x is None for x in g); ink = sum(x[1] for x in g if x) * s / K
    room = w - (n - 2 * sp) * gap - sp * 5; q = min(1.0, room / ink); H = cap + desc + 1; out = [[0] * (w + 2) for _ in range(H)]; x = 0
    for t in g:
        if t is None: x += 5 - gap; continue
        im, iw = t[:2]; cw = max(2, round(iw * s / K * q)); top = 40; ph = (a[3] - a[1]) / cap
        c = im.crop((2, 0, 2 + iw, im.height)).resize((cw * K, round(im.height * s)), Image.LANCZOS); px = c.load(); o = round(top * s)
        for y in range(-1, H - 1):
            for i in range(cw):
                v = [px[i * K + dx, o + y * K + dy] if 0 <= o + y * K + dy < c.height else 0 for dx in range(K) for dy in range(K)]
                if sum(v) / len(v) >= thr and 0 <= y + 1 < H and x + i < w + 2: out[y + 1][x + i] = 1
        if t[2] == 'i' and cap == 15:                  # keep the dot of the i apart
            for i in range(cw): out[4][x + i] = 0
        x += cw + gap
    if slant:
        out = [[0] * int((H - 1 - y) * slant) + r + [0] * (int(H * slant) - int((H - 1 - y) * slant)) for y, r in enumerate(out)]
    W = max(i for r in out for i, v in enumerate(r) if v) + 1
    return [r[:W] for r in out]
if __name__ == '__main__':
    D = '/usr/share/fonts/opentype/inter/InterDisplay-ExtraBold.otf'
    T = [('Make a Game', 14, 114), ('Make Data', 14, 96), ('Options', 14, 78), ('Trade Data', 14, 104), ('Turbo File', 14, 96), ('Jewel Keeper', 14, 115), ('Tutorial', 14, 80),
         ('Make a Game!', 15, 124), ('Pick the Setting!', 15, 160), ('Decide Where It Starts!', 15, 220), ('Where Is It Set?', 15, 150), ('Time to Create!', 15, 150),
         ('Pick a Name!', 15, 124), ('Main', 12, 50, 2, 0, 1, D, 128), ('Cable', 12, 52, 2, 0, 1, D, 128), ('Maker', 21, 56, 2, .16, 1, D), ('Advance', 12, 80, 2, .16, 1, D, 128)]
    o = open(sys.argv[1], 'w'); o.write('# big letter shapes, made by tools/rta/make_logo.py; row 0 is one row above the capitals\n')
    for t in T:
        m = mask(*t); o.write('@%s\n' % t[0] + '\n'.join(''.join('.#'[v] for v in r) for r in m) + '\n')
def gray(text, font, size, out):
    """smooth letters for the ending pictures, 16 levels"""
    f = ImageFont.truetype(font, size * 4); b = f.getbbox(text); im = Image.new('L', (b[2] - b[0] + 16, b[3] - b[1] + 16), 0)
    ImageDraw.Draw(im).text((8 - b[0], 8 - b[1]), text, font=f, fill=255); im = im.resize((im.width // 4 + 1, im.height // 4 + 1), Image.BOX)
    out.write('@%s\n' % text)
    for y in range(im.height): out.write(''.join('.123456789abcdef'[im.getpixel((x, y)) // 17] for x in range(im.width)) + '\n')
if __name__ == '__main__' and len(sys.argv) > 2:
    o = open(sys.argv[2], 'w'); o.write('# lettering of the ending pictures (levels 0-f), made by tools/rta/make_logo.py\n'); D = '/usr/share/fonts/opentype/inter/InterDisplay-'
    gray('The End', D + 'Bold.otf', 25, o); gray('All Done', D + 'Black.otf', 30, o); gray('End', '/usr/share/fonts/truetype/freefont/FreeSerifBoldItalic.ttf', 42, o)
