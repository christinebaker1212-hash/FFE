"""English text entry for names, introductions, quotes and story messages.

The original asks for a kana or letter and then opens a list of variants (small
kana, voiced kana, kanji) to choose from, and stores two bytes per character.
Here one page holds A-Z, a-z, 0-9 and the usual punctuation, one press enters a
letter as it is shown, and text is stored as one byte per character in the same
16- and 32-byte fields. A name can therefore have 15 characters instead of 8 and
a line 31 instead of 16 (the last byte of a field stays 0, because the game draws
the fields straight from the character data).

  Circle enter   Square erase   Triangle space   Cross jump to OK
  L1/R1 move the text cursor    L2/R2 letters / symbols page

Text written with the original disc (full-width letters) is converted when it is
opened for editing; it is still drawn correctly everywhere else.
"""
import struct

import asm_render
from asm_moves import _expand

# free once this module replaces them: (first, end)
HANDLER = (0x8003F09C, 0x8003F58C)
DISPLAY = (0x80042208, 0x80042588)
VARIANT_LIST = (0x800479D0, 0x80047BC0)     # built the list of variants
SPRITE_KANA = (0x80021C34, 0x80021CE0)      # drew the kana page's gaps
DATA = (0x800635DC, 0x80063A14)             # variant, kana and kanji tables
CELLS = (0x8006290C, 0x80062B24)            # letter and variant cursor lists
KANA_CELLS = (0x8006280C, 0x8006290C)
GRIDS = (0x800158A8, 0x800159A8)
REPLACED = [HANDLER, DISPLAY, VARIANT_LIST, SPRITE_KANA, DATA, CELLS, KANA_CELLS, GRIDS]

PAGES = [
    'ABCDEFGHIJKLM123'
    'NOPQRSTUVWXYZ456'
    'abcdefghijklm789'
    'nopqrstuvwxyz0.,'
    "!?'-&/:() ",
    # ` { } | \ hold a star, triangle, inverted triangle, square and filled square
    '@#$%&*+=<>()[]"\''
    '-_/:;.,!?^~`{}|\\'
    '                '
    '                '
    '          ']
KEYS = 74
CANCEL, OK = 74, 75
BUFFER = 0x800B6BA8
PREFIX = 0x80014470          # memory-card title, full-width, ends in 0


def cell(x, y, w, h):
    return x | y << 6 | w << 11 | h << 17


FUNCS = {}

# s4 = editor object, s3 = redraw counter; leaves s1 = cursor list, s7 = 1 cancel / 2 OK
FUNCS['handler'] = """
    lw $s1, 0x60($s4)
    move $s7, $zero
    la $s6, {BUFFER}
    lw $t0, 0x6c($s4)
    lw $t1, 0x68($s4)
    addiu $t0, $t0, -1
    sll $t0, $t0, 5
    sll $t1, $t1, 1
    addu $s2, $t0, $t1
    lw $s0, 0x74($s4)
    lwg $s5, {REPEAT}
    andi $v0, $s5, 4
    beq $v0, $zero, eh1
    andi $v0, $s5, 8
    jal back1
    li $a0, 1
    b ehmove
    nop
eh1:
    beq $v0, $zero, eh2
    andi $v0, $s5, 3
    jal fwd1
    li $a0, 1
ehmove:
    jal {SOUND}
    li $a0, 1
    b ehend
    nop
eh2:
    beq $v0, $zero, eh3
    andi $v0, $s5, 0x80
    lw $v0, 0x5c($s4)
    nop
    xori $v0, $v0, 1
    sw $v0, 0x5c($s4)
    addiu $s3, $s3, 1
    b ehmove
    nop
eh3:
    beq $v0, $zero, eh4
    andi $v0, $s5, 0x10
    addu $t0, $s6, $s0
    lbu $v0, 0($t0)
    li $t1, 0x20
    bne $v0, $t1, eh3b
    nop
    beq $s0, $zero, eh3c
    nop
    jal back1
    nop
eh3b:
    addu $t0, $s6, $s0
    li $t1, 0x20
    sb $t1, 0($t0)
eh3c:
    addiu $s3, $s3, 1
    jal {SOUND}
    li $a0, 3
    b ehend
    nop
eh4:
    beq $v0, $zero, eh5
    li $a2, 0x20
    b ehput
    nop
eh5:
    lwg $v1, {PRESSED}
    lw $a0, 0($s1)
    andi $v0, $v1, 0x40
    beq $v0, $zero, eh6
    andi $v0, $v1, 0x20
    lw $v0, 4($s1)
    nop
    addiu $v0, $v0, -1
    sw $v0, 0($s1)
    b ehmove
    nop
eh6:
    beq $v0, $zero, ehend
    li $v0, {CANCEL}
    beq $a0, $v0, ehend
    li $s7, 1
    move $s7, $zero
    li $v0, {OK}
    beq $a0, $v0, ehok
    lw $t0, 0x5c($s4)
    la $t1, PAGES
    beq $t0, $zero, eh7
    addu $t1, $t1, $a0
    addiu $t1, $t1, {KEYS}
eh7:
    lbu $a2, 0($t1)
ehput:
    addu $t0, $s6, $s0
    sb $a2, 0($t0)
    addiu $s3, $s3, 1
    addiu $t1, $s2, -2
    slt $t1, $s0, $t1
    beq $t1, $zero, ehsnd
    nop
    jal fwd1
    nop
ehsnd:
    jal {SOUND}
    li $a0, 2
    b ehend
    nop
ehok:
    jal trim
    li $s7, 2
ehend:
    j {HANDLER_END}
    sw $s0, 0x74($s4)
"""

