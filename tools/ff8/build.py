"""Build the English FF8 discs: insert the translated script into copies of the Japanese images
and write BPS patches.

  build.py DISC.bin OUT.bin [--patch OUT.bps]

What is replaced (see docs/ff8-text-engine.md):
  * root 130: system font with the English glyphs (font_en);
  * every field DAT: section 8 (MSD) rebuilt from script/ff8/field/<name>.json, the following
    sections moved and the 12 header pointers updated, then LZS-compressed again;
  * the field file table inside root 2 and the root table in sector 0 of FF8DISCn.IMG;
  * the kernel, the menu archive, the battle files and the other overlays (inserts.py), and
    the boot executable where its tables or text change.
A file that no longer fits in its old sectors is written after the end of the image and its
table entry points there; FF8DISCn.IMG's size in the ISO directory and the volume size grow
to cover it.  Unchanged files keep their sectors."""
import json, os, shutil, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import cdsector, disc, enc, lzs, font_en
import battle as battle_mod
import battlename, inserts, mcdtitle, wmset

ROOT = os.path.join(HERE, '..', '..')
SCRIPT = os.path.join(ROOT, 'script', 'ff8')

def is_lzs(raw):
    return len(raw) >= 4 and struct.unpack_from('<I', raw, 0)[0] + 4 <= len(raw) < struct.unpack_from('<I', raw, 0)[0] + 4 + 2048

# ---------------------------------------------------------------- field DAT

def rebuild_msd(rows, field):
    msgs = [enc.row_bytes(r, field) for r in sorted(rows, key=lambda r: r['id'])]
    n = len(msgs); offs = []; body = bytearray(); o = 4 * n
    for m in msgs:
        offs.append(o + len(body)); body += m + b'\0'
    sec = struct.pack('<%dI' % n, *offs) + body
    return sec + bytes(-len(sec) % 4)

def patch_dat(x, field):
    p = os.path.join(SCRIPT, 'field', field + '.json')
    if not os.path.exists(p): return None
    rows = json.load(open(p, encoding='utf-8'))
    secs = disc.dat_sections(x)
    a8, b8 = secs[8]
    old = disc.parse_msd(x[a8:b8])
    if len(old) != len(rows): raise ValueError('%s: %d messages, script has %d' % (field, len(old), len(rows)))
    new8 = rebuild_msd(rows, field)
    parts = [x[a:b] for a, b in secs]
    parts[8] = new8
    base = struct.unpack_from('<I', x, 0)[0]
    words = []; pos = 0x30
    for k in range(11):
        words.append(base + pos - 0x30); pos += len(parts[k])
    words.append(base + pos - 0x30)
    return struct.pack('<12I', *words) + b''.join(parts)

# ---------------------------------------------------------------- image writer

