"""More command slots for created characters.

The original editor stores 22 moves per character: 3 specials, 1 super and, for
each attack button, standing (neutral, forward), crouching (neutral, down-forward)
and air (neutral, down). This module replaces the editor pages, their sprites and
the code that builds the fight command table, and adds 16 slots:

  slot  0- 2  special 1-3     (1) (2) (3), the move's own motion
        3     super 1         SP, the move's own motion
        4- 9  standing        per button: neutral, forward
       10-15  crouching       per button: neutral, down-forward
       16-21  air             per button: neutral, down
       22-23  special 4-5     down back SP  /  down down SP
       24-26  standing back   per button
       27-29  crouching down-back
       30-31  super 2-3       down fwd down fwd (1) / (2)
       32-34  air forward
       35-37  air back

Slots 0-21 keep their bytes (character + 0xB14 + slot). The new ones are packed
into bits the original leaves at zero, so the character and save sizes do not
change and an old save simply has the new slots empty: bits 0-2 of new slot n are
bits 5-7 of byte 0xB14 + n; bits 3-4 are bits 2n, 2n+1 (n < 8) or bit n+8 (n >= 8,
values up to 15) of the settings word at 0xA20, whose bits 26-31 are the settings.

Everything lives in the space of the (very repetitive) code it replaces.
"""
import re
import struct

import asm_render

# code regions that become free: (first, end)
SETUP = (0x8002C170, 0x8002C7E8)      # character -> fight command table
HANDLER = (0x8003E95C, 0x8003F09C)    # input on the Moves 1/2/3 and Y pages
DISPLAY = (0x80041C4C, 0x80042208)    # their text
SPRITES = (0x80021DF4, 0x80022564)    # their sprites
TAIL = 840                            # left free at the end of each for training.py
CURSOR = 0x800411E8                   # cursor cell -> cursor box

RENDER = asm_render.ORIG
SOUND = 0x80017AD0
SPRITE = 0x80057A90
PREVIEW = 0x8003A660
SETBTN = 0x8002BD80
TABLE = 0x80085710        # fight command table, 0xF00 per player
MOVES = 0x8005FF6C        # per body: 84 x (name pointer, attribute icons)
PRESSED, REPEAT = 0x8006A110, 0x8006A1A0
UNDO = 0x8006C888
ACTION = 0x8006A0F8
VIEW = 0x80069DAC
EDITOR = 0x8006A180
RAWMOVES = 0x8006A78C     # player 0's command table as loaded from the disc
CHAR_LEN = 0xF2C

MLIST, YLIST, LISTS_END = 0x80062794, 0x800627C4, 0x8006280C

ST, CR, AIR, SPC, SUP = range(5)
# max value, move-name index base, action base, left/right step, posture, table record base
KINDS = [(20, -1, 0x4F, 10, 0, 0), (20, 0x13, 0x63, 10, 1, 0), (12, 0x27, 0x77, 6, 2, 0),
         (24, 0x33, 0x83, 8, 0, 7), (8, 0x4B, 0x9B, 2, 0, -1)]
# page cells: (first slot, step per button, kind)
MCELLS = [(4, 2, ST), (5, 2, ST), (24, 1, ST), (10, 2, CR), (11, 2, CR), (27, 1, CR),
          (16, 2, AIR), (32, 1, AIR), (35, 1, AIR), (17, 2, AIR)]
YCELLS = [(0, 0, SPC), (1, 0, SPC), (2, 0, SPC), (22, 0, SPC), (23, 0, SPC),
          (3, 0, SUP), (30, 0, SUP), (31, 0, SUP)]
# where each Moves cell goes in its button's group of five fight records
# (forward, down-forward, down, back, neutral): record * 64 + posture halfword
FWD, DFWD, DOWN, BACK, NEUT = (64 * i for i in range(5))
OFFS = [NEUT + 2, FWD + 2, BACK + 2, NEUT + 6, DFWD + 6, BACK + 6, NEUT, FWD, BACK, DOWN]
B1, B2, B3, SP = 0x40, 0x80, 0x20, 0x10
BUTTONS = [B1, B2, B3]
MOTIONS = {'M4': [0x3004, 0x3006, 0x2000 | SP],
           'M5': [0x3004, 0x3001, 0x3004, 0x2000 | SP],
           'S2': [0x3004, 0x3002, 0x3004, 0x3002, 0x2000 | B1],
           'S3': [0x3004, 0x3002, 0x3004, 0x3002, 0x2000 | B2]}
# per Y cell: button mask to put in the move's own motion (0 = leave), fixed motion,
# button icon shown in the "Command:" line
YCMD = [(B1, None, 0), (B2, None, 1), (B3, None, 2), (0, 'M4', 3), (0, 'M5', 3),
        (0, None, 3), (0, 'S2', 0), (0, 'S3', 1)]

