"""Yume o Miru Shima EX: the Game Boy Color only version, with the lettering and the hardware fixes made for the
English Oracle games in this repo (tools/zelda on their branch).  `build.py --ex` uses this file.

Different from DX: letters of the dialogue box (font_ex.py), bold sign letters (below), "EX" on the title,
header (colour only, no Super Game Boy), notice on machines without colour, safer screen-off routine."""
from contextlib import contextmanager
import font, font_ex, signs, album, textenc
# bold sign letters of the Oracle version: first row, then rows; capitals 10 rows high, tails to row 12
_G = r'''
A 0 .###.|##.##|##.##|##.##|##.##|#####|##.##|##.##|##.##|##.##
B 0 ####.|##.##|##.##|##.##|####.|##.##|##.##|##.##|##.##|####.
C 0 .###.|##.##|##.##|##...|##...|##...|##...|##.##|##.##|.###.
D 0 ####.|##.##|##.##|##.##|##.##|##.##|##.##|##.##|##.##|####.
E 0 #####|##...|##...|##...|####.|##...|##...|##...|##...|#####
F 0 #####|##...|##...|##...|####.|##...|##...|##...|##...|##...
G 0 .###.|##.##|##.##|##...|##...|##.##|##.##|##.##|##.##|.###.
H 0 ##.##|##.##|##.##|##.##|#####|##.##|##.##|##.##|##.##|##.##
L 0 ##...|##...|##...|##...|##...|##...|##...|##...|##...|#####
K 0 ##..##|##..##|##.##.|##.##.|####..|####..|##.##.|##.##.|##..##|##..##
M 0 ##...##|###.###|#######|#######|##.#.##|##.#.##|##...##|##...##|##...##|##...##
N 0 ##..##|##..##|###.##|###.##|######|######|##.###|##.###|##..##|##..##
O 0 .###.|##.##|##.##|##.##|##.##|##.##|##.##|##.##|##.##|.###.
Q 0 .###.|##.##|##.##|##.##|##.##|##.##|##.##|##.##|####.|.####
S 0 .###.|##.##|##.##|##...|.##..|..##.|...##|##.##|##.##|.###.
T 0 ######|..##..|..##..|..##..|..##..|..##..|..##..|..##..|..##..|..##..
U 0 ##.##|##.##|##.##|##.##|##.##|##.##|##.##|##.##|##.##|.###.
W 0 ##...##|##...##|##...##|##...##|##.#.##|##.#.##|#######|#######|###.###|##...##
a 3 .###.|...##|...##|.####|##.##|##.##|.####
b 0 ##...|##...|##...|####.|##.##|##.##|##.##|##.##|##.##|####.
c 3 .###.|##.##|##...|##...|##...|##.##|.###.
d 0 ...##|...##|...##|.####|##.##|##.##|##.##|##.##|##.##|.####
e 3 .###.|##.##|##.##|#####|##...|##.##|.###.
g 3 .####|##.##|##.##|##.##|##.##|.####|...##|##.##|.###.
h 0 ##...|##...|##...|####.|##.##|##.##|##.##|##.##|##.##|##.##
i 0 ##|##|..|##|##|##|##|##|##|##
k 0 ##...|##...|##...|##.##|##.##|####.|###..|####.|##.##|##.##
l 0 ##|##|##|##|##|##|##|##|##|##
m 3 #######|##.#.##|##.#.##|##.#.##|##.#.##|##.#.##|##.#.##
n 3 ####.|##.##|##.##|##.##|##.##|##.##|##.##
o 3 .###.|##.##|##.##|##.##|##.##|##.##|.###.
p 3 ####.|##.##|##.##|##.##|##.##|##.##|####.|##...|##...
r 3 ##.#|####|##..|##..|##..|##..|##..
s 3 .####|##...|##...|.###.|...##|...##|####.
t 1 .##.|.##.|####|.##.|.##.|.##.|.##.|.##.|..##
u 3 ##.##|##.##|##.##|##.##|##.##|##.##|.####
v 3 ##.##|##.##|##.##|##.##|##.##|.###.|..#..
w 3 ##...##|##.#.##|##.#.##|##.#.##|##.#.##|#######|.##.##.
y 3 ##.##|##.##|##.##|##.##|##.##|.####|...##|##.##|.###.
! 0 ##|##|##|##|##|##|##|..|##|##
? 0 .###.|##.##|##.##|...##|..##.|.##..|.##..|.....|.##..|.##..
' 0 ##|##|.#|#.
, 8 ##|##|.#|#.
'''
BOLD = {}
for l in _G.strip().split('\n'):
    c, t, r = l.split(' ', 2); r = r.split('|'); w = len(r[0]); t = int(t)
    BOLD[c] = ' '.join((['.' * w] * t + r + ['.' * w] * 12)[:12]); assert t + len(r) <= 12, c
