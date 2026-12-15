"""Indexed-image editing helpers for the Kakuge Yarou graphics (TIM based).

A Canvas wraps one TIM (4 or 8 bpp) and edits its palette indices in place:
erase Japanese labels, draw English ones with the game's own pixel fonts or a
TrueType font, then write the pixels back into the TIM data."""
import os
import struct

import font
import tim

FONTS_DIR = '/usr/share/fonts'


def find_ttf(name):
    for root, _, files in os.walk(FONTS_DIR):
        if name in files:
            return os.path.join(root, name)
    raise FileNotFoundError(name)


# 3x5 capitals for tiny icon text (advance 4)
SMALL = {
    'A': ['.#.', '#.#', '###', '#.#', '#.#'], 'B': ['##.', '#.#', '##.', '#.#', '##.'],
    'C': ['.##', '#..', '#..', '#..', '.##'], 'D': ['##.', '#.#', '#.#', '#.#', '##.'],
    'E': ['###', '#..', '##.', '#..', '###'], 'F': ['###', '#..', '##.', '#..', '#..'],
    'G': ['.##', '#..', '#.#', '#.#', '.##'], 'H': ['#.#', '#.#', '###', '#.#', '#.#'],
    'I': ['###', '.#.', '.#.', '.#.', '###'], 'J': ['..#', '..#', '..#', '#.#', '.#.'],
    'K': ['#.#', '#.#', '##.', '#.#', '#.#'], 'L': ['#..', '#..', '#..', '#..', '###'],
    'M': ['#.#', '###', '###', '#.#', '#.#'], 'N': ['##.', '#.#', '#.#', '#.#', '#.#'],
    'O': ['.#.', '#.#', '#.#', '#.#', '.#.'], 'P': ['##.', '#.#', '##.', '#..', '#..'],
    'Q': ['.#.', '#.#', '#.#', '##.', '.##'], 'R': ['##.', '#.#', '##.', '#.#', '#.#'],
    'S': ['.##', '#..', '.#.', '..#', '##.'], 'T': ['###', '.#.', '.#.', '.#.', '.#.'],
    'U': ['#.#', '#.#', '#.#', '#.#', '###'], 'V': ['#.#', '#.#', '#.#', '#.#', '.#.'],
    'W': ['#.#', '#.#', '###', '###', '#.#'], 'X': ['#.#', '#.#', '.#.', '#.#', '#.#'],
    'Y': ['#.#', '#.#', '.#.', '.#.', '.#.'], 'Z': ['###', '..#', '.#.', '#..', '###'],
    '0': ['###', '#.#', '#.#', '#.#', '###'], '1': ['.#.', '##.', '.#.', '.#.', '###'],
    '2': ['##.', '..#', '.#.', '#..', '###'], '3': ['##.', '..#', '.#.', '..#', '##.'],
    '4': ['#.#', '#.#', '###', '..#', '..#'], '5': ['###', '#..', '##.', '..#', '##.'],
    '6': ['.##', '#..', '###', '#.#', '###'], '7': ['###', '..#', '.#.', '.#.', '.#.'],
    '8': ['###', '#.#', '###', '#.#', '###'], '9': ['###', '#.#', '###', '..#', '##.'],
    ' ': ['..', '..', '..', '..', '..'], '-': ['...', '...', '###', '...', '...'],
    '.': ['.', '.', '.', '.', '#'], '!': ['#', '#', '#', '.', '#'], '/': ['..#', '..#', '.#.', '#..', '#..'],
    ':': ['.', '#', '.', '#', '.'], "'": ['#', '#', '.', '.', '.'], '?': ['##.', '..#', '.#.', '...', '.#.'],
    '&': ['.#.', '#.#', '.#.', '#.#', '.##'], '(': ['.#', '#.', '#.', '#.', '.#'], ')': ['#.', '.#', '.#', '.#', '#.'],
}


