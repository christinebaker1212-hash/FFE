"""Japanese signs in the field backgrounds (MAP/MAPn/*.TFS) and their foreground /
model texture atlases (the TIMs inside MAP/MAPn/*.MAP).

TFS: u16 tw, th, npal, 0; npal x 256 colours (time-of-day variants of one palette, same
index meaning); then tw * th tiles, each a u32 VRAM position + 128 x 128 8 bpp pixels,
row-major.  MAP: u32 section offsets (count = first offset / 4); the TIM sections
(0x10, 9: 8 bpp 256 x 256) are the atlases.  They use the TFS palette (index 0 is
transparent), so one quantiser serves both.
"""
import os
import struct
import numpy as np

FONTDIR = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'fonts')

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
        self.raw = []         # the CLUT words (0x0000 = transparent, 0x8000 = opaque black)
        for o in offs:
            if o + 8 <= len(self.d) and struct.unpack_from('<2I', self.d, o) == (0x10, 9):
                self.raw.append(np.array(struct.unpack_from('<256H', self.d, o + 20)))
                self.pals.append(_pal(self.raw[-1]))
                q = o + 8 + struct.unpack_from('<I', self.d, o + 8)[0]
                _, _, _, w, h = struct.unpack_from('<I4H', self.d, q)
                self.at.append((q + 12, w * 2, h))
        self.idx = [np.frombuffer(bytes(self.d[p:p + w * h]), np.uint8).reshape(h, w).copy()
                    for p, w, h in self.at]

    def qpal(self, k):
        """Palette k for quantize(..., skip0=False): transparent entries made unreachable."""
        p = self.pals[k].copy()
        p[self.raw[k] == 0] = 1 << 12
        return p

    def opaque(self, k):
        return self.raw[k][self.idx[k]] != 0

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


# The board's own lettering is a dot matrix: separate oval dots, 2 px wide, on a 4-px
# column pitch; the kana are about 20 px tall and each message is staggered (line 1 high
# and left, line 2 low and right) so the arrow sprite the game lays over the board in a
# free corner never touches the text.  English uses a 3 x 5 cap font on a 3-px lattice
# (2 x 2 dots with a 1-px gap, so every dot stays distinct) and keeps the stagger: line 1
# starts where the Japanese line 1 starts, line 2 ends where the Japanese line 2 ends.
LEDF = {
    'A': '.#.|#.#|###|#.#|#.#', 'B': '##.|#.#|##.|#.#|##.', 'C': '.##|#..|#..|#..|.##',
    'D': '##.|#.#|#.#|#.#|##.', 'E': '###|#..|##.|#..|###', 'F': '###|#..|##.|#..|#..',
    'G': '.##|#..|#.#|#.#|.##', 'H': '#.#|#.#|###|#.#|#.#', 'I': '#|#|#|#|#',
    'J': '..#|..#|..#|#.#|.#.', 'K': '#.#|#.#|##.|#.#|#.#', 'L': '#..|#..|#..|#..|###',
    'M': '#...#|##.##|#.#.#|#...#|#...#', 'N': '#..#|##.#|#.##|#..#|#..#',
    'O': '.##.|#..#|#..#|#..#|.##.', 'P': '##.|#.#|##.|#..|#..', 'R': '##.|#.#|##.|#.#|#.#',
    'S': '.##|#..|.#.|..#|##.', 'T': '###|.#.|.#.|.#.|.#.', 'U': '#.#|#.#|#.#|#.#|###',
    'V': '#...#|#...#|.#.#.|.#.#.|..#..', 'W': '#...#|#...#|#.#.#|#.#.#|.#.#.',
    'Y': '#.#|#.#|.#.|.#.|.#.', "'": '#|#|.|.|.', '-': '..|..|##|..|..', ' ': '.|.|.|.|.',
}
LED_PITCH = 3


def led_lines(a, lines, boxes, dot, pitch=LED_PITCH, limit=(2, 142)):
    """Stamp `dot` for each font dot.  boxes: per line (x0, x1, yc, align) -- the line is
    left-aligned at x0 or right-aligned at x1 and centred on row yc."""
    dh, dw = dot.shape
    for s, (x0, x1, yc, align) in zip(lines, boxes):
        w = (text_cols(LEDF, s) - 1) * pitch + dw
        h = (len(_glyph(LEDF, 'A')) - 1) * pitch + dh
        tx = x0 if align == 'l' else x1 - w
        tx = max(limit[0], min(tx, limit[1] - w))
        ty = int(round(yc - h / 2))
        for c, r in text_dots(LEDF, s):
            X, Y = tx + c * pitch, ty + r * pitch
            a[Y:Y + dh, X:X + dw] = dot


def jp_line_boxes(lit, y0, y1, x0=0, x1=144):
    """The two Japanese lines of a message: (x0, x1, y0, y1) each, split at the widest
    empty row band."""
    m = lit[y0:y1, x0:x1]
    rows = np.nonzero(m.any(1))[0]
    g = int(np.argmax(np.diff(rows)))
    out = []
    for rr in (rows[:g + 1], rows[g + 1:]):
        cols = np.nonzero(m[rr.min():rr.max() + 1].any(0))[0]
        out.append((x0 + int(cols.min()), x0 + int(cols.max()) + 1, y0 + int(rr.min()), y0 + int(rr.max()) + 1))
    return out


# jp_line_boxes of the five MAYO02_2 messages (MAYO01_2 holds the same lettering on the
# board texture, where the lit mask also catches the frame)
FOREST_JP = [[(9, 115, 4, 27), (43, 135, 32, 50)], [(5, 119, 60, 84), (62, 138, 88, 106)],
             [(9, 115, 114, 132), (74, 131, 136, 154)], [(10, 84, 162, 185), (36, 134, 186, 206)],
             [(11, 121, 210, 233), (55, 130, 236, 254)]]


def stagger(jp, key):
    """English line boxes for led_lines from the Japanese line boxes.  The kana carry
    dakuten above the line, so the English sits on the lower part of line 1."""
    (a0, a1, b0, b1), (c0, c1, d0, d1) = jp
    return [(a0, a1, (b0 + b1) / 2 + 1.5, 'l'), (c0, c1, (d0 + d1) / 2, 'r')]


def dot_stamp(pal, a, lit, region):
    """A 2 x 2 LED dot in the original's colours: bright upper row, dimmer lower row
    (the top 4 % and the 80-92nd brightness percentiles of the original dots)."""
    x0, y0, x1, y1 = region
    rgb = pal[a[y0:y1, x0:x1]][lit[y0:y1, x0:x1]].astype(float)
    rgb = rgb[rgb.sum(-1) > 60]
    s = rgb.sum(-1)
    hi = rgb[s >= np.percentile(s, 96)].mean(0)
    lo = rgb[(s >= np.percentile(s, 80)) & (s < np.percentile(s, 92))].mean(0)
    h, l = nearest(pal, hi, skip0=True), nearest(pal, lo, skip0=True)
    return np.array([[h, h], [l, l]], np.uint8)


def forest_flat(at, k, keys, additive):
    a, pal = at.idx[k], at.pals[k]
    lit = _additive_lit(pal, a) if additive else _board_lit(pal, a)
    lit[:, 144:] = False                           # arrows live right of x = 144
    dot = dot_stamp(pal, a, lit, (0, 0, 144, 256))
    for (y0, y1), key, boxes in zip(FOREST_FLAT, keys, FOREST_JP):
        box = (0, y0 - 4, 144, y1 + 4)
        if additive:
            sub = a[y0 - 4:y1 + 4, :144]
            sub[lit[y0 - 4:y1 + 4, :144]] = 0 if pal[0].sum() == 0 else np.bincount(a[~lit]).argmax()
        else:
            led_erase(a, box, lit)
        led_lines(a, FOREST_TEXT[key], stagger(boxes, key), dot)


def forest_sheared(at, k):
    """MAYO00: the messages are pre-sheared to the board's perspective.  Lay the English
    out flat as for the other boards, then move each dot's centre through the shear and
    stamp an upright 2 x 2 dot there, as the Japanese dots are."""
    a, pal = at.idx[k], at.pals[k]
    lit = _additive_lit(pal, a)
    # keep the arrow sprites (top right, and the small one below them)
    keep = np.zeros_like(lit); keep[:62, 130:] = True
    dot = dot_stamp(pal, a, lit & ~keep, (0, 0, 130, 256))
    black = np.bincount(a[~lit]).argmax()
    jp_lit = lit & ~keep
    a[jp_lit] = black
    for box, key in SHEAR_BOXES:
        x0, y0, x1, y1 = box
        # the Japanese message's own horizontal extent: stay inside it, since the game's
        # texture rectangle for the message may be cut tight around it
        cols = np.nonzero(jp_lit[y0:y1, :130].any(0))[0]
        jx0, jx1 = cols.min(), cols.max() + 1
        flat = np.zeros((52, 144), np.uint8)
        led_lines(flat, FOREST_TEXT[key], [(8, 136, 14, 'l'), (8, 136, 38, 'r')],
                  np.array([[1, 0], [0, 0]], np.uint8), limit=(4, 140))
        pts = np.argwhere(flat == 1)[:, ::-1] + 1.0          # dot centres (x, y)
        c = np.array([72.0, 26.0]); d = np.array([(x0 + x1) / 2, (y0 + y1) / 2])
        for f in np.arange(1.0, 0.8, -0.02):
            q = (SHEAR_A @ np.diag([f, 1.0]) @ (pts - c).T).T + d - 1.0
            q = np.round(q).astype(int)
            if q[:, 0].min() >= jx0 and q[:, 0].max() + 2 <= jx1:
                break
        for X, Y in q:
            a[Y:Y + 2, X:X + 2] = dot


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


# ---------------------------------------------------------------- sign geometry
# Every redrawn sign is placed through a measured geometry (see signfit.py): the four
# corners of the Japanese text block on its surface (from the glyphs' supporting lines,
# cross-checked against the surface's own edges) give a homography; optional bows add
# the curvature of arched or sagging surfaces (a quadratic offset of the top and bottom
# edges, blended across the block).  Text is laid out flat in a design rectangle and
# forward-mapped (supersampled splatting), so perspective, foreshortening and curvature
# all come from the one measured mapping.

class Geom:
    def __init__(self, corners, bow_top=0.0, bow_bot=0.0, size=None):
        """corners: TL, TR, BR, BL in image coordinates; bows: sagitta in px (+ down) of
        the top / bottom edge at its middle.  size: design rectangle (w, h); default the
        mean side lengths."""
        self.c = np.asarray(corners, float)
        tl, tr, br, bl = self.c
        w = (np.hypot(*(tr - tl)) + np.hypot(*(br - bl))) / 2
        h = (np.hypot(*(bl - tl)) + np.hypot(*(br - tr))) / 2
        self.w, self.h = size if size else (w, h)
        self.H = _homography([(0, 0), (self.w, 0), (self.w, self.h), (0, self.h)], self.c)
        self.bt, self.bb = bow_top, bow_bot

    def map(self, u, v):
        """Design (u, v) in px -> image (x, y)."""
        q = self.H @ np.stack([u, v, np.ones_like(u)])
        x, y = q[0] / q[2], q[1] / q[2]
        t = np.clip(u / self.w, 0, 1); f = np.clip(v / self.h, 0, 1)
        bow = 4 * t * (1 - t) * (self.bt * (1 - f) + self.bb * f)
        return x, y + bow


def _homography(src, dst):
    A = []
    for (x, y), (u, v) in zip(src, dst):
        A.append([x, y, 1, 0, 0, 0, -u * x, -u * y, -u])
        A.append([0, 0, 0, x, y, 1, -v * x, -v * y, -v])
    _, _, vt = np.linalg.svd(np.array(A, float))
    H = vt[-1].reshape(3, 3)
    return H / H[2, 2]