# --- page layout, shared with graphics.py (frame coordinates; screen y = +8) ---
FRAME_DY = 8
DESC_DY = 8                       # the top of the description panel moves down by this much
DESC_Y, ATTR_Y = 0xAF, 0xC0       # screen y of its text line and of the icons below
ROW_M, ROW_Y, TOP = 17, 13, 41    # row pitch and first row
FIELD_L, FIELD_R, FIELD_Y = (71, 97), (201, 95), (94, 202)     # x, width


def cell_box(page, i):
    """Value field of cell i in frame coordinates: x, y, w, h."""
    if page == 'Y':
        return (FIELD_Y[0], TOP + ROW_Y * i, FIELD_Y[1], ROW_Y - 1)
    col, row = (FIELD_L, i) if i < 6 else (FIELD_R, i - 6)
    return (col[0], TOP + ROW_M * row, col[1], ROW_M - 1)


def tables(strings):
    t = {}
    t['KIND'] = b''.join(struct.pack('<BbBBBbxx', *k) for k in KINDS)
    t['MCELL'] = b''.join(struct.pack('<BBBx', *c) for c in MCELLS)
    t['YCELL'] = b''.join(struct.pack('<BBBx', *c) for c in YCELLS)
    t['OFFS'] = struct.pack('<10H', *OFFS)
    t['BTN'] = struct.pack('<3H', *BUTTONS) + bytes(2)
    mot, at = b'', {}
    for k, v in MOTIONS.items():
        at[k] = len(mot) + 1
        mot += struct.pack('<%dH' % (len(v) + 1), *v, 0)
    t['MOT'] = mot + bytes(-len(mot) % 4)
    # button mask, offset of the fixed motion in MOT + 1 (0 = none), icon
    t['YCMD'] = b''.join(struct.pack('<BBBx', b, at[m] if m else 0, i) for b, m, i in YCMD)
    t['SETT'] = bytes([26, 26, 27, 27, 28, 29, 29, 29, 30, 0, 0, 0])
    for name, page, n in (('MPOS', 'M', 10), ('YPOS', 'Y', 8)):
        t[name] = b''.join(struct.pack('<4B', x, y + FRAME_DY, w, h)
                           for x, y, w, h in (cell_box(page, i) for i in range(n)))
    t['STR'] = struct.pack('<4I', *(strings[k] for k in ('unregistered', 'command', 'yarou', 'super')))
    return t


def cell(x, y, w, h):
    return x | y << 6 | w << 11 | h << 17


def cursor_lists():
    m = [cell(2, 4 + 2 * i, 12, 2) for i in range(6)] + [cell(20, 4 + 2 * i, 12, 2) for i in range(4)]
    y = [cell(8, 4 + 2 * i, 24, 2) for i in range(8)]
    a = struct.pack('<12I', 0, len(m), *m)
    b = struct.pack('<10I', 0, len(y), *y)
    assert MLIST + len(a) == YLIST and YLIST + len(b) <= LISTS_END
    return a + b + bytes(LISTS_END - YLIST - len(b))


# --------------------------------------------------------------------------
FUNCS = {}

# v0 = cellinfo(a0 = page 9..12, a1 = cell): v0 = slot, v1 = kind record
FUNCS['cellinfo'] = """
    li $t1, 12
    la $t0, MCELL
    bne $a0, $t1, ci1
    sll $t2, $a1, 2
    la $t0, YCELL
ci1:
    addu $t0, $t0, $t2
    lbu $t1, 1($t0)
    addiu $a0, $a0, -9
    mult $a0, $t1
    lbu $v1, 2($t0)
    lbu $v0, 0($t0)
    la $t0, KIND
    sll $v1, $v1, 3
    addu $v1, $v1, $t0
    mflo $t1
    jr $ra
    addu $v0, $v0, $t1
"""

# v0 = slotget(a0 = character, a1 = slot)
FUNCS['slotget'] = """
    addu $t0, $a0, $a1
    sltiu $t1, $a1, 22
    beq $t1, $zero, sg1
    nop
    lbu $v0, 0xb14($t0)
    jr $ra
    andi $v0, $v0, 0x1f
sg1:
    lbu $v0, 0xafe($t0)
    lw $v1, 0xa20($a0)
    addiu $t1, $a1, -22
    sltiu $t2, $t1, 8
    beq $t2, $zero, sg2
    srl $v0, $v0, 5
    sll $t1, $t1, 1
    srlv $v1, $v1, $t1
    b sg3
    andi $v1, $v1, 3
sg2:
    addiu $t1, $t1, 8
    srlv $v1, $v1, $t1
    andi $v1, $v1, 1
sg3:
    sll $v1, $v1, 3
    jr $ra
    or $v0, $v0, $v1
"""

