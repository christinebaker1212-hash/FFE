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


# ---------------------------------------------------------------- painted signs
FONTS = {
    'black': '/usr/share/fonts/opentype/inter/Inter-Black.otf',
    'bold': '/usr/share/fonts/opentype/inter/Inter-Bold.otf',
    'xbold': '/usr/share/fonts/opentype/inter/Inter-ExtraBold.otf',
    'semi': '/usr/share/fonts/opentype/inter/Inter-SemiBold.otf',
    'medium': '/usr/share/fonts/opentype/inter/Inter-Medium.otf',
}


def quantize(pal, rgb, skip0=True):
    """Vectorised nearest-palette-index for an H x W x 3 array."""
    p = pal.astype(np.int64)
    if skip0:
        p = p.copy(); p[0] = 1 << 20
    flat = rgb.reshape(-1, 3).astype(np.int64)
    out = np.empty(len(flat), np.uint8)
    for k in range(0, len(flat), 4096):
        e = ((flat[k:k + 4096, None, :] - p[None]) ** 2).sum(-1)
        out[k:k + 4096] = e.argmin(1)
    return out.reshape(rgb.shape[:2])


def inpaint(rgb, mask, iters=400, src=None):
    """Fill the masked pixels from their unmasked neighbours (repeated 4-neighbour
    averaging), which carries gradients and flat colours smoothly across the hole.
    src limits which unmasked pixels may feed the fill."""
    img = rgb.astype(float).copy()
    orig_mask = mask
    known = ~mask if src is None else (~mask & src)
    mask = ~known
    img[mask] = 0
    k = known.astype(float)
    keep = rgb.astype(float).copy()
    for _ in range(iters):
        acc = np.zeros_like(img); cnt = np.zeros(k.shape)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            acc += np.roll(img * k[..., None], (dy, dx), (0, 1))
            cnt += np.roll(k, (dy, dx), (0, 1))
        upd = mask & (cnt > 0)
        img[upd] = acc[upd] / cnt[upd][:, None]
        k = np.where(mask, (cnt > 0).astype(float), 1.0)
    return img if src is None else np.where(orig_mask[..., None], img, keep)


def text_alpha(lines, font, size, box_w, box_h, gap=1, sx=1.0, align='c', ss=4):
    """Coverage (0..1) of the lines, rendered at ss x and boxed down, centred in
    box_w x box_h.  sx < 1 squeezes horizontally."""
    from PIL import Image, ImageDraw, ImageFont
    f = ImageFont.truetype(FONTS.get(font, font), size * ss)
    asc = f.getbbox('H')[1]; cap = f.getbbox('H')[3] - asc
    W, H = box_w * ss, box_h * ss
    im = Image.new('L', (W, H), 0)
    dr = ImageDraw.Draw(im)
    total = len(lines) * cap + (len(lines) - 1) * gap * ss
    y = (H - total) // 2
    for ln in lines:
        l, _, r, _ = f.getbbox(ln)
        tw = int((r - l) * sx)
        t = Image.new('L', (r - l + 8, cap + 4 * ss), 0)
        ImageDraw.Draw(t).text((-l + 4, -asc + 2 * ss), ln, font=f, fill=255)
        t = t.resize((max(1, int(t.width * sx)), t.height), Image.LANCZOS)
        x = (W - tw) // 2 if align == 'c' else 0
        im.paste(t, (x - int(4 * sx), y - 2 * ss), t)
        y += cap + gap * ss
    im = im.resize((box_w, box_h), Image.BOX)
    return np.asarray(im, float) / 255


def shift(a, dy, dx):
    out = np.zeros_like(a)
    h, w = a.shape
    out[max(dy, 0):h + min(dy, 0), max(dx, 0):w + min(dx, 0)] = a[max(-dy, 0):h - max(dy, 0), max(-dx, 0):w - max(dx, 0)]
    return out


def compose(bg, alpha, fill, edge=None, edge_px=(1, 1), shadow=None, shadow_px=(1, 1)):
    """Paint fill through alpha over bg, with an optional dark edge (alpha dilated)
    and drop shadow, as in the hand-lettered originals."""
    out = bg.astype(float).copy()
    if shadow is not None:
        sa = np.clip(shift(alpha, shadow_px[1], shadow_px[0]), 0, 1)
        out = out * (1 - sa[..., None]) + np.array(shadow) * sa[..., None]
    if edge is not None:
        ea = alpha.copy()
        for dy in range(-edge_px[1], edge_px[1] + 1):
            for dx in range(-edge_px[0], edge_px[0] + 1):
                ea = np.maximum(ea, shift(alpha, dy, dx))
        out = out * (1 - ea[..., None]) + np.array(edge) * ea[..., None]
    out = out * (1 - alpha[..., None]) + np.array(fill) * alpha[..., None]
    return out


