"""Read files from a raw PlayStation MODE2/2352 disc image (ISO9660, Form 1 sectors).
usage: iso.py list  DISC.bin
       iso.py get   DISC.bin PATH OUT
       iso.py sectors DISC.bin LBA COUNT OUT     (raw 2048-byte user data)"""
import sys, struct

RAW, USER, HDR = 2352, 2048, 24          # Mode 2 Form 1: 12 sync + 4 header + 8 subheader

class Disc:
    def __init__(self, path):
        self.f = open(path, 'rb')
    def sector(self, lba):
        self.f.seek(lba * RAW + HDR)
        return self.f.read(USER)
    def read(self, lba, size):
        out = bytearray()
        n = (size + USER - 1) // USER
        for i in range(n):
            out += self.sector(lba + i)
        return bytes(out[:size])
    def walk(self):
        pvd = self.sector(16)
        assert pvd[1:6] == b'CD001', 'not ISO9660'
        root = pvd[156:156 + 34]
        yield from self._dir(struct.unpack_from('<I', root, 2)[0], struct.unpack_from('<I', root, 10)[0], '')
    def _dir(self, lba, size, prefix):
        data = self.read(lba, size); p = 0
        while p < len(data):
            ln = data[p]
            if ln == 0:                       # pad to next sector
                p = (p // USER + 1) * USER; continue
            ext = struct.unpack_from('<I', data, p + 2)[0]
            sz = struct.unpack_from('<I', data, p + 10)[0]
            flags = data[p + 25]; nl = data[p + 32]
            name = data[p + 33:p + 33 + nl]
            p += ln
            if name in (b'\x00', b'\x01'): continue
            name = name.decode('ascii').split(';')[0]
            path = prefix + '/' + name
            if flags & 2:
                yield from self._dir(ext, sz, path)
            else:
                yield path, ext, sz

if __name__ == '__main__':
    cmd, disc = sys.argv[1], Disc(sys.argv[2])
    if cmd == 'list':
        for path, lba, sz in disc.walk(): print('%8d %10d %s' % (lba, sz, path))
    elif cmd == 'get':
        for path, lba, sz in disc.walk():
            if path.lower() == sys.argv[3].lower():
                open(sys.argv[4], 'wb').write(disc.read(lba, sz)); break
        else: sys.exit('not found')
    elif cmd == 'sectors':
        open(sys.argv[5], 'wb').write(disc.read(int(sys.argv[3]), int(sys.argv[4]) * USER))