# slotset(a0 = character, a1 = slot, a2 = value)
FUNCS['slotset'] = """
    addu $t0, $a0, $a1
    sltiu $t1, $a1, 22
    beq $t1, $zero, ss1
    nop
    lbu $v0, 0xb14($t0)
    nop
    andi $v0, $v0, 0xe0
    or $v0, $v0, $a2
    jr $ra
    sb $v0, 0xb14($t0)
ss1:
    lbu $v0, 0xafe($t0)
    sll $v1, $a2, 5
    andi $v0, $v0, 0x1f
    or $v0, $v0, $v1
    sb $v0, 0xafe($t0)
    lw $v1, 0xa20($a0)
    srl $a2, $a2, 3
    addiu $t1, $a1, -22
    sltiu $t2, $t1, 8
    beq $t2, $zero, ss2
    li $t3, 1
    sll $t1, $t1, 1
    b ss3
    li $t3, 3
ss2:
    addiu $t1, $t1, 8
ss3:
    sllv $t3, $t3, $t1
    nor $t3, $t3, $zero
    and $v1, $v1, $t3
    sllv $a2, $a2, $t1
    or $v1, $v1, $a2
    jr $ra
    sw $v1, 0xa20($a0)
"""

# v0 = name of a move, v1 = its table entry (a0 = character, a1 = value, a2 = kind record)
FUNCS['movename'] = """
    bne $a1, $zero, mn1
    move $v1, $zero
    la $t0, STR
    lw $v0, 0($t0)
    jr $ra
    nop
mn1:
    lb $t0, 1($a2)
    lbu $t1, 0xb2b($a0)
    addu $t0, $t0, $a1
    sll $v1, $t0, 1
    addu $v1, $v1, $t0
    sll $v1, $v1, 2
    sll $t0, $t1, 6
    subu $t0, $t0, $t1
    sll $t0, $t0, 4
    addu $v1, $v1, $t0
    la $t0, {MOVES}
    addu $v1, $v1, $t0
    lw $v0, 0($v1)
    jr $ra
    nop
"""

# copywords(a0 = to, a1 = from, a2 = bytes)
FUNCS['copywords'] = """
cw1:
    lw $v0, 0($a1)
    addiu $a1, $a1, 4
    addiu $a2, $a2, -4
    sw $v0, 0($a0)
    bne $a2, $zero, cw1
    addiu $a0, $a0, 4
    jr $ra
    nop
"""

# setmotion(a0 = fight record, t0 = YCMD motion offset)
FUNCS['setmotion'] = """
    la $t1, MOT
    addu $t1, $t1, $t0
    addiu $t1, $t1, -1
    li $t2, 10
sm1:
    lhu $t0, 0($t1)
    addiu $t2, $t2, -1
    sh $t0, 0x14($a0)
    beq $t0, $zero, sm2
    addiu $a0, $a0, 2
    addiu $t1, $t1, 2
sm2:
    bne $t2, $zero, sm1
    nop
    jr $ra
    nop
"""