def design_text(lines, font, w, h, ss=8, fill=0.86, width=0.94, gap=0.18, sx=1.0, sizes=None,
                boxes=None, fonts=None, sxs=None):
    """Lay the lines out flat in a w x h design rectangle at ss px per design px.
    Without boxes: one centred block, as large as fits (cap block <= fill * h, every line
    <= width * w; sizes = relative cap heights).  With boxes: each line is fitted on its
    own into its (u0, v0, u1, v1) design box (cap height <= fill * box height, width <=
    width * box width) and centred there.  Returns coverage (h*ss, w*ss)."""
    from PIL import Image, ImageDraw, ImageFont
    W, Hh = int(round(w * ss)), int(round(h * ss))
    im = Image.new('L', (W, Hh), 0)

    def glyph_img(t, f, sx=sx):
        l, tp, r, b = f.getbbox(t)
        g = Image.new('L', (r - l + 4, b - tp + 4), 0)
        ImageDraw.Draw(g).text((2 - l, 2 - tp), t, font=f, fill=255)
        if sx != 1.0:
            g = g.resize((max(1, int(g.width * sx)), g.height), Image.LANCZOS)
        hb = f.getbbox('H')
        return g, hb[1] - tp, hb[3] - hb[1]          # image, cap-top offset, cap height

    def fit(t, path, bw, bh, sx=sx):
        lo, hi = 4, 4000
        while hi - lo > 1:
            mid = (lo + hi) // 2
            f = ImageFont.truetype(path, mid)
            cap = f.getbbox('H')[3] - f.getbbox('H')[1]
            wd = (f.getbbox(t)[2] - f.getbbox(t)[0]) * sx
            if cap <= fill * bh and wd <= width * bw:
                lo = mid
            else:
                hi = mid
        return ImageFont.truetype(path, lo)

    if boxes:
        for k, (t, (u0, v0, u1, v1)) in enumerate(zip(lines, boxes)):
            path = FONTS.get((fonts or [font] * len(lines))[k], font)
            sx_ = sxs[k] if sxs else sx
            f = fit(t, path, (u1 - u0) * ss, (v1 - v0) * ss, sx_)
            g, off, cap = glyph_img(t, f, sx_)
            cx, cy = (u0 + u1) / 2 * ss, (v0 + v1) / 2 * ss
            im.paste(g, (int(round(cx - g.width / 2)), int(round(cy - cap / 2 - off - 2))), g)
        return np.asarray(im, float) / 255

    path = FONTS.get(font, font)
    rel = sizes or [1.0] * len(lines)

    def layout(px):
        fs = [ImageFont.truetype(path, max(4, int(px * r))) for r in rel]
        caps = [f.getbbox('H')[3] - f.getbbox('H')[1] for f in fs]
        wid = [(f.getbbox(t)[2] - f.getbbox(t)[0]) * sx for f, t in zip(fs, lines)]
        tot = sum(caps) + gap * caps[0] * (len(lines) - 1)
        return fs, caps, wid, tot
    lo, hi = 4, 4000
    while hi - lo > 1:
        mid = (lo + hi) // 2
        _, caps, wid, tot = layout(mid)
        if tot <= fill * Hh and max(wid) <= width * W:
            lo = mid
        else:
            hi = mid
    fs, caps, wid, tot = layout(lo)
    y = (Hh - tot) / 2
    for f, cap, t in zip(fs, caps, lines):
        g, off, _ = glyph_img(t, f)
        im.paste(g, (int(round((W - g.width) / 2)), int(round(y - off - 2))), g)
        y += cap * (1 + gap)
    return np.asarray(im, float) / 255


def warp_forward(design, geom, box, ss_in=8, ss_out=4):
    """Splat the design coverage (ss_in px per design px) through geom into box
    (x0, y0, x1, y1); returns coverage at 1 px resolution."""
    x0, y0, x1, y1 = box
    Hd, Wd = design.shape
    v, u = np.mgrid[0:Hd, 0:Wd]
    x, y = geom.map((u.ravel() + 0.5) / ss_in, (v.ravel() + 0.5) / ss_in)
    X = np.floor((x - x0) * ss_out).astype(int); Y = np.floor((y - y0) * ss_out).astype(int)
    bw, bh = (x1 - x0) * ss_out, (y1 - y0) * ss_out
    ok = (X >= 0) & (Y >= 0) & (X < bw) & (Y < bh)
    acc = np.zeros((bh, bw)); cnt = np.zeros((bh, bw))
    np.add.at(acc, (Y[ok], X[ok]), design.ravel()[ok])
    np.add.at(cnt, (Y[ok], X[ok]), 1)
    cov = np.where(cnt > 0, acc / np.maximum(cnt, 1), 0)
    filled = (cnt > 0).astype(float)
    cov = cov.reshape(y1 - y0, ss_out, x1 - x0, ss_out).mean((1, 3))
    return cov


def lighting(rgb, surface, smooth=1):
    """Illumination of a surface: its luminance, carried under the masked parts by
    diffusion, relative to the surface median (1.0 = typical lighting)."""
    lum = rgb.max(-1).astype(float)
    L = inpaint(lum[..., None].repeat(3, -1), ~surface)[..., 0]
    if smooth:
        L = blur(L, smooth)
    return L / max(np.median(lum[surface]), 1)


