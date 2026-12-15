"""Minimal MIPS R3000 (PlayStation) disassembler.
usage: mips.py FILE FILE_OFFSET COUNT [LOAD_ADDR_OF_FILE_OFFSET_0]"""
import struct, sys
R = ['zero','at','v0','v1','a0','a1','a2','a3','t0','t1','t2','t3','t4','t5','t6','t7',
     's0','s1','s2','s3','s4','s5','s6','s7','t8','t9','k0','k1','gp','sp','fp','ra']
def s16(v): return v - 0x10000 if v & 0x8000 else v
def dis(w, pc):
    op = w >> 26; rs = R[w >> 21 & 31]; rt = R[w >> 16 & 31]; rd = R[w >> 11 & 31]
    sh = w >> 6 & 31; fn = w & 63; imm = w & 0xffff; si = s16(imm)
    if w == 0: return 'nop'
    if op == 0:
        n = {0:'sll',2:'srl',3:'sra'}.get(fn)
        if n: return '%s %s,%s,%d' % (n, rd, rt, sh)
        n = {4:'sllv',6:'srlv',7:'srav'}.get(fn)
        if n: return '%s %s,%s,%s' % (n, rd, rt, rs)
        if fn == 8: return 'jr %s' % rs
        if fn == 9: return 'jalr %s,%s' % (rd, rs)
        if fn in (16, 18): return '%s %s' % ({16:'mfhi',18:'mflo'}[fn], rd)
        if fn in (24, 25, 26, 27): return '%s %s,%s' % ({24:'mult',25:'multu',26:'div',27:'divu'}[fn], rs, rt)
        n = {32:'add',33:'addu',34:'sub',35:'subu',36:'and',37:'or',38:'xor',39:'nor',42:'slt',43:'sltu'}.get(fn)
        if n: return '%s %s,%s,%s' % (n, rd, rs, rt)
        if fn == 12: return 'syscall'
        return '.word %08x' % w
    if op == 1:
        n = {0:'bltz',1:'bgez',16:'bltzal',17:'bgezal'}.get(w >> 16 & 31, 'regimm?')
        return '%s %s,%08x' % (n, rs, pc + 4 + si * 4)
    if op in (2, 3): return '%s %08x' % ('j' if op == 2 else 'jal', (pc & 0xf0000000) | (w & 0x3ffffff) << 2)
    if op in (4, 5): return '%s %s,%s,%08x' % ('beq' if op == 4 else 'bne', rs, rt, pc + 4 + si * 4)
    if op in (6, 7): return '%s %s,%08x' % ('blez' if op == 6 else 'bgtz', rs, pc + 4 + si * 4)
    n = {8:'addi',9:'addiu',10:'slti',11:'sltiu'}.get(op)
    if n: return '%s %s,%s,%d' % (n, rt, rs, si)
    n = {12:'andi',13:'ori',14:'xori'}.get(op)
    if n: return '%s %s,%s,0x%x' % (n, rt, rs, imm)
    if op == 15: return 'lui %s,0x%04x' % (rt, imm)
    n = {32:'lb',33:'lh',34:'lwl',35:'lw',36:'lbu',37:'lhu',38:'lwr',40:'sb',41:'sh',42:'swl',43:'sw',50:'lwc2',58:'swc2'}.get(op)
    if n: return '%s %s,%d(%s)' % (n, rt, si, rs)
    if op == 16: return 'cop0 %08x' % w
    if op == 18: return 'cop2 %08x' % w
    return '.word %08x' % w

if __name__ == '__main__':
    d = open(sys.argv[1], 'rb').read(); o = int(sys.argv[2], 0); n = int(sys.argv[3], 0)
    base = int(sys.argv[4], 0) if len(sys.argv) > 4 else 0
    for i in range(n):
        w = struct.unpack_from('<I', d, o + 4 * i)[0]; pc = base + o + 4 * i
        print('%08x  %08x  %s' % (pc, w, dis(w, pc)))
