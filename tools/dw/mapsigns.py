"""Japanese signs in the field backgrounds (MAP/MAPn/*.TFS) and their foreground /
model texture atlases (the TIMs inside MAP/MAPn/*.MAP).

TFS: u16 tw, th, npal, 0; npal x 256 colours (time-of-day variants of one palette, same
index meaning); then tw * th tiles, each a u32 VRAM position + 128 x 128 8 bpp pixels,
row-major.  MAP: u32 section offsets (count = first offset / 4); the TIM sections
(0x10, 9: 8 bpp 256 x 256) are the atlases.  They use the TFS palette (index 0 is
transparent), so one quantiser serves both.
"""
import struct
import numpy as np

# ---------------------------------------------------------------- containers
class Tfs:
    def __init__(self, data):
        self.d = bytearray(data)
        self.tw, self.th, self.npal, _ = struct.unpack_from('<4H', self.d, 0)
        self.base = 8 + 512 * self.npal
        self.pals = [_pal(struct.unpack_from('<256H', self.d, 8 + 512 * p)) for p in range(self.npal)]
        self.idx = np.zeros((self.th * 128, self.tw * 128), np.uint8)
        for i in range(self.tw * self.th):
            a = self.base + i * 16388 + 4
            if a + 16384 > len(self.d):
                break
            x, y = i % self.tw, i // self.tw
            self.idx[y * 128:(y + 1) * 128, x * 128:(x + 1) * 128] = \
                np.frombuffer(bytes(self.d[a:a + 16384]), np.uint8).reshape(128, 128)

    def bytes(self):
        for i in range(self.tw * self.th):
            a = self.base + i * 16388 + 4
            if a + 16384 > len(self.d):
                break
            x, y = i % self.tw, i // self.tw
            self.d[a:a + 16384] = self.idx[y * 128:(y + 1) * 128, x * 128:(x + 1) * 128].tobytes()
        return bytes(self.d)


class Atlases:
    def __init__(self, data):
        self.d = bytearray(data)
        n = struct.unpack_from('<I', self.d, 0)[0] // 4
        offs = struct.unpack_from('<%dI' % n, self.d, 0)
        self.at = []          # (pixel offset, w, h)
        self.pals = []        # each TIM's own CLUT (usually the TFS palette)
        for o in offs:
            if o + 8 <= len(self.d) and struct.unpack_from('<2I', self.d, o) == (0x10, 9):
                self.pals.append(_pal(struct.unpack_from('<256H', self.d, o + 20)))
                q = o + 8 + struct.unpack_from('<I', self.d, o + 8)[0]
                _, _, _, w, h = struct.unpack_from('<I4H', self.d, q)
                self.at.append((q + 12, w * 2, h))
        self.idx = [np.frombuffer(bytes(self.d[p:p + w * h]), np.uint8).reshape(h, w).copy()
                    for p, w, h in self.at]

    def bytes(self):
        for (p, w, h), a in zip(self.at, self.idx):
            self.d[p:p + w * h] = a.tobytes()
        return bytes(self.d)


def _pal(words):
    return np.array([((v & 31) << 3, (v >> 5 & 31) << 3, (v >> 10 & 31) << 3) for v in words], np.int32)


def nearest(pal, rgb, skip0=False):
    """Palette index closest to an RGB colour (index 0 excluded for opaque atlas pixels)."""
    e = ((pal - np.array(rgb)) ** 2).sum(1)
    if skip0:
        e[0] = 1 << 30
    return int(e.argmin())