# --- fight set-up: s2 = fighter, s3 = object, s4 = character; s0 s1 s5 s6 s7 free
# A move has one record. A move put in a second slot with its own command gets a
# copy of its record in one of the unused ones (24 specials and 8 supers, of
# which at most 5 and 3 are in use).
FUNCS['setup'] = """
    lbu $v0, 0x50($s3)
    la $s0, {TABLE}
    sll $t0, $v0, 4
    subu $t0, $t0, $v0
    sll $t0, $t0, 8
    addu $s0, $s0, $t0
    li $t0, 59
    sw $t0, 0x84($s2)
    li $s1, 55
su1:
    addiu $t1, $s1, -44
    srl $t1, $t1, 2
    addiu $t1, $t1, 1
    addu $t1, $t1, $s1
    sll $a0, $t1, 6
    addu $a0, $a0, $s0
    sll $a1, $s1, 6
    addu $a1, $a1, $s0
    jal copywords
    li $a2, 64
    addiu $s1, $s1, -1
    sltiu $t0, $s1, 44
    beq $t0, $zero, su1
    nop
    move $s1, $zero
su2:
    sll $s7, $s1, 2
    addu $s7, $s7, $s1
    sll $s7, $s7, 6
    addu $s7, $s7, $s0
    addiu $s7, $s7, 0xa40
    addiu $a0, $s7, 192
    addiu $a1, $s7, 256
    jal copywords
    li $a2, 64
    la $t0, BTN
    sll $t1, $s1, 1
    addu $t0, $t0, $t1
    lhu $t0, 0($t0)
    nop
    ori $t1, $t0, 0x200a
    sh $t1, 0xd4($s7)
    ori $t1, $t0, 0x200c
    sh $t1, 0x14($s7)
    li $t1, 4
    sb $t1, 0xfc($s7)
    move $s5, $zero
su3:
    addiu $a0, $s1, 9
    jal cellinfo
    move $a1, $s5
    move $s6, $v1
    move $a0, $s4
    jal slotget
    move $a1, $v0
    beq $v0, $zero, su4
    nop
    lbu $t0, 2($s6)
    nop
    addu $v0, $v0, $t0
su4:
    la $t0, OFFS
    sll $t1, $s5, 1
    addu $t0, $t0, $t1
    lhu $t0, 0($t0)
    addiu $s5, $s5, 1
    addu $t0, $t0, $s7
    sh $v0, 0($t0)
    sltiu $t0, $s5, 10
    bne $t0, $zero, su3
    nop
    addiu $s1, $s1, 1
    sltiu $t0, $s1, 3
    bne $t0, $zero, su2
    nop
    li $t0, 31
    addiu $t1, $s0, 0x7c0
su5:
    sb $zero, 0x3c($t1)
    addiu $t0, $t0, -1
    bgez $t0, su5
    addiu $t1, $t1, -64
    move $s7, $zero
    move $s1, $zero
su6:
    li $a0, 12
    jal cellinfo
    move $a1, $s1
    move $s6, $v1
    move $a0, $s4
    jal slotget
    move $a1, $v0
    beq $v0, $zero, su9
    lb $t0, 5($s6)
    la $t1, YCMD
    addu $v0, $v0, $t0
    sll $v0, $v0, 6
    addu $a0, $s0, $v0
    lbu $a2, 0x3c($a0)
    li $t0, 60
    sb $t0, 0x3c($a0)
    sll $t0, $s1, 2
    addu $t1, $t1, $t0
    lbu $a1, 0($t1)
    lbu $t0, 1($t1)
    beq $a1, $zero, su7
    nop
    jal {SETBTN}
    nop
    b su9
    nop
su7:
    beq $t0, $zero, su9
    nop
    beq $a2, $zero, su8
    nop
    li $t1, 1
    sllv $t1, $t1, $s1
    or $s7, $s7, $t1
    b su9
    nop
su8:
    jal setmotion
    nop
su9:
    addiu $s1, $s1, 1
    sltiu $t0, $s1, 8
    bne $t0, $zero, su6
    nop
    li $s1, 3
su11:
    srlv $t0, $s7, $s1
    andi $t0, $t0, 1
    beq $t0, $zero, su14
    li $a0, 12
    jal cellinfo
    move $a1, $s1
    move $s6, $v1
    move $a0, $s4
    jal slotget
    move $a1, $v0
    lb $t0, 5($s6)
    addiu $a0, $s0, 0
    addu $v0, $v0, $t0
    sll $v0, $v0, 6
    addu $a1, $s0, $v0
    bltz $t0, su12
    nop
    addiu $a0, $s0, 0x200
su12:
    lbu $t0, 0x3c($a0)
    nop
    bne $t0, $zero, su12
    addiu $a0, $a0, 64
    addiu $s6, $a0, -64
    move $a0, $s6
    jal copywords
    li $a2, 64
    la $t1, YCMD
    sll $t0, $s1, 2
    addu $t1, $t1, $t0
    lbu $t0, 1($t1)
    jal setmotion
    move $a0, $s6
su14:
    addiu $s1, $s1, 1
    sltiu $t0, $s1, 8
    bne $t0, $zero, su11
    nop
    lw $t0, 0xa20($s4)
    la $t1, SETT
    addiu $t2, $s0, 0x800
    li $t3, 9
su10:
    lbu $t4, 0($t1)
    addiu $t1, $t1, 1
    srlv $t4, $t0, $t4
    andi $t4, $t4, 1
    sll $t4, $t4, 1
    sb $t4, 0x3c($t2)
    addiu $t3, $t3, -1
    bne $t3, $zero, su10
    addiu $t2, $t2, 64
    j {SETUP_END}
    nop
"""

