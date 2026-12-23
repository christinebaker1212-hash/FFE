"""Strings inside a PS-X EXE: where they are, every reference to them, and repointing."""
import struct, re
from bisect import bisect_right

SJ = rb'(?:\x81[\x40-\xfc]|[\x82-\x9f\xe0-\xea][\x40-\x7e\x80-\xfc])'
STR = re.compile(rb'(?:' + SJ + rb'|[\x20-\x7e\n])+')


class Refs:
    """word references and lui/addiu pairs of a program (computed once on the original file)"""
    def __init__(s, exe):
        s.base, size = struct.unpack_from('<II', exe, 24); s.exe = exe; W = s.W = struct.unpack_from('<%dI' % (size // 4), exe, 0x800)
        s.words = {}; s.pairs = {}; end = s.base + size
        for i, w in enumerate(W):
            if s.base <= w < end: s.words.setdefault(w, []).append(s.base + 4 * i)
        for i, w in enumerate(W):
            if w >> 26 != 15 or w >> 21 & 31: continue
            r = w >> 16 & 31; h = (w & 0xffff) << 16; users = []; todo = [(i + 1, 0)]; seen = set()
            while todo:                          # follow the register until it is overwritten
                j, n = todo.pop()
                while 0 <= j < len(W) and n < 400 and j not in seen:
                    seen.add(j); n += 1; v = W[j]; o = v >> 26; rs, rt, rd = v >> 21 & 31, v >> 16 & 31, v >> 11 & 31
                    kill = False
                    if o in (9, 8, 13) and rs == r:
                        a = h | v & 0xffff if o == 13 else h + ((v & 0xffff) ^ 0x8000) - 0x8000; users.append((s.base + 4 * j, a & 0xffffffff, 'a')); kill = rt == r
                    elif 32 <= o <= 46 and rs == r: users.append((s.base + 4 * j, (h + ((v & 0xffff) ^ 0x8000) - 0x8000) & 0xffffffff, 'm')); kill = o < 40 and rt == r
                    elif o == 0 and r in (rs, rt): users.append((s.base + 4 * j, None, 'x')); kill = rd == r
                    elif o in (8, 9, 10, 11, 12, 13, 14, 15) or 32 <= o < 40: kill = rt == r
                    elif o == 0: kill = rd == r and v & 63 not in (8, 24, 25, 26, 27, 17, 19)
                    if o in (1, 4, 5, 6, 7):
                        t = j + 1 + (((v & 0xffff) ^ 0x8000) - 0x8000)
                        if r in (rs, rt if o in (4, 5) else -1): users.append((s.base + 4 * j, None, 'x'))
                        todo.append((t, n))
                        if v >> 16 == 0x1000: j += 1; W1 = W[j]; seen.add(j); s._delay(W1, j, r, h, users); break
                    if o == 2:
                        t = ((v & 0x3ffffff) << 2 | 0x80000000) - s.base >> 2; j += 1; s._delay(W[j], j, r, h, users); todo.append((t, n)); break
                    if o == 0 and v & 63 == 8: j += 1; s._delay(W[j], j, r, h, users); break
                    if o == 3:                    # call: caller-saved registers die after the delay slot
                        j += 1; s._delay(W[j], j, r, h, users); seen.add(j)
                        if r in range(1, 16) or r in (24, 25): break
                        j += 1; continue
                    if kill: break
                    j += 1
            for u in set(users):
                if u[1] is not None and s.base <= u[1] < end: s.pairs.setdefault(u[1], []).append((s.base + 4 * i, u[0], u[2], len(set(users))))
    def _delay(s, v, j, r, h, users):
        o = v >> 26; rs = v >> 21 & 31; rt = v >> 16 & 31
        if o in (8, 9, 13) and rs == r: users.append((s.base + 4 * j, (h | v & 0xffff if o == 13 else h + ((v & 0xffff) ^ 0x8000) - 0x8000) & 0xffffffff, 'a'))
        elif 32 <= o <= 46 and rs == r: users.append((s.base + 4 * j, (h + ((v & 0xffff) ^ 0x8000) - 0x8000) & 0xffffffff, 'm'))
        elif o == 0 and r in (rs, rt): users.append((s.base + 4 * j, None, 'x'))


def strings(exe, lo=0x800, hi=None, need=1):
    """NUL-terminated strings with at least `need` double-byte characters, 4-aligned: (va, bytes, room)"""
    base, size = struct.unpack_from('<II', exe, 24); p = lo; hi = hi or 0x800 + size; R = []
    while p < hi:
        if exe[p] and not (p and exe[p - 1]):
            m = STR.match(exe, p)
            if m and exe[m.end()] == 0 and p % 4 == 0 and len(re.findall(SJ, m.group())) >= need:
                e = m.end(); q = e
                while q < hi and exe[q] == 0 and q < (e + 4 & ~3): q += 1
                R.append((p - 0x800 + base, m.group(), q - p)); p = q; continue
        p += 1
    return R


def repoint(x, refs, old, new):
    """x: cpatch.Exe.  Every reference to old now gives new."""
    n = 0
    for a in refs.words.get(old, []): x.poke(a, new, old); n += 1
    done = set()
    for hi, lo, kind, users in refs.pairs.get(old, []):
        assert kind == 'a', (hex(old), hex(lo), kind)
        if lo in done: continue
        others = {h for h, l, k, u in refs.pairs[old] if l == lo}
        v = x.word(lo); op = v >> 26; h = new >> 16 if op == 13 else new + 0x8000 >> 16
        if (x.word(hi) & 0xffff) != h:
            assert users == 1 and len(others) == 1, ('shared lui', hex(old), hex(hi), users); x.put(hi, struct.pack('<H', h))
        x.put(lo, struct.pack('<H', new & 0xffff)); done.add(lo); n += 1
    assert n, ('no reference', hex(old)); return n
