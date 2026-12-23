"""The two lettered headings of the file screens (5x3 tiles at 2F/0F:4000): white letters, black edge, on bricks."""
from logo import load, pack
B = {   # rows from the top of the capitals; baseline after row 9, two rows of descender
 'W': '##...## ##...## ##...## ##...## ##.#.## ##.#.## ####### ####### ###.### ##...## ....... .......',
 'C': '.####. ###### ##..## ##.... ##.... ##.... ##.... ##..## ###### .####. ...... ......',
 'h': '##... ##... ##... ####. ##### ##.## ##.## ##.## ##.## ##.## ..... .....',
 'o': '..... ..... ..... .###. ##### ##.## ##.## ##.## ##### .###. ..... .....',
 "'": '## ## .# #. .. .. .. .. .. .. .. ..',
 'l': '## ## ## ## ## ## ## ## ## ## .. ..',
 'p': '..... ..... ..... ####. ##### ##.## ##.## ##.## ##### ####. ##... ##...',
 'a': '..... ..... ..... .###. ##### ...## .#### ##.## ##### .#### ..... .....',
 'y': '..... ..... ..... ##.## ##.## ##.## ##.## ##### .#### ...## ##### .###.',
 '?': '.###. ##### ##.## ...## ..### ..##. ..##. ..... ..##. ..##. ..... .....',
 's': '.... .... .... .### #### ##.. .##. ..## #### ###. .... ....',
 'e': '..... ..... ..... .###. ##### ##.## ##### ##... ##### .#### ..... .....',
 'n': '..... ..... ..... ####. ##### ##.## ##.## ##.## ##.## ##.## ..... .....',
 'm': '........ ........ ........ #######. ######## ##.##.## ##.##.## ##.##.## ##.##.## ##.##.## ........ ........'}
def wid(s): return sum(3 if c == ' ' else len(B[c].split()[0]) + 1 for c in s) - 1
def draw(jp, bank, lines):
    o = bank * 0x4000; a, b = load(jp, o + 0xF0, 1, 1), load(jp, o + 0x1F0, 1, 1)
    g = [[(b if (y // 8 + x // 8) % 2 == 0 else a)[y % 8][x % 8] for x in range(40)] for y in range(24)]
    dots = []
    for l, y0 in zip(lines, (1, 11)):
        x = (40 - wid(l)) // 2
        for c in l:
            if c == ' ': x += 3; continue
            r = B[c].split(); dots += [(x + k, y0 + n) for n, row in enumerate(r) for k, v in enumerate(row) if v == '#']; x += len(r[0]) + 1
    for x, y in dots:
        for i in range(-2, 3):
            for j in range(-2, 3):
                if abs(i) + abs(j) < 4 and 0 <= x + i < 40 and 0 <= y + j < 24: g[y + j][x + i] = 3
    for x, y in dots: g[y][x] = 0
    return pack(g)
WHO, NAME = ("Who'll", 'play?'), ('Choose', 'a name')
def patches(jp, bank):
    """[(address, tiles)]: heading 1 in $80-84 $90-94 $8A-8E, heading 2 in $85-89 $95-99 $9A-9E"""
    out = []
    for lines, rows in ((WHO, (0x80, 0x90, 0x8A)), (NAME, (0x85, 0x95, 0x9A))):
        t = draw(jp, bank, lines)
        out += [(0x4000 + (r - 0x80) * 16, t[k * 80:k * 80 + 80]) for k, r in enumerate(rows)]
    return out
if __name__ == '__main__':
    import sys
    jp = open(sys.argv[1], 'rb').read()
    for l in (WHO, NAME):
        for r in load(draw(jp, 0x2F, l), 0, 5, 3): print(''.join(' .:#'[v] for v in r))
        print()
