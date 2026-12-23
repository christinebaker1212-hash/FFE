"""VDD archives and CNX compression (Puyo Puyo BOX).

VDD: u32 count, count x {char name[16], u32 sector, u32 size}; members start on 2048-byte sectors.
CNX: "CNX\\2", char ext[3], 0x10, u32be packed size (from offset 16), u32be unpacked size, then groups of one flag
byte (four 2-bit codes, low bits first): 0 skip n+1 bytes and drop the rest of the group, 1 one literal,
2 u16be copy (distance = (v >> 5) + 1, length = (v & 31) + 4), 3 n literals."""
import struct, sys, os

def members(b):
    n = struct.unpack_from('<I', b)[0]; out = []
    for i in range(n):
        name, s, z = struct.unpack_from('<16sII', b, 4 + 24 * i)
        out.append((name.split(b'\0')[0].decode('ascii'), s * 2048, z))
    return out

def iscnx(x): return x[:4] == b'CNX\2'

def unpack(x):
    assert iscnx(x); end, size = struct.unpack_from('>II', x, 8); end += 16; p = 16; o = bytearray()
    while len(o) < size:
        f = x[p]; p += 1
        for _ in range(4):
            c = f & 3; f >>= 2
            if c == 0: p += x[p] + 1; break
            if c == 1: o.append(x[p]); p += 1
            elif c == 2:
                v = x[p] << 8 | x[p + 1]; p += 2; d = (v >> 5) + 1; n = (v & 31) + 4
                for _ in range(n): o.append(o[-d])
            else: n = x[p]; o += x[p + 1:p + 1 + n]; p += 1 + n
            if len(o) >= size: break
    assert len(o) == size, (len(o), size)
    return bytes(o)

def pack(d, ext):
    """CNX packer.  The game unpacks while it streams, one sector at a time: every 2048-byte sector of the stream
    has to end with a skip code, and a zero flag byte ends the data."""
    n = len(d); out = bytearray(b'CNX\2' + ext.encode('ascii').ljust(3, b'\0')[:3] + b'\x10' + bytes(8)); H = {}; toks = []; i = 0
    def find(i):
        best = (0, 0); m = min(35, n - i)
        if m < 4: return best
        for j in reversed(H.get(d[i:i + 4], ())[-48:]):
            if i - j > 2048: break
            k = 4
            while k < m and d[j + k] == d[i + k]: k += 1
            if k > best[0]:
                best = (k, i - j)
                if k == m: break
        return best
    def add(i): H.setdefault(d[i:i + 4], []).append(i)
    lit = 0; cur = find(0) if n else (0, 0)
    while i < n:
        k, dist = cur; add(i)
        nxt = find(i + 1)
        if k and nxt[0] > k + 1: k = 0
        if k:
            if lit: toks.append((i - lit, lit)); lit = 0
            toks.append((-dist, k))
            for q in range(i + 1, i + k): add(q)
            i += k; cur = find(i)
        else:
            lit += 1; i += 1; cur = nxt
    if lit: toks.append((n - lit, lit))
    # flatten literal runs
    ops = []
    for a, k in toks:
        if a < 0: v = (-a - 1) << 5 | (k - 4); ops.append((2, bytes([v >> 8, v & 255])))
        elif k <= 3: ops += [(1, d[a + q:a + q + 1]) for q in range(k)]
        else:
            while k: q = min(k, 255); ops.append((3, d[a:a + q])); a += q; k -= q
    ops.reverse(); S = 2048
    while ops:
        flag = 0; body = bytearray(); base = len(out); end = (base // S + 1) * S; k = 0
        while k < 4 and ops:
            c, x = ops[-1]; room = end - (base + 1 + len(body)) - (9 if k == 3 else 1)   # room for the skip code, or for one more group (a zero flag byte would end the data)
            size = len(x) + (c == 3)
            if size > room:
                if c == 3 and room >= 6: ops[-1] = (3, x[room - 1:]); x = x[:room - 1]; ops.append((3, x)); continue
                gap = end - (base + 1 + len(body)) - 1
                if gap <= 255: body.append(gap); body += bytes(gap); k = 9; break
                raise AssertionError('padding')
            ops.pop(); flag |= c << (2 * k); body += bytes([len(x)]) + x if c == 3 else x; k += 1
        if k < 4: body.append(0)                     # end of data inside a group: skip code
        out.append(flag); out += body
    out.append(0)
    struct.pack_into('>II', out, 8, len(out) - 16, n)
    return bytes(out)

def build(b, new):
    """rebuild an archive with members replaced: new = {index: raw stored bytes}"""
    M = members(b); names = [b[4 + 24 * i:20 + 24 * i] for i in range(len(M))]
    first = min(s for _, s, _ in M); o = bytearray(b[:first]); order = sorted(range(len(M)), key=lambda i: M[i][1])
    for i in order:
        x = new.get(i, b[M[i][1]:M[i][1] + M[i][2]]); s = len(o) // 2048
        struct.pack_into('<16sII', o, 4 + 24 * i, names[i], s, len(x)); o += x + bytes(-len(x) % 2048)
    return bytes(o)

if __name__ == '__main__':
    root, out = sys.argv[1:3]
    for d, _, fs in os.walk(root):
        for f in sorted(fs):
            if not f.endswith('.VDD'): continue
            b = open(os.path.join(d, f), 'rb').read(); q = os.path.join(out, os.path.relpath(os.path.join(d, f), root)); os.makedirs(q, exist_ok=True)
            c = r = 0
            for i, (n, s, z) in enumerate(members(b)):
                x = b[s:s + z]
                if iscnx(x):
                    ext = x[4:7].decode(); x = unpack(x); c += 1
                else: ext = 'raw'; r += 1
                open(os.path.join(q, '%03d_%s.%s' % (i, n.replace('/', '_'), ext)), 'wb').write(x)
            print(os.path.relpath(os.path.join(d, f), root), 'cnx', c, 'raw', r)