for c in 'rt': del BOLD[c]                      # the album's button has no room for the wider ones
@contextmanager
def style():
    """the Oracle letters for everything built inside"""
    old = dict(signs.B); f = textenc.FONT; signs.B.update(BOLD); textenc.FONT = font_ex
    try: yield
    finally: signs.B.clear(); signs.B.update(old); textenc.FONT = f
# ---- the letters after the title: sprites of 8x16 at 38:5800. Two layers: D and X in gold with a dark edge
# ($40-$4E) and the white line in the middle ($50-$5A). The D becomes an E made the same way.
AT = 0x5800
LOWER = {0x40: (0, 0), 0x42: (0, 16), 0x44: (8, 0), 0x46: (8, 16)}
UPPER = {0x50: (5, 0), 0x52: (5, 16), 0x54: (13, 0), 0x56: (13, 16)}
def _e():
    white = {(x, y) for y in (3, 19) for x in range(4, 13)} | {(6, y) for y in range(3, 20)} | {(x, 11) for x in range(6, 11)}
    return white | {(12, y) for y in (4, 5, 17, 18)} | {(10, y) for y in (10, 12)}
def title(jp):
    """new data of the sixteen tiles pairs, as [(address, bytes)]"""
    o = 0x38 * 0x4000 + AT - 0x4000; tiles = {}
    def get(t):
        d = jp[o + (t - 0x40) * 16:][:32]; return [[d[2 * y] >> (7 - x) & 1 | (d[2 * y + 1] >> (7 - x) & 1) << 1 for x in range(8)] for y in range(16)]
    white = _e(); near = lambda x, y, n: any(max(abs(x - a), abs(y - b)) <= n for a, b in white)
    for t, (X, Y) in LOWER.items():
        g = get(t); tiles[t] = g
        for y in range(16):
            for x in range(8):
                a, b = X + x, Y + y
                g[y][x] = 0 if (a, b) in ((4, 3), (4, 19)) else next((c for n, c in ((1, 1), (2, 2), (3, 3)) if near(a, b, n)), 0) if a >= 1 else g[y][x] and 3 * near(a, b, 4)
    shade = {y: get(0x50 if y < 16 else 0x52)[y % 16][1] for y in range(3, 20)}      # the glint runs down the D's stem
    for t, (X, Y) in UPPER.items():
        g = get(t); tiles[t] = g
        for y in range(16):
            for x in range(8):
                a, b = X + x, Y + y
                if a < 16: g[y][x] = (shade[b] or 1) if (a, b) in white and a > 4 else 0
    for t, (X, Y) in {**LOWER, 0x48: (16, 0)}.items():     # no holes in the gold letters' plate: the band's end would show
        g = tiles.setdefault(t, get(t))
        for y in range(16):
            for x in range(8):
                if not g[y][x] and 1 <= X + x < 20 and 4 <= Y + y <= 18: g[y][x] = 3
    out = []
    for t, g in tiles.items():
        out.append((AT + (t - 0x40) * 16, bytes(v for r in g for v in (sum((p & 1) << (7 - i) for i, p in enumerate(r)), sum((p >> 1) << (7 - i) for i, p in enumerate(r))))))
    return out
# ---- notice on machines without colour
NOTICE = [(26, 'The Legend of Zelda', True), (40, 'Dreaming Island EX', True), (76, 'This Game Pak is designed', False), (90, 'only for use on the', False), (104, 'Game Boy Color.', False)]
def notice():
    """(tiles, 1 bit per pixel; map of 20 x 18)"""
    px = [[0] * 160 for _ in range(144)]
    for y0, s, bold in NOTICE:
        n = sum(font_ex.width(c) + bold for c in s) - 1; x = (160 - n) // 2; assert x > 4, s
        for c in s:
            if c != ' ':
                for y, r in enumerate(font_ex.GLYPH[c]):
                    for k, v in enumerate(r):
                        if v == '#':
                            for i in range(1 + bold): px[y0 + y][x + k + i] = 1
            x += font_ex.width(c) + bold
    for y in (60, 61):
        for x in range(24, 136): px[y][x] = 1
    ids = {bytes(8): 0}; m = bytearray()
    for r in range(18):
        for c in range(20): m.append(ids.setdefault(bytes(sum(px[r * 8 + y][c * 8 + x] << (7 - x) for x in range(8)) for y in range(8)), len(ids)))
    assert len(ids) <= 256; return b''.join(ids), bytes(m)
def patches(jp, put, L):
    lo8 = lambda n: bytes([L[n] & 255, L[n] >> 8])
    put(0, 0x0102, lo8('Entry'), b'\x50\x01')
    put(0, 0x28CB, b'\xC3' + lo8('ScreenOff') + b'\0' * 22, bytes.fromhex('f0ffe0d2cb87e0fff044fe9120faf040e67fe040f0d2e0ffc9'))
    for a, d in title(jp): put(0x38, a, d)
def header(rom):
    rom[0x134:0x13F] = b'ZELDA EX'.ljust(11, b'\0'); rom[0x143] = 0xC0; rom[0x146] = 0      # colour only, no Super Game Boy functions
