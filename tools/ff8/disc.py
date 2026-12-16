"""FF8 (Japan, PS1) disc access: the FF8DISCn.IMG archive and its file tables.

The IMG starts with the root table: (disc LBA, size) u32 pairs, zero-terminated.
Root entry 2 is the LZS-compressed field overlay; it holds the field file table
(LBA, size pairs).  Root entry 26 holds the battle file table.  Fields come in
triples [background (LZS), DAT (LZS), character models (raw)]."""
import struct, sys, os
sys.path.insert(0, os.path.dirname(__file__))
import iso, lzs

def longest_table(d, lo, hi):
    """Longest run of (lba,size) pairs with non-decreasing lba in [lo,hi)."""
    best = (0, 0)
    o = 0
    while o < len(d) - 16:
        n = 0; prev = 0
        while o + 8 * n + 8 <= len(d):
            l, s = struct.unpack_from('<II', d, o + 8 * n)
            if lo <= l < hi and l >= prev and s < 50_000_000: prev = l; n += 1
            else: break
        if n > best[1]: best = (o, n)
        o += 8 * n if n else 4
    return best

class FF8Disc:
    def __init__(self, bin_path):
        self.iso = iso.Disc(bin_path)
        for path, lba, sz in self.iso.walk():
            name = path.strip('/').upper()
            if name.startswith('FF8DISC') and name.endswith('.IMG'):
                self.img_lba, self.img_size = lba, sz; self.disc_no = int(name[7])
            elif name.startswith('SLPS_'):
                self.exe = self.iso.read(lba, sz); self.exe_name = name; self.exe_lba = lba
        hdr = self.iso.sector(self.img_lba)
        self.root = []
        for i in range(256):
            l, s = struct.unpack_from('<II', hdr, i * 8)
            if l == 0: break
            self.root.append((l, s))
    def get(self, lba, size):
        return self.iso.read(lba, size)
    def root_file(self, i, decompress=False):
        d = self.get(*self.root[i])
        return lzs.decompress(d) if decompress else d
    def field_table(self):
        ov = self.root_file(2, decompress=True)
        o, n = longest_table(ov, self.img_lba, self.img_lba + self.img_size // 2048)
        return [struct.unpack_from('<II', ov, o + 8 * i) for i in range(n)]
    def fields(self):
        """Yield (index, name, dat_bytes) for every field DAT in the table."""
        for i, (l, s) in enumerate(self.field_table()):
            if s < 8: continue
            raw = self.get(l, s)
            n = struct.unpack_from('<I', raw, 0)[0]
            if not (n + 4 <= s < n + 4 + 2048): continue
            x = lzs.decompress(raw)
            if len(x) < 0x40: continue
            a = struct.unpack_from('<I', x, 0)[0]
            if not 0x80000000 <= a < 0x80200000: continue
            p = [q - a for q in struct.unpack_from('<12I', x, 0)]
            if p[0] != 0 or any(p[k] > p[k + 1] for k in range(11)): continue
            if p[11] + 0x30 != len(x): continue
            name = x[0x30:0x39].split(b'\0')[0].decode('latin1')
            yield i, name, x

def dat_sections(x):
    """The DAT's 12 header words are RAM pointers; section k spans
    [p[k]+0x30, p[k+1]+0x30) (the 0x30-byte header is not counted). 0 = inf (name at +0),
    8 = MSD (message table), 10 = JSM (field script)."""
    a = struct.unpack_from('<I', x, 0)[0]
    p = [q - a + 0x30 for q in struct.unpack_from('<12I', x, 0)]
    p[0] = 0x30
    return [(p[k], p[k + 1]) for k in range(11)]

def parse_msd(sec):
    """MSD: u32 offsets (relative to the section start), then 0x00-terminated strings."""
    if len(sec) < 4: return []
    first = struct.unpack_from('<I', sec, 0)[0]
    if first == 0 or first % 4 or first > len(sec): return []
    n = first // 4
    offs = list(struct.unpack_from('<%dI' % n, sec, 0))
    out = []
    for k, o in enumerate(offs):
        e = sec.find(b'\0', o)
        out.append(sec[o:e if e >= 0 else len(sec)])
    return out
