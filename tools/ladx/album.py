"""Photo album (GBC only): the lettering made of 8x16 sprites (35:5200) and the help lines of the list."""
from signs import B
B.update({
 'P': '####. ##### ##.## ##.## ##### ####. ##... ##... ##... ##... ..... .....',
 'E': '##### ##### ##... ##... ####. ####. ##... ##... ##### ##### ..... .....',
 'B': '####. ##### ##.## ##.## ####. ##### ##.## ##.## ##### ####. ..... .....',
 'D': '####. ##### ##.## ##.## ##.## ##.## ##.## ##.## ##### ####. ..... .....',
 'r': '... ... ... ### ### ##. ##. ##. ##. ##. ... ...',
 'i': '## ## .. ## ## ## ## ## ## ## .. ..',
 't': '... ##. ##. ### ### ##. ##. ##. ### .## ... ...',
 'c': '.... .... .... .### #### ##.. ##.. ##.. #### .### .... ....',
 'k': '##... ##... ##... ##.## ##.## ####. ####. ##.## ##.## ##.## ..... .....',
 'g': '..... ..... ..... .#### ##### ##.## ##.## ##.## ##### .#### ...## ####.',
 '!': '## ## ## ## ## ## .. .. ## ## .. ..'})
def strip(text, cells, x=1, squash=False):
    """letters (colour 3) with a 1 px edge (colour 1) -> list of 32-byte 8x16 cells"""
    w = cells * 8; dots = set()
    for c in text:
        if c == ' ': x += 3; continue
        r = B[c].split()
        for n, row in enumerate(r):
            for k, v in enumerate(row):
                if v == '#': dots.add((x + k, (6 + (n * 3) // 4) if squash else 2 + n))
        x += len(r[0]) + 1
    assert x - 1 <= w - 1 , (text, x, w)
    g = [[0] * w for _ in range(16)]
    for a, b in dots:
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                if 0 <= a + i < w and 0 <= b + j < 16: g[b + j][a + i] = 1
    for a, b in dots: g[b][a] = 3
    out = []
    for c in range(cells):
        d = bytearray()
        for y in range(16):
            v = g[y][c * 8:c * 8 + 8]; d += bytes([sum((p & 1) << (7 - i) for i, p in enumerate(v)), sum((p >> 1) << (7 - i) for i, p in enumerate(v))])
        out.append(bytes(d))
    return out
BLANK = 0x4E
def patches(jp, put, en, textcells):
    J = lambda b, a, n: jp[b * 0x4000 + a - 0x4000:][:n]
    def cells(ids, data):
        for t, d in zip(ids, data, strict=True): put(0x35, 0x5200 + t * 16, d)
    q = en('album.ask'); word, rest = q.split(' ', 1); err = en('album.error').split(' ')[1]
    assert en('album.print') == word and en('album.error').split(' ')[0] == word and en('album.printing') == word + 'ing'
    cells((0x14, 0x16, 0x18), strip(word, 3)); cells((0x1A, 0x24, 0x26, 0x28), strip(err, 4, 4))
    cells((0x08, 0x0A), strip(rest, 2, 3) if len(rest) < 4 else strip(rest, 2))
    cells((0x44, 0x2E, 0x0C, 0x4A), strip(en('album.do'), 4)); cells((0x00, 0x02, 0x04, 0x06), strip(en('album.back'), 4))
    cells((0x1C, 0x1E), strip('ing', 2)); cells((0x46, 0x48), strip('ing', 2, 1, True)); cells((BLANK,), [bytes(32)])
    def olist(a, n, f):
        d = bytearray(J(0x28, a, n * 4))
        for i in range(n): d[i * 4:i * 4 + 4] = bytes(f(*d[i * 4:i * 4 + 4]))
        put(0x28, a, bytes(d))
    label = lambda y, x, t, p: (y, x, BLANK if t == 0x1A else t, p)          # A: Print
    olist(0x4439, 12, label)
    order = [0x14, 0x16, 0x18, 0x08, 0x0A]
    def ask(y, x, t, p):
        i = (x - 0x38) // 8; return (y, 0x44 + 8 * i, order[i], p) if i < 5 else (0, 0, BLANK, p)
    olist(0x452E, 8, ask)
    do = {0x08: 0x44, 0x0A: 0x2E, 0x44: 0x0C, 0x2E: 0x4A}
    olist(0x454E, 12, lambda y, x, t, p: (y, x, do.get(t, t), p))
    a = 0x4DD1                                                               # printing: four frames
    while a < 0x4E71:
        if J(0x28, a, 1) == b'\xFF': a += 1; continue
        olist(a, 1, lambda y, x, t, p: (0, 0, BLANK, p) if t == 0x1A else (y, x + 8, t, p) if t in (0x14, 0x16, 0x18) else (y, x, t, p)); a += 4
    # the list screen, when one comes back from a photo
    for n, i in enumerate(('album.a', 'album.b')): put(0x35, 0x6B00 + n * 0x100, b''.join(textcells(en(i))))
    for r in (1, 3):
        o = 0x79E0 + r * 20; d = J(0x28, o, 20); put(0x28, o, d.replace(b'\xC9', b'\x7E'))
TINY = {   # six rows, for the name written under Christine's photograph
 'C': '.## #.. #.. #.. #.. .##', 'h': '#.. #.. ##. #.# #.# #.#', 'r': '.. .. ## #. #. #.', 'i': '# . # # # #',
 's': '... ... .## #.. ..# ##.', 't': '.#. ### .#. .#. .#. .##', 'n': '... ... ##. #.# #.# #.#', 'e': '... ... .#. ### #.. .##'}
def caption(jp, put, en):
    """four tiles 10:5BE0 5CD0 5CE0 5D80 (GBC copy in bank 30), rows 1-6, colour 2"""
    g = [[3 if y in (0, 7) else 0 for _ in range(32)] for y in range(8)]; x = 1
    for c in en('photo.name'):
        r = TINY[c].split()
        for n, row in enumerate(r):
            for k, v in enumerate(row):
                if v == '#': g[1 + n][x + k] = 2
        x += len(r[0]) + 1
    assert x <= 33
    for n, a in enumerate((0x5BE0, 0x5CD0, 0x5CE0, 0x5D80)):
        d = bytearray()
        for y in range(8):
            v = g[y][n * 8:n * 8 + 8]; d += bytes([sum((p & 1) << (7 - i) for i, p in enumerate(v)), sum((p >> 1) << (7 - i) for i, p in enumerate(v))])
        for b in (0x10, 0x30): put(b, a, bytes(d))
