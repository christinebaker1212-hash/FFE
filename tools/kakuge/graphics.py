"""English graphics for Kakuge Yarou (GAME.DAT).

Each edit function receives Canvas objects for the images of one GAME.DAT
file and redraws the Japanese text in English. apply() is called by build.py;
`python3 tools/kakuge/graphics.py ORIGINAL.bin OUTDIR` writes before/after
previews of every edited image.

File numbers are 0-based (the table at 0x80061D38); "004_09" is file 4,
block/image 9.
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import gamedat  # noqa: E402
import gfx  # noqa: E402
import tim  # noqa: E402
from asm_moves import DESC_DY, FIELD_L, FIELD_R, FIELD_Y, ROW_M, ROW_Y, TOP, cell_box  # noqa: E402

EDITS = {}        # (file, image) -> function(canvas)


def edit(f, i):
    def deco(fn):
        EDITS[(f, i)] = fn
        return fn
    return deco


# --------------------------------------------------------------------------
# File 004: the editor / menu frames (320x224, 4 bpp, one shared palette)
# palette: 1 dark green (shadow), 2 dark teal (plate border), 4/5/6 teal
# panels, 10 green (inactive tab text), 11 yellow, 12 pale cyan (labels),
# 14 white, 15 near-black
SH = 1
LABEL = 12
WHITE = 14


def guide(c, x0=20, y0=None, x1=54, y1=None, bg=4):
    """The ガイド ("Guide") tab label above the help box (found by scanning
    for its pale-cyan pixels when y0 is not given)."""
    if y0 is None:
        ys = [y for y in range(100, c.h) for x in range(x0, x1) if c.get(x, y) == 12]
        y1 = max(ys) + 3
        y0 = y1 - 14
    c.replace(x0, y0, x1, y1, {12, 1, 2, 15}, bg)
    c.text_in((x0 + 1, y0, x1, y1 - 1), 'Guide', LABEL, SH)


def plate(c, x0, y0, x1, y1, text, fg=LABEL, redraw=True):
    """A label plate: border 2, fill 5. Optionally redrawn at a new size."""
    if redraw:
        c.fill(x0, y0, x1, y1, 2)
        c.fill(x0 + 1, y0 + 1, x1 - 1, y1 - 1, 5)
    c.text_in((x0 + 1, y0 + 1, x1 - 1, y1 - 1), text, fg, SH)


# The tab strip is a carousel: the tab before the active one (partly hidden),
# the active tab, then six more whose left parts are covered by their
# neighbours. Order: ストーリー プロフィール 設定 ビジュアル 技登録1 2 3 野.
TABS = ['Story', 'Profile', 'Settings', 'Visual', 'Moves', 'Moves', 'Moves', 'Moves']
# whole short forms for the narrow tabs (the Japanese labels were cut off there)
SHORT = {'Story': ['Sto'], 'Profile': ['Prof', 'Pro'], 'Settings': ['Set'], 'Visual': ['Vis'], 'Moves': ['Move', '']}
SLOTS = [(17, 57), (59, 123), (127, 175), (176, 207), (208, 231), (232, 255), (256, 279), (280, 303)]
TAB_Y0, TAB_Y1 = 17, 30


def _badge_cols(c, x0, x1, colors, face=2):
    """Columns of the badge at the right end of a tab label (circled digit or
    野). The badge part of a tab has its own face colour (6 on inactive tabs,
    12 on the active one) where the label part has `face` (2, or 5 on the
    active tab); each column is
    classed by the face colour around its glyph pixels, and the badge is the
    run of badge-coloured columns that reaches the right end."""
    faces = []
    for x in range(x0, x1):
        n_b = sum(c.get(x, y) in colors for y in range(TAB_Y0, TAB_Y1))
        n_l = sum(c.get(x, y) == face for y in range(TAB_Y0, TAB_Y1))
        faces.append('b' if n_b > n_l else ('l' if n_l > n_b else None))
    for i in range(1, len(faces)):
        if faces[i] is None:
            faces[i] = faces[i - 1]
    last = max((i for i, f in enumerate(faces) if f == 'b'), default=None)
    if last is None:
        return None
    first = last
    while first > 1 and faces[first - 1] == 'b':
        first -= 1
    return (x0 + first, x0 + last + 1)


def tabstrip(c, active):
    """Inactive tabs: green lettering outlined in dark green on the teal
    face (colour 2); the active tab: white on lighter teal with a shadow, as drawn."""
    for slot, (x0, x1) in enumerate(SLOTS):
        tab = (active - 1 + slot) % 8
        label = TABS[tab]
        if slot == 0:
            bg, fg, sh, ol, inner = 2, 10, None, 1, (x0 + 2, x1 - 1)
        elif slot == 1:
            bg, fg, sh, ol, inner = 5, 14, 2, None, (x0 + 3, x1 - 3)
        else:
            bg, fg, sh, ol, inner = 2, 10, None, 1, (x0 + (slot == 2), x1 - 7)
        badge = None
        if tab >= 4 and slot >= 1:
            badge = _badge_cols(c, inner[0], inner[1], {12} if slot == 1 else {6},
                                5 if slot == 1 else 2)
        tx1 = badge[0] - 1 if badge else inner[1]
        if badge and tab == 7:
            # the 野 (Yarou) badge becomes a Y in the same style
            bx0, bx1 = badge
            if slot == 1:
                c.fill(bx0 + 1, TAB_Y0, bx1 - 1, TAB_Y1, 12)
                c.text_in((bx0, TAB_Y0, bx1, TAB_Y1), 'Y', 11, outline=2)
            else:
                c.replace(bx0, TAB_Y0, bx1 - 1, TAB_Y1, {1, 10}, 6)
                c.text_in((bx0, TAB_Y0, bx1, TAB_Y1), 'Y', 10, outline=1)
        if tx1 - inner[0] < 3:
            continue
        if slot > 1 and not badge:                      # keep the rounded corners
            c.fill(inner[0], TAB_Y0, tx1 - 1, TAB_Y1, bg)
            c.fill(tx1 - 1, TAB_Y0 + 1, tx1, TAB_Y1 - 1, bg)
        else:
            c.fill(inner[0], TAB_Y0, tx1, TAB_Y1, bg)
        room = tx1 - inner[0] - (2 if ol is not None else 0)
        if slot > 1:
            label = next(t for t in [label] + SHORT[label] if not t or gfx.text_width(t, 'p') <= room)
            if not label:
                continue
        w = gfx.text_width(label, 'p')
        pad = 1 if ol is not None else 0
        if slot == 0:
            x = inner[0] + pad if w <= room else tx1 - pad - w       # left part shows
        elif slot == 1 or w <= room:
            x = inner[0] + pad + (room - w) // 2
        else:
            x = tx1 - pad - w                                         # right part shows
        c.text(x, TAB_Y0 + 1, label, fg, sh, outline=ol,
               clip=(inner[0], TAB_Y0, tx1, TAB_Y1))


@edit(4, 0)
def f004_00(c):
    # キャラクター / セレクト
    # (two boxes, clear of the frame's diagonal line on the right)
    c.fill(160, 13, 232, 29, 4)
    c.fill(160, 29, 212, 43, 4)
    c.text(163, 15, 'Character', LABEL, SH)
    c.text(163, 30, 'Select', LABEL, SH)
    plate(c, 168, 64, 200, 80, 'Name')
    plate(c, 168, 104, 236, 120, 'Introduction')
    guide(c)
    # △:削除  スタート:リセット
    c.fill(82, 151, 159, 165, 6)
    c.text(81, 152, ':Delete', WHITE)
    c.fill(110, 154, 131, 163, 2)
    c.text(111, 156, 'START', WHITE, which='s')
    c.text(132, 152, ':Reset', WHITE)


@edit(4, 4)
def f004_04(c):
    # メモリーカード title
    c.replace(24, 13, 112, 31, {12, 1}, 4)
    c.text(26, 16, 'Memory Card', 1, outline=12)
    # MENU: ロード / セーブ / 戻る
    for y0, word in ((72, 'Load'), (96, 'Save'), (120, 'Back')):
        c.replace(136, y0, 188, y0 + 17, {12, 1}, 5)
        c.text_in((130, y0 + 1, 192, y0 + 15), word, LABEL, SH)
    guide(c)


def vplate(c, x0, y0, x1, y1, word, bg=5, fg=LABEL, sh=SH):
    """Vertical label plate: the word rotated to read bottom to top."""
    c.fill(x0 + 1, y0 + 1, x1 - 1, y1 - 1, bg)
    c.vtext_in((x0 + 1, y0 + 1, x1 - 1, y1 - 1), word, fg, sh)


@edit(4, 6)
def f004_06(c):
    guide(c)
    tabstrip(c, 1)
    plate(c, 128, 40, 168, 56, 'Name')
    c.fill(58, 48, 64, 64, 4)
    plate(c, 58, 48, 126, 64, 'Introduction')
    vplate(c, 24, 88, 40, 136, 'Lines')


def sp_badge(c, cx, cy):
    """The round 特 ("special") badge: white glyph on the dark centre."""
    c.replace(cx - 9, cy - 8, cx + 10, cy + 8, {14}, 2)
    c.text_in((cx - 8, cy - 7, cx + 9, cy + 7), 'SP', WHITE, which='p')


@edit(4, 7)
def f004_07(c):
    guide(c)
    tabstrip(c, 2)
    vplate(c, 22, 40, 39, 119, 'Special Actions', sh=2)      # not for the last row
    for k, word in enumerate(['Dodge', 'Parry', 'Forward Roll', 'Low Jump', 'Dive', 'Battle Type']):
        y0 = 40 + 16 * k
        c.fill(40, y0 + 1, 103, y0 + 15, 5)
        c.text_in((41, y0 + 1, 103, y0 + 15), word, LABEL)
    for cy in (60, 92, 124):
        sp_badge(c, 279, cy)


def relabel(c, box, word, fg=LABEL, sh=SH, ink=(12, 1, 15), outline=None, which='p', bg=None):
    """Erase the label pixels inside box (colours in ink) with the box's own
    background and centre an English word there."""
    x0, y0, x1, y1 = box
    if bg is None:
        cnt = {}
        for y in range(y0, y1):
            for x in range(x0, x1):
                v = c.get(x, y)
                if v not in ink:
                    cnt[v] = cnt.get(v, 0) + 1
        bg = max(cnt, key=cnt.get)
    c.replace(x0, y0, x1, y1, set(ink), bg)
    c.text_in(box, word, fg, sh, which=which, outline=outline)


@edit(4, 8)
def f004_08(c):
    guide(c)
    tabstrip(c, 3)
    relabel(c, (263, 40, 297, 54), 'Mask', LABEL, None, outline=15)
    relabel(c, (265, 90, 295, 104), 'Create', LABEL, None)


# The four move pages hold more commands than the original (asm_moves.py), so
# their value panels are redrawn in the same style: raised teal label plates
# (light top/left edge 6, face 5, dark edge 2) and sunken dark-green fields
# (dark top 1, face 3, light bottom/right edge 6) between dark lines.
def move_desc(c):
    """技説明・属性効果 tab above the help box, moved down with the box's top."""
    c.replace(18, 142, 113, 156, {12, 1}, 4)
    top = [[c.get(x, y) for x in range(c.w)] for y in range(139, 160)]
    plain = [c.get(x, 137) for x in range(c.w)]
    for y in range(139, 139 + DESC_DY):
        for x in range(c.w):
            c.set(x, y, plain[x])
    for k, row in enumerate(top):
        for x, v in enumerate(row):
            c.set(x, 139 + DESC_DY + k, v)
    c.text_in((20, 142 + DESC_DY, 110, 156 + DESC_DY), 'Description / Effects', LABEL, SH)