# --- input: s4 = editor, s5 = character, s3 = redraw counter
FUNCS['handler'] = """
    lw $v0, 0x60($s4)
    lw $a0, 0x58($s4)
    lw $a1, 0($v0)
    jal cellinfo
    sw $zero, 0x30($s4)
    move $s6, $v0
    move $s7, $v1
    move $a0, $s5
    jal slotget
    move $a1, $s6
    move $s0, $v0
    move $s2, $zero
    lwg $v1, {PRESSED}
    lw $v0, 0x58($s4)
    li $t0, 12
    bne $v0, $t0, hn1
    andi $v0, $v1, 0x10
    lwg $t0, {REPEAT}
    lui $t1, 0xffff
    ori $t1, $t1, 0x5fff
    and $t0, $t0, $t1
    swg $t0, {REPEAT}
hn1:
    beq $v0, $zero, hn2
    lw $v0, 0x4c($s4)
    b hnprev
    li $s2, 1
hn2:
    nop
    bne $v0, $zero, hnedit
    andi $v0, $v1, 0x20
    beq $v0, $zero, hnprev
    li $v0, 1
    sw $v0, 0x4c($s4)
    addiu $s3, $s3, 1
    jal {SOUND}
    li $a0, 5
    la $a0, {UNDO}
    move $a1, $s5
    jal copywords
    li $a2, {CHAR_LEN}
    b hnprev
    nop
hnedit:
    lw $t1, 0x58($s4)
    li $t2, 12
    beq $t1, $t2, hn3
    li $t0, 10
    beq $s0, $zero, hn3
    nop
    li $t0, 15
hn3:
    sw $t0, 0x30($s4)
    andi $v0, $v1, 0x40
    beq $v0, $zero, hnok
    andi $v0, $v1, 0x20
    sw $zero, 0x4c($s4)
    addiu $s3, $s3, 1
    jal {SOUND}
    li $a0, 3
    move $a0, $s5
    la $a1, {UNDO}
    jal copywords
    li $a2, {CHAR_LEN}
    move $a0, $s5
    jal slotget
    move $a1, $s6
    b hnprev
    move $s0, $v0
hnok:
    beq $v0, $zero, hnmove
    nop
    sw $zero, 0x4c($s4)
    addiu $s3, $s3, 1
    jal {SOUND}
    li $a0, 2
    b hnprev
    nop
hnmove:
    lwg $v1, {REPEAT}
    lbu $t2, 0($s7)
    andi $v0, $v1, 0x1000
    beq $v0, $zero, hndown
    andi $v0, $v1, 0x4000
    addiu $s0, $s0, -1
    bgez $s0, hnstore
    nop
    b hnstore
    move $s0, $t2
hndown:
    beq $v0, $zero, hnside
    andi $v0, $v1, 0xa000
    addiu $s0, $s0, 1
    slt $v0, $t2, $s0
    beq $v0, $zero, hnstore
    nop
    b hnstore
    move $s0, $zero
hnside:
    beq $v0, $zero, hnprev
    nop
    beq $s0, $zero, hnprev
    lbu $t1, 3($s7)
    addiu $s0, $s0, -1
    addu $s0, $s0, $t1
    slt $v0, $s0, $t2
    bne $v0, $zero, hn4
    nop
    subu $s0, $s0, $t2
hn4:
    addiu $s0, $s0, 1
hnstore:
    move $a0, $s5
    move $a1, $s6
    jal slotset
    move $a2, $s0
    jal {SOUND}
    li $a0, 1
    addiu $s3, $s3, 1
    li $s2, 1
hnprev:
    beq $s0, $zero, hn5
    move $a2, $zero
    lbu $t0, 2($s7)
    nop
    addu $a2, $s0, $t0
hn5:
    swg $a2, {ACTION}
    lwg $v1, {VIEW}
    lw $t0, 0x58($s4)
    li $t1, 12
    beq $t0, $t1, hny
    li $t0, -0x19
    and $v1, $v1, $t0
    lbu $t0, 4($s7)
    nop
    sll $t0, $t0, 3
    b hn6
    or $v1, $v1, $t0
hny:
    andi $v1, $v1, 7
    beq $s0, $zero, hn6
    lb $t0, 5($s7)
    lwg $t1, {RAWMOVES}
    addu $t0, $t0, $s0
    sll $t0, $t0, 6
    addu $t0, $t0, $t1
    lhu $t0, 0($t0)
    nop
    beq $t0, $zero, hn6
    nop
    ori $v1, $v1, 0x10
hn6:
    swg $v1, {VIEW}
    beq $s2, $zero, hn7
    nop
    lw $a0, 0x518($gp)
    lw $a1, 0x51c($gp)
    jal {PREVIEW}
    move $a3, $zero
hn7:
    j 0x80040964
    nop
"""

# --- text of the page: one VRAM line per cell, description at line y 0xD0
FUNCS['display'] = """
    lw $s1, 0x58($s4)
    li $t0, 12
    la $t1, {MLIST}
    bne $s1, $t0, dp1
    li $s2, 10
    la $t1, {YLIST}
    li $s2, 8
dp1:
    sw $t1, 0x60($s4)
    move $s0, $zero
dp2:
    move $a0, $s1
    jal cellinfo
    move $a1, $s0
    move $s6, $v1
    move $a0, $s5
    jal slotget
    move $a1, $v0
    move $a0, $s5
    move $a1, $v0
    jal movename
    move $a2, $s6
    move $a0, $v0
    li $a1, 0x380
    sll $a2, $s0, 4
    jal {RENDER}
    li $a3, 0x20
    addiu $s0, $s0, 1
    bne $s0, $s2, dp2
    nop
    lw $v0, 0x60($s4)
    move $a0, $s1
    lw $a1, 0($v0)
    jal cellinfo
    nop
    move $s6, $v1
    move $a0, $s5
    jal slotget
    move $a1, $v0
    li $t0, 12
    la $t1, STR
    beq $s1, $t0, dp4
    lbu $t2, 4($s6)
    beq $v0, $zero, dp3
    move $a0, $s5
    move $a1, $v0
    jal movename
    move $a2, $s6
    b dpout
    move $a0, $v0
dp3:
    la $t1, {HELP}
    sll $t2, $t2, 2
    addu $t1, $t1, $t2
    lw $a0, 0($t1)
    b dpout
    nop
dp4:
    lw $a0, 4($t1)
    bne $v0, $zero, dpout
    lbu $t2, 0($s6)
    lw $a0, 8($t1)
    sltiu $t2, $t2, 9
    beq $t2, $zero, dpout
    nop
    lw $a0, 12($t1)
    nop
dpout:
    li $a1, 0x380
    j 0x80042888
    li $a2, 0xd0
"""

