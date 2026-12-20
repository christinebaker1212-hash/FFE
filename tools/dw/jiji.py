"""Jijimon's menu: "Town Status" / "Advice" / "Nothing" (docs/dw-engine-notes.md,
"Jijimon's talk script" and "Jijimon's menu").

Talking to Jijimon runs story events and the new-arrival comments first (section 180 tag
0x33 -> section 201 tag 5); only when neither has anything to say does the game reach
section 180 tag 0x4d, the prosperity report. That tag now points at the menu:
  Town Status -> the original prosperity report (tag 0x4d's old offset)
  Advice      -> script op 0x80 (new, EXE hook below) sizes up the partner, then the
                 section's own pages say what it found
  Nothing     -> one line and the end.

Op 0x80 (`80 00 lo hi`, hi:lo = section offset of two 128-byte text slots) fills script
variables and writes the two stat sentences into the slots:
  0xb0 case: 0 Infant, 1 Growth, 2 Mature, 3 Perfect / nothing to evolve into
  0xb1 the form it is closest to (Digimon id, for {07:B1})
  0xb3 conditions met for that form (0-4, the game's own score 0x800ffa20)
  0xb6 weight: 1 too heavy, 2 too light
  0xb7 stats: 1 some required stats met, 2 some short, 3 both (slot A = met, B = short)
  0xb9 Numemon warning (Growth, >= 48 h, nothing qualifies): 1 >= 36 h left, 2 >= 12, 3 less
  0xbb virus count >= 12 (Sukamon at 16)
  0xbd care: 1 = the form wants more care mistakes
  0xbe bonus hint: 1 Discipline, 2 Happiness, 3 battles, 4 moves
"""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import engine, font, textenc
from asm import assemble

CODE_AT = engine.FREE_END - 0x900          # 2.25 KB taken from the end of the string pool
CODE_END = engine.FREE_END
HOOK = 0x800f0e5c                          # interpreter: op byte not handled -> error path
HOOK_OLD = (0x24020001, 0xaf829354)        # addiu v0, zero, 1; sw v0, -0x6cac(gp)
OP = 0x80
SLOT = 128
STATS = ('HP', 'MP', 'Offense', 'Defense', 'Speed', 'Brains')
DEGREE = ('just a little more work."', 'some more work."', 'a good deal more work."')

