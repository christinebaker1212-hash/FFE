"""Redrawn graphics: English labels drawn into the game's TIM images.

Each edit names a TIM by file; TIMs that are also packed into a bundle (ETCDAT/ETCTIM.BIN
holds copies of the ETCDAT TIMs at the same VRAM position) are edited in both places.
See docs/dw-engine-notes.md (Graphics).
"""
import struct, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import tim, pixfont

BUNDLES = {'/ETCDAT/ETCTIM.BIN': ('/ETCDAT/BI_IN.TIM', '/ETCDAT/FI_INFO.TIM', '/ETCDAT/SYSTEM_W.TIM')}


def label(idx, x, y, text, fill, shadow, font=pixfont.SMALL):
    """Draw text with a 1 px drop shadow (right and below), like the original kana labels."""
    rows = pixfont.render(text, font)
    for dy, r in enumerate(rows):
        for dx, c in enumerate(r):
            if c == '#':
                for sx, sy in ((1, 0), (0, 1), (1, 1)):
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
