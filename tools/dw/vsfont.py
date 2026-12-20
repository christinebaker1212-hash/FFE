"""Memory Card Battle (VS_REL.BIN) small text in English.

VS mode draws three kinds of text with its own 8 x 8 font (STDDAT/TAISEN_F.TIM, cells of
15 columns from the top-left, white index 0 on transparent index 15), not with the game
font: the Tamer's name in each player's panel (VS 0x80058c0c), the move names in the
panel's paged info box (0x80058f6c: one 24 px page per move slot, a 22 px clip window, the
name wrapped after five glyphs onto a second row) and the Tamer names on the VS MODE card
(0x8005b3f4, two columns). Each loop read a 2-byte SJIS code per glyph, looked it up in a
216-entry code table (0x80083504: kana, full-width A-Z and 0-9, a few kanji), took the cell
from a second table (0x800836b4) and drew it at x + 8 * i.

English: font cells 0-94 hold ASCII 0x20-0x7e, proportional and condensed (the 3 px
capitals of the other redrawn small labels, pixfont.SMALL, and 3 px lower case; 6 rows
above the baseline, 1 descender row) because the info box has 44 px beside the Digimon
icon; the cell table maps i -> i. The old code table is free (only these loops read it)
and now holds vs_char, the advance table and a row table. vs_char(str, i, w, maxrow)
walks the string to glyph i and returns its cell and its pen position (row << 16 | x); a
space starts a new row when the next word would pass w and fewer than maxrow rows are
used. Each loop counts bytes, reads the cell from vs_char instead of the lookup and draws
at x + pen instead of x + 8 * i. Move names: one or two rows sit where the Japanese rows
were (+2 and +12 in the page); a name that needs three rows (most English move names are
longer than the five-kana rows) uses +1, +8 and +15.
"""
import struct
import tim
import pixfont
from asm import assemble
import hazards

BASE = 0x80052ae0
CODES = 0x80083504               # 216 x u16 SJIS codes (old), now code + tables
CODES_END = 0x800836b4
CELLS = 0x800836b4               # 216 x s16 cell numbers
ROWS = 0x80083208                # u8 y of each info-box row (move slot j: 6 + 2j + row)
FIRST, LAST = 0x20, 0x7e
MOVE_W = 44                      # info box: text x 32 .. Digimon icon x 77

LOWER = {
    'a': [2, '.##', '#.#', '#.#', '.##'],
    'b': [0, '#..', '#..', '##.', '#.#', '#.#', '##.'],
    'c': [2, '.##', '#..', '#..', '.##'],
    'd': [0, '..#', '..#', '.##', '#.#', '#.#', '.##'],
    'e': [2, '.#.', '###', '#..', '.##'],
    'f': [0, '.##', '#..', '##.', '#..', '#..', '#..'],
    'g': [2, '.##', '#.#', '#.#', '.##', '##.'],
    'h': [0, '#..', '#..', '##.', '#.#', '#.#', '#.#'],
    'i': [0, '#', '.', '#', '#', '#', '#'],
    'j': [0, '.#', '..', '.#', '.#', '.#', '.#', '#.'],
    'k': [0, '#..', '#..', '#.#', '##.', '##.', '#.#'],
    'l': [0, '#', '#', '#', '#', '#', '#'],
    'm': [2, '##.#.', '#.#.#', '#.#.#', '#.#.#'],
    'n': [2, '##.', '#.#', '#.#', '#.#'],
    'o': [2, '.#.', '#.#', '#.#', '.#.'],
    'p': [2, '##.', '#.#', '#.#', '##.', '#..'],
    'q': [2, '.##', '#.#', '#.#', '.##', '..#'],
    'r': [2, '#.#', '##.', '#..', '#..'],
    's': [2, '.##', '#..', '..#', '##.'],
    't': [1, '.#.', '###', '.#.', '.#.', '..#'],
    'u': [2, '#.#', '#.#', '#.#', '.##'],
    'v': [2, '#.#', '#.#', '#.#', '.#.'],
    'w': [2, '#...#', '#...#', '#.#.#', '.#.#.'],
    'x': [2, '#.#', '.#.', '.#.', '#.#'],
    'y': [2, '#.#', '#.#', '#.#', '.##', '##.'],
    'z': [2, '###', '..#', '#..', '###'],
}
OTHER = {
    ' ': [0, '.'],
    '!': [0, '#', '#', '#', '#', '.', '#'],
    '"': [0, '#.#', '#.#'],
    '#': [0, '.#.#.', '#####', '.#.#.', '.#.#.', '#####', '.#.#.'],
    '$': [0, '.##', '##.', '.#.', '.##', '##.', '.#.'],
    '%': [0, '#..#', '...#', '..#.', '.#..', '#...', '#..#'],
    '&': [0, '.#..', '#.#.', '.#..', '#.#.', '#..#', '.##.'],
    '(': [0, '.#', '#.', '#.', '#.', '#.', '.#'],
    ')': [0, '#.', '.#', '.#', '.#', '.#', '#.'],
    '*': [1, '#.#', '.#.', '#.#'],
    '+': [1, '...', '.#.', '###', '.#.'],
    ',': [5, '#', '#'],
    '/': [0, '..#', '..#', '.#.', '.#.', '#..', '#..'],
    ':': [2, '#', '.', '.', '#'],
    ';': [2, '#', '.', '.', '#', '#'],
    '<': [1, '..#', '.#.', '#..', '.#.', '..#'],
    '=': [2, '###', '...', '###'],
    '>': [1, '#..', '.#.', '..#', '.#.', '#..'],
    '?': [0, '##.', '..#', '.#.', '.#.', '...', '.#.'],
    '@': [0, '.##.', '#..#', '#.##', '#.##', '#...', '.###'],
    '[': [0, '##', '#.', '#.', '#.', '#.', '##'],
    '\\': [0, '#..', '#..', '.#.', '.#.', '..#', '..#'],
    ']': [0, '##', '.#', '.#', '.#', '.#', '##'],
    '^': [0, '.#.', '#.#'],
    '_': [6, '###'],
    '`': [0, '#.', '.#'],
    '{': [0, '.##', '.#.', '#..', '.#.', '.#.', '.##'],
    '|': [0, '#', '#', '#', '#', '#', '#', '#'],
    '}': [0, '##.', '.#.', '..#', '.#.', '.#.', '##.'],
    '~': [2, '.#.#', '#.#.'],
}