# ---------------------------------------------------------------- painted signs
FONTS = {
    'black': '/usr/share/fonts/opentype/inter/Inter-Black.otf',
    'potta': os.path.join(FONTDIR, 'PottaOne-Regular.woff'),
    'kaushan': os.path.join(FONTDIR, 'KaushanScript-Regular.woff'),
    'shojumaru': os.path.join(FONTDIR, 'Shojumaru-Regular.woff'),
    'reggae': os.path.join(FONTDIR, 'ReggaeOne-Regular.woff'),
    'tiltneon': os.path.join(FONTDIR, 'TiltNeon-Regular.woff'),
    'oswald6': os.path.join(FONTDIR, 'Oswald-SemiBold.woff'),
    'marker': os.path.join(FONTDIR, 'PermanentMarker-Regular.woff'),
    'dela': os.path.join(FONTDIR, 'DelaGothicOne-Regular.woff'),
    'anton': os.path.join(FONTDIR, 'Anton-Regular.woff'),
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


def fill_nearest(a, mask, order='v', step=1):
    """Index-space erase: each masked pixel takes the index of the closest unmasked pixel,
    searching vertically first ('v': keeps horizontal gradients and the board's grain)
    or horizontally first ('h').  step=2 only looks at pixels of the same x/y parity
    (keeps a 2-pixel dot matrix in phase)."""
    out = a.copy()
    h, w = a.shape
    dirs = ((1, 0), (-1, 0), (0, 1), (0, -1)) if order == 'v' else ((0, 1), (0, -1), (1, 0), (-1, 0))
    for y, x in zip(*np.nonzero(mask)):
        for r in range(step, max(h, w), step):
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


# GIAS06B shop board, measured: the red lettering's supporting lines slope 0.0368 (top)
# and 0.0403 (bottom), the small English line under it 0.038 (agrees); vertical strokes
# are exactly vertical (the board's top edge, 0.019, is cut by the roof and not used).
# Paint: flat red with a 1-px dark shadow to the lower right.
RECYCLE = dict(corners=[(194, 35.1), (344, 40.6), (344, 69.3), (194, 63.2)],
               red=(104, 16, 16), shadow=(48, 40, 40))


def recycle_shop(t):
    """GIAS06B: red 回収再生品&カード市 above the shop's own English line."""
    a, pal = t.idx, t.pals[0]
    x0, y0, x1, y1 = 190, 33, 348, 73
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    red = rgb[..., 0] - rgb[..., 1] >= 20
    tint = rgb[..., 0] - rgb[..., 1] >= 8
    shadow = (rgb.sum(-1) < 240) & dilate(red, 1)
    # the small black English line (measured top: y 69 at x 206, 73 at x 330); never touch
    english = yy >= 68.6 + 0.034 * (xx - 200)
    board = (np.abs(rgb[..., 0] - rgb[..., 1]) <= 8) & (rgb.sum(-1) >= 280)
    m = (dilate(red, 2) & (tint | shadow | ~board)) & ~english
    m &= yy >= 35.6 + 0.0193 * (xx - 190)      # inside the board's measured top edge
    bgi = np.where(m, fill_nearest(sub, m | ~board, 'v'), sub)
    bg = pal[bgi].astype(float)
    g = Geom(RECYCLE['corners'])
    d = design_text(['RECYCLED GOODS', '& CARD MARKET'], 'semi', g.w, g.h, fill=0.96, gap=0.3)
    al = warp_forward(d, g, (x0, y0, x1, y1))
    sh = shift(al, 1, 1)
    out = bg * (1 - sh[..., None]) + np.array(RECYCLE['shadow']) * sh[..., None]
    out = out * (1 - al[..., None]) + np.array(RECYCLE['red']) * al[..., None]
    touched = (m | (np.maximum(al, sh) > 0.04)) & ~english
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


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


# BETL02 neon, measured: the arched frame's inner edges are quadratics (a = 0.0015 /
# 0.0014) but the lettering inside does not follow the arch: its supporting lines are
# straight (top slope 0.018, bottom 0.0145).  Tubes: 2-3 px yellow cores; glow colour by
# distance from the core sampled from the original.
COLISEUM = dict(corners=[(362, 158.2), (498, 160.7), (498, 192.0), (362, 190.0)], tubes=(8.0, 26.5, 7.0),
                glow=[(240, 240, 24), (240, 104, 32), (240, 80, 40), (160, 56, 40), (112, 40, 32),
                      (56, 32, 32)])


def neon(a, pal, box, geom, lines, font, keep, glow, erase, fill=0.9, width=0.94):
    """Neon tubes: erase old tubes + glow (mask erase), relight the background from its
    dark parts, draw new tube cores through geom with the measured glow profile."""
    x0, y0, x1, y1 = box
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    bg = inpaint(rgb, erase, src=(rgb.sum(-1) < 200) & ~erase)
    d = design_text(lines, font, geom.w, geom.h, fill=fill, width=width)
    al = warp_forward(d, geom, box)
    core = al > 0.45
    dist = np.full(al.shape, 99)
    ring = core.copy(); dist[core] = 0
    for k in range(1, len(glow)):
        nxt = dilate(ring, 1)
        dist[nxt & (dist == 99)] = k
        ring = nxt
    out = bg.copy()
    for k in range(len(glow) - 1, 0, -1):
        sel = dist == k
        out[sel] = np.maximum(bg[sel], np.array(glow[k], float))
    c0 = np.clip((al - 0.2) / 0.5, 0, 1)[..., None]
    out = out * (1 - c0) + np.array(glow[0], float) * c0
    touched = (erase | (dist < len(glow)) | (c0[..., 0] > 0)) & keep
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


def _arc(cx, cy, rx, ry, a0, a1, n=12):
    t = np.radians(np.linspace(a0, a1, n))
    return [(cx + rx * np.cos(v), cy - ry * np.sin(v)) for v in t]


# Neon-tube capitals: centreline polylines in a unit cell (x 0..1, y 0..1, y down) and the
# cell's relative width.  Rounded like bent glass tube.
NEON_STROKES = {
    'C': (0.62, [_arc(0.5, 0.5, 0.5, 0.5, 42, 318, 24)]),
    'O': (0.66, [_arc(0.5, 0.5, 0.5, 0.5, 0, 360, 28)]),
    'L': (0.5, [[(0, 0), (0, 1), (1, 1)]]),
    'I': (0.0, [[(0, 0), (0, 1)]]),
    'S': (0.6, [_arc(0.5, 0.25, 0.5, 0.25, 25, 270, 16) + _arc(0.5, 0.75, 0.5, 0.25, 90, -155, 16)[1:]]),
    'E': (0.55, [[(1, 0), (0, 0), (0, 1), (1, 1)], [(0, 0.5), (0.85, 0.5)]]),
    'U': (0.64, [[(0, 0)] + _arc(0.5, 0.6, 0.5, 0.4, 180, 360, 16) + [(1, 0)]]),
    'M': (0.8, [[(0, 1), (0, 0), (0.5, 0.62), (1, 0), (1, 1)]]),
}


def neon_tubes(text, geom, box, v0, v1, gap, ss=4, drop=0.7):
    """Distance (image px) from every subsample of box to the nearest tube centreline, and
    the same for the glow, whose centre sits drop px lower (the measured red glow hangs
    below the tubes).  Letters are laid out in design space between v0 and v1 and mapped
    through geom, so the tubes follow the sign's perspective with constant thickness."""
    x0, y0, x1, y1 = box
    hgt = v1 - v0
    ws = [NEON_STROKES[c][0] * hgt for c in text]
    tot = sum(ws) + gap * (len(text) - 1)
    u = (geom.w - tot) / 2
    segs = []
    for c, w_ in zip(text, ws):
        for pl in NEON_STROKES[c][1]:
            X, Y = geom.map(np.array([u + px * w_ for px, _ in pl]), np.array([v0 + py * hgt for _, py in pl]))
            segs += [(X[i], Y[i], X[i + 1], Y[i + 1]) for i in range(len(pl) - 1)]
        u += w_ + gap
    H, W = (y1 - y0) * ss, (x1 - x0) * ss
    yy, xx = (np.mgrid[0:H, 0:W] + 0.5) / ss
    xx += x0; yy += y0

    def field(dy):
        d = np.full((H, W), 1e9)
        for ax, ay, bx, by in segs:
            vx, vy = bx - ax, by - ay
            t = np.clip(((xx - ax) * vx + (yy - dy - ay) * vy) / max(vx * vx + vy * vy, 1e-9), 0, 1)
            d = np.minimum(d, np.hypot(xx - ax - t * vx, yy - dy - ay - t * vy))
        return d
    return field(0), field(drop), tot


def coliseum(t):
    """BETL02: neon コロシアム in the green-framed sign over the arena gate.  Measured: the
    lettering band is straight (supporting lines 0.018 / 0.0145) although the frame arches;
    tubes have a 2-px yellow core, then orange -> red glow over ~4 px above and ~5 px below.
    The sign's interior is open: the dark wall shows through between the tubes."""
    a, pal = t.idx, t.pals[0]
    box = (356, 150, 506, 198)
    x0, y0, x1, y1 = box
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    green = (g > 120) & (r < 150)
    yellow = (r > 150) & (g > 150) & (b < 120)
    frame = dilate(green, 3)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    u = xx - 350.0
    inner = (yy - 145 > 1.52e-3 * u * u - 0.2437 * u + 16.2) & (yy - 145 < 1.372e-3 * u * u - 0.2045 * u + 52.8)
    inner &= (xx > 362) & (xx < 497)
    keep = inner & ~green & ~(frame & yellow)
    keep &= ~((rgb.sum(-1) > 450) & (b > 100))          # the lit arena roof stays
    warm = (r > 40) & (r - b > 12)
    erase = dilate(warm | yellow, 1) & keep
    # the old glow lights almost the whole backing; rebuild it as the dark wall texture
    # seen through the unlit gaps (inside ロ etc.), sampled at random (fixed seed)
    clean = keep & ~dilate(warm | yellow, 1) & (rgb.sum(-1) < 160)
    pool = sub[clean]
    rng = np.random.default_rng(1)
    bgi = np.where(erase, pool[rng.integers(0, len(pool), sub.shape)], sub)
    bg = pal[bgi].astype(float)
    geom = Geom(COLISEUM['corners'])
    d, dg, _ = neon_tubes('COLISEUM', geom, box, *COLISEUM['tubes'])
    # measured glow, by distance from the tube centre: below (red) and above (browner)
    lo_ramp = [(1.0, (240, 128, 32)), (1.8, (240, 96, 48)), (2.6, (240, 64, 48)), (3.3, (232, 48, 40)),
               (4.0, (144, 32, 24)), (4.8, (96, 32, 32)), (5.6, (56, 36, 32)), (6.3, None)]
    hi_ramp = [(1.0, (240, 128, 32)), (1.8, (200, 112, 48)), (2.6, (160, 104, 56)), (3.3, (128, 88, 56)),
               (4.0, (104, 72, 48)), (4.8, (72, 48, 40)), (5.6, (48, 36, 32)), (6.3, None)]
    ramp = lo_ramp
    ss = 4
    bgs = np.repeat(np.repeat(bg, ss, 0), ss, 1)
    above = np.clip((dg - d) / 0.7, 0, 1)[..., None]       # 1 straight above a tube

    def paint(rp):
        col = bgs.copy()
        for (k0, c0), (k1, c1) in zip(rp, rp[1:]):
            sel = (dg > k0) & (dg <= k1)
            f = ((dg - k0) / (k1 - k0))[..., None]
            c1_ = bgs if c1 is None else np.array(c1, float)
            col = np.where(sel[..., None], np.maximum(bgs, np.array(c0, float) * (1 - f) + c1_ * f), col)
        return col
    col = paint(lo_ramp) * (1 - above) + paint(hi_ramp) * above
    col = np.where((dg <= 1.0)[..., None], np.array(ramp[0][1], float), col)
    core = np.clip((1.15 - d) / 0.3, 0, 1)[..., None]
    col = col * (1 - core) + np.array((240, 240, 24), float) * core
    out = col.reshape(y1 - y0, ss, x1 - x0, ss, 3).mean((1, 3))
    touched = (erase | (np.abs(out - bg).sum(-1) > 4)) & keep
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


def in_quad(xx, yy, q):
    """Pixels inside the convex quad q (TL, TR, BR, BL)."""
    ok = np.ones(np.shape(xx), bool)
    for k in range(4):
        (ax, ay), (bx, by) = q[k], q[(k + 1) % 4]
        ok &= (bx - ax) * (yy - ay) - (by - ay) * (xx - ax) >= 0
    return ok


def emboss(al, ramp, light=(-0.6, -0.8), depth=2.2, rim=0.35):
    """Raised chrome lettering from coverage al: a height field (the coverage blurred,
    so strokes are domed), lit from `light`, plus a ridge highlight along the stroke
    centres; mapped through ramp (dark -> mid -> light colours)."""
    h = blur(al, 1)
    gy, gx = np.gradient(h)
    lam = 0.5 - depth * (gx * light[0] + gy * light[1])
    ridge = np.clip((blur(al, 1) - 0.75) * 4, 0, 1)
    lam = np.clip(lam + rim * ridge, 0, 1)
    ramp = np.asarray(ramp, float)
    pos = lam * (len(ramp) - 1)
    lo = np.minimum(np.floor(pos).astype(int), len(ramp) - 2)
    f = (pos - lo)[..., None]
    return ramp[lo] * (1 - f) + ramp[lo + 1] * f


# BETL02 desk front, measured: cloth edges slope 0.163 (top) / 0.191 (bottom); the 受付
# glyph band 0.167 / 0.178 (consistent); vertical strokes of 付 and the cloth's left edge
# lean -0.06..-0.08 (dx/dy).  Text quad from those lines, sides at the glyph extents.
DESK = dict(text=[(481.7, 305.2), (543.8, 315.6), (542.2, 337.5), (480.3, 326.5)],
            cloth=[(477.3, 300.0), (545.9, 311.2), (546.3, 341.5), (475.5, 327.9)],
            ramp=[(32, 40, 56), (48, 56, 72), (72, 88, 96), (112, 128, 128), (136, 144, 152)],
            shadow=(16, 16, 24))


def reception_desk(a, pal, dx=0, dy=0):
    """Red cloth on the reception desk: embossed chrome 受付 -> RECEPTION."""
    sh_ = lambda q: [(x + dx, y + dy) for x, y in q]
    cq, tq = sh_(DESK['cloth']), sh_(DESK['text'])
    x0, y0 = int(min(p[0] for p in cq)) - 2, int(min(p[1] for p in cq)) - 2
    x1, y1 = int(max(p[0] for p in cq)) + 3, int(max(p[1] for p in cq)) + 3
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    cloth = in_quad(xx, yy, [(x + 0.5, y + 1) if k < 2 else (x - 0.5, y - 1) for k, (x, y) in enumerate(cq)])
    red = (rgb[..., 0] - rgb[..., 1] > 40) & (rgb[..., 1] < 56)
    m = dilate(~red & cloth, 1) & cloth
    bgi = np.where(m, fill_nearest(sub, m | ~cloth | (sub == 0), 'v'), sub)
    bg = pal[bgi].astype(float)
    g = Geom(tq)
    d = design_text(['RECEPTION'], 'oswald6', g.w, g.h, fill=0.8, width=0.97)
    al = warp_forward(d, g, (x0, y0, x1, y1)) * cloth
    col = emboss(al, DESK['ramp'])
    sh = np.clip(shift(al, 1, 1) * 0.9, 0, 1) * cloth
    out = bg * (1 - sh[..., None]) + np.array(DESK['shadow']) * sh[..., None]
    out = out * (1 - al[..., None]) + col * al[..., None]
    touched = (m | (np.maximum(al, sh) > 0.04)) & (sub != 0)
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


def coliseum_desk(a, pal, dx=0, dy=0):
    """BETL02's desk: in the background (TFS) and again as a foreground object in atlas 2
    (same pixels, offset by (-352, -280))."""
    reception_desk(a, pal, dx, dy)


# ROOM13/ROOM19 noren, measured with signfit (glyph supporting lines of ひかえ: top
# slope 0.113, bottom 0.144; the hem below slopes 0.158, consistent; the slits are
# exactly vertical, so the block's sides are vertical).  Dye colour against cloth
# brightness, sampled at the three glyphs (the left one sits in shadow).
NOREN = dict(corners=[(244, 2.7), (332, 12.6), (332, 38.3), (244, 25.6)],
             dye=[(56, (96, 80, 72)), (64, (176, 128, 112)), (80, (232, 168, 144))],
             slits=[(270, 21), (304, 27)])


def noren(t, font='potta', lines=('WAITING', 'ROOM'), fill=0.92,
          boxes=((1, 0.5, 87, 14.5), (27.5, 15.3, 59.5, 25.5)), sxs=(1.0, 0.8)):
    """Navy noren over the side door: pale pink dyed ひかえ -> WAITING ROOM."""
    a, pal = t.idx, t.pals[0]
    x0, y0, x1, y1 = 236, 0, 346, 50
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    blue = rgb[..., 2] - rgb[..., 0] > 30
    hem = 33 + (xx - 244) * 0.158
    cloth = (yy < hem) & (xx >= 243) & (xx <= 338)
    # slits: 1-px lines below their knots down to the hem; they cut through the dye
    slit = np.zeros_like(cloth)
    for sx_, sy_ in NOREN['slits']:
        slit |= (xx == sx_) & (yy >= sy_ - 1)
        slit |= (abs(xx - sx_) <= 1) & (abs(yy - sy_) <= 1) & (rgb.sum(-1) > 140)
    ink = cloth & ~blue & (rgb.sum(-1) > 140)
    m = dilate(ink, 1) & cloth & ~slit
    bgi = np.where(m, fill_nearest(sub, m | ~cloth | slit, 'v'), sub)
    bg = pal[bgi].astype(float)
    lum = lighting(rgb, cloth & blue & ~m, smooth=1) * np.median(rgb.max(-1)[cloth & blue & ~m])
    keys = np.array([k for k, _ in NOREN['dye']], float)
    cols = np.array([c for _, c in NOREN['dye']], float)
    dye = np.stack([np.interp(lum, keys, cols[:, ch]) for ch in range(3)], -1)
    g = Geom(NOREN['corners'])
    d = design_text(list(lines), font, g.w, g.h, fill=fill, boxes=boxes, sxs=sxs)
    al = warp_forward(d, g, (x0, y0, x1, y1)) * cloth * ~slit
    out = bg * (1 - al[..., None]) + dye * al[..., None]
    touched = m | (al > 0.04)
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


# GIAS08 toilet-hut panel, measured: panel edges slope -0.159 (top) / -0.172 (bottom),
# consistent; the long vertical strokes (コ, ウ) are vertical within 0.03.  (The kana's
# own supporting lines disagree, -0.10 / -0.22, because ン is short and 公 has a low
# tail, so the panel edges, inset to the lettering's margins, define the block.)
# Material: extruded gold - flat front face, a 2-px top face above every upper edge.
TOILET = dict(text=[(92, 220.0), (225, 198.9), (225, 226.3), (92, 249.2)],
              panel=[(86.5, 218.4), (223, 196.7), (226, 228.0), (91, 251.0)],
              face=(112, 88, 0), top=[(240, 176, 0), (160, 120, 0)])


def public_toilet(a, pal, dx=0, dy=0):
    """GIAS08: 公ウンコ (公衆便所 'public toilet' with ウンコ 'poop') on the toilet hut."""
    sh_ = lambda q: [(x + dx, y + dy) for x, y in q]
    pq, tq = sh_(TOILET['panel']), sh_(TOILET['text'])
    x0, y0 = int(min(p[0] for p in pq)) - 3, int(min(p[1] for p in pq)) - 4
    x1, y1 = int(max(p[0] for p in pq)) + 4, int(max(p[1] for p in pq)) + 4
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    panel = in_quad(xx, yy, pq)
    opq = rgb.any(-1)                       # raw 0x0000 = transparent; TFS index 0 is opaque
    gold = (rgb[..., 0] > 32) & (rgb[..., 0] - rgb[..., 2] > 22)
    # strokes poke a pixel or two past the panel edge; out there only clear gold counts
    # (the brick wall has dull brown pixels that pass the loose test)
    strong = (rgb[..., 0] >= 96) & (rgb[..., 1] >= 64) & (rgb[..., 2] <= 16)
    out_ = dilate(panel, 3) & ~panel & strong
    m = dilate(gold & panel, 1) & panel | dilate(out_, 1) & dilate(panel, 3)
    src = panel & ~m & opq
    bgi = np.where(m, fill_nearest(sub, ~src, 'h'), sub)
    left = m & opq & (~pal[bgi].any(-1) | gold & (bgi == sub))
    bgi[left] = np.bincount(sub[src]).argmax()
    bg = pal[bgi].astype(float)
    g = Geom(tq)
    d = design_text(['PUBLIC POOP'], 'anton', g.w, g.h, fill=0.8, width=0.98)
    al = warp_forward(d, g, (x0, y0, x1, y1)) * panel
    # the original is hard-edged pixel art: face (112,88,0) with its extruded top face
    # showing above and slightly left (measured: bright 2 px up, mid 1 px up)
    face = (al > 0.5).astype(float)
    out = bg.copy()
    for (ky, kx), col in zip(((-2, -1), (-1, 0)), TOILET['top']):
        la = shift(face, ky, kx) * panel
        out = out * (1 - la[..., None]) + np.array(col) * la[..., None]
    out = out * (1 - face[..., None]) + np.array(TOILET['face']) * face[..., None]
    touched = (m | (np.abs(out - bg).sum(-1) > 6)) & opq
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)

