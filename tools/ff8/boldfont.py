"""Lower case for the small bold menu font (root 131).

Root 131 holds a second, bold 8x8 font (cells at u=120.., v=152.., two 2-bit layers: katakana in
bits 0-1, hiragana in bits 2-3).  The menu draws some labels with it (the NOTICE bar, "Current
EXP" / "To next LEVEL", the Slow/Fast ends of the config sliders, ...): character code c is drawn
as sprite 224 + c of the exe's sprite table (0x800528A8; parts are u|v<<8|attr<<16, w|dx<<8|h<<16|dy<<24).
It has digits, capitals, punctuation and kana, but no lower case: the English encoding puts a-z on
the voiced-kana codes 0x20-0x39 (font_en), which this font draws as a base kana plus a voicing mark,
so "Current" came out as "Cザけけブきご".

Here the kana cells (no longer used by any text) get bold lower-case letters drawn in the style of
the font's capitals (2-pixel stems, 1-pixel shadow right and below), and sprites 256.. (codes
0x20-0x41: a-z and ' ' ; # $ _ [ ]) are repointed to them as single 8-wide parts, 10 rows tall
so that g j p q y can descend.  The corner brackets that stand on the quote codes (F2/F3) are
redrawn as curly quotes."""
import os, struct, sys
sys.path.insert(0, os.path.dirname(__file__))
import font_en, tim

EXE_BASE = 0x8000F800
SPRITES = 0x800528A8
ATTR = (0xC000, 0xC040)          # part attribute (CLUT) of layer 0 / layer 1 glyphs

# '#' stroke (3), '+' anti-alias (2); the shadow (1) is added right and below.  Rows 0-6 hold the
# capitals' height, x-height is rows 2-6, descenders use rows 7-8.
G = {
 'a': ['', '', ' +###+', '     ##', ' +#####', '##   ##', ' +#####'],
 'b': ['##', '##', '#####+', '##   #+', '##   ##', '##   #+', '#####+'],
 'c': ['', '', ' +###+', '+#+ +#+', '##', '+#+ +#+', ' +###+'],
 'd': ['     ##', '     ##', ' +#####', '+#   ##', '##   ##', '+#   ##', ' +#####'],
 'e': ['', '', ' +###+', '+#   #+', '#######', '+#+', ' +####'],
 'f': ['  +###', '  ##', '######', '  ##', '  ##', '  ##', '  ##'],
 'g': ['', '', ' +#####', '+#   ##', '##   ##', '+#   ##', ' +#####', '     #+', '+####+'],
 'h': ['##', '##', '#####+', '##   #+', '##   ##', '##   ##', '##   ##'],
 'i': ['  ##', '', ' ###', '  ##', '  ##', '  ##', ' ####'],
 'j': ['    ##', '', '   ###', '    ##', '    ##', '    ##', '    ##', '+#  ##', ' +##+'],
 'k': ['##', '##', '##  +#+', '## +#+', '####', '## +#+', '##  +#+'],
 'l': [' ###', '  ##', '  ##', '  ##', '  ##', '  ##', ' ####'],
 'm': ['', '', '###+##+', '##+##+#', '## # ##', '## # ##', '## # ##'],
 'n': ['', '', '#####+', '##   #+', '##   ##', '##   ##', '##   ##'],
 'o': ['', '', ' +###+', '+#   #+', '##   ##', '+#   #+', ' +###+'],
 'p': ['', '', '#####+', '##   #+', '##   ##', '##   #+', '#####+', '##', '##'],
 'q': ['', '', ' +#####', '+#   ##', '##   ##', '+#   ##', ' +#####', '     ##', '     ##'],
 'r': ['', '', '##+###+', '###+', '##', '##', '##'],
 's': ['', '', ' +####+', '+#+', ' +###+', '    +#+', '+####+'],
 't': ['  ##', '  ##', '######', '  ##', '  ##', '  ##', '   +###'],
 'u': ['', '', '##   ##', '##   ##', '##   ##', '+#   ##', ' +#####'],
 'v': ['', '', '##   ##', '##   ##', '+#+ +#+', ' +#+#+', '  +#+'],
 'w': ['', '', '## # ##', '## # ##', '##+#+##', '###+###', '+#+ +#+'],
 'x': ['', '', '##   ##', '+#+ +#+', ' +###+', '+#+ +#+', '##   ##'],
 'y': ['', '', '##   ##', '##   ##', '##   ##', '+#   ##', ' +#####', '     #+', '+####+'],
 'z': ['', '', '#######', '    +#+', '  +#+', '+#+', '#######'],
 '’': ['  ##', '  ##', ' +#+'],
 '‘': [' +#+', ' ##', ' ##'],
 ';': ['', '', '  ##', '  ##', '', '  ##', '  ##', ' +#+'],
 '#': ['', ' ## ##', '#######', ' ## ##', '#######', ' ## ##'],
 '$': ['  ##', ' +####', '+#+##', ' +###+', '  ##+#+', '####+', '  ##'],
 '_': ['', '', '', '', '', '', '', '#######'],
 '[': [' ####', ' ##', ' ##', ' ##', ' ##', ' ##', ' ####'],
 ']': [' ####', '   ##', '   ##', '   ##', '   ##', '   ##', ' ####'],
 '“': [' +#+ +#+', ' ##  ##', ' ##  ##'],
 '”': [' ##  ##', ' ##  ##', '+#+ +#+'],
}
H = 10

def bitmap(rows, h=H):
    g = [[0] * 8 for _ in range(h)]
    for y, r in enumerate(rows):
        for x, c in enumerate(r):
            if c != ' ': g[y][x] = 3 if c == '#' else 2
    for y in range(h):
        for x in range(8):
            if g[y][x] >= 2:
                for dx, dy in ((1, 0), (0, 1), (1, 1)):
                    X, Y = x + dx, y + dy
                    if X < 8 and Y < h and g[Y][X] == 0: g[Y][X] = 1
    return g

