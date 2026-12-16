"""BPS patch creation and application (beat format).

  python3 tools/bps.py make SOURCE TARGET OUT.bps
  python3 tools/bps.py apply SOURCE PATCH.bps OUT
  python3 tools/bps.py make-linear SOURCE TARGET OUT.bps     (large images, streaming)
  python3 tools/bps.py make-sectors SOURCE TARGET OUT.bps    (CD images, sector by sector)
  python3 tools/bps.py apply-files SOURCE PATCH.bps OUT      (large images)

The encoder copies from the source wherever it can (SourceRead at the same offset,
SourceCopy from anywhere, TargetCopy from earlier output), so a patch made against the
original Japanese ROM carries the new data, not the original game's.
"""
import sys, zlib

def _num(n):
    out = bytearray()
    while True:
        x = n & 0x7F; n >>= 7
        if n == 0: out.append(0x80 | x); return bytes(out)
        out.append(x); n -= 1

def _read(p, i):
    data, shift = 0, 1
    while True:
        x = p[i]; i += 1
        data += (x & 0x7F) * shift
        if x & 0x80: return data, i
        shift <<= 7; data += shift

K = 8
def make(src, tgt):
    idx = {}
    for i in range(len(src) - K + 1):
        idx.setdefault(src[i:i + K], []).append(i)
    tdx = {}
    out = bytearray(b'BPS1') + _num(len(src)) + _num(len(tgt)) + _num(0)
    lit = bytearray(); src_rel = 0; tgt_rel = 0
    def flush():
        nonlocal lit
        if lit:
            out.extend(_num(((len(lit) - 1) << 2) | 1)); out.extend(lit); lit = bytearray()
    i = 0
    while i < len(tgt):
        # same-offset source run
        n = 0
        while i + n < len(tgt) and i + n < len(src) and src[i + n] == tgt[i + n]: n += 1
        best, kind, at = n, 0, 0
        if best < 32:
            key = tgt[i:i + K]
            for cand, k in ((idx.get(key, ())[:64], 2), (tdx.get(key, ())[-32:], 3)):
                for p in cand:
                    m = 0
                    lim = len(src) - p if k == 2 else i - p
                    while i + m < len(tgt) and m < lim and (src if k == 2 else tgt)[p + m] == tgt[i + m]: m += 1
                    if m > best: best, kind, at = m, k, p
        if (kind == 0 and best >= 4) or (kind and best >= K + 4):
            flush()
            out.extend(_num(((best - 1) << 2) | kind))
            if kind == 2:
                d = at - src_rel; out.extend(_num((abs(d) << 1) | (d < 0))); src_rel = at + best
            elif kind == 3:
                d = at - tgt_rel; out.extend(_num((abs(d) << 1) | (d < 0))); tgt_rel = at + best
            for j in range(i, i + best):
                if j + K <= len(tgt): tdx.setdefault(tgt[j:j + K], []).append(j)
            i += best
        else:
            if i + K <= len(tgt): tdx.setdefault(tgt[i:i + K], []).append(i)
            lit.append(tgt[i]); i += 1
    flush()
    out.extend((zlib.crc32(src) & 0xFFFFFFFF).to_bytes(4, 'little'))
    out.extend((zlib.crc32(tgt) & 0xFFFFFFFF).to_bytes(4, 'little'))
    out.extend((zlib.crc32(out) & 0xFFFFFFFF).to_bytes(4, 'little'))
    return bytes(out)

def apply(src, p):
    assert p[:4] == b'BPS1', 'not a BPS patch'
    assert zlib.crc32(p[:-4]) & 0xFFFFFFFF == int.from_bytes(p[-4:], 'little'), 'patch damaged'
    assert zlib.crc32(src) & 0xFFFFFFFF == int.from_bytes(p[-12:-8], 'little'), 'wrong source ROM'
    i = 4
    ss, i = _read(p, i); ts, i = _read(p, i); ms, i = _read(p, i); i += ms
    assert ss == len(src)
    out = bytearray(); sr = tr = 0
    while i < len(p) - 12:
        d, i = _read(p, i); cmd = d & 3; n = (d >> 2) + 1
        if cmd == 0: out += src[len(out):len(out) + n]
        elif cmd == 1: out += p[i:i + n]; i += n
        else:
            o, i = _read(p, i); o = -(o >> 1) if o & 1 else o >> 1
            if cmd == 2: sr += o; out += src[sr:sr + n]; sr += n
            else:
                tr += o
                for _ in range(n): out.append(out[tr]); tr += 1
    assert len(out) == ts
    assert zlib.crc32(out) & 0xFFFFFFFF == int.from_bytes(p[-8:-4], 'little'), 'result mismatch'
    return bytes(out)

