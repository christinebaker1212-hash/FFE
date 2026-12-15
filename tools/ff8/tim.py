"""PlayStation TIM image -> PNG.  usage: tim.py IN.bin [offset] OUT.png [clut]"""
import struct, sys
from PIL import Image

def parse(d, o=0):
    tag, flags = struct.unpack_from('<II', d, o)
    assert tag == 0x10, 'not a TIM'
    bpp = flags & 3; p = o + 8; cluts = []
    if flags & 8:
        ln, x, y, w, h = struct.unpack_from('<IHHHH', d, p)
        raw = struct.unpack_from('<%dH' % (w * h), d, p + 12)
        cluts = [raw[i:i + w] for i in range(0, w * h, w)]; p += ln
    ln, x, y, w, h = struct.unpack_from('<IHHHH', d, p)
    pix = d[p + 12:p + 12 + w * h * 2]
    # the length word is not reliable (the system font's says half the real size): use w*h
    return dict(bpp=bpp, cluts=cluts, w=w, h=h, pix=pix, vram=(x, y), pixoff=p + 12, end=p + 12 + w * h * 2)

def c15(v):
    r, g, b = v & 31, v >> 5 & 31, v >> 10 & 31
    return (r * 255 // 31, g * 255 // 31, b * 255 // 31, 0 if v == 0 else 255)

def image(t, clut=0, grey=False):
    if t['bpp'] == 0:
        W = t['w'] * 4; idx = []
        for b in t['pix']: idx += [b & 15, b >> 4]
    elif t['bpp'] == 1:
        W = t['w'] * 2; idx = list(t['pix'])
    else:
        raise NotImplementedError
    H = t['h']; im = Image.new('RGBA', (W, H))
    if grey or not t['cluts']:
        n = 16 if t['bpp'] == 0 else 256
        pal = [(i * 255 // (n - 1),) * 3 + (255,) for i in range(n)]
    else:
        pal = [c15(v) for v in t['cluts'][clut]]
    im.putdata([pal[i] for i in idx]); return im

if __name__ == '__main__':
    d = open(sys.argv[1], 'rb').read()
    o = int(sys.argv[2], 0) if len(sys.argv) > 3 else 0
    t = parse(d, o); print(t['bpp'], t['w'], t['h'], t['vram'], len(t['cluts']))
    image(t, int(sys.argv[4]) if len(sys.argv) > 4 else 0, grey=True).save(sys.argv[-1] if len(sys.argv) <= 4 else sys.argv[3])
