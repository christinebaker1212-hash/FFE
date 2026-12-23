"""PS1 MODE2/2352 disc image access and ISO9660 listing (RPG Tkool 4)."""
import struct, sys
SEC = 2352
class Disc:
    def __init__(s, path):
        s.path = path
        s.d = bytearray(open(path, 'rb').read())
        s.n = len(s.d) // SEC
    def user(s, lba):
        o = lba * SEC
        return bytes(s.d[o + 24:o + 24 + 2048])
    def submode(s, lba): return s.d[lba * SEC + 18]
    def read(s, lba, size):
        return b''.join(s.user(lba + i) for i in range((size + 2047) // 2048))[:size]
    def raw_xa(s, lba, nsec):
        return b''.join(bytes(s.d[(lba + i) * SEC + 24:(lba + i) * SEC + 24 + 2324]) for i in range(nsec))
    def walk(s):
        pvd = s.user(16)
        assert pvd[1:6] == b'CD001'
        lba, size = struct.unpack_from('<I', pvd, 158)[0], struct.unpack_from('<I', pvd, 166)[0]
        out = []
        def rec(lba, size, path):
            d = s.read(lba, size)
            p = 0
            while p < size:
                l = d[p]
                if l == 0:
                    p = (p // 2048 + 1) * 2048; continue
                e = d[p:p + l]
                nl = e[32]; name = e[33:33 + nl]
                el, es = struct.unpack_from('<I', e, 2)[0], struct.unpack_from('<I', e, 10)[0]
                if name not in (b'\0', b'\1'):
                    nm = name.decode('latin1')
                    out.append((path + nm, el, es, e[25], lba * 2048 + p))
                    if e[25] & 2: rec(el, es, path + nm + '/')
                p += l
        rec(lba, size, '/')
        return out
if __name__ == '__main__':
    d = Disc(sys.argv[1])
    print('sectors', d.n, 'pvd vol', d.user(16)[40:72], 'volsize', struct.unpack_from('<I', d.user(16), 80)[0])
    for f in sorted(d.walk(), key=lambda x: x[1]):
        print('%-40s lba %6d size %9d fl %d sub %02x' % (f[0], f[1], f[2], f[3], d.submode(f[1]) if f[1] < d.n else -1))
