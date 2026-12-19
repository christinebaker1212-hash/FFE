"""Tournament names (STD_REL.BIN / VS_REL.BIN) in English.

The Coliseum bracket (vertical names under the icons) and the opponent's name that types
out in big letters before a match are not drawn with the text font: each overlay keeps a
table of katakana cell codes per Digimon (14 bytes an entry, STD 0x800841c4, VS
0x80083864) and two kana fonts in STDDAT/STDTIM.BIN (big: 32x32 cells, TIM 0x14120; small:
8x8 cells, TIM 0x1c180). The glyph count came from strlen(EXE name) / 2.

English: the routines read the English name from the EXE Digimon table (0x8013b344,
52 bytes an entry) and draw letter (c & 0x1f): A-Z (either case) are cells 1-26, space is
cell 0 (left blank), and so is any other character (the player's own name, ID 0, may hold
digits or symbols). Both fonts get Latin capitals in those cells; the other cells (1P /
Com bubbles, the white block) are kept.

Big name: pitch 32 -> 16 px, start x -(n * 16) -> -(n * 8), so it stays centred; every
letter has the same height and weight (condensed capitals, the kana font's grey fill,
white ring and dark outline).
Bracket: the old name table becomes a 3-byte-per-Digimon split table (first column count,
second column start, second column count); one column of up to 10 letters at x + 4, or
two columns at x and x + 8, split at a word boundary when both halves fit, read left
column first; 7 px rows (6 px capitals, 1 px gap).
"""
import struct
from PIL import Image, ImageDraw
import tim
from asm import assemble

NAMES = 0x8013b344
NAME_STRIDE = 52
NIDS = 128
STD_BASE = 0x80052ae0
SPLIT = 0x800841c4                       # STD: old katakana name table, now the split table
MAXROWS = 10

BIG_TIM, SMALL_TIM = 0x14120, 0x1c180

SMALL = {
    'A': ['.###.', '#...#', '#...#', '#####', '#...#', '#...#'],
    'B': ['####.', '#...#', '####.', '#...#', '#...#', '####.'],
    'C': ['.####', '#....', '#....', '#....', '#....', '.####'],
    'D': ['####.', '#...#', '#...#', '#...#', '#...#', '####.'],
    'E': ['#####', '#....', '####.', '#....', '#....', '#####'],
    'F': ['#####', '#....', '####.', '#....', '#....', '#....'],
    'G': ['.####', '#....', '#..##', '#...#', '#...#', '.####'],
    'H': ['#...#', '#...#', '#####', '#...#', '#...#', '#...#'],
    'I': ['.###.', '..#..', '..#..', '..#..', '..#..', '.###.'],
    'J': ['..###', '....#', '....#', '....#', '#...#', '.###.'],
    'K': ['#...#', '#..#.', '###..', '#..#.', '#...#', '#...#'],
    'L': ['#....', '#....', '#....', '#....', '#....', '#####'],
    'M': ['#...#', '##.##', '#.#.#', '#.#.#', '#...#', '#...#'],
    'N': ['#...#', '##..#', '#.#.#', '#..##', '#...#', '#...#'],
    'O': ['.###.', '#...#', '#...#', '#...#', '#...#', '.###.'],
    'P': ['####.', '#...#', '#...#', '####.', '#....', '#....'],
    'Q': ['.###.', '#...#', '#...#', '#.#.#', '#..#.', '.##.#'],
    'R': ['####.', '#...#', '#...#', '####.', '#..#.', '#...#'],
    'S': ['.####', '#....', '.###.', '....#', '....#', '####.'],
    'T': ['#####', '..#..', '..#..', '..#..', '..#..', '..#..'],
    'U': ['#...#', '#...#', '#...#', '#...#', '#...#', '.###.'],
    'V': ['#...#', '#...#', '#...#', '.#.#.', '.#.#.', '..#..'],
    'W': ['#...#', '#...#', '#.#.#', '#.#.#', '##.##', '#...#'],
    'X': ['#...#', '.#.#.', '..#..', '..#..', '.#.#.', '#...#'],
    'Y': ['#...#', '.#.#.', '..#..', '..#..', '..#..', '..#..'],
    'Z': ['#####', '....#', '...#.', '..#..', '.#...', '#####'],
}

