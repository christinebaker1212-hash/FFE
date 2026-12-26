"""Extract the names and messages of the two built-in games -> script/rta/tutorial.json, jewel.json.
usage: extract_games.py jp.gba"""
import sys, os, json
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from table import MAP
from extract_rom import merge, SHA1
SAMPLES = 0x71b2b4, 0x71ee14                              # sample data of the editors: the same format, not compressed
GAMES = {'tutorial': (0x79ed28, 0x7a4523), 'jewel': (0x71ee14, 0x72a859)}
KINDS = {1: ('title', 7), 3: ('hero', 10), 4: ('class', 9), 5: ('monster', 12), 6: ('skill', 6), 7: ('item', 4), 9: ('keyword', 2)}
def lz77(b, o):
    n = int.from_bytes(b[o + 1:o + 4], 'little'); assert b[o] == 0x10; o += 4; out = bytearray()
    while len(out) < n:
        f = b[o]; o += 1
        for i in range(8):
            if len(out) >= n: break
            if f & 0x80 >> i:
                v = b[o] << 8 | b[o + 1]; o += 2; d = (v & 0xfff) + 1
                for _ in range((v >> 12) + 3): out.append(out[-d])
            else: out.append(b[o]); o += 1
    return bytes(out[:n]), o
def decode(b):
    """compact bytes -> text; control codes 0x0bnn-0x10nn -> {Bnn}"""
    s = ''; i = 0
    while i < len(b):
        c = b[i]
        if c == 10 or c > 16: i += 1
        else: c = c << 8 | b[i + 1]; i += 2
        s += '\n' if c == 10 else MAP.get(c) or '{%X%02d}' % (c >> 8, c & 255)
    return s
def sections(B): return [(int.from_bytes(B[0x48 + 4 * i:0x4a + 4 * i], 'little'), int.from_bytes(B[0x4a + 4 * i:0x4c + 4 * i], 'little')) for i in range(16)]
def cstr(B, o):
    p = o
    while B[p]: p += 2 if B[p] <= 16 and B[p] != 10 else 1       # 0x100, 0x200... have a zero low byte
    return B[o:p]
def rows(B):
    S = sections(B); out = []
    def add(kind, o):
        b = cstr(B, o)
        if b: out.append(dict(id='%s:%04x' % (kind, o), ja=decode(b), bytes=len(b)))
    p = S[0][0] + 4                                          # system record: names of the five skill elements
    for i in range(5): add('element', p); p += len(cstr(B, p)) + 1
    for i in sorted(KINDS):
        k, off = KINDS[i]; o, n = S[i]; end = o + n
        while o < end:
            if off < B[o + 1]: add(k, o + off)
            if i == 1: add('author', o + off + len(cstr(B, o + off)) + 1)
            o += B[o + 1]
        assert o == end, (i, hex(o), hex(end))
    o, n = S[11]; end = o + n; p = o                       # maps: [id u8][length u16][type: 0 field, 1/2] ... name
    while p < end:
        if B[p + 3]: add('map', p + 11 + (B[p + 3] == 2))
        p += B[p + 1] | B[p + 2] << 8
    o, n = S[12]; end = o + n                                # messages: banks [id][length u16][count], records [id][length u16][face] text
    while o < end:
        bank, ln, p = B[o], B[o + 1] | B[o + 2] << 8, o + 4
        while p < o + ln:
            l = B[p + 1] | B[p + 2] << 8; t = cstr(B, p + 4); assert len(t) == l - 5
            add('msg%02d.%02x' % (bank, B[p]), p + 4)
            if out[-1]['id'].endswith('%04x' % (p + 4)): out[-1]['face'] = B[p + 3]
            p += l
        assert p == o + ln; o = p
    return out, S
if __name__ == '__main__':
    R = open(sys.argv[1], 'rb').read()
    for g, (a, e) in GAMES.items():
        B, end = lz77(R, a); assert end == e or end <= e, hex(end)
        merge(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../script/rta/%s.json' % g), rows(B)[0])
    merge(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../script/rta/samples.json'), rows(R[slice(*SAMPLES)])[0])
