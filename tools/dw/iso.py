"""Minimal ISO9660 reader/writer helpers for a raw MODE2/2352 PS1 image."""
import struct, sys

SECT = 2352

class Disc:
    def __init__(self, path):
        self.f = open(path, 'rb')
        self.f.seek(0, 2)
        self.nsect = self.f.tell() // SECT

    def raw(self, lba):
        self.f.seek(lba * SECT)
        return self.f.read(SECT)

    def sub(self, lba):
        r = self.raw(lba)
        return r[16:24]  # subheader (file, chan, submode, coding) x2

    def form(self, lba):
        sm = self.raw(lba)[18]
        return 2 if sm & 0x20 else 1

    def data(self, lba, n=1):
        out = bytearray()
        for i in range(n):
            r = self.raw(lba + i)
            out += r[24:24 + 2048]
        return bytes(out)

    def read_file(self, lba, size):
        n = (size + 2047) // 2048
        return self.data(lba, n)[:size]

    def walk(self):
        pvd = self.data(16)
        assert pvd[1:6] == b'CD001'
        root = pvd[156:156 + 34]
        res = []
        def rec(lba, size, path):
            buf = self.data(lba, (size + 2047) // 2048)
            off = 0
            while off < len(buf):
                ln = buf[off]
                if ln == 0:
                    off = (off // 2048 + 1) * 2048
                    continue
                e = buf[off:off + ln]
                elba = struct.unpack_from('<I', e, 2)[0]
                esize = struct.unpack_from('<I', e, 10)[0]
                flags = e[25]
                nl = e[32]
                name = e[33:33 + nl]
                off += ln
                if name in (b'\0', b'\1'):
                    continue
                name = name.decode('ascii')
                p = path + '/' + name
                if flags & 2:
                    rec(elba, esize, p)
                else:
                    res.append((p, elba, esize, e))
        rec(struct.unpack_from('<I', root, 2)[0], struct.unpack_from('<I', root, 10)[0], '')
        return res

if __name__ == '__main__':
    d = Disc(sys.argv[1])
    for p, lba, size, e in d.walk():
        print(f'{lba:7d} {size:10d} form{d.form(lba)} {p}')
