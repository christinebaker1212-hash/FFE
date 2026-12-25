"""Pictures and colours of the Oracle games for the EX version.

ex_art.json     where each tile comes from: "game bank:address mode" -> "PLACE=TILE.FLIP ...". PLACE is bank and tile
                number in this game's ROM, TILE the number in the Oracle sheet (hex), FLIP 1 = left-right, 2 = upside down.
                No graphics are kept in the repo: the build reads them out of the user's own Oracle ROMs.
ex_colours.json where this game's palettes are, and the Oracle colour that takes the place of each colour.
Only pictures are read from the Oracle ROMs, never text."""
import json, os, hashlib
H = os.path.dirname(os.path.abspath(__file__))
SHA = dict(ages='b45574733c79003705b3b70efd773921a58a850d', seasons='8862efcc3656def279e8a710698d8e79248b4cbb')
def load(paths):
    out = {}
    for p in paths:
        d = open(p, 'rb').read(); h = hashlib.sha1(d).hexdigest(); out[{v: k for k, v in SHA.items()}[h]] = d
    assert len(out) == 2, 'both Oracle ROMs are needed'; return out
def decompress(d, bank, addr, mode, ntiles):
    """a sheet as the Oracle games store it (bank 0, $0672 in Ages): plain, common byte, two kinds of LZ"""
    o = bank * 0x4000 + addr - 0x4000; n = ntiles * 16; out = bytearray()
    if mode == 0: return bytes(d[o:o + n])
    if mode == 0x80:
        for _ in range(ntiles):
            m = d[o:o + 2]; o += 2
            if not (m[0] | m[1]): out += d[o:o + 16]; o += 16; continue
            c = d[o]; o += 1
            for k in m:
                for i in range(8):
                    if k >> (7 - i) & 1: out.append(c)
                    else: out.append(d[o]); o += 1
        return bytes(out)
    while len(out) < n:
        k = d[o]; o += 1
        for i in range(8):
            if len(out) >= n: break
            if not k >> (7 - i) & 1: out.append(d[o]); o += 1; continue
            if mode == 0x40:
                v = d[o]; o += 1; dist = v & 0x1F; ln = v >> 5
                if ln: ln += 1
                else: ln = d[o]; o += 1
            else:
                v = d[o + 1]; dist = d[o] | (v & 7) << 8; ln = v >> 3; o += 2
                if ln: ln += 2
                else: ln = d[o]; o += 1
            for _ in range(ln or 256):
                if len(out) >= n: break
                p = len(out) - dist - 1; out.append(out[p] if p >= 0 else 0)
    return bytes(out)
def flip(b, f):
    r = [b[i:i + 2] for i in range(0, 16, 2)]
    if f & 2: r = r[::-1]
    if f & 1: r = [bytes(int(f'{c:08b}'[::-1], 2) for c in q) for q in r]
    return b''.join(r)
def art(oracle):
    """[(bank, address, 16 bytes)]"""
    out = []
    for k, v in json.load(open(H + '/ex_art.json')).items():
        g, a, m = k.split(); l = [x.replace('=', '.').split('.') for x in v.split()]
        s = decompress(oracle[g], int(a[:2], 16), int(a[3:], 16), int(m, 16), 1 + max(int(t, 16) for _, t, _ in l))
        for p, t, f in l: out.append((int(p[:2], 16), 0x4000 + 16 * int(p[2:], 16), flip(s[16 * int(t, 16):][:16], int(f))))
    return out
def colours(jp):
    """[(bank, address, bytes)] for every palette"""
    c = json.load(open(H + '/ex_colours.json')); one = c['colour']; whole = {tuple(a): b for a, b in c['whole']}; main = set(c['main']); out = []
    pos = lambda s: (int(s[:2], 16), int(s[3:], 16)); by = lambda l: b''.join(int(x, 16).to_bytes(2, 'little') for x in l)
    get = lambda b, a, n: ['%04X' % (jp[o] | jp[o + 1] << 8) for o in range(b * 0x4000 + a - 0x4000, b * 0x4000 + a - 0x4000 + 2 * n, 2)]
    for s, n in c['palettes']:
        b, a = pos(s)
        for i in range(n):
            p = get(b, a + 8 * i, 4); out.append((b, a + 8 * i, by(whole.get(tuple(p)) or [one.get(x, x) for x in p])))
    s, n = c['single']; b, a = pos(s); p = get(b, a, n)
    out.append((b, a, by(one.get(x, x) if x in main else x for x in p)))
    return out
