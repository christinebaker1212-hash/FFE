"""Punimon's one-time remark about the poop it leaves on waking up.

When the partner wakes up (EXE 0x800a88b8, the end of the sleep sequence 0x800ea27c) and
it needed to go while asleep (partner flag 8), the game drops the poop on the tile next to
it (0x800a8e34).  The first time that happens to Punimon (id 15) the partner says:

    Punimon
    "U-um...that kind of stinks, you know..."

Code (EXE, POO_AT):
  poo_wake  replaces `jal 0x800a8e34` in the wake routine: drops the poop as before and
            marks it pending.
  poo_tick  replaces `jal 0x800ab5b8` (the sleepiness check) in the per-minute partner
            checks 0x800abb18, which only run in the ordinary field state: after that
            check, a pending poop is consumed once no script is running (gp - 0x6cac == 1)
            and the partner is not busy (gp - 0x6ea7 == 0, as 0x800ab5b8 itself tests).
            If the partner is Punimon and script flag 760 is clear, it sets the flag and
            starts the remark as the game starts its own partner events
            (0x800f0740(section, tag, 0)), then points the script pc at the remark.
Flag 760 is not used by any script (DG.SCN / MAPHEAD.SCN set flags 0..713) or by code;
flags live in the saved script state (*(gp - 0x6ce8) + 0xf5, one bit each).
"""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import engine, textenc, jiji
from asm import assemble

POO_AT = jiji.CODE_AT - 0x100              # taken from the end of the string pool
POO_END = jiji.CODE_AT
WAKE_CALL = 0x800a8ca0                     # jal 0x800a8e34 (drop the poop)
TICK_CALL = 0x800abb80                     # jal 0x800ab5b8 (sleepiness check)
PUNIMON = 15
FLAG = 760
SEC = jiji.SEC                             # the remark is appended to section 180
TAG = jiji.TAG                             # any tag of SEC: the pc is set afterwards
TEXT = '{01:07}{06:00}{01:01}\n"U-um...that kind of stinks, you know..."'

SRC = r'''
poo_wake:
    addiu $sp, $sp, -24
    sw $ra, 16($sp)
    jal 0x800a8e34
    nop
    addiu $t0, $zero, 1
    lui $at, {PEND_HI}
    sb $t0, {PEND_LO}($at)
    lw $ra, 16($sp)
    addiu $sp, $sp, 24
    jr $ra
    nop

poo_tick:
    addiu $sp, $sp, -24
    sw $ra, 16($sp)
    jal 0x800ab5b8
    nop
    lui $at, {PEND_HI}
    lbu $t0, {PEND_LO}($at)
    nop
    beqz $t0, pt_out
    nop
    lw $t0, -0x6cac($gp)            # 1: no script is running
    addiu $at, $zero, 1
    bne $t0, $at, pt_out
    nop
    lb $t0, -0x6ea7($gp)            # partner busy
    nop
    bnez $t0, pt_out
    nop
    lui $at, {PEND_HI}
    sb $zero, {PEND_LO}($at)
    lui $at, 0x8017
    lw $t0, -0x3748($at)            # partner id
    addiu $at, $zero, {PUNIMON}
    bne $t0, $at, pt_out
    nop
    lw $t1, -0x6ce8($gp)            # script state: flags at +0xf5
    nop
    lbu $t2, {FLAG_AT}($t1)
    nop
    andi $t3, $t2, {FLAG_BIT}
    bnez $t3, pt_out
    nop
    ori $t2, $t2, {FLAG_BIT}
    sb $t2, {FLAG_AT}($t1)
    addiu $a0, $zero, {SEC}
    addiu $a1, $zero, {TAG}
    jal 0x800f0740
    move $a2, $zero
    lw $t0, -0x6cc8($gp)            # section base
    nop
    addiu $t0, $t0, {OFF}
    sw $t0, -0x6cc4($gp)            # script pc
pt_out:
    lw $ra, 16($sp)
    addiu $sp, $sp, 24
    jr $ra
    nop
'''

_off = None                                 # section offset of the remark (patch_section)


def syms(off):
    s = dict(PUNIMON=PUNIMON, FLAG_AT=0xf5 + FLAG // 8, FLAG_BIT=1 << (FLAG % 8),
             SEC=SEC, TAG=TAG, OFF=off)
    pend = POO_AT + len(assemble(SRC, POO_AT, dict(s, PEND_HI=0, PEND_LO=0)))
    jiji.hilo(s, 'PEND', pend)
    return s, pend


def patch_section(body, report):
    """Append `1b 05; text; fe 00` to section SEC; remember where it starts."""
    global _off
    w = textenc.wrap(TEXT, 252)
    for pr in textenc.check_lines(w, 252):
        report.append('poop: %s' % pr)
    msg = textenc.encode_msg(w)
    body = bytearray(body)
    at = (len(body) + 3) & ~3
    txt = at + 12
    # window, then the text through a redirect (as jiji.script), then the end
    code = b'\x1b\x05' + struct.pack('<BBBBhh', 0x1a, 0, 0x16, 0, txt - (at + 4), 6) + b'\xfe\x00'
    assert len(code) == 12
    body[len(body):] = bytes(at - len(body)) + code + msg + bytes(len(msg) & 1)
    _off = at
    assert at < 0x8000
    return bytes(body)


def patch_exe(exe):
    import hazards
    assert _off is not None, 'patch_section first'
    s, pend = syms(_off)
    c = assemble(SRC, POO_AT, s)
    assert not hazards.check(c, POO_AT)
    assert pend + 4 <= POO_END
    o = engine.off(POO_AT)
    assert exe[o:o + len(c) + 4] == bytes(len(c) + 4), 'poop region not free'
    exe[o:o + len(c)] = c
    for at, old, fn in ((WAKE_CALL, 0x800a8e34, 'poo_wake'), (TICK_CALL, 0x800ab5b8, 'poo_tick')):
        k = engine.off(at)
        assert struct.unpack_from('<I', exe, k)[0] == 0x0c000000 | (old & 0x3ffffff) >> 2, hex(at)
        tgt = POO_AT if fn == 'poo_wake' else POO_AT + len(assemble(SRC.split('poo_tick:')[0], POO_AT, s))
        struct.pack_into('<I', exe, k, 0x0c000000 | (tgt & 0x3ffffff) >> 2)
