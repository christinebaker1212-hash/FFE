"""Redraw the title logo (16x7 tiles at 2F:4900 for GBC, 0F:4900 for GB) in English.

GAMEBOY, the palms, the beach and the band stay as they are; the letters are drawn here:
"THE LEGEND OF" beside GAMEBOY, "ZELDA" in the colours of the Japanese logo, "Dreaming Island" on the band
(the DX is made of sprites and is not touched)."""
from PIL import Image, ImageDraw
import font
W, H = 128, 56
def load(d, o, w=16, h=7):
    g = [[0] * (w * 8) for _ in range(h * 8)]
    for t in range(w * h):
        for y in range(8):
            a, b = d[o + t * 16 + 2 * y], d[o + t * 16 + 2 * y + 1]
            for x in range(8): g[t // w * 8 + y][t % w * 8 + x] = (a >> (7 - x) & 1) | (b >> (7 - x) & 1) << 1
    return g
def pack(g):
    w, h = len(g[0]) // 8, len(g) // 8; out = bytearray()
    for t in range(w * h):
        for y in range(8):
            a = b = 0
            for x in range(8):
                v = g[t // w * 8 + y][t % w * 8 + x]; a |= (v & 1) << (7 - x); b |= (v >> 1) << (7 - x)
            out += bytes([a, b])
    return bytes(out)
def big():
    """mask of ZELDA, 23 px tall"""
    im = Image.new('1', (W, 23)); d = ImageDraw.Draw(im); P = lambda x, *p: d.polygon([(x + a, b) for a, b in p], 1)
    x = 1                                                     # Z
    P(x, (0, 0), (23, 0), (23, 4), (10, 17), (0, 22), (0, 18), (13, 5), (0, 5)); P(x, (0, 0), (3, 0), (3, 8), (0, 9))
    P(x, (0, 17), (23, 17), (23, 22), (0, 22)); P(x, (20, 14), (23, 13), (23, 22), (20, 22))
    x = 27                                                    # E
    P(x, (0, 0), (20, 0), (20, 4), (0, 4)); P(x, (2, 0), (8, 0), (8, 22), (2, 22)); P(x, (17, 0), (20, 0), (20, 7), (17, 6))
    P(x, (2, 9), (15, 9), (15, 13), (2, 13)); P(x, (13, 7), (15, 7), (15, 15), (13, 15))
    P(x, (0, 18), (20, 18), (20, 22), (0, 22)); P(x, (17, 16), (20, 14), (20, 22), (17, 22))
    x = 50                                                    # L
    P(x, (0, 0), (11, 0), (11, 3), (0, 3)); P(x, (2, 0), (8, 0), (8, 22), (2, 22))
    P(x, (0, 18), (19, 18), (19, 22), (0, 22)); P(x, (16, 14), (19, 12), (19, 22), (16, 22))
    x = 72                                                    # D
    d.polygon([(x + a, b) for a, b in ((0, 0), (14, 0), (19, 2), (22, 6), (23, 11), (22, 16), (19, 20), (14, 22), (0, 22), (0, 19), (2, 19), (2, 3), (0, 3))], 1)
    d.polygon([(x + a, b) for a, b in ((8, 4), (12, 4), (15, 6), (16, 9), (16, 13), (15, 16), (12, 18), (8, 18))], 0)
    x = 97                                                    # A
    d.polygon([(x + a, b) for a, b in ((9, 0), (16, 0), (23, 19), (26, 19), (26, 22), (14, 22), (14, 19), (17, 19), (16, 16), (8, 16), (7, 19), (9, 19), (9, 22), (0, 22), (0, 19), (2, 19))], 1)
    d.polygon([(x + a, b) for a, b in ((12, 5), (14, 12), (9, 12))], 0)
    return im.load()
TALL = {   # 11 rows
 'D': '####. #...# #...# #...# #...# #...# #...# #...# ####.',
 'I': '### .#. .#. .#. .#. .#. .#. .#. ###',
 'l': '# # # # # # # # #', 'i': '# . . # # # # # #',
 'd': '...# ...# ...# .### #..# #..# #..# #..# .###',
 'r': '... ... ... #.# ##. #.. #.. #.. #..',
 'e': '.... .... .... .##. #..# #### #... #... .###',
 'a': '.... .... .... .##. ...# .### #..# #..# .###',
 'm': '..... ..... ..... ####. #.#.# #.#.# #.#.# #.#.# #.#.#',
 'n': '.... .... .... ###. #..# #..# #..# #..# #..#',
 'g': '.... .... .... .### #..# #..# #..# #..# .### ...# .##.',
 's': '... ... ... .## #.. .#. ..# ..# ##.'}
def draw(jp, cgb):
    o = (0x2F if cgb else 0x0F) * 0x4000 + 0x900
    g = load(jp, o); bg, ink = (0, 3) if cgb else (2, 3); halo = 1 if cgb else 0
    # ---- THE LEGEND OF
    x = 49
    for y in range(9):
        for k in range(47, 119): g[y][k] = bg
    dots = []
    for c in 'THE LEGEND OF':
        if c == ' ': x += 4; continue
        for r, row in enumerate(font.GLYPH[c]): dots += [(x + k, r) for k, b in enumerate(row) if b == '#']
        x += font.width(c)
    for a, r in dots:
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                if 0 <= r + j < 9: g[r + j][a + i] = halo
    for a, r in dots: g[r][a] = ink
    # ---- ZELDA
    for y in range(9, 39):
        for k in range(W):
            if y >= 37 and (k < 24 or k > 96): continue
            g[y][k] = bg
    for k in range(W): g[8][k] = bg if not 0 <= k < 45 else g[8][k]
    m = big(); on = {(k, y + 9) for y in range(23) for k in range(W) if m[k, y]}
    black = {(k + i, y + j) for k, y in on for i in (-1, 0, 1) for j in (-1, 0, 1)}
    shade = {(k + n, y + n) for k, y in black for n in range(1, 4)}
    for k, y in black | shade:
        if 0 <= k < W and y < 40: g[y][k] = ink
    for k, y in on:
        if cgb: g[y][k] = 2 if y < 19 else 1 if y < 24 else 2 if y < 28 else 1 if y < 31 else 0
        else:
            edge = any((k + i, y + j) not in on for i, j in ((-1, 0), (1, 0), (0, -1), (0, 1)))
            g[y][k] = 2 if y < 17 or edge else 0 if y < 24 else 1
    # ---- band
    fill, white = (2, 0) if cgb else (1, 2)
    for y in range(39, 54):
        for k in range(24, 98):
            if y == 39: g[y][k] = bg if g[y][k] != ink or True else ink
            elif y == 40: g[y][k] = ink
            else: g[y][k] = fill
    text = 'Dreaming Island'; adv = lambda c: 4 if c == ' ' else len(TALL[c].split()[0]) + 1
    x = 24 + (74 - sum(map(adv, text)) + 1) // 2; dots = []
    for c in text:
        if c != ' ':
            for r, row in enumerate(TALL[c].split()): dots += [(x + k, 42 + r) for k, b in enumerate(row) if b == '#']
        x += adv(c)
    for k, y in dots:
        if y + 1 < 54: g[y + 1][k + 1] = ink
    for k, y in dots: g[y][k] = white
    return pack(g)
if __name__ == '__main__':
    import sys
    jp = open(sys.argv[1], 'rb').read(); im = Image.new('RGB', (W * 7, H * 14 + 7))
    P = {1: [((248,)*3, (232, 48, 40), (184, 0, 40), (0,)*3), ((248,)*3, (248, 192, 32), (248, 112, 32), (0,)*3), ((248,)*3, (96, 200, 80), (136, 16, 16), (0,)*3)], 0: [((168,)*3, (88,)*3, (255,)*3, (0,)*3)] * 3}
    for n, c in enumerate((1, 0)):
        g = load(draw(jp, c), 0); a = Image.new('RGB', (W, H))
        for y in range(H):
            for x in range(W): a.putpixel((x, y), P[c][0 if y < 24 else 1 if y < 40 else 2][g[y][x]])
        im.paste(a.resize((W * 7, H * 7), 0), (0, n * (H * 7 + 7)))
    im.save(sys.argv[2])
