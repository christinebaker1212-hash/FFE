"""Redrawn graphics: English labels drawn into the game's TIM images.

Each edit names a TIM by file; TIMs that are also packed into a bundle (ETCDAT/ETCTIM.BIN
holds copies of the ETCDAT TIMs at the same VRAM position) are edited in both places.
See docs/dw-engine-notes.md (Graphics).
"""
import struct, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import tim, pixfont, engine, cards, logos, stdnames, title, vsfont, mapsigns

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


# ---- move set page (SYSTEM_W.TIM): specialty row labels of the learned-moves grid ----
# The loop at 0x800c4144 draws, for each specialty i (0..6), the slice u = 20 * i, v = 152
# (TIM row 24), 20 x 10, at x = -67 (beside the grid) and at x = 100 (only the first row
# shows; the move-data window covers the rest). The English labels have their own widths,
# so u, w and the left column's x come from byte tables at engine.GFX_DATA.
SPECIALTIES = ('FIRE', 'FIGHTER', 'AIR', 'NATURE', 'ICE', 'MACHINE', 'FILTH')  # 火炎 格闘 大気 自然 氷水 機械 汚物
GRID_RIGHT = -48                 # rightmost pixel (shadow) of the left column labels
GRID_LOOP = 0x800c4144


def move_labels(idx):
    clear(idx, 0, 24, 140, 34, 15)              # 7 kanji pairs, white (10) / dark (13) shadow
    x = 0; out = []
    for text in SPECIALTIES:
        w, _ = label(idx, x, 26, text, 10, 13)
        out.append((x, w))
        x += w + 1
    assert x <= 141, x
    # "WAZA DATA" (romanized 技) -> "MOVE DATA": same 5+3+3+3 px letters, in the sheet's
    # outlined 3x5 font (1 = fill, 12 = antialias, 13 = outline, 15 = clear)
    G = {'M': ['#...#', '##+##', '#.#.#', '#...#', '#...#'],
         'O': ['+#+', '#.#', '#.#', '#.#', '+#+'],
         'V': ['#.#', '#.#', '#.#', '#.#', '.#.'],
         'E': ['###', '#..', '###', '#..', '###']}
    x0 = 18
    for ch in 'MOVE':
        g = G[ch]
        for dy, r in enumerate(g):
            for dx, c in enumerate(r):
                idx[49 + dy][x0 + dx] = {'#': 1, '+': 12, '.': 0}[c]
        x0 += len(g[0]) + 1
    ink = lambda x, y: idx[y][x] in (1, 12)
    for y in range(48, 55):
        for x in range(17, 36):
            if not ink(x, y):
                near = any(ink(x + a, y + b) for a in (-1, 0, 1) for b in (-1, 0, 1)
                           if 48 <= y + b <= 54)
                idx[y][x] = 13 if near else 15
    return out


def patch_move_grid(exe, slices, off, table):
    w32 = lambda a: struct.unpack_from('<I', exe, off(a))[0]
    def put(a, old, new):
        assert w32(a) == old, (hex(a), hex(w32(a)))
        struct.pack_into('<I', exe, off(a), new)
    us = bytes(u for u, w in slices); ws = bytes(w for u, w in slices)
    xs = bytes((GRID_RIGHT - w + 1) & 0xff for u, w in slices)
    exe[off(table):off(table) + 21] = us + ws + xs
    hi = (table + 0x8000) >> 16
    lo = lambda a: (a - (hi << 16)) & 0xffff
    for base, has_x in ((GRID_LOOP, True), (GRID_LOOP + 0x60, False)):
        # u: sll/add/sll/andi -> lui at / addu at, at, s1 / lbu v0, U(at) / nop
        put(base + 0, 0x00111080, 0x3c010000 | hi)
        put(base + 4, 0x00511020, 0x00310821)
        put(base + 8, 0x00021080, 0x90220000 | lo(table))
        put(base + 12, 0x304200ff, 0)
        # x (left column) and w: 'addiu a0, zero, -67' / 'addiu a2, zero, 20' (at is untouched
        # in between: only v0/a1 and sp stores)
        if has_x:
            put(base + 0x4c, 0x2404ffbd, 0x80240000 | lo(table + 14))     # lb a0, X(at)
        else:
            assert w32(base + 0x4c) == 0x24040064
        put(base + 0x50, 0x24060014, 0x90260000 | lo(table + 7))         # lbu a2, W(at)
        for a in range(base + 16, base + 0x4c, 4):     # nothing in between touches $at
            w = w32(a)
            assert (w >> 21) & 31 != 1 and (w >> 16) & 31 != 1 and (w >> 11) & 31 != 1, hex(a)