SRC = r'''
jiji_hook:                          # s0 = op byte, script pc past it
    addiu $at, $zero, {OP}
    bne $s0, $at, jh_err
    nop
    bal jiji_op
    nop
    j 0x800f0ec8
    nop
jh_err:
    addiu $v0, $zero, 1
    sw $v0, -0x6cac($gp)
    j 0x800f0e64
    nop

# ---- op 0x80: size up the partner for Jijimon's advice ----
jiji_op:
    addiu $sp, $sp, -96
    sw $ra, 92($sp)
    sw $s0, 88($sp)
    sw $s1, 84($sp)
    sw $s2, 80($sp)
    sw $s3, 76($sp)
    sw $s4, 72($sp)
    sw $s5, 68($sp)
    sw $s6, 64($sp)
    sw $s7, 60($sp)
    lw $t0, -0x6cc4($gp)            # pc: the pad byte after the op
    lw $t1, -0x6cc8($gp)            # section base
    lbu $t2, 1($t0)
    lbu $t3, 2($t0)
    addiu $t0, $t0, 3
    sw $t0, -0x6cc4($gp)
    sll $t3, $t3, 8
    or $t2, $t2, $t3
    addu $s7, $t1, $t2              # slot A (slot B = s7 + SLOT)
    lw $s6, -0x6ce8($gp)
    nop
    addiu $s6, $s6, 0x159           # script variables
    sb $zero, 0xb0($s6)
    sb $zero, 0xb1($s6)
    sb $zero, 0xb3($s6)
    sb $zero, 0xb6($s6)
    sb $zero, 0xb7($s6)
    sb $zero, 0xb9($s6)
    sb $zero, 0xbd($s6)
    sb $zero, 0xbe($s6)
    lui $t0, 0x8014
    lh $t1, 0x276a($t0)             # virus count
    nop
    slti $t1, $t1, 12
    xori $t1, $t1, 1
    sb $t1, 0xbb($s6)
    lui $t0, 0x8017
    lw $s0, -0x3748($t0)            # partner id
    nop
    sll $t1, $s0, 5
    sll $t2, $s0, 4
    addu $t1, $t1, $t2
    sll $t2, $s0, 2
    addu $t1, $t1, $t2              # 52 * id
    lui $t0, 0x8014
    addiu $t0, $t0, -0x4cbc         # Digimon records 0x8013b344
    addu $t0, $t0, $t1
    lbu $t1, 0x1d($t0)              # level
    nop
    slti $t2, $t1, 3
    bnez $t2, jj_out                # Infant: case 0
    slti $t3, $t1, 5
    bnez $t3, jj_mid
    addiu $t2, $t1, -2
jj_none:
    addiu $t2, $zero, 3             # Perfect, or nothing to evolve into
    b jj_out
    sb $t2, 0xb0($s6)
jj_mid:
    sb $t2, 0xb0($s6)
    sw $t1, 36($sp)
    # current stats in requirement order: HP/10, MP/10, Offense, Defense, Speed, Brains
    lui $t0, 0x8017
    addiu $t0, $t0, -0x3710         # 0x8016c8f0
    lh $t1, 0x10($t0)
    lh $t2, 0x12($t0)
    addiu $t3, $zero, 10
    div $zero, $t1, $t3
    mflo $t1
    nop
    nop
    div $zero, $t2, $t3
    mflo $t2
    sh $t1, 20($sp)
    sh $t2, 22($sp)
    lh $t1, 0($t0)
    lh $t2, 2($t0)
    sh $t1, 24($sp)
    sh $t2, 26($sp)
    lh $t1, 4($t0)
    lh $t2, 6($t0)
    sh $t1, 28($sp)
    sh $t2, 30($sp)
    # candidates: the partner's to-list
    addiu $t1, $s0, -1
    sll $t2, $t1, 3
    sll $t3, $t1, 1
    addu $t2, $t2, $t3
    addu $t1, $t2, $t1              # 11 * (id - 1)
    lui $t0, {EVO_HI}
    addiu $t0, $t0, {EVO_LO}
    addu $t0, $t0, $t1
    addiu $t0, $t0, 5
    sw $t0, 32($sp)
    addiu $s3, $zero, -1            # best id
    addiu $s4, $zero, -1            # best key
    move $s5, $zero                 # best score
    move $s2, $zero
jj_cand:
    lw $t0, 32($sp)
    nop
    addu $t0, $t0, $s2
    lbu $s1, 0($t0)
    nop
    sltiu $t1, $s1, 63
    beqz $t1, jj_next               # 0xff or an id without a requirement row
    nop
    bal jj_req
    move $a0, $s1
    lh $t1, 0x10($v0)               # weight -1: no requirements (special forms)
    addiu $t2, $zero, -1
    beq $t1, $t2, jj_next
    sw $v0, 40($sp)
    lbu $t1, 0x1a($v0)
    move $a0, $s0
    move $a1, $s1
    srl $a2, $t1, 4
    andi $a2, $a2, 1
    andi $a3, $t1, 1
    addiu $t2, $zero, -1
    jal 0x800ffa20                  # the game's own score
    sw $t2, 16($sp)
    sll $v0, $v0, 24
    sra $s1, $v0, 24                # s1 = score (keep the id in t9 below)
    lw $t0, 32($sp)
    nop
    addu $t0, $t0, $s2
    lbu $t9, 0($t0)
    lw $t8, 40($sp)                 # requirement row
    move $t4, $zero                 # sum of required stats
    move $t5, $zero                 # how many
    move $t6, $zero                 # total shortfall
    move $t7, $zero                 # k
jj_stat:
    sll $t0, $t7, 1
    addu $t1, $t8, $t0
    lh $t1, 2($t1)                  # requirement
    addu $t2, $sp, $t0
    lh $t2, 20($t2)                 # current
    addiu $t3, $zero, -1
    beq $t1, $t3, jj_snext
    nop
    addu $t4, $t4, $t2
    addiu $t5, $t5, 1
    slt $t3, $t2, $t1
    beqz $t3, jj_snext
    subu $t3, $t1, $t2
    addu $t6, $t6, $t3
jj_snext:
    addiu $t7, $t7, 1
    slti $t0, $t7, 6
    bnez $t0, jj_stat
    nop
    slti $t0, $s1, 3
    bnez $t0, jj_notq
    nop
    beqz $t5, jj_key                # qualifies: key = 0x40000 + average stat
    lui $t0, 4
    divu $zero, $t4, $t5
    mflo $t1
    b jj_key
    addu $t0, $t0, $t1
jj_notq:                            # not yet: key = score * 0x10000 + 0xffff - shortfall
    sltiu $t1, $t6, 0xffff
    bnez $t1, jj_nq2
    nop
    ori $t6, $zero, 0xffff
jj_nq2:
    ori $t1, $zero, 0xffff
    subu $t1, $t1, $t6
    sll $t0, $s1, 16
    addu $t0, $t0, $t1
jj_key:
    slt $t1, $s4, $t0
    beqz $t1, jj_next
    nop
    move $s4, $t0
    move $s3, $t9
    move $s5, $s1
jj_next:
    addiu $s2, $s2, 1
    slti $t0, $s2, 6
    bnez $t0, jj_cand
    nop
    bltz $s3, jj_none
    nop
    sb $s3, 0xb1($s6)
    sb $s5, 0xb3($s6)
    slti $t0, $s5, 3
    beqz $t0, jj_out                # ready: nothing to point at
    nop
    bal jj_req
    move $a0, $s3
    move $s1, $v0                   # requirement row of the closest form
    # ---- stats: which required ones are met, which short, how far ----
    move $s2, $zero                 # met mask
    move $s4, $zero                 # short mask
    addiu $s5, $zero, 100           # worst ratio (percent)
    move $t7, $zero
jj_st2:
    sll $t0, $t7, 1
    addu $t1, $s1, $t0
    lh $t1, 2($t1)
    addu $t2, $sp, $t0
    lh $t2, 20($t2)
    addiu $t3, $zero, -1
    beq $t1, $t3, jj_st2n
    addiu $t3, $zero, 1
    sllv $t3, $t3, $t7
    slt $t0, $t2, $t1
    bnez $t0, jj_short
    nop
    b jj_st2n
    or $s2, $s2, $t3
jj_short:
    or $s4, $s4, $t3
    bgez $t2, jj_pos
    nop
    move $t2, $zero
jj_pos:
    addiu $t0, $zero, 100
    mult $t2, $t0
    mflo $t2
    nop
    nop
    divu $zero, $t2, $t1
    mflo $t2
    slt $t0, $t2, $s5
    beqz $t0, jj_st2n
    nop
    move $s5, $t2
jj_st2n:
    addiu $t7, $t7, 1
    slti $t0, $t7, 6
    bnez $t0, jj_st2
    nop
    move $t0, $zero
    beqz $s2, jj_nogood
    nop
    addiu $t0, $zero, 1
jj_nogood:
    beqz $s4, jj_noshort
    nop
    ori $t0, $t0, 2
jj_noshort:
    sb $t0, 0xb7($s6)
    beqz $s2, jj_wb
    nop
    # slot A: "Its <met> is/are coming along nicely."
    move $a0, $s7
    lui $a1, {S_ITS_HI}
    bal jj_cpy
    addiu $a1, $a1, {S_ITS_LO}
    move $a0, $v0
    bal jj_list
    move $a1, $s2
    move $a0, $v0
    addiu $t0, $zero, 1
    lui $a1, {S_IS_HI}
    beq $a2, $t0, jj_a2
    addiu $a1, $a1, {S_IS_LO}
    lui $a1, {S_ARE_HI}
    addiu $a1, $a1, {S_ARE_LO}
jj_a2:
    bal jj_cpy
    nop
jj_wb:
    beqz $s4, jj_weight
    nop
    # slot B: "(But i|I)ts <short> need(s) <degree>"
    addiu $a0, $s7, {SLOT}
    lui $a1, {S_BUTITS_HI}
    bnez $s2, jj_b1
    addiu $a1, $a1, {S_BUTITS_LO}
    lui $a1, {S_ITS_HI}
    addiu $a1, $a1, {S_ITS_LO}
jj_b1:
    bal jj_cpy
    nop
    move $a0, $v0
    bal jj_list
    move $a1, $s4
    move $a0, $v0
    addiu $t0, $zero, 1
    lui $a1, {S_NEEDS_HI}
    beq $a2, $t0, jj_b3
    addiu $a1, $a1, {S_NEEDS_LO}
    lui $a1, {S_NEED_HI}
    addiu $a1, $a1, {S_NEED_LO}
jj_b3:
    bal jj_cpy
    nop
    move $a0, $v0
    lui $a1, {S_DEG0_HI}
    slti $t0, $s5, 90
    beqz $t0, jj_b4
    addiu $a1, $a1, {S_DEG0_LO}
    lui $a1, {S_DEG1_HI}
    slti $t0, $s5, 60
    beqz $t0, jj_b4
    addiu $a1, $a1, {S_DEG1_LO}
    lui $a1, {S_DEG2_HI}
    addiu $a1, $a1, {S_DEG2_LO}
jj_b4:
    bal jj_cpy
    nop
jj_weight:
    # ---- weight: within 5 of the form's ideal, else heavy / light ----
    lui $t0, 0x8014
    lh $t1, 0x278e($t0)             # weight
    lh $t2, 0x10($s1)
    nop
    addiu $t3, $t2, 5
    slt $t4, $t3, $t1
    beqz $t4, jj_w2
    addiu $t5, $zero, 1
    b jj_care
    sb $t5, 0xb6($s6)
jj_w2:
    addiu $t3, $t2, -5
    slt $t4, $t1, $t3
    beqz $t4, jj_care
    addiu $t5, $zero, 2
    sb $t5, 0xb6($s6)
jj_care:
    # ---- care mistakes: a form that wants more of them gets a hint ----
    lbu $t0, 0x1a($s1)
    lh $t2, 0xe($s1)
    andi $t0, $t0, 0x10
    bnez $t0, jj_bonus              # "at most": nothing to suggest
    lui $t0, 0x8014
    lh $t1, 0x279e($t0)
    nop
    slt $t3, $t1, $t2
    beqz $t3, jj_bonus
    addiu $t3, $zero, 1
    sb $t3, 0xbd($s6)
jj_bonus:
    # ---- bonus: is it met? score - (stats + care + weight) ----
    lbu $t0, 0xb3($s6)
    bnez $s4, jj_bo1
    nop
    addiu $t0, $t0, -1              # stats met
jj_bo1:
    lbu $t1, 0xb6($s6)
    nop
    bnez $t1, jj_bo2
    nop
    addiu $t0, $t0, -1              # weight met
jj_bo2:
    lbu $t1, 0x1a($s1)              # care met?
    lh $t2, 0xe($s1)
    lui $t3, 0x8014
    lh $t3, 0x279e($t3)
    andi $t1, $t1, 0x10
    beqz $t1, jj_bo3
    slt $t4, $t3, $t2               # (at least) met unless care < req
    slt $t4, $t2, $t3               # (at most) met unless care > req
jj_bo3:
    bnez $t4, jj_bo4
    nop
    addiu $t0, $t0, -1
jj_bo4:
    bgtz $t0, jj_warn               # bonus met
    nop
    # the nearest bonus: smallest (req - cur) * 100 / req
    addiu $s2, $zero, 0x7fff        # best gap
    move $s4, $zero                 # which
    lui $t0, 0x8014
    lh $a0, 0x12($s1)
    lh $a1, 0x2774($t0)             # Discipline
    bal jj_gap
    addiu $a2, $zero, 1
    lui $t0, 0x8014
    lh $a0, 0x14($s1)
    lh $a1, 0x2776($t0)             # Happiness
    bal jj_gap
    addiu $a2, $zero, 2
    lbu $t1, 0x1a($s1)
    nop
    andi $t1, $t1, 1
    bnez $t1, jj_mv                 # "at most N battles": no hint
    lui $t0, 0x8014
    lh $a0, 0x16($s1)
    lh $a1, 0x27a0($t0)             # battles
    bal jj_gap
    addiu $a2, $zero, 3
jj_mv:
    jal 0x80100bcc                  # moves learned
    nop
    sll $a1, $v0, 24
    sra $a1, $a1, 24
    lh $a0, 0x18($s1)
    bal jj_gap
    addiu $a2, $zero, 4
    sb $s4, 0xbe($s6)
jj_warn:
    # ---- Numemon: Growth, 48 h or more, nothing qualifies ----
    lbu $t0, 0xb0($s6)
    addiu $t1, $zero, 1
    bne $t0, $t1, jj_out
    lui $t0, 0x8014
    lh $t1, 0x27a2($t0)             # hours in this stage
    nop
    slti $t2, $t1, 48
    bnez $t2, jj_out
    addiu $t2, $zero, 96
    subu $t1, $t2, $t1              # hours left
    slti $t2, $t1, 36
    beqz $t2, jj_w9
    addiu $t3, $zero, 1
    slti $t2, $t1, 12
    beqz $t2, jj_w9
    addiu $t3, $zero, 2
    addiu $t3, $zero, 3
jj_w9:
    sb $t3, 0xb9($s6)
jj_out:
    lw $ra, 92($sp)
    lw $s0, 88($sp)
    lw $s1, 84($sp)
    lw $s2, 80($sp)
    lw $s3, 76($sp)
    lw $s4, 72($sp)
    lw $s5, 68($sp)
    lw $s6, 64($sp)
    lw $s7, 60($sp)
    jr $ra
    addiu $sp, $sp, 96

jj_req:                             # a0 id -> v0 requirement row (0x801383dc + 28 * id)
    sll $v0, $a0, 5
    sll $t0, $a0, 2
    subu $v0, $v0, $t0
    lui $t0, 0x8014
    addiu $t0, $t0, -0x7c24
    jr $ra
    addu $v0, $v0, $t0

jj_gap:                             # a0 req, a1 cur, a2 tag: keep the smallest gap in s2/s4
    blez $a0, jj_g9                 # no such condition (-1) or nothing to gain (0, -2)
    nop
    subu $t0, $a0, $a1
    blez $t0, jj_g9
    addiu $t1, $zero, 100
    mult $t0, $t1
    mflo $t0
    nop
    nop
    divu $zero, $t0, $a0
    mflo $t0
    slt $t1, $t0, $s2
    beqz $t1, jj_g9
    nop
    move $s2, $t0
    move $s4, $a2
jj_g9:
    jr $ra
    nop

jj_cpy:                             # copy a1 up to its 0xff to a0 -> v0 = end (0xff not copied)
    lbu $t0, 0($a1)
    addiu $t1, $zero, 0xff
    beq $t0, $t1, jj_c9
    nop
    sb $t0, 0($a0)
    addiu $a0, $a0, 1
    b jj_cpy
    addiu $a1, $a1, 1
jj_c9:
    jr $ra
    move $v0, $a0

jj_list:                            # a0 dst, a1 stat mask -> "A", "A and B", "A, B and C"
    addiu $sp, $sp, -40             #   v0 = end, a2 = how many
    sw $ra, 36($sp)
    sw $s0, 32($sp)
    sw $s1, 28($sp)
    sw $s2, 24($sp)
    sw $s3, 20($sp)
    move $s0, $a0
    move $s1, $a1
    move $s3, $zero                 # count
    move $t0, $a1
jj_l0:
    beqz $t0, jj_l1
    andi $t1, $t0, 1
    addu $s3, $s3, $t1
    b jj_l0
    srl $t0, $t0, 1
jj_l1:
    move $s2, $zero                 # k
    sw $zero, 16($sp)               # written so far
jj_l2:
    srlv $t0, $s1, $s2
    andi $t0, $t0, 1
    beqz $t0, jj_l5
    lw $t1, 16($sp)
    nop
    beqz $t1, jj_l4
    addiu $t2, $s3, -1
    lui $a1, {S_AND_HI}
    beq $t1, $t2, jj_l3
    addiu $a1, $a1, {S_AND_LO}
    lui $a1, {S_COMMA_HI}
    addiu $a1, $a1, {S_COMMA_LO}
jj_l3:
    bal jj_cpy
    move $a0, $s0
    move $s0, $v0
jj_l4:
    lui $t0, {S_NAMES_HI}
    addiu $t0, $t0, {S_NAMES_LO}
    sll $t1, $s2, 3
    addu $a1, $t0, $t1
    bal jj_cpy
    move $a0, $s0
    move $s0, $v0
    lw $t1, 16($sp)
    nop
    addiu $t1, $t1, 1
    sw $t1, 16($sp)
jj_l5:
    addiu $s2, $s2, 1
    slti $t0, $s2, 6
    bnez $t0, jj_l2
    nop
    move $v0, $s0
    move $a2, $s3
    lw $ra, 36($sp)
    lw $s0, 32($sp)
    lw $s1, 28($sp)
    lw $s2, 24($sp)
    lw $s3, 20($sp)
    jr $ra
    addiu $sp, $sp, 40
'''


