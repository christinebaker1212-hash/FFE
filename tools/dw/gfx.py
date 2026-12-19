"""Redrawn graphics: English labels drawn into the game's TIM images.

Each edit names a TIM by file; TIMs that are also packed into a bundle (ETCDAT/ETCTIM.BIN
holds copies of the ETCDAT TIMs at the same VRAM position) are edited in both places.
See docs/dw-engine-notes.md (Graphics).
"""
import struct, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import tim, pixfont

BUNDLES = {'/ETCDAT/ETCTIM.BIN': ('/ETCDAT/BI_IN.TIM', '/ETCDAT/FI_INFO.TIM', '/ETCDAT/SYSTEM_W.TIM')}


SHADOW = ((1, 0), (0, 1), (1, 1))
OUTLINE = ((-1, -1), (0, -1), (1, -1), (-1, 0), (1, 0), (-1, 1), (0, 1), (1, 1))


def label(idx, x, y, text, fill, shadow, font=pixfont.SMALL, rows=None, around=SHADOW, ymax=None):
    """Draw text with a 1 px drop shadow (right and below), like the original kana labels,
    or with a full outline (around=OUTLINE). rows: pre-rendered rows instead of text."""
    rows = rows or pixfont.render(text, font)
    for dy, r in enumerate(rows):
        for dx, c in enumerate(r):
            if c == '#':
                for sx, sy in around:
                    if ymax is not None and dy + sy >= ymax:
                        continue
                    if idx[y + dy + sy][x + dx + sx] != fill:
                        idx[y + dy + sy][x + dx + sx] = shadow
    for dy, r in enumerate(rows):
        for dx, c in enumerate(r):
            if c == '#':
                idx[y + dy][x + dx] = fill
    return len(rows[0]) + 1, len(rows) + 1


def clear(idx, x0, y0, x1, y1, v=0):
    for y in range(y0, y1):
        for x in range(x0, x1):
            idx[y][x] = v


# ---- main menu captions (FI_INFO.TIM, CLUT row 13: 1 = light, f = dark shadow) ----
MENU_TABLE = 0x80130768          # 8-byte entries: x, y (s16), w, h, u, v-191 (u8)
MENU_CAPS = [  # entry, text, icon centre x, pack position (x, y) in the TIM
    (1, 'ITEM', 31, (104, 19)),
    (2, 'STATUS', 67, (80, 19)),
    (3, 'PLAYER', 104, (80, 26)),
    (4, 'PRAISE', 31, (104, 26)),
    (5, 'SCOLD', 67, (80, 33)),
    (6, 'SLEEP', 106, (100, 33)),
    (7, 'FISH', 31, (80, 40)),
]


