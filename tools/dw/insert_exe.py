"""Insert translated EXE / overlay strings.

Each string row (script/dw/exe.json, script/dw/ovl/*.json) is written in place when the
English fits its slot (the original bytes plus the zero padding after them, cut at the
first address anything else references), otherwise it is moved to free space and every
reference (pointer words, lui/lo pairs, gp-relative addiu) is repointed. Strings with
no known reference must fit in place.
"""
import struct, os, sys, collections
sys.path.insert(0, os.path.dirname(__file__))
import exestr, textenc

GP = exestr.GP
GP_LO, GP_HI = GP - 0x8000, GP + 0x7fff
MEM_OPS = (0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x28, 0x29, 0x2a, 0x2b, 0x2e, 0x32, 0x3a)


def s16(x):
    return x - 0x10000 if x & 0x8000 else x


def all_targets(body, base, gp=GP):
    """Every address that code or data in `body` may point at (for slot bounding)."""
    n = len(body) // 4
    words = struct.unpack_from('<%dI' % n, body)
    t = set(w for w in words if 0x80000000 <= w < 0x80200000)
    for i, w in enumerate(words):
        op = w >> 26
        if op == 0x0f:
            rt = (w >> 16) & 31; hi = w & 0xffff
            for j in range(i + 1, min(n, i + 32)):
                x = words[j]; xo = x >> 26
                if (xo in (0x09, 0x0d) + MEM_OPS) and (x >> 21) & 31 == rt:
                    imm = x & 0xffff
                    t.add((hi << 16) | imm if xo == 0x0d else ((hi << 16) + s16(imm)) & 0xffffffff)
                # stop once rt is overwritten
                if (0x08 <= xo <= 0x0f or 0x20 <= xo <= 0x26) and (x >> 16) & 31 == rt:
                    break
                if xo == 0 and (x >> 11) & 31 == rt and x & 0x3f not in (0x08, 0x18, 0x19, 0x1a, 0x1b):
                    break
                if xo == 3 and rt == 31:
                    break
        elif gp is not None and (op == 0x09 or op in MEM_OPS) and (w >> 21) & 31 == 28:
            t.add((gp + s16(w & 0xffff)) & 0xffffffff)
    return t


def encode(en):
    return b'\x0d\x00'.join(textenc.encode_line(l) for l in en.split('\n'))


class Pool:
    def __init__(self):
        self.free = []                      # [start, end)

    def add(self, a, b):
        if b <= a:
            return
        for fr in self.free:                 # merge with touching ranges
            if fr[1] == a:
                self.free.remove(fr); return self.add(fr[0], b)
            if fr[0] == b:
                self.free.remove(fr); return self.add(a, fr[1])
        self.free.append([a, b])

    def alloc(self, n, align, ok=lambda a: True):
        best = None
        for fr in self.free:
            a = (fr[0] + align - 1) & ~(align - 1)
            while a + n <= fr[1] and not ok(a):
                a += align
            if a + n <= fr[1] and ok(a):
                if best is None or fr[1] - fr[0] < best[0][1] - best[0][0]:
                    best = (fr, a)
        if best is None:
            return None
        fr, a = best
        self.free.remove(fr)
        self.add(fr[0], a); self.add(a + n, fr[1])
        return a


class Image:
    """A loaded file: bytearray, RAM base of byte `hdr`, refs into it."""
    def __init__(self, name, data, base, hdr=0, code_end=None, gp=None):
        self.name, self.data, self.base, self.hdr, self.gp = name, data, base, hdr, gp
        self.body_view = bytes(data[hdr:])
        self.code_end = code_end

    def off(self, a):
        return a - self.base + self.hdr

    def put32(self, a, v):
        struct.pack_into('<I', self.data, self.off(a), v)

    def get32(self, a):
        return struct.unpack_from('<I', self.data, self.off(a))[0]


