"""Redraws the lettering that is made of sprites (called by build.py after graphics.py): title logo, main menu, menu buttons.
Letter shapes come from script/rta/gfx/logo.txt; colours, rims and shading are those of the original pictures."""
import os, struct
from extract_games import lz77
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../script/rta/gfx/')
def shapes():
    out = {}; k = None
    for l in open(ROOT + 'logo.txt'):
        l = l.rstrip('\n')
        if l[:1] == '@': k = l[1:]; out[k] = []
        elif k: out[k].append(l)
    return {k: {(x, y) for y, r in enumerate(v) for x, c in enumerate(r) if c == '#'} for k, v in out.items()}
def ring(A, n=1, corner=True): return {(x + i, y + j) for x, y in A for i in range(-n, n + 1) for j in range(-n, n + 1) if corner or abs(i) + abs(j) <= n}
class Obj:
    """a picture made of sprite pieces (x, y, w, h, first tile), all in 8-pixel units"""
    def __init__(s, d, parts):
        s.d, s.parts = d, parts; s.W = max(p[0] + p[2] for p in parts) * 8; s.H = max(p[1] + p[3] for p in parts) * 8; s.g = {}
        for X, Y, w, h, t in parts:
            for j in range(h * 8):
                for i in range(w * 8): s.g[X * 8 + i, Y * 8 + j] = d[(t + j // 8 * w + i // 8) * 32 + j % 8 * 4 + i % 8 // 2] >> 4 * (i & 1) & 15
    def put(s, x, y, v):
        assert (x, y) in s.g, ('letters run off the picture', x, y, v)
        s.g[x, y] = v
    def store(s):
        for X, Y, w, h, t in s.parts:
            for j in range(h * 8):
                for i in range(0, w * 8, 2): s.d[(t + j // 8 * w + i // 8) * 32 + j % 8 * 4 + i % 8 // 2] = s.g[X * 8 + i, Y * 8 + j] | s.g[X * 8 + i + 1, Y * 8 + j] << 4
def move(A, dx, dy): return {(x + dx, y + dy) for x, y in A}
def item(d, t, w, A):
    """big menu line: 24 rows, w tiles wide, cut into 32/16/8 pixel pieces, upper two rows first"""
    P = []; n = t
    for y, h in ((0, 2), (2, 1)):
        x = 0
        for k in (4, 4, 4, 4, 2, 1):
            if x + k <= min(w, 15 if w == 16 else w): P.append((x, y, k, h, n)); x += k; n += k * h
    if w == 16: P.append((15, 0, 1, 2, n))
    o = Obj(d, P)
    for k in o.g: o.g[k] = 0
    A = move(A, 2, 3)
    if w == 16: assert not [1 for x, y in ring(A, 2) if x >= 120 and y >= 16], 'the last column has only two rows'
    for x, y in ring(ring(A), 1, False): o.put(x, y, 15)
    for x, y in ring(A): o.put(x, y, 2)
    for x, y in A: o.put(x, y, (0, 0, 0, 5, 5, 5, 6, 7, 8, 9, 10, 10, 11, 11, 12, 12, 13, 13, 14, 14, 14, 14)[y])
    o.store()
def tab(d, t, A):
    o = Obj(d, [(0, 0, 8, 4, t)])
    for x in range(3, 61):
        for y in range(9, 27): o.put(x, y, 5 if y == 9 and x > 3 and False else 4)
    w = max(x for x, y in A) + 1; A = move(A, (64 - w) // 2, 10); R = ring(A)
    for x, y in R: o.put(x + 1, y + 1, 3)
    for x, y in R: o.put(x, y, 13 if y < 15 else 14 if y < 19 else 15)
    for x, y in A: o.put(x, y, (6, 6, 6, 7, 7, 8, 8, 9, 9, 10, 10, 11, 11, 11, 11)[y - 11])
    o.store()
def logo(d, S):
    o = Obj(d, [(0, 0, 8, 4, 399), (8, 0, 8, 4, 431)]); X = 57
    for (x, y) in o.g:                                 # RPG and the (R) sign stay
        if x >= X + (27 - y) * 0 and not (x >= 116 and y <= 9): o.g[x, y] = 0
    A = move(S['Maker'], X + 3, 6)
    for x, y in ring(A, 2, True):
        if o.g.get((x, y)) == 0: o.put(x, y, 15)
    for x, y in ring(A): o.put(x, y, 2 if y < 18 else 1)
    for x, y in A: o.put(x, y, [8, 14, 10, 10, 10, 10, 10, 10, 10, 10, 10, 6, 6, 6, 6, 5, 5, 5, 5, 5, 5, 5, 5][y - 7])
    o.store()
    o = Obj(d, [(0, 0, 4, 2, 463), (4, 0, 4, 2, 471), (8, 0, 2, 2, 479), (10, 0, 1, 2, 483)])
    for k in o.g: o.g[k] = 0
    A = move(S['Advance'], 3, 1)
    for x, y in ring(ring(A), 1, False):
        if (x, y) in o.g: o.put(x, y, 15)
    for x, y in ring(A): o.put(x, y, 2)
    for x, y in A: o.put(x, y, [9, 14, 13, 11, 11, 11, 10, 10, 10, 7, 7, 7, 5, 5][y - 2])
    o.store()
def main_menu(d):
    S = shapes()
    for n, t, w in (('Make a Game', 96, 15), ('Make Data', 141, 15), ('Options', 186, 11), ('Trade Data', 219, 15), ('Turbo File', 264, 15), ('Jewel Keeper', 309, 16), ('Tutorial', 356, 13)): item(d, t, w, S[n])
    for n, t in (('Main', 0), ('Sample', 32), ('Cable', 64)): tab(d, t, S[n])
    logo(d, S)
def buttons(R, JP):
    """party menu buttons: resource 97, seven pieces of 6 x 2 tiles"""
    import graphics as g
    p = struct.unpack_from('<I', JP, g.TABLE + 8 * 97)[0] - 0x08000000; n = struct.unpack_from('<I', JP, p)[0]; d = bytearray(JP[p + 4:p + 4 + n]); f = g.bold(g.N)
    for k, t in enumerate(('Items', 'Skills', 'Equip', 'Order', 'Status', 'Save', 'Back')):
        o = Obj(d, [(0, 0, 6, 2, k * 12)]); q, w = g.lay(t, f); X = (45 - w) // 2; Y = 2
        for x in range(1, 47):
            for y in range(0, 15):
                if o.g[x, y] in (1, 3): o.put(x, y, 15)
        A = {(x + X, y + Y) for x, y, _ in q}; assert w <= 42, t
        for x, y in A: o.put(x + 1, y + 1, 3)
        for x, y in A: o.put(x, y, 1)
        o.store()
    R[p + 4:p + 4 + n] = d
def title_menu(R, JP):
    """New Game / Continue / Options buttons of a game's title screen: background tiles 0x311-0x33c at ROM 0x4f494c + (n - 0x300) * 32.
    The three share their left column; every button is 8 x 2 tiles."""
    import graphics as g
    A0 = 0x4f494c - 0x300 * 32
    for t, a, b in (('New Game', 0x312, 0x31a), ('Continue', 0x321, 0x328), ('Options', 0x32f, 0x336)):
        def at(x, y): n = (a if y < 8 else b) + x // 8 - 1; return A0 + n * 32 + y % 8 * 4 + x % 8 // 2, 4 * (x & 1)
        im = {(x, y): JP[at(x, y)[0]] >> at(x, y)[1] & 15 for y in range(16) for x in range(8, 64)}
        for y in range(1, 14):                         # empty button, from the unlettered right end of the frame
            for x in range(8, 58 - (y == 1) ): im[x, y] = 12 if y < 12 - x // 32 else 11
        q, w = g.lay(t, g.N); assert w <= 47, (t, w); X = 8 + (50 - w) // 2; L = {(x + X, y + 2) for x, y, _ in q}; O = ring(L)
        for k, v in ((2, 11), (1, 10)):
            for x, y in O:
                if (x + k, y + k) in im and x + k < 58 and y + k < 14: im[x + k, y + k] = v
        for x, y in O: im[x, y] = 1
        for x, y in L: im[x, y] = 4 if y < 7 else 5 if y < 10 else 6
        for (x, y), v in im.items():
            o, k = at(x, y); R[o] = R[o] & (15 << 4 - k) | v << k
def gray():
    out = {}; k = None
    for l in open(ROOT + 'endings.txt'):
        l = l.rstrip('\n')
        if l[:1] == '@': k = l[1:]; out[k] = []
        elif k: out[k].append(l)
    return {k: {(x, y): '.123456789abcdef'.index(c) / 15 for y, r in enumerate(v) for x, c in enumerate(r) if c != '.'} for k, v in out.items()}
def endings(JP):
    """ending pictures 3-5: tables 0xf240c tiles, 0xf2420 palettes, 0xf2434 maps (30 x 20); yields (table slot, new LZ data)"""
    G = gray(); u = lambda o: struct.unpack_from('<I', JP, o)[0] - 0x08000000
    mix = lambda a, b, t: tuple(p + (q - p) * t for p, q in zip(a, b))
    for k, text, x0, y0 in ((2, 'The End', 73, 67), (3, 'All Done', 104, 114), (4, 'End', 82, 62)):
        t = lz77(JP, u(0xf240c + 4 * k))[0]; m = list(struct.unpack('<600H', lz77(JP, u(0xf2434 + 4 * k))[0])); o = u(0xf2420 + 4 * k); n = {2: 2, 3: 6, 4: 1}[k]
        P = [[tuple(v >> 5 * j & 31 for j in range(3)) for v in struct.unpack_from('<16H', JP, o + 32 * q)] for q in range(n)]
        if k == 3: m = [m[y * 30 + x] if y < 13 else m[y % 10 * 30 + x % 5] for y in range(20) for x in range(30)]      # the paper pattern repeats every 5 x 10 tiles
        else: m = [m[0]] * 600
        img = {}; A = {(x + x0, y + y0): v for (x, y), v in G[text].items()}; a = lambda x, y: A.get((x, y), 0)
        for i, e in enumerate(m):
            for y in range(8):
                for x in range(8):
                    X = 7 - x if e & 0x400 else x; Y = 7 - y if e & 0x800 else y; img[i % 30 * 8 + x, i // 30 * 8 + y] = P[e >> 12][t[(e & 1023) * 32 + Y * 4 + X // 2] >> 4 * (X & 1) & 15]
        touched = set()
        for y in range(160):
            for x in range(240):
                c = img[x, y]; v = a(x, y)
                if k == 2:
                    c = mix(c, (26, 25, 22), max(a(x - 1, y - 1), a(x, y - 1)) * .9); s_ = max(a(x + 1, y), a(x, y + 1), a(x - 2, y - 2)); c = mix(c, (23, 21, 13), s_ * .5 * (1 - max(a(x - 1, y - 1), a(x, y - 1))))
                    c = mix(c, mix((13, 9, 5), (5, 5, 3), 1 - min(a(x - 1, y - 1), a(x, y - 1))), v)
                elif k == 3: c = mix(c, (7, 10, 9), min(1, sum(a(x - 3 + i, y - 3 + j) * w for i, j, w in ((0, 0, .4), (1, 0, .15), (-1, 0, .15), (0, 1, .15), (0, -1, .15))))); c = mix(c, (31, 31, 31), v)
                else: c = mix(c, (31, 31, 31), v)
                if c != img[x, y]: img[x, y] = c; touched.add((x // 8, y // 8))
        out = {}; tiles = bytearray(32)
        for i in range(600):
            X, Y = i % 30 * 8, i // 30 * 8; best = None
            q = [img[X + x, Y + y] for y in range(8) for x in range(8)]
            for b in range(n):
                near = {c: min(range(1, 16), key=lambda j: sum((r - s) ** 2 for r, s in zip(P[b][j], c))) for c in set(q)}
                er = sum(sum((r - s) ** 2 for r, s in zip(P[b][near[c]], c)) for c in q)
                if best is None or er < best[0]: best = er, b, bytes(near[q[j]] | near[q[j + 1]] << 4 for j in range(0, 64, 2))
            _, b, d = best
            if d not in out: out[d] = len(tiles) // 32; tiles += d
            m[i] = b << 12 | out[d]
        assert len(tiles) <= 601 * 32
        yield 0xf240c + 4 * k, bytes(tiles); yield 0xf2434 + 4 * k, struct.pack('<600H', *m)
def series(d, JP):
    """boot logo "Tkool Series" in the sheet 0x716d98 (map 0x71a84c)"""
    import graphics as g
    m = struct.unpack('<640H', lz77(JP, 0x71a84c)[0]); f = g.bold(g.N); im = {}
    for y in range(83, 107):
        for x in range(94, 149): im[x, y] = 9
    for t, y0 in (('Maker', 82), ('Series', 93)):
        q, w = g.lay(t, f); X = 88 + (66 - w) // 2; A = {(x + X, y + y0) for x, y, _ in q}
        for x, y in ring(A, 1, False): im[x, y] = 13
        for x, y in A: im[x, y] = 6
    for (x, y), v in im.items():
        e = m[y // 8 * 32 + x // 8]; o = (e & 1023) * 32 + y % 8 * 4 + x % 8 // 2; assert not e & 0xc00
        if (e & 1023) == 0x24a: assert v == 9 or m.count(e) == 1, (x, y); continue
        d[o] = d[o] & (15 << 4 * (1 - x % 2)) | v << 4 * (x % 2)
def apply(R, JP, at, end, lzcomp, err):
    buttons(R, JP); title_menu(R, JP)
    for slot, d in endings(JP):
        z = lzcomp(d); assert lz77(z, 0)[0] == d and at + len(z) <= end; struct.pack_into('<I', R, slot, 0x08000000 + at); R[at:at + len(z)] = z; at += len(z) + 3 & ~3
    for src, f in ((0x5d04d0, main_menu), (0x716d98, lambda d: series(d, JP))):
        d = bytearray(lz77(JP, src)[0]); n = len(d); f(d); assert len(d) == n
        z = lzcomp(bytes(d)); assert lz77(z, 0)[0] == d and at + len(z) <= end; p = struct.pack('<I', 0x08000000 + src); i = JP.find(p); k = 0
        while i >= 0:
            if i % 4 == 0: struct.pack_into('<I', R, i, 0x08000000 + at); k += 1
            i = JP.find(p, i + 1)
        assert k, hex(src); R[at:at + len(z)] = z; at += len(z) + 3 & ~3
    return at