def glyph(c):
    """-> (rows of 8 strings, width)."""
    if c in LOWER:
        top, rows = LOWER[c][0], LOWER[c][1:]
    elif c in pixfont.SMALL and c != ' ':
        top, rows = 0, list(pixfont.SMALL[c])
    else:
        top, rows = OTHER[c][0], OTHER[c][1:]
    w = len(rows[0])
    out = ['.' * w] * 8
    for i, r in enumerate(rows):
        out[top + i] = r
    assert all(set(r) <= set('.') for r in out[7:]), c          # row 7 stays empty
    return out, w


def advance(c):
    return glyph(c)[1] + 1


def wrap(s, w, maxrow=2):
    """Row widths of s as vs_char lays it out (without the trailing gap)."""
    rows = [0]
    for k, c in enumerate(s):
        if c == ' ' and len(rows) <= maxrow:
            nxt = s[k + 1:].split(' ')[0]
            if rows[-1] + advance(' ') + sum(advance(x) for x in nxt) > w + 1:
                rows.append(0)
                continue
        rows[-1] += advance(c)
    return [r - 1 if r else 0 for r in rows]


# ---------------------------------------------------------------- TAISEN_F labels
# Screen titles (124 x 14 quads, CLUT row 1 orange / row 2 blue): 11-row capitals with 2 px
# strokes; each row of the fill takes the index the kana used on that row (a top-to-bottom
# gradient e e d d c c b b a a 9), 1 px outline in index 1.
BIG = {
    'A': ['.####.', '######', '##..##', '##..##', '##..##', '######', '######', '##..##',
          '##..##', '##..##', '##..##'],
    'B': ['#####.', '######', '##..##', '##..##', '#####.', '#####.', '##..##', '##..##',
          '##..##', '######', '#####.'],
    'C': ['.#####', '######', '##....', '##....', '##....', '##....', '##....', '##....',
          '##....', '######', '.#####'],
    'D': ['#####.', '######', '##..##', '##..##', '##..##', '##..##', '##..##', '##..##',
          '##..##', '######', '#####.'],
    'E': ['#####', '#####', '##...', '##...', '####.', '####.', '##...', '##...', '##...',
          '#####', '#####'],
    'G': ['.#####', '######', '##....', '##....', '##.###', '##.###', '##..##', '##..##',
          '##..##', '######', '.#####'],
    'L': ['##...', '##...', '##...', '##...', '##...', '##...', '##...', '##...', '##...',
          '#####', '#####'],
    'M': ['##....##', '###..###', '########', '##.##.##', '##.##.##', '##....##', '##....##',
          '##....##', '##....##', '##....##', '##....##'],
    'O': ['.####.', '######', '##..##', '##..##', '##..##', '##..##', '##..##', '##..##',
          '##..##', '######', '.####.'],
    'S': ['.#####', '######', '##....', '##....', '#####.', '.#####', '....##', '....##',
          '....##', '######', '#####.'],
    'T': ['######', '######', '..##..', '..##..', '..##..', '..##..', '..##..', '..##..',
          '..##..', '..##..', '..##..'],
    ' ': ['...'] * 11,
}
GRADIENT = [0xe, 0xe, 0xd, 0xd, 0xc, 0xc, 0xb, 0xb, 0xa, 0xa, 0x9]
TITLES = [((120, 0), 'BATTLE MODE SELECT'), ((120, 14), 'STAGE SELECT')]
TITLE_W = 124
# Stage labels (two 12-row lines in 52 x 24 blocks, CLUT rows 3/4) and battle-mode labels
# (rows 245-255 under "1 vs 1" in 52 x 23 blocks, rows 12/13): pixfont.SMALL capitals with
# a 1 px outline in index 1, each in the fill index the kana used.
STAGES = [((120, 52, 52), ('DIGIMON', 'COLISEUM')),
          ((120, 28, 52), ('BEETLEWOOD', 'COLISEUM')),
          ((172, 28, 47), ('EXTRA', 'COLISEUM'))]      # x 219 keeps its index-5 line
