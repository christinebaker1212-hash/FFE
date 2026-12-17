"""English glyphs for the battle party-name font (battle files 165 and 166).

At the start of every battle the exe routine 0x800371CC draws the three party members' names into
the UI sheet (root 131 in VRAM at (896,256); slots at sheet y 96 / 112 / 128, 96 x 12 pixels,
right-aligned) and the status window shows those slots.  It does not use the system font
(root 130): it draws from a private font, section 1 of battle file 166 (LZS, three sections),
which root 26 loads to 0x801A0900 (the font at +0x18374).  Battle file 165 is the same font as
a file of its own.  The font:

    u32 8, u32 120 | 112 bytes of width nibbles (224 glyphs, even glyph = low nibble) | 4bpp TIM

The TIM is 256 x 132: 21 cells of 12 x 12 per row, one glyph per cell (glyph g = code - 0x20,
cell row g // 21, column g % 21), a single layer of colour indices: 13 is the dark outline,
3..12 a white-to-grey ramp (3 brightest), 0 transparent.  A name is drawn by OR-ing each glyph's
12 x 12 cell into a line buffer and advancing by its width nibble.

In the Japanese file these are outlined kana and full-width capitals, so English names (lower
case on the voiced-kana codes 0x20-0x39, see font_en) came out as "Zブがが".  Here every code
that the English encoding uses gets the system font's English glyph, with the battle font's look:
a one-pixel dark outline (13) all round and a top-to-bottom ramp on the stroke (3 -> 7, the
anti-aliasing pixels darker).  Advances are the system font's, which always leave the ink of the
next glyph clear of this one's outline (the shared column ORs outline with outline)."""
import os, struct, sys
import numpy as np
sys.path.insert(0, os.path.dirname(__file__))
import font_en, lzs

# battle file table indices (identical on all four discs): 165 is the font on its own, 166 the
# file root 26 actually loads for the status window (its section 1 is the same font)
BFILES = (165, 166)
OUTLINE = 13
RAMP = [3, 3, 3, 3, 4, 4, 5, 5, 6, 7, 7, 7]          # stroke shade by row (cell rows 0-11)

def parse(x):
    woff, toff = struct.unpack_from('<II', x, 0)
    assert (woff, toff) == (8, 120), (woff, toff)
    cl = struct.unpack_from('<I', x, toff + 8)[0]
    p = toff + 8 + cl
    _, vx, vy, w, h = struct.unpack_from('<IHHHH', x, p)
    assert (w, h) == (64, 132), (w, h)
    return woff, p + 12, w * 2, h

def glyph(ch):
    """12 x 12 battle-font cell and advance for one character."""
    G = font_en.sheet_glyphs()
    g, adv = G[ch]
    ink = np.zeros((12, 12), bool); lvl = np.zeros((12, 12), np.uint8)
    # the system font's ink starts at column 2; move it to column 1 so the outline fits at 0
    ink[:, :11] = g[:, 1:] >= 2; lvl[:, :11] = g[:, 1:]
    out = np.zeros((12, 12), np.uint8)
    p = np.pad(ink, 1)
    ring = np.zeros_like(ink)
    for dy in (-1, 0, 1):
        for dx in (-1, 0, 1):
            ring |= p[1 + dy:13 + dy, 1 + dx:13 + dx]
    out[ring & ~ink] = OUTLINE
    for y in range(12):
        for x in range(12):
            if ink[y, x]:
                out[y, x] = RAMP[y] if lvl[y, x] == 3 else min(RAMP[y] + 4, 12)
    if ink.any():
        right = int(np.nonzero(ink.any(0))[0].max())
        assert adv >= right + 1, (ch, adv, right)     # next glyph's outline column never hits ink
    return out, adv

def build(x):
    """Decompressed battle file 165 -> the same file with English glyphs."""
    d = bytearray(x)
    woff, pix, stride, h = parse(d)
    def put(code, ch):
        gi = code - 0x20
        r, c = divmod(gi, 21)
        assert r * 12 + 12 <= h
        if ch == ' ':
            cell, adv = np.zeros((12, 12), np.uint8), font_en.SPACE_WIDTH
        else:
            cell, adv = glyph(ch)
        for y in range(12):
            for xx in range(0, 12, 2):
                o = pix + (r * 12 + y) * stride + (c * 12 + xx) // 2
                d[o] = int(cell[y, xx]) | int(cell[y, xx + 1]) << 4
        wo = woff + gi // 2
        assert 1 <= adv <= 15
        d[wo] = (d[wo] & 0xF0) | adv if gi % 2 == 0 else (d[wo] & 0x0F) | adv << 4
    for ch, code in font_en.CODE.items():
        if ch == "'": continue
        put(code, ch)
    for code, ch in font_en.ALIAS.items(): put(code, ch)
    return bytes(d)