# big capitals: fill shapes in a 12 x 22 box, 4 px strokes; r = rectangle, p = polygon,
# c / cp = clear rectangle / polygon; ch = chamfer corners (tl tr bl br, size)
def _ch(corners, k=3):
    out = []
    for c in corners:
        x, y = {'tl': (0, 0), 'tr': (12, 0), 'bl': (0, 22), 'br': (12, 22)}[c]
        dx = k if x == 0 else -k
        dy = k if y == 0 else -k
        out.append(('cp', [(x, y), (x + dx, y), (x, y + dy)]))
    return out

BOX = ('r', 0, 0, 12, 22)
BIG = {
    'A': [BOX, ('c', 4, 4, 8, 9), ('c', 4, 13, 8, 22)] + _ch(['tl', 'tr'], 4),
    'B': [BOX, ('c', 4, 4, 8, 9), ('c', 4, 13, 8, 18), ('cp', [(12, 9), (10, 11), (12, 13)])] + _ch(['tr', 'br']),
    'C': [BOX, ('c', 4, 4, 12, 18)] + _ch(['tl', 'tr', 'bl', 'br']),
    'D': [BOX, ('c', 4, 4, 8, 18)] + _ch(['tr', 'br'], 4),
    'E': [BOX, ('c', 4, 4, 12, 9), ('c', 4, 13, 12, 18), ('c', 10, 9, 12, 13)],
    'F': [BOX, ('c', 4, 4, 12, 9), ('c', 4, 13, 12, 22), ('c', 10, 9, 12, 13)],
    'G': [BOX, ('c', 4, 4, 12, 9), ('c', 4, 13, 8, 18), ('c', 4, 9, 6, 13)] + _ch(['tl', 'tr', 'bl', 'br']),
    'H': [('r', 0, 0, 4, 22), ('r', 8, 0, 12, 22), ('r', 4, 9, 8, 13)],
    'I': [('r', 4, 0, 8, 22), ('r', 1, 0, 11, 4), ('r', 1, 18, 11, 22)],
    'J': [('r', 8, 0, 12, 22), ('r', 0, 18, 12, 22), ('r', 0, 13, 4, 22)] + _ch(['bl', 'br']),
    'K': [('r', 0, 0, 4, 22), ('p', [(4, 8), (8, 0), (12, 0), (12, 1), (7, 11), (12, 21), (12, 22), (8, 22), (4, 14)])],
    'L': [('r', 0, 0, 4, 22), ('r', 0, 18, 12, 22)],
    'M': [('r', 0, 0, 4, 22), ('r', 8, 0, 12, 22), ('p', [(4, 0), (6, 6), (8, 0), (8, 7), (6, 13), (4, 7)])],
    'N': [('r', 0, 0, 4, 22), ('r', 8, 0, 12, 22), ('p', [(0, 0), (4, 0), (12, 22), (8, 22)])],
    'O': [BOX, ('c', 4, 4, 8, 18)] + _ch(['tl', 'tr', 'bl', 'br']),
    'P': [('r', 0, 0, 12, 13), ('c', 4, 4, 8, 9), ('r', 0, 13, 4, 22)] + _ch(['tr']) + [('cp', [(12, 13), (9, 13), (12, 10)])],
    'Q': [('r', 0, 0, 12, 19), ('c', 4, 4, 8, 15), ('p', [(5, 15), (9, 15), (12, 19), (12, 22), (9, 22)])] + _ch(['tl', 'tr']) + [('cp', [(0, 19), (3, 19), (0, 16)])],
    'R': [('r', 0, 0, 12, 13), ('c', 4, 4, 8, 9), ('r', 0, 13, 4, 22), ('p', [(4, 13), (8, 13), (12, 19), (12, 22), (9, 22)])] + _ch(['tr']) + [('cp', [(12, 13), (9, 13), (12, 10)])],
    'S': [BOX, ('c', 4, 4, 12, 9), ('c', 0, 13, 8, 18)] + _ch(['tl', 'tr', 'bl', 'br']),
    'T': [('r', 0, 0, 12, 4), ('r', 4, 4, 8, 22)],
    'U': [('r', 0, 0, 4, 22), ('r', 8, 0, 12, 22), ('r', 0, 18, 12, 22)] + _ch(['bl', 'br']),
    'V': [('p', [(0, 0), (4, 0), (6, 14), (8, 0), (12, 0), (8, 22), (4, 22)])],
    'W': [('r', 0, 0, 4, 22), ('r', 8, 0, 12, 22), ('p', [(4, 22), (6, 16), (8, 22), (8, 15), (6, 9), (4, 15)])],
    'X': [('p', [(0, 0), (4, 0), (12, 22), (8, 22)]), ('p', [(8, 0), (12, 0), (4, 22), (0, 22)])],
    'Y': [('p', [(0, 0), (4, 0), (6, 7), (8, 0), (12, 0), (8, 11), (8, 22), (4, 22), (4, 11)])],
    'Z': [('r', 0, 0, 12, 4), ('r', 0, 18, 12, 22), ('p', [(8, 4), (12, 4), (4, 18), (0, 18)])],
}

