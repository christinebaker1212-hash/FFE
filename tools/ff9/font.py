"""FF9 fonts: type 0x0D glyph table + type 0x04 TIM holding two 2-bit layers.

0D object: u32 0, u16 base u?, ..., u32 count at +8, then count x 4 bytes {u, v, b2, b3}:
b2 = width (bits 0-3) | x offset (bits 4-5) | layer (bit 6); b3 = advance << 4 | y offset."""
import struct
import numpy as np

def tim(x, p=0):
    """-> (pixels, clut or None, (image x, y), clut pos). 4bpp images only are unpacked to nibbles."""
    fl = struct.unpack_from('<I', x, p + 4)[0]; q = p + 8; cl = None; cpos = None
    if fl & 8:
        n, cx, cy, cw, ch = struct.unpack_from('<IHHHH', x, q)
        cl = np.frombuffer(x, '<u2', cw * ch, q + 12).reshape(ch, cw); cpos = (cx, cy); q += n
    n, ix, iy, iw, ih = struct.unpack_from('<IHHHH', x, q)
    im = np.frombuffer(x, 'u1', iw * 2 * ih, q + 12).reshape(ih, iw * 2)
    if fl & 3 == 0: im = np.stack([im & 15, im >> 4], -1).reshape(ih, iw * 4)
    return im, cl, (ix, iy), cpos

def table(d):
    n = struct.unpack_from('<I', d, 8)[0]
    return [struct.unpack_from('<4B', d, 12 + 4 * k) for k in range(n)]

def glyph(im, e, h=13):
    u, v, b2, b3 = e
    w = b2 & 15; lay = b2 >> 6 & 1
    c = im[v:v + h, u:u + w]
    c = (c >> 2) if lay else (c & 3)
    out = np.zeros((h, 16), 'u1'); xo = b2 >> 4 & 3
    out[:c.shape[0], xo:xo + c.shape[1]] = c
    return out
