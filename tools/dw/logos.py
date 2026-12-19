"""Tournament logos (STDDAT/GRADE/*.TIM, 8bpp 256x128, shown by STD_REL when a cup starts).

Each logo is a stylised katakana word (アニマル, グレード, ...) with Latin decorations (CUP,
English taglines) around it. The katakana is replaced by the English word in the same style:

  1. kana mask K: the katakana strokes, picked per logo by region and colour (KANA below);
     keep mask: Latin parts drawn above the katakana (never touched).
  2. erase K and its glow/outline ring (pixels within HALO of K) to the background: transparent,
     or for logos on a picture (circuit board, leaves) a shift-copy of the nearby background.
  3. render the English word (Inter Black, sheared to the original's slant, fitted to
     the katakana's box) as mask M.
  4. colour M by texture transfer: each pixel of M copies the K pixel with the same depth from
     the edge (so outlines, bevels and highlights carry over) at the nearest relative position
     (so the vertical gradient and texture carry over); the ring outside M copies the ring
     outside K the same way (glow, dark outline).
  5. restore the keep pixels on top and quantise to the TIM's own CLUT.

usage: logos.py ORIG_DIR OUT_DIR   (ORIG_DIR holds the GRADE/*.TIM files; writes previews)
"""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
import numpy as np
import tim
from PIL import Image, ImageDraw, ImageFont

FONT = '/usr/share/fonts/opentype/inter/Inter-Black.otf'
BOLD = '/usr/share/fonts/opentype/inter/Inter-Bold.otf'
REGULAR = '/usr/share/fonts/opentype/inter/Inter-Regular.otf'
_offs = {}


def _offsets(R):
    if R not in _offs:
        o = [(dx, dy, (dx * dx + dy * dy) ** .5) for dy in range(-R, R + 1) for dx in range(-R, R + 1)
             if 0 < dx * dx + dy * dy <= R * R]
        _offs[R] = sorted(o, key=lambda t: t[2])
    return _offs[R]


def _shift(m, dx, dy, fill):
    """out[y, x] = m[y + dy, x + dx]"""
    H, W = m.shape
    out = np.full_like(m, fill)
    ys, yd = (slice(dy, H), slice(0, H - dy)) if dy >= 0 else (slice(0, H + dy), slice(-dy, H))
    xs, xd = (slice(dx, W), slice(0, W - dx)) if dx >= 0 else (slice(0, W + dx), slice(-dx, W))
    out[yd, xd] = m[ys, xs]
    return out


def depth(mask, R=16):
    """Euclidean distance from each pixel of mask to the nearest pixel outside it (0 outside)."""
    d = np.where(mask, np.inf, 0.0)
    for dx, dy, r in _offsets(R):
        hit = _shift(~mask, dx, dy, False) & (d == np.inf)
        d[hit] = r
    d[d == np.inf] = R + 1
    return d


def text_mask(lines, shape):
    """lines: (text, (x0, y0, x1, y1), shear[, opts]) -> float alpha (0..1) of the rendered text,
    each line scaled to the box height and to at most the box width (condensed if wider).
    opts: font (path), track (extra letter spacing, fraction of the font size)."""
    H, W = shape
    out = np.zeros(shape)
    for ln in lines:
        text, (x0, y0, x1, y1), shear = ln[:3]
        o = ln[3] if len(ln) > 3 else {}
        f = ImageFont.truetype(o.get('font', FONT), 240)
        track = o.get('track', 0) * 240
        l, t, r, b = f.getbbox(text)
        wtot = int(f.getlength(text) + track * len(text)) + 80
        im = Image.new('L', (wtot + int(abs(shear) * (b - t)), b - t + 40), 0)
        dr = ImageDraw.Draw(im)
        x = 20 - l + max(0, shear) * (b - t)
        for ch in text:
            dr.text((x, 20 - t), ch, font=f, fill=255)
            x += f.getlength(ch) + track
        if shear:
            # x' = x + shear * (h - y): positive shear leans right (italic)
            im = im.transform(im.size, Image.AFFINE, (1, shear, -shear * im.height, 0, 1, 0), Image.BICUBIC)
        im = im.crop(im.getbbox())
        bh, bw = y1 - y0, x1 - x0
        w = min(bw, round(im.width * bh / im.height))
        im = im.resize((w * 4, bh * 4), Image.LANCZOS).resize((w, bh), Image.BOX)
        a = np.asarray(im, float) / 255
        ox = x0 + (bw - w) // 2
        out[y0:y1, ox:ox + w] = np.maximum(out[y0:y1, ox:ox + w], a)
    return out