def strings():
    """[(symbol, bytes)] of the text pieces the routine copies (game text bytes)."""
    nl = b'\x0d\x00' + textenc.encode_line('`')
    end = b'\x0d\x00\x00\x00'
    s = [('S_ITS', b'"Its '), ('S_BUTITS', b'"But its '), ('S_AND', b' and '), ('S_COMMA', b', '),
         ('S_IS', b' is coming along nicely."' + end),          # one item: one line
         ('S_ARE', nl + b'are coming along nicely."' + end),
         ('S_NEEDS', b' needs '), ('S_NEED', nl + b'need ')]
    s += [('S_DEG%d' % i, d.encode('ascii') + end) for i, d in enumerate(DEGREE)]
    return s


def hilo(syms, k, a):
    lo = a & 0xffff
    syms[k + '_HI'] = (a + 0x8000) >> 16
    syms[k + '_LO'] = lo - 0x10000 if lo >= 0x8000 else lo


def layout():
    """Symbols for the data after the code (pieces end in 0xff: game text holds 00s)."""
    syms = dict(OP=OP, SLOT=SLOT)
    hilo(syms, 'EVO', engine.EVO_PATH)
    for k in ['S_NAMES'] + [k for k, _ in strings()]:
        hilo(syms, k, CODE_AT)
    a = CODE_AT + len(assemble(SRC, CODE_AT, syms))
    data = bytearray()
    hilo(syms, 'S_NAMES', a)
    for nm in STATS:
        b = nm.encode('ascii') + b'\xff'
        assert len(b) <= 8
        data += b + bytes(8 - len(b))
    for k, b in strings():
        assert b'\xff' not in b
        hilo(syms, k, a + len(data))
        data += b + b'\xff'
    return syms, bytes(data)


