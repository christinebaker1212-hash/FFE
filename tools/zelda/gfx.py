"""Graphics loading as the game does it (bank 0, $0672 in Ages): the header tables in bank 1
and the four storage modes (raw, common-byte, two LZ variants)."""
class R:
    def __init__(s, d, bank, a): s.d, s.o = d, bank * 0x4000 + a - 0x4000
    def b(s): v = s.d[s.o]; s.o += 1; return v
def decompress(d, bank, addr, mode, ntiles):
    """-> (data, end offset). bank 0 addresses below 4000 are taken as they are"""
    r = R(d, bank, addr); n = ntiles * 16; out = bytearray()
    if mode == 0:
        return bytes(d[r.o:r.o + n]), r.o + n
    if mode == 0x80:
        for _ in range(ntiles):
            m = [r.b(), r.b()]
            if not (m[0] | m[1]): out += bytes(r.b() for _ in range(16)); continue
            c = r.b()
            for k in m:
                for i in range(8): out.append(c if k >> (7 - i) & 1 else r.b())
        return bytes(out), r.o
    while len(out) < n:
        k = r.b()
        for i in range(8):
            if len(out) >= n: break
            if not k >> (7 - i) & 1: out.append(r.b()); continue
            if mode == 0x40:
                v = r.b(); dist = v & 0x1F; ln = (v >> 5) + 1 if v >> 5 else r.b()
            else:
                lo = r.b(); v = r.b(); dist = lo | (v & 7) << 8; ln = (v >> 3) + 2 if v >> 3 else r.b()
            ln = ln or 256
            for _ in range(ln):
                if len(out) >= n: break
                p = len(out) - dist - 1; out.append(out[p] if p >= 0 else 0)
    return bytes(out), r.o
def find(d, h):
    b = bytes.fromhex(h); o = d.find(b); assert o >= 0; return o
def headers(d, compressed=True):
    """list of header sets: [[(offset, bank, mode, src, dst, vbk, ntiles)...]...]"""
    # `ld a,e / ld hl,TABLE / rst 18 / ldi a,(hl) / ld h,(hl) / ld l,a` in the loader
    ks = [k for k in range(0x5A0, 0x700) if d[k] == 0x7B and d[k + 1] == 0x21 and d[k + 4] == 0xDF]
    k = ks[1 if compressed else 0]
    t = d[k + 2] | d[k + 3] << 8; w = lambda a: d[a] | d[a + 1] << 8
    ps = []; a = t
    while not ps or a < min(p for p in ps if p >= t): 
        p = w(a)
        if not 0x4000 <= p < 0x8000: break
        ps.append(p); a += 2
    out = []
    for p in ps:
        l = []
        while True:
            c, sh, sl, dh, dl, n = d[p:p + 6]
            l.append((p, c & 0x3F, c & 0xC0, sh << 8 | sl, dh << 8 | (dl & 0xF0), dl & 15, (n & 0x7F) + 1)); p += 6
            if not n & 0x80: break
        out.append(l)
    return out
