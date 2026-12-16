"""Japanese lettering in battle textures (battle file table, root 26).

  odin    4bpp 512x256, 斬 鉄 剣 brush characters, one per 128x128 cell (Odin's Zantetsuken)
  seifer  8bpp 384x256, the same three squeezed to 64x128 cells plus 返し (Seifer's counter to it)
  sfx     4bpp 224x120, comic sound words プス and スカ next to a speech balloon
  dummy   8bpp 128x128, the dummy monster's cardboard: ダミー in its mouth, ゴメンネ down a strip

Each is found on every disc by the SHA-1 of the original TIM (file index on disc 1 tried first).
The English lettering is drawn from PNG masks in assets/ff8/battle/ (white = ink), made by
`battlegfx.py make-assets` from the DejaVu fonts, so building needs no fonts.

usage: battlegfx.py make-assets | preview BIN OUTDIR"""
import hashlib, os, struct, sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageFilter
sys.path.insert(0, os.path.dirname(__file__))
import tim

HERE = os.path.dirname(os.path.abspath(__file__))
ASSETS = os.path.join(HERE, '..', '..', 'assets', 'ff8', 'battle')
SERIF = '/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf'
SANS = '/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf'

# name: (disc-1 file index, TIM offset, SHA-1 of the TIM bytes)
TARGETS = {
    'odin': (553, 0x0, None), 'seifer': (741, 0x0, None),
    'sfx': (417, 0x0, None), 'dummy': (167, 0x1E18, None),
}
SHA = {}   # filled from assets/ff8/battle/sha1.txt

# brush cells: (x0, y0, x1, y1, word, horizontal squeeze)
CELLS = {
    'odin': [(0, 128, 128, 256, 'ZAN', 1), (128, 128, 256, 256, 'TETSU', 1), (128, 0, 256, 128, 'KEN', 1)],
    'seifer': [(0, 128, 64, 256, 'ZAN', 2), (64, 128, 128, 256, 'TETSU', 2), (64, 0, 128, 128, 'KEN', 2),
               (256, 100, 384, 256, 'COUNTER', 2)],
}
SFX = [(0, 4, 100, 64, 'PFFT'), (0, 64, 100, 120, 'DUD')]
DUMMY_SIGN = (90, 2, 128, 112, 'SORRY')
DUMMY_MOUTH = (11, 52, 39, 110, 'DUMMY')

# ---------------------------------------------------------------- indexed TIM access

