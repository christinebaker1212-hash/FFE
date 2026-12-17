"""Japanese text drawn into images, redrawn in English.

Text is set with the English system font (font_en: the same glyphs and advances the game
uses), as 2-bit values (1 shadow, 2 anti-alias, 3 stroke) that each image maps to its own
palette indices.

  * root 131 (UI sprite sheet, 4bpp 256x256): the vibration pop-up label (sprite 160,
    88x16 at 0,144) and three name labels (sprites 8-10, 96x16 at 0,96 / 0,112 / 0,128)."""
import os, struct, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import font_en, tim

_G = None
def glyphs():
    global _G
    if _G is None: _G = font_en.sheet_glyphs()
    return _G

def text_width(s):
    G = glyphs()
    return sum(G[ch][1] if ch != ' ' else font_en.SPACE_WIDTH for ch in s) + 2

def render(s):
    """One line of text -> uint8 array (12 rows) of values 0-3; ink starts at column 0."""
    G = glyphs()
    w = text_width(s) + 12
    out = np.zeros((12, w), np.uint8); x = -2
    for ch in s:
        if ch == ' ': x += font_en.SPACE_WIDTH; continue
        g, adv = G[ch]
        for yy in range(12):
            for xx in range(12):
                v = g[yy, xx]
                if v and 0 <= x + xx < w and v > out[yy, x + xx]: out[yy, x + xx] = v
        x += adv
    cols = np.nonzero(out.any(0))[0]
    return out[:, :cols.max() + 1] if len(cols) else out[:, :1]

def outlined(a):
    """Add a 1-pixel ring (value 4) around the ink, as the Japanese labels have."""
    h, w = a.shape
    b = np.zeros((h + 2, w + 2), np.uint8); b[1:-1, 1:-1] = a
    ink = b >= 2
    ring = np.zeros_like(ink)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            ring |= np.roll(np.roll(ink, dy, 0), dx, 1)
    b[ring & (b < 2)] = 4
    return b

# ---------------------------------------------------------------- 4bpp TIM access

