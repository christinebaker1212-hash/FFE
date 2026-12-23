"""Raw MODE2/2352 image access for Puyo Puyo BOX: read the ISO files, write changed ones back.

A file that still fits its sectors stays where it is.  A file that grows moves into the room of 32M.BIN, a 32 MB
dummy of zeros at the end of the disc that no program names; its directory record then starts later."""
import os, struct, sys
import numpy as np
import cdsector as cd

RAW = 2352; S = 2048
ECC_F, ECC_B = cd.ECC_F, cd.ECC_B


def msf(lba):
    a = lba + 150; bcd = lambda v: (v // 10) << 4 | v % 10
    return np.stack([bcd(a // 4500), bcd(a // 75 % 60), bcd(a % 75)], -1).astype('u1')


def parity(b):
    """b: (n, 2352) mode 2 form 1 sectors: fills EDC and ECC"""
    n = len(b); e = np.zeros(n, 'u4')
    for i in range(16, 2072): e = cd.EDC[(e ^ b[:, i]) & 255] ^ (e >> 8)
    for i in range(4): b[:, 2072 + i] = (e >> (8 * i)) & 255
    s = b[:, 12:2352].copy(); s[:, :4] = 0; s[:, 2064:] = 0
    def block(major, minor, mm, inc, at):
        size = major * minor; M = np.arange(major); idx = (M >> 1) * mm + (M & 1)
        a = np.zeros((n, major), 'u1'); c = np.zeros((n, major), 'u1')
        for _ in range(minor):
            t = s[:, idx]; idx = idx + inc; idx = np.where(idx >= size, idx - size, idx); a ^= t; c ^= t; a = ECC_F[a]
        a = ECC_B[ECC_F[a] ^ c]; s[:, at:at + major] = a; s[:, at + major:at + 2 * major] = a ^ c
    block(86, 24, 2, 86, 2064); block(52, 43, 86, 88, 2064 + 172)
    b[:, 2076:2352] = s[:, 2064:2340]


def check(path):
    """every sector: sync, address, EDC and ECC.  Returns the bad sectors."""
    m = np.memmap(path, 'u1', 'r'); n = len(m) // RAW; assert n * RAW == len(m); m = m.reshape(n, RAW); bad = []
    for p in range(0, n, 10000):
        b = np.array(m[p:p + 10000]); k = np.arange(p, p + len(b))
        ok = (b[:, :12] == np.frombuffer(cd.SYNC, 'u1')).all(1) & (b[:, 12:15] == msf(k)).all(1) & (b[:, 15] == 2)
        f2 = (b[:, 18] & 0x20) != 0; one = np.nonzero(~f2)[0]; c = b[one].copy(); parity(c); ok[one] &= (c == b[one]).all(1)
        two = np.nonzero(f2)[0]; c = b[two]; e = np.zeros(len(two), 'u4')
        for i in range(16, 2348): e = cd.EDC[(e ^ c[:, i]) & 255] ^ (e >> 8)
        w = sum(c[:, 2348 + i].astype('u4') << (8 * i) for i in range(4)); ok[two] &= (w == e) | (w == 0); bad += list(k[~ok])
    return bad


class Disc:
    def __init__(s, path):
        s.path = path; s.m = np.memmap(path, 'u1', 'r'); s.n = len(s.m) // RAW; s.m = s.m.reshape(s.n, RAW); s.files = {}
        p = s.read(16, S); s._walk(struct.unpack_from('<I', p, 158)[0], struct.unpack_from('<I', p, 166)[0], '')

    def read(s, lba, size):
        k = (size + S - 1) // S; return s.m[lba:lba + k, 24:24 + S].tobytes()[:size]

    def _walk(s, lba, size, pre):
        b = s.read(lba, size); p = 0
        while p < size:
            if not b[p]: p = (p // S + 1) * S; continue
            a, z = struct.unpack_from('<I', b, p + 2)[0], struct.unpack_from('<I', b, p + 10)[0]; nm = b[p + 33:p + 33 + b[p + 32]]
            if nm not in (b'\0', b'\1'):
                nm = nm.decode().split(';')[0]
                if b[p + 25] & 2: s._walk(a, z, pre + nm + '/')
                else: s.files[pre + nm] = (a, z, lba * S + p)
            p += b[p]

    def get(s, name): a, z, _ = s.files[name]; return s.read(a, z)

    def write(s, dst, new):
        """new = {name: bytes}"""
        out = np.array(s.m); touched = {}; dummy, dz, drec = s.files['32M.BIN']; at = dummy; moved = {}
        def rec(pos, lba, size):
            q = pos // S; b = touched.setdefault(q, bytearray(s.read(q, S))); o = pos % S
            struct.pack_into('<I', b, o + 2, lba); struct.pack_into('>I', b, o + 6, lba)
            struct.pack_into('<I', b, o + 10, size); struct.pack_into('>I', b, o + 14, size)
        for nm, x in sorted(new.items(), key=lambda t: s.files[t[0]][0]):
            a, z, pos = s.files[nm]; have = (z + S - 1) // S; need = (len(x) + S - 1) // S; lba = a
            if need > have: lba = at; at += need; moved[nm] = (a, lba)
            sub0 = s.m[a, 16:24].copy(); sub1 = s.m[a + have - 1, 16:24].copy()
            span = max(need, have) if lba == a else need
            for k in range(span):
                touched[lba + k] = bytearray(x[k * S:k * S + S].ljust(S, b'\0')); out[lba + k, 16:24] = sub1 if k == need - 1 else sub0
            if lba == a and need < have: out[a + have - 1, 16:24] = sub1
            if lba != a or len(x) != z: rec(pos, lba, len(x))
        if at != dummy: rec(drec, at, dz - (at - dummy) * S)
        k = np.array(sorted(touched)); b = out[k]; b[:, 24:24 + S] = np.frombuffer(b''.join(bytes(touched[i]) for i in k), 'u1').reshape(len(k), S)
        parity(b); out[k] = b; out.tofile(dst); return moved


def dir_records(exe, V):
    """{member index: [offsets of its packed-size word]}.  Every program has its own directory of the archives it
    uses: 0x24-byte records with name pointer, packed size, unpacked size."""
    import vdd
    base, size = struct.unpack_from('<II', exe, 24); A = np.frombuffer(exe, '<u4', len(exe) // 4); R = {}
    for i, (n, s, z) in enumerate(vdd.members(V)):
        up = struct.unpack_from('>I', V, s + 12)[0] if vdd.iscnx(V[s:]) else z; R[i] = []
        for k in np.nonzero((A[1:-1] == z) & (A[2:] == up))[0]:
            q = int(A[k]) - base + 0x800
            if 0 < q < len(exe) and exe[q:q + len(n) + 1] == n.encode() + b'\0': R[i].append(4 * int(k) + 4)
    return R


if __name__ == '__main__':
    import vdd
    d = Disc(sys.argv[1]); print('bad sectors', len(check(sys.argv[1])))
    exes = [n for n in d.files if n.endswith('.EXE') or n.startswith('SLPS')]
    for v in d.files:
        if not v.endswith('.VDD'): continue
        b = d.get(v); own = [e for e in exes if e.split('/')[0] == v.split('/')[0] or '/' not in v and '/' not in e]
        R = dir_records(d.get(own[0]), b); print(v, own[0], len(R), 'members, records per member:', sorted({len(x) for x in R.values()}), 'none:', [vdd.members(b)[i][0] for i in R if not R[i]][:8])
