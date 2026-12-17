"""English font for FF8 (Japan, PS1), built from assets/ff8/font_en_sheet.png
(the FF8 PlayStation font, ripped by Ultimecia; see CREDITS.md).

The sheet is a 12x12 grid, 21 cells per row, glyphs left-aligned at x=2. Colours: teal background,
bright greys = stroke (value 3), mid greys = anti-alias (2), near-black = shadow (1), matching the
Japanese system font's 2-bit values.

The Latin glyphs replace Japanese single-byte slots so that codes the engine itself may generate
keep their meaning: digits stay at 0x53-0x5C, A-Z stay at 0xCE-0xE7 (the full-width capitals),
punctuation stays on its Japanese counterpart (！？…＋－＝＊／％＆（）・．，：～), the space is 0x5F.
Lower case and the remaining ASCII go into kana slots.  Kanji pages are left as they are.

usage: font_en.py ROOT130_IN OUT.bin [preview.png]"""
import os, struct, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
import tim

HERE = os.path.dirname(os.path.abspath(__file__))
SHEET = os.path.join(HERE, '..', '..', 'assets', 'ff8', 'font_en_sheet.png')

# sheet cell index -> character (cells 89-135: accented letters, 136-172: symbols)
CELLS = {0: ' ', 11: '%', 12: '/', 13: ':', 14: '!', 15: '?', 16: '…', 17: '+', 18: '-', 19: '=',
         20: '*', 21: '&', 24: '(', 25: ')', 26: '·', 27: '.', 28: ',', 29: '~', 30: '”', 31: '“',
         32: '‘', 33: '#', 34: '$', 35: '’', 36: '_', 137: '[', 138: ']', 149: ';', 159: '—'}
for i in range(10): CELLS[1 + i] = str(i)
for i in range(26): CELLS[37 + i] = chr(65 + i); CELLS[63 + i] = chr(97 + i)

# character -> FF8 single-byte code
CODE = {' ': 0x5F, '!': 0xE8, '?': 0xE9, '…': 0xEA, '+': 0xEB, '-': 0xEC, '=': 0xED, '*': 0xEE,
        '/': 0xEF, '%': 0xF0, '&': 0xF1, '“': 0xF2, '”': 0xF3, '(': 0xF4, ')': 0xF5, '·': 0xFA,
        '.': 0xFB, ',': 0xFC, ':': 0xFD, '~': 0xFE, '—': 0xFF}
for i in range(10): CODE[str(i)] = 0x53 + i
for i in range(26): CODE[chr(65 + i)] = 0xCE + i
for i in range(26): CODE[chr(97 + i)] = 0x20 + i          # replaces バ..ぞ
for k, ch in enumerate('’‘;#$_[]'): CODE[ch] = 0x3A + k   # replaces ゼ..ど region
CODE["'"] = CODE['’']
# 、 and 。 slots also get the comma and period glyphs (in case any untranslated text uses them)
ALIAS = {0x5D: ',', 0x5E: '.'}
SPACE_WIDTH = 4

# Cells 137/138 ([ and ]) sit one pixel low on the sheet and pick up pixels of their neighbours
# (clipped at the bottom, stray columns/rows on screen): drawn here instead, in the sheet's style
# (3 stroke, 1 shadow one pixel right and down), the height of the capitals' stems.
HAND = {
    '[': ['......', '..###.', '..#:::', '..#:..', '..#:..', '..#:..', '..#:..', '..#:..',
          '..#:..', '..#:..', '..###.', '...:::'],
    ']': ['......', '..###.', '...:#:', '....#:', '....#:', '....#:', '....#:', '....#:',
          '....#:', '....#:', '..###:', '...:::'],
}

def sheet_glyphs():
    a = np.array(Image.open(SHEET).convert('RGB')).astype(int)
    pad = np.zeros((a.shape[0], 252 - a.shape[1], 3), int) + [0, 60, 51]   # sheet is 251 px wide
    a = np.concatenate([a, pad], 1)
    out = {}
    for cell, ch in CELLS.items():
        r, c = divmod(cell, 21)
        m = a[r * 12:r * 12 + 12, c * 12:c * 12 + 12]
        g = np.zeros((12, 12), np.uint8)
        bg = (m[:, :, 0] == 0) & (m[:, :, 1] == 60) & (m[:, :, 2] == 51)
        lum = m.sum(2) // 3
        g[~bg & (lum < 100)] = 1
        g[~bg & (lum >= 100) & (lum < 230)] = 2
        g[~bg & (lum >= 230)] = 3
        # row 0 is above every glyph's ink (capitals start at row 1), so anything there is the
        # bottom shadow of the sheet cell above leaking in (stray dots over H, I, J and the dash)
        g[0][g[0] == 1] = 0
        cols = np.nonzero(g.any(0))[0]
        width = int(cols.max()) if len(cols) else SPACE_WIDTH
        out[ch] = (g, max(1, min(15, width)))
    for ch, rows in HAND.items():
        g = np.zeros((12, 12), np.uint8)
        for y, row in enumerate(rows):
            for x, c in enumerate(row): g[y, x] = '.:+#'.index(c)
        out[ch] = (g, max(len(r.rstrip('.')) for r in rows) - 1)
    return out

