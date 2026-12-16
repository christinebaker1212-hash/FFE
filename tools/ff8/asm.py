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