def menu_captions(idx):
    clear(idx, 80, 19, 128, 40)
    clear(idx, 80, 40, 98, 47)
    out = []
    for n, text, cx, (x, y) in MENU_CAPS:
        w, h = label(idx, x, y, text, 1, 15)
        assert x + w <= (128 if y < 40 else 98), text
        out.append((n, cx - w // 2, w, h, x, y))
    return out


# ---- status page (SYSTEM_W.TIM); label table: x, y (s16), w, h, u, v (u8) ----
STATUS_TABLE = 0x80130bfc


def status_labels(idx):
    from collections import Counter
    out = {}
    # banners: gold gradient (rebuilt per row), black (1) lettering; 53 x 11 at v 75/86/97
    for n, (v0, text) in enumerate(((75, 'PROFILE'), (86, 'CONDITION'), (97, 'PARAMETERS'))):
        for y in range(v0 + 1, v0 + 10):
            row = idx[y]
            bg = Counter(c for c in row[1:51] if c not in (1, 8)).most_common(1)[0][0]
            for x in range(1, 51):
                row[x] = bg
        w = pixfont.width(text)
        label(idx, (52 - w) // 2, v0 + 2, text, 1, 8, around=())
    # name / type / weight / age: blue (2) with a light (1) outline, transparent ground
    for n, (x0, y0, w0, text) in enumerate(((128, 48, 26, 'NAME'), (154, 48, 26, 'TYPE'),
                                           (180, 48, 28, 'WEIGHT'), (128, 58, 19, 'AGE'))):
        clear(idx, x0, y0, x0 + w0, y0 + 10)
        w = pixfont.width(text)
        assert w + 2 <= w0, text
        label(idx, x0 + (w0 - w) // 2, y0 + 2, text, 2, 1, around=OUTLINE)
    # attribute / nature / sleep cycle: coloured on a black (15) box; moved to free space and
    # widened (table entries 7..9: そくせい, せいしつ, ねおき)
    clear(idx, 0, 56, 76, 64, 15)       # old strip: transparent in palette row 0 like its ground
    x = 80
    for n, (text, fill, shade, cx) in enumerate((('ATTRIBUTE', 12, 13, 59), ('NATURE', 6, 7, 21),
                                                 ('SLEEP CYCLE', 8, 9, 105))):
        w = pixfont.width(text) + 3
        clear(idx, x, 100, x + w, 108, 15)
        label(idx, x + 1, 101, text, fill, shade, ymax=6)
        out[7 + n] = (cx - w // 2, w, 8, x, 100)
        x += w + 1
    # happiness / speed / brains: game font, yellow (14) with the text renderer's (+1, +1) dark (13)
    # shadow, clear (15) ground
    for n, x0, y0, text, gap in ((17, 120, 70, 'Happiness', 0), (18, 212, 70, 'Speed', 1),
                                   (19, 212, 82, 'Brains', 1)):
        if n == 18:
            clear(idx, 212, 58, 248, 94, 15)
        rows = pixfont.render_game(text, gap)
        w = len(rows[0]) + 1
        clear(idx, x0, y0, x0 + w, y0 + 12, 15)
        label(idx, x0, y0, text, 14, 13, rows=rows, around=((1, 1),), ymax=11)
        out[n] = (None, w, 12, x0, y0)
    return out


def patch_status_table(exe, res, off):
    for n, (x, w, h, u, v) in res.items():
        o = off(STATUS_TABLE + 8 * n)
        ox, oy, ow, oh, ou, ov = struct.unpack_from('<hhBBBB', exe, o)
        assert (oh, ov) in ((8, 56), (12, 58), (12, 70), (12, 82)), (n, oh, ov)
        struct.pack_into('<hhBBBB', exe, o, ox if x is None else x, oy, w, h, u, v)


def patch_menu_table(exe, caps, off):
    for n, x, w, h, u, y in caps:
        o = off(MENU_TABLE + 8 * n)
        ox, oy, ow, oh, ou, ov = struct.unpack_from('<hhBBBB', exe, o)
        assert oh == 7 and ou in (80, 108), (n, ou)
        struct.pack_into('<hhBBBB', exe, o, x, oy, w, h, u, y + 1)


def edit_tim(data, fn):
    d = bytearray(data)
    t = tim.Tim(d)
    idx = t.indices()
    r = fn(idx)
    t.put_indices(idx)
    return bytes(d), r


def apply(img, exe, off):
    """Edit the TIMs in the disc image and the EXE tables that point into them."""
    files = {}
    res = {}
    def edit(path, fn):
        data = files.get(path) or img.read(path)
        files[path], res[path] = edit_tim(data, fn)
    edit('/ETCDAT/FI_INFO.TIM', menu_captions)
    patch_menu_table(exe, res['/ETCDAT/FI_INFO.TIM'], off)
    edit('/ETCDAT/SYSTEM_W.TIM', status_labels)
    patch_status_table(exe, res['/ETCDAT/SYSTEM_W.TIM'], off)
    # bundles: copy the edited pixel data over the matching TIM inside the bundle
    for bpath, members in BUNDLES.items():
        b = bytearray(img.read(bpath))
        for m in members:
            if m not in files:
                continue
            src = tim.Tim(bytearray(files[m]))
            for t in tim.find(b):
                if t.img_xy == src.img_xy and (t.w, t.h, t.bpp) == (src.w, src.h, src.bpp):
                    n = src.hw * 2 * src.h
                    b[t.pix_off:t.pix_off + n] = files[m][src.pix_off:src.pix_off + n]
                    break
            else:
                raise AssertionError('no copy of %s in %s' % (m, bpath))
        files[bpath] = bytes(b)
    for path, data in files.items():
        assert len(data) == len(img.read(path))
        img.replace(path, data)
    return list(files)