# move the text cursor s0 (length s2), skipping the unused last byte of each line
FUNCS['back1'] = """
    addiu $s0, $s0, -1
    bgez $s0, bk1
    andi $t0, $s0, 0x1f
    addiu $s0, $s2, -2
bk1:
    li $t1, 0x1f
    bne $t0, $t1, bk2
    nop
    addiu $s0, $s0, -1
bk2:
    slt $t1, $s0, $s2
    jr $ra
    nop
"""
FUNCS['fwd1'] = """
    addiu $s0, $s0, 1
    andi $t0, $s0, 0x1f
    li $t1, 0x1f
    bne $t0, $t1, fw1
    nop
    addiu $s0, $s0, 1
fw1:
    addiu $t0, $s2, -1
    slt $t0, $s0, $t0
    bne $t0, $zero, fw2
    nop
    move $s0, $zero
fw2:
    jr $ra
    nop
"""

# spaces at the end of every line of the buffer (s6, s2 bytes) become 0
FUNCS['trim'] = """
    move $t0, $zero
tr1:
    subu $t1, $s2, $t0
    sltiu $t2, $t1, 33
    bne $t2, $zero, tr2
    addu $t3, $s6, $t0
    li $t1, 32
tr2:
    addu $t1, $t3, $t1
    addiu $t1, $t1, -1
    sb $zero, 0($t1)
tr3:
    beq $t1, $t3, tr4
    addiu $t1, $t1, -1
    lbu $t2, 0($t1)
    li $t4, 0x20
    bne $t2, $t4, tr4
    nop
    b tr3
    sb $zero, 0($t1)
tr4:
    addiu $t0, $t0, 32
    slt $t1, $t0, $s2
    bne $t1, $zero, tr1
    nop
    jr $ra
    nop
"""

# opening the page: the text was copied to the buffer (s0); s4 = editor object
FUNCS['open'] = """
    sw $zero, 0x5c($s4)
    la $t0, {CELLS}
    sw $zero, 0($t0)
    lw $t0, 0x6c($s4)
    lw $t1, 0x68($s4)
    addiu $t0, $t0, -1
    sll $t0, $t0, 5
    sll $t1, $t1, 1
    addu $t9, $t0, $t1
    move $t8, $zero
    move $t7, $zero
op1:
    addu $a0, $s0, $t8
    move $a1, $a0
    subu $a2, $t9, $t8
    sltiu $v0, $a2, 33
    bne $v0, $zero, op2
    nop
    li $a2, 32
op2:
    addu $a2, $a0, $a2
op3:
    slt $v0, $a0, $a2
    beq $v0, $zero, op8
    lbu $v1, 0($a0)
    addiu $a0, $a0, 1
    beq $v1, $zero, op8
    sltiu $v0, $v1, 0x80
    bne $v0, $zero, op7
    nop
    lbu $t0, 0($a0)
    addiu $a0, $a0, 1
    li $t1, 0x82
    bne $v1, $t1, op6
    li $v1, 0x20
    sltiu $t1, $t0, 0x81
    beq $t1, $zero, op5
    addiu $v1, $t0, -0x20
    b op7
    addiu $v1, $t0, -0x1f
op5:
    sltiu $t1, $t0, 0x9b
    bne $t1, $zero, op7
    nop
    li $v1, 0x20
op6:
op7:
    sb $v1, 0($a1)
    addiu $a1, $a1, 1
    li $t1, 0x20
    beq $v1, $t1, op3
    nop
    subu $t7, $a1, $s0
    b op3
    nop
op8:
    slt $v0, $a1, $a2
    beq $v0, $zero, op9
    li $t1, 0x20
    sb $t1, 0($a1)
    b op8
    addiu $a1, $a1, 1
op9:
    addiu $t8, $t8, 32
    slt $v0, $t8, $t9
    bne $v0, $zero, op1
    nop
    addiu $t0, $t9, -2
    slt $v0, $t7, $t0
    bne $v0, $zero, op10
    nop
    move $t7, $t0
op10:
    sw $t7, 0x74($s4)
    j 0x80041258
    nop
"""

