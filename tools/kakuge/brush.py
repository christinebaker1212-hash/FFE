"""Brush-style lettering for the story title cards (開幕 終劇 警告 完).

No brush font ships with the tools, so a heavy serif italic is given a brush
treatment: stroke edges are pushed in and out by smooth noise (ragged
brush edges), strokes are thickened, and thin dry-brush streaks run through
them along the stroke direction. Output is a coverage image at 4x the target
size; callers downsample it onto the image's own colour ramp.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 4


def _noise(rng, shape, scale):
    sm = rng.random((shape[0] // scale + 2, shape[1] // scale + 2))
    img = Image.fromarray((sm * 255).astype(np.uint8)).resize((shape[1], shape[0]), Image.BICUBIC)
    return np.asarray(img, float) / 255


def mask(text, font, size, seed, sx=1.0, rough=0.5, streak=0.5, weight=0.18):
    f = ImageFont.truetype(font, size * S)
    im = Image.new('L', (len(text) * size * S * 2, size * S * 3), 0)
    ImageDraw.Draw(im).text((10 * S, 10 * S), text, font=f, fill=255)
    im = im.crop(im.getbbox())
    w, h = im.size
    im = im.resize((int(w * sx), h), Image.LANCZOS)
    w, h = im.size
    pad = 12 * S
    big = Image.new('L', (w + 2 * pad, h + 2 * pad), 0)
    big.paste(im, (pad, pad))
    a = np.asarray(big, float) / 255
    rng = np.random.default_rng(seed)
    bl = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(
        ImageFilter.GaussianBlur(3 * S / 4)), float) / 255
    n1 = _noise(rng, a.shape, 6 * S) - 0.5
    n2 = _noise(rng, a.shape, 2 * S) - 0.5
    m = ((bl + rough * n1 + rough * 0.5 * n2) > 0.5 - weight) & (bl > 0.3 - weight)
    yy, xx = np.mgrid[0:a.shape[0], 0:a.shape[1]]
    band = np.sin((yy - 0.25 * xx) / (1.3 * S) + 6 * _noise(rng, a.shape, 10 * S))
    holes = (band > 0.92) & (_noise(rng, a.shape, 8 * S) > 1 - streak)
    cov = m.astype(float)
    cov[holes & m] = 0.45
    img = Image.fromarray((cov * 255).astype(np.uint8))
    return img.crop(img.getbbox())


def fitted(text, font, maxw, maxh, seed, **kw):
    """The largest brush text whose 1x size fits maxw x maxh."""
    size = 120
    while True:
        img = mask(text, font, size, seed, **kw)
        if img.size[0] / S <= maxw and img.size[1] / S <= maxh:
            return img
        size -= 4


def put(c, img, ramp, w, h):
    """Downsample img to fit a w x h canvas scaled from the card (box filter),
    centred, mapping coverage onto ramp (background first)."""
    sm = img.resize((max(1, round(img.size[0] * w / (320 * S))),
                     max(1, round(img.size[1] * h / (160 * S)))), Image.BOX)
    for y in range(c.h):
        for x in range(c.w):
            c.set(x, y, ramp[0])
    ox, oy = (w - sm.size[0]) // 2, (h - sm.size[1]) // 2
    px = sm.load()
    for j in range(sm.size[1]):
        for i in range(sm.size[0]):
            k = int(round(px[i, j] / 255 * (len(ramp) - 1)))
            if k:
                c.set(ox + i, oy + j, ramp[k])