def fill_nearest(a, mask, order='v'):
    """Index-space erase: each masked pixel takes the index of the closest unmasked pixel,
    searching vertically first ('v': keeps horizontal gradients and the board's grain)
    or horizontally first ('h')."""
    out = a.copy()
    h, w = a.shape
    dirs = ((1, 0), (-1, 0), (0, 1), (0, -1)) if order == 'v' else ((0, 1), (0, -1), (1, 0), (-1, 0))
    for y, x in zip(*np.nonzero(mask)):
        for r in range(1, max(h, w)):
            got = None
            for dy, dx in dirs[:2]:
                yy, xx = y + dy * r, x + dx * r
                if 0 <= yy < h and 0 <= xx < w and not mask[yy, xx]:
                    got = a[yy, xx]; break
            if got is None:
                for dy, dx in dirs[2:]:
                    yy, xx = y + dy * r, x + dx * r
                    if 0 <= yy < h and 0 <= xx < w and not mask[yy, xx]:
                        got = a[yy, xx]; break
            if got is not None:
                out[y, x] = got; break
    return out


def sign(t, box, mask_fn, lines, font, size, fill, erase='v', **kw):
    """Painted sign on an index image: erase the pixels mask_fn(rgb) selects inside box
    (index-space fill from the surrounding board, or RGB inpaint), then paint the lines."""
    a, pal = t
    x0, y0, x1, y1 = box
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    m = mask_fn(rgb)
    if erase == 'rgb':
        bg = inpaint(rgb, m)
    else:
        bg = pal[fill_nearest(sub, m, erase)].astype(float)
    tk = {k: kw.pop(k) for k in ('gap', 'sx', 'align') if k in kw}
    al = text_alpha(lines, font, size, x1 - x0, y1 - y0, **tk)
    out = compose(bg, al, fill, **kw)
    # keep untouched board pixels exactly as they were
    touched = (np.abs(out - bg).sum(-1) > 4)
    newidx = fill_nearest(sub, m, erase) if erase != 'rgb' else quantize(pal, np.clip(bg, 0, 255))
    newidx = np.where(touched, quantize(pal, np.clip(out, 0, 255)), newidx)
    a[y0:y1, x0:x1] = newidx


def dilate(m, r=1):
    o = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            o |= shift(m, dy, dx)
    return o


def red_ink(rgb):
    """Red lettering and its dark anti-aliased edge."""
    red = (rgb[..., 0] - rgb[..., 1] >= 8) | (rgb.sum(-1) < 240)
    return dilate(red, 1)


def _red_only_below(row):
    def f(rgb):
        m = red_ink(rgb)
        m[row:] &= dilate(rgb[..., 0] - rgb[..., 1] >= 20, 1)[row:]
        return m
    return f


def recycle_shop(t):
    """GIAS06B: red 回収再生品&カード市 above the shop's own English line."""
    sign((t.idx, t.pals[0]), (192, 37, 346, 72), _red_only_below(31), ['RECYCLED GOODS', '& CARD MARKET'],
         'xbold', 14, (110, 18, 18), gap=3, shadow=(70, 40, 45), shadow_px=(1, 1))


def neon_alpha(lines, font, size, w, h, gap=1, sx=1.0):
    return text_alpha(lines, font, size, w, h, gap=gap, sx=sx)


def blur(a, r):
    """Cheap separable box blur, applied twice (close to a gaussian)."""
    out = a.astype(float)
    for _ in range(2):
        for ax in (0, 1):
            acc = np.zeros_like(out)
            for d in range(-r, r + 1):
                acc += np.roll(out, d, ax)
            out = acc / (2 * r + 1)
    return out


