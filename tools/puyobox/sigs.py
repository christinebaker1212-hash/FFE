"""The programs of the disc share their source.  Finds a function of one program in another one, and carries the
addresses of its callees and variables over."""
import struct
from collections import Counter


class Prog:
    def __init__(s, exe):
        s.base, size = struct.unpack_from('<II', exe, 24); s.W = struct.unpack_from('<%dI' % (size // 4), exe, 0x800); s.exe = exe; s.idx = None
    def i(s, va): return (va - s.base) // 4
    def end(s, va):
        """index behind the function at va: the first jr ra that no branch jumps over"""
        i = k = s.i(va); far = i
        while 1:
            w = s.W[k]; op = w >> 26
            if op in (1, 4, 5, 6, 7): far = max(far, k + 1 + (((w & 0xffff) ^ 0x8000) - 0x8000))
            if w == 0x03e00008 and far <= k: return k + 2
            k += 1


def mask(w):
    op = w >> 26
    if op in (2, 3): return op << 26
    if op == 15 or 8 <= op <= 14 and w >> 21 & 31 not in (0, 29) or 32 <= op <= 46 and w >> 21 & 31 != 29: return w & 0xffff0000
    return w


def find(A, B, va, need=1.0):
    """address in B of A's function at va (None if there is no single match)"""
    i = A.i(va); n = A.end(va) - i; P = [mask(w) for w in A.W[i:i + n]]
    if B.idx is None:
        B.m = [mask(w) for w in B.W]; B.idx = {}
        for k in range(len(B.m) - 2): B.idx.setdefault(tuple(B.m[k:k + 3]), []).append(k)
    C = Counter()
    for o in range(0, n - 2):
        for k in B.idx.get(tuple(P[o:o + 3]), []) if len(B.idx.get(tuple(P[o:o + 3]), [])) < 400 else []: C[k - o] += 1
    R = sorted(((sum(x == y for x, y in zip(P, B.m[k:k + n])) / n, k) for k, _ in C.most_common(6) if k >= 0), reverse=True)
    if not R or R[0][0] < need or len(R) > 1 and R[1][0] == R[0][0]: return None
    return B.base + 4 * R[0][1]


def carry(A, B, va, vb):
    """{address in A: address in B} for everything the function at va refers to"""
    i, j = A.i(va), B.i(vb); n = A.end(va) - i; M = {}; ra = {}; rb = {}; sx = lambda w: ((w & 0xffff) ^ 0x8000) - 0x8000
    for k in range(n):
        a, b = A.W[i + k], B.W[j + k]
        if mask(a) != mask(b): continue
        op = a >> 26
        if op in (2, 3): M[(a & 0x3ffffff) << 2 | 0x80000000] = (b & 0x3ffffff) << 2 | 0x80000000
        elif op == 15: ra[a >> 16 & 31] = (a & 0xffff) << 16; rb[a >> 16 & 31] = (b & 0xffff) << 16
        elif (8 <= op <= 13 or 32 <= op <= 46) and a >> 21 & 31 in ra:
            r = a >> 21 & 31; x, y = ra[r], rb[r]
            if x >> 24 == 0x80 and op != 12: M.setdefault((x | a & 0xffff if op == 13 else x + sx(a)) & 0xffffffff, (y | b & 0xffff if op == 13 else y + sx(b)) & 0xffffffff)
            if op < 40 and a >> 16 & 31 in ra and op not in (8, 9, 13): ra.pop(a >> 16 & 31); rb.pop(a >> 16 & 31)
    return M
