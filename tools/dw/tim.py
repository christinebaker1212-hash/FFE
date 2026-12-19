"""PlayStation TIM images: parse, export to PNG, import an edited PNG back.

A TIM is: u32 0x10, u32 flags (bpp mode in bits 0-1, CLUT present bit 3),
[CLUT block: u32 len, u16 x, y, w, h, w*h u16 colours], image block: u32 len,
u16 x, y, w (in 16-bit units), h, pixel data.
Containers (ETCTIM.BIN, STDTIM.BIN, ALLTIM.TIM, ...) are scanned for embedded TIMs.

usage: tim.py dump FILE OUTDIR            every TIM in FILE -> OUTDIR/<offset>.png
       tim.py put FILE OFFSET PNG [CLUT]  write PNG (indexed colours matched to the
                                          TIM's CLUT row CLUT) into the TIM at OFFSET
"""
import struct, sys, os
from PIL import Image


class Tim:
    def __init__(self, d, o=0):
        magic, flags = struct.unpack_from('<II', d, o)
        assert magic == 0x10, 'not a TIM'
        self.o = o
        self.bpp = (4, 8, 16, 24)[flags & 3]
        p = o + 8
        self.clut = None
        if flags & 8:
            ln, cx, cy, cw, ch = struct.unpack_from('<IHHHH', d, p)
            self.clut_xy = (cx, cy)
            self.cw, self.ch = cw, ch
            self.clut_off = p + 12
            self.clut = [list(struct.unpack_from('<%dH' % cw, d, p + 12 + 2 * cw * r)) for r in range(ch)]
            p += ln
        ln, ix, iy, iw, ih = struct.unpack_from('<IHHHH', d, p)
        self.img_xy = (ix, iy)
        self.pix_off = p + 12
        self.hw = iw
        self.h = ih
        self.w = iw * 16 // self.bpp
        self.end = p + ln
        self.d = d

    def indices(self):
        d, w, h = self.d, self.w, self.h
        out = []
        rowb = self.hw * 2
        for y in range(h):
            r = d[self.pix_off + y * rowb: self.pix_off + (y + 1) * rowb]
            if self.bpp == 4:
                out.append([(b >> s) & 15 for b in r for s in (0, 4)])
            elif self.bpp == 8:
                out.append(list(r))
            else:
                out.append(list(struct.unpack('<%dH' % (len(r) // 2), r)))
        return out

    @staticmethod
    def rgb(c):
        return ((c & 31) * 255 // 31, (c >> 5 & 31) * 255 // 31, (c >> 10 & 31) * 255 // 31)

    def image(self, clut_row=0):
        idx = self.indices()
        im = Image.new('RGBA', (self.w, self.h))
        px = im.load()
        for y, row in enumerate(idx):
            for x, v in enumerate(row):
                c = self.clut[clut_row][v] if self.clut else v
                a = 0 if c == 0 else 255
                px[x, y] = self.rgb(c) + (a,)
        return im

    def put_indices(self, idx):
        """idx: rows of palette indices (or 16-bit colours for 16bpp)."""
        rowb = self.hw * 2
        for y, row in enumerate(idx):
            if self.bpp == 4:
                b = bytes(row[i] | row[i + 1] << 4 for i in range(0, len(row), 2))
            elif self.bpp == 8:
                b = bytes(row)
            else:
                b = struct.pack('<%dH' % len(row), *row)
            assert len(b) == rowb
            self.d[self.pix_off + y * rowb: self.pix_off + (y + 1) * rowb] = b


def find(d):
    """Offsets of plausible TIMs in a container."""
    out = []
    o = 0
    while o + 20 <= len(d):
        if struct.unpack_from('<I', d, o)[0] == 0x10 and struct.unpack_from('<I', d, o + 4)[0] in (0, 1, 2, 3, 8, 9):
            try:
                t = Tim(d, o)
                if 0 < t.w <= 1024 and 0 < t.h <= 512 and t.end <= len(d) and t.pix_off + t.hw * 2 * t.h <= len(d):
                    out.append(t)
                    o = (t.end + 3) & ~3
                    continue
            except Exception:
                pass
        o += 4
    return out


def match(tim, im, clut_row=0):
    """RGB(A) image -> palette indices (nearest colour; transparent -> index of colour 0)."""
    pal = [Tim.rgb(c) for c in tim.clut[clut_row]]
    zero = tim.clut[clut_row].index(0) if 0 in tim.clut[clut_row] else 0
    im = im.convert('RGBA')
    px = im.load()
    idx = []
    cache = {}
    for y in range(tim.h):
        row = []
        for x in range(tim.w):
            p = px[x, y]
            if p[3] == 0:
                row.append(zero); continue
            k = p[:3]
            if k not in cache:
                cache[k] = min((i for i in range(len(pal)) if tim.clut[clut_row][i] != 0),
                               key=lambda i: sum((a - b) ** 2 for a, b in zip(pal[i], k)))
            row.append(cache[k])
        idx.append(row)
    return idx


if __name__ == '__main__':
    cmd = sys.argv[1]
    if cmd == 'dump':
        d = bytearray(open(sys.argv[2], 'rb').read())
        os.makedirs(sys.argv[3], exist_ok=True)
        for t in find(d):
            t.image().save(os.path.join(sys.argv[3], '%06x_%dbpp_%dx%d.png' % (t.o, t.bpp, t.w, t.h)))
    elif cmd == 'put':
        p = sys.argv[2]
        d = bytearray(open(p, 'rb').read())
        t = Tim(d, int(sys.argv[3], 16))
        row = int(sys.argv[5]) if len(sys.argv) > 5 else 0
        t.put_indices(match(t, Image.open(sys.argv[4]), row))
        open(p, 'wb').write(d)
