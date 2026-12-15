"""Replacement for the text renderer at 0x8004767C (same interface).

    v0 = render(a0 = string, a1 = VRAM x, a2 = VRAM y, a3 = width limit in 8-px cells)

Draws one line into the 256x16 4bpp buffer at 0x800B6C58 and uploads it with
LoadImage (RECT x=a1, y=a2, w=64, h=16), exactly like the original.
- bytes 0x20-0x7F: proportional Latin font; a font set is widths[96] followed by
  bitmaps[96*12] (see font.blob); FONT_N is the normal set, FONT_C the condensed one.
  The 12 rows go to buffer rows 2-13, centred in the 16-row line as the kanji were
- bytes 0x80-0xFF: Shift-JIS pair through the BIOS font (Krom2RawAdd), 16 px advance
- 0x01 / 0x02: condensed Latin set on / off
- 0x03: monospaced from here on: each Latin glyph centred in an 8-px cell, as
  the original 8x12 font drew (for printf lines whose fields sit in fixed cells)
- 0x10-0x1F: move the pen to x = (byte & 15) * 16 (tab stops for columns)
- any other byte < 0x20 ends the line (so '\\n' and NUL both stop it)
Every inked pixel is drawn as colour 1 with a colour-2 shadow one pixel to its
right, as the original did; ink replaces a shadow, a shadow never covers ink
(OR-ing the two would make colour 3 where strokes touch). Returns the drawn width in pixels.
"""

ORIG = 0x8004767C
ORIG_END = 0x80047988   # first byte after the original routine

MEMSET = 0x800463B0
LOADIMAGE = 0x8005BB08
KROM = 0x8005C0B0
BUF = 0x800B6C58


def hi(a):
    return ((a + 0x8000) >> 16) & 0xffff


def lo(a):
    v = a & 0xffff
    return v - 0x10000 if v & 0x8000 else v