def code():
    syms, data = layout()
    c = assemble(SRC, CODE_AT, syms)
    blob = c + data
    assert CODE_AT + len(blob) <= CODE_END, hex(len(blob))
    return c, blob


def check_text():
    """Every sentence the routine can write fits the 252 px window (3 lines)."""
    def lst(m):
        xs = [STATS[k] for k in range(6) if m >> k & 1]
        return xs[0] if len(xs) == 1 else ', '.join(xs[:-1]) + ' and ' + xs[-1]
    worst = 0
    for m in range(1, 64):
        for pre in ('"Its ', '"But its '):
            if pre == '"But its ' and m == 63:
                continue          # "But" needs a met stat, so at most five are short
            if bin(m).count('1') > 1:
                worst = max(worst, textenc.line_w(pre + lst(m)))
    for tail in ['`need ' + DEGREE[2], '`are coming along nicely."']:
        worst = max(worst, textenc.line_w(tail))
    for nm in STATS:              # a single item stays on one line
        worst = max(worst, textenc.line_w('"Its %s is coming along nicely."' % nm))
        for d in DEGREE:
            worst = max(worst, textenc.line_w('"But its %s needs %s' % (nm, d)))
    assert worst <= 252, worst
    return worst


def patch_exe(exe):
    import hazards
    c, blob = code()
    bad = hazards.check(c, CODE_AT)
    assert not bad, [hex(x) for x in bad]
    o = engine.off(CODE_AT)
    assert exe[o:o + len(blob)] == bytes(len(blob)), 'jiji region not free'
    exe[o:o + len(blob)] = blob
    for a, w in zip((HOOK, HOOK + 4), HOOK_OLD):
        assert struct.unpack_from('<I', exe, engine.off(a))[0] == w, hex(a)
    struct.pack_into('<II', exe, engine.off(HOOK), 0x08000000 | (CODE_AT >> 2) & 0x3ffffff, 0)
    check_text()


