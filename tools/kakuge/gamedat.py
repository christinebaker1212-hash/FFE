"""GAME.DAT reader/writer for Kakuge Yarou.

File table: 283 (sector, size) pairs at RAM 0x80061D38 in SLPS_025.95.
Each file is stored compressed with the scheme decoded at 0x80047318:

  control byte c: cmd = c >> 6, n = c & 0x3F
    n == 0 -> next byte b; if b: n = b + 0x3F
                         else: n = b1 | b2<<8 | b3<<16, + 0x13F (3 more bytes)
  cmd 0: n zero bytes
  cmd 1: n literal bytes follow
  cmd 2: one byte follows, repeated n times
  cmd 3: copy n bytes from (out - dist); dist byte d follows;
         d == 0 -> dist = (next byte << 8) + 0x100, and one more byte is skipped
"""
import struct

TABLE = 0x80061D38
NFILES = 283


def read_table(exe_body):
    o = TABLE - 0x80010000
    return [struct.unpack('<2I', exe_body[o + i * 8:o + i * 8 + 8]) for i in range(NFILES)]


def decompress(src):
    out = bytearray()
    i = 0
    n_src = len(src)
    while i < n_src:
        c = src[i]
        cmd, n = c >> 6, c & 0x3F
        if n == 0:
            i += 1
            b = src[i]
            if b:
                n = b + 0x3F
            else:
                n = (src[i + 1] | src[i + 2] << 8 | src[i + 3] << 16) + 0x13F
                i += 3
        if cmd == 0:
            out += bytes(n)
        elif cmd == 1:
            out += src[i + 1:i + 1 + n]
            i += n
        elif cmd == 2:
            i += 1
            out += bytes([src[i]]) * n
        else:
            i += 1
            dist = src[i]
            if dist == 0:
                i += 1
                dist = (src[i] << 8) + 0x100
                i += 1
            p = len(out) - dist
            for k in range(n):
                out.append(out[p + k])
        i += 1
    return bytes(out)


def _count(n):
    """Encode count n (>=1) given cmd bits are OR'd in later. Returns (low6, extra)."""
    if n < 0x40:
        return n, b''
    if n - 0x3F <= 0xFF:
        return 0, bytes([n - 0x3F])
    m = n - 0x13F
    assert 0 <= m < (1 << 24)
    return 0, b'\0' + bytes([m & 0xFF, (m >> 8) & 0xFF, m >> 16])


def _emit(cmd, n, payload=b''):
    low, extra = _count(n)
    return bytes([(cmd << 6) | low]) + extra + payload


def compress(data):
    """Greedy compressor producing the format above (zero runs, byte runs,
    back-references with distance 1..255 or multiples of 256 >= 256, literals)."""
    out = bytearray()
    lit = bytearray()
    n = len(data)
    i = 0
    # hash chains for 3-byte sequences
    heads = {}

    def flush():
        nonlocal lit
        p = 0
        while p < len(lit):
            k = min(len(lit) - p, 0x13F + 0xFFFFFF)
            out.extend(_emit(1, k, bytes(lit[p:p + k])))
            p += k
        lit = bytearray()

    def add_hash(pos):
        if pos + 3 <= n:
            heads.setdefault(data[pos:pos + 3], []).append(pos)

    while i < n:
        b = data[i]
        # run length of the same byte
        r = 1
        while i + r < n and data[i + r] == b and r < 0x100000:
            r += 1
        best_len, best_dist = 0, 0
        cand = heads.get(data[i:i + 3]) if i + 3 <= n else None
        if cand:
            for p in reversed(cand[-64:]):
                dist = i - p
                if dist > 0xFF and (dist & 0xFF):
                    continue
                if dist > 0xFF00 + 0x100:
                    break
                L = 0
                while i + L < n and data[p + L] == data[i + L] and L < 0x10000:
                    L += 1
                if L > best_len:
                    best_len, best_dist = L, dist
        if r >= 3 and r >= best_len:
            flush()
            if b == 0:
                out.extend(_emit(0, r))
            else:
                out.extend(_emit(2, r, bytes([b])))
            for k in range(r):
                add_hash(i + k)
            i += r
        elif best_len >= 4:
            flush()
            if best_dist <= 0xFF:
                out.extend(_emit(3, best_len, bytes([best_dist])))
            else:
                out.extend(_emit(3, best_len, bytes([0, (best_dist - 0x100) >> 8, 0])))
            for k in range(best_len):
                add_hash(i + k)
            i += best_len
        else:
            lit.append(b)
            add_hash(i)
            i += 1
    flush()
    return bytes(out)


def write_table(exe_body, table):
    """Store (sector, size) pairs back into the EXE body (bytearray)."""
    o = TABLE - 0x80010000
    for i, (sec, size) in enumerate(table):
        struct.pack_into('<2I', exe_body, o + i * 8, sec, size)


def rebuild(gd, table, replace):
    """Lay the files out again, in order, sector-aligned.

    gd: original GAME.DAT bytes; table: original (sector, size) list;
    replace: {index: new stored bytes}. Returns (new GAME.DAT, new table).
    The result has exactly the original length (files must still fit)."""
    out = bytearray()
    new_table = []
    for i, (sec, size) in enumerate(table):
        data = replace.get(i)
        if data is None:
            # unchanged: copy its whole sectors (keeps the original padding)
            new_table.append((len(out) // 2048, size))
            out += gd[sec * 2048:sec * 2048 + (size + 2047) // 2048 * 2048]
            continue
        new_table.append((len(out) // 2048, len(data)))
        out += data
        out += bytes((-len(out)) % 2048)
    if len(out) > len(gd):
        raise ValueError('GAME.DAT would grow by %d bytes' % (len(out) - len(gd)))
    out += bytes(len(gd) - len(out))
    return bytes(out), new_table
