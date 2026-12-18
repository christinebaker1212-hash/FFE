"""A few MIPS R3000 instruction encoders (for the small code patches the inserters make)."""
R = {n: i for i, n in enumerate('zero at v0 v1 a0 a1 a2 a3 t0 t1 t2 t3 t4 t5 t6 t7 s0 s1 s2 s3 s4 s5 s6 s7 t8 t9 k0 k1 gp sp fp ra'.split())}

def _r(rs, rt, rd, sh, fn): return (R[rs] << 21) | (R[rt] << 16) | (R[rd] << 11) | (sh << 6) | fn
def _i(op, rs, rt, imm): return (op << 26) | (R[rs] << 21) | (R[rt] << 16) | (imm & 0xFFFF)

def nop(): return 0
def addu(rd, rs, rt): return _r(rs, rt, rd, 0, 0x21)
def subu(rd, rs, rt): return _r(rs, rt, rd, 0, 0x23)
def sra(rd, rt, sh): return _r('zero', rt, rd, sh, 0x03)
def addiu(rt, rs, imm): return _i(0x09, rs, rt, imm)
def lw(rt, off, rs): return _i(0x23, rs, rt, off)
def sw(rt, off, rs): return _i(0x2B, rs, rt, off)
def lbu(rt, off, rs): return _i(0x24, rs, rt, off)
def j(addr): return (0x02 << 26) | ((addr >> 2) & 0x3FFFFFF)
def jal(addr): return (0x03 << 26) | ((addr >> 2) & 0x3FFFFFF)
def bgez(rs, here, target): return (0x01 << 26) | (R[rs] << 21) | (1 << 16) | (((target - here - 4) >> 2) & 0xFFFF)

def assemble(base, lines):
    """lines: callables of the address of that instruction (or plain words)."""
    import struct
    out = bytearray()
    for k, ins in enumerate(lines):
        w = ins(base + 4 * k) if callable(ins) else ins
        out += struct.pack('<I', w)
    return bytes(out)

def sll(rd, rt, sh): return _r('zero', rt, rd, sh, 0x00)
def srl(rd, rt, sh): return _r('zero', rt, rd, sh, 0x02)
def sllv(rd, rt, rs): return _r(rs, rt, rd, 0, 0x04)
def or_(rd, rs, rt): return _r(rs, rt, rd, 0, 0x25)
def and_(rd, rs, rt): return _r(rs, rt, rd, 0, 0x24)
def xor(rd, rs, rt): return _r(rs, rt, rd, 0, 0x26)
def nor(rd, rs, rt): return _r(rs, rt, rd, 0, 0x27)
def slt(rd, rs, rt): return _r(rs, rt, rd, 0, 0x2A)
def sltu(rd, rs, rt): return _r(rs, rt, rd, 0, 0x2B)
def jr(rs): return _r(rs, 'zero', 'zero', 0, 0x08)
def jalr(rs): return _r(rs, 'zero', 'ra', 0, 0x09)
def lui(rt, imm): return _i(0x0F, 'zero', rt, imm)
def ori(rt, rs, imm): return _i(0x0D, rs, rt, imm)
def andi(rt, rs, imm): return _i(0x0C, rs, rt, imm)
def slti(rt, rs, imm): return _i(0x0A, rs, rt, imm)
def sltiu(rt, rs, imm): return _i(0x0B, rs, rt, imm)
def lb(rt, off, rs): return _i(0x20, rs, rt, off)
def lh(rt, off, rs): return _i(0x21, rs, rt, off)
def lhu(rt, off, rs): return _i(0x25, rs, rt, off)
def sb(rt, off, rs): return _i(0x28, rs, rt, off)
def sh(rt, off, rs): return _i(0x29, rs, rt, off)
def _b(op, rs, rt, here, target): return (op << 26) | (R[rs] << 21) | (R[rt] << 16) | (((target - here - 4) >> 2) & 0xFFFF)
def beq(rs, rt, here, target): return _b(0x04, rs, rt, here, target)
def bne(rs, rt, here, target): return _b(0x05, rs, rt, here, target)
def blez(rs, here, target): return _b(0x06, rs, 'zero', here, target)
def bgtz(rs, here, target): return _b(0x07, rs, 'zero', here, target)
def bltz(rs, here, target): return (0x01 << 26) | (R[rs] << 21) | (((target - here - 4) >> 2) & 0xFFFF)

def prog(base, items):
    """Two-pass assembly with labels: a str item is a label at that point; a callable item gets
    (pc, labels) and returns a word; an int is a literal word.  Returns (bytes, labels)."""
    import struct
    L = {}; pc = base
    for it in items:
        if isinstance(it, str): L[it] = pc
        else: pc += 4
    out = bytearray(); pc = base
    for it in items:
        if isinstance(it, str): continue
        w = it(pc, L) if callable(it) else it
        out += struct.pack('<I', w); pc += 4
    check_load_delay(out, base)
    return bytes(out), L

LOADS = {0x20, 0x21, 0x23, 0x24, 0x25}          # lb lh lw lbu lhu

def reads(w):
    """Registers an instruction reads (enough of the R3000 set for the code built here)."""
    op, rs, rt = w >> 26, (w >> 21) & 31, (w >> 16) & 31
    if w == 0 or op in (0x02, 0x03, 0x0F): return set()          # nop, j, jal, lui
    if op == 0: return {rt} if (w & 0x3F) in (0, 2, 3) else {rs, rt}   # shifts by sa read rt
    if op in (0x04, 0x05) or op >= 0x28: return {rs, rt}           # beq/bne, stores
    return {rs}                                                    # immediates, loads, regimm

def check_load_delay(code, base):
    """The R3000 loads with a delay: the instruction right after a load still sees the old
    register.  Refuse code that reads a loaded register there, and loads into a jump's delay
    slot (the target's first instruction would be the one to see the old value)."""
    import struct
    ws = [struct.unpack_from('<I', code, i)[0] for i in range(0, len(code), 4)]
    for i, w in enumerate(ws):
        if w >> 26 not in LOADS: continue
        rt = (w >> 16) & 31
        if i and (ws[i - 1] >> 26 in (0x02, 0x03) or (ws[i - 1] >> 26 == 0 and ws[i - 1] & 0x3F in (8, 9))):
            raise ValueError('load in a jump delay slot at %08X' % (base + 4 * i))
        if i + 1 < len(ws) and rt and rt in reads(ws[i + 1]):
            raise ValueError('load-use hazard at %08X' % (base + 4 * i))
