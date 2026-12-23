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