def source(font_n, font_c):
    return f"""
.set noreorder
    addiu $sp, $sp, -0x40
    sw $s7, 0x38($sp)
    sw $ra, 0x34($sp)
    sw $s6, 0x30($sp)
    sw $s5, 0x2c($sp)
    sw $s4, 0x28($sp)
    sw $s3, 0x24($sp)
    sw $s2, 0x20($sp)
    sw $s1, 0x1c($sp)
    sw $s0, 0x18($sp)
    move $s1, $a0
    sh $a1, 0x10($sp)
    sh $a2, 0x12($sp)
    addiu $v0, $zero, 0x40
    sh $v0, 0x14($sp)
    addiu $v0, $zero, 0x10
    sh $v0, 0x16($sp)
    sll $s6, $a3, 3
    lui $s2, {hi(BUF)}
    addiu $s2, $s2, {lo(BUF)}
    move $a0, $s2
    jal {MEMSET}
    addiu $a1, $zero, 0x880
    move $s0, $zero
    sw $zero, 0x3c($sp)
    lui $s7, {hi(font_n)}
    addiu $s7, $s7, {lo(font_n)}
next:
    slt $v0, $s0, $s6
    beq $v0, $zero, done
    nop
    lbu $v1, 0($s1)
    nop
    sltiu $v0, $v1, 0x20
    bne $v0, $zero, ctrl
    sltiu $v0, $v1, 0x80
    beq $v0, $zero, kanji
    addiu $v1, $v1, -0x20
    addiu $s1, $s1, 1
    addu $t0, $s7, $v1
    lbu $s5, 0($t0)
    sll $t1, $v1, 1
    addu $t1, $t1, $v1
    sll $t1, $t1, 2
    addu $s4, $s7, $t1
    addiu $s4, $s4, 96
    addiu $s3, $zero, 12
    addiu $a3, $zero, 0x100
    lw $t0, 0x3c($sp)
    move $a2, $zero
    beq $t0, $zero, draw
    addiu $t9, $zero, 1
    addiu $t0, $zero, 8
    subu $a2, $t0, $s5
    sra $a2, $a2, 1
    b draw
    move $s5, $t0
kanji:
    lbu $a0, 0($s1)
    lbu $v0, 1($s1)
    sll $a0, $a0, 8
    jal {KROM}
    or $a0, $a0, $v0
    addiu $s1, $s1, 2
    move $s4, $v0
    addiu $s3, $zero, 15
    addiu $s5, $zero, 16
    move $a3, $zero
    move $a2, $zero
    addiu $t9, $zero, 2
draw:
    move $t8, $zero
rowloop:
    lbu $t0, 0($s4)
    addiu $t1, $zero, 1
    beq $t9, $t1, onebyte
    sll $t0, $t0, 8
    lbu $t1, 1($s4)
    nop
    or $t0, $t0, $t1
onebyte:
    addu $s4, $s4, $t9
    sll $t2, $t8, 7
    addu $t2, $t2, $s2
    addu $t2, $t2, $a3
    addu $t3, $s0, $a2
    ori $t4, $zero, 0x8000
bitloop:
    and $t5, $t0, $t4
    beq $t5, $zero, skip
    sltiu $t5, $t3, 255
    beq $t5, $zero, skip
    srl $t6, $t3, 1
    addu $t6, $t6, $t2
    andi $t7, $t3, 1
    lbu $t5, 0($t6)
    bne $t7, $zero, odd
    nop
    andi $t5, $t5, 0xF0
    bne $t5, $zero, evst
    ori $t5, $t5, 0x01
    ori $t5, $t5, 0x20
evst:
    b skip
    sb $t5, 0($t6)
odd:
    andi $t5, $t5, 0x0F
    ori $t5, $t5, 0x10
    sb $t5, 0($t6)
    lbu $t5, 1($t6)
    nop
    andi $t7, $t5, 0x0F
    bne $t7, $zero, skip
    nop
    ori $t5, $t5, 0x02
    sb $t5, 1($t6)
skip:
    srl $t4, $t4, 1
    bne $t4, $zero, bitloop
    addiu $t3, $t3, 1
    addiu $t8, $t8, 1
    bne $t8, $s3, rowloop
    nop
    b next
    addu $s0, $s0, $s5
ctrl:
    addiu $s1, $s1, 1
    addiu $v0, $zero, 1
    beq $v1, $v0, cond_on
    addiu $v0, $zero, 2
    beq $v1, $v0, cond_off
    addiu $v0, $zero, 3
    beq $v1, $v0, mono_on
    sltiu $v0, $v1, 0x10
    bne $v0, $zero, done
    andi $v0, $v1, 15
    b next
    sll $s0, $v0, 4
cond_on:
    lui $s7, {hi(font_c)}
    b next
    addiu $s7, $s7, {lo(font_c)}
cond_off:
    lui $s7, {hi(font_n)}
    b next
    addiu $s7, $s7, {lo(font_n)}
mono_on:
    addiu $v0, $zero, 1
    b next
    sw $v0, 0x3c($sp)
done:
    addiu $a0, $sp, 0x10
    jal {LOADIMAGE}
    move $a1, $s2
    lw $v1, 0x56c($gp)
    move $v0, $s0
    addiu $v1, $v1, 1
    sw $v1, 0x56c($gp)
    lw $ra, 0x34($sp)
    lw $s6, 0x30($sp)
    lw $s5, 0x2c($sp)
    lw $s4, 0x28($sp)
    lw $s3, 0x24($sp)
    lw $s2, 0x20($sp)
    lw $s1, 0x1c($sp)
    lw $s0, 0x18($sp)
    lw $s7, 0x38($sp)
    jr $ra
    addiu $sp, $sp, 0x40
"""


def assemble(src, addr):
    import keystone
    ks = keystone.Ks(keystone.KS_ARCH_MIPS, keystone.KS_MODE_MIPS32 + keystone.KS_MODE_LITTLE_ENDIAN)
    enc, _ = ks.asm(src, addr)
    return bytes(enc)


def build(font_n, font_c):
    code = assemble(source(font_n, font_c), ORIG)
    assert ORIG + len(code) <= ORIG_END, hex(len(code))
    assert not load_hazards(code, ORIG), load_hazards(code, ORIG)
    return code


# ---------------------------------------------------------------------------
# Three-line text boxes. The original message routine (0x800468B0) and story
# routine (0x80044FF4) cut the text into fixed 32-byte pieces (16 full-width
# characters). The replacements start a new line after each '\n' instead, so
# English lines can use the full 256-pixel width.
MSG = 0x800468B0
MSG_END = 0x80046950
STORY = 0x80044FF4
STORY_END = 0x80045098
RENDER = ORIG