def raised(c, x, y, w, h):
    """Label plate, w x h with its dark right and bottom edge."""
    c.fill(x, y, x + w, y + h, 2)
    c.fill(x, y, x + w - 1, y + h - 1, 6)
    c.fill(x + 1, y + 1, x + w - 1, y + h - 1, 5)


def sunken(c, x, y, w, h):
    """Value field."""
    c.fill(x, y, x + w, y + h, 6)
    c.fill(x, y, x + w - 1, y + h - 1, 3)
    c.fill(x, y, x + w, y + 1, 1)


def clear_panel(c, x0, x1):
    """Remove the original value panel, leaving the frame's inner face."""
    move_desc(c)
    c.fill(20, 38, 301, 139 + DESC_DY, 4)
    c.fill(x0 - 1, TOP - 1, x1 + 1, TOP + 104, 2)


def dpad(c, x, y, lit=None):
    """A 13x13 direction pad; lit = (dx, dy) of the pressed direction."""
    for j in range(13):
        for i in range(13):
            if 4 <= i <= 8 or 4 <= j <= 8:
                edge = (i in (0, 12) or j in (0, 12) or
                        ((i in (4, 8)) and not 4 <= j <= 8) or ((j in (4, 8)) and not 4 <= i <= 8))
                c.set(x + i, y + j, 15 if edge else 2)
    if lit is None:
        c.fill(x + 5, y + 5, x + 8, y + 8, 4)
        return
    dx, dy = lit
    if dx and dy:       # a corner arrow between two arms
        for i in range(4):
            for j in range(4 - i):
                c.set(x + 6 + dx * (6 - i), y + 6 + dy * (6 - j), 11)
        for i in range(5):
            c.set(x + 6 + dx * (2 + i), y + 6 + dy * (6 - i), 15)
    else:
        for k in range(4):
            for m in range(-k, k + 1):
                if k == 3 and abs(m) == 3:
                    continue
                px, py = (6 - k) * dx + m * dy, (6 - k) * dy + m * dx
                c.set(x + 6 + px, y + 6 + py, 11)