# ---------------------------------------------------------------- LED dot fonts
# 7-row caps for the 2-px lattice boards, 5-row caps for the 3-px lattice boards.
LED7 = {
    'A': '.##.|#..#|#..#|####|#..#|#..#|#..#', 'B': '###.|#..#|#..#|###.|#..#|#..#|###.',
    'C': '.###|#...|#...|#...|#...|#...|.###', 'D': '###.|#..#|#..#|#..#|#..#|#..#|###.',
    'E': '####|#...|#...|###.|#...|#...|####', 'F': '####|#...|#...|###.|#...|#...|#...',
    'G': '.###|#...|#...|#.##|#..#|#..#|.###', 'H': '#..#|#..#|#..#|####|#..#|#..#|#..#',
    'I': '###|.#.|.#.|.#.|.#.|.#.|###', 'J': '..##|...#|...#|...#|...#|#..#|.##.',
    'K': '#..#|#..#|#.#.|##..|#.#.|#..#|#..#', 'L': '#...|#...|#...|#...|#...|#...|####',
    'M': '#...#|##.##|#.#.#|#.#.#|#...#|#...#|#...#', 'N': '#...#|##..#|##..#|#.#.#|#..##|#..##|#...#',
    'O': '.##.|#..#|#..#|#..#|#..#|#..#|.##.', 'P': '###.|#..#|#..#|###.|#...|#...|#...',
    'R': '###.|#..#|#..#|###.|#.#.|#..#|#..#', 'S': '.###|#...|#...|.##.|...#|...#|###.',
    'T': '#####|..#..|..#..|..#..|..#..|..#..|..#..', 'U': '#..#|#..#|#..#|#..#|#..#|#..#|.##.',
    'V': '#...#|#...#|#...#|.#.#.|.#.#.|.#.#.|..#..', 'W': '#...#|#...#|#...#|#.#.#|#.#.#|#.#.#|.#.#.',
    'Y': '#...#|#...#|.#.#.|..#..|..#..|..#..|..#..', "'": '#|#|.|.|.|.|.',
    '-': '...|...|...|###|...|...|...', ' ': '..|..|..|..|..|..|..',
}
LED5 = {
    'A': '.#.|#.#|###|#.#|#.#', 'C': '.##|#..|#..|#..|.##', 'D': '##.|#.#|#.#|#.#|##.',
    'E': '###|#..|##.|#..|###', 'F': '###|#..|##.|#..|#..', 'G': '.##|#..|#.#|#.#|.##',
    'H': '#.#|#.#|###|#.#|#.#', 'I': '#|#|#|#|#', 'J': '..#|..#|..#|#.#|.#.',
    'K': '#.#|#.#|##.|#.#|#.#', 'L': '#..|#..|#..|#..|###', 'M': '#...#|##.##|#.#.#|#...#|#...#',
    'N': '#..#|##.#|#.##|#..#|#..#', 'O': '.#.|#.#|#.#|#.#|.#.', 'R': '##.|#.#|##.|#.#|#.#',
    'S': '.##|#..|.#.|..#|##.', 'T': '###|.#.|.#.|.#.|.#.', 'U': '#.#|#.#|#.#|#.#|.#.',
    'V': '#.#|#.#|#.#|#.#|.#.', 'W': '#...#|#...#|#.#.#|#.#.#|.#.#.', "'": '#|#|.|.|.',
    '-': '..|..|##|..|..', ' ': '.|.|.|.|.', 'B': '##.|#.#|##.|#.#|##.', 'P': '##.|#.#|##.|#..|#..',
    'Y': '#.#|#.#|.#.|.#.|.#.',
}


def _glyph(font, c):
    return [r for r in font[c].split('|')]


def text_cols(font, s):
    """Dot columns used by s (glyphs separated by one empty column)."""
    return sum(len(_glyph(font, c)[0]) for c in s) + len(s) - 1


def text_dots(font, s):
    """(col, row) lit dots of s from (0, 0)."""
    out, x = [], 0
    for c in s:
        g = _glyph(font, c)
        for r, row in enumerate(g):
            for k, ch in enumerate(row):
                if ch == '#':
                    out.append((x + k, r))
        x += len(g[0]) + 1
    return out

# ---------------------------------------------------------------- LED boards
def led_erase(a, box, lit):
    """Replace lit pixels in box by the nearest unlit pixel of the same 2 x 2 phase."""
    x0, y0, x1, y1 = box
    m = lit[y0:y1, x0:x1]
    sub = a[y0:y1, x0:x1].copy()
    for y, x in zip(*np.nonzero(m)):
        best = None
        for r in range(2, 40, 2):
            for dy, dx in ((0, r), (0, -r), (r, 0), (-r, 0), (r, r), (-r, -r), (r, -r), (-r, r)):
                yy, xx = y + dy, x + dx
                if 0 <= yy < m.shape[0] and 0 <= xx < m.shape[1] and not m[yy, xx]:
                    best = a[y0 + yy, x0 + xx]
                    break
            if best is not None:
                break
        sub[y, x] = best
    a[y0:y1, x0:x1] = sub