def insert(home, rows, others, pools, report):
    """home: Image holding the strings. others: other Images whose code/data may point
    at home's strings (overlays -> EXE). pools: [(Pool, Image)] tried in order; the
    first must be in home's address space (freed slots are returned to it).
    Returns number of relocated strings."""
    refs = collections.defaultdict(list)          # target -> [(img, kind, where...)]
    targets = set()
    for img in [home] + others:
        R = exestr.refs_map(img.body_view, img.base, gp=img.gp, code_end=img.code_end)
        for a, lst in R.items():
            for r in lst:
                refs[a].append((img,) + r)
        targets |= all_targets(img.body_view, img.base, gp=img.gp)
    # lui sharing: lui address -> set of targets
    lui_users = collections.defaultdict(set)
    for a, lst in refs.items():
        for r in lst:
            if r[1] == 'hilo':
                lui_users[(r[0].name, r[2])].add(a)
    data = home.data
    moved = 0
    pending = []
    rowaddr = sorted(int(r['addr'], 16) for r in rows)
    for r in rows:
        en = r.get('en', '')
        if not en or en == r['ja']:
            continue
        a = int(r['addr'], 16)
        try:
            b = encode(en)
        except ValueError as e:
            report.append('%s %s: %s' % (home.name, r['addr'], e)); continue
        if 'max' in r:
            fld = r['max'] + 1
            if len(b) > r['max']:
                report.append('%s %s: %r longer than field %d' % (home.name, r['addr'], en, r['max'])); continue
            o = home.off(a)
            data[o:o + fld] = b + bytes(fld - len(b))
            continue
        # slot: original bytes + NUL + zero padding, cut at the next referenced address
        o = home.off(a)
        end = o + r['bytes']
        while end < len(data) and data[end] == 0:
            end += 1
        lim = a + (end - o)
        for t in range(a + 1, lim):
            if t in targets and t != a:
                lim = t; break
        slot = lim - a                       # bytes available including the NUL
        if len(b) + 1 <= slot:
            data[o:o + slot] = b + bytes(slot - len(b))
            continue
        pending.append((r, a, b, slot))
    # relocations: gp-referenced first (they need gp range), then hi-constrained, then rest
    def kinds(a):
        return set(x[1] for x in refs.get(a, []))
    def prio(p):
        k = kinds(p[1])
        if 'gp' not in k and GP_LO <= p[1] < GP_HI:
            return (0, -len(p[2]))           # vacate gp-range slots first
        return (1 if 'gp' in k else 2 if 'hilo' in k else 3, -len(p[2]))
    pending.sort(key=prio)
    freed = []
    for r, a, b, slot in pending:
        lst = refs.get(a, [])
        if not lst:
            report.append('%s %s: %r does not fit %d bytes and has no references' % (home.name, r['addr'], r['en'], slot - 1)); continue
        k = kinds(a)
        hi_fixed = None
        for x in lst:
            if x[1] == 'hilo' and len(lui_users[(x[0].name, x[2])]) > 1:
                hi_fixed = (a + 0x8000) >> 16
        def ok(n):
            if 'gp' in k and not (GP_LO <= n and n + len(b) < GP_HI):
                return False
            if hi_fixed is not None and (n + 0x8000) >> 16 != hi_fixed:
                return False
            return True
        align = 4 if a % 4 == 0 else 2 if a % 2 == 0 else 1
        n = None
        for pool, pimg in pools:
            n = pool.alloc(len(b) + 1, align, ok)
            if n is not None:
                break
        if n is None:
            report.append('%s %s: no space for %r (%d bytes, refs %s)' % (home.name, r['addr'], r['en'], len(b) + 1, ' '.join(sorted(k)))); continue
        po = pimg.off(n)
        pimg.data[po:po + len(b) + 1] = b + b'\0'
        for x in lst:
            img, kind = x[0], x[1]
            if kind == 'ptr':
                assert img.get32(x[2]) == a
                img.put32(x[2], n)
            elif kind == 'hilo':
                lui, lo = x[2], x[3]
                wl = img.get32(lo)
                if wl >> 26 == 0x0d:
                    nh, nl = n >> 16, n & 0xffff
                else:
                    nh, nl = (n + 0x8000) >> 16, n & 0xffff
                img.put32(lui, (img.get32(lui) & 0xffff0000) | nh)
                img.put32(lo, (wl & 0xffff0000) | nl)
            elif kind == 'gp':
                w = img.get32(x[2])
                img.put32(x[2], (w & 0xffff0000) | ((n - GP) & 0xffff))
        # free the old slot (zeroed) for later strings
        o = home.off(a)
        data[o:o + slot] = bytes(slot)
        pools[0][0].add(a, a + slot)
        moved += 1
    return moved