# ROOM13/ROOM19 amber LED screen (受付), measured with signfit and by hand, twice:
# screen face top / bottom edges slope 0.177-0.179 / 0.183-0.186 (parallel); the kanji's
# supporting lines 0.160 / 0.182 agree.  Long vertical strokes lean 0.08-0.13 (top to the
# right), the face's sides 0.07-0.16.  The kanji are 1-px hand-drawn strokes: a hot core
# (240,152..232,24) with orange anti-aliasing and a dark red fringe, over a black face with
# a dot matrix at (odd x, even y).
LED_SIGN = dict(top=(139.0, 192, 0.17), bot=(160.0, 205, 0.183), lean=0.11, x=(185.0, 237.0),
                ramp=[(0.0, None), (0.12, (56, 24, 16)), (0.25, (120, 64, 16)), (0.4, (184, 104, 32)),
                      (0.55, (232, 128, 16)), (0.7, (240, 152, 24)), (0.85, (240, 192, 24)),
                      (1.0, (240, 232, 24))])

# Condensed single-stroke LED capitals: polylines in a unit cell (x 0..1, y 0..1, y down).
LED_STROKES = {
    'R': [[(0, 1), (0, 0), (0.7, 0), (1, 0.1), (1, 0.38), (0.7, 0.48), (0, 0.48)], [(0.45, 0.48), (1, 1)]],
    'E': [[(1, 0), (0, 0), (0, 1), (1, 1)], [(0, 0.48), (0.8, 0.48)]],
    'C': [[(1, 0.14), (0.75, 0), (0.25, 0), (0, 0.14), (0, 0.86), (0.25, 1), (0.75, 1), (1, 0.86)]],
    'P': [[(0, 1), (0, 0), (0.7, 0), (1, 0.1), (1, 0.4), (0.7, 0.5), (0, 0.5)]],
    'T': [[(0, 0), (1, 0)], [(0.5, 0), (0.5, 1)]],
    'I': [[(0, 0), (0, 1)]],
    'O': [[(0.25, 0), (0.75, 0), (1, 0.14), (1, 0.86), (0.75, 1), (0.25, 1), (0, 0.86), (0, 0.14), (0.25, 0)]],
    'N': [[(0, 1), (0, 0), (1, 1), (1, 0)]],
    'G': [[(1, 0.14), (0.75, 0), (0.25, 0), (0, 0.14), (0, 0.86), (0.25, 1), (0.75, 1), (1, 0.86),
           (1, 0.55), (0.55, 0.55)]],
    'A': [[(0, 1), (0, 0.25), (0.3, 0), (0.7, 0), (1, 0.25), (1, 1)], [(0, 0.55), (1, 0.55)]],
    'L': [[(0, 0), (0, 1), (1, 1)]],
    'S': [[(1, 0.12), (0.75, 0), (0.25, 0), (0, 0.12), (0, 0.38), (0.25, 0.5), (0.75, 0.5), (1, 0.62),
           (1, 0.88), (0.75, 1), (0.25, 1), (0, 0.88)]],
}


def stroke_runs(runs, geom, box, v0, v1, cw=4.0, gap=1.6, space=2.6, width=1.0, ss=8):
    """Coverage of each run of text drawn with the single-stroke capitals (LED_STROKES) at
    constant line width through geom: runs = [text, ...] laid out as one centred line
    between design rows v0..v1.  Returns one coverage map per run."""
    x0, y0, x1, y1 = box
    adv = lambda c: 0.0 if c in 'I ' else cw
    chars = ' '.join(runs)
    tot = sum(adv(c) for c in chars) + sum(space if c == ' ' else gap for c in chars[1:]) \
        - sum(gap for c in chars[1:] if False)
    u = (geom.w - tot) / 2
    H, W = (y1 - y0) * ss, (x1 - x0) * ss
    yy, xx = (np.mgrid[0:H, 0:W] + 0.5) / ss
    xx += x0; yy += y0
    out = []
    for k, run in enumerate(runs):
        if k:
            u += space
        d = np.full((H, W), 1e9)
        for j, c in enumerate(run):
            if j:
                u += gap
            for pl in LED_STROKES[c]:
                X, Y = geom.map(np.array([u + px * adv(c) for px, _ in pl]),
                                np.array([v0 + py * (v1 - v0) for _, py in pl]))
                for i in range(len(pl) - 1):
                    ax, ay, bx, by = X[i], Y[i], X[i + 1], Y[i + 1]
                    vx, vy = bx - ax, by - ay
                    t = np.clip(((xx - ax) * vx + (yy - ay) * vy) / max(vx * vx + vy * vy, 1e-9), 0, 1)
                    d = np.minimum(d, np.hypot(xx - ax - t * vx, yy - ay - t * vy))
            u += adv(c)
        out.append((d <= width / 2).astype(float).reshape(y1 - y0, ss, x1 - x0, ss).mean((1, 3)))
    return out


# GCAN09 よろず屋 board (general store), measured twice: white board edges slope 0.092 /
# 0.096, sides lean 0.107 / 0.116, the よろず glyph band 0.095 / 0.077 - one ~5.3 degree
# rotation.  Black brush kana よろず + red 屋 (6 px tall) and illegible 1-2 px micro-print.
# The atlas copy (GCAN09.MAP atlas 2) is a separate, brighter render of the same board.
GSTORE = dict(tfs=dict(board=[(544.5, 69.0), (623.7, 76.3), (621.6, 94.7), (542.6, 87.1)]),
              # the atlas texture is sheared, not rotated: top / bottom 0.094 / 0.096, sides vertical
              atlas=dict(board=[(16.0, 117.3), (94.5, 124.6), (94.5, 143.0), (16.0, 135.5)]))


def general_store(a, pal, board, box, ink_col, red_col, qpal=None):
    """Black GENERAL + red STORE on the white board (mirrors black よろず + red 屋)."""
    x0, y0, x1, y1 = box
    qp = pal if qpal is None else qpal
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    g = Geom(board)
    # text area: the board inset by ~3 px all round (keeps the border
    # and the worn vignette)
    ins = Geom(board)
    q = [ins.map(np.array([u_]), np.array([v_])) for u_, v_ in ((3, 3), (g.w - 2.5, 3), (g.w - 2.5, g.h - 3), (3, g.h - 3))]
    area = in_quad(xx, yy, [(float(p_[0][0]), float(p_[1][0])) for p_ in q])
    lum = rgb.min(-1)
    red = (rgb[..., 0] - rgb[..., 1] >= 24) & (rgb[..., 0] >= 100)
    board_px = area & ~red & (lum >= np.percentile(lum[area], 35) - 12)
    ink = area & ~board_px
    m = dilate(ink, 1) & area
    bgi = np.where(m, fill_nearest(sub, ~(area & ~m), 'h'), sub)
    bg = pal[bgi].astype(float)
    k, s_ = stroke_runs(['GENERAL', 'STORE'], g, box, g.h / 2 - 3.6, g.h / 2 + 3.4, cw=3.7, gap=1.55,
                        space=3.0, width=1.25)
    k, s_ = np.clip(k * 1.3, 0, 1), np.clip(s_ * 1.45, 0, 1)     # brush ink is opaque
    out = bg * (1 - k[..., None]) + np.array(ink_col, float) * k[..., None]
    out = out * (1 - s_[..., None]) + np.array(red_col, float) * s_[..., None]
    touched = m | (np.maximum(k, s_) > 0.03)
    a[y0:y1, x0:x1] = np.where(touched, quantize(qp, np.clip(out, 0, 255), False), sub)



def led_stroke_cov(text, quad, box, cw=4.0, gap=2.0, cap=0.86, width=1.05, ss=8):
    """Coverage of text drawn as 1-px strokes: each letter's polylines are laid out flat
    (advance cw + gap, 'I' has no width), mapped through the text quad's homography and
    rasterised in image space with a constant line width, so strokes stay one pixel thick
    whatever the perspective does."""
    x0, y0, x1, y1 = box
    adv = [0.0 if c == 'I' else cw for c in text]
    tot = sum(adv) + gap * (len(text) - 1)
    g = Geom(quad)
    sx = g.w / tot if tot > g.w else 1.0
    u = (g.w - tot * sx) / 2
    segs = []
    vh = g.h * cap; v0 = (g.h - vh) / 2
    for c, w_ in zip(text, adv):
        for pl in LED_STROKES[c]:
            pts = [(u + px * w_ * sx, v0 + py * vh) for px, py in pl]
            X, Y = g.map(np.array([p[0] for p in pts]), np.array([p[1] for p in pts]))
            segs += [((X[i], Y[i]), (X[i + 1], Y[i + 1])) for i in range(len(pts) - 1)]
        u += (w_ + gap) * sx
    H, W = (y1 - y0) * ss, (x1 - x0) * ss
    yy, xx = (np.mgrid[0:H, 0:W] + 0.5) / ss
    xx += x0; yy += y0
    d = np.full((H, W), 1e9)
    for (ax, ay), (bx, by) in segs:
        vx, vy = bx - ax, by - ay
        t = np.clip(((xx - ax) * vx + (yy - ay) * vy) / max(vx * vx + vy * vy, 1e-9), 0, 1)
        d = np.minimum(d, np.hypot(xx - ax - t * vx, yy - ay - t * vy))
    cov = (d <= width / 2).astype(float)
    return cov.reshape(y1 - y0, ss, x1 - x0, ss).mean((1, 3))


