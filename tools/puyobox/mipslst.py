"""MIPS listing of a PS-X EXE with resolved lui/addiu addresses and strings, for reading and grepping.
usage: dis.py FILE.EXE OUT.lst"""
import struct, sys
from capstone import Cs, CS_ARCH_MIPS, CS_MODE_MIPS32, CS_MODE_LITTLE_ENDIAN

def load(path):
    b = open(path, 'rb').read(); base, size = struct.unpack_from('<II', b, 0x18); return base, b[0x800:0x800 + size]

def string(d, o):
    e = d.find(b'\0', o, o + 80)
    if e <= o + 1: return None
    try: s = d[o:e].decode('cp932')
    except UnicodeDecodeError: return None
    return s if all(c.isprintable() or c in '\n\t' for c in s) else None

def main(path, out):
    base, d = load(path); md = Cs(CS_ARCH_MIPS, CS_MODE_MIPS32 | CS_MODE_LITTLE_ENDIAN); hi = {}; L = []; calls = set()
    for o in range(0, len(d) - 3, 4):
        w = struct.unpack_from('<I', d, o)[0]
        if w >> 26 == 3: calls.add((w & 0x3FFFFFF) << 2 | 0x80000000)
    for o in range(0, len(d) - 3, 4):
        a = base + o; w = struct.unpack_from('<I', d, o)[0]; op = w >> 26; rs, rt = w >> 21 & 31, w >> 16 & 31; imm = w & 0xFFFF; s = imm - 0x10000 if imm & 0x8000 else imm; note = ''
        i = next(md.disasm(d[o:o + 4], a), None)
        if op == 15: hi[rt] = imm << 16
        elif op in (9, 13) and rs in hi:
            v = (hi[rs] + s if op == 9 else hi[rs] | imm) & 0xFFFFFFFF
            if rt != rs or True: note = '; =%08X' % v
            t = string(d, v - base) if base <= v < base + len(d) else None
            if t: note += ' ' + repr(t)
            if rt == rs: hi.pop(rt)
        elif op >= 32 and rs in hi: note = '; [%08X]' % ((hi[rs] + s) & 0xFFFFFFFF); hi.pop(rt, None) if op < 40 else None
        if a in calls: L.append('\n%08X: <<<' % a)
        L.append('%08X  %08x  %-34s%s' % (a, w, (i.mnemonic + ' ' + i.op_str) if i else '.word', note))
    open(out, 'w').write('\n'.join(L))

if __name__ == '__main__': main(*sys.argv[1:3])
