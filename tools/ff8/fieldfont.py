"""Per-field extra kanji (text code 0x1C xx).

The field overlay loads each field's background file (first entry of the field's
triple, LZS) to RAM 0x800e3000.  Its first word is a RAM pointer to a small font
block near the end of the file, which the overlay hands to the exe's font loader
(0x8002c358, a1=1): [u32 off_widths][u32 off_tim][nibble widths][4bpp TIM].  The
TIM goes to VRAM (832,256); the widths to 0x800823bc.  The width lookup
(0x8002e430) maps code 0x1Cxx to glyph (xx-0x20)|0x400 in this bank.

The image has the same layout as the system font: two 2-bit layers, glyph g is in
layer g&1, cell g>>1, 21 cells (12x12) per 256-pixel row."""
import os, struct, sys
sys.path.insert(0, os.path.dirname(__file__))
import disc, lzs

LOAD = 0x800e3000

def font_block(bg):
    """Return (widths bytes, w_halfwords, h, pixel bytes) from a decompressed background."""
    a = struct.unpack_from('<I', bg, 0)[0]
    if not LOAD <= a < LOAD + len(bg): return None
    f = bg[a - LOAD:]
    ow, ot = struct.unpack_from('<II', f, 0)
    tim = f[ot:]
    if struct.unpack_from('<I', tim, 0)[0] != 0x10: return None
    flags = struct.unpack_from('<I', tim, 4)[0]
    p = 8
    if flags & 8: p += struct.unpack_from('<I', tim, p)[0]
    _, x, y, w, h = struct.unpack_from('<I4H', tim, p)
    return f[ow:ot], w, h, tim[p + 12:p + 12 + w * h * 2]

def glyphs(block):
    """List of glyph bitmaps (tuple of 144 values 0..3), index = code - 0x20."""
    widths, w, h, px = block
    rows = h // 12
    out = []
    for g in range(2 * 21 * rows):
        layer, cell = g & 1, g >> 1
        cx, cy = (cell % 21) * 12, (cell // 21) * 12
        bm = []
        for yy in range(12):
            for xx in range(12):
                X = cx + xx
                b = px[(cy + yy) * w * 2 + X // 2]
                n = (b >> (4 * (X & 1))) & 15
                bm.append((n >> (2 * layer)) & 3)
        out.append(tuple(bm))
    return out

def field_fonts(D):
    """Yield (field name, glyph list) for every field DAT on disc D."""
    tab = D.field_table()
    for idx, name, x in D.fields():
        l, s = tab[idx - 1]
        try:
            bg = lzs.decompress(D.get(l, s))
            blk = font_block(bg)
        except Exception:
            blk = None
        yield name, (glyphs(blk) if blk else None)