def led_sign(a, pal, text='RECEPTION'):
    L = LED_SIGN
    (ty, tx, ts), (by, bx, bs), k = L['top'], L['bot'], L['lean']
    xl, xr = L['x']
    def corner(xe, line):                     # side through xe (at y~150) meets a line
        y0_, x0_, s_ = line
        x = xe
        for _ in range(8):
            y = y0_ + s_ * (x - x0_)
            x = xe + k * (150 - y)
        return (x, y0_ + s_ * (x - x0_))
    quad = [corner(xl, L['top']), corner(xr, L['top']), corner(xr, L['bot']), corner(xl, L['bot'])]
    x0, y0, x1, y1 = 178, 130, 246, 172
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(int)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    face = in_quad(xx, yy, [(184.0, 136.0), (242.0, 146.4), (239.0, 167.0), (182.5, 156.6)])
    warm = (rgb[..., 0] >= 48) & (rgb[..., 0] - rgb[..., 2] >= 24)
    m = dilate(warm, 1) & face & ((rgb[..., 0] - rgb[..., 2] >= 24) | (rgb.max(-1) > 20))
    bgi = fill_nearest(sub, m, 'h', step=2)
    bg = pal[bgi].astype(float)
    cov = led_stroke_cov(text, quad, (x0, y0, x1, y1)) * face
    # hot spots: the original's lit dots vary from orange to yellow along a stroke
    rnd = ((xx * 7919 + yy * 104729) % 97) / 96.0
    i = cov * np.where(cov > 0.6, 0.82 + 0.18 * rnd, 1.0)
    ks = [r[0] for r in L['ramp']]
    out = bg.copy()
    for j in range(1, len(ks)):
        lo, hi = ks[j - 1], ks[j]
        sel = (i > lo) & (i <= hi)
        f = ((i - lo) / (hi - lo))[..., None]
        c0 = bg if L['ramp'][j - 1][1] is None else np.array(L['ramp'][j - 1][1], float)
        c1 = np.array(L['ramp'][j][1], float)
        out = np.where(sel[..., None], c0 * (1 - f) + c1 * f, out)
    touched = m | (cov > 0.02)
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


# MAYO11 tunnel board: bold lime brush paint (152,240,0) with a 1-px olive edge (anti-
# aliasing against the dark board), no shadow.  The katakana are set as two staggered lines
# that rise to the right more steeply than the board (a lettering choice, measured from the
# glyph boxes: line 1 ドリル -0.21 / -0.23 (top / bottom), line 2 トンネル -0.13 / -0.17).
# MAYO11.MAP atlas 1 holds two copies: (0, -152) exact, and (0, -56) where line 1 has
# been repainted オーガ in duller green (64,104,24) - Ogremon's tunnel.
TUNNEL = dict(lines=[dict(base=(81.0, 206.0), slope=-0.22, length=66.0),
                     dict(base=(103.0, 222.5), slope=-0.15, length=84.0)],
              cap=0.82, lime=(152, 240, 0), ogre=(64, 104, 24))


def _rot_quad(base, slope, length, height):
    th = np.arctan(slope)
    ux, uy = np.cos(th), np.sin(th)            # along the baseline
    nx, ny = uy, -ux                           # up, perpendicular
    bl = np.array(base); br = bl + length * np.array([ux, uy])
    return [tuple(bl + height * np.array([nx, ny])), tuple(br + height * np.array([nx, ny])), tuple(br), tuple(bl)]