def build(root130):
    """Return a new root-130 file: width nibbles + 2-layer 4bpp TIM, Latin glyphs placed per CODE."""
    d = bytearray(root130)
    woff, toff = struct.unpack_from('<II', d, 0)
    t = tim.parse(bytes(d), toff)
    W = t['w'] * 2                                   # bytes per row
    pixoff = t['pixoff']
    G = sheet_glyphs()
    def put(code, ch):
        g_img, width = G[ch]; gi = code - 0x20
        layer, cell = gi & 1, gi >> 1
        r, c = divmod(cell, 21)
        for y in range(12):
            for x in range(12):
                X = c * 12 + x; o = pixoff + (r * 12 + y) * W + X // 2
                sh = (X & 1) * 4 + layer * 2
                d[o] = (d[o] & ~(3 << sh) & 0xFF) | (int(g_img[y, x]) << sh)
        wo = woff + gi // 2
        d[wo] = (d[wo] & 0xF0) | width if gi % 2 == 0 else (d[wo] & 0x0F) | (width << 4)
    for ch, code in CODE.items():
        if ch == "'": continue
        put(code, ch)
    for code, ch in ALIAS.items(): put(code, ch)
    return bytes(d)

def encode(text):
    """English text (ASCII + “ ” ‘ ’ … —) -> FF8 bytes. Straight quotes become curly by position
    (a ' after a space or opening bracket/quote is ‘, otherwise ’).
    Tokens: \\n -> 02, {XX} / {XX:YY} -> control bytes."""
    import re
    out = bytearray(); i = 0; prev = ' '
    while i < len(text):
        m = re.match(r'\{([0-9A-F]{2})((?::[0-9A-F]{2}){0,2})\}', text[i:])
        if m:
            out.append(int(m.group(1), 16))
            out += bytes(int(x, 16) for x in m.group(2).split(':')[1:])
            i += m.end(); prev = ' '; continue
        ch = text[i]
        if ch == '\n': out.append(0x02); prev = ' '
        else:
            if ch == '"': ch = '“' if prev in ' \n([“‘-—' else '”'
            elif ch == "'" and prev in ' \n([“‘-—': ch = '‘'
            out.append(CODE[ch]); prev = ch
        i += 1
    return bytes(out)

if __name__ == '__main__':
    src = open(sys.argv[1], 'rb').read()
    new = build(src)
    open(sys.argv[2], 'wb').write(new)
    if len(sys.argv) > 3:
        t = tim.parse(new, struct.unpack_from('<I', new, 4)[0])
        a = np.frombuffer(t['pix'], np.uint8).reshape(t['h'], t['w'] * 2)
        pix = np.stack([a & 15, a >> 4], 2).reshape(t['h'], t['w'] * 4)
        woff = struct.unpack_from('<I', new, 0)[0]
        def glyph(gi):
            r, c = divmod(gi >> 1, 21)
            return (pix[r * 12:r * 12 + 12, c * 12:c * 12 + 12] >> (2 * (gi & 1))) & 3
        def width(gi):
            b = new[woff + gi // 2]; return b & 15 if gi % 2 == 0 else b >> 4
        lines = ['Dr. Kadowaki', '"Looks like you\'re all right...', ' Hmm? Your forehead hurts?"',
                 'THE QUICK BROWN FOX: 0123456789 (100%)!?', 'the quick brown fox jumps over the lazy dog;']
        pal = {0: (24, 32, 72), 1: (10, 10, 10), 2: (150, 150, 150), 3: (235, 235, 235)}
        im = Image.new('RGB', (330, 16 * len(lines) + 8), pal[0]); px = im.load()
        for ln, s in enumerate(lines):
            x = 6
            for b in encode(s):
                gi = b - 0x20; g = glyph(gi)
                for yy in range(12):
                    for xx in range(12):
                        if g[yy, xx]: px[x + xx, 4 + ln * 16 + yy] = pal[int(g[yy, xx])]
                x += width(gi)
        im.resize((im.width * 3, im.height * 3), 0).save(sys.argv[3])