MODES = [(0, 'SINGLE BATTLE'), (52, 'TEAM BATTLE'), (104, 'TEAM BATTLE')]
MODE_Y, MODE_W = 245, 52
AROUND = [(dx, dy) for dy in (-1, 0, 1) for dx in (-1, 0, 1) if dx or dy]


def _rows(text, font, gap):
    rows = [''] * len(font['A'])
    for i, c in enumerate(text):
        for y, r in enumerate(font[c]):
            rows[y] += r + ('.' * gap if i < len(text) - 1 else '')
    return rows


def _draw(idx, x, y, rows, fill):
    """rows: '#' cells; fill(row) -> index. Outline index 1 around them."""
    for dy, r in enumerate(rows):
        for dx, c in enumerate(r):
            if c == '#':
                for sx, sy in AROUND:
                    if idx[y + dy + sy][x + dx + sx] == 15:
                        idx[y + dy + sy][x + dx + sx] = 1
    for dy, r in enumerate(rows):
        for dx, c in enumerate(r):
            if c == '#':
                idx[y + dy][x + dx] = fill(dy)


def _fill_of(idx, x0, y0, x1, y1):
    from collections import Counter
    n = Counter(idx[y][x] for y in range(y0, y1) for x in range(x0, x1))
    return [v for v, _ in n.most_common() if v not in (1, 2, 5, 15)][0]