# --- sprites: sprite record at sp+0x288, ordering table 0x310(sp), character 0x314(sp)
FUNCS['sprites'] = """
    lwg $t0, {EDITOR}
    li $t2, 12
    lw $s0, 0x58($t0)
    lw $t1, 0x60($t0)
    sw $zero, 0x288($sp)
    lw $s1, 0($t1)
    la $s3, MPOS
    li $s4, 10
    li $s6, 0
    li $t3, 104
    bne $s0, $t2, sp1
    nop
    la $s3, YPOS
    li $s4, 8
    li $s6, -3
    li $t3, 176
sp1:
    sh $t3, 0x290($sp)
    li $v0, 0x10
    sh $v0, 0x292($sp)
    li $v0, 0xe
    sh $v0, 0x294($sp)
    li $v0, 0x50
    sh $v0, 0x298($sp)
    li $v0, 0x1e3
    sh $v0, 0x29a($sp)
    sb $zero, 0x296($sp)
    move $s2, $zero
sp2:
    lbu $v0, 0($s3)
    lbu $v1, 1($s3)
    addiu $v0, $v0, 3
    sh $v0, 0x28c($sp)
    addu $v1, $v1, $s6
    sh $v1, 0x28e($sp)
    sll $v0, $s2, 4
    sb $v0, 0x297($sp)
    lw $a1, 0x310($sp)
    lhu $a2, 0x318($sp)
    jal {SPRITE}
    addiu $a0, $sp, 0x288
    addiu $s2, $s2, 1
    bne $s2, $s4, sp2
    addiu $s3, $s3, 4
    li $v0, 0x100
    sh $v0, 0x290($sp)
    li $s3, 0x20
    sh $s3, 0x28c($sp)
    li $v0, {DESC_Y}
    sh $v0, 0x28e($sp)
    li $v0, 0xd0
    sb $v0, 0x297($sp)
    lw $a1, 0x310($sp)
    li $a2, 8
    jal {SPRITE}
    addiu $a0, $sp, 0x288
    li $v0, 7
    sh $v0, 0x294($sp)
    sh $zero, 0x298($sp)
    move $a0, $s0
    jal cellinfo
    move $a1, $s1
    move $s6, $v1
    lw $s2, 0x314($sp)
    move $a1, $v0
    jal slotget
    move $a0, $s2
    beq $v0, $zero, spend
    move $s5, $v0
    li $v0, 12
    beq $s0, $v0, spcmd
    nop
    li $v0, 0x18
    sh $v0, 0x290($sp)
    sh $v0, 0x292($sp)
    lbu $t0, 3($s6)
    sltiu $v0, $s5, 3
    bne $v0, $zero, sp3
    move $v1, $zero
    slt $v0, $t0, $s5
    beq $v0, $zero, sp3
    li $v1, 2
    addiu $t0, $t0, 2
    slt $v0, $t0, $s5
    beq $v0, $zero, sp3
    li $v1, 3
    li $v1, 1
sp3:
    sll $v0, $v1, 1
    addu $v0, $v0, $v1
    sll $v0, $v0, 3
    addiu $v0, $v0, 0x40
    sb $v0, 0x296($sp)
    li $v0, 0x58
    sb $v0, 0x297($sp)
    li $v0, {ATTR_Y}
    sh $v0, 0x28e($sp)
    lw $a1, 0x310($sp)
    li $a2, 8
    jal {SPRITE}
    addiu $a0, $sp, 0x288
    b spattr
    li $s4, 0x3c
spcmd:
    li $s4, 0x20
    li $v0, 0x10
    sh $v0, 0x290($sp)
    sh $v0, 0x292($sp)
    li $v0, 0x50
    sh $v0, 0x28c($sp)
    la $s0, YCMD
    sll $v0, $s1, 2
    addu $s0, $s0, $v0
    lbu $v0, 1($s0)
    lbu $s1, 2($s0)
    beq $v0, $zero, sp4
    la $s0, MOT
    addu $s0, $s0, $v0
    b sp5
    addiu $s0, $s0, -1
sp4:
    lwg $s0, {RAWMOVES}
    lb $v0, 5($s6)
    nop
    addu $v0, $v0, $s5
    sll $v0, $v0, 6
    addu $s0, $s0, $v0
    addiu $s0, $s0, 0x14
sp5:
    li $v0, 10
    sw $v0, 0x18($sp)
sp6:
    lhu $s7, 0($s0)
    addiu $s0, $s0, 2
    andi $v0, $s7, 0x2000
    beq $v0, $zero, spattr
    andi $v0, $s7, 0xf
    li $v1, 1
    beq $v0, $v1, sp9
    move $s3, $zero
    beq $v0, $zero, sp7
    addiu $v0, $v0, -1
    sll $v0, $v0, 4
    sb $v0, 0x296($sp)
    li $v0, 0x30
    sb $v0, 0x297($sp)
    li $v0, {DESC_Y}
    sh $v0, 0x28e($sp)
    lw $a1, 0x310($sp)
    li $a2, 8
    jal {SPRITE}
    addiu $a0, $sp, 0x288
    li $s3, 8
sp7:
    andi $v0, $s7, 0xf0
    beq $v0, $zero, sp8
    li $v0, 0x60
    sb $v0, 0x297($sp)
    sll $v0, $s1, 4
    sb $v0, 0x296($sp)
    li $v0, {DESC_Y}
    subu $v0, $v0, $s3
    sh $v0, 0x28e($sp)
    lw $a1, 0x310($sp)
    li $a2, 9
    jal {SPRITE}
    addiu $a0, $sp, 0x288
    li $s3, 8
sp8:
    srl $v0, $s7, 14
    beq $v0, $zero, sp10
    addiu $v0, $v0, 12
    sll $v0, $v0, 4
    sb $v0, 0x296($sp)
    li $v0, 0x30
    sb $v0, 0x297($sp)
    addiu $v0, $s3, {DESC_Y}
    sh $v0, 0x28e($sp)
    lw $a1, 0x310($sp)
    li $a2, 7
    jal {SPRITE}
    addiu $a0, $sp, 0x288
sp10:
    lhu $v0, 0x28c($sp)
    nop
    addiu $v0, $v0, 0x10
    sh $v0, 0x28c($sp)
sp9:
    lw $v0, 0x18($sp)
    nop
    addiu $v0, $v0, -1
    sw $v0, 0x18($sp)
    bne $v0, $zero, sp6
    nop
spattr:
    move $a0, $s2
    move $a1, $s5
    jal movename
    move $a2, $s6
    move $s3, $v1
    move $s0, $zero
    li $v0, 0x20
    sh $v0, 0x290($sp)
    sh $s4, 0x28c($sp)
    li $v0, 0x18
    sh $v0, 0x292($sp)
    li $v0, {ATTR_Y}
    sh $v0, 0x28e($sp)
sp11:
    addu $v0, $s3, $s0
    lbu $v0, 5($v0)
    addiu $s0, $s0, 1
    beq $v0, $zero, spend
    addiu $v0, $v0, -1
    andi $v1, $v0, 7
    sll $v1, $v1, 5
    sb $v1, 0x296($sp)
    srl $v0, $v0, 3
    sll $v1, $v0, 1
    addu $v0, $v0, $v1
    sll $v0, $v0, 3
    sb $v0, 0x297($sp)
    lw $a1, 0x310($sp)
    li $a2, 8
    jal {SPRITE}
    addiu $a0, $sp, 0x288
    lhu $v0, 0x28c($sp)
    nop
    addiu $v0, $v0, 0x20
    sh $v0, 0x28c($sp)
    sltiu $v0, $s0, 7
    bne $v0, $zero, sp11
    nop
spend:
    j 0x8002436c
    nop
"""

