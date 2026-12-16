"""Square LZS (FF7/FF8): u32 compressed size, then flag bytes (LSB first, 1 = literal byte,
0 = 2-byte reference: offset = b0 | (b1 & 0xF0) << 4 into a 4 KB ring buffer that starts
at 0xFEE, length = (b1 & 0x0F) + 3)."""
import struct

def decompress(data, with_header=True, limit=None):
    if with_header:
        n = struct.unpack_from('<I', data, 0)[0]; src = data[4:4 + n]
    else:
        src = data
    out = bytearray(); p = 0; L = len(src)
    while p < L:
        flags = src[p]; p += 1
        for bit in range(8):
            if p >= L: break
            if flags >> bit & 1:
                out.append(src[p]); p += 1
            else:
                if p + 1 >= L: p = L; break
                b0, b1 = src[p], src[p + 1]; p += 2
                off = b0 | (b1 & 0xF0) << 4; ln = (b1 & 0x0F) + 3
                # ring offset -> absolute position in output
                pos = len(out)
                start = pos - ((pos - 18 - off) & 0xFFF)
                for k in range(ln):
                    q = start + k
                    out.append(out[q] if 0 <= q < len(out) else 0)
            if limit and len(out) >= limit: return bytes(out)
    return bytes(out)

def compress_literal(data):
    """Store-only LZS (all literals). Valid, larger than the input by 1/8."""
    out = bytearray()
    for i in range(0, len(data), 8):
        chunk = data[i:i + 8]; out.append((1 << len(chunk)) - 1); out += chunk
    return struct.pack('<I', len(out)) + bytes(out)

def compress(data):
    """LZS with back-references (greedy, hash chains). Decodes with decompress() and the game's
    decoder: a reference copies from `distance` bytes back (1..4095 within the 4 KB ring)."""
    n = len(data); out = bytearray(); head = {}; prev = [0] * n
    i = 0; flags_pos = -1; bit = 8
    def put_flag(lit):
        nonlocal flags_pos, bit
        if bit == 8:
            flags_pos = len(out); out.append(0); bit = 0
        if lit: out[flags_pos] |= 1 << bit
        bit += 1
    def insert(p):
        if p + 3 <= n:
            k = data[p:p + 3]; prev[p] = head.get(k, -1); head[k] = p
    while i < n:
        best_len = 0; best_pos = 0
        if i + 3 <= n:
            c = head.get(data[i:i + 3], -1); tries = 0; lim = min(18, n - i)
            while c >= 0 and i - c < 4096 and tries < 64:
                l = 3
                while l < lim and data[c + l] == data[i + l]: l += 1
                if l > best_len:
                    best_len, best_pos = l, c
                    if l == lim: break
                c = prev[c]; tries += 1
        if best_len >= 3:
            put_flag(False)
            off = (best_pos - 18) & 0xFFF
            out.append(off & 0xFF); out.append((off >> 4 & 0xF0) | (best_len - 3))
            for p in range(i, i + best_len): insert(p)
            i += best_len
        else:
            put_flag(True); out.append(data[i]); insert(i); i += 1
    return struct.pack('<I', len(out)) + bytes(out)

def compress_best(data, tries=256):
    """Optimal-parse LZS: for every position the longest match (hash chains) and then the
    cheapest literal/reference sequence (literal 9 bits, reference 17 bits)."""
    n = len(data); head = {}; prev = [-1] * n
    mlen = [0] * n; mpos = [0] * n
    for i in range(n):
        if i + 3 <= n:
            k = data[i:i + 3]; c = head.get(k, -1); best = 0; bp = 0; t = 0; lim = min(18, n - i)
            while c >= 0 and i - c < 4096 and t < tries:
                l = 3
                while l < lim and data[c + l] == data[i + l]: l += 1
                if l > best:
                    best, bp = l, c
                    if l == lim: break
                c = prev[c]; t += 1
            mlen[i], mpos[i] = best, bp
            prev[i] = head.get(k, -1); head[k] = i
    cost = [0] * (n + 1); choice = [0] * (n + 1)
    for i in range(n - 1, -1, -1):
        bc = 9 + cost[i + 1]; ch = 0
        for L in range(3, mlen[i] + 1):
            c = 17 + cost[i + L]
            if c < bc: bc, ch = c, L
        cost[i] = bc; choice[i] = ch
    out = bytearray(); i = 0; fp = -1; bit = 8
    while i < n:
        if bit == 8: fp = len(out); out.append(0); bit = 0
        L = choice[i]
        if L:
            off = (mpos[i] - 18) & 0xFFF
            out.append(off & 0xFF); out.append((off >> 4 & 0xF0) | (L - 3)); i += L
        else:
            out[fp] |= 1 << bit; out.append(data[i]); i += 1
        bit += 1
    return struct.pack('<I', len(out)) + bytes(out)