SS = 8                                     # supersampling for the big shapes
BIG_X, BIG_Y = 2, 6                        # fill box origin in the 32 x 32 cell


def big_fill(ch):
    im = Image.new('L', (12 * SS, 22 * SS), 0)
    dr = ImageDraw.Draw(im)
    S = lambda pts: [(x * SS, y * SS) for x, y in pts]
    for p in BIG[ch]:
        if p[0] in ('r', 'c'):
            x0, y0, x1, y1 = p[1:]
            dr.rectangle([x0 * SS, y0 * SS, x1 * SS - 1, y1 * SS - 1], fill=255 if p[0] == 'r' else 0)
        else:
            dr.polygon(S(p[1]), fill=255 if p[0] == 'p' else 0)
    im = im.resize((12, 22), Image.BOX)
    return [[im.getpixel((x, y)) >= 128 for x in range(12)] for y in range(22)]


def _dilate(m):
    h, w = len(m), len(m[0])
    return [[any(m[yy][xx] for yy in range(max(0, y - 1), min(h, y + 2))
                 for xx in range(max(0, x - 1), min(w, x + 2))) for x in range(w)] for y in range(h)]


def big_cell(ch):
    """32 x 32 palette indices: 9 fill, 0 white ring, 14 dark outline, 15 transparent."""
    f = [[False] * 32 for _ in range(32)]
    for y, row in enumerate(big_fill(ch)):
        for x, v in enumerate(row):
            f[BIG_Y + y][BIG_X + x] = v
    r = _dilate(f)
    o = _dilate(r)
    return [[9 if f[y][x] else 0 if r[y][x] else 14 if o[y][x] else 15 for x in range(32)] for y in range(32)]


def small_cell(ch):
    """8 x 8: 0 white, 1 transparent; glyph at x 1..5, y 0..5."""
    c = [[1] * 8 for _ in range(8)]
    for y, row in enumerate(SMALL[ch]):
        for x, v in enumerate(row):
            if v == '#':
                c[y][1 + x] = 0
    return c


def apply_fonts(d):
    """d: STDTIM.BIN (bytearray), edited in place."""
    for o, size, blank, cell in ((BIG_TIM, 32, 15, big_cell), (SMALL_TIM, 8, 1, small_cell)):
        t = tim.Tim(d, o)
        idx = t.indices()
        for code in range(27):
            g = [[blank] * size for _ in range(size)] if code == 0 else cell(chr(64 + code))
            cx, cy = code % 8 * size, code // 8 * size
            for y in range(size):
                idx[cy + y][cx:cx + size] = g[y]
        t.put_indices(idx)
    return d


# ---------------------------------------------------------------- names and splits

def names(exe, off):
    out = []
    for i in range(NIDS):
        o = off(NAMES + NAME_STRIDE * i)
        s = bytes(exe[o:o + NAME_STRIDE]).split(b'\0')[0]
        out.append(s.decode('ascii'))
    return out


def split(name):
    """(first column count, second column start, second column count)."""
    n = len(name)
    assert all(c.isalpha() or c == ' ' for c in name), name
    if n <= MAXROWS:
        return n, 0, 0
    best = None
    for i in range(1, n):
        if name[i] == ' ' or (name[i].isupper() and name[i - 1].islower()):
            a, b = i, i + 1 if name[i] == ' ' else i
            if a <= MAXROWS and n - b <= MAXROWS:
                k = abs(a - (n - b))
                if best is None or k < best[0]:
                    best = (k, a, b)
    if best:
        _, a, b = best
    else:
        a = b = (n + 1) // 2
    assert a <= MAXROWS and n - b <= MAXROWS, name
    return a, b, n - b