# --- cursor box of these pages, in pixels (the original works in 8-pixel cells)
FUNCS['cursor'] = """
    lw $v0, 0x58($s4)
    lw $v1, 0x60($s4)
    addiu $t0, $v0, -9
    sltiu $t0, $t0, 4
    beq $t0, $zero, cu2
    li $t1, 12
    lw $t0, 0($v1)
    la $t2, MPOS
    bne $v0, $t1, cu1
    sll $t0, $t0, 2
    la $t2, YPOS
cu1:
    addu $t2, $t2, $t0
    lbu $t0, 0($t2)
    lbu $t1, 1($t2)
    sw $t0, 8($s4)
    sw $t1, 0xc($s4)
    lbu $t0, 2($t2)
    lbu $t1, 3($t2)
    sw $t0, 0x10($s4)
    j 0x80041258
    sw $t1, 0x14($s4)
cu2:
    j 0x800411f0
    nop
"""

LOADS = ('lb', 'lbu', 'lh', 'lhu', 'lw')


def _expand(src, sym):
    """la / li / lwg / swg pseudo-instructions, symbols, and a nop wherever the
    next instruction would read a register that is still being loaded."""
    hi, lo = asm_render.hi, asm_render.lo
    out = []

    def val(x):
        return sym[x] if x in sym else int(x, 0)
    for line in src.strip().split('\n'):
        s = line.strip()
        m = re.match(r'(la|li|lwg|swg) (\$\w+), (\S+)$', s)
        if m:
            op, r, x = m.groups()
            v = val(x)
            if op == 'li':
                out.append('addiu %s, $zero, %d' % (r, v))
            elif op == 'la':
                out += ['lui %s, %d' % (r, hi(v)), 'addiu %s, %s, %d' % (r, r, lo(v))]
            elif op == 'lwg':
                out += ['lui %s, %d' % (r, hi(v)), 'lw %s, %d(%s)' % (r, lo(v), r)]
            else:
                out += ['lui $at, %d' % hi(v), 'sw %s, %d($at)' % (r, lo(v))]
            continue
        m = re.match(r'(jal|j) (\w+)$', s)
        if m and m.group(2) in sym:
            s = '%s %d' % (m.group(1), sym[m.group(2)])
        out.append(s)
    res = []
    for k, s in enumerate(out):
        res.append(s)
        m = re.match(r'(\w+) (\$\w+),', s)
        if m and m.group(1) in LOADS and k + 1 < len(out) and not out[k + 1].endswith(':'):
            n = out[k + 1]
            r = re.escape(m.group(2)) + r'\b'
            ops = n.split(' ', 1)[1] if ' ' in n else ''
            store = n.split(' ')[0] in ('sb', 'sh', 'sw', 'beq', 'bne', 'jr', 'mult', 'bgez', 'blez', 'bgtz', 'bltz')
            reads = ops if store else ops.split(',', 1)[-1] if ',' in ops else ''
            if re.search(r, reads):
                res.append('nop')
    return '.set noreorder\n.set noat\n' + '\n'.join(res) + '\n'