def slots():
    """Free 8x10 places in the kana cells: (u, v, layer), rows 160-179 of columns u=128..240."""
    for layer in (0, 1):
        for v in (160, 170):
            for u in range(128, 248, 8):
                yield u, v, layer

def put(img, u, v, layer, g):
    t, d = img
    W = t['w'] * 2
    for y, row in enumerate(g):
        for x, val in enumerate(row):
            o = t['pixoff'] + (v + y) * W + (u + x) // 2
            sh = (4 if (u + x) & 1 else 0) + 2 * layer
            d[o] = (d[o] & ~(3 << sh) & 0xFF) | (val << sh)

def part(exe, sprite):
    t = SPRITES - EXE_BASE
    w = struct.unpack_from('<I', exe, t + 4 + 4 * sprite)[0]
    return t, w >> 16, w & 0xFFFF

def apply(b):
    r131 = bytearray(b.new.get(('r', 131), b.D.root_file(131)))
    img = (tim.parse(bytes(r131), 0), r131)
    exe = bytearray(b.exe)
    free = slots()
    for ch in 'abcdefghijklmnopqrstuvwxyz’‘;#$_[]':
        u, v, layer = next(free)
        put(img, u, v, layer, bitmap(G[ch]))
        sprite = 224 + font_en.CODE[ch]
        t, cnt, off = part(exe, sprite)
        assert cnt in (1, 2), (ch, cnt)
        struct.pack_into('<I', exe, t + 4 + 4 * sprite, (1 << 16) | off)
        struct.pack_into('<II', exe, t + off, u | v << 8 | ATTR[layer] << 16, 8 | H << 16)
    # the quote codes (F2/F3, 「」 in the Japanese font): curly quotes in the same cell, rows 0-7
    for ch in '“”':
        sprite = 224 + font_en.CODE[ch]
        t, cnt, off = part(exe, sprite)
        w0 = struct.unpack_from('<I', exe, t + off)[0]
        u, v, layer = w0 & 0xFF, w0 >> 8 & 0xFF, ATTR.index(w0 >> 16)
        assert (u, v) == (248, 176), (ch, u, v)
        put(img, u, v, layer, bitmap(G[ch], 8))
    b.new[('r', 131)] = bytes(r131)
    b.exe = bytes(exe)

def preview(path, b_r131, exe):
    """Render every code 0x20-0xFF through the sprite table (for checking)."""
    import numpy as np
    from PIL import Image
    t = tim.parse(b_r131, 0); W = t['w'] * 4
    a = np.frombuffer(b_r131[t['pixoff']:t['pixoff'] + W * t['h'] // 2], np.uint8)
    img = np.zeros((t['h'], W), np.uint8); img[:, 0::2] = a.reshape(t['h'], -1) & 15
    img[:, 1::2] = a.reshape(t['h'], -1) >> 4
    out = np.zeros((14 * 14, 16 * 10), np.uint8)
    for k, code in enumerate(range(0x20, 0x100)):
        tt, cnt, off = part(exe, 224 + code)
        oy, ox = 2 + (k // 16) * 14, 1 + (k % 16) * 10
        for p in range(cnt):
            w0, w1 = struct.unpack_from('<II', exe, tt + off + 8 * p)
            u, v, layer = w0 & 0xFF, w0 >> 8 & 0xFF, 0 if (w0 >> 16) == 0xC000 else 1
            w, dx, h, dy = w1 & 0xFF, w1 >> 8 & 0xFF, w1 >> 16 & 0xFF, struct.unpack('b', bytes([w1 >> 24]))[0]
            g = (img[v:v + h, u:u + w] >> (2 * layer)) & 3
            y0 = max(0, oy + dy // 4)
            sub = out[y0:y0 + h, ox + dx:ox + dx + w]
            sub[:] = np.maximum(sub, (g * 85)[:sub.shape[0], :sub.shape[1]])
    Image.fromarray(out).resize((out.shape[1] * 4, out.shape[0] * 4), 0).save(path)

# ---------------------------------------------------------------- label positions
# (where, file offset or RAM address, old addiu immediate, new immediate, why)
LAYOUT = [
    # config sliders (root 5, loaded at 0x801E6000): left end label at bar - 24 (3 cells of the
    # bold font): "Slow" and "  0%" are 4 cells, so start 8 earlier (ends at the bar as before)
    (('r', 5), 0x132C, 161, 153),
    # battle results window (exe): "EXP Gained" / "Current EXP" / "To next LEVEL" at x+166, the
    # numbers at x+227: start 16 earlier so the longer labels clear 5-digit numbers
    ('exe', 0x80034444 - EXE_BASE, 166, 150),
    # junction stats (root 15): the StAtk / StDef / ElAtk / ElDef row (sized for 2-glyph labels)
    (('r', 15), 0x7868, 528, 536),
    (('r', 15), 0x7884, 578, 575),
    (('r', 15), 0x78A0, 614, 612),
]

def layout(b):
    exe = bytearray(b.exe)
    for where, off, old, new in LAYOUT:
        d = exe if where == 'exe' else bytearray(b.new.get(where, b.D.root_file(where[1])))
        w = struct.unpack_from('<I', d, off)[0]
        assert w >> 26 == 9 and w & 0xFFFF == old, (where, hex(off), hex(w))
        struct.pack_into('<I', d, off, (w & 0xFFFF0000) | new)
        if where != 'exe': b.new[where] = bytes(d)
    b.exe = bytes(exe)