def coliseum(t):
    """BETL02: neon コロシアム in the green-framed sign over the arena gate."""
    a, pal = t.idx, t.pals[0]
    x0, y0, x1, y1 = 362, 154, 500, 193
    rgb = pal[a[y0:y1, x0:x1]].astype(float)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    green = (g > 120) & (r < 150)
    yellow = (r > 150) & (g > 150) & (b < 120)
    warm = (r > 80) & (r - b > 50)
    frame = dilate(green, 3)
    tube = (warm | yellow) & ~(frame & yellow) & ~green
    m = dilate(tube, 1) & ~green & ~(frame & yellow)
    bg = inpaint(rgb, m, src=rgb.sum(-1) < 200)
    # new tubes: thin strokes, yellow core, red glow
    al = text_alpha(['COLISEUM'], 'medium', 24, x1 - x0, y1 - y0, sx=0.92)
    core = np.clip(al * 1.6, 0, 1)
    glow = np.clip(blur(dilate(al > 0.25, 1).astype(float), 2) * 1.8, 0, 1)
    out = bg * (1 - glow[..., None]) + np.array([200, 24, 16]) * glow[..., None]
    out = out * (1 - core[..., None]) + np.array([232, 216, 64]) * core[..., None]
    keep = ~(m | (glow > 0.05) | (core > 0.05))
    newidx = quantize(pal, np.clip(out, 0, 255))
    a[y0:y1, x0:x1] = np.where(keep, a[y0:y1, x0:x1], newidx)


def shear_y(al, k):
    """Shear an alpha map vertically: a pixel at x moves down by k * (x - centre)."""
    from PIL import Image
    h, w = al.shape
    im = Image.fromarray((al * 255).astype(np.uint8))
    im = im.transform((w, h), Image.AFFINE, (1, 0, 0, -k, 1, k * w / 2), Image.BILINEAR)
    return np.asarray(im, float) / 255


def gradient_fill(h, w, top, bottom):
    f = np.linspace(0, 1, h)[:, None, None]
    return np.broadcast_to(np.array(top) * (1 - f) + np.array(bottom) * f, (h, w, 3))


def reception_desk(a, pal, box, top_edge, bot_edge, lines, size, slope):
    """Red cloth on the front of a reception desk: grey embossed 受付 -> RECEPTION.
    top_edge/bot_edge: (x, y) pairs of the cloth's slanted top and bottom lines."""
    x0, y0, x1, y1 = box
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    def line(e, x):
        (ax, ay), (bx, by) = e
        return ay + (by - ay) * (x - ax) / (bx - ax)
    cloth = (yy > line(top_edge, xx) + 1) & (yy < line(bot_edge, xx) - 1) & \
        (xx >= top_edge[0][0] + 1) & (xx <= top_edge[1][0] - 1)
    red = rgb[..., 0] - rgb[..., 1] > 40
    m = cloth & dilate(~red & cloth, 1)
    m &= cloth
    bgi = fill_nearest(sub, m | ~cloth, 'v')
    bgi = np.where(m, bgi, sub)
    bg = pal[bgi].astype(float)
    al = shear_y(text_alpha(lines, 'xbold', size, x1 - x0, y1 - y0, gap=2), slope)
    al *= cloth
    edge = np.zeros_like(al)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            edge = np.maximum(edge, shift(al, dy, dx))
    edge *= cloth
    out = bg * (1 - edge[..., None]) + np.array([24, 32, 40]) * edge[..., None]
    fill = gradient_fill(y1 - y0, x1 - x0, (136, 148, 152), (64, 76, 88))
    out = out * (1 - al[..., None]) + fill * al[..., None]
    touched = (edge > 0.04) | m
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


def coliseum_desk(a, pal, dx=0, dy=0):
    """BETL02's desk: in the background (TFS) and again as a foreground object in atlas 2
    (same pixels, offset by (-352, -280))."""
    reception_desk(a, pal, (472 + dx, 296 + dy, 552 + dx, 344 + dy),
                   ((478 + dx, 299 + dy), (546 + dx, 309 + dy)), ((478 + dx, 328 + dy), (546 + dx, 340 + dy)),
                   ['RECEPTION'], 10, 0.16)


def affine_alpha(al, kx, ky):
    """x' = x + kx * (y - cy), y' = y + ky * (x - cx) about the centre."""
    from PIL import Image
    h, w = al.shape
    A = np.array([[1, kx], [ky, 1]], float)
    c = np.array([w / 2, h / 2])
    Ai = np.linalg.inv(A); t = c - Ai @ c
    im = Image.fromarray((al * 255).astype(np.uint8)).transform(
        (w, h), Image.AFFINE, (Ai[0, 0], Ai[0, 1], t[0], Ai[1, 0], Ai[1, 1], t[1]), Image.BILINEAR)
    return np.asarray(im, float) / 255