def _dirs(d, b, band):
    """Edge direction class 0..7 of each pixel within band of the edge (8 = deep, any side),
    from the gradient of the distance map: keeps bevels, highlights and drop shadows on their side."""
    gy, gx = np.gradient(d)
    k = np.round(np.arctan2(gy, gx) / (np.pi / 4)).astype(int) % 8
    k[(b > band) | ((gx == 0) & (gy == 0))] = 8
    return k


def transfer(src, smask, sd, dmask, dd, sbox, dbox, wy=1.0, band=4, dscale=False):
    """Colour each pixel of dmask from a pixel of smask (depth maps sd, dd). Pixels within band of
    the edge copy a source pixel of the same depth and edge direction (outlines, bevels, glows keep
    their width and side); deeper pixels copy any deep source pixel (texture). Among candidates the
    one nearest the same relative position in its box is taken. Returns (rgba array, mask)."""
    def keys(d):
        b = np.minimum(np.round(d).astype(int), band + 1)
        k = _dirs(d, b, band)
        return b * 16 + k
    if dscale:     # match depth relative to stroke thickness (tube shading spans the whole stroke)
        dd = dd * np.percentile(sd[smask], 97) / max(1e-6, np.percentile(dd[dmask], 97))
    sk, dk = keys(sd), keys(dd)
    sy, sx = np.nonzero(smask)
    skey = sk[sy, sx]
    have = set(skey.tolist())
    out = np.zeros(src.shape, float); got = np.zeros(dmask.shape, bool)
    (sx0, sy0, sx1, sy1), (dx0, dy0, dx1, dy1) = sbox, dbox
    ty0, tx0 = np.nonzero(dmask)
    tkey = dk[ty0, tx0]
    for k in np.unique(tkey):
        d, r = divmod(int(k), 16)
        cand = []
        for dd_ in [d] + [x for j in range(1, band + 2) for x in (d - j, d + j)]:
            if 0 <= dd_ <= band + 1:
                cand += [dd_ * 16 + rr for rr in (r, (r + 1) % 8, (r - 1) % 8, 8, (r + 2) % 8, (r - 2) % 8,
                                                  (r + 3) % 8, (r - 3) % 8, (r + 4) % 8)]
        kk = next(c for c in cand if c in have)
        sel = skey == kk
        cy, cx = sy[sel], sx[sel]
        ty, tx = ty0[tkey == k], tx0[tkey == k]
        ny = sy0 + (ty - dy0) * (sy1 - sy0) / max(1, dy1 - dy0)
        nx = sx0 + (tx - dx0) * (sx1 - sx0) / max(1, dx1 - dx0)
        for i in range(0, len(ty), 2048):
            e = (wy * (ny[i:i + 2048, None] - cy[None])) ** 2 + (nx[i:i + 2048, None] - cx[None]) ** 2
            j = e.argmin(1)
            out[ty[i:i + 2048], tx[i:i + 2048]] = src[cy[j], cx[j]]
        got[ty, tx] = True
    return out, got


def box(mask):
    ys, xs = np.nonzero(mask)
    return xs.min(), ys.min(), xs.max() + 1, ys.max() + 1