class Tim4:
    def __init__(self, data, off=0):
        self.d = bytearray(data); self.t = tim.parse(bytes(data), off)
        self.W = self.t['w'] * 4; self.H = self.t['h']; self.p = self.t['pixoff']
    def get(self, x, y):
        b = self.d[self.p + y * (self.W // 2) + x // 2]
        return b >> 4 if x & 1 else b & 15
    def set(self, x, y, v):
        o = self.p + y * (self.W // 2) + x // 2
        self.d[o] = (self.d[o] & 0x0F) | (v << 4) if x & 1 else (self.d[o] & 0xF0) | v
    def clear(self, x0, y0, w, h):
        for y in range(y0, y0 + h):
            for x in range(x0, x0 + w): self.set(x, y, 0)
    def blit(self, a, x0, y0, pal):
        for y in range(a.shape[0]):
            for x in range(a.shape[1]):
                if a[y, x]: self.set(x0 + x, y0 + y, pal[int(a[y, x])])

# root 131 label colours: 3 bright stroke, 6 mid grey, 13 dark outline (CLUTs 2, 7, 9, 10)
UI_PAL = {1: 13, 2: 6, 3: 3, 4: 13}
UI_LABELS = [  # (x, y, w, h, text, centre, top): top = first ink row of the Japanese label
    (0, 96, 96, 16, 'Squall', False, 97), (0, 112, 96, 16, 'Zell', False, 112),
    (0, 128, 96, 16, 'Rinoa', False, 129), (0, 144, 88, 16, 'Vibration', True, 144)]

def root131(data):
    t = Tim4(data)
    for x, y, w, h, s, centre, top in UI_LABELS:
        t.clear(x, y, w, h)
        a = outlined(render(s))
        a = a[np.nonzero(a.any(1))[0][0]:]     # first inked row lands on `top`
        # sit where the Japanese label sat (top-aligned in its slot), not centred vertically
        assert a.shape[1] <= w and top + a.shape[0] <= y + h, s
        ox = x + ((w - a.shape[1]) // 2 if centre else 0)
        t.blit(a, ox, top, UI_PAL)
    return bytes(t.d)

MENU_TAB = 0x800543F8 - 0x8000F800       # menu archive (root 22) sub-file table in the exe

def menu_sub(D, n):
    a, s = struct.unpack_from('<II', D.exe, MENU_TAB + 8 * n)
    return a & ~1, s

def put_menu_sub(b, n, data):
    """Replace menu archive sub-file n in place (same size)."""
    r22 = bytearray(b.new.get(('r', 22), b.D.root_file(22)))
    a, s = menu_sub(b.D, n)
    assert len(data) == s, (n, len(data), s)
    r22[a:a + s] = data
    b.new[('r', 22)] = bytes(r22)

def apply(b):
    b.new[('r', 131)] = root131(b.D.root_file(131))
    r22 = b.new.get(('r', 22), b.D.root_file(22))
    for n in PAD_PAGES:
        a, s = menu_sub(b.D, n)
        put_menu_sub(b, n, controller_page(r22[a:a + s], n).save())
    for n, fn in TUTORIAL.items():
        a, s = menu_sub(b.D, n)
        put_menu_sub(b, n, fn(r22[a:a + s]).save())
    import battlegfx, boldfont
    battlegfx.apply(b)
    boldfont.apply(b)
    boldfont.layout(b)

# ---------------------------------------------------------------- 8bpp pictures (RGB editing)

def c15(v):
    return np.array([(v & 31) * 255 // 31, (v >> 5 & 31) * 255 // 31, (v >> 10 & 31) * 255 // 31])

class Tim8:
    """An 8bpp TIM edited as RGB: changed pixels are mapped back to the nearest CLUT colour."""
    def __init__(self, data, off=0):
        self.d = bytearray(data); self.t = tim.parse(bytes(data), off)
        assert self.t['bpp'] == 1
        self.W = self.t['w'] * 2; self.H = self.t['h']; self.p = self.t['pixoff']
        self.idx = np.frombuffer(bytes(self.d[self.p:self.p + self.W * self.H]), np.uint8).reshape(self.H, self.W).copy()
        self.pal = np.array([c15(v) for v in self.t['cluts'][0]])
        self.rgb = self.pal[self.idx].astype(float)
    force = None
    def set_index(self, rect, index):
        """Set raw pixel indices in rect (x0, y0, x1, y1), e.g. to the see-through colour."""
        self.force = (self.force or []) + [(rect, index)]
    def save(self):
        if self.force:
            for (x0, y0, x1, y1), index in self.force:
                self.idx[y0:y1, x0:x1] = index
                self.rgb[y0:y1, x0:x1] = self.pal[index]
        orig = self.pal[self.idx].astype(float)
        ch = np.abs(self.rgb - orig).sum(2) > 0.5
        ys, xs = np.nonzero(ch)
        pal = self.pal.astype(float)
        usable = np.array([v != 0 for v in self.t['cluts'][0]])   # 0x0000 is see-through
        for y, x in zip(ys, xs):
            dist = ((pal - self.rgb[y, x]) ** 2).sum(1); dist[~usable] = 1e18
            self.idx[y, x] = int(dist.argmin())
        self.d[self.p:self.p + self.W * self.H] = self.idx.tobytes()
        return bytes(self.d)
    def preview(self):
        from PIL import Image
        return Image.fromarray(np.clip(self.rgb, 0, 255).astype(np.uint8))

def lum(rgb): return rgb.sum(2) / 3

def inpaint(rgb, mask, src=None):
    """Fill masked pixels from the outside in, each with the mean of its filled 8-neighbours.
    `src` (optional) marks the unmasked pixels that may serve as a source."""
    mask = mask.copy(); H, W = mask.shape
    if src is not None: mask0 = ~src & ~mask
    while mask.any():
        ys, xs = np.nonzero(mask); upd = []
        for y, x in zip(ys, xs):
            acc = np.zeros(3); n = 0
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1):
                    yy, xx = y + dy, x + dx
                    if (dy or dx) and 0 <= yy < H and 0 <= xx < W and not mask[yy, xx] \
                            and (src is None or not mask0[yy, xx]):
                        acc += rgb[yy, xx]; n += 1
            if n: upd.append((y, x, acc / n))
        if not upd:
            if src is None: break
            src = None; continue
        for y, x, v in upd: rgb[y, x] = v; mask[y, x] = False

def dilate(m, r=1):
    o = m.copy()
    for dy in range(-r, r + 1):
        for dx in range(-r, r + 1):
            o |= np.roll(np.roll(m, dy, 0), dx, 1)
    return o

def erase(img, rect, thr=110, keep=(), grow=1):
    """Erase text in rect (x0, y0, x1, y1): pixels brighter than thr (and `grow` px around
    them, which takes the anti-aliasing and the drop shadow), except inside `keep` rects."""
    x0, y0, x1, y1 = rect
    m = np.zeros(img.rgb.shape[:2], bool)
    sub = lum(img.rgb[y0:y1, x0:x1]) > thr
    m[y0:y1, x0:x1] = sub
    m = dilate(m, grow)
    clip = np.zeros_like(m); clip[y0:y1 + grow, x0:x1 + grow] = True
    m &= clip
    kept = np.zeros_like(m)
    for kx0, ky0, kx1, ky1 in keep:          # keep the coloured pixels there (button icons)
        sub = img.rgb[ky0:ky1, kx0:kx1]
        sat = sub.max(2) - sub.min(2)
        kept[ky0:ky1, kx0:kx1] |= dilate(sat > 60, 1)
    m &= ~kept
    # bright background glints next to the text are not used for filling (they smear), nor are
    # the kept coloured pixels
    ring = dilate(m, 2) & ~m
    L = lum(img.rgb)
    cap = np.percentile(L[ring], 75) + 12 if ring.any() else 255
    inpaint(img.rgb, m, src=(L <= cap) & ~kept)

def draw(img, x, y, s, ink=(236, 236, 236), shadow=(16, 16, 16), font='tiny', align='left'):
    """Set text with its top-left at (x, y) ('center' / 'right': x is that point / edge), with a
    one-pixel drop shadow to the lower right.  Returns the width."""
    import tinyfont
    a = tinyfont.render(s) if font == 'tiny' else (render(s) >= 2)
    h, w = a.shape
    if align == 'center': x -= w // 2
    elif align == 'right': x -= w
    H, W = img.rgb.shape[:2]
    for c, d in ((shadow, 1), (ink, 0)):
        if c is None: continue
        for yy, xx in zip(*np.nonzero(a)):
            py, px = y + yy + d, x + xx + d
            if 0 <= py < H and 0 <= px < W: img.rgb[py, px] = c
    return w

# ---------------------------------------------------------------- controller screens

# menu archive sub-files 63-65 (tutorial: controls for the field, the world map and battle;
# 320x216 8bpp).  The top half (controller labels) is the same on all three.
PAD_LEFT = ['L2 Button', 'L1 Button', 'D-pad', 'SELECT Button', 'START Button', 'Left Stick']
PAD_RIGHT = ['R2 Button', 'R1 Button', '@ Button', '@ Button', '@ Button', '@ Button', 'Right Stick']
PAD_NOTE = 'Analog controller sticks work only when the LED is lit'
PAD_HELP = ['D-pad Left/Right', 'turns the page.', '', 'Cancel button', 'returns to menu.']
PAD_KEYS = ['D-pad & Left Stick', 'Right Stick', 'SELECT Button', 'START Button', '@ Button', '@ Button',
            '@ Button', '@ Button', 'L1 Button', 'L2 Button', 'R1 Button', 'R2 Button']
PAD_PAGES = {
    63: ('Field', [
        'Move in 8 directions / Move in any direction', 'Not used', 'Not used',
        'Show the vibration ON/OFF screen', 'Talk / Confirm',
        'Hold with D-pad / Left Stick to walk', 'Talk / Start a card game', 'Open the menu',
        'Not used', 'Not used', 'Not used', 'Not used']),
    64: ('World Map', [
        'Move in 8 directions / Move in any direction', 'Vehicle forward / Reverse',
        'Switch world map display / Hide', 'Show the vibration ON/OFF screen',
        'Talk / Confirm / Board or leave vehicles', 'Vehicle reverse',
        'Vehicle forward / Lock camera on foot', 'Open the menu', 'Look around, turning left',
        'Not used', 'Look around, turning right', 'Switch the viewpoint']),
    65: ('Battle', [
        'Choose commands and items / Choose targets', 'Not used', 'Info display OFF while held',
        'Pause / Help (vibration ON/OFF screen)', 'Confirm', 'Cancel', 'Cycle the status display',
        'Switch to a character who can act', 'Show / Hide the target window',
        'Escape (press with R2 Button)', 'Trigger', 'Escape (press with L2 Button)']),
}

def controller_page(data, page):
    import tinyfont
    img = Tim8(data)
    title, lines = PAD_PAGES[page]
    # erase everything first (erasing works on brightness: new text must not be erased again)
    for k in range(len(PAD_LEFT)): erase(img, (8, 1 + 10 * k, 83, 12 + 10 * k), thr=40)
    for k, s in enumerate(PAD_RIGHT):
        keep = [(239, 1 + 10 * k, 252, 12 + 10 * k)] if s[0] == '@' else []
        erase(img, (239, 1 + 10 * k, 307, 12 + 10 * k), thr=40, keep=keep)
    erase(img, (30, 71, 290, 83), thr=30)
    erase(img, (96, 84, 250, 95), thr=90)
    for k, key in enumerate(PAD_KEYS):
        y = 97 + 10 * k
        keep = [(8, y - 2, 21, y + 9)] if key[0] == '@' else []
        band = lum(img.rgb[y - 1:y + 8, 6:314]) > 180         # the Japanese line's extent
        end = 6 + int(np.nonzero(band.any(0))[0].max()) + 3
        erase(img, (6, y - 2, min(end, 314), y + 9), thr=40, keep=keep)
    erase(img, (231, 161, 308, 212), thr=90)
    # then letter
    for k, s in enumerate(PAD_LEFT): draw(img, 13, 3 + 10 * k, s)
    for k, s in enumerate(PAD_RIGHT):
        draw(img, 251 if s[0] == '@' else 242, 3 + 10 * k, s[1:] if s[0] == '@' else s)
    draw(img, 160, 74, PAD_NOTE, ink=(72, 232, 72), shadow=(0, 40, 0), align='center')
    draw(img, 158, 86, title, align='center')
    icon_w = 10
    label = lambda key: key[1:] if key[0] == '@' else key
    lw = lambda key: (icon_w if key[0] == '@' else 0) + tinyfont.width(label(key))
    col_a = 10 + max(lw(PAD_KEYS[k]) for k in (1, 2, 3)) + 1
    col_b = 10 + max(lw(PAD_KEYS[k]) for k in range(4, 12)) + 1
    for k, (key, desc) in enumerate(zip(PAD_KEYS, lines)):
        y = 97 + 10 * k
        right = 306 if k < 6 else 229
        draw(img, 10 + (icon_w if key[0] == '@' else 0), y, label(key))
        col = 10 + lw(key) + 1 if k == 0 else (col_a if k < 4 else col_b)
        draw(img, col, y, ':')
        w = draw(img, col + 5, y, desc)
        assert col + 5 + w <= right, (page, desc)
    for k, s in enumerate(PAD_HELP):
        if s: draw(img, 234, 164 + 10 * k, s)
    return img

# ---------------------------------------------------------------- tutorial pictures (256x192 8bpp)

GAME_COLS = {3: (246, 246, 246), 2: (172, 172, 172), 1: (41, 41, 41)}   # the menu font's shades

def bright_box(img, box, thr=150):
    x0, y0, x1, y1 = box
    ys, xs = np.nonzero(lum(img.rgb[y0:y1, x0:x1]) > thr)
    return x0 + xs.min(), y0 + ys.min(), x0 + xs.max() + 1, y0 + ys.max() + 1

def draw_game(img, x, y, s, cols=GAME_COLS, align='left', clip=None):
    """Menu-font text (the English font sheet), cell top-left at (x, y)."""
    a = render(s); h, w = a.shape
    if align == 'right': x -= w
    elif align == 'center': x -= w // 2
    H, W = img.rgb.shape[:2]
    cx0, cy0, cx1, cy1 = clip or (0, 0, W, H)
    for yy, xx in zip(*np.nonzero(a)):
        py, px = y + yy, x + xx
        if cx0 <= px < cx1 and cy0 <= py < cy1: img.rgb[py, px] = cols[int(a[yy, xx])]
    return w

def draw_half(img, x, y, s, cols=GAME_COLS):
    """Menu-font text at half size, box-filtered (as in the shrunken screenshots)."""
    a = render(s)
    h, w = a.shape; h2, w2 = (h + 1) // 2 * 2, (w + 1) // 2 * 2
    col = np.zeros((h2, w2, 3)); al = np.zeros((h2, w2))
    for v, c in cols.items():
        m = np.zeros((h2, w2), bool); m[:h, :w] = a == v
        col[m] = c; al[m] = 1
    col = (col * al[..., None]).reshape(h2 // 2, 2, w2 // 2, 2, 3).sum((1, 3))
    al = al.reshape(h2 // 2, 2, w2 // 2, 2).sum((1, 3))
    H, W = img.rgb.shape[:2]
    for yy in range(h2 // 2):
        for xx in range(w2 // 2):
            k = al[yy, xx] / 4
            if k and 0 <= y + yy < H and 0 <= x + xx < W:
                img.rgb[y + yy, x + xx] = img.rgb[y + yy, x + xx] * (1 - k) + col[yy, xx] / al[yy, xx] * k
    return w2 // 2

def ink_scaled(img, x, y, s, k, ink=(8, 8, 8)):
    """Plain one-colour text, menu font scaled k times (for hand-drawn placeholder pages)."""
    a = np.kron(render(s) >= 2, np.ones((k, k), bool))
    H, W = img.rgb.shape[:2]
    for yy, xx in zip(*np.nonzero(a)):
        if 0 <= y + yy < H and 0 <= x + xx < W: img.rgb[y + yy, x + xx] = ink
    return a.shape[1]

# m074: battle windows, cut up for the battle tutorial.  (box of the Japanese, English, how)
# how: 'r' right-aligned to the Japanese, 'l' left-aligned; clipped ones give the left edge of
# the window they are cut off by and the text's start (one glyph further left, as in Japanese).
M074 = [  # rows with numbers take their height from the numbers (same font, unchanged)
    ((20, 4, 54, 19), 'Zell', 'r', (66, 4, 94, 19)), ((2, 19, 54, 34), 'Squall', 'r', (66, 19, 94, 34)),
    ((2, 34, 54, 49), 'Rinoa', 'r', (66, 34, 94, 49)),
    ((198, 8, 250, 22), 'Stock', 'l', None), ((198, 22, 250, 36), 'Unleash', 'l', None),
    ((8, 54, 60, 68), 'Attack', 'l', ('gf', -26)), ((8, 67, 60, 81), 'Magic', 'l', ('gf', -13)),
    ((8, 93, 60, 107), 'Item', 'l', ('gf', 13)),
    ((88, 54, 190, 68), 'Shiva', 'l', (196, 54, 232, 68)), ((88, 67, 190, 81), 'Ifrit', 'l', (196, 67, 232, 81)),
    ((88, 80, 190, 94), 'Quetzacoatl', 'l', (196, 80, 232, 94)),
    ((88, 93, 190, 107), 'Leviathan', 'l', (196, 93, 232, 107)),
    ((8, 117, 66, 131), 'Fire', 'l', (76, 117, 100, 131)), ((8, 130, 66, 144), 'Thunder', 'l', (76, 130, 100, 144)),
    ((8, 143, 68, 157), 'Blizzard', 'l', (76, 143, 100, 157)), ((8, 156, 66, 170), 'Cure', 'l', (76, 156, 100, 170)),
    ((120, 117, 225, 131), 'Potion', 'l', (232, 117, 252, 131)),
    ((120, 130, 225, 144), 'Phoenix Down', 'l', (232, 130, 252, 144)),
    ((8, 177, 70, 191), 'Draw', 'l', None), ((94, 177, 156, 191), 'Flurry', 'l', None),
]
M074_GF = (8, 80, 40, 94)     # the "G.F." command, already Latin
M074_CLIPPED = [  # (box, text, clip x0, clip x1, text x)
    ((151, 13, 193, 27), 'Fire', 151, 193, 143), ((151, 27, 193, 41), 'Thunder', 151, 193, 143),
    ((246, 54, 256, 68), 'Fire', 246, 256, 249), ((246, 67, 256, 81), 'Thunder', 246, 256, 249),
]

def m074(data):
    img = Tim8(data)
    gf_y = bright_box(img, M074_GF)[1]
    jobs = []
    for box, s, how, ref in M074:
        bx = bright_box(img, box)
        if ref is None: y = bx[1]
        elif ref[0] == 'gf': y = gf_y + ref[1]
        else: y = bright_box(img, ref)[1]
        jobs.append((bx, y, s, how)); erase(img, box, thr=120)
    for box, s, c0, c1, tx in M074_CLIPPED:
        by = bright_box(img, box); erase(img, box, thr=120)
        draw_game(img, tx, by[1] - 1, s, clip=(c0, box[1], c1, box[3]))
    for (x0, y0, x1, y1), y, s, how in jobs:
        if how == 'r': draw_game(img, x1, y - 1, s, align='right')
        else: draw_game(img, x0, y - 1, s)
    return img

# m071: the rule name 連鎖 (Chain), lettered like the SAME and PLUS of m073 (19 px tall).
BIG = {
 'C': ['.####.', '##..##', '##..##', '##....', '##....', '##....', '##....', '##....', '##....', '##....',
       '##....', '##....', '##....', '##....', '##....', '##..##', '##..##', '##..##', '.####.'],
 'H': ['##..##'] * 8 + ['######'] * 2 + ['##..##'] * 9,
 'A': ['.####.', '##..##', '##..##', '##..##', '##..##', '##..##', '##..##', '##..##', '######', '######',
       '##..##', '##..##', '##..##', '##..##', '##..##', '##..##', '##..##', '##..##', '##..##'],
 'I': ['##'] * 19,
 'N': ['##..##', '###.##', '###.##', '###.##', '####.#', '##.###', '##.###', '##.###', '##.###', '##.###',
       '##.###', '##.###', '##.###', '##..##', '##..##', '##..##', '##..##', '##..##', '##..##'],
}

def big_word(img, x, y, word):
    """SAME/PLUS-style capitals: white strokes shaded to grey at the right, dark outline."""
    cols = sum(len(BIG[c][0]) for c in word) + len(word) - 1
    m = np.zeros((19, cols), bool); px = 0
    for c in word:
        for r, row in enumerate(BIG[c]):
            for i, ch in enumerate(row):
                if ch == '#': m[r, px + i] = True
        px += len(BIG[c][0]) + 1
    M = np.zeros((21, cols + 2), bool); M[1:20, 1:cols + 1] = m
    ring = dilate(M, 1) & ~M
    H, W = img.rgb.shape[:2]
    for yy, xx in zip(*np.nonzero(ring)): img.rgb[y + yy - 1, x + xx - 1] = (16, 16, 16)
    for yy, xx in zip(*np.nonzero(M)):
        right_edge = not M[yy, xx + 1] if xx + 1 < M.shape[1] else True
        img.rgb[y + yy - 1, x + xx - 1] = (172, 172, 180) if right_edge else (246, 246, 246)
    return cols

def m071(data):
    img = Tim8(data)
    # the label is grey/white with a black outline on brown parchment: take out the unsaturated pixels
    x0, y0, x1, y1 = 211, 102, 249, 127
    sub = img.rgb[y0:y1, x0:x1]; sat = sub.max(2) - sub.min(2)
    m = np.zeros(img.rgb.shape[:2], bool); m[y0:y1, x0:x1] = sat < 28
    m = dilate(m, 1); clip = np.zeros_like(m); clip[y0:y1, x0:x1] = True; m &= clip
    S = img.rgb.max(2) - img.rgb.min(2)
    inpaint(img.rgb, m, src=S >= 28)
    w = sum(len(BIG[c][0]) for c in 'CHAIN') + 4
    big_word(img, 231 - w // 2, 105, 'CHAIN')
    return img

# m072: the card list in a shrunken screenshot of the card menu (pre-release card names; rows
# 5 and 10 cannot be read at this size)
M072 = [(110, 'Howlizard'), (117, 'Focalor Fake'), (124, 'Gheis Eye'), (131, 'Creeps'),
        (139, 'Behemoth'), (145, 'Ochu'), (151, 'Wendigo'), (159, 'Coeurl'),
        (165, 'Chimera Brain'), (172, 'Geyra')]

def m072(data):
    img = Tim8(data)
    x0, y0, x1, y1 = 140, 104, 202, 180
    orig = img.rgb.copy()
    S = img.rgb.max(2) - img.rgb.min(2)
    red = np.zeros(S.shape, bool); red[y0:y1, x0:x1] = S[y0:y1, x0:x1] > 60
    red = dilate(red, 1)                     # the red annotations drawn over the screenshot
    L = lum(img.rgb)
    m = np.zeros(S.shape, bool)
    for y, s in M072:
        m[y - 1:y + 6, 145:200] |= (L[y - 1:y + 6, 145:200] > 95) & (S[y - 1:y + 6, 145:200] < 60)
    m = dilate(m, 1) & ~red
    clip = np.zeros_like(m); clip[y0:y1, 144:201] = True; m &= clip
    inpaint(img.rgb, m, src=~red & (L < 110))
    for y, s in M072:
        draw_half(img, 146, y - 1, s)
    img.rgb[red] = orig[red]                 # annotations stay on top
    return img

def m075(data):
    img = Tim8(data)
    img.rgb[:] = np.where(lum(img.rgb)[..., None] < 200, 255.0, img.rgb)
    ink_scaled(img, 14, 20, 'Dummy', 4)
    ink_scaled(img, 96, 100, 'Battle', 2)
    ink_scaled(img, 96, 124, 'explanation', 2)
    ink_scaled(img, 96, 148, 'for overseas', 2)
    return img

PS_BUTTONS = ['OK Button', 'Up Button', 'Down Button', 'Left Button', 'Right Button']
PS_MENU = ['Outing', 'Return', 'Redo', 'How to Play']

def m179(data):
    img = Tim8(data)
    ys = []
    for k in range(5):
        box = (72, 44 + 12.5 * k, 128, 56 + 12.5 * k)
        box = tuple(int(v) for v in box)
        ys.append(bright_box(img, box, 180)); erase(img, box, thr=110)
    menu = []
    for k, (y0, y1) in enumerate(((119, 133), (133, 147), (146, 160), (159, 173))):
        box = (26, y0, 100, y1)
        menu.append(bright_box(img, box, 100)); erase(img, box, thr=95)
    img.set_index((16, 183, 52, 192), int(img.idx[191, 60]))   # tops of cut-off red letters (bottom edge)
    for (x0, y0, x1, y1), s in zip(ys, PS_BUTTONS): draw(img, x0, y0 + 1, s)
    dim = (128, 128, 136)
    for k, ((x0, y0, x1, y1), s) in enumerate(zip(menu, PS_MENU)):
        draw_game(img, x0, y0 - 1, s, cols=GAME_COLS if k != 1 else {3: dim, 2: (100, 100, 108), 1: (41, 41, 41)})
    return img

def sketch(data):
    """m180-182: pencil sketches marked 仮 ("temporary") in circles; the mark becomes TEMP."""
    import tinyfont
    img = Tim8(data)
    for cx, cy in ((65, 11), (242, 70), (232, 167)):
        box = (cx - 13, max(0, cy - 12), min(256, cx + 14), min(192, cy + 13))
        x0, y0, x1, y1 = box
        m = np.zeros(img.rgb.shape[:2], bool); m[y0:y1, x0:x1] = lum(img.rgb[y0:y1, x0:x1]) < 120
        m = dilate(m, 1); clip = np.zeros_like(m); clip[y0:y1, x0:x1] = True
        inpaint(img.rgb, m & clip)
        ink = (24, 24, 32)
        for t in np.linspace(0, 2 * np.pi, 200):
            px, py = int(round(cx + 15 * np.cos(t))), int(round(cy + 10 * np.sin(t)))
            if 0 <= px < 256 and 0 <= py < 192: img.rgb[py, px] = ink
        a = tinyfont.render('TEMP'); h, w = a.shape
        for yy, xx in zip(*np.nonzero(a)):
            img.rgb[cy - 3 + yy, cx - w // 2 + xx] = ink
    return img

TUTORIAL = {71: m071, 72: m072, 74: m074, 75: m075, 179: m179, 180: sketch, 181: sketch, 182: sketch}