def glyph_rows(ch, which):
    """Rows of '#'/'.' for a character in a font: 'p' proportional (12 rows),
    'c' condensed (12 rows), 's' 3x5 small."""
    if which == 's':
        return SMALL[ch]
    if which == 'c':
        return font.C.get(ch) or font.G[ch]
    return font.G[ch]


def _ink_cols(rows):
    cols = [k for k in range(len(rows[0])) if any(r[k] == '#' for r in rows)]
    return (min(cols), max(cols) + 1) if cols else (0, 1)


def badge_width(s, which):
    """Width of s drawn by Canvas.badge (tight spacing, 2px spaces)."""
    w = 0
    for ch in s:
        if ch == ' ':
            w += 2
        else:
            a, b = _ink_cols(glyph_rows(ch, which))
            w += b - a + 1
    return w - 1


def text_width(s, which='p'):
    if which == 's':
        return sum(len(SMALL[c][0]) + 1 for c in s) - 1
    if which == 'c':
        return sum(font.cwidth(c) + 1 for c in s) - 1
    return font.text_width(s) - 1


class Canvas:
    def __init__(self, data, off):
        self.data = data            # bytearray holding the TIM
        self.t = tim.parse(data, off)
        self.w = tim.width_px(self.t)
        self.h = self.t['h']
        cols = self.t['clut'][4] if self.t['clut'] else []
        n = 16 if self.t['bpp'] == 4 else 256
        self.raw = cols[:n]
        self.pal = [tim.color(c) for c in self.raw]

    # --- pixels ---------------------------------------------------------
    def get(self, x, y):
        return tim.index_get(self.t, x, y)

    def set(self, x, y, v):
        if 0 <= x < self.w and 0 <= y < self.h:
            tim.index_set(self.t, x, y, v)

    def save(self):
        tim.write_back(self.data, self.t)

    def nearest(self, rgb, avoid=(0,)):
        best, bi = None, 0
        for i, c in enumerate(self.pal):
            if i in avoid or self.raw[i] == 0:
                continue
            d = sum((a - b) ** 2 for a, b in zip(c, rgb))
            if best is None or d < best:
                best, bi = d, i
        return bi

    def common(self, x0, y0, x1, y1, border=True):
        """Most common index on the border of (or inside) a rectangle."""
        cnt = {}
        for y in range(y0, y1):
            for x in range(x0, x1):
                if border and y0 < y < y1 - 1 and x0 < x < x1 - 1:
                    continue
                v = self.get(x, y)
                cnt[v] = cnt.get(v, 0) + 1
        return max(cnt, key=cnt.get)

    # --- edits ----------------------------------------------------------
    def fill(self, x0, y0, x1, y1, v=None):
        if v is None:
            v = self.common(x0, y0, x1, y1)
        for y in range(y0, y1):
            for x in range(x0, x1):
                self.set(x, y, v)
        return v

    def replace(self, x0, y0, x1, y1, colors, v):
        for y in range(y0, y1):
            for x in range(x0, x1):
                if self.get(x, y) in colors:
                    self.set(x, y, v)

    def copy(self, sx, sy, w, h, dx, dy, src=None):
        src = src or self
        buf = [[src.get(sx + x, sy + y) for x in range(w)] for y in range(h)]
        for y in range(h):
            for x in range(w):
                self.set(dx + x, dy + y, buf[y][x])

    def text(self, x, y, s, fg, sh=None, which='p', outline=None, clip=None, top=0):
        """Draw s with its cell's top-left at (x, y). sh: colour of the
        game's label shadow (right and down-right of each pixel); outline:
        colour of a 1-px ring. Returns width."""
        mask = set()
        cx = x
        for ch in s:
            rows = glyph_rows(ch, which)
            for r, row in enumerate(rows[top:]):
                for i, p in enumerate(row):
                    if p == '#':
                        mask.add((cx + i, y + r))
            cx += len(rows[0]) + 1
        ok = (lambda px, py: True) if clip is None else \
            (lambda px, py: clip[0] <= px < clip[2] and clip[1] <= py < clip[3])
        if outline is not None:
            for (px, py) in mask:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        q = (px + dx, py + dy)
                        if q not in mask and ok(*q):
                            self.set(q[0], q[1], outline)
        if sh is not None:
            for (px, py) in mask:
                for q in ((px + 1, py), (px + 1, py + 1)):
                    if q not in mask and ok(*q):
                        self.set(q[0], q[1], sh)
        for (px, py) in mask:
            if ok(px, py):
                self.set(px, py, fg)
        return cx - x - 1

    def vtext_in(self, box, s, fg, sh=None, which='p'):
        """Text rotated 90 degrees counter-clockwise (read bottom to top),
        centred in box. The shadow follows the rotated glyphs."""
        x0, y0, x1, y1 = box
        mask = set()
        cx = 0
        for ch in s:
            rows = glyph_rows(ch, which)
            for r, row in enumerate(rows):
                for i, p in enumerate(row):
                    if p == '#':
                        mask.add((cx + i, r))
            cx += len(rows[0]) + 1
        w = cx - 1
        top = 1 if which != 's' else 0
        # rotate: text x -> screen up, text row -> screen x
        if w > y1 - y0:
            raise ValueError('vertical label %r does not fit' % s)
        if which == 's':
            sx = x0 + (x1 - x0 - 5) // 2
        else:
            sx = x0 + (x1 - x0 - 9) // 2 - top
        sy = y1 - 1 - (y1 - y0 - w) // 2
        pts = {(sx + r, sy - tx) for (tx, r) in mask}
        if sh is not None:
            for (px, py) in pts:
                for q in ((px + 1, py), (px + 1, py + 1)):
                    if q not in pts:
                        self.set(q[0], q[1], sh)
        for (px, py) in pts:
            self.set(px, py, fg)

    def text_in(self, box, s, fg, sh=None, which='p', outline=None, align='c', top=1, clip=None):
        """Centre (or left/right align) s in box=(x0,y0,x1,y1), vertically by
        its cap height. Falls back to the condensed font when too wide."""
        x0, y0, x1, y1 = box
        w = text_width(s, which)
        if which == 'p' and w > x1 - x0:
            which = 'c'
            w = text_width(s, which)
        if w > x1 - x0:
            raise ValueError('label %r (%d px) does not fit in %r' % (s, w, box))
        caph = 5 if which == 's' else 9
        y = y0 + (y1 - y0 - caph) // 2 - (0 if which == 's' else top)
        if align == 'l':
            x = x0
        elif align == 'r':
            x = x1 - w
        else:
            x = x0 + (x1 - x0 - w + 1) // 2
        return self.text(x, y, s, fg, sh, which, outline, clip)

    def ttf(self, x, y, s, path, size, colors, outline=None, thick=1, stroke=0, skew=0.0,
            anchor='la', clip=None):
        """Draw TrueType text. colors: list of indices used top-to-bottom as a
        vertical gradient (or one index). Returns the bounding box drawn."""
        from PIL import Image, ImageDraw, ImageFont
        f = ImageFont.truetype(path, size)
        W, H = self.w * 2, self.h * 2
        m = Image.new('L', (W, H), 0)
        d = ImageDraw.Draw(m)
        d.text((x, y), s, font=f, fill=255, anchor=anchor, stroke_width=stroke, stroke_fill=255)
        if skew:
            m = m.transform(m.size, Image.AFFINE, (1, skew, -skew * (y + size), 0, 1, 0), Image.NEAREST)
        px = m.load()
        ink = {(i, j) for j in range(self.h) for i in range(self.w) if px[i, j] >= 128}
        if not ink:
            return None
        ys = [p[1] for p in ink]
        top, bot = min(ys), max(ys)
        ok = (lambda a, b: True) if clip is None else \
            (lambda a, b: clip[0] <= a < clip[2] and clip[1] <= b < clip[3])
        if outline is not None:
            ring = set()
            for (a, b) in ink:
                for dx in range(-thick, thick + 1):
                    for dy in range(-thick, thick + 1):
                        q = (a + dx, b + dy)
                        if q not in ink:
                            ring.add(q)
            for q in ring:
                if ok(*q):
                    self.set(q[0], q[1], outline)
        if isinstance(colors, int):
            colors = [colors]
        for (a, b) in ink:
            k = (b - top) * len(colors) // (bot - top + 1)
            if ok(a, b):
                self.set(a, b, colors[k])
        xs = [p[0] for p in ink]
        return (min(xs), top, max(xs) + 1, bot + 1)

    # --- badge lettering (icons): black slab, 1px strokes, gradient ---
    def clear_letters(self, box, letters, art=None, bg=15, reach=4):
        """Remove lettering drawn in `letters` colours (plus the black around
        it) from box and rebuild what was behind: a removed pixel enclosed by
        art (art found both left and right, or above and below, within
        `reach`) takes the art colour; any other becomes bg, and art left next
        to bg gets a black edge again. Returns the set of cleared pixels."""
        x0, y0, x1, y1 = box
        if art is None:
            art = set(range(16)) - set(letters) - {12, bg}
        orig = {(x, y): self.get(x, y) for y in range(y0 - reach, y1 + reach)
                for x in range(x0 - reach, x1 + reach)}
        g = lambda x, y: orig.get((x, y), bg)
        gone = set()
        for y in range(y0, y1):
            for x in range(x0, x1):
                v = g(x, y)
                if v in letters:
                    gone.add((x, y))
                elif v == 12 and not any(g(x + dx, y + dy) in art
                                         for dx in (-1, 0, 1) for dy in (-1, 0, 1)):
                    gone.add((x, y))
        def probe(x, y, dx, dy):
            for k in range(1, reach + 1):
                v = g(x + dx * k, y + dy * k)
                if v in art:
                    return v
                if (x + dx * k, y + dy * k) not in gone and v != 12:
                    return None
            return None
        for (x, y) in gone:
            l, r, u, d = probe(x, y, -1, 0), probe(x, y, 1, 0), probe(x, y, 0, -1), probe(x, y, 0, 1)
            pick = None
            if l is not None and r is not None:
                pick = l if l == r else (l if u in (l, None) else r)
            elif u is not None and d is not None:
                pick = u
            self.set(x, y, bg if pick is None else pick)
        for (x, y) in gone:
            if self.get(x, y) == bg and any(self.get(x + dx, y + dy) in art
                                            for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                self.set(x, y, 12)
        return gone

    def badge(self, box, lines, grad, which=None, ink=12, slab=True, gap=1, valign='c'):
        """Centred lines of caps in the icons' lettering style: 1px strokes
        filled with a vertical gradient (one colour per glyph row, spread over
        the cap height), on a solid black block with a 1px black margin.
        Letters are tightly spaced (1px between inked columns)."""
        x0, y0, x1, y1 = box
        if which is None:
            which = 'p' if all(badge_width(s, 'p') <= x1 - x0 - 2 for s in lines) else 'c'
        for s in lines:
            if badge_width(s, which) > x1 - x0 - 2:
                raise ValueError('badge text %r does not fit' % s)
        H = 9
        total = len(lines) * (H + 2) + (len(lines) - 1) * (gap - 1)
        y = y0 + ((y1 - y0 - total + 1) // 2 if valign == 'c' else 0)
        mask, rows = set(), {}
        for s in lines:
            cx = x0 + (x1 - x0 - badge_width(s, which) + 1) // 2
            for ch in s:
                if ch == ' ':
                    cx += 2
                    continue
                g = glyph_rows(ch, which)
                a, b = _ink_cols(g)
                for r in range(1, 1 + H):
                    for k in range(a, b):
                        if g[r][k] == '#':
                            mask.add((cx + k - a, y + r))
                            rows[(cx + k - a, y + r)] = r - 1
                cx += b - a + 1
            y += H + 1 + gap
        if slab:
            blk = {(a + dx, b + dy) for (a, b) in mask for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
            for b in {q[1] for q in blk}:
                xs = sorted(a for (a, bb) in blk if bb == b)
                for a0, a1 in zip(xs, xs[1:]):
                    if 1 < a1 - a0 <= 3:
                        for a in range(a0 + 1, a1):
                            blk.add((a, b))
            for q in blk:
                self.set(q[0], q[1], ink)
        for q in mask:
            self.set(q[0], q[1], grad[rows[q] * len(grad) // H])
        return mask

    def smooth_text(self, box, s, font_path, size, ramp, outline=None, sx=1.0, align='c'):
        """Anti-aliased TrueType text: 4x supersampled coverage mapped onto
        ramp (darkest edge ... solid fill), with an optional 1px outline
        around every inked pixel. Centred in box (vertically on the cap
        height and descenders actually drawn). Returns the drawn bbox."""
        from PIL import Image, ImageDraw, ImageFont
        S = 4
        f = ImageFont.truetype(font_path, size * S)
        im = Image.new('L', (int(f.getlength(s)) + 8 * S, size * S * 2), 0)
        ImageDraw.Draw(im).text((4 * S, size * S // 2), s, font=f, fill=255)
        im = im.crop(im.getbbox())
        w, h = im.size
        w2, h2 = max(1, round(w * sx / S)), max(1, round(h / S))
        sm = im.resize((w2 * S, h2 * S), Image.LANCZOS).resize((w2, h2), Image.BOX)
        x0, y0, x1, y1 = box
        if w2 > x1 - x0 - (2 if outline is not None else 0) or h2 > y1 - y0 - (2 if outline is not None else 0):
            raise ValueError('text %r (%dx%d) does not fit %r' % (s, w2, h2, box))
        ox = {'c': x0 + (x1 - x0 - w2) // 2, 'l': x0 + 1, 'r': x1 - 1 - w2}[align]
        oy = y0 + (y1 - y0 - h2) // 2
        px = sm.load()
        ink = {}
        for j in range(h2):
            for i in range(w2):
                v = px[i, j] / 255
                if v >= 0.12:
                    ink[(ox + i, oy + j)] = ramp[min(len(ramp) - 1, int(v * len(ramp)))]
        if outline is not None:
            for (x, y) in ink:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        if (x + dx, y + dy) not in ink:
                            self.set(x + dx, y + dy, outline)
        for (x, y), v in ink.items():
            self.set(x, y, v)
        return (ox, oy, ox + w2, oy + h2)

    # --- preview ----------------------------------------------------------
    def image(self, scale=1, bg=(255, 0, 255)):
        from PIL import Image
        im = Image.new('RGB', (self.w, self.h))
        px = im.load()
        for y in range(self.h):
            for x in range(self.w):
                i = self.get(x, y)
                px[x, y] = bg if self.raw[i] == 0 else self.pal[i]
        if scale != 1:
            im = im.resize((self.w * scale, self.h * scale), Image.NEAREST)
        return im


# --- archive (file 004 style: offset table, separately compressed blocks) ---
def archive_split(raw):
    n = struct.unpack_from('<I', raw, 0)[0]
    offs = list(struct.unpack_from('<%dI' % (n // 4), raw, 0))
    blocks = []
    for k in range(len(offs) - 1):
        blocks.append(raw[offs[k]:offs[k + 1]])
    return n, blocks


def archive_join(n, blocks):
    offs = []
    body = bytearray()
    for b in blocks:
        offs.append(n + len(body))
        body += b
    offs.append(n + len(body))
    head = struct.pack('<%dI' % len(offs), *offs)
    assert len(head) == n
    return head + bytes(body)
