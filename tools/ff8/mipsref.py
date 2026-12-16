"""Find and move the absolute addresses that MIPS code builds with lui + a 16-bit immediate.

The compiler loads a data address as `lui rt, hi` followed (soon after) by `addiu/ori rX, rt, lo`
or a load/store `op rX, lo(rt)`.  lui_uses() pairs every lui with the instructions that use its
register as a base until the register is written again; relocate() rewrites those immediates so
that every address inside [lo, hi) moves by the same delta."""
import struct

LOADSTORE = {32, 33, 34, 35, 36, 37, 38, 40, 41, 42, 43, 46}
WRITES_RT = {8, 9, 10, 11, 12, 13, 14, 15, 32, 33, 34, 35, 36, 37, 38}

def _w(code, o): return struct.unpack_from('<I', code, o)[0]

def _value(hi, w):
    op = w >> 26; imm = w & 0xFFFF
    return (hi << 16) + (imm if op == 13 else (imm ^ 0x8000) - 0x8000) & 0xFFFFFFFF

def lui_uses(code, start=0, end=None, window=16):
    """[(lui offset, [(use offset, address)])] for every lui in code[start:end]."""
    end = len(code) - 4 if end is None else end
    out = []
    for o in range(start, end, 4):
        w = _w(code, o)
        if w >> 26 != 15 or (w >> 21) & 31: continue
        rt = (w >> 16) & 31; hi = w & 0xFFFF
        if rt == 0: continue
        uses = []
        for k in range(1, window + 1):
            q = o + 4 * k
            if q + 4 > len(code): break
            v = _w(code, q); op = v >> 26
            if (op in LOADSTORE or op in (9, 13)) and (v >> 21) & 31 == rt:
                uses.append((q, _value(hi, v)))
            # register overwritten?
            if op == 0:
                fn = v & 63
                if fn == 8 and k > 1: break                    # jr: end of the routine
                if (v >> 11) & 31 == rt and fn not in (8, 24, 25, 26, 27): break
            elif op in WRITES_RT and (v >> 16) & 31 == rt: break
            elif op == 3 and rt in (31,): break
        if uses: out.append((o, uses))
    return out

def relocate(code, lo, hi, delta, start=0, end=None):
    """Move every lui-built address in [lo, hi) by delta.  Returns the number of uses patched.
    A lui whose register also builds an address outside the range is an error."""
    code_b = bytes(code)
    n = 0
    for o, uses in lui_uses(code_b, start, end):
        inr = [lo <= a < hi for q, a in uses]
        if not any(inr): continue
        if not all(inr):
            raise ValueError('lui at %X also used outside [%X,%X)' % (o, lo, hi))
        new = [(q, (a + delta) & 0xFFFFFFFF) for q, a in uses]
        ops = {_w(code_b, q) >> 26 for q, a in uses}
        if 13 in ops:
            his = {a >> 16 for q, a in new}
        else:
            his = {((a + 0x8000) >> 16) & 0xFFFF for q, a in new}
        if len(his) != 1: raise ValueError('lui at %X: new addresses need different high halves' % o)
        h = his.pop()
        struct.pack_into('<I', code, o, (_w(code_b, o) & 0xFFFF0000) | h)
        for q, a in new:
            v = _w(code_b, q)
            struct.pack_into('<I', code, q, (v & 0xFFFF0000) | ((a - (h << 16)) & 0xFFFF))
            n += 1
    return n

def remap(code, fn, start=0, end=None):
    """Like relocate, with a function giving each address its new value (None = unchanged)."""
    code_b = bytes(code)
    n = 0
    for o, uses in lui_uses(code_b, start, end):
        new = [(q, fn(a)) for q, a in uses]
        moved = [a is not None for q, a in new]
        if not any(moved): continue
        if not all(moved): raise ValueError('lui at %X builds moved and unmoved addresses' % o)
        his = {((a + 0x8000) >> 16) & 0xFFFF for q, a in new}
        if any(_w(code_b, q) >> 26 == 13 for q, a in new): raise ValueError('ori use at %X' % o)
        if len(his) != 1: raise ValueError('lui at %X: new addresses need different high halves' % o)
        h = his.pop()
        struct.pack_into('<I', code, o, (_w(code_b, o) & 0xFFFF0000) | h)
        for q, a in new:
            struct.pack_into('<I', code, q, (_w(code_b, q) & 0xFFFF0000) | ((a - (h << 16)) & 0xFFFF))
            n += 1
    return n