def led_text(a, box, lines, font, pitch, dot, phase=(0, 0), gap=2):
    """Centre the lines in box; each font dot stamps the index pattern `dot` (2-D array)
    at a lattice point (pitch px apart; lattice aligned so x % px == phase[0])."""
    x0, y0, x1, y1 = box
    px, py = pitch
    rows = len(_glyph(font, 'A'))
    dh, dw = dot.shape
    lh = (rows - 1) * py + dh
    total = len(lines) * lh + (len(lines) - 1) * gap
    ty = y0 + (y1 - y0 - total) // 2
    for s in lines:
        cols = text_cols(font, s)
        w = (cols - 1) * px + dw
        tx = x0 + (x1 - x0 - w) // 2
        tx += (phase[0] - tx) % px
        yy = ty + (phase[1] - ty) % py
        for c, r in text_dots(font, s):
            X, Y = tx + c * px, yy + r * py
            a[Y:Y + dh, X:X + dw] = dot
        ty += lh + gap


def _lit(pal, a):
    rgb = pal[a]
    return (rgb[..., 0] > 120) & (rgb[..., 0] - rgb[..., 2] > 60)


def gear_board(at, pal=None):
    """GIAS00 atlas 2: the animated LED board (3 messages, text cells 96 wide, arrows to
    the right).  One-pixel dots on a 2-px lattice over opaque black."""
    a = at.idx[1]
    pal = at.pals[1] if pal is None else pal
    rgb = pal[a[:104, :96]].astype(float)
    s = rgb.sum(-1)
    black = np.bincount(a[:104, :96][s == 0]).argmax()
    # each dot is a 2 x 2 cell (bright pixel at odd x / even y, dimmer neighbours):
    # average the cells whose bright pixel is lit
    cells = [rgb[y:y + 2, x:x + 2] for y in range(0, 102, 2) for x in range(1, 94, 2) if s[y, x] > 150]
    cell = np.mean(cells, 0)
    dot = np.array([[nearest(pal, cell[r, c], skip0=True) for c in range(2)] for r in range(2)], np.uint8)
    for box, lines in (((0, 0, 96, 40), ['FACTORIAL', 'TOWN']),
                       ((0, 40, 96, 72), ['OVERLOOK', 'MOUNTAIN']),
                       ((0, 72, 96, 104), ['TRASH', 'MOUNTAIN'])):
        x0, y0, x1, y1 = box
        a[y0:y1, x0:x1] = black
        led_text(a, box, lines, LED7, (2, 2), dot, phase=(1, 0), gap=2)


# The forest LED board (lies on the ground in the Never-Lost Forest maps) shows five
# messages; the atlases hold them flat (MAYO02_2: additive on black, MAYO01_2: lit on the
# board texture) or pre-sheared to the board's perspective (MAYO00: additive).
FOREST_FLAT = [(4, 50), (59, 106), (113, 155), (162, 206), (212, 254)]   # y ranges, x 6..138
FOREST_TEXT = {
    'jijimon': ["JIJIMON'S", 'HOUSE'], 'town': ['DIGIMON', 'TOWN'], 'overlook': ['OVERLOOK', 'MOUNTAIN'],
    'drill': ['DRILL', 'TUNNEL'], 'forest': ['NEVER-LOST', 'FOREST'], 'gym': ['GREEN', 'GYM']}
# MAYO00: message boxes and the flat -> sheared affine (fitted on ジジモンノイエ line 1)
SHEAR_A = np.array([[0.9909, 0.0984], [0.1257, 1.0141]])
SHEAR_BOXES = [((10, 3, 128, 59), 'jijimon'), ((8, 67, 134, 123), 'town'),
               ((4, 131, 115, 187), 'gym'), ((5, 196, 116, 247), 'forest')]


def _additive_lit(pal, a, thr=0):
    return pal[a].sum(-1) > thr


def _board_lit(pal, a):
    """Amber LED dots (and their dim halo) on the grey board texture."""
    rgb = pal[a]
    m = (rgb[..., 0] - rgb[..., 2] >= 16) & (rgb[..., 0] >= 60)
    g = m.copy()                                   # grow by one pixel to take the halo
    g[1:] |= m[:-1]; g[:-1] |= m[1:]; g[:, 1:] |= m[:, :-1]; g[:, :-1] |= m[:, 1:]
    return g & (rgb[..., 0] - rgb[..., 2] >= 8)


def dot_stamp(pal, a, lit, region):
    """A 3 x 2 LED dot in the original's colours: bright core row, dimmer top and bottom
    rows (taken from the 90th and 60-90th brightness percentiles of the original dots)."""
    x0, y0, x1, y1 = region
    rgb = pal[a[y0:y1, x0:x1]][lit[y0:y1, x0:x1]].astype(float)
    rgb = rgb[rgb.sum(-1) > 60]
    s = rgb.sum(-1)
    hi = rgb[s >= np.percentile(s, 90)].mean(0)
    lo = rgb[(s >= np.percentile(s, 60)) & (s < np.percentile(s, 90))].mean(0)
    h, l = nearest(pal, hi, skip0=True), nearest(pal, lo, skip0=True)
    return np.array([[l, l], [h, h], [l, l]], np.uint8)