def led_screen(a, pal, box, area, lines, size, sx, kx=-0.1, ky=0.13, font='semi'):
    """Amber LED screen (受付 in the tournament hall): erase the warm pixels in area
    (index fill from the dark screen around them) and draw lines, sheared to the screen's
    perspective, with the original's yellow-core / orange-edge colour ramp."""
    x0, y0, x1, y1 = box
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(int)
    warm = (rgb[..., 0] > 100) & (rgb[..., 0] - rgb[..., 2] > 50)
    ax0, ay0, ax1, ay1 = area
    lim = np.zeros_like(warm); lim[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0] = True
    m = dilate(warm & lim, 1) & lim & (rgb.sum(-1) > 60)
    bgi = fill_nearest(sub, m, 'v')
    bg = pal[bgi].astype(float)
    al = np.zeros(sub.shape)
    w, h = ax1 - ax0, ay1 - ay0
    al[ay0 - y0:ay1 - y0, ax0 - x0:ax1 - x0] = affine_alpha(
        text_alpha(lines, font, size, w, h, sx=sx, gap=2), kx, ky)
    ramp = np.array([[0, 0, 0], [136, 88, 24], [232, 128, 24], [240, 220, 56]], float)
    v = np.clip(al * 1.35, 0, 1) * 3
    lo = np.floor(np.minimum(v, 2.999)).astype(int)
    f = (v - lo)[..., None]
    col = ramp[lo] * (1 - f) + ramp[lo + 1] * f
    out = np.maximum(bg, col)
    touched = m | (al > 0.08)
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


def noren(t):
    """ROOM13/ROOM19: navy noren over the side door, pale pink ひかえ -> WAITING ROOM."""
    a, pal = t.idx, t.pals[0]
    x0, y0, x1, y1 = 243, 4, 338, 46
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(int)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    cloth = yy < 33 + (xx - 244) * 0.15          # the noren's hem slants down to the right
    m = dilate(rgb.sum(-1) > 200, 1) & (rgb.sum(-1) > 110) & cloth
    bgi = fill_nearest(sub, m | ~cloth, 'v')
    bgi = np.where(cloth, bgi, sub)
    bg = pal[bgi].astype(float)
    al = np.zeros(sub.shape)
    al[2:32] = text_alpha(['WAITING', 'ROOM'], 'bold', 13, x1 - x0, 30, gap=3)
    al *= cloth
    out = bg * (1 - al[..., None]) + np.array([232, 172, 148]) * al[..., None]
    touched = m | (al > 0.06)
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


def tourney_hall(t):
    noren(t)
    led_screen(t.idx, t.pals[0], (179, 134, 238, 170), (184, 137, 238, 167), ['RECEPTION'], 15, 0.55,
               font='medium')


TFS_EDITS = {'ROOM13': tourney_hall, 'ROOM19': tourney_hall, 'GIAS06B': recycle_shop, 'BETL02': lambda t: (coliseum(t), coliseum_desk(t.idx, t.pals[0]))}


MAP_DIR = {'GIAS06B': 'MAP9', 'BETL02': 'MAP8', 'ROOM13': 'MAP14', 'ROOM19': 'MAP15', 'GIAS08': 'MAP6',
           'GCAN09': 'MAP3', 'MAYO11': 'MAP1', 'MAYO10': 'MAP1', 'OMOC08': 'MAP11', 'ROOM05A': 'MAP15',
           'ROOM05B': 'MAP15', 'TRAI00': 'MAP8', 'TROP05': 'MAP2', 'FRZL06': 'MAP7'}

ATLAS_EDITS = {
    'BETL02': lambda at: coliseum_desk(at.idx[1], at.pals[1], -352, -280),
    'ROOM13': lambda at: led_screen(at.idx[2], at.pals[2], (195, 14, 254, 50), (200, 17, 254, 47),
                                    ['RECEPTION'], 15, 0.55, font='medium'),
    'ROOM19': lambda at: led_screen(at.idx[2], at.pals[2], (3, 78, 62, 114), (8, 81, 62, 111),
                                    ['RECEPTION'], 15, 0.55, font='medium'),
}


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

    for name, fn in TFS_EDITS.items():
        path = '/MAP/%s/%s.TFS' % (MAP_DIR[name], name)
        d = img.read(path)
        t = Tfs(d)
        fn(t)
        nd = t.bytes()
        assert len(nd) == len(d), path
        out[path] = nd
    for name, fn in ATLAS_EDITS.items():
        atl('/MAP/%s/%s.MAP' % (MAP_DIR[name], name), fn)
    atl('/MAP/MAP5/GIAS00.MAP', gear_board)
    atl('/MAP/MAP8/MAYO00.MAP', lambda at: forest_sheared(at, 2))
    atl('/MAP/MAP8/MAYO02_2.MAP', lambda at: forest_flat(at, 2, FOREST5, True))
    atl('/MAP/MAP8/MAYO01_2.MAP', lambda at: forest_flat(at, 2, FOREST5, False))
    return out
