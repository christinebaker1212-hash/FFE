"""The FF Game Boy title screen, shared by every port (docs/gb-title-screen.md): the Final Fantasy
I-II cartridge's art (tools/gbtitle/art, extract.py) laid out at build time for 160 x 144.

compose(numeral, glyph) -> dict:
  tiles      GB 2bpp tiles (16 bytes each); tile 0 is the background (colour 2)
  logo_map   20 x 18 map of the SquareSoft screen
  title_map  20 x 18 map of the finished title (every part; a game reveals them in stages)
  rows       {'final': (r0, r1), 'fantasy': ..., 'underline': ..., 'copyright': ..., 'menu': ...}:
             the map rows each part uses (r1 exclusive)
  cont_grey  20 bytes: the "Continue" row with the greyed tiles (no file to continue)
  menu_xy    ((x, y) New Game, (x, y) Continue): the words' first pixel, for the hand
  extras_rows the menu rows (rows['menu']) with "Extras" alone: one further down than the last choice
             the menu shows this page instead (docs/gb-title-screen.md "Extras")
  extras_xy  (x, y) of "Extras" (the hand)
  spr_tiles  the "FINAL" word as 8 x 16 sprites: 8 columns x 3 rows, 2 tiles each (index 3 white)
  spr_xy     (x, y) of the word's top left when landed (sprite k: column k % 8, row k // 8)
  fantasy_x  the "FANTASY <numeral>" line's left pixel when landed
  colours    the 4 colours by colour index (RGB): 0 grey, 1 red, 2 blue (background), 3 white

Colour indices follow the engines' menu shading (plain Game Boy BGP %00110110: index 2 black, 3 white,
0 dark grey, 1 light grey), so the same tiles read right on every system.
"""
import os
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
COLOURS = [(84, 84, 84), (152, 34, 32), (8, 16, 144), (236, 238, 236)]
ART2IDX = [2, 3, 0, 1]                      # art index (blue, white, grey, red) -> colour index
GREY_IDX = 0                                # a greyed word: dark grey letters
# layout (pixels): the screen 160 x 144; parts on whole tile rows so they can be shown in stages
Y_FINAL, Y_FANTASY, Y_UNDER, Y_NEW, Y_CONT, Y_COPY = 8, 56, 98, 104, 120, 136
Y_EXTRAS = (Y_NEW + Y_CONT) // 2           # "Extras" alone, centred in the menu block
UNDER_W = 140


def art(name):
    return np.array(Image.open(os.path.join(HERE, 'art', name + '.png')))


def numeral(n):
    """'I', 'II', 'III' from the cartridge's numerals (III: II and one more stroke at its spacing)"""
    if n == 'I': return art('num_i')
    ii = art('num_ii')
    if n == 'II': return ii
    assert n == 'III', n
    i = art('num_i')
    out = np.zeros((40, 18), np.uint8)
    out[:, :12] = ii
    out[:, 12:] = i
    return out


def fantasy_line(n):
    f, num = art('fantasy'), numeral(n)
    out = np.zeros((40, 95 + 9 + num.shape[1]), np.uint8)
    out[:, :95] = f
    out[:, 104:] = num
    return out


def tile_of(px):
    """8 x 8 colour indices -> GB 2bpp"""
    b = bytearray()
    for r in range(8):
        lo = hi = 0
        for x in range(8):
            v = int(px[r][x])
            lo |= (v & 1) << (7 - x)
            hi |= ((v >> 1) & 1) << (7 - x)
        b += bytes([lo, hi])
    return bytes(b)


def text_px(s, glyph, col):
    """a word in the game's menu letters: glyph(ch) -> (8 rows, bit 7 left; advance)"""
    rows, x = [], 0
    cells = np.full((8, 160), -1, np.int16)
    for ch in s:
        g, adv = glyph(ch)
        for r in range(8):
            for bx in range(8):
                if g[r] & (0x80 >> bx): cells[r, x + bx] = col
        x += adv
    return cells, x - 1