def build(strings):
    """strings: addresses of 'unregistered', 'command', 'yarou', 'super',
    'help' (pointer table). Returns [(address, bytes)] to write into the EXE."""
    const = dict(MOVES=MOVES, TABLE=TABLE, SETBTN=SETBTN, SETUP_END=SETUP[1], PRESSED=PRESSED,
                 REPEAT=REPEAT, SOUND=SOUND, UNDO=UNDO, CHAR_LEN=CHAR_LEN, ACTION=ACTION, VIEW=VIEW,
                 RAWMOVES=RAWMOVES, PREVIEW=PREVIEW, MLIST=MLIST, YLIST=YLIST, RENDER=RENDER,
                 HELP=strings['help'], EDITOR=EDITOR,
                 SPRITE=SPRITE, DESC_Y=DESC_Y, ATTR_Y=ATTR_Y)
    src = {k: v.format(**const) for k, v in FUNCS.items()}
    tabs = tables(strings)
    dummy = {k: 0x80030000 for k in list(src) + list(tabs)}
    size = {k: len(asm_render.assemble(_expand(v, dummy), 0x80030000)) for k, v in src.items()}
    size.update({k: len(v) for k, v in tabs.items()})
    # fixed entries first, the rest wherever it fits
    room = {'setup': list(SETUP), 'handler': list(HANDLER), 'display': list(DISPLAY), 'sprites': list(SPRITES)}
    for r in room.values():
        r[1] -= TAIL            # training.py uses the ends
    at = {}
    for k, r in room.items():
        at[k] = r[0]
        r[0] += size[k]
        assert r[0] <= r[1], '%s is %d bytes too long' % (k, r[0] - r[1])
    for k in sorted((k for k in size if k not in at), key=lambda k: -size[k]):
        r = max(room.values(), key=lambda r: r[1] - r[0])
        assert r[1] - r[0] >= size[k], 'no room for ' + k
        at[k] = r[0]
        r[0] += size[k]
    out = [(a, bytes(b - a)) for a, b in (SETUP, HANDLER, DISPLAY, SPRITES)]
    for k, v in src.items():
        code = asm_render.assemble(_expand(v, at), at[k])
        assert len(code) == size[k], k
        bad = asm_render.load_hazards(code, at[k])
        assert not bad, (k, [(hex(a), hex(b), t) for a, b, t in bad])
        out.append((at[k], code))
    out += [(at[k], v) for k, v in tabs.items()]
    out.append((MLIST, cursor_lists()))
    out.append((CURSOR, asm_render.assemble('.set noreorder\nj %d\nnop\n' % at['cursor'], CURSOR)))
    for a in (0x80012474, 0x80012478, 0x8001247C, 0x80012480):
        out.append((a, struct.pack('<I', at['sprites'])))
    for a in (0x80013EA8, 0x80013EAC, 0x80013EB0, 0x80013EB4):
        out.append((a, struct.pack('<I', at['display'])))
    for a in (0x80013C68, 0x80013C6C, 0x80013C70, 0x80013C74):
        out.append((a, struct.pack('<I', at['handler'])))
    print('moves: free code space', [r[1] - r[0] for r in room.values()])
    build.at = at
    return out
