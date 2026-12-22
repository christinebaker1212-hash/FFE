"""The small 8x8 font of the menus and its labels.
Tiles: dir 1 file 10000 object 10003, a 256x24 strip of 8x8 tiles at (960,384) in video memory with two 2-bit layers:
rows 0-1 ASCII, 2-3 hiragana, 4-5 katakana.  8002A018 draws a string (ASCII + half-width kana, @ switches to hiragana)
with a fixed pitch of 7 px.  English puts small letters where the first hiragana row was and gives every character its
own pitch.  The label strings sit in the code overlays; each overlay's Japanese slots are refilled and repointed."""
import os, re, struct
import xref
HERE = os.path.dirname(os.path.abspath(__file__)); SRC = os.path.normpath(HERE + '/../../script/ff9/src/labels.txt')
MAINS = (10, 11, 12, 13, 20, 21); BASE = lambda n: 0x800A9800 if n in MAINS else 0x801EDF00
G = {c: g.split() for c, g in {                                       # X = body, one word a row from row 0
    'a': '. . .XX. ...X .XXX X..X .XXX', 'b': 'X... X... XXX. X..X X..X X..X XXX.', 'c': '. . .XX X.. X.. X.. .XX',
    'd': '...X ...X .XXX X..X X..X X..X .XXX', 'e': '. . .XX. X..X XXXX X... .XXX', 'f': '.XX X.. XXX X.. X.. X.. X..',
    'g': '. . .XXX X..X X..X .XXX ...X XXX.', 'h': 'X... X... XXX. X..X X..X X..X X..X', 'i': 'X . X X X X X', 'j': '.X . .X .X .X .X .X X.',
    'k': 'X... X... X..X X.X. XX.. X.X. X..X', 'l': 'X X X X X X X', 'm': '. . XXXX. X.X.X X.X.X X.X.X X.X.X', 'n': '. . XXX. X..X X..X X..X X..X',
    'o': '. . .XX. X..X X..X X..X .XX.', 'p': '. . XXX. X..X X..X XXX. X... X...', 'q': '. . .XXX X..X X..X .XXX ...X ...X',
    'r': '. . X.X XX. X.. X.. X..', 's': '. . .XXX X... .XX. ...X XXX.', 't': '. X.. XXX X.. X.. X.. .XX', 'u': '. . X..X X..X X..X X..X .XXX',
    'v': '. . X...X X...X .X.X. .X.X. ..X..', 'w': '. . X...X X.X.X X.X.X X.X.X .X.X.', 'x': '. . X..X X..X .XX. X..X X..X',
    'y': '. . X..X X..X X..X .XXX ...X XXX.', 'z': '. . XXXX ...X .XX. X... XXXX', '{': '.', '|': '.', '}': '. . . .X . . .X', '~': '.X .X X.'}.items()}
PITCH = {c: max(map(len, g)) + 1 for c, g in G.items()} | {'{': 4, '|': 10, '`': 5, '}': 4, '~': 3, 'i': 3, 'l': 3}

def tiles(px, w=128):
    """Draws the small letters into the 4bpp strip `px` (256x24, 128 bytes a row): layer 0 of tile row 2."""
    px = bytearray(px)
    for c, g in G.items():
        x0 = (ord(c) - 32) % 32 * 8; on = {(x, y) for y, r in enumerate(g) for x, v in enumerate(r) if v == 'X'}
        for y in range(8):
            for x in range(8):
                v = 1 if (x, y) in on else 3 if {(x - 1, y), (x, y - 1), (x - 1, y - 1)} & on else 0
                o = (16 + y) * w + (x0 + x) // 2; s = (x0 + x) % 2 * 4; px[o] = px[o] & ~(3 << s) | v << s
    return bytes(px)

def width(s): return sum(PITCH.get(c, 7) for c in s)
def pitches(): return bytes(PITCH.get(chr(c), 7) if chr(c) != '@' else 0 for c in range(128))

def table():
    T = {}
    for l in open(SRC, encoding='utf8'):
        l = l.rstrip('\n')
        if l[:2] != '# ' and ' = ' in l: a, b = l.split(' = ', 1); assert a not in T, a; T[a] = b
    return T

def strings(x, base):
    """(offset, slot size, text, refs) of every referenced label with kana."""
    for o in range(0, len(x) - 4, 4):
        if not (m := re.compile(rb'[\x20-\x7e\xa6-\xdf]{3,40}\0').match(x, o)): continue
        s = m.group()[:-1]
        if re.search(rb'[\xa6-\xdf]{2}', s) and not re.fullmatch(rb'[\xaa-\xcd]{6}[\xda-\xdc]', s) and (r := xref.refs(x, base, base + o, base + o + 1)):
            yield o, (m.end() + 3 & ~3) - o, s.decode('cp932'), r

def patch(n, x, T, used, spare):
    """New bytes of overlay n; spare(bytes) places a string that does not fit in the resident area."""
    b = BASE(n); L = list(strings(x, b)); y = bytearray(x)
    if not L: return None
    miss = [s for _, _, s, _ in L if s not in T]; assert not miss, (n, miss)
    new = {}
    for o, z, s, r in L: used.add(s); y[o:o + z] = bytes(z); new.setdefault(T[s], []).append((o, r))
    free = []                                                          # neighbouring slots joined
    for o, z, *_ in sorted(L):
        if free and free[-1][0] + free[-1][1] == o: free[-1][1] += z
        else: free.append([o, z])
    for e in sorted(new, key=lambda e: (all(r[1] == 'data' for _, R in new[e] for r in R), -len(e))):   # code references first: they stay near
        k = len(e) + 4 & ~3; his = {v + 0x8000 >> 16 for _, refs in new[e] for _, kind, v, _ in refs if kind == 'addiu'}
        f = min((f for f in free if f[1] >= k and his <= {b + f[0] + 0x8000 >> 16}), key=lambda f: f[1], default=None)
        if f: o = f[0]; f[0] += k; f[1] -= k; y[o:o + len(e)] = e.encode()
        else: o = spare(e.encode() + b'\0') - b
        for _, refs in new[e]:
            for pc, kind, v, hi in refs:
                p = pc - b
                if kind == 'data': y[p:p + 4] = struct.pack('<I', b + o)
                else:
                    
                    assert kind == 'addiu', (n, e, kind); w = struct.unpack_from('<I', y, p)[0]; h = b + o + 0x8000 >> 16
                    if h != v + 0x8000 >> 16:
                        assert w >> 21 & 31 == w >> 16 & 31 and 0 < pc - hi <= 32, (n, e); y[hi - b:hi - b + 2] = struct.pack('<H', h)
                    y[p:p + 2] = struct.pack('<H', b + o & 0xFFFF)
    return y
