"""FF9 (Japan, PS1) disc access: FF9.IMG and its directories.

FF9.IMG: "FF9 ", u32 6, u32 directory count, u32 disc bit, then 16-byte directory entries
{u32 type, u32 count, u32 info sector, u32 first file sector} (sectors relative to the IMG).
Type 2: count+1 records {u16 id, u16 attr, u32 sector}, the last one (id 0xFFFF) marks the end.
Type 3: count+1 u16 sectors relative to the first file sector (0xFFFF = no file); type 4: end."""
import os, struct, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'ff8'))
import iso

SEC = 2048

class FF9Disc:
    def __init__(self, path):
        self.iso = iso.Disc(path)
        for p, lba, sz in self.iso.walk():
            n = p.strip('/').upper()
            if n == 'FF9.IMG': self.img_lba, self.img_size = lba, sz
            elif n.startswith('SLPS_'):
                self.exe_name, self.exe_lba, self.exe_size = n, lba, sz
        h = self.sectors(0, 1)
        assert h[:4] == b'FF9 '
        self.disc_bit = struct.unpack_from('<I', h, 12)[0]
        n = struct.unpack_from('<I', h, 8)[0]
        self.dirs = []                     # (type, info sector, {id: (attr, sector, nsectors, entry index)})
        for k in range(n):
            t, c, info, first = struct.unpack_from('<4I', h, 16 + 16 * k)
            if t == 4: break
            files = {}
            if t == 2:
                raw = self.sectors(info, (8 * (c + 1) + SEC - 1) // SEC)
                rec = [struct.unpack_from('<HHI', raw, 8 * i) for i in range(c + 1)]
                for i in range(c):
                    files[i] = (rec[i][0], rec[i][1], rec[i][2], rec[i + 1][2] - rec[i][2])
            else:
                raw = self.sectors(info, (2 * (c + 1) + SEC - 1) // SEC)
                rec = struct.unpack_from('<%dH' % (c + 1), raw)
                real = [i for i in range(c + 1) if rec[i] != 0xFFFF]
                for a, b in zip(real, real[1:]):
                    files[a] = (a, 0, first + rec[a], rec[b] - rec[a])
            self.dirs.append((t, info, files))
    def sectors(self, s, n):
        return self.iso.read(self.img_lba + s, n * SEC)
    def exe(self):
        return self.iso.read(self.exe_lba, self.exe_size)
    def file(self, d, i):
        """Entry index i of directory d."""
        _, _, s, n = self.dirs[d][2][i]
        return self.sectors(s, n)

def db_parse(x, base=0):
    """0xDB container: u8 0xDB, u8 count, u16 0, then count u32 {type<<24 | offset from this word}.
    Each object: u8 type, u8 count, u16 pad, u16 ids[count] (padded to 4), u32 offsets[count+1]
    (each relative to its own word, the last one, the end, to the first word). Yields (type, id, start, end)."""
    if len(x) < base + 4 or x[base] != 0xDB: return
    for k in range(x[base + 1]):
        p = base + 4 + 4 * k
        w = struct.unpack_from('<I', x, p)[0]
        o = p + (w & 0xFFFFFF)
        t, c = x[o], x[o + 1]
        ids = struct.unpack_from('<%dH' % c, x, o + 4)
        q = o + 4 + (2 * c + 3) // 4 * 4
        offs = [q + (4 * i if i < c else 0) + (struct.unpack_from('<I', x, q + 4 * i)[0] & 0xFFFFFF) for i in range(c + 1)]
        for i in range(c): yield t, ids[i], offs[i], offs[i + 1]
