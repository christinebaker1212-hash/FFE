"""Latin glyphs from the OFL fonts in assets/puyobox/fonts, as rows of 0..255 coverage."""
import os
from PIL import Image, ImageDraw, ImageFont
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'assets', 'puyobox', 'fonts')
ASCII = ''.join(chr(c) for c in range(0x21, 0x7f))


def glyphs(name, size, height, base, chars=ASCII, gap=1, maxw=99, bold=0, metric=False):
    """{char: (advance, L-mode image of advance x height)}: ink starts at column 0, `gap` empty columns behind it"""
    F = ImageFont.truetype(os.path.join(HERE, name + '.ttf'), size); G = {}
    for c in chars:
        if metric:                              # the font's own advance, rounded; ink is never cut
            im = Image.new('L', (size * 3, height), 0); ImageDraw.Draw(im).text((size, base), c, font=F, fill=255, anchor='ls', stroke_width=bold)
            a, _, b, _ = im.point(lambda v: 255 if v > 70 else 0).getbbox(); w = max(round(F.getlength(c)), b - a); x0 = min(max(size, b - w), a); assert w <= maxw
            G[c] = (w, im.crop((x0, 0, x0 + w, height))); continue
        im = Image.new('L', (size * 3, height), 0); d = ImageDraw.Draw(im); d.text((size, base), c, font=F, fill=255, anchor='ls', stroke_width=bold)
        a, _, b, _ = im.point(lambda v: 255 if v > 40 else 0).getbbox(); w = b - a + gap
        assert w <= maxw, (c, w); G[c] = (w, im.crop((a, 0, a + w, height)))
    return G


def texture(b, bpp, stride):
    """raw 4/8 bpp texture -> list of rows of palette indices"""
    R = []
    for y in range(len(b) // stride):
        r = b[y * stride:(y + 1) * stride]
        R.append([v for x in r for v in (x & 15, x >> 4)] if bpp == 4 else list(r))
    return R


def pack_texture(R, bpp):
    if bpp == 8: return bytes(v for r in R for v in r)
    return bytes(r[i] | r[i + 1] << 4 for r in R for i in range(0, len(r), 2))
