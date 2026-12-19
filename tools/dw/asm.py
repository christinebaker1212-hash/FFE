"""Tiny wrapper around keystone for R3000 patches (noreorder: write delay slots yourself)."""
import re
import keystone

_ks = keystone.Ks(keystone.KS_ARCH_MIPS, keystone.KS_MODE_MIPS32 + keystone.KS_MODE_LITTLE_ENDIAN)


def assemble(src, base, syms=None):
    syms = syms or {}
    def sub(m):
        k = m.group(1)
        v = syms[k]
        return hex(v) if isinstance(v, int) else str(v)
    text = re.sub(r'\{([A-Za-z_][A-Za-z0-9_]*)\}', sub, src)
    lines = []
    for ln in text.split('\n'):
        ln = ln.split('#')[0].rstrip()
        if ln.strip():
            lines.append(ln)
    code = '.set noreorder\n.set noat\n' + '\n'.join(lines)
    enc, cnt = _ks.asm(code, base)
    out = bytes(enc)
    # keystone can expand "jal label" into a GOT call (lw $t9, 0($gp); jalr $t9)
    # depending on process state: never accept that
    import struct
    for i in range(0, len(out) - 3, 4):
        w = struct.unpack_from('<I', out, i)[0]
        if w & 0xffff0000 == 0x8f990000 and 'lw $t9' not in src:
            raise ValueError('assembler produced a GOT load at +0x%x' % i)
    return out
