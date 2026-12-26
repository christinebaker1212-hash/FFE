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
def apply(R, JP, at, end, lzcomp, err):
    for src, f in ((0x5d04d0, main_menu),):
        d = bytearray(lz77(JP, src)[0]); n = len(d); f(d); assert len(d) == n
        z = lzcomp(bytes(d)); assert lz77(z, 0)[0] == d and at + len(z) <= end; p = struct.pack('<I', 0x08000000 + src); i = JP.find(p); k = 0
        while i >= 0:
            if i % 4 == 0: struct.pack_into('<I', R, i, 0x08000000 + at); k += 1
            i = JP.find(p, i + 1)
        assert k, hex(src); R[at:at + len(z)] = z; at += len(z) + 3 & ~3
    return at