# ---- FI_INFO event boxes 進化 / ウンコ / 死亡 (32 x 16). No code or data reference to these
# slices was found (likely unused); redrawn in place at the same size.
EVENT_BOXES = ((160, 32, 'EVOLVE', 11, 5), (128, 48, 'POOP', 11, 8), (160, 48, 'DEATH', 12, 14))


def event_boxes(idx):
    for x0, y0, text, fill, ink in EVENT_BOXES:
        ok = lambda x, y: idx[y][x] in (fill, ink)
        xs = [x for x in range(x0, x0 + 32) if all(ok(x, y) for y in range(y0 + 5, y0 + 11))]
        ys = [y for y in range(y0, y0 + 16) if all(ok(x, y) for x in range(x0 + 6, x0 + 26))]
        ax, bx, ay, by = xs[0], xs[-1] + 1, ys[0], ys[-1] + 1
        assert bx - ax >= 24 and by - ay >= 8, (text, ax, bx, ay, by)
        clear(idx, ax, ay, bx, by, fill)
        w = pixfont.width(text); h = 6
        assert w <= bx - ax - 2, (text, bx - ax)
        label(idx, ax + (bx - ax - w) // 2, ay + (by - ay - h) // 2, text, ink, ink, around=())


# ---- battle HUD (BI_IN.TIM): "□で秒殺" pulses at the top right, right of the "FINISH!!"
# graphic, when the finisher gauge is full. The BTL/STD/VS overlays build the quad with
# constants: u 128..165, v 136..145, x 110..147 (BTL) or x0..x0 + 37 (STD/VS, x0 = -86 or
# 110), y -75..-66. The English needs u 128..174; the quad grows to the right (x1 = 156).
FIN_TEXT = 'QUICK KILL'
FIN_U1 = 174
FIN_W = FIN_U1 - 128


def finisher_label(idx):
    clear(idx, 137, 8, 184, 17)                 # keep the square icon (128..136)
    assert all(idx[y][x] == 0 for y in range(8, 17) for x in range(165, 184))
    label(idx, 139, 10, FIN_TEXT, 10, 1, around=OUTLINE)
    assert max(x for y in range(8, 17) for x in range(128, 184) if idx[y][x]) < FIN_U1


def patch_finisher(data):
    """Patch the finisher label quad in an overlay: u1, and x1 (BTL: constant 147;
    STD/VS: 'addi v0, v0, 37' from x0)."""
    li = lambda v: struct.pack('<I', 0x24020000 | (v & 0xffff))
    uv = [0x80, 0x88, 0xa5, 0x88, 0x80, 0x91, 0xa5, 0x91]
    hits = [o for o in range(0, len(data) - 128, 4)
            if all(data[o + 8 * k:o + 8 * k + 4] == li(v) for k, v in enumerate(uv))]
    assert len(hits) == 1, hits
    o = hits[0]
    for k in (2, 6):
        data[o + 8 * k:o + 8 * k + 4] = li(FIN_U1)
    n93 = nadd = 0
    for a in range(o + 64, o + 0x180, 4):
        w = struct.unpack_from('<I', data, a)[0]
        if w == 0x24020093:                                                  # addiu v0, zero, 147
            struct.pack_into('<I', data, a, 0x24020000 | (110 + FIN_W)); n93 += 1
        elif w == 0x20420025:                                                # addi v0, v0, 37
            struct.pack_into('<I', data, a, 0x20420000 | FIN_W); nadd += 1
    assert (n93, nadd) in ((2, 0), (0, 2)), (n93, nadd)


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
    edit('/ETCDAT/FI_INFO.TIM', event_boxes)
    edit('/ETCDAT/BI_IN.TIM', finisher_label)
    edit('/ETCDAT/SYSTEM_W.TIM', status_labels)
    patch_status_table(exe, res['/ETCDAT/SYSTEM_W.TIM'], off)
    edit('/ETCDAT/SYSTEM_W.TIM', move_labels)
    patch_move_grid(exe, res['/ETCDAT/SYSTEM_W.TIM'], off, engine.GFX_DATA)
    files['/CARD/CARD.ALL'] = cards.apply(img.read('/CARD/CARD.ALL'))
    files.update(logos.apply(img))
    files.update(title.apply(img))
    files.update(mapsigns.apply(img))
    files['/STDDAT/STDTIM.BIN'] = bytes(stdnames.apply_fonts(bytearray(img.read('/STDDAT/STDTIM.BIN'))))
    files['/STDDAT/TAISEN_F.TIM'] = bytes(vsfont.apply_font(bytearray(img.read('/STDDAT/TAISEN_F.TIM'))))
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