def split_table(nm):
    out = bytearray()
    for s in nm:
        out += bytes(split(s))
    return bytes(out)


# ---------------------------------------------------------------- code patches

def _w(d, base, a):
    return struct.unpack_from('<I', d, a - base)[0]


def _rw(d, base, a, old, new):
    assert _w(d, base, a) == old, (hex(a), hex(_w(d, base, a)), hex(old))
    struct.pack_into('<I', d, a - base, new)


SRA = 0x0002c843                           # sra t9, v0, 1
MOVE_T9 = 0x0040c821                       # move t9, v0
NOP = 0


def _count(d, base, jal):
    """strlen(name) / 2 (rounded) at a strlen call -> strlen(name)."""
    _rw(d, base, jal + 8, SRA, MOVE_T9)
    _rw(d, base, jal + 0x18, SRA, MOVE_T9)


def _no_special(d, base, a, n=0x90):
    """IDs 0x4e and 0x3c had their glyph count forced to 10: drop that store."""
    for x in range(a, a + n, 4):
        w = _w(d, base, x)
        if w == 0x2411000a:                                  # addiu s1, zero, 10
            _rw(d, base, x, w, NOP)
            return
        if w == 0x2402000a and _w(d, base, x + 4) == 0xafa20020:
            _rw(d, base, x + 4, 0xafa20020, NOP)             # sw v0, 0x20(sp)
            return
    raise AssertionError('no forced count after %x' % a)


def big_start(d, base, jal):
    """The routine that starts the typed-out name: count, and start x -(n * 8)."""
    _count(d, base, jal)
    _no_special(d, base, jal)
    for x in range(jal, jal + 0x60, 4):
        if _w(d, base, x) == 0x00111100 and _w(d, base, x + 4) == 0x00021022:
            _rw(d, base, x, 0x00111100, 0x001110c0)          # sll v0, s1, 4 -> 3
            return
    raise AssertionError('no start x after %x' % jal)


def big_update(d, base, jal):
    """Per-frame update: 'all letters shown' compares against the count."""
    _count(d, base, jal)
    _no_special(d, base, jal)


def big_draw(d, base, f):
    """Draw routine at f (STD 0x80059f1c / VS 0x8005eac8)."""
    jal = f + 0x60
    assert _w(d, base, jal) == 0x0c024508
    _rw(d, base, jal + 4, NOP, 0xafa4002c)                   # sw a0, 0x2c(sp): name
    _count(d, base, jal)
    _no_special(d, base, jal)
    # letter fetch: table[id * 14 + i] -> name[i] & 0x1f
    fetch = f + 0x174
    end = f + 0x1cc                                          # 'addiu at, zero, 0x3d'
    assert _w(d, base, end) == 0x2401003d
    code = assemble('''
        lw $v1, 0x2c($sp)
        move $v0, $s2
        addi $s2, $v0, 1
        addu $v0, $v0, $v1
        lbu $v0, 0($v0)
        nop
        andi $s0, $v0, 0x1f
        sltiu $at, $v0, 0x41
        beqz $at, letter
        nop
        move $s0, $zero
    letter:
        j {END}
        nop
    ''', fetch, {'END': end})
    d[fetch - base:end - base] = code + bytes(end - fetch - len(code))
    # the 0x1f / 0x25 prefix codes (dakuten): no longer possible, compare against 0x3d
    _rw(d, base, f + 0x2c8, 0x2401001f, 0x2401003d)
    for x in (f + 0x2a4, f + 0x33c):
        _rw(d, base, x, 0x00111140, 0x00111100)              # pitch 32 -> 16