class Builder:
    def __init__(self, src):
        self.src = src
        self.D = disc.FF8Disc(src)
        self.total = os.path.getsize(src) // 2352
        self.new = {}            # (kind, index) -> stored bytes
        self.exe = self.D.exe    # the boot executable (same size; written back in place)
        self.notes = []

    def entries(self):
        D = self.D
        self.root = list(D.root)
        ov = lzs.decompress(D.root_file(2))
        o, n = disc.longest_table(ov, D.img_lba, D.img_lba + D.img_size // 2048)
        self.ftab_off, self.ftab = o, [list(struct.unpack_from('<II', ov, o + 8 * i)) for i in range(n)]
        self.root2 = ov
        r26 = D.root_file(26)
        o, n = disc.longest_table(r26, D.img_lba, D.img_lba + D.img_size // 2048)
        self.btab_off, self.btab = o, [list(struct.unpack_from('<II', r26, o + 8 * i)) for i in range(n)]
        self.root26 = bytearray(r26)
        # world map data files (root 27's table): TEXL, WMY, WMX, RAIL, WMSET, MUSIC5..0
        r27 = lzs.decompress(D.root_file(27))
        o = wmset.file_table(r27)
        self.wtab = [list(struct.unpack_from('<II', r27, o + 8 * i)) for i in range(12)]

    def alloc(self):
        """Sectors available to each LBA: up to the next file start (any table)."""
        starts = sorted({l for l, s in self.root + self.ftab + self.btab + self.wtab if s})
        avail = {}
        for a, b in zip(starts, starts[1:]): avail[a] = b - a
        avail[starts[-1]] = 0
        return avail

    def run(self, out, patch=None):
        self.entries()
        D = self.D
        # --- content
        for i, (l, s) in enumerate(self.ftab):
            if s < 8: continue
            raw = D.get(l, s)
            if not is_lzs(raw): continue
            x = lzs.decompress(raw)
            if len(x) < 0x40: continue
            try: name = x[0x30:0x39].split(b'\0')[0].decode('ascii')
            except UnicodeDecodeError: continue
            w = struct.unpack_from('<12I', x, 0)
            if not 0x80000000 <= w[0] < 0x80200000 or w[11] - w[0] + 0x30 != len(x): continue
            nx = patch_dat(x, name)
            if nx is not None: self.new[('f', i)] = lzs.compress_best(nx)
        self.new[('r', 130)] = font_en.build(D.root_file(130))
        inserts.apply(self)
        self.wmset = None
        wmset.apply(self)
        mcdtitle.apply(self)
        battlename.apply(self)
        # --- placement: field and battle files first (their tables live in roots 2 and 26)
        avail = self.alloc()
        self.end = self.total
        self.writes = []
        self.moves = {}          # appended sector -> the sector it was moved from (for the patch)
        def place(entry, data):
            l, s = entry
            need = (len(data) + 2047) // 2048
            have = max(avail.get(l, 0), (s + 2047) // 2048)
            if need <= have: lba = l
            else:
                lba = self.end; self.end += need
                for k in range(min(need, (s + 2047) // 2048)): self.moves[lba + k] = l + k
            self.writes.append((lba, data))
            entry[0], entry[1] = lba, len(data)
        done = set()
        for (k, i), data in sorted(self.new.items()):
            if k not in ('f', 'b'): continue
            tab = self.ftab if k == 'f' else self.btab
            l0 = tab[i][0]
            if (k, l0) in done: continue
            done.add((k, l0))
            e = list(tab[i]); place(e, data)
            for t in tab:
                if t[0] == l0: t[0], t[1] = e
        ov = bytearray(self.root2)
        for j, (l, s) in enumerate(self.ftab): struct.pack_into('<II', ov, self.ftab_off + 8 * j, l, s)
        if bytes(ov) != self.root2: self.new[('r', 2)] = lzs.compress_best(bytes(ov))
        for j, (l, s) in enumerate(self.btab): struct.pack_into('<II', self.root26, self.btab_off + 8 * j, l, s)
        if bytes(self.root26) != D.root_file(26): self.new[('r', 26)] = bytes(self.root26)
        if self.wmset:
            r27, o, data = self.wmset
            e = list(self.wtab[4]); place(e, data)
            r27 = bytearray(r27); struct.pack_into('<II', r27, o + 32, e[0], e[1])
            self.new[('r', 27)] = lzs.compress_best(bytes(r27))
            self.notes.append('WMSET: %d bytes at LBA %d' % (e[1], e[0]))
        root = [list(e) for e in self.root]
        for (k, i), data in sorted(self.new.items()):
            if k == 'r': place(root[i], data)
        # --- write
        shutil.copyfile(self.src, out)
        f = open(out, 'r+b')
        def write(lba, data):
            for k in range(0, len(data), 2048):
                chunk = data[k:k + 2048]; chunk += bytes(2048 - len(chunk))
                q = lba + k // 2048
                if q < self.total:
                    f.seek(q * 2352 + 16); sub = f.read(8)
                else: sub = bytes([0, 0, 8, 0, 0, 0, 8, 0])
                f.seek(q * 2352); f.write(cdsector.sector(q, sub, chunk))
        for lba, data in self.writes: write(lba, data)
        if self.exe != D.exe:
            assert len(self.exe) == len(D.exe)
            write(D.exe_lba, self.exe)
        # root table (IMG sector 0)
        hdr = bytearray(D.iso.sector(D.img_lba))
        for j, (l, s) in enumerate(root): struct.pack_into('<II', hdr, 8 * j, l, s)
        write(D.img_lba, bytes(hdr))
        if self.end > self.total:
            self.grow_iso(f, write)
        f.close()
        if patch:
            sys.path.insert(0, os.path.join(HERE, '..'))
            import bps
            bps.make_sectors(self.src, out, patch, self.moves)

    def grow_iso(self, f, write):
        D = self.D
        # IMG directory record and the volume size
        pvd = bytearray(D.iso.sector(16))
        struct.pack_into('<I', pvd, 80, self.end); struct.pack_into('>I', pvd, 84, self.end)
        write(16, bytes(pvd))
        rl, rs = struct.unpack_from('<I', pvd, 156 + 2)[0], struct.unpack_from('<I', pvd, 156 + 10)[0]
        for q in range(rl, rl + (rs + 2047) // 2048):
            sec = bytearray(D.iso.sector(q)); p = 0; ch = False
            while p < 2048 and sec[p]:
                ln = sec[p]; nl = sec[p + 32]; name = bytes(sec[p + 33:p + 33 + nl])
                if name.upper().startswith(b'FF8DISC'):
                    size = (self.end - D.img_lba) * 2048
                    struct.pack_into('<I', sec, p + 10, size); struct.pack_into('>I', sec, p + 14, size); ch = True
                p += ln
            if ch: write(q, bytes(sec))

if __name__ == '__main__':
    a = sys.argv[1:]
    patch = a[a.index('--patch') + 1] if '--patch' in a else None
    b = Builder(a[0]); b.run(a[1], patch)
    print('built', a[1], 'appended sectors:', b.end - b.total)
    for n in b.notes: print(' ', n)
