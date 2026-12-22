"""FF9 field-style text (type 0x06): container and control codes.

Container (Japanese build): u32 count, then count records of 8 bytes, offsets relative to the
first record: {u16 header offset, u16 lines << 12 | width px, u16 text offset, u16 0}.  The
header offset points at the leading F9 layout codes; the text offset is just after them.

Bytes 00-F6 glyphs; FA-FE xx two-byte glyphs: code >= 0xFC00 -> area font glyph (code - 0xFC00),
else main glyph 247 + code - 0xFA00; F7 new line; F8 one pixel right; FE end of page (no second byte
when it stands alone: see parse); FF end; F9 cc args control.  Argument lengths are those of the
handlers at 0x8004CA40 (draw), 0x8004D3CC (type) and 0x8004E354 (header)."""
import struct

ARGS = {0x00: 1, 0x01: 1, 0x02: 1, 0x03: 3, 0x06: 2, 0x07: 2, 0x0E: 1, 0x0F: 1, 0x40: 1, 0x41: 1,
        0x43: 1, 0x44: 1, 0x49: 1, 0x4A: 1, 0x4B: 1, 0x4F: 2, 0x5F: 6, 0x6B: 1, 0x70: 1}
LISTARG = {0x06: 1, 0x0E: 1, 0x40: 1, 0x70: 1}     # codes inside the 0D / 48 width lists

def entries(d):
    n = struct.unpack_from('<I', d, 0)[0]
    return [struct.unpack_from('<4H', d, 4 + 8 * k) for k in range(n)]

def width_list(b, p):
    """0D: {u16 base width, codes..., FF}... FFFF"""
    q = p
    while True:
        w = b[q] | b[q + 1] << 8; q += 2
        if w == 0xFFFF: return b[p:q], q
        while b[q] != 0xFF: q += 1 + LISTARG.get(b[q], 0)
        q += 1

def one_width(b, p):
    """48: u16 base width, codes..., FF"""
    q = p + 2
    while b[q] != 0xFF: q += 1 + LISTARG.get(b[q], 0)
    return b[p:q + 1], q + 1

def tokens(b, p=0):
    """Yield (kind, value, position): 'g' glyph index or ('a', area index), 'nl', 'px', 'page',
    'end', 'c' (code, args)."""
    while True:
        c = b[p]; at = p
        if c < 0xF7: yield 'g', c, at; p += 1
        elif c == 0xF7: yield 'nl', None, at; p += 1
        elif c == 0xF8: yield 'px', None, at; p += 1
        elif c == 0xFF: yield 'end', None, at; return
        elif c == 0xFE: yield 'page', None, at; p += 1
        elif c == 0xF9:
            k = b[p + 1]; p += 2
            if k == 0x0D: a, p = width_list(b, p)
            elif k == 0x48: a, p = one_width(b, p)
            else: n = ARGS.get(k, 0); a = b[p:p + n]; p += n
            yield 'c', (k, bytes(a)), at
            if k in (0x01, 0x04, 0x09): return
        else:
            v = c << 8 | b[p + 1]; p += 2
            yield 'g', (v - 0xFA00 + 247) if v < 0xFC00 else ('a', v - 0xFC00), at

def decode(b, area, main, p=0):
    out = []
    for k, v, at in tokens(b, p):
        if k == 'g': out.append(main[v] if not isinstance(v, tuple) else area[v[1]] if v[1] < len(area) else '〓')
        elif k == 'nl': out.append('\n')
        elif k == 'px': out.append('{F8}')
        elif k == 'page': out.append('{FE}')
        elif k == 'c': out.append('{%02X%s}' % (v[0], ':' + v[1].hex().upper() if v[1] else ''))
    return ''.join(out)

def end(b, p):
    """Position just after the string at p."""
    for k, v, at in tokens(b, p): pass
    if k == 'end': return at + 1
    return at + 2 + len(v[1])
