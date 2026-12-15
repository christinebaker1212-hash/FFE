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
    c.replace(x0, y0, x1, y1, {12, 1, 15}, bg)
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
SLOTS = [(17, 57), (59, 123), (127, 175), (176, 207), (208, 231), (232, 255), (256, 279), (280, 303)]
TAB_Y0, TAB_Y1 = 17, 30


def _badge_cols(c, x0, x1, colors):
    cols = [x for x in range(x0, x1)
            if sum(c.get(x, y) in colors for y in range(TAB_Y0 + 1, TAB_Y1 - 1)) >= 6]
    return (min(cols), max(cols) + 1) if cols else None


def tabstrip(c, active):
    for slot, (x0, x1) in enumerate(SLOTS):
        tab = (active - 1 + slot) % 8
        label = TABS[tab]
        if slot == 0:
            bg, fg, sh, inner = 2, 10, 1, (x0 + 2, x1 - 1)
        elif slot == 1:
            bg, fg, sh, inner = 2, 14, 5, (x0 + 3, x1 - 3)
        else:
            bg, fg, sh, inner = 1, 10, None, (x0, x1 - 5)
        badge = None
        if tab >= 4 and slot >= 1:
            badge = _badge_cols(c, inner[0], inner[1], {12} if slot == 1 else {6})
        tx1 = badge[0] - 1 if badge else inner[1]
        if badge and tab == 7:
            # the 野 (Yarou) badge becomes a Y
            bx0, bx1 = badge
            bb = 12 if slot == 1 else 6
            ink = 11 if slot == 1 else 10
            c.fill(bx0 + 1, TAB_Y0 + 1, bx1 - 1, TAB_Y1 - 1, bb)
            c.text_in((bx0, TAB_Y0, bx1, TAB_Y1), 'Y', ink, None if slot != 1 else 2)
        if tx1 - inner[0] < 3:
            continue
        c.fill(inner[0], TAB_Y0, tx1, TAB_Y1, bg)
        w = gfx.text_width(label, 'p')
        which = 'p'
        if w > tx1 - inner[0] - 1:
            which = 'c'
            w = gfx.text_width(label, 'c')
        if slot == 0:
            x = inner[0] + 1 if w <= tx1 - inner[0] else tx1 - w   # left part shows
        elif slot == 1 or (slot == 2 and not badge):
            x = inner[0] + (tx1 - inner[0] - w) // 2
        else:
            x = tx1 - w - 1                                         # right part shows
        c.text(x, TAB_Y0 + 2, label, fg, sh, which, clip=(inner[0], TAB_Y0, tx1, TAB_Y1))


@edit(4, 0)
def f004_00(c):
    # キャラクター / セレクト
    c.fill(160, 13, 232, 45, 4)
    c.text(163, 15, 'Character', LABEL, SH)
    c.text(163, 30, 'Select', LABEL, SH)
    plate(c, 168, 64, 200, 80, 'Name')
    plate(c, 168, 104, 236, 120, 'Introduction')
    guide(c)
    # △:削除  スタート:リセット
    c.fill(82, 151, 159, 165, 6)
    x = 82 + c.text(82, 152, ':Delete', WHITE, which='c') + 6
    c.fill(x, 154, x + 23, 163, 2)
    c.text(x + 2, 156, 'START', WHITE, which='s')
    c.text(x + 24, 152, ':Reset', WHITE, which='c')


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
    vplate(c, 22, 40, 39, 136, 'Special Actions', sh=2)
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


def move_desc(c):
    """技説明・属性効果 tab above the help box of the move screens."""
    c.replace(18, 142, 113, 156, {12, 1}, 4)
    c.text_in((19, 142, 99, 156), 'Description / Effects', LABEL, SH)


def stance_plates(c):
    for y0, word in ((40, 'Standing'), (64, 'Crouching'), (88, 'Air')):
        c.fill(33, y0 + 1, 72, y0 + 23, 5)
        c.text_in((34, y0 + 2, 71, y0 + 22), word, WHITE, 2)


@edit(4, 9)
def f004_09(c):
    tabstrip(c, 4)
    stance_plates(c)
    move_desc(c)


@edit(4, 10)
def f004_10(c):
    tabstrip(c, 5)
    stance_plates(c)
    move_desc(c)


@edit(4, 11)
def f004_11(c):
    tabstrip(c, 6)
    stance_plates(c)
    move_desc(c)