def tunnel_sign(a, pal, dy=0, first='DRILL', first_col=None, qpal=None, font='potta', sx=0.85):
    """DRILL / TUNNEL (or OGRE / TUNNEL) painted on the MAYO11 tunnel board."""
    from PIL import Image, ImageDraw, ImageFont
    T = TUNNEL
    x0, y0, x1, y1 = 70, 156 + dy, 194, 228 + dy
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(float)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    green = (g - b >= 14) & (g >= 36) & (g > r)
    m = dilate(green, 1)
    bgi = np.where(m, fill_nearest(sub, m, 'h'), sub)
    bg = pal[bgi].astype(float)
    path = FONTS[font]
    texts = [first, 'TUNNEL']
    # one font size for both lines: the largest whose cap height fits cap * line height
    # and whose width fits each line's length
    hgt = 30.0
    ss = 8

    def fits(px):
        f = ImageFont.truetype(path, px)
        cap = f.getbbox('H')[3] - f.getbbox('H')[1]
        return cap <= T['cap'] * hgt * ss and all(
            (f.getbbox(t)[2] - f.getbbox(t)[0]) * sx <= 0.97 * L['length'] * ss for t, L in zip(texts, T['lines']))
    lo, hi = 8, 2000
    while hi - lo > 1:
        mid = (lo + hi) // 2
        lo, hi = (mid, hi) if fits(mid) else (lo, mid)
    f = ImageFont.truetype(path, lo)
    capb = f.getbbox('H')
    cap = (capb[3] - capb[1]) / ss
    out = bg.copy()
    for t, L, col in zip(texts, T['lines'], [first_col or T['lime'], T['lime']]):
        bx, by = L['base']
        q = _rot_quad((bx, by + dy), L['slope'], L['length'], cap)
        W, H = int(L['length'] * ss), int(cap * ss)
        tb = f.getbbox(t)
        ln = Image.new('L', (tb[2] - tb[0] + 4, H + 2 * ss * 6), 0)   # room for strokes past the cap band
        ImageDraw.Draw(ln).text((2 - tb[0], 6 * ss - capb[1]), t, font=f, fill=255)
        ln = ln.resize((max(1, int(ln.width * sx)), ln.height), Image.LANCZOS)
        im = Image.new('L', (W, H + 2 * ss * 6), 0)
        im.paste(ln, ((W - ln.width) // 2, 0))
        d = np.asarray(im, float) / 255
        g2 = Geom(q, size=(L['length'], cap))
        # design rows include 6 px of margin above and below the cap band
        g2.map0 = g2.map
        g2.map = (lambda gg: (lambda u, v: gg.map0(u, v - 6)))(g2)
        al = warp_forward(d, g2, (x0, y0, x1, y1))
        face = np.clip((al - 0.25) / 0.5, 0, 1)[..., None]
        out = out * (1 - face) + np.array(col, float) * face
    touched = m | (np.abs(out - bg).sum(-1) > 6)
    qp = pal if qpal is None else qpal
    a[y0:y1, x0:x1] = np.where(touched, quantize(qp, np.clip(out, 0, 255), qpal is None), sub)


# MAYO11 notice board 釣りモンの心得 ("Fishermon's Code"): a white board, black felt-pen
# handwriting in vertical columns and a red title column, vandalised: a blue doodle over
# the text, a poop drawing, a red splat, うるせ～ ("shut up") and 知るか ("who cares")
# scrawled under the rules, and rule 2's ending struck out and rewritten 乱獲しよう
# ("let's overfish").  Measured twice: frame edges (top 0.392, bottom 0.532 - converging
# to the left; sides lean -0.099 / -0.207 (inner frame edge under the rust), converging
# downward) and the rectified Japanese, whose columns come out vertical with level heads.
# The same board stands front-on in MAYO10 (the beach below), which gives its true
# proportions, 1.56 : 1; both views share one design rectangle of that shape so the
# English is laid out once and keeps its letter proportions in either view.
NOTICE = dict(size=(156, 100),
              keep=[(109, 3, 134, 23), (111, 29, 132, 51)],      # poop drawing, red splat (design u0 v0 u1 v1)
              ink=(24, 24, 24), red=(112, 16, 24), blue=(88, 80, 112),
              MAYO11=dict(quad=[(556.16, 504.74), (675.48, 551.46), (653.49, 657.94), (546.66, 601.17)],
                          box=(536, 496, 692, 640)),
              # MAYO10: top 0.049 (cut by the map edge), bottom 0.093, sides -0.056 / -0.100;
              # grass in the foreground covers the bottom-right corner
              MAYO10=dict(quad=[(503.26, -1.24), (601.14, 3.54), (594.12, 73.7), (499.54, 64.92)],
                          box=(494, 0, 608, 80), pen=0.8))

_HERSHEY = {}


def hershey():
    if not _HERSHEY:
        import json
        _HERSHEY.update(json.load(open(os.path.join(FONTDIR, 'hershey-futural.json'))))
    return _HERSHEY


def pen_segments(text, u, v, cap, sx=1.0, rot=0.0, jitter=0.0, seed=0):
    """Design-space segments of text in the single-stroke Hershey font, baseline-left at
    (u, v), cap height cap, optional rotation (radians, + clockwise in image space) and
    hand jitter (fraction of cap).  Returns [(u1, v1, u2, v2)] and the advance."""
    F = hershey()
    rng = np.random.default_rng(seed)
    out, x = [], 0.0
    c_, s_ = np.cos(rot), np.sin(rot)
    for ch in text:
        adv, segs = F[ch]
        dy = rng.normal(0, jitter * cap) if jitter else 0.0
        pts = {}
        for x1, y1, x2, y2 in segs:
            q = []
            for px, py in ((x1, y1), (x2, y2)):
                k = (round(px, 3), round(py, 3))
                if k not in pts:
                    pts[k] = rng.normal(0, jitter, 2) if jitter else np.zeros(2)
                lx = (x + px * sx + pts[k][0]) * cap
                ly = -(py + pts[k][1]) * cap + dy
                q.append((u + lx * c_ - ly * s_, v + lx * s_ + ly * c_))
            out.append((*q[0], *q[1]))
        x += adv * sx
    return out, x * cap


def pen_cov(segs, geom, box, width, ss=8, soft=0.0):
    """Coverage of pen strokes (design-space segments) drawn through geom.  width: image px,
    or a function of image (x, y) for strokes that shrink with distance; soft > 0 gives a
    sprayed edge (linear falloff over soft px)."""
    x0, y0, x1, y1 = box
    H, W = (y1 - y0) * ss, (x1 - x0) * ss
    yy, xx = (np.mgrid[0:H, 0:W] + 0.5) / ss
    xx += x0; yy += y0
    d = np.full((H, W), 1e9)
    for u1, v1, u2, v2 in segs:
        X, Y = geom.map(np.array([u1, u2], float), np.array([v1, v2], float))
        ax, ay, vx, vy = X[0], Y[0], X[1] - X[0], Y[1] - Y[0]
        lo_x, hi_x = int(max(0, (min(X) - x0 - 2) * ss)), int(min(W, (max(X) - x0 + 2) * ss))
        lo_y, hi_y = int(max(0, (min(Y) - y0 - 2) * ss)), int(min(H, (max(Y) - y0 + 2) * ss))
        if lo_x >= hi_x or lo_y >= hi_y:
            continue
        sx_, sy_ = xx[lo_y:hi_y, lo_x:hi_x], yy[lo_y:hi_y, lo_x:hi_x]
        t = np.clip(((sx_ - ax) * vx + (sy_ - ay) * vy) / max(vx * vx + vy * vy, 1e-9), 0, 1)
        d[lo_y:hi_y, lo_x:hi_x] = np.minimum(d[lo_y:hi_y, lo_x:hi_x], np.hypot(sx_ - ax - t * vx, sy_ - ay - t * vy))
    w = width(xx, yy) if callable(width) else width
    cov = (d <= w / 2).astype(float) if soft <= 0 else np.clip((w / 2 + soft / 2 - d) / soft, 0, 1)
    return cov.reshape(y1 - y0, ss, x1 - x0, ss).mean((1, 3))


def notice_board(a, pal, view):
    N = NOTICE
    x0, y0, x1, y1 = N[view]['box']
    y1 = min(y1, a.shape[0])
    box = (x0, y0, x1, y1)
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(int)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx, mn = rgb.max(-1), rgb.min(-1)
    geom = Geom(N[view]['quad'], size=N['size'])
    yy, xx = np.mgrid[y0:y1, x0:x1] + 0.5
    Hi = np.linalg.inv(geom.H)
    q = Hi @ np.stack([xx.ravel(), yy.ravel(), np.ones(xx.size)])
    uu, vv = (q[0] / q[2]).reshape(xx.shape), (q[1] / q[2]).reshape(xx.shape)
    inside = (uu >= 1.5) & (uu <= geom.w - 1.5) & (vv >= 1.5) & (vv <= geom.h - 1.5)
    grey = (mx - mn <= 16)
    from scipy import ndimage as nd
    lab, _ = nd.label(grey & (mx <= 72) & inside, np.ones((3, 3)))
    keep = np.zeros_like(inside)
    (pu0, pv0, pu1, pv1), (su0, sv0, su1, sv1) = N['keep']
    best = 0
    for i, sl in enumerate(nd.find_objects(lab)):              # the poop drawing: the biggest stroke there
        k = lab == i + 1
        if k.sum() > best and pu0 <= uu[k].mean() < pu1 and pv0 <= vv[k].mean() < pv1:
            best, poop = k.sum(), k
    if best:
        keep |= poop
    keep = dilate(keep, 1) & (grey & (mx < 96)) | keep
    keep |= (uu >= su0) & (uu < su1) & (vv >= sv0) & (vv < sv1)
    board = grey & (mn >= 96)
    blue = (b - r >= 16) & (b >= 96)
    dkblue = (b - r >= 16) & (b < 96)                       # black ink under the blue doodle
    black = grey & (mx <= 72)
    red = (r - g >= 40) & (r >= 80)
    ink = inside & ~keep & (black | dkblue | red)
    halo = dilate(ink, 1) & inside & ~keep & ~board & ~blue  # the pens' anti-aliased edges
    erase = ink | halo
    bgi = np.where(erase, fill_nearest(sub, erase | ~board, 'v'), sub)
    bg = pal[bgi].astype(float)
    T = N
    cap, sx = 6.5, 0.85
    groups = []                                             # (segments, width, colour)
    seg, _ = pen_segments("FISHERMON'S CODE", 4, 11.5, 7.8, sx=0.82, jitter=0.02, seed=1)
    groups.append((seg, 1.2, T['red']))
    rules = [("1. THOU SHALT NOT", 4, 22.5), ("POLLUTE THE", 15, 32), ("PUBLIC SEA.", 15, 41.5),
             ("2. THOU SHALT NOT", 4, 54), ("OVERFISH OUR", 15, 63.5), ("SHARED RESOURCES.", 15, 73)]
    body = []
    for k, (t_, u_, v_) in enumerate(rules):
        sg, _ = pen_segments(t_, u_, v_, cap, sx=sx, jitter=0.025, seed=10 + k)
        body += sg
    groups.append((body, 1.05, T['ink']))
    # graffiti: rule 2's NOT scribbled out; SHUT UUUP! and WHO CARES in thick marker
    _, a1 = pen_segments("2. THOU SHALT ", 4, 54, cap, sx=sx)
    _, a2 = pen_segments("2. THOU SHALT NOT", 4, 54, cap, sx=sx)
    ua, ub = 4 + a1 - 1.0, 4 + a2 + 0.5
    graf = [(ua, 54 - cap * 0.30, ub, 54 - cap * 0.55), (ub, 54 - cap * 0.55, ua + 1, 54 - cap * 0.70)]
    sg, _ = pen_segments("SHUT UUUP!", 7, 87, 8.0, sx=0.9, rot=-0.08, jitter=0.05, seed=30)
    graf += sg
    sg, _ = pen_segments("WHO CARES", 60, 97.5, 8.0, sx=0.88, rot=-0.07, jitter=0.05, seed=31)
    graf += sg
    groups.append((graf, 1.5, T['ink']))
    out = bg.copy()
    touched = erase.copy()
    for k, (segs, w, col) in enumerate(groups):
        if k == 2:
            # the blue doodle lies over the notice but under the later scrawls
            doodle = (blue | dkblue) & inside
            out = np.where(doodle[..., None], np.where(dkblue[..., None], np.array(T['blue'], float), rgb), out)
        c = np.clip(pen_cov(segs, geom, box, w * N[view].get('pen', 1.0)) * 1.25, 0, 1) * inside
        out = out * (1 - c[..., None]) + np.array(col, float) * c[..., None]
        touched |= c > 0.06
    grass = (g - np.maximum(r, b) >= 16)                    # foreground plants stay in front
    a[y0:y1, x0:x1] = np.where(touched & ~grass, quantize(pal, np.clip(out, 0, 255)), sub)


# OMOC08 (WaruMonzaemon's hideout) right wall: red spray-paint graffiti 悪紋左衛門 / 参上 -
# gang-style ateji for WaruMonzaemon plus "was here" - over a lavender overspray band,
# with drips.  The wall recedes steeply: its brick courses (five measured, slopes 0.74 to
# 1.29) meet at the vanishing point (178, -117), and the kanji narrow from 12 px (near)
# to 8 px (far) as (x - 178)^2 predicts.  Wall units along the courses follow
# s = A / (178 - x) (A = 126100, from the kanji being square); heights are measured as the
# course's y at x = 339.  Cross-check: the yellow skirting's top edge (slope 1.43)
# extrapolates to (178, -106), close to the same vanishing point.
GRAFFITI = dict(vp=(178.0, -117.0), A=126100.0, x=(336, 381), bands=((4, 74), (91, 125)),
                lines=('WARU-', 'MONZAEMON', 'WAS HERE!'), rows=((20, 37), (47, 66), (78, 96)),
                box=(330, 36, 384, 170), red=(208, 96, 96), lav=(184, 144, 192))


def _wall_pt(x, h, G=GRAFFITI):
    vx, vy = G['vp']
    return (x, vy + (h - vy) * (x - vx) / (339 - vx))


def graffiti(t):
    G = GRAFFITI
    a, pal = t.idx, t.pals[0]
    x0, y0, x1, y1 = G['box']
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub].astype(int)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    mx, mn = rgb.max(-1), rgb.min(-1)
    yy_, xx_ = np.mgrid[y0:y1, x0:x1]
    edge = 157 + 1.43 * (xx_ - 362)                         # the yellow skirting's top edge
    wall = (yy_ < edge - 1) & (xx_ >= 336)
    skirt = (yy_ >= edge - 1) & (yy_ < edge + 22) & (b < 150) & ~((b - r) >= 40)
    paint = ((r - g >= 16) | ((b - g >= 10) & (r - g >= 0))) & wall
    paint |= dilate(paint, 1) & (r - g >= 6) & wall         # the overspray's grey-pink fringe
    near = dilate(paint, 6)
    paint |= near & wall & (b - r >= 24)                    # blue-grey speckle of the overspray
    paint |= near & skirt & ~((b <= 72) & (np.abs(r - g) <= 16))   # overspray that strayed onto the skirting
    region = np.where(wall, 1, np.where(skirt, 2, 0))
    clean = (~paint) & (mx - mn <= 24) | (skirt & ~paint & (b <= 72))
    # erase along the brick courses (lines through the vanishing point): each painted
    # pixel takes the nearest clean pixel of its own surface on its own course line
    vx, vy = G['vp']
    bgi = sub.copy()
    for yy, xx in zip(*np.nonzero(paint)):
        X, Y = xx + x0 + 0.5, yy + y0 + 0.5
        h = vy + (Y - vy) * (339 - vx) / (X - vx)            # this pixel's course height
        got = None
        for dx in list(range(1, x1 - x0)) + [-k for k in range(1, x1 - x0)]:   # nearer wall first
            ix = xx + dx
            if not 0 <= ix < sub.shape[1]:
                continue
            iy = int(np.floor(vy + (h - vy) * (ix + x0 + 0.5 - vx) / (339 - vx))) - y0
            if 0 <= iy < sub.shape[0] and clean[iy, ix] and region[iy, ix] == region[yy, xx]:
                got = sub[iy, ix]; break
        if got is not None:
            bgi[yy, xx] = got
    bg = pal[bgi].astype(float)
    xa, xb = G['x']
    (h0, h1), (h2, h3) = G['bands']
    A = G['A']
    s = lambda x: A * (1 / (xa - vx) - 1 / (x - vx))
    W, H = s(xb), h3 - h0
    geom = Geom([_wall_pt(xa, h0), _wall_pt(xb, h0), _wall_pt(xb, h3), _wall_pt(xa, h3)], size=(W, H))
    # three spray-painted lines in single strokes: the name breaks at its compound
    # boundary (Waru + Monzaemon) to stay legible on the narrow, foreshortened wall
    segs = []
    for k, (text, (hb0, hb1)) in enumerate(zip(G['lines'], G['rows'])):
        cap = (hb1 - hb0)
        _, adv = pen_segments(text, 0, 0, cap)
        sx = min(1.25, (W - 4) / adv)                        # right-aligned: the near end is roomier
        sg, _ = pen_segments(text, W - 2 - adv * sx, hb1 - h0, cap, sx=sx, jitter=0.03, seed=40 + k)
        segs += sg
    scale = lambda X, Y: (X - vx) / (360 - vx)
    al = pen_cov(segs, geom, G['box'], lambda X, Y: 1.9 * scale(X, Y), soft=0.9)
    # lavender overspray: the lettering's soft halo, settled a little below it
    halo = np.clip(blur(np.maximum(shift(al, 2, -1), shift(al, 1, 0)), 1) * 1.6, 0, 0.8)
    # drips under a few downstrokes
    rng = np.random.default_rng(8)
    drip = np.zeros_like(al)
    cols = np.nonzero((al > 0.6).any(0))[0]
    for c in rng.choice(cols, size=min(7, len(cols)), replace=False):
        ys_ = np.nonzero(al[:, c] > 0.6)[0]
        yb = ys_.max()
        drip[yb + 1:yb + 1 + rng.integers(2, 7), c] = 0.85
    out = bg * (1 - halo[..., None]) + np.array(G['lav'], float) * halo[..., None]
    red = np.maximum(al, drip)[..., None]
    out = out * (1 - red) + np.array(G['red'], float) * red
    touched = paint | (halo > 0.05) | (red[..., 0] > 0.05)
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


def tourney_hall(t):
    noren(t)
    led_sign(t.idx, t.pals[0])


# FRZL06 signpost: two arrow boards on a lamp post, 流氷岬 (pale ice-blue, pointing
# right / east) and 霧森 (green, pointing left / west; the sign's short form of Misty
# Trees, as the post's examine text names it).  Boards measured twice: dark-board column
# extents (closed, hole-filled, robust line fits) and a 9x grid read.  Right board flat,
# y 69-85; left board top y = 0.1656x - 3.19, bottom y = 0.150x + 20.93 (grid: 0.12 /
# 0.15).  Two lines per board in the full board height (the kanji were ~12 px tall).
SIGNPOST = dict(cap=5.8, gap=1.6, font='semi', contrast=0.65, boards=(
    dict(board=[(566.5, 69), (604, 69), (604, 86), (566.5, 86)],
         text=[(566.5, 70.2), (604.5, 70.2), (604.5, 84.8), (566.5, 84.8)],
         lines=('ICE FLOE', 'CAPE'), col=(208, 240, 240)),
    dict(board=[(527, 84.2), (557, 89.2), (557, 104.6), (527, 100.0)],
         text=[(528.5, 85.6), (557.5, 90.4), (557.5, 103.9), (528.5, 99.4)],
         lines=('MISTY', 'TREES'), col=(88, 184, 96))))


def signpost(a, pal):
    from scipy import ndimage as nd
    S = SIGNPOST
    rgb = pal[a][..., :3].astype(int)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]] + 0.5
    for B in S['boards']:
        inb = in_quad(xx, yy, B['board'])
        txt = inb & (rgb.max(-1) > 40)
        _, (iy, ix) = nd.distance_transform_edt(~(inb & ~txt), return_indices=True)
        a[txt] = a[iy[txt], ix[txt]]                          # bare board
        geom = Geom(B['text'])
        w, h, cap, gap = geom.w, geom.h, S['cap'], S['gap']
        v0 = (h - (2 * cap + gap)) / 2
        d = design_text(B['lines'], S['font'], w, h, ss=8, fill=1.0, width=1.0,
                        boxes=[(0, v0, w, v0 + cap), (0, v0 + cap + gap, w, v0 + 2 * cap + gap)])
        xs, ys = [p[0] for p in B['text']], [p[1] for p in B['text']]
        box = (int(min(xs)) - 1, int(min(ys)) - 1, int(max(xs)) + 2, int(max(ys)) + 2)
        cov = np.clip((warp_forward(d, geom, box) - 0.12) / (S['contrast'] - 0.12), 0, 1)
        x0, y0, x1, y1 = box
        out = pal[a[y0:y1, x0:x1]][..., :3] * (1 - cov[..., None]) + np.array(B['col'], float) * cov[..., None]
        m = cov > 0.04
        a[y0:y1, x0:x1][m] = quantize(pal, out[m][None])[0]


