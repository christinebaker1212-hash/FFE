"""Check MIPS R3000 load-delay hazards: an instruction right after a load must not read
the loaded register (the R3000 still sees the old value). Usage: hazards.py (checks the
engine code block) or import check(code, base)."""
import struct, sys, os
sys.path.insert(0, os.path.dirname(__file__))

LOADS = {0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26}


def reads(w):
    """Registers an instruction reads."""
    op = w >> 26; rs = w >> 21 & 31; rt = w >> 16 & 31; fn = w & 63
    if op == 0:
        if fn in (0x00, 0x02, 0x03):
            return {rt}
        if fn in (0x08, 0x09):
            return {rs}
        if fn in (0x10, 0x12, 0x0c, 0x0d):
            return set()
        return {rs, rt}
    if op == 1:
        return {rs}
    if op in (2, 3, 0x0f):
        return set()
    if op in (4, 5):
        return {rs, rt}
    if op in (6, 7):
        return {rs}
    if op in (0x28, 0x29, 0x2a, 0x2b, 0x2e):
        return {rs, rt}
    if op == 0x12:
        return {rt}
    return {rs}


def check(code, base):
    bad = []
    n = len(code) // 4
    ws = struct.unpack('<%dI' % n, code[:4 * n])
    for i in range(n - 1):
        w = ws[i]
        if w >> 26 in LOADS:
            rt = w >> 16 & 31
            if rt and rt in reads(ws[i + 1]):
                bad.append(base + 4 * i)
    return bad


if __name__ == '__main__':
    import engine
    from asm import assemble
    code = assemble(engine.SRC, engine.CODE, dict(engine.SYMS, FWSYMS=engine.CODE))
    bad = check(code, engine.CODE)
    from mips import dis
    for a in bad:
        print(dis(code, engine.CODE, a, 2))
    print(len(bad), 'hazards')
