"""Raw MODE2/2352 image writer for FF9: replaces files inside FF9.IMG, moving everything behind a file that grows.

rebuild(src path, dst path, {(dir, index): bytes}, exe bytes) writes the new image and returns the sector moves
[(old lba, new lba, count)] for the patch maker.  Sectors that only move keep their data, EDC and ECC (Mode 2
parity does not cover the header address); only the MSF header changes."""
import os, struct, sys
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'ff8'))
import cdsector as cd
import img

RAW = 2352
_mul = np.zeros((256,), 'u1')

def msf(lba):
    a = lba + 150; bcd = lambda v: (v // 10) << 4 | v % 10
    return np.stack([bcd(a // 4500), bcd(a // 75 % 60), bcd(a % 75)], -1).astype('u1')

def parity(b):
    """b: (n, 2352) form 1 sectors with sync, header, subheader and data in place: fills EDC and ECC."""
    n = len(b); e = np.zeros(n, 'u4')
    for i in range(16, 2072): e = cd.EDC[(e ^ b[:, i]) & 255] ^ (e >> 8)
    for i in range(4): b[:, 2072 + i] = (e >> (8 * i)) & 255
    s = b[:, 12:2352].copy(); s[:, :4] = 0; s[:, 2064:] = 0
    def block(major, minor, mm, inc, at):
        size = major * minor; M = np.arange(major); idx = (M >> 1) * mm + (M & 1)
        a = np.zeros((n, major), 'u1'); c = np.zeros((n, major), 'u1')
        for _ in range(minor):
            t = s[:, idx]; idx = idx + inc; idx = np.where(idx >= size, idx - size, idx)
            a ^= t; c ^= t; a = cd.ECC_F[a]
        a = cd.ECC_B[cd.ECC_F[a] ^ c]
        s[:, at:at + major] = a; s[:, at + major:at + 2 * major] = a ^ c
    block(86, 24, 2, 86, 2064); block(52, 43, 86, 88, 2064 + 172)
    b[:, 2076:2352] = s[:, 2064:2340]

def check(path, step=20000):
    """Every sector: sync, address, EDC (form 1 and form 2) and ECC (form 1).  Returns the bad sectors."""
    m = np.memmap(path, 'u1', 'r'); n = len(m) // RAW; m = m[:n * RAW].reshape(n, RAW); bad = []
    for p in range(0, n, step):
        b = np.array(m[p:p + step]); k = np.arange(p, p + len(b))
        ok = (b[:, :12] == np.frombuffer(cd.SYNC, 'u1')).all(1) & (b[:, 12:15] == msf(k)).all(1)
        f2 = (b[:, 18] & 0x20) != 0; one = np.nonzero(~f2 & (b[:, 15] == 2))[0]
        c = b[one].copy(); parity(c); ok[one] &= (c == b[one]).all(1)
        two = np.nonzero(f2)[0]; c = b[two]; e = np.zeros(len(two), 'u4')
        for i in range(16, 2348): e = cd.EDC[(e ^ c[:, i]) & 255] ^ (e >> 8)
        w = c[:, 2348].astype('u4') | c[:, 2349].astype('u4') << 8 | c[:, 2350].astype('u4') << 16 | c[:, 2351].astype('u4') << 24
        ok[two] &= (w == e) | (w == 0)
        bad += list(k[~ok])
    return bad

def lists(x):
    """Start of every type 0x14 object: u16 0, u16 n, n x {key, sector, sectors, key}, sectors of the IMG."""
    def walk(base):
        for t, k, a, b in img.db_parse(x, base):
            if t == 0x14: yield a
            elif t == 0x1B: yield from walk(a)
    return list(walk(0))

def rebuild(src, dst, files, exe):
    d = img.FF9Disc(src); S = 2048
    m = np.memmap(src, 'u1', 'r'); total = len(m) // RAW; m = m.reshape(total, RAW)
    grow = []                                   # (old end sector in the IMG, extra sectors)
    data = {}                                   # old img sector -> new contents, only for changed files
    for (dr, i), x in files.items():
        t, info, F = d.dirs[dr]; _, _, s, n = F[i]; assert t == 2 or len(x) == n * S    # files of a type 3 directory cannot grow
        x = bytes(x) + bytes(-len(x) % S); k = max(n, len(x) // S); x += bytes(k * S - len(x))
        data[s] = (n, x)
        if k > n: grow.append((s + n, k - n))
    grow.sort(); E = [g[0] for g in grow]; C = np.cumsum([0] + [g[1] for g in grow])
    import bisect
    shift = lambda s: int(C[bisect.bisect_right(E, s)])          # shift of old IMG sector s
    # precomputed sector lists inside map, battle and model files
    size = {}
    for (dr, i), x in files.items(): s, n = d.dirs[dr][2][i][2:]; size[s] = len(data[s][1]) // S
    starts = {e[2]: e[3] for t, _, F in d.dirs for e in F.values() if e[3]}; fixed = {}
    for dr, (t, _, F) in enumerate(d.dirs):
        if t != 2: continue
        for i, (fid, at, s, n) in F.items():
            if not n: continue
            x = data[s][1] if s in data else d.sectors(s, n); y = None
            for a in lists(x):
                y = y or bytearray(x)
                for q in range(struct.unpack_from('<H', x, a + 2)[0]):
                    key, w, k = struct.unpack_from('<3I', x, a + 4 + 16 * q)
                    if not w and not k: continue
                    assert starts[w] == k, (dr, fid, hex(key)); struct.pack_into('<2I', y, a + 8 + 16 * q, w + shift(w), size.get(w, k))
            if y is None or y == x: continue
            if s in data: data[s] = (n, bytes(y))
            else: fixed[s] = [(j, bytes(y[j * S:j * S + S])) for j in range(n) if y[j * S:j * S + S] != x[j * S:j * S + S]]
    img_n = (d.img_size + S - 1) // S; extra = int(C[-1]); L = d.img_lba
    out = np.memmap(dst, 'u1', 'w+', shape=((total + extra) * RAW,)).reshape(total + extra, RAW)
    moves = []; cut = [0] + [L + e for e in E] + [total]
    for a, b, sh in zip(cut, cut[1:], C):
        if a == b: continue
        moves.append((a, a + int(sh), b - a))
        for p in range(a, b, 50000):
            q = min(b, p + 50000); out[p + sh:q + sh] = m[p:q]
            if sh: out[p + sh:q + sh, 12:15] = msf(np.arange(p + sh, q + sh))
    touched = {}
    def put(lba, x):
        assert len(x) % S == 0
        for k in range(len(x) // S): touched[lba + k] = x[k * S:(k + 1) * S]
    for s, (n, x) in data.items():
        lba = L + s + shift(s); k = len(x) // S
        sub = m[L + s + n - 1, 16:24].copy(); mid = m[L + s, 16:24].copy()
        for j in range(n, k): out[lba + j, 15] = 2; out[lba + j, :12] = np.frombuffer(cd.SYNC, 'u1'); out[lba + j, 12:15] = msf(np.array([lba + j])); out[lba + j, 16:24] = mid
        if k > n: out[lba + n - 1, 16:24] = mid; out[lba + k - 1, 16:24] = sub
        put(lba, x)
    for s, l in fixed.items():
        for j, x in l: put(L + s + shift(s) + j, x)
    # FF9.IMG header and directories
    h = bytearray(d.sectors(0, 1)); nd = struct.unpack_from('<I', h, 8)[0]
    for k in range(nd):
        t, c, info, first = struct.unpack_from('<4I', h, 16 + 16 * k)
        if t == 4: break
        struct.pack_into('<I', h, 16 + 16 * k + 8, info + shift(info)); struct.pack_into('<I', h, 16 + 16 * k + 12, first + shift(first))
        if t == 2:
            r = bytearray(d.sectors(info, (8 * (c + 1) + S - 1) // S))
            for i in range(c + 1):
                s = struct.unpack_from('<I', r, 8 * i + 4)[0]; struct.pack_into('<I', r, 8 * i + 4, s + shift(s))
            put(L + info + shift(info), bytes(r))
        else:
            r = struct.unpack_from('<%dH' % (c + 1), d.sectors(info, (2 * (c + 1) + S - 1) // S))
            real = [first + v for v in r if v != 0xFFFF]
            assert len({shift(v) for v in real} | {shift(first)}) == 1, 'type 3 directory split'
    put(L, bytes(h))
    # executable
    assert len(exe) == d.exe_size; put(d.exe_lba, bytes(exe) + bytes(-len(exe) % S))
    # ISO: volume size and directory records
    iso = lambda lba: bytearray(touched.get(lba, m[lba, 24:24 + S].tobytes()))
    pvd = iso(16); v = struct.unpack_from('<I', pvd, 80)[0] + extra
    struct.pack_into('<I', pvd, 80, v); struct.pack_into('>I', pvd, 84, v); put(16, bytes(pvd))
    new = lambda a: a if a <= L else a + (shift(a - L) if a - L < img_n else extra)
    raw = lambda lba: bytearray(m[lba, 24:24 + S].tobytes())
    def walk(lba, size):
        for k in range((size + S - 1) // S):
            b = raw(lba + k); p = 0
            while p < S and b[p]:
                a, z = struct.unpack_from('<I', b, p + 2)[0], struct.unpack_from('<I', b, p + 10)[0]
                name = bytes(b[p + 33:p + 33 + b[p + 32]])
                if name not in (b'\0', b'\1') and b[p + 25] & 2: walk(a, z)
                struct.pack_into('<I', b, p + 2, new(a)); struct.pack_into('>I', b, p + 6, new(a))
                if a == L: z += extra * S; struct.pack_into('<I', b, p + 10, z); struct.pack_into('>I', b, p + 14, z)
                p += b[p]
            put(new(lba) + k, bytes(b))
    root = struct.unpack_from('<I', pvd, 156 + 2)[0], struct.unpack_from('<I', pvd, 156 + 10)[0]; assert root[0] < L
    walk(*root)
    n = struct.unpack_from('<I', pvd, 132)[0]
    for t, f in [(struct.unpack_from('<I', pvd, q)[0], '<I') for q in (140, 144)] + [(struct.unpack_from('>I', pvd, q)[0], '>I') for q in (148, 152)]:
        if not t: continue                                    # path tables
        x = bytearray(b''.join(raw(t + k) for k in range((n + S - 1) // S))); p = 0
        while p < n:
            struct.pack_into(f, x, p + 2, new(struct.unpack_from(f, x, p + 2)[0])); p += 8 + x[p] + (x[p] & 1)
        put(new(t), bytes(x))
    k = np.array(sorted(touched)); b = np.array(out[k])
    for i, l in enumerate(k): b[i, 24:24 + S] = np.frombuffer(touched[l], 'u1')
    parity(b); out[k] = b; out.flush()
    return moves