# text of the page: the edited lines at y 0/16/32 (one 8-pixel cell per
# character, so that the cursor fits), five rows of keys from y 0x30
FUNCS['display'] = """
    la $v0, {CELLS}
    sw $v0, 0x60($s4)
    la $s1, {BUFFER}
    move $s0, $zero
    move $s2, $zero
ed1:
    lw $v0, 0x6c($s4)
    addiu $a0, $sp, 0x20
    slt $v0, $s0, $v0
    bne $v0, $zero, ed2
    sb $zero, 1($a0)
    b ed4
    sb $zero, 0($a0)
ed2:
    li $t0, 3
    sb $t0, 0($a0)
    li $t1, 32
    lw $a3, 0x68($s4)
    li $t3, 0x20
    sll $a3, $a3, 1
    slt $t2, $a3, $t1
    beq $t2, $zero, ed3
    move $t0, $a0
    move $t1, $a3
ed3:
    lbu $v0, 0($s1)
    addiu $s1, $s1, 1
    addiu $t0, $t0, 1
    beq $v0, $t3, ed3b
    sb $v0, 0($t0)
    li $s2, 1
ed3b:
    addiu $t1, $t1, -1
    bne $t1, $zero, ed3
    nop
    sb $zero, 0($t0)
ed4:
    li $a1, 0x380
    sll $a2, $s0, 4
    jal {RENDER}
    li $a3, 0x20
    addiu $s0, $s0, 1
    sltiu $v0, $s0, 3
    bne $v0, $zero, ed1
    nop
    lw $v0, 0x70($s4)
    lui $v1, 1
    and $v0, $v0, $v1
    or $s2, $s2, $v0
    lw $v1, 0x60($s4)
    li $v0, {OK}
    beq $s2, $zero, ed5
    nop
    addiu $v0, $v0, 1
ed5:
    sw $v0, 4($v1)
    lw $v0, 0x5c($s4)
    la $s1, PAGES
    beq $v0, $zero, ed6
    move $s0, $zero
    addiu $s1, $s1, {KEYS}
ed6:
    addiu $a0, $sp, 0x20
    move $t0, $a0
    li $t1, 0x10
    li $t2, 0x20
    li $t4, 0x20
    li $t5, 4
    bne $s0, $t5, ed7
    nop
    li $t2, 0x1a
ed7:
    sb $t1, 0($t0)
    sb $t4, 1($t0)
    sb $t4, 2($t0)
    lbu $v0, 0($s1)
    addiu $s1, $s1, 1
    sb $v0, 3($t0)
    addiu $t1, $t1, 1
    bne $t1, $t2, ed7
    addiu $t0, $t0, 4
    bne $s0, $t5, ed9
    sb $zero, 0($t0)
    la $t1, TAIL
    bne $s2, $zero, ed8
    nop
    la $t1, TAIL0
ed8:
    lbu $v0, 0($t1)
    addiu $t1, $t1, 1
    sb $v0, 0($t0)
    bne $v0, $zero, ed8
    addiu $t0, $t0, 1
ed9:
    li $a1, 0x380
    addiu $a2, $s0, 3
    sll $a2, $a2, 4
    jal {RENDER}
    li $a3, 0x20
    addiu $s0, $s0, 1
    sltiu $v0, $s0, 5
    bne $v0, $zero, ed6
    nop
    j 0x80042bf8
    nop
"""

# title of the memory-card file, drawn by the BIOS: a0 = to (64 bytes), a2 = name
FUNCS['title'] = """
    la $t0, {PREFIX}
ti1:
    lbu $v0, 0($t0)
    addiu $t0, $t0, 1
    beq $v0, $zero, ti2
    nop
    sb $v0, 0($a0)
    b ti1
    addiu $a0, $a0, 1
ti2:
    lbu $v0, 0($a2)
    addiu $a2, $a2, 1
    beq $v0, $zero, ti4
    sltiu $t1, $v0, 0x80
    beq $t1, $zero, ti3
    lbu $v1, 0($a2)
    addiu $a2, $a2, -1
    sll $v0, $v0, 1
    la $t0, WIDE
    addu $t0, $t0, $v0
    lbu $v0, -0x40($t0)
    lbu $v1, -0x3f($t0)
ti3:
    sb $v0, 0($a0)
    sb $v1, 1($a0)
    addiu $a0, $a0, 2
    b ti2
    addiu $a2, $a2, 1
ti4:
    jr $ra
    sb $zero, 0($a0)
"""

