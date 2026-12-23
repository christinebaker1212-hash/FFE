"""LZSS used by RPG Tkool 4 save data (Okumura style: N=4096, F=18, threshold 2, ring start 0xFEE) and the
save container used by CDDATA members 90 (sample scenario) and 91 (sample system)."""
import struct
def decompress(src):
    out = bytearray(); p = 0; fl = 0
    while p < len(src):
        fl >>= 1
        if not fl & 0x100: fl = src[p] | 0xff00; p += 1
        if fl & 1: out.append(src[p]); p += 1
        else:
            a, b = src[p], src[p + 1]; p += 2
            pos = a | (b & 0xf0) << 4; n = (b & 15) + 3
            s = len(out) + 0xfee
            q = (s & ~0xfff) + pos
            if q >= s: q -= 0x1000
            q -= 0xfee
            for i in range(n): out.append(out[q + i] if q + i >= 0 else 0)
    return bytes(out)
def compress(d):
    out = bytearray(); p = 0; n = len(d); heads = {}
    toks = []
    while p < n:
        best = 0; bq = 0
        if p + 3 <= n:
            for q in reversed(heads.get(d[p:p + 3], ())):
                if p - q > 4095: break
                l = 3
                while l < 18 and p + l < n and d[q + l] == d[p + l]: l += 1
                if l > best:
                    best, bq = l, q
                    if l == 18: break
        l = best if best >= 3 else 1
        toks.append((l, bq) if l > 1 else (1, d[p]))
        for i in range(p, p + l): heads.setdefault(d[i:i + 3], []).append(i)
        p += l
    for i in range(0, len(toks), 8):
        fl = 0; body = bytearray()
        for k, (l, v) in enumerate(toks[i:i + 8]):
            if l == 1: fl |= 1 << k; body.append(v)
            else:
                pos = (v + 0xfee) & 0xfff
                body += bytes((pos & 255, (pos >> 4 & 0xf0) | l - 3))
        out.append(fl); out += body
    return bytes(out)
def _base(card): return ((card[2] & 3) << 7) + 0x80
def checksum(b):
    s = sum(struct.unpack_from('<%dI' % (len(b) // 4), b)); r = len(b) & 3
    return (s + int.from_bytes(b[len(b) - r:], 'little')) & 0xffffffff
def unpack(card):
    o = _base(card); cs, sz, dsz = struct.unpack_from('<III', card, o + 0x38)
    body = card[o + 0x44:o + 0x44 + sz]
    assert checksum(body) == cs, 'checksum'
    d = decompress(body); assert len(d) == dsz == struct.unpack_from('<I', card, o + 0x34)[0]
    return d
def repack(card, data):
    o = _base(card); body = compress(data); assert decompress(body) == data
    r = bytearray(card[:o + 0x44]) + body
    struct.pack_into('<IIII', r, o + 0x34, len(data), checksum(body), len(body), len(data))
    assert len(r) <= len(card), 'save data larger than its blocks: %x > %x' % (len(r), len(card))
    return bytes(r) + bytes(len(card) - len(r))
if __name__ == '__main__':
    import sys
    c = open(sys.argv[1], 'rb').read(); d = unpack(c); open(sys.argv[2], 'wb').write(d); r = repack(c, d); assert unpack(r) == d; print(len(d), len(compress(d)))