def make_linear(src_path, tgt_path, out_path, chunk=1 << 20):
    """Streaming encoder for large images (CD images): SourceRead where the target byte equals
    the source byte at the same offset, TargetRead otherwise.  Memory stays at a few MB."""
    import os
    ss, ts = os.path.getsize(src_path), os.path.getsize(tgt_path)
    out = open(out_path, 'wb'); hdr = bytearray(b'BPS1') + _num(ss) + _num(ts) + _num(0)
    pcrc = zlib.crc32(hdr); out.write(hdr)
    def emit(b):
        nonlocal pcrc
        pcrc = zlib.crc32(b, pcrc); out.write(b)
    scrc = tcrc = 0; run_kind = None; run_len = 0; lit = bytearray()
    def flush():
        nonlocal run_kind, run_len, lit
        if run_kind == 0 and run_len: emit(_num(((run_len - 1) << 2) | 0))
        elif run_kind == 1 and lit: emit(_num(((len(lit) - 1) << 2) | 1) + bytes(lit))
        run_kind = None; run_len = 0; lit = bytearray()
    fs, ft = open(src_path, 'rb'), open(tgt_path, 'rb'); pos = 0
    while pos < ts:
        a = fs.read(chunk) if pos < ss else b''
        b = ft.read(chunk)
        scrc = zlib.crc32(a, scrc); tcrc = zlib.crc32(b, tcrc)
        if a[:len(b)] == b:
            if run_kind != 0: flush(); run_kind = 0
            run_len += len(b)
        else:
            i = 0
            while i < len(b):
                same = i < len(a) and a[i] == b[i]
                # find the end of this stretch
                j = i
                if same:
                    while j < len(b) and j < len(a) and a[j] == b[j]: j += 1
                    if j - i >= 8 or run_kind == 0:
                        if run_kind != 0: flush(); run_kind = 0
                        run_len += j - i; i = j; continue
                else:
                    while j < len(b) and not (j < len(a) and a[j] == b[j]): j += 1
                if run_kind != 1: flush(); run_kind = 1
                lit += b[i:j]; i = j
        pos += len(b)
    rest = fs.read()
    while rest: scrc = zlib.crc32(rest, scrc); rest = fs.read()
    flush()
    emit(scrc.to_bytes(4, 'little')); emit(tcrc.to_bytes(4, 'little'))
    out.write(pcrc.to_bytes(4, 'little')); out.close()