# ROOM02 (Storage room) tent card on the counter: 受付 in dark grey on a white card about
# 22x14 px, top edge sloping ~0.25 and the sides leaning with the card.  "RECEPTION" would
# be ~2 px a letter here, so the card says INFO (glossary judgment call).  Face and text
# quads measured from the card's edges and the glyph band.
CARD = dict(face=[(256.6, 188.2), (274.6, 192.6), (272.6, 205.8), (251.4, 201.4)],
            text=[(256.6, 192.0), (271.8, 195.8), (269.4, 203.6), (254.2, 199.8)])


def counter_card(a, pal, text='INFO', font='xbold'):
    x0, y0, x1, y1 = 248, 184, 280, 208
    sub = a[y0:y1, x0:x1]
    rgb = pal[sub][..., :3].astype(float)
    L = rgb.mean(-1)
    yy, xx = np.mgrid[y0:y1, x0:x1]
    face = in_quad(xx + 0.5, yy + 0.5, CARD['face'])
    inkm = face & (L < 196)
    ink = np.median(rgb[face & (L < 90)], 0)
    bgi = np.where(inkm, fill_nearest(sub, ~(face & ~inkm), 'h'), sub)
    bg = pal[bgi][..., :3].astype(float)
    g = Geom(CARD['text'])
    d = design_text([text], font, g.w, g.h, fill=0.82, width=0.92)
    al = warp_forward(d, g, (x0, y0, x1, y1)) * face
    out = bg * (1 - al[..., None]) + ink * al[..., None]
    touched = inkm | (al > 0.04)
    a[y0:y1, x0:x1] = np.where(touched, quantize(pal, np.clip(out, 0, 255)), sub)


TFS_EDITS = {'OMOC08': graffiti, 'FRZL06': lambda t: signpost(t.idx, t.pals[0]),
             'MAYO10': lambda t: notice_board(t.idx, t.pals[0], 'MAYO10'),
             'MAYO11': lambda t: (tunnel_sign(t.idx, t.pals[0]), notice_board(t.idx, t.pals[0], 'MAYO11')),
             'GCAN09': lambda t: general_store(t.idx, t.pals[0], GSTORE['tfs']['board'], (538, 64, 630, 100), (40, 32, 32), (176, 72, 72)),
             'GIAS08': lambda t: public_toilet(t.idx, t.pals[0]), 'ROOM13': tourney_hall, 'ROOM19': tourney_hall, 'GIAS06B': recycle_shop, 'BETL02': lambda t: (coliseum(t), coliseum_desk(t.idx, t.pals[0])),
             'ROOM02': lambda t: counter_card(t.idx, t.pals[0])}


MAP_DIR = {'ROOM02': 'MAP15', 'GIAS06B': 'MAP9', 'BETL02': 'MAP8', 'ROOM13': 'MAP14', 'ROOM19': 'MAP15', 'GIAS08': 'MAP6',
           'GCAN09': 'MAP3', 'MAYO11': 'MAP1', 'MAYO10': 'MAP1', 'OMOC08': 'MAP11', 'ROOM05A': 'MAP15',
           'ROOM05B': 'MAP15', 'TRAI00': 'MAP8', 'TROP05': 'MAP2', 'FRZL06': 'MAP7'}

# Atlases that hold a pixel copy of part of the TFS background: (atlas, dx, dy) with atlas
# (x, y) = TFS (x + dx, y + dy).  The edited TFS is copied across only where the atlas
# matched the original TFS (palette 0) exactly, so neighbouring packed textures are untouched.
# (found with an exact-match patch search over every atlas of the map)
ATLAS_FROM_TFS = {'GIAS08': [(0, -40, -152), (0, -48, -152), (0, -160, -104), (0, 72, -240)],
                  'BETL02': [(1, -352, -280)],
                  'ROOM13': [(0, 0, 0), (2, 16, -120)],
                  'ROOM19': [(0, 0, 0), (2, -176, -56)],
                  'ROOM02': [(0, -96, -120)]}


def tfs_copy(at, t0, t1, copies):
    """Copy the TFS edit into the atlas copies [(atlas, dx, dy), ...].  An atlas pixel
    belongs to the copy that matches the original TFS best over its 7x7 neighbourhood (so
    overlapping or coincidental matches - flat black, say - never pull in the wrong part
    of the sign); it is rewritten only if it matches that copy exactly and lies within
    the region flooded from the copy's body (isolated chance matches are left alone)."""
    n = 0
    for k in sorted({c[0] for c in copies}):
        a, pal = at.idx[k], at.pals[k]
        here = pal[a]
        solid = at.opaque(k)
        h, w = a.shape
        ys, xs = np.mgrid[0:h, 0:w]
        best = np.zeros((h, w)); new = None; take = np.zeros((h, w), bool)
        for kk, dx, dy in copies:
            if kk != k:
                continue
            ty, tx = ys - dy, xs - dx
            ok = (ty >= 0) & (tx >= 0) & (ty < t0.idx.shape[0]) & (tx < t0.idx.shape[1])
            ty, tx = np.where(ok, ty, 0), np.where(ok, tx, 0)
            c0, c1 = t0.pals[0][t0.idx[ty, tx]], t1.pals[0][t1.idx[ty, tx]]
            match = ok & (here == c0).all(-1)
            mi = match.astype(int)
            sc = sum(shift(mi, j, i) for j in range(-3, 4) for i in range(-3, 4))
            s3 = sum(shift(mi, j, i) for j in range(-1, 2) for i in range(-1, 2))
            # the copy's body (7x7 mostly matching), flooded out through its own matching
            # pixels to the edges and thin tips
            cand = match & (s3 >= 4)
            region = cand & (sc >= 30)
            for _ in range(64):
                grown = dilate(region, 1) & cand
                if (grown == region).all():
                    break
                region = grown
            win = region & (sc > best)
            best = np.where(win, sc, best)
            new = c1 if new is None else np.where(win[..., None], c1, new)
            take = np.where(win, (c0 != c1).any(-1), take & ~win)
        m = take & solid
        if m.any():
            a[m] = quantize(at.qpal(k), new[m][None].astype(float), False)[0]
        n += int(m.sum())
    return n


def patch_fill(rgb, hole, src, ps=7, win=36):
    """Exemplar (Criminisi-style) fill for textured surfaces: grow inward from the hole's
    edge, each time copying the unknown part of the best-matching ps x ps patch made only
    of src pixels within win px (SSD on the known pixels, plus a small distance term)."""
    from scipy import ndimage as nd
    img = rgb.astype(float).copy(); hole = hole.copy(); r = ps // 2
    H, W = hole.shape
    conf = (~hole).astype(float)
    cy, cx = np.nonzero(nd.binary_erosion(src & ~hole, np.ones((ps, ps)), border_value=0))
    offs = np.mgrid[-r:r + 1, -r:r + 1].reshape(2, -1)
    while hole.any():
        fy, fx = np.nonzero(hole & nd.binary_dilation(~hole, np.ones((3, 3))))
        pri = np.array([conf[max(0, y - r):y + r + 1, max(0, x - r):x + r + 1].mean() for y, x in zip(fy, fx)])
        i = pri.argmax()
        y, x = min(max(fy[i], r), H - r - 1), min(max(fx[i], r), W - r - 1)
        T = img[y - r:y + r + 1, x - r:x + r + 1]; m = hole[y - r:y + r + 1, x - r:x + r + 1].copy()
        sel = (abs(cy - y) <= win) & (abs(cx - x) <= win)
        sy, sx = cy[sel], cx[sel]
        kk = ~m.reshape(-1)
        Pc = img[sy[:, None] + offs[0][None, kk], sx[:, None] + offs[1][None, kk]]
        d = ((Pc - T.reshape(-1, 3)[kk][None]) ** 2).sum((1, 2)) + 0.5 * ((sy - y) ** 2 + (sx - x) ** 2)
        j = d.argmin()
        T[m] = img[sy[j] - r:sy[j] + r + 1, sx[j] - r:sx[j] + r + 1][m]
        conf[y - r:y + r + 1, x - r:x + r + 1][m] = pri[i]
        hole[y - r:y + r + 1, x - r:x + r + 1][m] = False
    return img


# TRAI00 training boulder (MAP atlas 1): red brush kanji 超重量 painted on the rock's
# curved face.  The texture is a pre-rendered view, shown nearly 1:1 in-game.  Measured
# twice: the strokes' dominant horizontal angle per 8 px column (structure tensor, mean and
# median agree within ~5 deg) falls from 27-29 deg at x 150-180 to 18 at 210 and 5-8 at 240,
# and the glyph centres (161,146) -> (185,172) -> (222,188) descend the same way.  Glyph
# widths grow 25 -> 45 px left to right at constant height: the face turns away on the left.
# Model: a vertical-axis curved face; world-horizontal lines are vertically shifted copies
# of one curve f (slope tan theta(x)), verticals stay screen-vertical, and the horizontal
# scale g(x) foreshortens the left.
BOULDER = dict(theta=([150, 180, 210, 245], [29, 27, 18, 7]), g=([150, 230], [0.6, 1.0]),
               cap=20.0, sx=0.82, pen=5.0,
               lines=(('SUPER', 150, 125), ('HEAVY', 179, 173)),      # text, left x, top y
               box=(136, 100, 256, 232),
               cols=dict(hi=(232, 16, 8), mid=(184, 0, 0), dry=(128, 24, 24)))


class CurvedFace:
    """Design (u, v) -> texture (x, y): u runs along the face's horizontal (u advances
    1/g(x) per px), v is screen-vertical px below the reference curve f (f(150) = 0)."""
    def __init__(self, theta, g, x0=120, x1=256):
        xs = np.linspace(x0, x1, 2001)
        sl = np.tan(np.radians(np.interp(xs, *theta)))
        f = np.concatenate([[0], np.cumsum((sl[1:] + sl[:-1]) / 2 * np.diff(xs))])
        gi = 1 / np.interp(xs, *g)
        u = np.concatenate([[0], np.cumsum((gi[1:] + gi[:-1]) / 2 * np.diff(xs))])
        self.xs, self.f, self.u, self.g = xs, f - np.interp(150, xs, f), u - np.interp(150, xs, u), g

    def x_of(self, u):
        return np.interp(u, self.u, self.xs)

    def u_of(self, x):
        return np.interp(x, self.xs, self.u)

    def fy(self, x):
        return np.interp(x, self.xs, self.f)

    def gx(self, x):
        return np.interp(x, *self.g)

    def map(self, u, v):
        x = self.x_of(np.asarray(u, float))
        return x, self.fy(x) + np.asarray(v, float)


