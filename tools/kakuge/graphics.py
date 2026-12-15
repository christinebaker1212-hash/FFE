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
        y0 = min(ys) - 1
        y1 = y0 + 14
    c.replace(x0, y0, x1, y1, {12, 1, 15}, bg)
    c.text_in((x0 + 1, y0, x1, y1 - 1), 'Guide', LABEL, SH)


def plate(c, x0, y0, x1, y1, text, fg=LABEL, redraw=True):
    """A label plate: border 2, fill 5. Optionally redrawn at a new size."""
    if redraw:
        c.fill(x0, y0, x1, y1, 2)
        c.fill(x0 + 1, y0 + 1, x1 - 1, y1 - 1, 5)
    c.text_in((x0 + 1, y0 + 1, x1 - 1, y1 - 1), text, fg, SH)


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
    c.text(26, 15, 'Memory Card', LABEL, SH)
    # MENU: ロード / セーブ / 戻る
    for y0, word in ((72, 'Load'), (96, 'Save'), (120, 'Back')):
        c.replace(136, y0, 188, y0 + 17, {12, 1}, 5)
        c.text_in((130, y0 + 1, 192, y0 + 15), word, LABEL, SH)
    guide(c)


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
