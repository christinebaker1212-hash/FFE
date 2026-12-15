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


def _cost(n):
    return 1 if n < 0x40 else (2 if n - 0x3F <= 0xFF else 5)


def compress_best(data, chain=24):
    """Smaller (slower) compression in the same format: the cheapest parse
    of the whole file by dynamic programming over literals, runs and
    back-references, instead of compress()'s greedy choice."""
    n = len(data)
    INF = 1 << 60
    run = [1] * (n + 1)
    for i in range(n - 2, -1, -1):
        if data[i] == data[i + 1] and run[i + 1] < 0x100000:
            run[i] = run[i + 1] + 1
    # longest near (1..255) and far (k*256) match at each position
    def common(p, i, lim):
        L = 0
        while L + 32 <= lim and data[p + L:p + L + 32] == data[i + L:i + L + 32]:
            L += 32
        while L < lim and data[p + L] == data[i + L]:
            L += 1
        return L
    heads = {}
    near = [(0, 0)] * n
    far = [(0, 0)] * n
    for i in range(n):
        if i + 3 > n:
            break
        key = data[i:i + 3]
        lst = heads.get(key)
        if lst is None:
            lst = heads[key] = []
        if run[i] < 16 or (i and data[i - 1] != data[i]):
            lim = min(n - i, 0x2000)
            bn = (0, 0)
            for p in reversed(lst[-chain:]):
                dist = i - p
                if dist > 0xFF:
                    break
                L = common(p, i, lim)
                if L > bn[0]:
                    bn = (L, dist)
            bf = (0, 0)
            for k in range(1, 0x100):
                p = i - 0x100 * k
                if p < 0:
                    break
                if data[p:p + 3] == key:
                    L = common(p, i, lim)
                    if L > bf[0]:
                        bf = (L, 0x100 * k)
                if k >= 16 and bf[0] == 0:
                    break
            near[i], far[i] = bn, bf
        lst.append(i)
    dp0 = [0] * (n + 1)     # cost of data[i:] when a literal here starts a new run
    dp1 = [0] * (n + 1)     # ... when a literal here extends the current run
    ch = [None] * (n + 1)   # best non-literal choice: (cmd, length, dist)
    cn = [INF] * (n + 1)
    for i in range(n - 1, -1, -1):
        best, choice = INF, None
        r = run[i]
        b = data[i]
        lens = {r} | set(range(1 if b == 0 else 3, min(r, 12) + 1))
        for l in lens:
            c = (_cost(l) if b == 0 else _cost(l) + 1) + dp0[i + l]
            if c < best:
                best, choice = c, (0 if b == 0 else 2, l, 0)
        for (L, dist), extra in ((near[i], 1), (far[i], 3)):
            if L >= 3:
                for l in {L, 63, 0x13F} | set(range(3, min(L, 24) + 1)):
                    if 3 <= l <= L:
                        c = _cost(l) + extra + dp0[i + l]
                        if c < best:
                            best, choice = c, (3, l, dist)
        cn[i], ch[i] = best, choice
        dp1[i] = min(1 + dp1[i + 1], best)
        dp0[i] = min(2 + dp1[i + 1], best)
    out = bytearray()
    lit = bytearray()

    def flush():
        nonlocal lit
        p = 0
        while p < len(lit):
            k = min(len(lit) - p, 0x13F + 0xFFFFFF)
            out.extend(_emit(1, k, bytes(lit[p:p + k])))
            p += k
        lit = bytearray()
    i, inrun = 0, False
    while i < n:
        litc = (1 if inrun else 2) + dp1[i + 1]
        if ch[i] is not None and cn[i] <= litc:
            flush()
            cmd, l, dist = ch[i]
            if cmd == 0:
                out.extend(_emit(0, l))
            elif cmd == 2:
                out.extend(_emit(2, l, bytes([data[i]])))
            elif dist <= 0xFF:
                out.extend(_emit(3, l, bytes([dist])))
            else:
                out.extend(_emit(3, l, bytes([0, (dist - 0x100) >> 8, 0])))
            i += l
            inrun = False
        else:
            lit.append(data[i])
            i += 1
            inrun = True
    flush()
    return bytes(out)


def write_table(exe_body, table):
    """Store (sector, size) pairs back into the EXE body (bytearray)."""
    o = TABLE - 0x80010000
    for i, (sec, size) in enumerate(table):
        struct.pack_into('<2I', exe_body, o + i * 8, sec, size)


def rebuild(gd, table, replace):
    """Lay the files out again, sector-aligned.

    gd: original GAME.DAT bytes; table: original (sector, size) list;
    replace: {index: new stored bytes}. Returns (new GAME.DAT, new table).
    The result has exactly the original length (files must still fit).

    First choice: every file stays in its original sectors; a replaced file
    that needs more sectors than it had moves into space freed by files that
    shrank (the loader at 0x8003A448 reads each file by its own table entry,
    so files need not be in order). Unchanged sectors stay byte-identical,
    which keeps patches small. If that does not fit, the files are packed in
    order instead."""
    placed = _in_place(gd, table, replace)
    if placed is not None:
        return placed
    return _packed(gd, table, replace)


def _in_place(gd, table, replace):
    sec = lambda n: (n + 2047) // 2048  # noqa: E731
    holes = []
    grow = []
    new_table = list(table)
    for i, (s0, size) in enumerate(table):
        if i not in replace:
            continue
        k0, k = sec(size), sec(len(replace[i]))
        if k <= k0:
            new_table[i] = (s0, len(replace[i]))
            if k < k0:
                holes.append([s0 + k, k0 - k])
        else:
            grow.append(i)
            holes.append([s0, k0])
    for i in sorted(grow, key=lambda i: -len(replace[i])):
        k = sec(len(replace[i]))
        fit = [h for h in holes if h[1] >= k]
        if not fit:
            return None
        h = min(fit, key=lambda h: h[1])
        new_table[i] = (h[0], len(replace[i]))
        h[0] += k
        h[1] -= k
    out = bytearray(gd)
    for i, data in replace.items():
        s0 = new_table[i][0] * 2048
        out[s0:s0 + sec(len(data)) * 2048] = data + bytes(sec(len(data)) * 2048 - len(data))
    return bytes(out), new_table


def _packed(gd, table, replace):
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