BRACKET_SRC = '''
    move $s0, $zero
slot:
    addiu $v0, $gp, -0x6a38
    addu $v0, $v0, $s0
    lbu $v1, 0($v0)
    lui $t0, 0x8008
    sll $v0, $v1, 1
    addu $t0, $t0, $v0
    addu $t0, $t0, $v1
    lbu $s2, {SPLO}($t0)
    lbu $t1, {SPLO1}($t0)
    lbu $t2, {SPLO2}($t0)
    add $v0, $v0, $v1
    sll $v0, $v0, 2
    add $v0, $v0, $v1
    sll $v1, $v0, 2
    lui $v0, 0x8014
    addiu $v0, $v0, -0x4cbc
    addu $s1, $v0, $v1
    addu $t1, $s1, $t1
    sw $t1, 0x40($sp)
    sw $t2, 0x44($sp)
    sll $v0, $s0, 1
    add $v0, $v0, $s0
    sll $v1, $v0, 3
    lui $at, 0x8008
    addu $at, $at, $v1
    lh $v0, 0x4aa0($at)
    nop
    bnez $t2, two
    sw $v0, 0x48($sp)
    addiu $v0, $v0, 4
two:
    bal column
    nop
    lw $s1, 0x40($sp)
    lw $s2, 0x44($sp)
    lw $v0, 0x48($sp)
    nop
    bal column
    addiu $v0, $v0, 8
    addi $s0, $s0, 1
    slti $at, $s0, 8
    bnez $at, slot
    nop
    j {END}
    nop
column:
    sw $ra, 0x50($sp)
    sw $v0, 0x4c($sp)
    sw $zero, 0x3c($sp)
col_loop:
    blez $s2, col_end
    nop
    lbu $t1, 0($s1)
    lw $v1, 0x3c($sp)
    lui $at, 0x8008
    lh $v0, 0x4994($at)
    sltiu $t2, $t1, 0x41
    andi $a2, $t1, 0x1f
    beqz $t2, letter
    sll $t0, $v1, 3
    move $a2, $zero
letter:
    subu $t0, $t0, $v1
    addu $v0, $v0, $t0
    addiu $a1, $v0, 0x12
    addiu $v1, $v1, 1
    sw $v1, 0x3c($sp)
    lw $a0, 0x4c($sp)
    addiu $s1, $s1, 1
    addiu $s2, $s2, -1
    jal 0x8005eff8
    addiu $a3, $zero, 5
    b col_loop
    nop
col_end:
    lw $ra, 0x50($sp)
    nop
    jr $ra
    nop
'''


def bracket(d, base, f):
    """Bracket names routine at f (STD 0x8005e2a8 and its copy 0x80087430): the loop over
    the 8 slots, f + 0x14 .. f + 0x518, is replaced."""
    start, end = f + 0x14, f + 0x518
    assert _w(d, base, start) == 0x00008021 and _w(d, base, end) == 0x0c0263c0
    lo = SPLIT & 0xffff
    code = assemble(BRACKET_SRC, start,
                    {'END': end, 'SPLO': lo, 'SPLO1': lo + 1, 'SPLO2': lo + 2})
    import hazards
    assert not hazards.check(code, start), [hex(a) for a in hazards.check(code, start)]
    assert len(code) <= end - start, len(code)
    d[start - base:end - base] = code + bytes(end - start - len(code))


def patch_std(d, nm):
    base = STD_BASE
    big_start(d, base, 0x80058cdc)
    big_update(d, base, 0x80059dec)
    big_draw(d, base, 0x80059f1c)
    bracket(d, base, 0x8005e2a8)
    bracket(d, base, 0x80087430)
    t = split_table(nm)
    assert len(t) <= 0x80084994 - SPLIT
    d[SPLIT - base:SPLIT - base + len(t)] = t


def patch_vs(d):
    base = STD_BASE
    big_start(d, base, 0x8005d8b4)
    big_update(d, base, 0x8005e998)
    big_draw(d, base, 0x8005eac8)


def preview(path):
    """Both fonts' A-Z, enlarged, for checking by eye."""
    pal = {9: (150, 150, 150), 0: (255, 255, 255), 14: (40, 0, 0), 15: (60, 60, 90), 1: (60, 60, 90)}
    im = Image.new('RGB', (26 * 16 + 32, 32 + 12), pal[15])
    for k in range(26):
        g = big_cell(chr(65 + k))
        for y in range(32):
            for x in range(32):
                if g[y][x] != 15:
                    im.putpixel((k * 16 + x, y), pal[g[y][x]])
        s = small_cell(chr(65 + k))
        for y in range(8):
            for x in range(8):
                if s[y][x] == 0:
                    im.putpixel((k * 8 + x, 34 + y), (255, 255, 255))
    im.resize((im.width * 3, im.height * 3), Image.NEAREST).save(path)


if __name__ == '__main__':
    import sys
    preview(sys.argv[1])