def brush_cov(segs, geom, box, w0, ss=4, seed=3, sub=6):
    """Brush strokes through geom: pressed at the start and lifted toward the end, a nib
    angle that thins some directions, width foreshortened by geom.gx horizontally, and
    dry-brush streaks along the stroke's later part.  Returns coverage, a core-tone map
    (1 on the stroke's spine) and a dry-streak map at texture resolution."""
    rng = np.random.default_rng(seed)
    x0, y0, x1, y1 = box
    H, W = (y1 - y0) * ss, (x1 - x0) * ss
    yy, xx = (np.mgrid[0:H, 0:W] + 0.5) / ss
    xx += x0; yy += y0
    cov = np.zeros((H, W)); tone = np.zeros((H, W)); dry = np.zeros((H, W))
    for u1, v1, u2, v2 in segs:
        ts = np.linspace(0, 1, sub + 1)
        X, Y = geom.map(u1 + (u2 - u1) * ts, v1 + (v2 - v1) * ts)
        L = np.concatenate([[0], np.cumsum(np.hypot(np.diff(X), np.diff(Y)))]); Lt = max(L[-1], 1e-6)
        ph, k = rng.uniform(0, 100), rng.uniform(0.25, 0.55)
        for i in range(sub):
            ax, ay, vx, vy = X[i], Y[i], X[i + 1] - X[i], Y[i + 1] - Y[i]
            lo_x, hi_x = int(max(0, (min(X[i], X[i + 1]) - x0 - 4) * ss)), int(min(W, (max(X[i], X[i + 1]) - x0 + 4) * ss))
            lo_y, hi_y = int(max(0, (min(Y[i], Y[i + 1]) - y0 - 4) * ss)), int(min(H, (max(Y[i], Y[i + 1]) - y0 + 4) * ss))
            if lo_x >= hi_x or lo_y >= hi_y:
                continue
            sl = (slice(lo_y, hi_y), slice(lo_x, hi_x))
            sx_, sy_ = xx[sl], yy[sl]
            n2 = max(vx * vx + vy * vy, 1e-9)
            t = np.clip(((sx_ - ax) * vx + (sy_ - ay) * vy) / n2, 0, 1)
            px, py = sx_ - ax - t * vx, sy_ - ay - t * vy
            gx = geom.gx(sx_)
            d = np.hypot(px / gx, py)
            s_ = (L[i] + t * np.sqrt(n2)) / Lt
            w = w0 * (1.22 - 0.42 * s_) * (0.72 + 0.38 * abs(np.sin(np.arctan2(vy, vx) - 0.6)))
            c = np.clip((w / 2 + 0.35 - d) / 0.7, 0, 1)
            side = np.clip((px * vy - py * vx) / np.sqrt(n2) / np.maximum(w / 2 * gx, 0.5), -1, 1)
            st = 0.5 + 0.5 * np.sin(side * 7.0 + ph) * np.sin(side * 3.1 + 2 * ph)
            dr = (st > 0.58) * np.clip((s_ - k) / 0.3, 0, 1)
            better = c > cov[sl]
            cov[sl] = np.where(better, c, cov[sl])
            tone[sl] = np.where(better, 1 - abs(side), tone[sl])
            dry[sl] = np.where(better, dr, dry[sl])
    down = lambda z: z.reshape(y1 - y0, ss, x1 - x0, ss).mean((1, 3))
    on = cov > 0
    return down(cov), down(tone * on), down(dry * on)


def boulder(at, k=1):
    from scipy import ndimage as nd
    B = BOULDER
    a, P = at.idx[k], at.pals[k]
    rgb = P[a][..., :3].astype(int)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    # erase: the kanji's red (and its blended rim), not the barbell in the corner or the
    # rusty blue strap at the bottom right
    red = (r - g >= 40) & (r - b >= 40)
    reg = np.zeros_like(red); reg[115:217, 145:246] = True; reg[:124, :153] = False
    lab, n = nd.label(red & reg, np.ones((3, 3)))
    sz = nd.sum(np.ones_like(lab), lab, range(1, n + 1))
    ink = np.isin(lab, 1 + np.nonzero(sz >= 3)[0])
    halo = nd.binary_dilation(ink, np.ones((3, 3))) & ~ink & (r - g >= 14) & (r - b >= 14)
    hole = nd.binary_dilation(ink | halo, np.ones((2, 2))) & reg & ~(b - r >= 10)
    src = np.zeros_like(red); src[95:240, 132:256] = True
    src &= ~red & ~(b - r >= 10) & ~nd.binary_dilation(red, np.ones((5, 5)))
    src[:125, :152] = False
    clean = patch_fill(rgb, hole, src)
    # letter: two lines staggered down the face like the kanji, same brush and reds
    geom = CurvedFace(B['theta'], B['g'])
    segs = []
    for i, (txt, x, top) in enumerate(B['lines']):
        sg, _ = pen_segments(txt, geom.u_of(x), top - geom.fy(x) + B['cap'], B['cap'], sx=B['sx'],
                             jitter=0.025, seed=11 + i)
        segs += sg
    x0, y0, x1, y1 = B['box']
    cov, tone, dry = brush_cov(segs, geom, B['box'], B['pen'])
    hi, mid, dk = (np.array(B['cols'][c], float) for c in ('hi', 'mid', 'dry'))
    core = mid + (hi - mid) * np.clip((tone[..., None] - 0.55) * 3.0, 0, 1)
    core = core + (dk - core) * np.clip(dry[..., None] * 1.6, 0, 1)
    bg = clean[y0:y1, x0:x1]
    clean[y0:y1, x0:x1] = bg * (1 - cov[..., None]) + core * cov[..., None]
    ch = hole.copy(); ch[y0:y1, x0:x1] |= cov > 0.02
    a[ch] = quantize(at.qpal(k), clean[ch][None], False)[0]


# TRAI00 "グリーン GYM" signboard (MAP atlas 0, x 0-64, y 80-175).  The board is two
# quads: texture columns x >= 32 are drawn 8 px higher on screen than x < 32 (measured
# with a test grid in-game: both halves 1:1, no x offset; the dotted border's 7.4 px step
# at the seam agrees).  The Japanese lettering was painted straight across the seam, so
# in-game it is broken there; the English is laid out in seam-corrected "sign space" and
# split back.  Sign-space dotted border (outer edge, robust fits + grid read): left
# x = 0.075y + 1.02, right x = 0.034y + 52.74, top y = 97.95 - 0.201x, bottom
# y = 163.0 - 0.22x.  "GYM" was already English but is redrawn so it is no longer broken.
GYM = dict(seam=32, dy=8, outer=[(8.24, 96.3), (55.67, 86.8), (57.85, 150.3), (13.03, 160.1)],
           text=[(12.6, 99.4), (51.9, 91.4), (53.7, 146.4), (16.8, 156.2)], size=(40.0, 57.0),
           grey=(120, 112, 104), pink=(112, 32, 72), blue=(32, 64, 104), pen=2.5, edge=2.1,
           rows=(('GREEN', 'grey', 10.0, 0.80, 12.6), ('G', 'pink', 10.5, 1.65, 27.2),
                 ('Y', 'pink', 10.5, 1.65, 41.2), ('M', 'pink', 10.5, 1.5, 55.2)))


def gym_sign(at, k=0):
    G = GYM
    a, P = at.idx[k], at.pals[k]
    c, dy = G['seam'], G['dy']
    si = a.copy(); si[:-dy, c:2 * c] = a[dy:, c:2 * c]        # sign space
    rgb = P[si][..., :3].astype(int)
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]] + 0.5
    outer = in_quad(xx, yy, G['outer']) & (xx < 2 * c)
    border = (g >= 56) & (r >= 40) & (b <= 64) & (g - b >= 24)
    panel = (r <= 40) & (g >= 24) & (g <= 56) & (b <= 24) & (g - r >= 8)
    inner = in_quad(xx, yy, [(x + dx, y + dv) for (x, y), (dx, dv) in
                             zip(G['outer'], ((3, 3), (-3, 3), (-3, -3), (3, -3)))])
    erase = inner & ~panel
    band = outer & ~inner & ~border & ~panel & ((b - r >= 16) | ((r >= 88) & (g >= 80)) | ((r - g >= 50) & (b >= 48)))
    vals, cnt = np.unique(si[panel & inner], return_counts=True)
    si[erase] = vals[cnt.argmax()]                            # the board is flat paint
    f = fill_nearest(si, band | ~(outer & ~inner & (border | panel)), 'h')
    si[band] = f[band]
    # lettering, through the board's quad
    geom = Geom(G['text'], size=G['size'])
    bg = P[si][..., :3].astype(float)
    box = (0, 80, 2 * c, 172)
    x0, y0, x1, y1 = box
    out = bg[y0:y1, x0:x1]
    ink = np.zeros(out.shape[:2])
    for i, (txt, col, cap, sx, base) in enumerate(G['rows']):
        segs, _ = pen_segments(txt, 0, base, cap, sx=sx, jitter=0.04, seed=21 + i)
        us = [s_[0] for s_ in segs] + [s_[2] for s_ in segs]
        off = (G['size'][0] - (max(us) - min(us))) / 2 - min(us)
        segs = [(u1 + off, v1, u2 + off, v2) for u1, v1, u2, v2 in segs]
        fill = pen_cov(segs, geom, box, G['pen'])
        edge = pen_cov(segs, geom, box, G['pen'] + G['edge'])
        out = out * (1 - edge[..., None]) + np.array(G['blue'], float) * edge[..., None]
        out = out * (1 - fill[..., None]) + np.array(G[col], float) * fill[..., None]
        ink = np.maximum(ink, edge)
    bg[y0:y1, x0:x1] = out
    ch = np.zeros_like(erase); ch[y0:y1, x0:x1] = ink > 0.05
    si[ch] = quantize(at.qpal(k), bg[ch][None], False)[0]
    back = si.copy(); back[dy:, c:2 * c] = si[:-dy, c:2 * c]
    m = np.zeros_like(erase); m[:, :2 * c] = True; m[:, c:2 * c] &= yy[:, c:2 * c] >= dy
    a[m] = back[m]


ATLAS_EDITS = {
    'MAYO11': lambda at: (tunnel_sign(at.idx[1], at.pals[1], -152, qpal=at.qpal(1)),
                          tunnel_sign(at.idx[1], at.pals[1], -56, 'OGRE', TUNNEL['ogre'], at.qpal(1))),
    'GCAN09': lambda at: general_store(at.idx[2], at.pals[2], GSTORE['atlas']['board'], (8, 110, 104, 150),
                                       (8, 8, 0), (248, 32, 32), at.qpal(2)),
    'TRAI00': lambda at: (boulder(at), gym_sign(at)),
}


FOREST5 = ['jijimon', 'town', 'overlook', 'drill', 'forest']


def apply(img):
    """Return {disc path: new bytes} for every edited map file (sizes unchanged)."""
    out = {}

    def atl(path, fn):
        d = out[path] if path in out else img.read(path)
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
        if name in ATLAS_FROM_TFS:
            atl('/MAP/%s/%s.MAP' % (MAP_DIR[name], name),
                lambda at: tfs_copy(at, Tfs(d), t, ATLAS_FROM_TFS[name]))
    for name, fn in ATLAS_EDITS.items():
        atl('/MAP/%s/%s.MAP' % (MAP_DIR[name], name), fn)
    atl('/MAP/MAP5/GIAS00.MAP', gear_board)
    atl('/MAP/MAP8/MAYO00.MAP', lambda at: forest_sheared(at, 2))
    atl('/MAP/MAP8/MAYO02_2.MAP', lambda at: forest_flat(at, 2, FOREST5, True))
    atl('/MAP/MAP8/MAYO01_2.MAP', lambda at: forest_flat(at, 2, FOREST5, False))
    return out
