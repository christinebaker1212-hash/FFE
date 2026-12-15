"""PlayStation TIM image read/write (4/8/16 bpp) for Kakuge Yarou graphics."""
import struct


def parse(data, off=0):
    """Return dict(bpp, clut=(x,y,w,h,[colors]) or None, img=(x,y,w_halfwords,h,bytes), size)."""
    magic, flags = struct.unpack_from('<II', data, off)
    if magic != 0x10:
        raise ValueError('not a TIM')
    pmode = flags & 7
    p = off + 8
    clut = None
    if flags & 8:
        blen, cx, cy, cw, ch = struct.unpack_from('<IHHHH', data, p)
        cols = list(struct.unpack_from('<%dH' % (cw * ch), data, p + 12))
        clut = [cx, cy, cw, ch, cols, p]
        p += blen
    blen, ix, iy, iw, ih = struct.unpack_from('<IHHHH', data, p)
    pix = data[p + 12:p + 12 + iw * ih * 2]
    bpp = {0: 4, 1: 8, 2: 16, 3: 24}[pmode]
    return dict(flags=flags, bpp=bpp, clut=clut, x=ix, y=iy, w=iw, h=ih, pix=bytearray(pix),
                pix_off=p + 12, end=p + blen)


def width_px(t):
    return t['w'] * {4: 4, 8: 2, 16: 1}[t['bpp']]


def color(c):
    r = (c & 31) << 3
    g = ((c >> 5) & 31) << 3
    b = ((c >> 10) & 31) << 3
    return r, g, b


def to_image(t, pal=0):
    from PIL import Image
    W, H = width_px(t), t['h']
    im = Image.new('RGBA', (W, H))
    px = im.load()
    cols = None
    if t['clut']:
        cw = t['clut'][2]
        n = 16 if t['bpp'] == 4 else 256
        base = pal * n
        cols = t['clut'][4][base:base + n]
    pix = t['pix']
    for y in range(H):
        row = y * t['w'] * 2
        for x in range(W):
            if t['bpp'] == 4:
                b = pix[row + x // 2]
                v = (b >> 4) if x & 1 else (b & 15)
                c = cols[v]
            elif t['bpp'] == 8:
                c = cols[pix[row + x]]
            else:
                c = pix[row + 2 * x] | pix[row + 2 * x + 1] << 8
            r, g, b = color(c)
            a = 0 if c == 0 else 255
            px[x, y] = (r, g, b, a)
    return im


def index_get(t, x, y):
    row = y * t['w'] * 2
    if t['bpp'] == 4:
        b = t['pix'][row + x // 2]
        return (b >> 4) if x & 1 else (b & 15)
    return t['pix'][row + x]


def index_set(t, x, y, v):
    row = y * t['w'] * 2
    if t['bpp'] == 4:
        i = row + x // 2
        b = t['pix'][i]
        t['pix'][i] = (b & 0x0F) | (v << 4) if x & 1 else (b & 0xF0) | v
    else:
        t['pix'][row + x] = v


def write_back(data, t):
    """Write t's pixels back into the bytearray it was parsed from."""
    data[t['pix_off']:t['pix_off'] + len(t['pix'])] = t['pix']


def find_tims(data):
    """Offsets of TIMs in a decompressed GAME.DAT file: either a TIM at 0 or an
    offset table (first word = table size) whose entries point at TIMs."""
    out = []
    if len(data) >= 8 and struct.unpack_from('<I', data, 0)[0] == 0x10:
        try:
            t = parse(data, 0)
            if t['w'] and t['h'] and t['end'] <= len(data) and (t['flags'] & ~0xF) == 0:
                return [0]
        except Exception:
            pass
    if len(data) < 8:
        return out
    n = struct.unpack_from('<I', data, 0)[0]
    if n % 4 or n == 0 or n > len(data) or n > 0x4000:
        return out
    offs = struct.unpack_from('<%dI' % (n // 4), data, 0)
    for o in offs:
        if o + 8 <= len(data) and struct.unpack_from('<I', data, o)[0] == 0x10:
            try:
                t = parse(data, o)
                if t['w'] and t['h'] and t['end'] <= len(data):
                    out.append(o)
            except Exception:
                pass
    return out