def labels(idx):
    for (x0, y0), text in TITLES:
        for y in range(y0, y0 + 14):
            idx[y][x0:x0 + TITLE_W] = [15] * TITLE_W
        rows = _rows(text, BIG, 1)
        _draw(idx, x0 + (TITLE_W - len(rows[0])) // 2, y0 + 1, rows, lambda r: GRADIENT[r])
    for (x0, y0, w), lines in STAGES:
        fills = [_fill_of(idx, x0, y0 + 12 * k, x0 + w, y0 + 12 * k + 12) for k in range(2)]
        for y in range(y0, y0 + 24):
            idx[y][x0:x0 + w] = [15] * w
        for k, text in enumerate(lines):
            rows = _rows(text, pixfont.SMALL, 1)
            assert len(rows[0]) + 2 <= w, text
            _draw(idx, x0 + (w - len(rows[0])) // 2, y0 + 12 * k + 3, rows,
                 lambda r, f=fills[k]: f)
    for x0, text in MODES:
        f = _fill_of(idx, x0, MODE_Y, x0 + MODE_W, 256)
        for y in range(MODE_Y, 256):
            idx[y][x0:x0 + MODE_W] = [15] * MODE_W
        rows = _rows(text, pixfont.SMALL, 1)
        assert len(rows[0]) + 2 <= MODE_W, text
        _draw(idx, x0 + (MODE_W - len(rows[0])) // 2, MODE_Y + 3, rows, lambda r: f)


def apply_font(d):
    """d: TAISEN_F.TIM (bytearray), edited in place: cells 0-94 = ASCII 0x20-0x7e, and the
    screen titles, stage names and battle-mode names in English."""
    t = tim.Tim(d)
    idx = t.indices()
    for k in range(LAST - FIRST + 1):
        rows, w = glyph(chr(FIRST + k))
        cx, cy = k % 15 * 8, k // 15 * 8
        for y in range(8):
            idx[cy + y][cx:cx + 8] = [0 if x < w and rows[y][x] == '#' else 15 for x in range(8)]
    labels(idx)
    t.put_indices(idx)
    return d


VS_CHAR = '''
# vs_char(a0 = string, a1 = glyph index, a2 = wrap width + 1, a3 = last row allowed)
#   -> v0 = cell, v1 = row << 16 | x; uses t0-t6, t9, at only
entry:
    lui $t9, %hi({ADV})
    addiu $t9, $t9, %lo({ADV})
    move $t0, $zero                # x
    move $t1, $zero                # row
    move $t2, $zero                # k
vc_loop:
    addu $t3, $a0, $t2
    lbu $t3, 0($t3)
    addiu $at, $zero, 0x20
    bne $t3, $at, vc_place
    slt $at, $t1, $a3
    beqz $at, vc_place
    nop
    # a space with rows left: does the next word fit on this row?
    addiu $t4, $t2, 1
    lbu $t5, 0($t9)
    nop
    addu $t5, $t5, $t0
vc_word:
    addu $t6, $a0, $t4
    lbu $t6, 0($t6)
    addiu $t4, $t4, 1
    beqz $t6, vc_fits
    addiu $at, $zero, 0x20
    beq $t6, $at, vc_fits
    addu $t6, $t9, $t6
    lbu $t6, -0x20($t6)
    b vc_word
    addu $t5, $t5, $t6
vc_fits:
    slt $at, $a2, $t5
    beqz $at, vc_place
    nop
    addiu $t1, $t1, 1              # wrap: the space starts the next row at x 0, no room
    move $t0, $zero
    beq $t2, $a1, vc_done
    move $v0, $zero
    b vc_loop
    addiu $t2, $t2, 1
vc_place:
    addiu $v0, $t3, -0x20
    sltiu $at, $v0, 0x5f
    bnez $at, vc_ok
    nop
    move $v0, $zero
vc_ok:
    beq $t2, $a1, vc_done
    addu $t6, $t9, $v0
    lbu $t6, 0($t6)
    addiu $t2, $t2, 1
    b vc_loop
    addu $t0, $t0, $t6
vc_done:
    sll $v1, $t1, 16
    jr $ra
    or $v1, $v1, $t0
'''


def row_table():
    """Move slot j: 6 bytes, the y of rows 0-1 for 1-2 rows (the Japanese rows) and of rows
    0-2 for three rows; 0 pads."""
    out = b''
    for j in range(3):
        top = 72 + 24 * j
        out += bytes((top + 2, top + 12, 0, top + 1, top + 8, top + 15))
    return out


def build_code():
    """-> (blob at CODES, address of the row table)."""
    adv = bytes(advance(chr(c)) for c in range(FIRST, LAST + 1))
    n = len(assemble(VS_CHAR, CODES, {'ADV': CODES}))
    code = assemble(VS_CHAR, CODES, {'ADV': CODES + n})
    assert len(code) == n
    assert not hazards.check(code, CODES), [hex(a) for a in hazards.check(code, CODES)]
    blob = code + adv
    rows_at = CODES + len(blob)
    blob += row_table()
    assert CODES + len(blob) <= CODES_END, hex(CODES + len(blob))
    return blob, rows_at


def _get(d, a):
    return struct.unpack_from('<I', d, a - BASE)[0]


def _put(d, a, w):
    struct.pack_into('<I', d, a - BASE, w)


def _rw(d, a, old, new):
    assert _get(d, a) == old, (hex(a), hex(_get(d, a)), hex(old))
    _put(d, a, new)


def _block(d, start, end, src, first):
    """Replace [start, end) with src (assembled at start), padding with nops."""
    assert _get(d, start) == first, (hex(start), hex(_get(d, start)))
    code = assemble(src, start, {'VSC': CODES})
    assert not hazards.check(code, start), hex(start)
    assert len(code) <= end - start, (hex(start), len(code), end - start)
    o = start - BASE
    d[o:o + (end - start)] = code + bytes(end - start - len(code))


JAL_STRLEN = 0x0c024508
SRA_T9 = 0x0002c843
MOVE_T9 = 0x0040c821


def patch(d):
    """d: VS_REL.BIN (bytearray), edited in place."""
    o = CODES - BASE
    assert struct.unpack_from('<3H', d, o) == (0x82a0, 0x82a2, 0x82a4), 'VS code table moved'
    blob, rows_at = build_code()
    d[o:o + len(blob)] = blob
    d[o + len(blob):CODES_END - BASE] = bytes(CODES_END - CODES - len(blob))
    for k in range(LAST - FIRST + 1):
        struct.pack_into('<h', d, CELLS - BASE + 2 * k, k)
    # glyph counts: bytes, not 2-byte codes
    for jal in (0x80058c0c, 0x80058f6c, 0x8005b3f4):
        _rw(d, jal, JAL_STRLEN, JAL_STRLEN)
        _rw(d, jal + 8, SRA_T9, MOVE_T9)

    # 1. Tamer name (loop index 0x30, string 0x48, cell 0xa8, pen -> 0xb2)
    _block(d, 0x80058c60, 0x80058d20, '''
        lw $a0, 0x48($sp)
        lw $a1, 0x30($sp)
        jal {VSC}
        move $a3, $zero
        sh $v0, 0xa8($sp)
        andi $v1, $v1, 0xffff
        j 0x80058d20
        sh $v1, 0xb2($sp)''', 0x8fa30048)
    _rw(d, 0x80058dbc, 0x8fa20030, 0x97a200b2)       # lhu v0, 0xb2(sp)
    _rw(d, 0x80058dc4, 0x000210c0, 0)                # (was sll v0, v0, 3)

    # 2. move names (glyph 0x34 of count 0x40, slot 0x30, string 0x48, cell 0xa8, pen
    #    0xb2, row-table index 0xaa)
    _block(d, 0x80058f98, 0x80059008, '''
        lw $a0, 0x48($sp)
        lw $a1, 0x40($sp)
        addiu $a2, $zero, %d
        addiu $a3, $zero, 2
        jal {VSC}
        addiu $a1, $a1, -1             # last glyph: its row = rows used - 1
        lw $a1, 0x34($sp)
        jal {VSC}
        srl $t7, $v1, 16
        sh $v0, 0xa8($sp)
        andi $t0, $v1, 0xffff
        sh $t0, 0xb2($sp)
        srl $t1, $v1, 16
        sltiu $t7, $t7, 2
        xori $t7, $t7, 1               # 1: three rows
        sll $t8, $t7, 1
        addu $t7, $t7, $t8             # 0 or 3
        lw $v0, 0x30($sp)
        addu $t7, $t7, $t1
        sll $t8, $v0, 2
        sll $v0, $v0, 1
        addu $v0, $v0, $t8             # 6 * slot
        addu $v0, $v0, $t7
        j 0x80059008
        sh $v0, 0xaa($sp)''' % (MOVE_W + 1), 0x8fa30048)
    _block(d, 0x80059088, 0x80059130, 'j 0x80059130\nnop', 0x97a200b2)   # skip swap + lookup
    _block(d, 0x8005944c, 0x800594bc, '''
        lbu $v1, 9($s2)
        lh $v0, 0xa0($sp)
        nop
        add $v0, $v0, $v1
        addi $v0, $v0, 1
        lhu $v1, 0xb2($sp)
        nop
        add $v0, $v0, $v1
        j 0x800594bc
        sw $v0, 0x9c($sp)''', 0x8fa20034)
    # the row y comes from the new table (index 6 * slot + layout + row)
    n = 0
    for a in range(0x80059008, 0x80059500, 4):
        if _get(d, a) == 0x24423208:                 # addiu v0, v0, %lo(ROWS)
            _put(d, a, 0x24420000 | rows_at & 0xffff); n += 1
    assert n == 8 and rows_at >> 16 == 0x8008 and rows_at & 0x8000 == 0, n

    # 3. VS MODE card names (loop index 0x30, string 0x3c, cell 0x50, pen -> 0x52)
    _block(d, 0x8005b460, 0x8005b520, '''
        lw $a0, 0x3c($sp)
        lw $a1, 0x30($sp)
        jal {VSC}
        move $a3, $zero
        sh $v0, 0x50($sp)
        andi $v1, $v1, 0xffff
        j 0x8005b520
        sh $v1, 0x52($sp)''', 0x8fa3003c)
    for a in (0x8005b5b8, 0x8005b614):
        _rw(d, a, 0x8fa20030, 0x97a20052)            # lhu v0, 0x52(sp)
        _rw(d, a + 8, 0x000210c0, 0)
    return d
