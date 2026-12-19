"""MIPS (R3000) disassembly helpers for PS-X EXE and overlay files."""
import struct, sys, capstone

md = capstone.Cs(capstone.CS_ARCH_MIPS, capstone.CS_MODE_MIPS32 + capstone.CS_MODE_LITTLE_ENDIAN)

def exe_info(b):
    assert b[:8] == b'PS-X EXE'
    pc, gp, taddr, tsize = struct.unpack_from('<IIII', b, 0x10)
    return pc, gp, taddr, tsize

def load_exe(path):
    b = open(path, 'rb').read()
    pc, gp, taddr, tsize = exe_info(b)
    return taddr, b[0x800:0x800 + tsize]

def dis(code, base, start, n):
    off = start - base
    out = []
    for i in range(n):
        w = code[off + 4*i: off + 4*i + 4]
        if len(w) < 4: break
        ins = list(md.disasm(w, start + 4*i))
        if ins:
            out.append('%08x: %08x  %s %s' % (start + 4*i, struct.unpack('<I', w)[0], ins[0].mnemonic, ins[0].op_str))
        else:
            out.append('%08x: %08x  .word' % (start + 4*i, struct.unpack('<I', w)[0]))
    return '\n'.join(out)

if __name__ == '__main__':
    path = sys.argv[1]; start = int(sys.argv[2], 16); n = int(sys.argv[3])
    base = int(sys.argv[4], 16) if len(sys.argv) > 4 else None
    if base is None:
        base, code = load_exe(path)
    else:
        code = open(path, 'rb').read()
    print(dis(code, base, start, n))