def disc_badge(c, x, y, word):
    """A 12-px high button badge (round for a digit, longer for SP)."""
    w = 11 if len(word) == 1 else 15
    for j in range(11):
        for i in range(w):
            k = min(i, w - 1 - i)
            if j in (0, 10) and k < 3 or j in (1, 9) and k < 2 or j in (2, 8) and k < 1:
                continue
            rim = (j in (0, 10) or k == 0 or j in (1, 9) and k < 3 or j in (2, 8) and k < 2)
            c.set(x + i, y + j, 15 if rim else 2)
    c.text(x + (w - gfx.text_width(word) + 1) // 2, y, word, WHITE)
    return w


def small_arrow(c, x, y, d):
    """9x9 yellow direction arrow with a dark outline."""
    pts = {(4, 1), (3, 2), (4, 2), (5, 2), (2, 3), (3, 3), (4, 3), (5, 3), (6, 3)}
    pts |= {(i, j) for i in (3, 4, 5) for j in (4, 5, 6)}
    rot = {'up': lambda i, j: (i, j), 'down': lambda i, j: (i, 8 - j),
           'left': lambda i, j: (j, i), 'right': lambda i, j: (8 - j, i)}[d]
    pts = {rot(i, j) for i, j in pts}
    for i, j in pts:
        for a in (-1, 0, 1):
            for b in (-1, 0, 1):
                if (i + a, j + b) not in pts:
                    c.set(x + i + a, y + j + b, 15)
    for i, j in pts:
        c.set(x + i, y + j, 11)


NONE, RIGHT, LEFT, DOWN, DR, DL = None, (1, 0), (-1, 0), (0, 1), (1, 1), (-1, 1)


def moves_page(c, active):
    tabstrip(c, active)
    clear_panel(c, 25, FIELD_R[0] + FIELD_R[1])
    dirs = [NONE, RIGHT, LEFT, DOWN, DR, DL, NONE, RIGHT, LEFT, DOWN]
    for i, d in enumerate(dirs):
        x, y, w, h = cell_box('M', i)
        raised(c, x - 15, y, 15, h + 1)
        dpad(c, x - 15 + 1, y + 2, d)
        sunken(c, x, y, w, h)
    for x, y, w, n, word in ((25, TOP, 31, 3, 'Stand'), (25, TOP + 3 * ROW_M, 31, 3, 'Crouch'),
                             (FIELD_R[0] - 31, TOP, 16, 4, 'Air')):
        h = n * ROW_M
        raised(c, x, y, w, h)
        c.text_in((x + 1, y + 1, x + w - 1, y + h - 1), word, WHITE, 2)
    # below the four air rows and between the halves: plain frame
    x0, x1 = FIELD_L[0] + FIELD_L[1], FIELD_R[0] + FIELD_R[1]
    c.fill(x0 + 1, TOP - 1, FIELD_R[0] - 32, TOP + 104, 4)
    c.fill(x0 + 1, TOP + 4 * ROW_M, x1 + 1, TOP + 104, 4)
    c.fill(24, TOP + 6 * ROW_M, x0 + 1, TOP + 104, 4)


@edit(4, 9)
def f004_09(c):
    moves_page(c, 4)


@edit(4, 10)
def f004_10(c):
    moves_page(c, 5)


@edit(4, 11)
def f004_11(c):
    moves_page(c, 6)


@edit(4, 12)
def f004_12(c):
    tabstrip(c, 7)
    clear_panel(c, 25, FIELD_Y[0] + FIELD_Y[1])
    keys = [('1',), ('2',), ('3',), ('down', 'left', 'SP'), ('down', 'down', 'SP'), ('SP',), ('1',), ('2',)]
    for i, seq in enumerate(keys):
        x, y, w, h = cell_box('Y', i)
        raised(c, x - 38, y, 38, h + 1)
        wide = sum({'down': 9, 'left': 9, 'SP': 15}.get(k, 11) for k in seq) + len(seq) - 1
        px = x - 38 + (37 - wide + 1) // 2
        for k in seq:
            if k in ('down', 'left'):
                small_arrow(c, px, y + 2, k)
                px += 10
            else:
                px += disc_badge(c, px, y + 1, k) + 1
        sunken(c, x, y, w, h)
    for y, n, word in ((TOP, 5, 'Yarou'), (TOP + 5 * ROW_Y, 3, 'Super')):
        raised(c, 25, y, 31, n * ROW_Y)
        c.text_in((26, y + 1, 55, y + n * ROW_Y - 1), word, WHITE, 2)


@edit(4, 13)
def f004_13(c):
    guide(c)
    tabstrip(c, 0)


@edit(4, 15)
def f004_15(c):
    """Text entry (asm_entry.py): the key panel gets a fifth row, so its lower
    edge continues to the left at the height it already has on the right; the
    button legend that was there moves to the free line of the help box."""
    icons = [[[c.get(x0 + x, 155 + y) for x in range(14)] for y in range(16)] for x0 in (72, 128)]
    rows = {y: [c.get(x, y) for x in range(38)] for y in (146, 153, 154, 155, 156)}
    for y in range(153, 171):
        src = {167: 153, 168: 154, 169: 155, 170: 156}.get(y, 146)
        for x in range(262):
            c.set(x, y, rows[src][min(x, 37)])
    c.fill(24, 171, 262, 172, 4)
    y0 = 193

    def label(x, word):
        return x + c.text(x, y0, word, LABEL, 1)

    def shoulder(x, k):
        for y in range(16):
            for i in range(11 + k):
                v = icons[k][y][i]
                if v in (12, 15):
                    c.set(x + i, y0 - 2 + y, 1 if v == 15 else v)
        return x + 16

    def button(x, square):
        tri = original_canvas(4, 0)
        for j in range(12):
            for i in range(13):
                v = tri.get(70 + i, 152 + j)
                if v in (2, 10):
                    c.set(x + i, y0 + 1 + j, 2)
                if v == 10 and not square:
                    c.set(x + i, y0 + 1 + j, 10)
        if square:
            for i in range(7):
                for j in range(7):
                    if i in (0, 6) or j in (0, 6):
                        c.set(x + 3 + i, y0 + 3 + j, 8)
        return x + 15
    x = label(shoulder(32, 0), 'Move Cursor') + 11
    x = label(shoulder(x, 1), 'Symbols') + 11
    x = label(button(x, False), 'Space') + 11
    label(button(x, True), 'Erase')


@edit(4, 16)
def f004_16(c):
    # オプション title; the menu gets one more row (Turbo), so the light bar of
    # the last one ends 4 px early to stay apart from Exit Options
    c.fill(66, 30, 80, 31, 4)           # stray dash of the original
    c.replace(22, 14, 92, 31, {12, 1}, 4)
    c.text(26, 17, 'Options', 1, outline=12)
    items = ['Sound', 'BGM Volume', 'SE Volume', 'Vibration', 'Time Limit', 'Rounds to Win', 'Turbo',
             'Controller', 'Default Settings', 'Exit Options']
    for k in range(6, 10):
        y = 48 + 16 * k
        c.replace(50, y, 200, y + 16, {12, 1}, c.common(50, y, 200, y + 16))
    for y in range(176, 194):
        for x in range(320):
            c.set(x, y, c.get(x, 48 if y < 190 else 208))
    for k, word in enumerate(items):
        y = 48 + 16 * k
        if k < 6:
            c.replace(50, y, 200, y + 16, {12, 1}, c.common(50, y, 200, y + 16))
        c.text_in((57, y, 200, y + 16), word, LABEL, SH, align='l')


def widen_labels(c, y0, y1, x=55, n=4):
    """Move the right edge of the left-hand label plates n px into the empty
    gap before the value fields, where that gap is plain frame."""
    for y in range(y0, y1):
        if c.get(x, y) == 2 and all(c.get(x + k, y) == 4 for k in range(1, n + 2)):
            for k in range(n):
                c.set(x + k, y, c.get(x - 1, y))
            c.set(x + n, y, 2)


@edit(4, 17)
def f004_17(c):
    """Story editor, demo entry."""
    guide(c)
    tabstrip(c, 0)
    widen_labels(c, 52, 140, n=6)
    for box, word in (((25, 57, 61, 71), 'Far BG'), ((25, 73, 61, 87), 'Near BG'),
                      ((25, 89, 61, 103), 'Color'), ((65, 89, 95, 103), 'Adjust'),
                      ((25, 105, 61, 119), 'Fighters'), ((25, 121, 61, 135), 'Message'),
                      ((129, 105, 159, 119), 'Type')):
        relabel(c, box, word)


@edit(4, 18)
def f004_18(c):
    """Story editor, match entry."""
    guide(c)
    tabstrip(c, 0)
    for box, word in (((137, 40, 168, 55), 'Foe'), ((25, 89, 55, 103), 'Color'),
                      ((57, 89, 87, 103), 'Adjust'), ((129, 89, 159, 103), 'Mob'),
                      ((73, 121, 159, 135), 'Recovery after KO'),
                      ((89, 57, 159, 71), 'Far BG Motion'), ((89, 73, 159, 87), 'Infinite Scroll')):
        relabel(c, box, word)
    # no room to widen these two: a narrower space instead
    for y0, word, x in ((57, 'Far', 28), (73, 'Near', 26)):
        c.replace(25, y0, 55, y0 + 14, {12, 1, 15}, 5)
        w = c.text(x, y0 + 1, word, LABEL, SH)
        c.text(x + w + 2 + (word == 'Far'), y0 + 1, 'BG', LABEL, SH)
    for box, word in (((25, 105, 55, 119), 'CPU'), ((129, 105, 159, 119), 'BGM')):
        relabel(c, box, word)


@edit(4, 19)
def f004_19(c):
    """Colour panel (own palette: 5 white, 7 grey panel, 8 dark grey, 9 clear)."""
    for y0, bg, sh in ((2, 7, 8), (103, 9, None)):
        c.replace(12, y0, 75, y0 + 13, {5, 7, 8} - {bg}, bg)
        for (x0, x1), word in (((14, 42), 'Far'), ((46, 74), 'Near')):
            c.text_in((x0, y0, x1, y0 + 13), word, 5, sh)
    for y0, word in ((148, 'Revert'), (164, 'Cancel'), (180, 'OK')):
        c.replace(78, y0, 124, y0 + 14, {5}, 9)
        c.text_in((78, y0, 124, y0 + 13), word, 5)


# --------------------------------------------------------------------------
def files_needed():
    return sorted({f for f, _ in EDITS})


ARCHIVES = {4}


def load(gd, table, f):
    sec, size = table[f]
    raw = gd[sec * 2048:sec * 2048 + size]
    if f in ARCHIVES:
        n, blocks = gfx.archive_split(raw)
        return ('archive', n, [bytearray(gamedat.decompress(b)) if len(b) > 16 else None for b in blocks], blocks)
    return ('plain', bytearray(gamedat.decompress(raw)))


def canvases(obj):
    """[(image index, data, offset)] for a loaded file."""
    out = []
    if obj[0] == 'archive':
        for k, d in enumerate(obj[2]):
            if d is not None and tim.find_tims(d):
                out.append((k, d, 0))
    else:
        for k, o in enumerate(tim.find_tims(obj[1])):
            out.append((k, obj[1], o))
    return out


SRC = {}          # the GAME.DAT being edited, for edits that read other images


def original_canvas(f, k):
    obj = load(SRC['gd'], SRC['table'], f)
    for kk, d, o in canvases(obj):
        if kk == k:
            return gfx.Canvas(d, o)
    raise KeyError((f, k))


def cached(comp, data):
    """comp(data), remembered on disk when KAKUGE_CACHE names a folder. The key
    covers the data and the compressor's source, so a hit is always the same
    bytes the compressor would produce."""
    folder = os.environ.get('KAKUGE_CACHE')
    if not folder:
        return comp(data)
    import hashlib
    src = open(gamedat.__file__, 'rb').read()
    key = hashlib.sha1(comp.__name__.encode() + hashlib.sha1(src).digest() + data).hexdigest()
    path = os.path.join(folder, key)
    if os.path.exists(path):
        return open(path, 'rb').read()
    out = comp(data)
    os.makedirs(folder, exist_ok=True)
    with open(path + '.tmp', 'wb') as f:
        f.write(out)
    os.replace(path + '.tmp', path)
    return out


def run(gd, table, previews=None):
    """Apply every edit. Returns {file: new stored bytes}."""
    result = {}
    SRC.update(gd=gd, table=table)
    for f in files_needed():
        obj = load(gd, table, f)
        changed = set()
        for k, d, o in canvases(obj):
            fn = EDITS.get((f, k))
            if not fn:
                continue
            c = gfx.Canvas(d, o)
            before = c.image() if previews else None
            fn(c)
            c.save()
            changed.add(k)
            if previews:
                from PIL import Image
                after = c.image()
                im = Image.new('RGB', (c.w * 2 + 8, c.h), (0, 0, 0))
                im.paste(before, (0, 0))
                im.paste(after, (c.w + 8, 0))
                im.save(os.path.join(previews, '%03d_%02d.png' % (f, k)))
        # greedy compression, or the slower best parse when the greedy result
        # would need more sectors than the original file had
        sectors = (table[f][1] + 2047) // 2048
        for comp in (gamedat.compress, gamedat.compress_best):
            if obj[0] == 'archive':
                blocks = list(obj[3])
                for k in changed:
                    blocks[k] = cached(comp, bytes(obj[2][k]))
                result[f] = gfx.archive_join(obj[1], blocks)
            else:
                result[f] = cached(comp, bytes(obj[1]))
            if (len(result[f]) + 2047) // 2048 <= sectors:
                break
    return result


def apply(D, exe, problems):
    """Called by build.py: rewrite GAME.DAT and the file table in the EXE."""
    body = exe.d[0x800:]
    table = gamedat.read_table(bytes(body))
    gd = D.read_file('GAME.DAT')
    new = run(gd, table)
    try:
        data, new_table = gamedat.rebuild(gd, table, new)
    except ValueError as e:
        problems.append(str(e))
        return
    gamedat.write_table(body, new_table)
    exe.d[0x800:] = body
    D.replace_file('GAME.DAT', data)



def erase_outlined(c, box, ink, outline, bg):
    """Remove outlined lettering: ink pixels and the outline pixels touching
    them become bg (art drawn in the outline colour elsewhere is kept)."""
    x0, y0, x1, y1 = box
    inks = {(x, y) for y in range(y0, y1) for x in range(x0, x1) if c.get(x, y) == ink}
    ring = {(x + dx, y + dy) for (x, y) in inks for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    for (x, y) in ring:
        if (x, y) in inks or (x0 <= x < x1 and y0 <= y < y1 and c.get(x, y) == outline):
            c.set(x, y, bg)


def graphic_editor(c):
    # グラフィック / エディター over the pen icon
    erase_outlined(c, (22, 16, 92, 47), 12, 2, 5)
    # the pen's upper end was hidden by the letters: go on with its pattern
    # (half a pixel to the right per line) up to the rounded cap
    for y in range(19, 31):
        odd = y % 2
        s, row = ((31 - y) // 2, '425666644244') if odd else ((32 - y) // 2, '25666654414')
        row = {19: '425664424', 20: '2566665414'}.get(y, row)
        for i, v in enumerate(row):
            c.set(29 + s + i, y, int(v))
    c.text(50, 18, 'Graphic', 12, outline=2)
    c.text(55, 33, 'Editor', 12, outline=2)
    # ノーマル / ダメージ side tabs (green, dark ink)
    for y0, y1, word in ((56, 86, 'NORMAL'), (105, 135, 'DAMAGE')):
        c.replace(25, y0, 34, y1, {1}, 10)
        c.vtext_in((25, y0, 34, y1), word, 1, which='s')
    # right-hand menu (dark ink on the panel). The game draws the button icons
    # over x < 247, so the words are centred in 247-302 (condensed if needed)
    for y0, y1, word in ((32, 45, 'Palette'), (55, 68, 'Grid'), (76, 98, 'Put Dot'),
                         (105, 118, 'Eyedropper'), (128, 140, 'Menu')):
        c.replace(242, y0, 302, y1, {1}, 4)
        which = 'p' if gfx.text_width(word, 'p') <= 302 - 247 else 'c'
        c.text_in((247, y0, 302, y1), word, 1, which=which)


@edit(4, 20)
def f004_20(c):
    guide(c)
    graphic_editor(c)


@edit(4, 21)
def f004_21(c):
    graphic_editor(c)
    # 背景色 (background colour) tab
    c.fill(264, 160, 300, 171, 2)
    c.text_in((264, 159, 300, 171), 'BG Color', 12)


@edit(4, 23)
def f004_23(c):
    """Controller setup window over the (darkened) options screen."""
    # the backdrop's オプション title shows left of the window
    c.replace(24, 15, 48, 34, {6}, 1)
    c.text(26, 17, 'Options', 1, outline=6, clip=(24, 15, 48, 34))
    # and its rows end as on the options screen (f004_16)
    for y in range(176, 194):
        for x in [*range(24, 48), *range(272, 297)]:
            c.set(x, y, c.get(x, 48 if y < 190 else 208))
    # コントローラ
    erase_outlined(c, (56, 13, 142, 31), 1, 12, 4)
    c.text(61, 16, 'Controller', 1, outline=12)
    # 攻撃1-3, 特殊行動: white with dark outline on chevron plates
    for k, word in enumerate(['Attack 1', 'Attack 2', 'Attack 3', 'Special Actions']):
        y0 = 64 + 32 * k
        for y in range(y0 - 1, y0 + 16):
            for x in range(124, 194):
                if c.get(x, y) in (1, 14):
                    c.set(x, y, 6 if y0 + 2 <= y <= y0 + 13 else 4)
        c.text_in((130, y0 + 1, 189, y0 + 14), word, WHITE, outline=1)


# --------------------------------------------------------------------------
# File 003 image 11: move-attribute icons (32x24) and command symbols.
# Palette: 0 dark red, 1 pink, 2 lavender, 3 purple, 4 light blue, 5 teal,
# 6 grey, 7 light grey, 8 dark teal, 9 green, 10 yellow, 11 orange,
# 12 black, 13/14 white, 15 transparent. Lettering: 1px strokes on a black
# block, white on top shading into the icon's colour.
def icon(c, n, letters, parts, clear=None, art=None, which=None):
    """Icon n (8 per row): clear the lettering (colours `letters`) in the
    `clear` boxes, then draw each (text, box, gradient[, font]) part."""
    ox, oy = 32 * (n % 8), 24 * (n // 8)
    for b in clear or [p[1] for p in parts]:
        c.clear_letters((ox + b[0], oy + b[1], ox + b[2], oy + b[3]), letters, art)
    for part in parts:
        text, b, grad = part[:3]
        if which is None:
            which = 'p' if all(gfx.badge_width(q[0], 'p') <= q[1][2] - q[1][0] - 2
                               for q in parts) else 'c'
        c.badge((ox + b[0], oy + b[1], ox + b[2], oy + b[3]), [text], grad, which=which)


W, G, B, L, Y = 14, 9, 4, 2, 10        # white, green, light blue, lavender, yellow
WG, WB, WL = [W] * 4 + [G] * 5, [W] * 5 + [B] * 4, [W] * 5 + [L] * 4


TAG7 = {'S': ['.##.', '#..#', '#...', '.##.', '...#', '#..#', '.##.'],
        'T': ['###', '.#.', '.#.', '.#.', '.#.', '.#.', '.#.'],
        'K': ['#..#', '#..#', '#.#.', '##..', '#.#.', '#..#', '#..#'],
        'C': ['.##.', '#..#', '#...', '#...', '#...', '#..#', '.##.'],
        'H': ['#..#', '#..#', '#..#', '####', '#..#', '#..#', '#..#'],
        'G': ['.##.', '#..#', '#...', '#.##', '#..#', '#..#', '.##.']}


def tag16(c, x0, y0, word, fg=3, bg=14):
    """Command tags ﾚﾊﾞ/ﾀﾒ (16x16): purple letters in a white, black-edged
    shape that follows them, as the original lettering."""
    c.fill(x0, y0, x0 + 16, y0 + 16, 15)
    w = sum(len(TAG7[ch][0]) + 1 for ch in word) - 1
    x, mask = x0 + (16 - w) // 2, set()
    for ch in word:
        mask |= {(x + i, y0 + 4 + r) for r, row in enumerate(TAG7[ch]) for i, v in enumerate(row) if v == '#'}
        x += len(TAG7[ch][0]) + 1
    around = [(a, b) for a in (-1, 0, 1) for b in (-1, 0, 1)]
    white = {(a + i, b + j) for a, b in mask for i, j in around}
    edge = {(a + i, b + j) for a, b in white for i, j in around}
    for q, col in ((edge, 12), (white, bg), (mask, fg)):
        for a, b in q:
            if x0 <= a < x0 + 16:
                c.set(a, b, col)


# 7-row capitals for the stacked "NONE" (the 9-row font is too tall to stack four)
CAPS7 = {
    'N': ['#...#', '##..#', '##..#', '#.#.#', '#..##', '#..##', '#...#'],
    'O': ['.###.', '#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
    'E': ['#####', '#....', '#....', '####.', '#....', '#....', '#####'],
}


def small_symbols(c):
    # ﾚﾊﾞ (stick) and ﾀﾒ (charge) command tags
    tag16(c, 208, 48, 'STK')
    tag16(c, 224, 48, 'CHG')
    # 特 button -> SP: an empty grey button made from button 1
    for y in range(96, 111):
        for x in range(16):
            v = c.get(x, y)
            if 4 <= x <= 11 and 98 <= y <= 108 and v in (12, 13, 14):
                v = 6
            c.set(48 + x, y, v)
    c.text_in((50, 98, 62, 109), 'SP', WHITE, which='c', outline=12)
    # 未使用 (unused): light blue, stacked. The game shows rows 112-143 only, so
    # four letters (NONE, as なし elsewhere) in 7-row capitals, doubled across
    c.fill(136, 112, 154, 148, 15)
    for k, ch in enumerate('NONE'):
        rows = CAPS7[ch]
        for r, row in enumerate(rows):
            for i, px in enumerate(row):
                if px == '#':
                    c.set(140 + 2 * i, 113 + 8 * k + r, 4)
                    c.set(141 + 2 * i, 113 + 8 * k + r, 4)
    # あり なし 攻撃 防御: white with a dark teal outline
    c.fill(0, 152, 128, 167, 15)
    for k, word in enumerate(['YES', 'NONE', 'ATTACK', 'DEFENSE']):
        c.text_in((32 * k, 153, 32 * k + 32, 166), word, 13, outline=8,
                  which='p' if k < 2 else 'c')


@edit(3, 11)
def f003_11(c):
    T = {13, 14}
    icon(c, 0, T | {G}, [('MULTI', (0, 0, 31, 12), WG), ('HIT', (12, 12, 32, 23), WG)],
         clear=[(0, 0, 32, 13), (0, 13, 13, 16), (12, 11, 32, 22)])
    pixels(c, 15, 2, ['cccccc'] * 8)               # no hole beside the L
    c.badge((0, 0, 31, 12), ['MULTI'], WG)
    icon(c, 1, T | {B}, [('DOWN', (1, 4, 28, 16), WB)], clear=[(0, 4, 29, 19)])
    pixels(c, 32 + 25, 10, ['c....', 'c....', 'c....', 'c....', 'c....', 'c.ccc'])
    pixels(c, 32 + 14, 16, ['cccccccccccccc'])      # upper edge of the swoosh
    icon(c, 2, T | {B}, [('LAUNCH', (1, 4, 31, 16), WB)], clear=[(0, 4, 32, 19)])
    icon(c, 3, T | {B}, [('BLOW', (0, 1, 20, 12), WB), ('AWAY', (5, 10, 31, 21), WB)],
         clear=[(0, 1, 20, 12), (4, 10, 31, 21)])
    icon(c, 14, T | {L}, [('AIR', (0, 0, 30, 10), WL), ('ONLY', (8, 9, 31, 21), WL)],
         clear=[(0, 1, 30, 10), (8, 9, 31, 21)])
    icon(c, 4, {13, 14}, [('FIRE', (2, 5, 25, 18), [W])], clear=[(4, 2, 22, 21)])
    icon(c, 5, {13, 14, 9, 10}, [('BOLT', (1, 2, 28, 16), [W] * 3 + [Y] * 3 + [G] * 3)],
         clear=[(4, 2, 22, 13), (6, 13, 15, 16)])
    for n, word in ((6, 'ALL'), (7, 'CROUCH'), (8, 'AIR'), (9, 'STAND')):
        no_guard(c, n, word)
    # 投げ: 投 over the orange burst, げ on the black band between the two
    # grey ends (the band keeps its yellow and orange streaks)
    c.replace(32 * 2 + 11, 24 + 11, 32 * 2 + 24, 24 + 22, {13, 14, 9, 11}, 12)
    icon(c, 10, {13, 14, 9}, [('THROW', (6, 1, 30, 14), WG)], clear=[(9, 1, 27, 11)])
    # what the letters hid between the hands: a flash as in the MULTI HIT icon
    pixels(c, 64 + 11, 24 + 13, ['ccccccccccccc', 'cccccccbccccc', 'cbbcccbbccbbc', 'ccbbbbabbbbcc', 'cccbbaaabbccc',
                                 'ccbbaaeaabbcc', 'cbbbbaaabbbbc', 'ccccbbabbcccc', 'cccccccbccccc', 'ccccccccccccc'])
    for n, word in ((11, 'BAR'), (12, 'BARS'), (13, 'BARS')):
        yarou_bars(c, n, word)
    small_symbols(c)
    icon(c, 15, {13, 14, 4}, [('RECOVER', (2, 5, 32, 18), [B, B, W, W, W, W, W, B, B])],
         clear=[(3, 5, 32, 18)])
    # the heart behind the word, closed again above and below
    pixels(c, 225, 28, ['c11111111111cc11111111111c....', ' 1111111111111111111111111c...'])
    pixels(c, 227, 41, ['...c11111111111111c..........', '....cc1111111111cc...........', '......ccc1111ccc.............'])


def pixels(c, x, y, rows):
    """Hex digits as colours, '.' transparent, blank = keep."""
    for j, row in enumerate(rows):
        for i, v in enumerate(row):
            if v != ' ':
                c.set(x + i, y + j, 15 if v == '.' else int(v, 16))


def no_guard(c, n, word):
    """防不可 badges: a black block with white NO on a red plate's left end,
    white GUARD on the plate, and the stance below in yellow."""
    ox, oy = 32 * (n % 8), 24 * (n // 8)
    c.fill(ox, oy, ox + 32, oy + 14, 15)
    c.clear_letters((ox, oy + 12, ox + 32, oy + 24), {10}, art=set())
    # red plate (black edge) behind, black block over its left end
    c.fill(ox + 3, oy, ox + 32, oy + 14, 12)
    c.fill(ox + 4, oy + 1, ox + 31, oy + 13, 0)
    c.fill(ox, oy + 2, ox + 11, oy + 13, 12)
    c.badge((ox, oy + 1, ox + 11, oy + 14), ['NO'], [W], which='c')
    for (x, y) in c.badge((ox + 11, oy + 1, ox + 32, oy + 14), ['GUARD'], [W], which='c', slab=False):
        pass
    c.badge((ox, oy + 12, ox + 32, oy + 24), [word], [Y])


def yarou_bars(c, n, word):
    """野郎 N本 badges: YAROU in yellow on the grey plate; the big white digit
    is kept (moved left as needed) and 本 becomes BAR(S) beside it."""
    ox, oy = 32 * (n % 8), 24 * (n // 8)
    orig = {(x, y): c.get(ox + x, oy + y) for y in range(24) for x in range(32)}
    # the digit: white pixels connected to its stem
    seed = next((x, y) for y in range(17, 22) for x in range(9, 16) if orig[(x, y)] in (13, 14))
    digit, todo = set(), [seed]
    while todo:
        q = todo.pop()
        if q in digit or orig.get(q) not in (13, 14) or q[0] > 18:
            continue
        digit.add(q)
        todo += [(q[0] + dx, q[1] + dy) for dx in (-1, 0, 1) for dy in (-1, 0, 1)]
    dx0, dx1 = min(x for x, _ in digit), max(x for x, _ in digit)
    bw = gfx.badge_width(word, 'c') + 2
    shift = min(0, 32 - bw - (dx1 + 1)) if True else 0
    # plate
    c.fill(ox, oy, ox + 32, oy + 17, 12)
    c.fill(ox + 1, oy + 1, ox + 31, oy + 16, 6)
    c.badge((ox, oy + 1, ox + 32, oy + 12), ['YAROU'], [Y], slab=False)
    # bottom band: the flame and yellow bar as they were, black behind the text
    for y in range(16, 23):
        for x in range(32):
            v = orig[(x, y)]
            if v in (13, 14):
                # the digit is redrawn below; the flame's white tip turns
                # yellow so it does not read as a dash beside a moved digit
                v = 12 if x >= dx0 - 1 + shift else (10 if shift else v)
            c.set(ox + x, oy + y, v)
    ring = {(x + shift + a, y + b) for (x, y) in digit for a in (-1, 0, 1) for b in (-1, 0, 1)}
    for (x, y) in ring:
        c.set(ox + x, oy + y, 12)
    for (x, y) in digit:
        c.set(ox + x + shift, oy + y, orig[(x, y)])
    c.badge((ox + dx1 + shift + 1, oy + 11, ox + 32, oy + 22), [word], [W], which='c')


@edit(5, 0)
def f005_00(c):
    """Title logo: KAKUGE YAROU (see logo.py)."""
    import logo
    logo.redraw(c, gfx.find_ttf(logo.INTER))


@edit(5, 2)
def f005_02(c):
    """Main menu words (already English): TRAINING added after VS BATTLE and
    the rows set 14 px apart instead of 16, once bright and once dim. The new
    word is put together from the letters of the others."""
    old = [[c.get(x, y) for x in range(256)] for y in range(0xC0)]

    def seam(row, x):
        """Column per line of the emptiest path between two letters near x."""
        cost, back = {}, []
        for j in range(16):
            new, b = {}, {}
            for i in range(x - 6, x + 5):
                q = [(cost.get(i + d, 1e9 if j else 0) + 0.1 * abs(d), i + d) for d in (0, 1, -1)]
                m, b[i] = min(q)
                v = old[row * 16 + j][i]
                new[i] = m + (0 if v == 15 else 1 + sum(c.pal[v]) / 200) + 0.01 * abs(i - (x - (j - 3) * 0.3))
            cost = new
            back.append(b)
        i = min(cost, key=cost.get)
        out = []
        for b in reversed(back):
            out.append(i)
            i = b[i]
        return out[::-1]

    def letter(row, x0, x1):
        a, b = seam(row, x0), seam(row, x1)
        return [{i - x0: old[row * 16 + j][i] for i in range(a[j], b[j]) if old[row * 16 + j][i] != 15}
                for j in range(16)]
    order = [0, 1, 2, None, 3, 4, 5]
    c.fill(0, 0, 256, 0xC8, 15)
    for dim in (0, 1):
        for k, row in enumerate(order):
            y = dim * 100 + k * 14 - 1
            if row is not None:
                for j in range(3, 14):
                    for i in range(256):
                        c.set(i, y + j, old[(row + dim * 6) * 16 + j][i])
                continue
            r = dim * 6
            word = [(r + 2, 74, 88), (r, 17, 32), (r, 88, 103), (r, 59, 72), (r, 72, 87),
                    (r, 59, 72), (r, 72, 87), (r, 45, 59)]
            x = 3
            for row, a, b in word:
                for j, line in enumerate(letter(row, a, b)):
                    for i, v in line.items():
                        c.set(x + i, y + j, v)
                x += b - a


@edit(3, 12)
def f003_12(c):
    """Blue wallpaper tile: the title logo shrunk to 96x41, shifted (-4, -1),
    its brightness mapped onto the tile's 16-step blue ramp; the lower half is
    the upper half moved 48px across. The brightness-to-ramp mapping is taken
    from the original logo and tile, then applied to the new logo."""
    import logo
    from PIL import Image
    ramp = [11, 10, 9, 8, 7, 6, 5, 4, 3, 2, 1, 0, 12, 13, 14, 15]
    level = {v: i for i, v in enumerate(ramp)}

    def lum_grid(lc):
        im = Image.new('RGBA', (lc.w, lc.h))
        px = im.load()
        for y in range(lc.h):
            for x in range(lc.w):
                v = lc.get(x, y)
                r, g, b = lc.pal[v]
                px[x, y] = (r, g, b, 0 if v == 0 else 255)
        sm = im.resize((96, 41), Image.BOX).load()
        out = {}
        for y in range(40):
            for x in range(96):
                yy, xx = y + 1, (x + 4) % 96
                r, g, b, a = sm[xx, yy]
                out[(x, y)] = (0.3 * r + 0.59 * g + 0.11 * b) * a / 255
        return out

    old = original_canvas(5, 0)
    lo = lum_grid(old)
    pairs = sorted(lo[q] for q in lo)
    lv = sorted(level[c.get(x, y)] for (x, y) in lo)
    import bisect
    new = original_canvas(5, 0)
    logo.redraw(new, gfx.find_ttf(logo.INTER))
    ln = lum_grid(new)
    for (x, y), l in ln.items():
        a, b = bisect.bisect_left(pairs, l), bisect.bisect_right(pairs, l)
        k = min(len(lv) - 1, (a + b) // 2)
        v = ramp[lv[k]]
        c.set(x, y, v)
        c.set((x + 48) % 96, y + 40, v)


# --------------------------------------------------------------------------
# Story title cards (320x160) and their 96x48 thumbnails: 開幕 Opening,
# 終劇 Finale, 警告 Warning, 完 The End. Brush lettering on each image's own
# ramp (transparent, dark ... light).
CARDS = [143, 144, 145, 146]
CARD_RAMPS = {143: [15, 3, 4, 5, 1], 144: [15, 2, 3, 0], 145: [15, 2, 3, 1], 146: [15, 3, 2, 1],
              274: [15, 3, 4, 5, 1], 275: [15, 2, 3, 0], 276: [15, 2, 3, 1], 277: [15, 3, 2, 1]}


def _card_edit(n, thumb=None):
    def fn(c):
        import brush
        brush.put(c, n, CARD_RAMPS[thumb or n], c.w, c.h)
    return fn


for _n in CARDS:
    edit(_n, 0)(_card_edit(_n))
    edit(_n + 131, 0)(_card_edit(_n, _n + 131))


@edit(151, 0)
def f151_00(c):
    """Continue screen: もう一度チャンスをやろう / 挑戦する / あきらめる. White
    lettering shading to cyan at the edges, 1px near-black outline. Each line
    stays inside the original line's bounds (the game cuts them as sprites)."""
    font = gfx.find_ttf('DejaVuSans-Bold.ttf')
    ramp = [2, 5, 7, 8, 9, 11, 12, 12]
    lines = [((14, 8, 241, 32), "I'll give you one more chance"),
             ((80, 45, 168, 69), 'Try Again'), ((75, 77, 172, 101), 'Give Up')]

    def largest(group):
        for size in range(20, 9, -1):
            try:
                for box, text in group:
                    probe_fit(box, text, size)
                return size
            except ValueError:
                continue
        raise ValueError('continue screen text does not fit')

    def probe_fit(box, text, size):
        from PIL import ImageFont
        f = ImageFont.truetype(font, size * 4)
        l, t, r, b = f.getbbox(text)
        if round((r - l) * 0.9 / 4) > box[2] - box[0] - 2 or round((b - t) / 4) > box[3] - box[1] - 2:
            raise ValueError
    sizes = [largest(lines[:1])] + [largest(lines[1:])] * 2
    for (box, text), size in zip(lines, sizes):
        c.fill(box[0], box[1], box[2], box[3], 14)
        c.smooth_text(box, text, font, size, ramp, outline=13, sx=0.9)


# --------------------------------------------------------------------------
# File 282: the staff roll (eight 256x256 pages; see credits.py)
@edit(282, 0)
def f282_00(c):
    import credits
    pages = [c] + [gfx.Canvas(c.data, o) for o in tim.find_tims(c.data)[1:8]]
    credits.apply(pages, gfx.find_ttf(credits.FONT))
    for p in pages[1:]:
        p.save()



# --------------------------------------------------------------------------
# Stage backgrounds (8 bpp painted art; see signs.py)
def _lum(rgb):
    return sum(rgb) / 3


def _is_red(rgb):
    return rgb[0] > rgb[1] + 60


def _is_reddish(rgb):
    return rgb[0] > rgb[1] + 25 and rgb[0] > rgb[2] + 15


def _is_green(rgb):
    return rgb[1] > rgb[0] + 20 and rgb[1] > rgb[2]


# 全クラス合同 学芸会 ("all-class joint school arts show") on the stage of
# file 043: three white discs with one red brush kanji each in front of a
# grey strip of black lettering; trees hide parts of the first two discs.
GAKUGEIKAI = [((146, 98, 27), 'SCHOOL'), ((239.5, 73, 27), 'ARTS'), ((332.5, 96, 27), 'SHOW')]
STRIP_043 = [((143, 48, 211, 67), 'ALL-CLASS'), ((266, 49, 314, 69), 'JOINT')]


def school_banner(c, discs=GAKUGEIKAI, strip=STRIP_043, scale=1.0):
    import signs
    p = signs.Painter(c)
    bold = gfx.find_ttf('Inter-ExtraBold.otf')
    import brush
    # the grey strip: dark lettering out, black lettering in
    for (x0, y0, x1, y1), word in strip:
        box = [(x, y) for y in range(y0, y1) for x in range(x0, x1) if p.opaque(x, y)]
        dark = {q for q in box if _lum(p.rgb(*q)) < 150}
        holes = {q for q in signs.dilate(dark) if x0 <= q[0] < x1 and y0 <= q[1] < y1
                 and _lum(p.rgb(*q)) < 190} | dark
        p.inpaint(holes, [q for q in box if q not in holes], deg=2, seed=x0)
        p.text(word, bold, round(13 * scale), ((x0 + x1) / 2, (y0 + y1) / 2 + 0.5),
               (20, 16, 28), sx=0.86, max_w=x1 - x0 - 3, max_h=y1 - y0 - 3)
    # the discs: red kanji out, red English in (in front of the strip, behind
    # the trees). SCHOOL is as tall as fits condensed; the shorter
    # words are a little taller.
    def width(w, size, sx):
        return signs.Painter.render(w, brush.HERE + '/%s.png' % w, size, sx, rim=1, rim_w=0.7)[0].shape[1]
    # the part of each disc the trees leave visible, across the letter band
    vis = []
    for (cx, cy, r), _ in discs:
        cx, cy, r = cx * scale, cy * scale, r * scale
        xs = [x for (x, y) in signs.disc_pixels(cx, cy, r - 2.5) if abs(y - cy) <= 7
              and p.opaque(x, y) and not _is_green(p.rgb(x, y))]
        vis.append(((min(xs) + max(xs) + 1) / 2, max(xs) - min(xs) + 1))
    room = [w - 4 for _, w in vis]
    size = 40
    while any(width(w, size, 0.56) > m for (_, w), m in zip(discs, room)):
        size -= 1
    for k, ((cx, cy, r), word) in enumerate(discs):
        cx, cy, r = cx * scale, cy * scale, r * scale
        big, sx = size, 0.56
        while big < 1.4 * size and width(word, big + 1, 0.7) <= room[k] - 4:
            big += 1
        while sx < 0.86 and width(word, big, sx + 0.02) <= room[k] - 4:
            sx += 0.02
        area = [q for q in signs.disc_pixels(cx, cy, r - 1) if p.opaque(*q)]
        red = {q for q in signs.disc_pixels(cx, cy, r + 2) if p.opaque(*q) and _is_reddish(p.rgb(*q))}
        inner = set(signs.disc_pixels(cx, cy, r - 3))
        holes = red | {q for q in signs.dilate(red, 2) if q in inner and p.opaque(*q)
                       and not _is_green(p.rgb(*q)) and _lum(p.rgb(*q)) < 215}
        samples = [q for q in area if q not in holes and not _is_green(p.rgb(*q))
                   and _lum(p.rgb(*q)) >= 140]
        p.inpaint(holes, samples, deg=2, seed=k + 7, grain=0.5)
        ok = set(signs.disc_pixels(cx, cy, r - 2.5))
        p.text(word, brush.HERE + '/%s.png' % word, big, (vis[k][0], cy + 0.5), ((214, 28, 4), (168, 0, 0)),
               rim=(118, 10, 4), rim_w=0.7, sx=sx, rough=0.18, seed=k,
               allowed=lambda x, y: (x, y) in ok and not _is_green(p.rgb(x, y)),
               max_w=room[k], max_h=2 * r - 8)


@edit(43, 0)
def f043_00(c):
    school_banner(c)


def follow_stage(thumb, f, edit_fn, scale, origin):
    import signs
    before, after = original_canvas(f, 0), original_canvas(f, 0)
    edit_fn(after)
    signs.follow(thumb, before, after, scale, origin)


@edit(213, 0)          # stage-select thumbnail of 043
def f213_00(c):
    follow_stage(c, 43, school_banner, (0.3, 0.3), (88.25, 7.75))



# 大福飯店 ("Daifuku Restaurant") on the yellow sign of the back-street
# stage (file 015). The sign is seen at an angle (rising to the right) behind
# a scaffold of black poles; its first character 大 is mostly hidden behind
# them and a hanging board, so the English goes on the open part.
SIGN_015 = dict(x0=345, x1=464, top=(385, 171, -0.342), bottom=(385, 206, -0.386))


def _sign_yellow(rgb):
    r, g, b = rgb
    return r >= 120 and g >= 0.62 * r and b <= 0.8 * g + 40 and r - g < 45


def daifuku_sign(c):
    import signs
    p = signs.Painter(c)
    q = SIGN_015

    def inside(x, y):
        tx, ty, ts = q['top']
        bx, by, bs = q['bottom']
        return (q['x0'] <= x <= q['x1'] and ty + (x - tx) * ts - 1 <= y <= by + (x - bx) * bs + 1)
    quad = [(x, y) for y in range(130, 216) for x in range(q['x0'], q['x1'] + 1)
            if inside(x, y) and p.opaque(x, y)]
    ink = {pt for pt in quad if p.rgb(*pt)[0] > p.rgb(*pt)[1] + 50}
    holes = ink | {pt for pt in signs.dilate(ink) if pt in set(quad)
                   and p.rgb(*pt)[0] > p.rgb(*pt)[1] + 25}
    source = [pt for pt in quad if pt not in holes and _sign_yellow(p.rgb(*pt))]
    p.diffuse(holes, source, seed=15)
    allowed = {pt for pt in quad if _sign_yellow(p.rgb(*pt))}
    serif = gfx.find_ttf('FreeSerifBold.ttf')
    # lines follow the sign's slope with upright letters, like the kanji
    rise = 0.36
    cx, cy = 423.5, 171.5
    red = (200, 12, 0)
    # (RESTAURANT is set a little right so the pole in front of the sign
    # falls between its first two letters)
    for word, size, dx, dy, sx in (('DAIFUKU', 17, 0, -5, 0.86), ('RESTAURANT', 9, 3, 7, 0.9)):
        p.text(word, serif, size, (cx + dx, cy + dy - rise * dx), red, sx=sx, rise=rise,
               allowed=lambda x, y: (x, y) in allowed)


@edit(15, 0)
def f015_00(c):
    daifuku_sign(c)


@edit(199, 0)          # stage-select thumbnail of 015
def f199_00(c):
    follow_stage(c, 15, daifuku_sign, (0.3, 0.3), (125.25, 5.75))



# Handwriting on two signs: ディバッグの鉄拳! ("Debugging's iron fist!") on the
# whiteboard of the messy office (file 033), and 立入禁止 関係者以外 ("no entry
# except for authorized persons") on the board in the quarry (file 053).
def hand_sign(c, clear, lines, ink_below, sample):
    """clear: polygons whose dark strokes go; lines: (word, height, centre,
    ink, sx, angle, rise)."""
    import brush
    import signs
    from PIL import Image, ImageDraw
    p = signs.Painter(c)

    def inside(polys):
        im = Image.new('1', (c.w, c.h))
        for q in polys:
            ImageDraw.Draw(im).polygon(q, fill=1)
        px = im.load()
        xs, ys = [x for q in polys for x, _ in q], [y for q in polys for _, y in q]
        return {(x, y) for y in range(min(ys), max(ys) + 1) for x in range(min(xs), max(xs) + 1)
                if px[x, y] and p.opaque(x, y)}
    area = inside(clear)
    around = inside([sample])
    p.inpaint(area, [q for q in around if q not in area or _lum(p.rgb(*q)) >= ink_below], deg=2, seed=5, grain=0.7)
    for word, size, centre, ink, sx, angle, rise in lines:
        p.text(word, brush.HERE + '/%s.png' % word, size, centre, ink, sx=sx, angle=angle, rise=rise)


def debug_board(c):
    hand_sign(c, [[(268, 146), (301, 134), (304, 146), (294, 153), (284, 160), (276, 160), (276, 154), (269, 154)],
                  [(285, 158), (312, 149), (315, 161), (290, 171)]],
              [('DEBUG', 10, (287, 144), (30, 22, 24), 0.95, 15, 0),
               ('IRON FIST!', 10, (297, 159), (30, 22, 24), 0.74, 15, 0)],
              95, [(268, 146), (314, 130), (318, 160), (288, 173)])


def keep_out(c):
    dark, pale = (20, 40, 56), (60, 104, 120)
    hand_sign(c, [[(34, 163), (54, 159), (54, 190), (34, 194)]],
              [('KEEP', 8, (44, 166), dark, 0.9, 0, 0.18), ('OUT', 8, (44, 175), dark, 0.9, 0, 0.18),
               ('STAFF', 6, (44, 183), pale, 0.95, 0, 0.18), ('ONLY', 6, (44, 190), pale, 0.95, 0, 0.18)],
              190, [(34, 163), (54, 159), (54, 190), (34, 194)])


@edit(33, 0)
def f033_00(c):
    debug_board(c)


@edit(208, 0)          # stage-select thumbnail of 033 (that of 053 leaves the sign out)
def f208_00(c):
    follow_stage(c, 33, debug_board, (0.3, 0.3), (252.5, 3.5))


@edit(53, 0)
def f053_00(c):
    keep_out(c)


# The night-town stage (file 032) is crowded with neon signs; most are a few
# pixels of scribble. The two that read clearly are redrawn:
#   清酒 ("sake") on the two faces of the blue corner sign at the bottom,
#     as SA | KE, one syllable per face as the kanji were;
#   愛のしじみ汁 ("clam soup of love") on the red sign at the right,
#     CLAM SOUP in the grey of しじみ汁 over OF LOVE in the pink of 愛の.
def _blue_ink(rgb):
    r, g, b = rgb
    return b > r + 30 and b > 90 and not (g > 120 and b > 120 and b > r + 40)


def night_town(c):
    import signs
    p = signs.Painter(c)
    # --- 清酒: repaint each face from its own light pixels, then letter it
    faces = [  # x range, top edge (x, y, slope), rise of the lettering
        ((110, 125), (109, 189, 0.42), -0.42, 'SA'),     # inside the borders of
        ((135, 148), (131, 197, -0.35), 0.35, 'KE'),     # light dots

    ]
    bold = gfx.find_ttf('Inter-Black.otf')
    for (x0, x1), (tx, ty, ts), rise, word in faces:
        face = [(x, y) for x in range(x0, x1 + 1) for y in range(int(ty + (x - tx) * ts) + 4, c.h)]
        light = [q for q in face if not _blue_ink(p.rgb(*q))]
        p.inpaint(face, light, deg=1, seed=x0, grain=0.45)
        ink = (28, 76, 144)              # the blue of the kanji
        cx = (x0 + x1) / 2
        top = ty + (cx - tx) * ts
        p.text(word, bold, 13, (cx, (top + c.h) / 2 + 1), ink, sx=0.8, rise=rise,
               allowed=lambda x, y, f=set(face): (x, y) in f, max_w=x1 - x0 + 1)
    # --- 愛のしじみ汁: red panel inside its border of neon dots
    x0, y0, x1, y1 = 207, 109, 263, 124
    box = [(x, y) for y in range(y0, y1) for x in range(x0, x1)]
    holes = {q for q in box if p.rgb(*q)[1] >= 0x48 or p.rgb(*q)[2] >= 0x48
             or p.rgb(*q)[0] - max(p.rgb(*q)[1:]) < 0x38}
    p.diffuse(holes, box, seed=33, grain=0.8)
    for line, rgb, y in (('CLAM SOUP', (176, 200, 192), y0 + 2), ('OF LOVE', (232, 140, 124), y0 + 9)):
        w = gfx.text_width(line, 's')
        c.text(x0 + (x1 - x0 - w) // 2, y, line, p.index(rgb), which='s')


@edit(32, 0)
def f032_00(c):
    night_town(c)


@edit(165, 0)          # stage-select thumbnail of 032
def f165_00(c):
    follow_stage(c, 32, night_town, (96 / 320, 72 / 224), (0, 0))


if __name__ == '__main__':
    import disc
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    D = disc.Disc(open(sys.argv[1], 'rb').read())
    exe = D.read_file('SLPS_025.95')
    table = gamedat.read_table(exe[0x800:])
    os.makedirs(sys.argv[2], exist_ok=True)
    only = sys.argv[3:] or None
    if only:
        keep = {tuple(int(v) for v in s.split('_')) for s in only}
        for k in list(EDITS):
            if k not in keep:
                del EDITS[k]
    new = run(D.read_file('GAME.DAT'), table, sys.argv[2])
    for f, d in new.items():
        print('file %d: %d -> %d bytes' % (f, table[f][1], len(d)))
