"""Card name bars (CARD/CARD.ALL: 66 8bpp 150x180 TIMs, each with its own 256-colour CLUT).
The bar (rows 163..175, x 4..145) holds the card number (left) and the katakana name,
right-aligned at x 139. The name is erased to the bar colour and redrawn in English:
anti-aliased bold sans, white with the original's dark drop shadow, quantised to the card's
palette; names too long for x 32..139 are condensed horizontally."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
import tim
from PIL import Image, ImageDraw, ImageFont

FONT = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'
NAMES = ['Protagonist', 'Hououmon', 'HerculesKabuterimon', 'MegaSeadramon', 'TonosamaGekomon',
         'Vamdemon', 'MetalGreymon', 'Mamemon', 'Monzaemon', 'SkullGreymon', 'MetalMamemon',
         'Vademon', 'Andromon', 'Giromon', 'Etemon', 'Megadramon', 'Piccolomon', 'Digitamamon',
         'Gekomon', 'WaruMonzaemon', 'Jijimon', 'Great King Sukamon', 'Jureimon', 'Guardromon',
         'Hagurumon', 'Brachimon', 'Greymon', 'Devimon', 'Airdramon', 'Tyrannomon', 'Meramon',
         'Seadramon', 'Kabuterimon', 'Angemon', 'Birdramon', 'Garurumon', 'Yukidarumon', 'Whamon',
         'Unimon', 'Ogremon', 'Shellmon', 'Centarumon', 'Bakemon', 'Drimogemon', 'Monochromon',
         'Leomon', 'Coelamon', 'Cockatrimon', 'Kuwagamon', 'Mojyamon', 'Igamon', 'Penmon',
         'Otamamon', 'Tentomon', 'Yanmamon', 'Gotsumon', 'Flarerizamon', 'ToyAgumon',
         'PetitMeramon', 'Tankmon', 'Goburimon', 'Numemon', 'Vegiemon', 'Sukamon', 'Nanimon',
         'Mugendramon']
Y0, Y1 = 163, 176          # bar interior rows
X0, X1 = 33, 140           # name area (number + shadow end at x 29), right edge (exclusive)
BASE = 173                 # baseline row (kana bottom)
SIZE = 12


def rgb(c):
    return ((c & 31) << 3, (c >> 5 & 31) << 3, (c >> 10 & 31) << 3)


def text_mask(text):
    f = ImageFont.truetype(FONT, SIZE)
    l, t, r, b = f.getbbox(text)
    im = Image.new('L', (r - l + 4, 24), 0)
    ImageDraw.Draw(im).text((2 - l, 16), text, font=f, fill=255, anchor='ls')
    bb = im.getbbox()
    im = im.crop((bb[0], 0, bb[2], 24))
    return im                          # baseline at row 16


def redraw(t, text):
    idx = t.indices()
    pal = [rgb(c) for c in t.clut[0]]
    from collections import Counter
    bg = Counter(idx[y][x] for y in range(Y0, Y1) for x in range(X0, X1)).most_common(1)[0][0]
    # fill/shadow colours: brightest and darkest palette entries used inside the old name
    used = Counter(idx[y][x] for y in range(Y0, Y1) for x in range(X0, X1) if idx[y][x] != bg)
    lum = lambda i: sum(pal[i])
    fill = max(used, key=lum); shade = min(used, key=lum)
    for y in range(Y0, Y1):
        for x in range(X0 - 2, X1):
            idx[y][x] = bg
    m = text_mask(text)
    room = X1 - X0 - 2                 # leave the shadow column
    if m.width > room:
        m = m.resize((room, m.height), Image.LANCZOS)
    x0 = X1 - 2 - m.width
    sh = (1, 1)
    def put(px, py, a, col):
        if not (X0 <= px < X1 and Y0 <= py < Y1) or a == 0:
            return
        cur = pal[idx[py][px]]
        want = tuple(cur[k] + (col[k] - cur[k]) * a / 255 for k in range(3))
        idx[py][px] = min(range(len(pal)), key=lambda i: sum((pal[i][k] - want[k]) ** 2 for k in range(3)))
    for yy in range(m.height):
        for xx in range(m.width):
            a = m.getpixel((xx, yy))
            put(x0 + xx + sh[0], BASE - 16 + yy + sh[1], a, pal[shade])
    for yy in range(m.height):
        for xx in range(m.width):
            a = m.getpixel((xx, yy))
            put(x0 + xx, BASE - 16 + yy, a, pal[fill])
    t.put_indices(idx)


def apply(data):
    d = bytearray(data)
    ts = list(tim.find(d))
    assert len(ts) == len(NAMES) == 66
    for t, n in zip(ts, NAMES):
        redraw(t, n)
    return bytes(d)
