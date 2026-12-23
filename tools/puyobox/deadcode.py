"""Functions of a PS-X EXE that nothing refers to: free space for patches.

The code is cut after every `jr ra`; pieces joined by branches or jumps form one function.  A function is dead when
no jal, j, branch, data word or lui/addiu/ori/load pair anywhere else in the program gives an address inside it."""
import struct, sys, bisect


def scan(exe):
    pc, = struct.unpack_from('<I', exe, 16); base, size = struct.unpack_from('<II', exe, 24)
    W = struct.unpack_from('<%dI' % (size // 4), exe, 0x800); N = len(W); end = base + 4 * N
    ret = [i for i, w in enumerate(W) if w == 0x03e00008]; last = max(ret) + 2
    first = min((w & 0x3ffffff) << 2 | 0x80000000 for w in W if w >> 26 == 3 and base <= ((w & 0x3ffffff) << 2 | 0x80000000) < end)
    first = (min(first, pc) - base) // 4
    cuts = sorted({first} | {i + 2 for i in ret if first <= i} | {last}); seg = lambda i: bisect.bisect_right(cuts, i) - 1
    par = list(range(len(cuts)))
    def root(x):
        while par[x] != x: par[x] = par[par[x]]; x = par[x]
        return x
    high = {}; refs = []                                   # (from word, to word)
    for i, w in enumerate(W):
        op = w >> 26; t = None
        if base <= w < end: refs.append((i, (w - base) // 4))
        if not first <= i < last: continue
        if op in (2, 3): t = (((w & 0x3ffffff) << 2 | 0x80000000) - base) // 4
        elif op in (1, 4, 5, 6, 7): t = i + 1 + (((w & 0xffff) ^ 0x8000) - 0x8000)
        elif op == 15: high.setdefault(w >> 16 & 31, {})[(w & 0xffff) << 16] = i
        if op in (8, 9, 13, 32, 33, 34, 35, 36, 37, 38, 40, 41, 42, 43, 46):
            # with every upper half this register was given in the last 3000 instructions (functions here are long)
            for h, k in high.get(w >> 21 & 31, {}).items():
                if i - k > 3000: continue
                a = h | w & 0xffff if op == 13 else h + ((w & 0xffff) ^ 0x8000) - 0x8000
                if base <= a < end: refs.append((i, (a - base) // 4)); refs.append((k, (a - base) // 4))
        if t is None or not 0 <= t < N: continue
        refs.append((i, t))
        if op != 3 and first <= t < last and seg(t) != seg(i): par[root(seg(t))] = root(seg(i))
    live = {root(seg((pc - base) // 4))}
    grow = True; out = {}
    for f, t in refs:
        if first <= t < last:
            b = root(seg(t)); a = root(seg(f)) if first <= f < last else None
            if a != b: out.setdefault(b, set()).add(a)
    # code that a library copies elsewhere (into the kernel): lui/addiu start, lui/addiu end right behind each other
    kept = []
    for i in range(first, last - 3):
        a, b, c, d = W[i:i + 4]
        if a >> 26 == c >> 26 == 15 and b >> 26 == d >> 26 == 9 and b >> 21 & 31 == a >> 16 & 31 and d >> 21 & 31 == c >> 16 & 31:
            v = lambda h, l: ((h & 0xffff) << 16) + ((l & 0xffff) ^ 0x8000) - 0x8000
            p, q = v(a, b), v(c, d)
            if base + 4 * first <= p < q < min(p + 0x800, base + 4 * last): kept.append((p, q))
    dead = []
    for k in range(len(cuts) - 1):
        if root(k) not in out and root(k) not in live:
            s, e = cuts[k], cuts[k + 1]
            if any(base + 4 * s < q and p < base + 4 * e for p, q in kept): continue
            if dead and dead[-1][1] == base + 4 * s: dead[-1][1] = base + 4 * e
            else: dead.append([base + 4 * s, base + 4 * e])
    return [(a, b - a) for a, b in dead if b - a >= 32]


if __name__ == '__main__':
    for f in sys.argv[1:]:
        d = scan(open(f, 'rb').read()); print(f.split('/')[-1], len(d), 'chunks', sum(n for _, n in d), 'bytes;', ' '.join('%x:%d' % x for x in sorted(d, key=lambda x: -x[1])[:8]))