# ---------------- section 180 script ----------------
SEC = 180
TAG = 0x4d
P = '{01:0A}{06:00}{01:01}'        # partner name, as the original writes it

TEXT = {
    'ask': '"Hmmm? What can I help you with?"',
    'menu': '"Town Status"\n"Advice"\n"Nothing"',
    'bye': '"Mm. Come by anytime."',
    'adv': '"Advice, is it? Let me have a good\nlook at %s..."' % P,
    'infant': '"%s is still a little one.\nIt\'ll grow on its own soon enough.\nKeep it fed, rested and happy."' % P,
    'perfect': '"%s has grown as far as a\nDigimon can. There\'s nothing left for\nthis old man to teach!"' % P,
    'gD': '"Hmm... I\'d give %s\'s\ngrowth a Grade D so far. If you work\nat it, it could become {07:B1}."' % P,
    'gC': '"Hmm... I\'d give %s\'s\ngrowth a Grade C so far. If you work\nat it, it could become {07:B1}."' % P,
    'gB': '"Hmm... I\'d give %s\'s\ngrowth a Grade B so far.\nI think it could become {07:B1}!"' % P,
    'gA': '"Hmm... I\'d give %s\'s\ngrowth a Grade A!\nI think it could become {07:B1}!"' % P,
    'ready': '"%s is right on track.\nKeep doing what you\'re doing!"' % P,
    'warn1': '"Now listen closely, {01:06}{05:00}{01:01}.\nIf it has to evolve the way it is now,\nit won\'t turn out well. Not at all."',
    'warn2a': '"Slimy, smelly, living in the sewers...\nYou don\'t want that, do you?\nYou have about two days left."',
    'warn2b': '"Slimy, smelly, living in the sewers...\nYou don\'t want that, do you?\nYou have about a day left. Hurry!"',
    'warn2c': '"Slimy, smelly, living in the sewers...\nYou don\'t want that, do you?\nThere are only hours left. Hurry!"',
    'avg1': '"Digimon at the next stage usually need\naround 100 in the stats they care about,\nand about 1000 for HP or MP."',
    'avg2': '"Perfect Digimon usually need around\n400 in the stats they care about,\nand about 4000 for HP or MP."',
    'heavy': '"It\'s looking a little round, too.\nSome training would trim it down."',
    'light': '"It\'s a bit on the skinny side.\nFeed it a little more."',
    'fend': '"Strange as it sounds, this one grows\nbest when it\'s left to fend for itself\na little."',
    'disc': '"And a firmer hand wouldn\'t hurt.\nDon\'t be afraid to scold it when\nit misbehaves."',
    'happy': '"It could use some cheering up.\nPraise it now and then."',
    'battle': '"It could stand a few more scuffles, too.\nBattle experience makes a Digimon tough."',
    'moves': '"Learning a few more moves would\ndo it good as well."',
    'hard': '"Becoming Perfect takes a lot of work.\nIf it doesn\'t happen, that\'s no disgrace.\nIt\'s a fine Digimon as it is."',
    'toilet': '"And one more thing! All that mess it\nleaves lying around is no good for it.\nGet it to a toilet!"',
}


