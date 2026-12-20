"""Title logo: デジモンワールド -> DIGIMON WORLD (ETCNA/TITLE256.TIM, the start screen, and
ETCNA/TITLE2.TIM, the small logo behind the title menu).

The logo is layered: a blue tile fill (6 px tile period along a row, lighter at the top),
a white outline, a black outline and a black drop shadow, with the small red DIGIMONWORLD
over its top edge. The English logo is one line of Inter Black with the same backward
slant, scaled to the katakana's height: its fill copies the original tile pixels from the
same row (same phase modulo the tile period), so tiles and the top-to-bottom gradient carry
over; the outlines and shadow are rebuilt with the original widths. The red line said the
same words and is dropped. The old logo pixels that the new one does not cover are
inpainted from the picture around the logo (shift-copy, keeps the glow and the grid).
"""
import struct
import numpy as np
from PIL import Image
import tim
import logos
import newlogo
from logos import depth, inpaint, text_mask

PERIOD = 6


def fill_holes(mask):
    """mask plus every region of ~mask not connected to the image border."""
    free = ~mask
    out = np.zeros_like(mask)
    out[0, :] = free[0, :]; out[-1, :] = free[-1, :]; out[:, 0] = free[:, 0]; out[:, -1] = free[:, -1]
    while True:
        g = out.copy()
        g[1:] |= out[:-1]; g[:-1] |= out[1:]; g[:, 1:] |= out[:, :-1]; g[:, :-1] |= out[:, 1:]
        g &= free
        if (g == out).all():
            return ~out
        out = g


def masks(img, region, grey=False):
    """Old logo: fill, red text, white and black outlines, shadow."""
    R, G, B, A = (img[..., c].astype(int) for c in range(4))
    H, W = R.shape
    Y, X = np.mgrid[0:H, 0:W]
    x0, y0, x1, y1 = region
    inr = (X >= x0) & (X < x1) & (Y >= y0) & (Y < y1)
    fill = (B > R + 40) & (B > 90) & inr
    red = (R > G + 60) & (R > B + 30) & inr
    core = fill | red
    near = depth(~core) <= 3
    white = near & (R + G + B > 600) & ~core
    body = core | white
    dark = (R + G + B < 120)
    if grey:                       # TITLE2: the bevel under the logo is grey, not black
        mx = np.maximum(np.maximum(R, G), B); mn = np.minimum(np.minimum(R, G), B)
        dark = dark | ((mx - mn < 48) & (R + G + B < 640))
    black = (depth(~body) <= (12 if grey else 8)) & dark & ~body & inr
    old = body | black
    old = fill_holes(old)          # gaps enclosed by the plate belong to the logo
    return fill, old


def render(img, fill, old, box, shear, text, white_w, black_w, shadow, track=0.04, font=None, inner_white=True, shadow_rgb=None, erase_rgb=None):
    H, W = fill.shape
    src = img.astype(float)
    opts = dict(track=track)
    if font:
        opts['font'] = font
    m = text_mask([(text, box, shear, opts)], (H, W)) >= 0.5
    dm = depth(~m)
    wring = (~m) & (dm <= white_w)
    if not inner_white:            # small logo: letter counters stay dark so they read
        wring &= ~(fill_holes(m) & ~m)
    body = m | wring
    db = depth(~body)
    plate = body | (db <= black_w)
    # drop shadow: the plate moved down/right
    sx, sy = shadow
    sh = np.zeros_like(plate)
    sh[sy:, sx:] = plate[:H - sy, :W - sx]
    plate2 = plate | sh
    # holes inside the plate (counters smaller than the outlines) stay black
    holes = fill_holes(plate2) & ~plate2
    # background: inpaint the old logo where the new one leaves it open
    out = src.copy()
    erase = old & ~plate2
    valid = ~old & (src[..., 3] > 0)
    out[old] = 0
    if erase_rgb is None:
        out = inpaint(out, erase, valid, R=40).astype(float)
    else:                          # wireframe behind: let the lines stop at the logo's shadow
        out[erase] = list(erase_rgb) + [255]
    out[plate2 | holes] = [0, 0, 0, 255]
    if shadow_rgb is not None:     # small logo: the extrusion under the letters is grey
        out[sh & ~plate] = list(shadow_rgb) + [255]
    out[wring] = [255, 255, 255, 255]
    # fill: original tile pixel on the same row, same phase
    ys, xs = np.nonzero(m)
    for y, x in zip(ys, xs):
        yy = y
        for dy in (0, -PERIOD, PERIOD, -2 * PERIOD, 2 * PERIOD):
            yy = y + dy
            if not 0 <= yy < H:
                continue
            row = np.nonzero(fill[yy])[0]
            if len(row) == 0:
                continue
            cand = row[(row - x) % PERIOD == 0]
            if len(cand):
                out[y, x] = src[yy, cand[np.argmin(np.abs(cand - x))]]
                break
    return out.astype(np.uint8)


CFG = {
    # region (x0, y0, x1, y1) holding the old logo; text box; shear; white, black widths; shadow
    'TITLE256': dict(region=(36, 40, 292, 118), box=(44, 54, 286, 100), shear=-0.18,
                     white_w=2, black_w=3, shadow=(1, 4)),
    'TITLE2': dict(region=(170, 168, 306, 212), box=(176, 178, 298, 201), shear=-0.18,
                   white_w=1, black_w=1, shadow=(1, 3), grey=True, inner_white=False,
                   shadow_rgb=(132, 132, 140), erase_rgb=(0, 0, 0)),
}


# where the DIGIMON WORLD logo (newlogo.py) goes: letters' width, centre
LOGO = {'TITLE256': dict(width=250, centre=(162, 80)),
        'TITLE2': dict(width=126, centre=(237, 190))}


def build(name, data):
    """Erase the katakana logo, rebuild the picture behind it (titlebg.py) and put the
    DIGIMON WORLD logo over it, then rebuild the palette: the background keeps its
    entries, the logo gets the entries freed by merging near-identical background colours."""
    import titlebg
    d = bytearray(data)
    t = tim.Tim(d)
    img = logos.rgba_of(t)
    c = CFG[name]
    rgb = img[..., :3].astype(float)
    if name == 'TITLE256':
        fill, old = masks(img, c['region'])
        rgb, old = titlebg.glow_grid(rgb, old)
    else:
        old = titlebg.wire_mask(img, c['region'])
        rgb, old = titlebg.wireframe(rgb, old)
    lg, x0, y0 = newlogo.place(LOGO[name]['width'], *LOGO[name]['centre'])
    cov = newlogo.composite(rgb, lg, x0, y0)
    idx, clut = newlogo.repalette(t.indices(), t.clut[0], np.clip(rgb, 0, 255), cov | old)
    t.put_indices(idx.tolist())
    struct.pack_into('<%dH' % len(clut), d, t.clut_off, *clut)
    return bytes(d)


def apply(img):
    return {'/ETCNA/%s.TIM' % n: build(n, img.read('/ETCNA/%s.TIM' % n)) for n in CFG}


if __name__ == '__main__':
    import sys, os
    src, dst = sys.argv[1], sys.argv[2]
    for n in CFG:
        data = open(os.path.join(src, n + '.TIM'), 'rb').read()
        a = tim.Tim(bytearray(data)).image()
        b = tim.Tim(bytearray(build(n, data))).image()
        s = Image.new('RGBA', (a.width, a.height * 2 + 4), (60, 0, 60, 255))
        s.paste(a, (0, 0)); s.paste(b, (0, a.height + 4))
        s.resize((s.width * 2, s.height * 2), Image.NEAREST).save(os.path.join(dst, n + '.png'))
