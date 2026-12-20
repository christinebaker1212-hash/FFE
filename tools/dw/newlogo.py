"""The DIGIMON WORLD logo (tools/dw/art/dw_logo.png, supplied by the project owner) and the
helpers that put it into the game's pictures: scaling with premultiplied alpha, alpha
compositing, and rebuilding an 8-bpp TIM's palette so that the background keeps its own
palette entries and indices while the logo gets the freed entries.

Logo geometry (source pixels, 1000 x 310): the letters run from x 93 to 905; the cubes
fill the sides.  The arch: the end letters (the two D's) are 16..292 high, the middle
ones 130..210."""
import os
import numpy as np
from PIL import Image

ART = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'art', 'dw_logo.png')
LETTERS = (93, 905)          # x span of the lettering in the source
_cache = {}


def source():
    if 'src' not in _cache:
        _cache['src'] = np.asarray(Image.open(ART).convert('RGBA'), dtype=float)
    return _cache['src']


def scaled(width, sub=(0.0, 0.0)):
    """The logo scaled so its LETTERS span `width` px, shifted by a sub-pixel offset
    sub=(dx, dy) in output pixels.  Returns float RGBA (premultiplied=False), its size
    and the output position of the source's top-left corner relative to the integer
    origin (always (0,0) + sub)."""
    src = source()
    H, W = src.shape[:2]
    s = width / float(LETTERS[1] - LETTERS[0])
    ow, oh = int(np.ceil(W * s + abs(sub[0]))) + 2, int(np.ceil(H * s + abs(sub[1]))) + 2
    a = src[..., 3:4] / 255.0
    pm = np.concatenate([src[..., :3] * a, src[..., 3:4]], -1)
    out = np.zeros((oh, ow, 4))
    for c in range(4):
        im = _area(pm[..., c], s, ow, oh, sub)
        out[..., c] = np.asarray(im, dtype=float)
    al = np.clip(out[..., 3], 0, 255)
    rgb = np.where(al[..., None] > 0.5, out[..., :3] / np.maximum(al[..., None], 1e-6) * 255.0, 0)
    return np.concatenate([np.clip(rgb, 0, 255), al[..., None]], -1), s


def _area(ch, s, ow, oh, sub):
    """Downscale with a box (area) filter: supersample the source 4x per output pixel."""
    H, W = ch.shape
    k = 4
    ys = (np.arange(oh * k) + 0.5) / k - 1 - sub[1]
    xs = (np.arange(ow * k) + 0.5) / k - 1 - sub[0]
    sy, sx = ys / s, xs / s
    # pre-blur the source to the output footprint (Lanczos to ~k x the output resolution)
    pre = Image.fromarray(ch.astype(np.float32), 'F').resize(
        (max(1, int(round(W * s * k))), max(1, int(round(H * s * k)))), Image.LANCZOS)
    p = np.asarray(pre, dtype=float)
    ph, pw = p.shape
    fy = sy * ph / H - 0.5
    fx = sx * pw / W - 0.5
    y0 = np.floor(fy).astype(int); x0 = np.floor(fx).astype(int)
    wy = fy - y0; wx = fx - x0

    def g(yi, xi):
        ok = (yi[:, None] >= 0) & (yi[:, None] < ph) & (xi[None] >= 0) & (xi[None] < pw)
        v = p[np.clip(yi, 0, ph - 1)][:, np.clip(xi, 0, pw - 1)]
        return np.where(ok, v, 0.0)
    v = (g(y0, x0) * (1 - wy)[:, None] * (1 - wx)[None] + g(y0, x0 + 1) * (1 - wy)[:, None] * wx[None] +
         g(y0 + 1, x0) * wy[:, None] * (1 - wx)[None] + g(y0 + 1, x0 + 1) * wy[:, None] * wx[None])
    return Image.fromarray(v.reshape(oh, k, ow, k).mean((1, 3)).astype(np.float32), 'F')


def place(width, cx, cy, sub=True):
    """Logo with letters `width` px wide, centred (letters' x centre, logo's vertical
    centre) at (cx, cy).  Returns (rgba float, x0, y0) with the integer top-left."""
    src = source()
    s = width / float(LETTERS[1] - LETTERS[0])
    lx = (LETTERS[0] + LETTERS[1]) / 2.0 * s
    ly = src.shape[0] / 2.0 * s
    fx, fy = cx - lx - 1, cy - ly - 1
    ix, iy = int(np.floor(fx)), int(np.floor(fy))
    rgba, _ = scaled(width, (fx - ix, fy - iy) if sub else (0, 0))
    return rgba, ix, iy


PLATE_X = (78, 919)           # the letters' outline: columns with runs >= 150 px tall


def plate():
    """The logo's plate (source resolution, bool): its opaque body (alpha >= 200) between
    the end letters' outer edges (the particles beyond are left out), the gap between the
    two words bridged by a horizontal closing, holes filled."""
    if 'plate' not in _cache:
        from scipy import ndimage as nd
        a = source()[..., 3] >= 200
        a[:, :PLATE_X[0]] = False
        a[:, PLATE_X[1] + 1:] = False
        a = nd.binary_closing(np.pad(a, 40), structure=np.ones((1, 25), bool))[40:-40, 40:-40]
        _cache['plate'] = nd.binary_fill_holes(a)
    return _cache['plate']