def texts(report):
    out = {}
    for k, t in TEXT.items():
        w = t if k == 'menu' else textenc.wrap(t, 252)
        for pr in textenc.check_lines(w, 252):
            report.append('jiji %s: %s' % (k, pr))
        assert w.count('\n') < 3 or k == 'menu', (k, w)
        out[k] = textenc.encode_msg(w)
    return out


def script(at, old, tx):
    """Menu + advice code for section offset `at`; `old` = tag 0x4d's original offset."""
    B = bytes.fromhex
    def cond(op, var, val):
        return bytes((op, 0, var, val))
    def IF(*conds):                  # if conds (ORed) ... else goto label
        c = conds[0] + b''.join(bytes((x[0] | 0x40,)) + x[1:] for x in conds[1:])
        return [B('19 00') + c + B('18 00')]
    EQ = lambda v, n: cond(0x08, v, n)
    LT = lambda v, n: cond(0x0b, v, n - 1)      # op 0b tests var <= K
    T = lambda k: ('T', k)
    G = lambda l: ('G', l)
    L = lambda l: ('L', l)
    def show_if(c, k, lbl):
        return IF(*c) + [G(lbl), B('19 00'), T(k), L(lbl)]
    code = [L('menu'), B('1b 05'), T('ask'), B('1b fd 10 03'), G('town'), G('adv'), G('none'),
            T('menu'), B('12 00 16 00'), G('none'),
            L('town'), B('16 00') + struct.pack('<H', old),
            L('none'), B('1b 05'), T('bye'), B('fe 00'),
            L('adv'), B('1b 05'), T('adv'), bytes((OP, 0)), ('SLOT',)]
    code += IF(EQ(0xb0, 0)) + [G('c1'), B('19 00'), T('infant'), B('16 00'), G('virus'), L('c1')]
    code += IF(EQ(0xb0, 3)) + [G('c2'), B('19 00'), T('perfect'), B('16 00'), G('virus'), L('c2')]
    for g, k, nxt in ((2, 'gD', 'g2'), (3, 'gC', 'g3'), (4, 'gB', 'g4')):
        code += IF(LT(0xb3, g)) + [G(nxt), B('19 00'), T(k), B('16 00'), G('gend'), L(nxt)]
    code += [T('gA'), L('gend')]
    code += IF(LT(0xb3, 3)) + [G('rdy'), B('19 00'), B('16 00'), G('warn'),
                               L('rdy'), T('ready'), B('16 00'), G('virus')]
    code += [L('warn')]
    code += IF(EQ(0xb9, 0)) + [G('w1'), B('19 00 16 00'), G('stats'), L('w1'), T('warn1')]
    code += show_if([EQ(0xb9, 1)], 'warn2a', 'w2')
    code += show_if([EQ(0xb9, 2)], 'warn2b', 'w3')
    code += show_if([EQ(0xb9, 3)], 'warn2c', 'w4')
    code += [L('stats')]
    code += show_if([EQ(0xb7, 1), EQ(0xb7, 3)], 'slotA', 's1')
    code += IF(LT(0xb7, 2)) + [G('s2'), B('19 00'), B('16 00'), G('hint'), L('s2'), T('slotB')]
    code += show_if([EQ(0xb0, 1)], 'avg1', 's3')
    code += show_if([EQ(0xb0, 2)], 'avg2', 's4')
    code += [L('hint')]
    code += show_if([EQ(0xb6, 1)], 'heavy', 'h1')
    code += show_if([EQ(0xb6, 2)], 'light', 'h2')
    code += show_if([EQ(0xbd, 1)], 'fend', 'h3')
    for n, k in ((1, 'disc'), (2, 'happy'), (3, 'battle'), (4, 'moves')):
        code += show_if([EQ(0xbe, n)], k, 'b%d' % n)
    code += IF(EQ(0xb0, 2)) + [G('virus'), B('19 00')]
    code += show_if([LT(0xb3, 2)], 'hard', 'm1')
    code += [L('virus')]
    code += show_if([EQ(0xbb, 1)], 'toilet', 'v1')
    code += [B('fe 00')]

    def size(x):
        if isinstance(x, bytes):
            return len(x)
        return {'G': 2, 'L': 0, 'T': 8, 'SLOT': 2}[x[0]]
    labels, pos = {}, at
    for x in code:
        if isinstance(x, tuple) and x[0] == 'L':
            labels[x[1]] = pos
        pos += size(x)
    slots = (pos + 3) & ~3
    tpos = slots + 2 * SLOT
    blank = b'"\x0d\x00\x00\x00'
    out, txt = bytearray(), bytearray()
    for x in code:
        here = at + len(out)
        if isinstance(x, bytes):
            out += x
        elif x[0] == 'G':
            out += struct.pack('<H', labels[x[1]])
        elif x[0] == 'SLOT':
            out += struct.pack('<H', slots)
        elif x[0] == 'T':
            if x[1] == 'slotA':
                dst = slots
            elif x[1] == 'slotB':
                dst = slots + SLOT
            else:
                t = tx[x[1]] + bytes(len(tx[x[1]]) & 1)
                k = txt.find(t)
                if k < 0 or k & 1:
                    k = len(txt); txt += t
                dst = tpos + k
            out += struct.pack('<BBBBhh', 0x1a, 0, 0x16, 0, dst - (here + 2), 6)
    assert at + len(out) == pos
    pad = bytes(slots - pos)
    slot = blank + bytes(SLOT - len(blank))
    return bytes(out) + pad + slot + slot + bytes(txt), labels['menu']


def patch_section(body, report):
    """Section 180: append the menu and point tag 0x4d at it."""
    body = bytearray(body)
    hdr = struct.unpack_from('<H', body, 0)[0]
    pairs = struct.unpack_from('<%dH' % ((hdr - 2) // 2), body, 2)
    k = [i for i in range(0, len(pairs) - 1, 2) if pairs[i] == TAG]
    assert len(k) == 1, pairs
    old = pairs[k[0] + 1]
    assert body[old:old + 4] == b'\x1b\x05\x1a\x00', body[old:old + 8].hex()
    at = (len(body) + 3) & ~3
    blob, menu = script(at, old, texts(report))
    body[len(body):] = bytes(at - len(body)) + blob
    struct.pack_into('<H', body, 2 + 2 * (k[0] + 1), menu)
    return bytes(body)