def msg_source():
    """MSG(a0 = text): 3 lines at VRAM x 0x380, y 0xD0/0xE0/0xF0.
    LINES3 (MSG+8)(a0 = text, a1 = VRAM x) is shared with the story routine."""
    return f"""
.set noreorder
    b lines3
    addiu $a1, $zero, 0x380
lines3:
    addiu $sp, $sp, -0x20
    sw $ra, 0x1c($sp)
    sw $s2, 0x18($sp)
    sw $s1, 0x14($sp)
    sw $s0, 0x10($sp)
    move $s0, $a0
    move $s1, $a1
    addiu $s2, $zero, 0xd0
line:
    move $a0, $s0
    move $a1, $s1
    move $a2, $s2
    jal {RENDER}
    addiu $a3, $zero, 0x20
scan:
    lbu $t0, 0($s0)
    addiu $t1, $zero, 0x0a
    beq $t0, $zero, nextline
    addiu $s0, $s0, 1
    bne $t0, $t1, scan
    nop
    b nextline2
    nop
nextline:
    addiu $s0, $s0, -1
nextline2:
    addiu $s2, $s2, 0x10
    slti $t0, $s2, 0x100
    bne $t0, $zero, line
    nop
    lw $ra, 0x1c($sp)
    lw $s2, 0x18($sp)
    lw $s1, 0x14($sp)
    lw $s0, 0x10($sp)
    jr $ra
    addiu $sp, $sp, 0x20
"""


def story_source():
    """Story box: same table lookup as the original, then LINES3 at x 0x3C0
    (no sprintf into a 96-byte stack buffer any more)."""
    return f"""
.set noreorder
    lui $v1, 0x8007
    lw $v1, -0x5e94($v1)
    lui $a1, 0x8007
    lw $a1, -0x5e24($a1)
    sll $v1, $v1, 2
    sll $v0, $a1, 3
    addu $v0, $v0, $a1
    sll $v0, $v0, 3
    addu $v1, $v1, $v0
    lui $a2, 0x8006
    addiu $a2, $a2, 0x2ea8
    addu $v1, $v1, $a2
    lw $a0, 0($v1)
    j {MSG + 8}
    addiu $a1, $zero, 0x3c0
"""


def build_boxes():
    m = assemble(msg_source(), MSG)
    s = assemble(story_source(), STORY)
    assert not load_hazards(m, MSG) and not load_hazards(s, STORY)
    assert MSG + len(m) <= MSG_END and STORY + len(s) <= STORY_END
    return m, s


def _reads(i):
    """Registers an instruction reads (enough of MIPS I for the checks below)."""
    import capstone.mips as M
    m = i.mnemonic
    all_read = (m.startswith('b') or m in ('sb', 'sh', 'sw', 'swl', 'swr')
                or m in ('jr', 'jalr', 'mult', 'multu', 'div', 'divu', 'mthi', 'mtlo', 'mtc0', 'mtc2'))
    ops = i.operands if all_read else i.operands[1:]
    r = set()
    for op in ops:
        if op.type == M.MIPS_OP_REG:
            r.add(op.reg)
        elif op.type == M.MIPS_OP_MEM:
            r.add(op.mem.base)
    for op in i.operands[:1]:
        if op.type == M.MIPS_OP_MEM:
            r.add(op.mem.base)
    return r


def load_hazards(code, addr):
    """Instructions that read a register loaded by the instruction just before
    them. The R3000 has a load delay slot: such a read gets the old value
    (emulators without load delay, like unicorn, hide this). A load in a branch
    delay slot is checked against the branch target and the fall-through."""
    import capstone
    md = capstone.Cs(capstone.CS_ARCH_MIPS, capstone.CS_MODE_MIPS32 + capstone.CS_MODE_LITTLE_ENDIAN)
    md.detail = True
    ins = {i.address: i for i in md.disasm(code, addr)}
    loads = ('lb', 'lbu', 'lh', 'lhu', 'lw', 'lwl', 'lwr')
    out = []
    for a, i in ins.items():
        if i.mnemonic not in loads:
            continue
        dest = i.operands[0].reg
        nxt = [a + 4]
        prev = ins.get(a - 4)
        if prev is not None and (prev.group(capstone.CS_GRP_JUMP) or prev.mnemonic in ('jal', 'jalr', 'jr', 'j', 'bal')):
            tgt = [op.imm for op in prev.operands if op.type == capstone.mips.MIPS_OP_IMM]
            nxt = tgt[-1:] + ([a + 4] if prev.mnemonic not in ('j', 'b', 'jr', 'jal', 'jalr') else [])
        for n in nxt:
            j = ins.get(n)
            if j is not None and dest in _reads(j):
                out.append((a, n, '%s %s -> %s %s' % (i.mnemonic, i.op_str, j.mnemonic, j.op_str)))
    return out