def inpaint(img, hole, valid, R=24):
    """Fill hole pixels by copying the nearest valid pixel at a horizontal/vertical shift
    (keeps texture: boards, leaves)."""
    out = img.copy()
    left = hole.copy()
    shifts = sorted({(dx, dy) for dx in range(-R, R + 1) for dy in range(-R // 2, R // 2 + 1)} - {(0, 0)},
                    key=lambda s: abs(s[0]) + 2 * abs(s[1]))
    for dx, dy in shifts:
        ok = _shift(valid, dx, dy, False) & left
        if ok.any():
            src = np.stack([_shift(img[..., c], dx, dy, 0) for c in range(4)], -1)
            out[ok] = src[ok]
            left &= ~ok
        if not left.any():
            break
    return out


def restyle(img, kana, keep, lines, halo=6, bg=None, wy=1.0, fill_from=None, grow=0, nosrc=None, band=8, under=None,
            refill=None, no_bolt=None, refill_src=None, dscale=True, post=None):
    """img: HxWx4 uint8. kana/keep: bool masks. lines: text_mask lines.
    grow: the kana mask includes a glow/outline band this wide; its core (kana eroded by grow)
    is the stroke shape, and the band is restyled as part of the ring around each new letter.
    bg: None for transparent background, else a bool mask of background pixels to inpaint from."""
    H, W = kana.shape
    src = img.astype(float)
    core = kana if not grow else depth(kana) > grow
    dk_in = depth(core)
    dk_out = depth(~core)
    if under is None:          # parts the katakana was drawn over: kept unless the new word covers them
        under = np.zeros_like(kana)
    ring = (~core) & (dk_out <= halo + grow) & ~keep & ~under
    erase = (kana | ring) & ~under
    if nosrc is not None:      # areas whose pixels are not good style samples (other parts nearby)
        ring = ring & ~nosrc
    out = src.copy()
    out[erase] = 0
    if bg is not None:         # picture behind the katakana: refill the erased part inside its outline
        hull = np.zeros_like(bg)
        for y in range(H):
            xs = np.nonzero(bg[y])[0]
            if len(xs):
                hull[y, xs.min():xs.max() + 1] = True
        hull &= depth(hull) > 0
        out = inpaint(out, erase & hull, bg & ~erase & ~keep).astype(float)
    m = text_mask(lines, (H, W)) >= 0.5
    dm_in = depth(m); dm_out = depth(~m)
    kb, mb = box(core), box(m)
    fsrc = core if fill_from is None else fill_from
    if no_bolt is not None:
        fsrc = fsrc & ~no_bolt
    col, got = transfer(src, fsrc, depth(fsrc), m, dm_in, box(fsrc), mb, wy, band, dscale)
    rmask = (~m) & (dm_out <= halo + grow)
    # ring source: the ring around K (including transparent pixels for glows on black)
    rcol, rgot = transfer(src, ring, dk_out, rmask, dm_out, kb, mb, wy, halo + grow)
    put = rgot & ~keep & ((rcol[..., 3] > 0) | ((bg is None) & ~under))
    out[put] = rcol[put]
    put = got & ~keep
    out[put] = col[put]
    if refill is not None:     # an under-part the katakana covered: fill what the new word leaves open
        hole = refill & ~m & (out[..., 3] == 0) & (src[..., 3] > 0) & ~rgot
        if hole.any():
            out = inpaint(out, hole, (under if refill_src is None else refill_src) & refill & ~erase, R=20).astype(float)
    out[keep] = src[keep]
    if post is not None:
        out = post(out, src)
    return out.astype(np.uint8)


def draw_lines(out, src, specs, sample):
    """Redraw Latin text lines the katakana partly hid: specs (text, font, cap height, baseline y,
    right x); each row is coloured with the mean colour of the original text's pixels (sample mask)
    at the same height within its line, anti-aliased over what is below."""
    for text, font, cap, base, right in specs:
        f = ImageFont.truetype(font, 200)
        hb = f.getbbox('H', anchor='ls')
        k = cap / (hb[3] - hb[1])
        l, t, r, b = f.getbbox(text, anchor='ls')
        im = Image.new('L', (r - l + 20, b - t + 20), 0)
        ImageDraw.Draw(im).text((10 - l, 10 - t), text, font=f, fill=255, anchor='ls')
        w, h = round(im.width * k), round(im.height * k)
        a = np.asarray(im.resize((w * 4, h * 4), Image.LANCZOS).resize((w, h), Image.BOX), float) / 255
        x0 = right - round((10 + r - l) * k)
        y0 = base - round((10 - t) * k)
        rows = {}
        for yy in range(h):
            y = y0 + yy
            if not 0 <= y < out.shape[0]:
                continue
            sel = sample[y, max(0, right - 40):right + 1]
            if sel.any():
                rows[y] = src[y, max(0, right - 40):right + 1][sel][:, :3].mean(0)
        for yy in range(h):
            y = y0 + yy
            col = rows.get(y)
            if col is None:
                ks = [k_ for k_ in rows if abs(k_ - y) <= 3]
                if not ks:
                    continue
                col = rows[min(ks, key=lambda k_: abs(k_ - y))]
            for xx in range(w):
                x = x0 + xx
                al = a[yy, xx]
                if al <= 0.05 or not 0 <= x < out.shape[1]:
                    continue
                under_ = out[y, x, :3] if out[y, x, 3] > 0 else np.zeros(3)
                out[y, x, :3] = under_ + (col - under_) * min(1, al)
                out[y, x, 3] = 255
    return out


def ink(img):
    return img[..., 3] > 0


def to_tim(t, rgba):
    im = Image.fromarray(rgba, 'RGBA')
    t.put_indices(tim.match(t, im))


def rgba_of(t):
    return np.asarray(t.image(), dtype=np.uint8).copy()


# ---- per-logo configuration -------------------------------------------------------------
# Each entry: function(img, X, Y, R, G, B, A) -> dict(kana=mask, keep=mask, lines=[...], ...)

def _grid(img):
    H, W = img.shape[:2]
    Y, X = np.mgrid[0:H, 0:W]
    R, G, B, A = (img[..., c].astype(int) for c in range(4))
    return X, Y, R, G, B, A > 0


def cfg_AN(img):
    X, Y, R, G, B, A = _grid(img)
    kana = A & ((Y < 69) | ((X < 40) & (Y < 80)))
    return dict(kana=kana, keep=A & ~kana, lines=[('ANIMAL', (14, 14, 242, 72), 0.0)], halo=4)


def rect(X, Y, x0, y0, x1, y1):
    return (X >= x0) & (X < x1) & (Y >= y0) & (Y < y1)


def cfg_BT(img):
    X, Y, R, G, B, A = _grid(img)
    cup = rect(X, Y, 92, 79, 160, 104) & (((B > R + 40) & (B > 100)) | ((R > G + 60) & (R > 120)))
    tag = A & rect(X, Y, 60, 97, 190, 122)
    keep = cup | tag
    return dict(kana=A & ~keep, keep=keep, lines=[('BEETLE', (40, 14, 216, 74), 0.0, dict(font=BOLD, track=0.14))],
                halo=3, grow=5, nosrc=rect(X, Y, 86, 74, 166, 128))


def cfg_CO(img):
    X, Y, R, G, B, A = _grid(img)
    keep = A & (rect(X, Y, 184, 12, 246, 44) | rect(X, Y, 60, 79, 200, 112))
    return dict(kana=A & ~keep, keep=keep, lines=[('COOL', (34, 26, 174, 72), 0.0, dict(track=0.06))],
                halo=3, grow=8)


def cfg_DY(img):
    X, Y, R, G, B, A = _grid(img)
    keep = A & (rect(X, Y, 84, 71, 166, 96) | (Y >= 94))
    return dict(kana=A & ~keep, keep=keep, lines=[('DINO', (48, 12, 214, 70), 0.25, dict(track=0.08))],
                halo=3, grow=8)


def cfg_MT(img):
    X, Y, R, G, B, A = _grid(img)
    keep = A & ((Y >= 74) | rect(X, Y, 36, 70, 116, 100))
    return dict(kana=A & ~keep, keep=keep, lines=[('METALLIC', (34, 30, 222, 68), 0.0, dict(track=0.06))],
                halo=3, grow=7)


def cfg_WI(img):
    X, Y, R, G, B, A = _grid(img)
    blue = (B > R + 40) | ((R < 120) & (G < 120) & (B > 40))
    yellow = (R > 120) & (G > 120) & (B < 110)
    keep = A & (Y >= 56) & ((X >= 136) | (((X >= 60) & (X < 112)) | (Y >= 70)) & ~blue & (yellow | (Y >= 64)))
    return dict(kana=A & ~keep, keep=keep, lines=[('WING', (22, 10, 232, 52), 0.2, dict(track=0.1))],
                halo=3, grow=6)


def cfg_HU(img):
    X, Y, R, G, B, A = _grid(img)
    keep = A & ((Y >= 76) | (rect(X, Y, 106, 54, 192, 78) & (G > 100) & (R > 60)))
    return dict(kana=A & ~keep, keep=keep, lines=[('HUMAN', (42, 18, 212, 64), 0.0, dict(font=BOLD, track=0.1))],
                halo=3, grow=5, nosrc=rect(X, Y, 100, 50, 200, 80))



def cfg_DT(img):
    X, Y, R, G, B, A = _grid(img)
    cup = A & rect(X, Y, 50, 63, 114, 90) & (R > 120) & (B < 110) & (R > B + 60)
    tag = A & rect(X, Y, 104, 58, 236, 102) & ~((R > 150) & (G > 110) & (B < 90))
    under = cup | tag
    return dict(kana=A & ~under, keep=np.zeros_like(A), under=under,
                lines=[('DIRTY', (16, 10, 204, 56), 0.12, dict(font=BOLD, track=0.1))], halo=3, grow=9,
                nosrc=rect(X, Y, 48, 56, 240, 104))


def cfg_FR(img):
    X, Y, R, G, B, A = _grid(img)
    cup = A & rect(X, Y, 96, 66, 172, 96) & (R > G + 60)
    # the italic serif tagline (COME / TOGETHER / BURNING / DIGIMON's) was partly under the fire
    # glow; it is erased with the katakana and drawn again whole, right edges and rows as before
    tagrect = rect(X, Y, 140, 54, 252, 112)
    tag = A & tagrect & (R > 140) & (G > 110) & (B < R - 50) & (X > 176)
    SERIF = '/usr/share/fonts/truetype/freefont/FreeSerifBoldItalic.ttf'
    specs = [('COME', SERIF, 11, 67, 207), ('TOGETHER', SERIF, 11, 81, 249),
             ('BURNING', SERIF, 11, 95, 233), ("DIGIMON's", SERIF, 11, 109, 237)]
    post = lambda out, src: draw_lines(out, src, specs, tag)
    return dict(kana=A & ~cup, keep=cup, post=post,
                lines=[('FIRE', (16, 12, 146, 92), 0.3, dict(font=BOLD, track=0.12))], halo=4, grow=12,
                nosrc=rect(X, Y, 96, 50, 256, 112))


def cfg_GP(img):
    X, Y, R, G, B, A = _grid(img)
    tag = A & (Y < 15)
    cuprect = rect(X, Y, 60, 55, 194, 98)
    cup = A & cuprect & ((Y >= 72) | ((R > G + 60) & (R > 120)))
    red = (R > G + 60) & (R > 120)
    return dict(kana=A & ~tag & ~cup, keep=tag, under=cup, refill=cuprect, refill_src=cup & ~red,
                lines=[('GRAPPLE', (12, 17, 244, 58), 0.0, dict(track=0.05))], halo=2, grow=3,
                nosrc=cuprect)


def cfg_TW(img):
    X, Y, R, G, B, A = _grid(img)
    blue = (B > R + 40)
    cup = A & rect(X, Y, 146, 32, 216, 60)
    grey = (G > 110) & (B - G < 70)       # pale cyan Latin text (the katakana is deep blue)
    tag = A & rect(X, Y, 146, 58, 224, 94) & grey
    low = A & rect(X, Y, 72, 92, 170, 118) & grey
    bolt = (R > 200) & (G > 200) & (B > 200)
    kana = A & ~cup & ~tag & ~low
    mid = kana & (B > 180) & (G > 60) & (G < 200) & (R < 140)
    return dict(kana=kana, keep=cup | low, under=tag, fill_from=mid, no_bolt=bolt, band=2,
                lines=[('THUNDER', (8, 4, 148, 46), 0.0, dict(track=0.03)),
                       ('WING', (30, 50, 146, 92), 0.0, dict(track=0.08))], halo=5, grow=6,
                nosrc=rect(X, Y, 140, 28, 230, 120) | rect(X, Y, 70, 90, 170, 120))


def cfg_NT(img):
    X, Y, R, G, B, A = _grid(img)
    white = (R > 170) & (G > 170) & (B > 170)
    glow = (G > R + 40) & (G > B + 40)
    text = A & (Y < 66) & (white | glow)
    keep = A & ~text & ((rect(X, Y, 98, 56, 192, 96) & glow) | rect(X, Y, 20, 70, 175, 104))
    keep |= A & rect(X, Y, 98, 58, 192, 96) & glow
    leaves = A & ~text & ~keep
    return dict(kana=text & ~keep, keep=keep, bg=leaves,
                lines=[('NATURE', (26, 18, 232, 60), 0.0, dict(font=REGULAR, track=0.1))], halo=0, grow=3,
                band=3, dscale=False)


_grade_imgs = {}


def cfg_GRADE(img):
    """GRADEA..GRADES share one circuit-board strip; only the tube colour of グレード and the letter
    differ. The katakana is found as the thick part of what differs between the six files."""
    X, Y, R, G, B, A = _grid(img)
    # the files use different CLUTs, so the shared board differs slightly; the tubes differ a lot.
    # The katakana has the same shape in all six: take it from GRADEA (copper, unlike any other).
    ref = _grade_imgs['A']
    big = [np.abs(o.astype(int) - ref.astype(int)).sum(2) >= 60 for k, o in _grade_imgs.items() if k != 'A']
    diff = np.logical_or.reduce(big) & rect(X, Y, 0, 0, 184, 64)
    thick = depth(~(depth(diff) > 2)) <= 3          # opening: drops wire pads and board details
    kana = A & (depth(~thick) <= 1)
    board = A & ~kana & (Y < 64) & ~rect(X, Y, 196, 48, 256, 64)   # not the coloured tab
    return dict(kana=kana, keep=np.zeros_like(A), bg=board, band=8, dscale=True,
                lines=[('GRADE', (12, 5, 176, 59), 0.0, dict(track=0.1))], halo=1, grow=0)


LOGOS = {'AN': cfg_AN, 'BT': cfg_BT, 'CO': cfg_CO, 'DY': cfg_DY, 'MT': cfg_MT, 'WI': cfg_WI, 'HU': cfg_HU,
         'DT': cfg_DT, 'FR': cfg_FR, 'GP': cfg_GP, 'TW': cfg_TW, 'NT': cfg_NT}
for _k in 'ABCDRS':
    LOGOS['GRADE' + _k] = cfg_GRADE


def set_grade_sources(read):
    """read(name) -> TIM bytes; the GRADE configs compare each file with the others."""
    for k in 'ABCDRS':
        _grade_imgs[k] = rgba_of(tim.Tim(bytearray(read('GRADE' + k))))


def build(name, data):
    d = bytearray(data)
    t = tim.Tim(d)
    img = rgba_of(t)
    c = LOGOS[name](img)
    lines = c.pop('lines')
    new = restyle(img, c.pop('kana'), c.pop('keep'), lines, **c)
    to_tim(t, new)
    return bytes(d)


def apply(img):
    files = {}
    set_grade_sources(lambda n: img.read('/STDDAT/GRADE/%s.TIM' % n))
    for n in LOGOS:
        p = '/STDDAT/GRADE/%s.TIM' % n
        files[p] = build(n, img.read(p))
    return files



def preview_masks(name, data, path):
    t = tim.Tim(bytearray(data))
    img = rgba_of(t)
    c = LOGOS[name](img)
    v = img[..., :3].astype(float) * 0.5
    v[c['kana']] = v[c['kana']] * 0.4 + np.array([150, 0, 0])
    v[c['keep']] = v[c['keep']] * 0.4 + np.array([0, 0, 150])
    Image.fromarray(v.astype(np.uint8)).resize((img.shape[1] * 3, img.shape[0] * 3), Image.NEAREST).save(path)


if __name__ == '__main__':
    src, dst = sys.argv[1], sys.argv[2]
    os.makedirs(dst, exist_ok=True)
    names = sys.argv[3:] or list(LOGOS)
    set_grade_sources(lambda n: open(os.path.join(src, n + '.TIM'), 'rb').read())
    for n in names:
        preview_masks(n, open(os.path.join(src, n + '.TIM'), 'rb').read(), os.path.join(dst, n + '_m.png'))
        data = open(os.path.join(src, n + '.TIM'), 'rb').read()
        a = tim.Tim(bytearray(data)).image()
        b = tim.Tim(bytearray(build(n, data))).image()
        s = Image.new('RGBA', (a.width, a.height * 2 + 4), (60, 0, 60, 255))
        for k, im in enumerate((a, b)):
            bgc = Image.new('RGBA', im.size, (40, 0, 40, 255)); bgc.alpha_composite(im)
            s.paste(bgc, (0, k * (a.height + 4)))
        s.resize((s.width * 2, s.height * 2), Image.NEAREST).save(os.path.join(dst, n + '.png'))