class Indexed:
    def __init__(self, data, off):
        self.d = bytearray(data); self.t = tim.parse(bytes(data), off)
        self.bpp = self.t['bpp']; self.H = self.t['h']
        self.W = self.t['w'] * (4 if self.bpp == 0 else 2)
        p = self.t['pixoff']; raw = np.frombuffer(bytes(self.d[p:p + self.t['w'] * 2 * self.H]), np.uint8)
        if self.bpp == 0:
            a = np.zeros((self.H, self.W), np.uint8); r = raw.reshape(self.H, self.W // 2)
            a[:, 0::2] = r & 15; a[:, 1::2] = r >> 4
        else:
            a = raw.reshape(self.H, self.W).copy()
        self.idx = a
        self.pal = np.array([tim.c15(v)[:3] for v in self.t['cluts'][0]], float)
    def save(self):
        p = self.t['pixoff']
        if self.bpp == 0:
            r = (self.idx[:, 0::2] | (self.idx[:, 1::2] << 4)).astype(np.uint8)
        else:
            r = self.idx.astype(np.uint8)
        self.d[p:p + r.size] = r.tobytes()
        return bytes(self.d)
    def nearest(self, rgb, allow0=False):
        dist = ((self.pal - np.array(rgb, float)) ** 2).sum(1)
        if not allow0: dist[0] = 1e18
        return int(dist.argmin())

# ---------------------------------------------------------------- assets

def fit_font(path, word, w, h, cap):
    for size in range(200, 6, -1):
        f = ImageFont.truetype(path, size)
        x0, y0, x1, y1 = f.getbbox(word)
        if x1 - x0 <= w and y1 - y0 <= min(h, cap): return f
    return ImageFont.truetype(path, 6)

def text_mask(path, word, w, h, cap, vertical=False):
    """White-on-black 'L' image w x h with the word centred (letters stacked if vertical)."""
    im = Image.new('L', (w, h), 0); d = ImageDraw.Draw(im)
    if vertical:
        n = len(word); step = h / n
        f = fit_font(path, 'W', w, int(step * 0.92), int(step * 0.92))
        for k, ch in enumerate(word):
            x0, y0, x1, y1 = f.getbbox(ch)
            d.text(((w - (x1 - x0)) / 2 - x0, k * step + (step - (y1 - y0)) / 2 - y0), ch, 255, font=f)
        return im
    f = fit_font(path, word, w, h, cap)
    x0, y0, x1, y1 = f.getbbox(word)
    d.text(((w - (x1 - x0)) / 2 - x0, (h - (y1 - y0)) / 2 - y0), word, 255, font=f)
    return im

def make_assets():
    os.makedirs(ASSETS, exist_ok=True)
    for name, cells in CELLS.items():
        for x0, y0, x1, y1, word, sq in cells:
            w, h = (x1 - x0) * sq, y1 - y0
            m = text_mask(SERIF, word, w - 10, h - 10, int((h - 10) * 0.8))
            big = Image.new('L', (w, h), 0); big.paste(m, (5, 5))
            big = big.resize((x1 - x0, h), Image.LANCZOS)
            big.save(os.path.join(ASSETS, '%s_%s.png' % (name, word.lower())))
    for x0, y0, x1, y1, word in SFX:
        text_mask(SANS, word, (x1 - x0) - 12, (y1 - y0) - 12, 60).save(os.path.join(ASSETS, 'sfx_%s.png' % word.lower()))
    for x0, y0, x1, y1, word in (DUMMY_SIGN, DUMMY_MOUTH):
        text_mask(SANS, word, x1 - x0, y1 - y0, 999, vertical=True).save(
            os.path.join(ASSETS, 'dummy_%s.png' % word.lower()))

def asset(name):
    return np.asarray(Image.open(os.path.join(ASSETS, name)).convert('L')).astype(float) / 255

# ---------------------------------------------------------------- edits

def brush(img, cells, name):
    for x0, y0, x1, y1, word, sq in cells:
        a = asset('%s_%s.png' % (name, word.lower()))
        img.idx[y0:y1, x0:x1] = 0
        for yy, xx in zip(*np.nonzero(a > 0.04)):
            v = a[yy, xx] * 255
            img.idx[y0 + yy, x0 + xx] = img.nearest((v, v, v))

def sfx(img):
    img.idx[0:120, 0:100] = 0
    for x0, y0, x1, y1, word in SFX:
        a = asset('sfx_%s.png' % word.lower())
        ink = np.zeros((y1 - y0, x1 - x0)); ink[6:6 + a.shape[0], 6:6 + a.shape[1]] = a
        ring = np.asarray(Image.fromarray((ink * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(7))).astype(float) / 255
        black, white = img.nearest((16, 16, 16)), 15
        for yy in range(ink.shape[0]):
            for xx in range(ink.shape[1]):
                k, r = ink[yy, xx], ring[yy, xx]
                if r < 0.1: continue
                v = 255 * (1 - k)            # white outline, black letters
                img.idx[y0 + yy, x0 + xx] = img.nearest((v, v, v)) if k > 0.05 or r > 0.5 else img.idx[y0 + yy, x0 + xx]

def dummy(img):
    rgb = img.pal[img.idx]
    lum = rgb.sum(2) / 3
    # the cardboard strip: dark marker strokes -> the board colour
    x0, y0, x1, y1, word = DUMMY_SIGN
    board = img.nearest((28 * 8.2, 23 * 8.2, 18 * 8.2))
    sub = img.idx[y0:y1, x0:x1]; sub[lum[y0:y1, x0:x1] < 150] = board
    a = asset('dummy_sorry.png')
    ink = img.nearest((8, 8, 8))
    for yy, xx in zip(*np.nonzero(a > 0.45)): img.idx[y0 + yy, x0 + xx] = ink
    # the mouth: dark strokes on red -> red, then the word in dark red
    x0, y0, x1, y1, word = DUMMY_MOUTH
    red = rgb[y0:y1, x0:x1]; is_red = (red[..., 0] > 100) & (red[..., 1] < 80)
    fill = img.nearest(tuple(np.median(red[is_red], 0)))
    sub = img.idx[y0:y1, x0:x1]
    dark = (lum[y0:y1, x0:x1] < 60)
    # only strokes inside the red area (not the outline of the mouth): red on both sides in a row
    for yy in range(sub.shape[0]):
        row = is_red[yy]
        if not row.any(): continue
        l, r = np.nonzero(row)[0][[0, -1]]
        for xx in range(l, r + 1):
            if dark[yy, xx]: sub[yy, xx] = fill
    a = asset('dummy_dummy.png')
    ink = img.nearest((24, 6, 6))
    for yy, xx in zip(*np.nonzero(a > 0.45)): img.idx[y0 + yy, x0 + xx] = ink

EDIT = {'odin': lambda i: brush(i, CELLS['odin'], 'odin'), 'seifer': lambda i: brush(i, CELLS['seifer'], 'seifer'),
        'sfx': sfx, 'dummy': dummy}

# ---------------------------------------------------------------- build

def load_sha():
    if SHA: return SHA
    for line in open(os.path.join(ASSETS, 'sha1.txt')):
        k, v = line.split(); SHA[k] = v
    return SHA

def tim_bytes(data, off):
    t = tim.parse(bytes(data), off); return bytes(data[off:t['end']])

def locate(D, btab, name):
    """(file index, offset) of the target's TIM on this disc."""
    i0, off, _ = TARGETS[name]; want = load_sha()[name]
    order = [i0] + [i for i in range(len(btab)) if i != i0]
    for i in order:
        l, s = btab[i]
        if s < 0x20: continue
        x = D.get(l, s)
        if i == i0 or True:
            for o in ([off] if i == i0 else []) + [k for k in range(0, len(x) - 8, 4) if x[k:k + 8] in (b'\x10\0\0\0\x08\0\0\0', b'\x10\0\0\0\x09\0\0\0')]:
                try:
                    if hashlib.sha1(tim_bytes(x, o)).hexdigest() == want: return i, o
                except Exception: pass
    raise KeyError(name)

def apply(b):
    for name in TARGETS:
        i, o = locate(b.D, b.btab, name)
        data = b.new.get(('b', i), b.D.get(*b.btab[i]))
        orig = tim_bytes(b.D.get(*b.btab[i]), o)
        o2 = bytes(data).find(orig)        # the file may have been rebuilt (monster text)
        assert o2 >= 0, name
        img = Indexed(data, o2); EDIT[name](img)
        b.new[('b', i)] = img.save()
    b.notes.append('battle textures: %s' % ', '.join(TARGETS))

if __name__ == '__main__':
    if sys.argv[1] == 'make-assets':
        make_assets()
    elif sys.argv[1] == 'sha':
        import disc
        D = disc.FF8Disc(sys.argv[2]); r26 = D.root_file(26)
        btab = [list(struct.unpack_from('<II', r26, 0x49728 + 8 * k)) for k in range(1118)]
        with open(os.path.join(ASSETS, 'sha1.txt'), 'w') as f:
            for name, (i, o, _) in TARGETS.items():
                f.write('%s %s\n' % (name, hashlib.sha1(tim_bytes(D.get(*btab[i]), o)).hexdigest()))
    elif sys.argv[1] == 'preview':
        import disc
        D = disc.FF8Disc(sys.argv[2]); r26 = D.root_file(26)
        btab = [list(struct.unpack_from('<II', r26, 0x49728 + 8 * k)) for k in range(1118)]
        for name, (i, o, _) in TARGETS.items():
            img = Indexed(D.get(*btab[i]), o); EDIT[name](img)
            t = tim.parse(img.save(), o)
            im = tim.image(t).convert('RGB'); im.resize((im.width * 2, im.height * 2), Image.NEAREST).save(
                os.path.join(sys.argv[3], 'bt_%s.png' % name))