def is_font(x):
    return len(x) == 17304 and x[:8] == b'\x08\0\0\0\x78\0\0\0'

# ---------------------------------------------------------------- name renderer (exe)
# 0x800371CC draws each name into a 96-pixel-wide line buffer, 12 pixels per glyph, and then copies
# the rightmost (width + 1) / 2 bytes of it backwards into the 48-byte slot row.  Six Japanese
# characters of 12 never exceeded 84 pixels; eleven English capitals reach 100, which would write
# past the buffer (into the saved registers) and copy past the start of the slot (below
# 0x801A0000 for the first name).  The loop now stops drawing once the pen is past x = 84, so a
# glyph's 12 columns always fit and the width stays <= 95.  The room for the test comes from
# the kanji-page branch (prefix bytes 0x19-0x1B), which no English name uses: the English name
# characters are all single bytes.
EXE_BASE = 0x8000F800
LOOP = [  # (address, original word, new word)
    (0x800372A4, 0x00000000, 0x2A620055),   # nop                       -> slti v0,s3,85
    (0x800372B0, 0x2C820020, 0x10400040),   # sltiu v0,a0,32            -> beq v0,zero,0x800373B4
    (0x800372B4, 0x10400008, 0x00000000),   # beq v0,zero,0x800372D8    -> nop
    (0x800372B8, 0x00000000, 0x10000007),   # nop                       -> b 0x800372D8
    (0x800372BC, 0x2484FFE7, 0x00000000),   # addiu a0,a0,-25           -> nop
]

def patch_exe(exe):
    e = bytearray(exe)
    for a, old, new in LOOP:
        o = a - EXE_BASE
        assert struct.unpack_from('<I', e, o)[0] == old, hex(a)
        struct.pack_into('<I', e, o, new)
    return bytes(e)

def sections(x):
    n = struct.unpack_from('<I', x, 0)[0]
    if not 1 <= n <= 16: return []
    offs = list(struct.unpack_from('<%dI' % n, x, 4)) + [len(x)]
    if offs != sorted(offs) or offs[0] < 4 + 4 * n: return []
    return [(offs[k], offs[k + 1]) for k in range(n)]

def patch_file(x):
    """The font as a whole file, or as a section of a multi-section file."""
    if is_font(x): return build(x)
    for a, e in sections(x):
        if is_font(x[a:e]): return x[:a] + build(x[a:e]) + x[e:]
    return None

def apply(b):
    b.exe = patch_exe(b.exe)
    for i in BFILES:
        assert ('b', i) not in b.new, i
        x = lzs.decompress(b.D.get(*b.btab[i]))
        nx = patch_file(x)
        assert nx is not None, 'battle file %d holds no name font' % i
        b.new[('b', i)] = lzs.compress_best(nx)
    b.notes.append('battle name font (battle files %s)' % ', '.join(map(str, BFILES)))

def preview(x, names, path):
    from PIL import Image
    woff, pix, stride, h = parse(x)
    a = np.frombuffer(bytes(x[pix:pix + stride * h]), np.uint8).reshape(h, stride)
    img = np.stack([a & 15, a >> 4], -1).reshape(h, stride * 2)
    def width(gi):
        v = x[woff + gi // 2]; return v & 15 if gi % 2 == 0 else v >> 4
    grey = {0: (24, 40, 96), 13: (57, 57, 57)}
    for v in range(3, 13): grey[v] = (231 - (v - 3) * 17,) * 3
    rows = []
    for name in names:
        buf = np.zeros((12, 160), np.uint8); px = 0
        for code in font_en.encode(name):
            gi = code - 0x20; r, c = divmod(gi, 21)
            cell = img[r * 12:r * 12 + 12, c * 12:c * 12 + 12]
            w = min(12, 160 - px); buf[:, px:px + w] |= cell[:, :w]; px += width(gi)
        rows.append(buf)
    m = np.concatenate([np.pad(r, ((2, 2), (4, 4))) for r in rows])
    rgb = np.array([[grey.get(int(v), (255, 0, 255)) for v in row] for row in m], np.uint8)
    Image.fromarray(rgb).resize((rgb.shape[1] * 3, rgb.shape[0] * 3), Image.NEAREST).save(path)

if __name__ == '__main__':
    import disc, battle
    D = disc.FF8Disc(sys.argv[1])
    t = battle.table(D)
    x = lzs.decompress(D.get(*t[165]))
    assert is_font(x)
    preview(build(x), sys.argv[3:] or ['Squall', 'Zell', 'Selphie', 'Quistis', 'Irvine', 'Rinoa',
                                       'Seifer', 'Laguna', 'Kiros', 'Ward', 'Edea', 'WWWWWWWWWWW',
                                       'mmmmmmmmmmm', 'gjpqy “Hi” #$_[]'], sys.argv[2])