def compose(n, glyph):
    scr = np.full((144, 160), 2, np.uint8)             # colour indices
    def put(a, x, y):
        for yy in range(a.shape[0]):
            for xx in range(a.shape[1]):
                v = ART2IDX[a[yy, xx]]
                if v != 2: scr[y + yy, x + xx] = v
    fin = art('final')
    fx = (160 - fin.shape[1]) // 2
    put(fin, fx, Y_FINAL)
    fl = fantasy_line(n)
    fanx = (160 - fl.shape[1]) // 2
    put(fl, fanx, Y_FANTASY)
    ux = (160 - UNDER_W) // 2
    scr[Y_UNDER:Y_UNDER + 2, ux:ux + UNDER_W] = 3
    cp = art('copyright')
    put(cp, (160 - cp.shape[1]) // 2, Y_COPY)
    new_c, nw = text_px('New Game', glyph, 3)
    cont_c, cw = text_px('Continue', glyph, 3)
    mx = (160 - max(nw, cw)) // 2 + 4
    for cells, y in ((new_c, Y_NEW), (cont_c, Y_CONT)):
        m = cells >= 0
        scr[y:y + 8, mx:mx + 160 - mx][m[:, :160 - mx]] = cells[:, :160 - mx][m[:, :160 - mx]]
    grey = scr.copy()
    m = cont_c >= 0
    grey[Y_CONT:Y_CONT + 8, mx:][m[:, :160 - mx]] = GREY_IDX
    xpage = scr.copy()                                 # the Extras page: the menu rows blank, "Extras"
    xpage[Y_NEW:Y_CONT + 8, :] = 2
    ext_c, _ = text_px('Extras', glyph, 3)
    m = ext_c >= 0
    xpage[Y_EXTRAS:Y_EXTRAS + 8, mx:][m[:, :160 - mx]] = 3
    # the SquareSoft screen
    logo = np.full((144, 160), 2, np.uint8)
    sq = art('squaresoft')
    lx, ly = (160 - sq.shape[1]) // 2, 68
    for yy in range(sq.shape[0]):
        for xx in range(sq.shape[1]):
            v = ART2IDX[sq[yy, xx]]
            if v != 2: logo[ly + yy, lx + xx] = v
    tiles, index = [tile_of(np.full((8, 8), 2))], {}
    index[tiles[0]] = 0
    def tmap(img, rows=range(18)):
        out = bytearray(20 * 18)
        for r in rows:
            for c in range(20):
                t = tile_of(img[8 * r:8 * r + 8, 8 * c:8 * c + 8])
                if t not in index:
                    index[t] = len(tiles); tiles.append(t)
                out[20 * r + c] = index[t]
        return out
    title_map = tmap(scr)
    gmap = tmap(grey)
    xmap = tmap(xpage)
    logo_map = tmap(logo)
    assert len(tiles) <= 224, 'title tiles: %d' % len(tiles)
    rows = dict(final=(Y_FINAL // 8, (Y_FINAL + 40 + 7) // 8), fantasy=(Y_FANTASY // 8, (Y_FANTASY + 40 + 7) // 8),
                underline=(Y_UNDER // 8, Y_UNDER // 8 + 1), copyright=(Y_COPY // 8, Y_COPY // 8 + 1),
                menu=(Y_NEW // 8, Y_CONT // 8 + 1))
    assert rows['final'][1] <= rows['fantasy'][0], 'FINAL and FANTASY share a tile row'
    cr = Y_CONT // 8
    # "FINAL" as 8 x 16 sprites: the word padded to 64 x 48; colour 3 letters, 0 see-through
    spr = np.zeros((48, 64), np.uint8)
    spr[:40, :fin.shape[1]] = np.where(fin == 1, 3, 0)
    st = bytearray()
    for k in range(24):
        c, r = k % 8, k // 8
        for half in (0, 1):
            st += tile_of(spr[16 * r + 8 * half:16 * r + 8 * half + 8, 8 * c:8 * c + 8])
    return dict(tiles=b''.join(tiles), logo_map=bytes(logo_map), title_map=bytes(title_map), rows=rows,
                cont_grey=bytes(gmap[20 * cr:20 * cr + 20]), menu_xy=((mx, Y_NEW), (mx, Y_CONT)),
                extras_rows=bytes(xmap[20 * rows['menu'][0]:20 * rows['menu'][1]]), extras_xy=(mx, Y_EXTRAS),
                spr_tiles=bytes(st), spr_xy=(fx, Y_FINAL), fantasy_x=fanx, colours=COLOURS)


def preview(d, path):
    """the finished title and the SquareSoft screen as PNGs (checks)"""
    def render(m):
        img = np.zeros((144, 160, 3), np.uint8)
        for r in range(18):
            for c in range(20):
                t = d['tiles'][16 * m[20 * r + c]:16 * m[20 * r + c] + 16]
                for y in range(8):
                    lo, hi = t[2 * y], t[2 * y + 1]
                    for x in range(8):
                        v = ((lo >> (7 - x)) & 1) | (((hi >> (7 - x)) & 1) << 1)
                        img[8 * r + y, 8 * c + x] = d['colours'][v]
        return Image.fromarray(img)
    a, b = render(d['title_map']), render(d['logo_map'])
    out = Image.new('RGB', (320, 144)); out.paste(b, (0, 0)); out.paste(a, (160, 0))
    out.resize((960, 432), Image.NEAREST).save(path)