def place_plate(width, cx, cy):
    """plate() placed exactly as place(width, cx, cy) places the logo: (coverage 0..1,
    x0, y0)."""
    src = source()
    s = width / float(LETTERS[1] - LETTERS[0])
    lx = (LETTERS[0] + LETTERS[1]) / 2.0 * s
    ly = src.shape[0] / 2.0 * s
    fx, fy = cx - lx - 1, cy - ly - 1
    ix, iy = int(np.floor(fx)), int(np.floor(fy))
    sub = (fx - ix, fy - iy)
    H, W = src.shape[:2]
    ow, oh = int(np.ceil(W * s + abs(sub[0]))) + 2, int(np.ceil(H * s + abs(sub[1]))) + 2
    cov = np.asarray(_area(plate().astype(float), s, ow, oh, sub), dtype=float)
    return np.clip(cov, 0, 1), ix, iy


def composite(dst, rgba, x0, y0):
    """dst: HxWx3 float (modified in place) <- rgba over it at (x0, y0); returns the
    coverage mask (alpha > 0) in dst coordinates."""
    H, W = dst.shape[:2]
    h, w = rgba.shape[:2]
    cov = np.zeros((H, W), bool)
    ya, yb = max(0, y0), min(H, y0 + h)
    xa, xb = max(0, x0), min(W, x0 + w)
    if ya >= yb or xa >= xb:
        return cov
    r = rgba[ya - y0:yb - y0, xa - x0:xb - x0]
    a = r[..., 3:4] / 255.0
    dst[ya:yb, xa:xb] = dst[ya:yb, xa:xb] * (1 - a) + r[..., :3] * a
    cov[ya:yb, xa:xb] = r[..., 3] > 0.5
    return cov


# ---- 8-bpp TIM palette rebuild ---------------------------------------------------------

def _c15(rgb):
    q = np.clip(np.round(np.asarray(rgb, float) * 31 / 255), 0, 31).astype(int)
    return q[..., 0] | q[..., 1] << 5 | q[..., 2] << 10


def _rgb15(c):
    c = np.asarray(c)
    return np.stack([(c & 31), (c >> 5 & 31), (c >> 10 & 31)], -1) * 255 // 31


def repalette(idx, clut, target, region, nfree=96, iters=24, seed=1):
    """idx: HxW old indices; clut: list of 256 PS1 colours; target: HxWx3 float, the new
    picture; region: bool HxW, the pixels that changed (everything else keeps its index).
    Background entries are merged (closest pair first, the rarer one into the other) until
    `nfree` entries are free; the free entries are fitted to the region by k-means with
    the kept entries as fixed centres.  Returns (new idx, new clut)."""
    idx = np.asarray(idx).copy()
    clut = list(clut)
    n = len(clut)
    pal = _rgb15(np.array(clut)).astype(float)
    keep = sorted(set(np.unique(idx[~region]).tolist()))
    cnt = {k: int((idx[~region] == k).sum()) for k in keep}
    stp = {k for k in keep if clut[k] >> 15}
    while n - len(keep) < nfree:
        best = None
        for i, a in enumerate(keep):
            for b in keep[i + 1:]:
                if (a in stp) != (b in stp):
                    continue
                d = ((pal[a] - pal[b]) ** 2).sum() * min(cnt[a], cnt[b])
                if best is None or d < best[0]:
                    best = (d, a, b)
        _, a, b = best
        lo, hi = (a, b) if cnt[a] < cnt[b] else (b, a)
        idx[(idx == lo) & ~region] = hi
        cnt[hi] += cnt.pop(lo)
        keep.remove(lo)
    free = [i for i in range(n) if i not in keep]
    px = target[region].reshape(-1, 3)
    q = _rgb15(_c15(px)).astype(float)
    uq, inv, w = np.unique(q, axis=0, return_inverse=True, return_counts=True)
    inv = inv.reshape(-1)
    fixed = pal[keep]
    rng = np.random.default_rng(seed)
    # k-means++ seeding of the free centres against the fixed ones
    cen = []
    d2 = ((uq[:, None] - fixed[None]) ** 2).sum(-1).min(1) if len(fixed) else np.full(len(uq), 1e9)
    for _ in range(min(len(free), len(uq))):
        p = d2 * w
        if p.sum() <= 0:
            break
        j = rng.choice(len(uq), p=p / p.sum())
        cen.append(uq[j].copy())
        d2 = np.minimum(d2, ((uq - uq[j]) ** 2).sum(-1))
    cen = np.array(cen) if cen else np.zeros((0, 3))
    for _ in range(iters):
        allc = np.vstack([fixed, cen])
        lab = ((uq[:, None] - allc[None]) ** 2).sum(-1).argmin(1)
        for k in range(len(cen)):
            m = lab == len(fixed) + k
            if m.any():
                cen[k] = (uq[m] * w[m, None]).sum(0) / w[m].sum()
    newc = _c15(cen) if len(cen) else np.zeros(0, int)
    for k, e in enumerate(free):
        if k < len(newc):
            c = int(newc[k])
            clut[e] = c if c else 0x8000          # 0x0000 would be transparent
    pal2 = _rgb15(np.array(clut)).astype(float)
    usable = keep + free[:len(newc)]
    allc = pal2[usable]
    lab = ((uq[:, None] - allc[None]) ** 2).sum(-1).argmin(1)
    idx[region] = np.array(usable)[lab[inv]]
    return idx, clut