def make_sectors(src_path, tgt_path, out_path, moves=None, size=2352):
    """Streaming encoder for CD images, sector by sector.  Each target sector is coded against
    the source sector at the same offset, or against the one `moves` names (target sector ->
    source sector, for files the build relocated): equal stretches become SourceRead or
    SourceCopy, the rest TargetRead.  Memory stays small (the images are memory-mapped)."""
    import mmap, os
    moves = moves or {}
    ss, ts = os.path.getsize(src_path), os.path.getsize(tgt_path)
    fs, ft = open(src_path, 'rb'), open(tgt_path, 'rb')
    S = mmap.mmap(fs.fileno(), 0, access=mmap.ACCESS_READ)
    T = mmap.mmap(ft.fileno(), 0, access=mmap.ACCESS_READ)
    out = open(out_path, 'wb'); hdr = bytearray(b'BPS1') + _num(ss) + _num(ts) + _num(0)
    pcrc = zlib.crc32(hdr); out.write(hdr)
    buf = bytearray()
    def emit(b):
        buf.extend(b)
        if len(buf) > 1 << 20: put()
    def put():
        nonlocal pcrc
        pcrc = zlib.crc32(buf, pcrc); out.write(buf); buf.clear()
    kind = None; run = 0; lit = bytearray(); cat = 0; src_rel = 0
    def flush():
        nonlocal kind, run, lit, src_rel
        if kind == 0 and run: emit(_num(((run - 1) << 2) | 0))
        elif kind == 1 and lit: emit(_num(((len(lit) - 1) << 2) | 1) + bytes(lit))
        elif kind == 2 and run:
            d = cat - src_rel; emit(_num(((run - 1) << 2) | 2) + _num((abs(d) << 1) | (d < 0)))
            src_rel = cat + run
        kind = None; run = 0; lit = bytearray()
    def copy(k, at, n):
        nonlocal kind, run, cat
        if kind == k and (k == 0 or cat + run == at): run += n; return
        flush(); kind = k; run = n; cat = at
    def literal(b):
        nonlocal kind
        if kind != 1: flush(); kind = 1
        lit.extend(b)
    pos = 0
    while pos < ts:
        n = min(size, ts - pos); b = T[pos:pos + n]
        r = moves.get(pos // size, pos // size) * size
        k = 0 if r == pos else 2
        a = S[r:r + n] if r + n <= ss else b''
        if a == b: copy(k, r, n)
        elif not a: literal(b)
        else:
            i = 0
            while i < n:
                j = i
                if a[i] == b[i]:
                    while j < n and a[j] == b[j]: j += 1
                    if j - i >= 8: copy(k, r + i, j - i); i = j; continue
                else:
                    while j < n and a[j] != b[j]: j += 1
                literal(b[i:j]); i = j
        pos += n
    flush()
    emit((zlib.crc32(S) & 0xFFFFFFFF).to_bytes(4, 'little'))
    emit((zlib.crc32(T) & 0xFFFFFFFF).to_bytes(4, 'little'))
    put(); out.write(pcrc.to_bytes(4, 'little')); out.close()

def apply_files(src_path, patch_path, out_path):
    """apply() for large images: source is read on demand."""
    p = open(patch_path, 'rb').read()
    assert p[:4] == b'BPS1', 'not a BPS patch'
    assert zlib.crc32(p[:-4]) & 0xFFFFFFFF == int.from_bytes(p[-4:], 'little'), 'patch damaged'
    fs = open(src_path, 'rb'); out = open(out_path, 'w+b')
    i = 4
    ss, i = _read(p, i); ts, i = _read(p, i); ms, i = _read(p, i); i += ms
    sr = tr = 0; op = 0; tcrc = 0
    while i < len(p) - 12:
        d, i = _read(p, i); cmd = d & 3; n = (d >> 2) + 1
        if cmd == 0: fs.seek(op); b = fs.read(n)
        elif cmd == 1: b = p[i:i + n]; i += n
        elif cmd == 2:
            o, i = _read(p, i); sr += -(o >> 1) if o & 1 else o >> 1
            fs.seek(sr); b = fs.read(n); sr += n
        else:
            o, i = _read(p, i); tr += -(o >> 1) if o & 1 else o >> 1
            out.flush(); bb = bytearray()
            for _ in range(n):
                if tr < op: out.seek(tr); bb += out.read(1)
                else: bb.append(bb[tr - op])
                tr += 1
            out.seek(op); b = bytes(bb)
        out.seek(op); out.write(b); op += len(b); tcrc = zlib.crc32(b, tcrc)
    assert op == ts and tcrc == int.from_bytes(p[-8:-4], 'little'), 'output mismatch'
    out.close()

if __name__ == '__main__':
    if sys.argv[1] == 'make-sectors':
        make_sectors(sys.argv[2], sys.argv[3], sys.argv[4]); print(sys.argv[4])
    elif sys.argv[1] == 'make-linear':
        make_linear(sys.argv[2], sys.argv[3], sys.argv[4]); print(sys.argv[4])
    elif sys.argv[1] == 'apply-files':
        apply_files(sys.argv[2], sys.argv[3], sys.argv[4]); print('wrote', sys.argv[4])
    elif sys.argv[1] == 'make':
        src, tgt = open(sys.argv[2], 'rb').read(), open(sys.argv[3], 'rb').read()
        p = make(src, tgt)
        assert apply(src, p) == tgt
        open(sys.argv[4], 'wb').write(p); print(sys.argv[4], len(p), 'bytes')
    else:
        open(sys.argv[4], 'wb').write(apply(open(sys.argv[2], 'rb').read(), open(sys.argv[3], 'rb').read()))
        print('wrote', sys.argv[4])