@edit(4, 12)
def f004_12(c):
    tabstrip(c, 7)
    relabel(c, (34, 114, 54, 134), 'SP', WHITE, 2, ink=(14,))
    move_desc(c)


@edit(4, 13)
def f004_13(c):
    guide(c)
    tabstrip(c, 0)


@edit(4, 15)
def f004_15(c):
    """Text entry: L1/R1 カーソル移動  L2/R2 かな／英数. The kana page is a
    lower-case page in this translation."""
    guide(c)
    icon = [[c.get(128 + x, 155 + y) for x in range(13)] for y in range(15)]
    c.fill(83, 155, 199, 170, 4)
    c.replace(72, 170, 200, 171, {15}, 2)
    w = c.text(84, 156, 'Move Cursor', LABEL, 15, which='c')
    ix = 84 + w + 5
    for y in range(15):
        for x in range(13):
            c.set(ix + x, 155 + y, icon[y][x])
    c.text(ix + 15, 156, 'abc/ABC', LABEL, 15, which='c')


@edit(4, 16)
def f004_16(c):
    # オプション title
    c.replace(22, 14, 92, 31, {12, 1}, 4)
    c.text(26, 17, 'Options', 1, outline=12)
    items = ['Sound', 'BGM Volume', 'SE Volume', 'Vibration', 'Time Limit',
             'Rounds to Win', 'Controller', 'Default Settings', None, 'Exit Options']
    for k, word in enumerate(items):
        if word is None:
            continue
        y = 48 + 16 * k
        c.replace(50, y, 200, y + 16, {12, 1}, c.common(50, y, 200, y + 16))
        c.text_in((57, y, 200, y + 16), word, LABEL, SH, align='l')


@edit(4, 17)
def f004_17(c):
    """Story editor, demo entry."""
    guide(c)
    tabstrip(c, 0)
    for box, word in (((25, 57, 55, 71), 'Far BG'), ((25, 73, 55, 87), 'Near BG'),
                      ((25, 89, 55, 103), 'Color'), ((65, 89, 95, 103), 'Adjust'),
                      ((25, 105, 55, 119), 'Fighters'), ((25, 121, 55, 135), 'Message'),
                      ((129, 105, 159, 119), 'Type')):
        relabel(c, box, word)


@edit(4, 18)
def f004_18(c):
    """Story editor, match entry."""
    guide(c)
    tabstrip(c, 0)
    for box, word in (((137, 40, 168, 55), 'Opponent'), ((25, 57, 55, 71), 'Far BG'),
                      ((25, 73, 55, 87), 'Near BG'), ((25, 89, 55, 103), 'Color'),
                      ((57, 89, 87, 103), 'Adjust'), ((89, 57, 159, 71), 'Far BG Motion'),
                      ((89, 73, 159, 87), 'Infinite Scroll'), ((129, 89, 159, 103), 'Mob'),
                      ((73, 121, 159, 135), 'Recovery after KO')):
        relabel(c, box, word)


@edit(4, 19)
def f004_19(c):
    """Colour panel (own palette: 5 white, 7 grey panel, 8 dark grey, 9 clear)."""
    for y0, bg, sh in ((2, 7, 8), (103, 9, None)):
        c.replace(12, y0, 76, y0 + 13, {5, 7, 8} - {bg}, bg)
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


def run(gd, table, previews=None):
    """Apply every edit. Returns {file: new stored bytes}."""
    result = {}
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
        if obj[0] == 'archive':
            blocks = list(obj[3])
            for k in changed:
                blocks[k] = gamedat.compress(bytes(obj[2][k]))
            result[f] = gfx.archive_join(obj[1], blocks)
        else:
            result[f] = gamedat.compress(bytes(obj[1]))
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
    c.text(43, 18, 'Graphic', 12, outline=2)
    c.text(49, 33, 'Editor', 12, outline=2)
    # ノーマル / ダメージ side tabs (green, dark ink)
    for y0, y1, word in ((56, 86, 'NORMAL'), (105, 135, 'DAMAGE')):
        c.replace(25, y0, 34, y1, {1}, 10)
        c.vtext_in((25, y0, 34, y1), word, 1, which='s')
    # right-hand menu (dark ink on the panel)
    for y0, y1, word in ((32, 45, 'Palette'), (55, 68, 'Grid'), (76, 98, 'Put Dot'),
                         (105, 118, 'Eyedropper'), (128, 140, 'Menu')):
        c.replace(242, y0, 302, y1, {1}, 4)
        c.text_in((243, y0, 302, y1), word, 1)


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