FUNCS['boxwidth'] = """
    addiu $v0, $v0, -8
    sh $v0, 0x290($sp)
    j 0x80021bb4
    nop
"""


def wide():
    """Full-width Shift-JIS for codes 0x20-0x7F (0x7F and the drawn symbols: their look-alikes)."""
    look = {'`': '★', '{': '△', '}': '▽', '|': '□', '\\': '■', '\x7f': '●', "'": '’', '"': '”', '-': '－', '~': '～'}
    out = b''
    for c in range(0x20, 0x80):
        ch = chr(c)
        w = look.get(ch) or ('　' if ch == ' ' else chr(c + 0xFEE0))
        out += w.encode('cp932')
    assert len(out) == 192
    return out


def build():
    """[(address, bytes)] to write into the EXE."""
    const = dict(BUFFER=BUFFER, REPEAT=0x8006A1A0, PRESSED=0x8006A110, SOUND=0x80017AD0,
                 HANDLER_END=HANDLER[1], CELLS=CELLS[0], CANCEL=CANCEL, OK=OK, KEYS=KEYS,
                 RENDER=asm_render.ORIG, PREFIX=PREFIX)
    src = {k: v.format(**const) for k, v in FUNCS.items()}
    assert [len(p) for p in PAGES] == [KEYS, KEYS]
    tabs = {'PAGES': ''.join(PAGES).encode(), 'WIDE': wide(),
            'TAIL': b'\x1a     Cancel\x1e     OK\0', 'TAIL0': b'\x1a     Cancel\0'}
    dummy = {k: 0x80030000 for k in list(src) + list(tabs)}
    size = {k: len(asm_render.assemble(_expand(v, dummy), 0x80030000)) for k, v in src.items()}
    size.update({k: (len(v) + 3) // 4 * 4 for k, v in tabs.items()})
    n_cells = KEYS + 2
    room = [list(r) for r in (HANDLER, DISPLAY, VARIANT_LIST, DATA)]
    at = {}
    for k, r in (('handler', room[0]), ('display', room[1])):
        at[k] = r[0]
        r[0] += size[k]
        assert r[0] <= r[1], k
    for k in sorted((k for k in size if k not in at), key=lambda k: -size[k]):
        r = next(r for r in room if r[1] - r[0] >= size[k])
        at[k] = r[0]
        r[0] += size[k]
    out = [(a, bytes(b - a)) for a, b in REPLACED if (a, b) != SPRITE_KANA]
    for k, v in src.items():
        code = asm_render.assemble(_expand(v, at), at[k])
        assert len(code) == size[k], k
        bad = asm_render.load_hazards(code, at[k])
        assert not bad, (k, [(hex(a), hex(b), t) for a, b, t in bad])
        out.append((at[k], code))
    out += [(at[k], v) for k, v in tabs.items()]
    cells = [cell(4 + 2 * (i % 16), 11 + 2 * (i // 16), 2, 2) for i in range(KEYS)]
    cells += [cell(25, 19, 5, 2), cell(32, 19, 5, 2)]
    out.append((CELLS[0], struct.pack('<%dI' % (n_cells + 2), 0, KEYS + 1, *cells)))

    def patch(a, text):
        out.append((a, asm_render.assemble('.set noreorder\n.set noat\n' + text, a)))
    patch(0x80040DCC, """
        lui $a0, 0x8007
        lw $a0, -0x5eec($a0)
        nop
        nop
        jal 0x800468b0
        nop
        lui $a0, 0x8007
        addiu $a0, $a0, -0x610c
        addiu $a1, $zero, 0x380
        addiu $a2, $zero, 0xf0
        jal 0x8004767c
        addiu $a3, $zero, 0x20
        j %d
        nop
        nop
        nop""" % at['open'])
    # sprites: box one cell narrower and centred, always one block of keys,
    # 8-pixel text cursor with 32 characters per line
    patch(0x80021B68, 'addiu $fp, $zero, 0xa4')
    patch(0x80021BAC, 'j %d\nsll $v0, $v0, 4' % at['boxwidth'])
    patch(0x80021C2C, 'j 0x80021ce0')
    patch(0x80021D64, 'andi $s0, $s1, 0x1f\nsll $s0, $s0, 3')
    patch(0x80021D70, 'sra $s1, $s1, 5')
    patch(0x80021D7C, 'addiu $s2, $s0, 8')
    patch(0x80044248, 'jal %d' % at['title'])
    build.free = [(a, b) for a, b in room if a != DATA[0]]     # DATA: variables of training.py
    print('text entry: free', [(hex(a), b - a) for a, b in room])
    build.at, build.room = at, room
    return out