def forest_flat(at, k, keys, additive):
    a, pal = at.idx[k], at.pals[k]
    lit = _additive_lit(pal, a) if additive else _board_lit(pal, a)
    lit[:, 144:] = False                           # arrows live right of x = 144
    dot = dot_stamp(pal, a, lit, (0, 0, 144, 256))
    for (y0, y1), key in zip(FOREST_FLAT, keys):
        box = (0, y0 - 4, 144, y1 + 4)
        if additive:
            sub = a[y0 - 4:y1 + 4, :144]
            sub[lit[y0 - 4:y1 + 4, :144]] = 0 if pal[0].sum() == 0 else np.bincount(a[~lit]).argmax()
        else:
            led_erase(a, box, lit)
        led_text(a, (5, y0, 137, y1), FOREST_TEXT[key], LED5, (3, 3), dot, gap=6)


def forest_sheared(at, k):
    from PIL import Image
    a, pal = at.idx[k], at.pals[k]
    lit = _additive_lit(pal, a)
    # keep the arrow sprites (top right, and the small one below them)
    keep = np.zeros_like(lit); keep[:62, 130:] = True
    dot = dot_stamp(pal, a, lit & ~keep, (0, 0, 130, 256))
    black = np.bincount(a[~lit]).argmax()
    jp_lit = lit & ~keep
    a[jp_lit] = black
    col = pal[dot].reshape(-1, 3).mean(0)
    for box, key in SHEAR_BOXES:
        x0, y0, x1, y1 = box
        # the Japanese message's own horizontal extent: stay inside it, since the game's
        # texture rectangle for the message may be cut tight around it
        cols = np.nonzero(jp_lit[y0:y1, :130].any(0))[0]
        jx0, jx1 = cols.min(), cols.max()
        flat = np.zeros((52, 144), np.uint8)
        led_text(flat, (6, 2, 138, 50), FOREST_TEXT[key], LED5, (3, 3), np.full(dot.shape, 1, np.uint8), gap=6)
        for f in np.arange(1.0, 0.8, -0.02):
            w = _warp(flat, np.diag([f, 1.0]), box)
            xs = np.nonzero((w > 0.15).any(0))[0]
            if xs.min() >= jx0 and xs.max() <= jx1:
                break
        for y, x in zip(*np.nonzero(w > 0.15)):
            a[y, x] = nearest(pal, col * min(1.0, w[y, x] * 1.25), skip0=True)


def _warp(flat, S, box):
    """Warp the flat 144 x 52 message by SHEAR_A @ S, centred on box; returns 256 x 256 coverage."""
    from PIL import Image
    x0, y0, x1, y1 = box
    A = SHEAR_A @ S
    c = np.array([72.0, 26.0]); d = np.array([(x0 + x1) / 2, (y0 + y1) / 2])
    t = d - A @ c
    Ai = np.linalg.inv(A); ti = -Ai @ t
    im = Image.fromarray(flat * 255).transform((256, 256), Image.AFFINE,
                                              (Ai[0, 0], Ai[0, 1], ti[0], Ai[1, 0], Ai[1, 1], ti[1]), Image.BILINEAR)
    w = np.asarray(im, float) / 255
    w[:62, 130:] = 0
    return w


def preview(at, k, path, scale=2):
    from PIL import Image
    rgb = at.pals[k][at.idx[k]].astype(np.uint8)
    Image.fromarray(rgb).resize((rgb.shape[1] * scale, rgb.shape[0] * scale), Image.NEAREST).save(path)


FOREST5 = ['jijimon', 'town', 'overlook', 'drill', 'forest']


def apply(img):
    """Return {disc path: new bytes} for every edited map file (sizes unchanged)."""
    out = {}

    def atl(path, fn):
        d = img.read(path)
        at = Atlases(d)
        fn(at)
        nd = at.bytes()
        assert len(nd) == len(d), path
        out[path] = nd

    atl('/MAP/MAP5/GIAS00.MAP', gear_board)
    atl('/MAP/MAP8/MAYO00.MAP', lambda at: forest_sheared(at, 2))
    atl('/MAP/MAP8/MAYO02_2.MAP', lambda at: forest_flat(at, 2, FOREST5, True))
    atl('/MAP/MAP8/MAYO01_2.MAP', lambda at: forest_flat(at, 2, FOREST5, False))
    return out
