"""Rebuild the title pictures' backgrounds where the katakana logo stood, so that the
DIGIMON WORLD logo (newlogo.py), whose arch leaves parts of the old plate open, sits on
the real picture and not on a smear.

TITLE256 (start screen): the picture behind the plate is a white glow band (brightest in
the middle rows, grey towards the top), a green perspective grid above it whose bottom
edge is row 53, faint horizontal scan lines, and a green floor glow below.
  - glow: luminance by a biharmonic fill (it continues the glow's rise into the middle),
    colour offsets by an anisotropic harmonic fill (rows keep their own tint, no
    overshoot), both from the 5x5 nan-median of the clean surroundings; grid lines and
    the grid's own rows are left out of the glow's support;
  - scan lines: the residual (picture - glow, clipped to +-14) of the nearest clean pixel
    on the same row is added back;
  - ceiling (rows <= 72): the grid is continued, not copied: its horizontal lines every
    3.5 px as measured on the open rows, every straight line that reaches the plate's
    edge extended along its own slope, all seen through the light, which is a screen
    blend whose red/blue rise ~6-7 levels a row (fitted per column on the open rows),
    plus the open ceiling's own dither; it hands over to the glow fill by row 72.

TITLE2 (title menu): green wireframe lines on black.  The plate becomes black and every
straight line that runs into the plate on one side and out of it on the other (a
contiguous run of at least 8 px of line pixels right at both edges, with the pixels 2 px
to either side mostly empty, so it is a thin line and not the dense mesh) is drawn
through it in the wireframe's green."""
import numpy as np
import scipy.sparse as sp
import scipy.sparse.linalg as spl
from scipy import ndimage as nd


def biharmonic(img, hole):
    """Solve the biharmonic equation in `hole` (img fixed outside).  img HxWxC float."""
    H, W = hole.shape
    ys, xs = np.nonzero(hole)
    n = len(ys)
    id_ = -np.ones((H, W), int); id_[ys, xs] = np.arange(n)
    # 13-point stencil of the bi-Laplacian
    st = [(0, 0, 20), (1, 0, -8), (-1, 0, -8), (0, 1, -8), (0, -1, -8),
          (1, 1, 2), (1, -1, 2), (-1, 1, 2), (-1, -1, 2), (2, 0, 1), (-2, 0, 1), (0, 2, 1), (0, -2, 1)]
    rows, cols, vals = [], [], []
    rhs = np.zeros((n, img.shape[2]))
    for dy, dx, w in st:
        yy = np.clip(ys + dy, 0, H - 1); xx = np.clip(xs + dx, 0, W - 1)
        j = id_[yy, xx]
        inn = j >= 0
        rows += list(np.arange(n)[inn]); cols += list(j[inn]); vals += [w] * int(inn.sum())
        rhs[~inn] -= w * img[yy[~inn], xx[~inn]]
    A = sp.csr_matrix((vals, (rows, cols)), shape=(n, n))
    out = img.copy()
    for c in range(img.shape[2]):
        out[ys, xs, c] = spl.spsolve(A, rhs[:, c])
    return out


def harmonic(img, hole, wy=1.0):
    H, W = hole.shape
    ys, xs = np.nonzero(hole)
    n = len(ys)
    id_ = -np.ones((H, W), int); id_[ys, xs] = np.arange(n)
    rows, cols, vals = list(range(n)), list(range(n)), [2.0 + 2.0 * wy] * n
    rhs = np.zeros((n, img.shape[2]))
    for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
        w = wy if dy else 1.0
        yy = np.clip(ys + dy, 0, H - 1); xx = np.clip(xs + dx, 0, W - 1)
        j = id_[yy, xx]; inn = j >= 0
        rows += list(np.arange(n)[inn]); cols += list(j[inn]); vals += [-w] * int(inn.sum())
        rhs[~inn] += w * img[yy[~inn], xx[~inn]]
    A = sp.csr_matrix((vals, (rows, cols)), shape=(n, n))
    out = img.copy()
    for c in range(img.shape[2]):
        out[ys, xs, c] = spl.spsolve(A, rhs[:, c])
    return out


def glowfill(img, hole):
    """Luminance by the biharmonic fill (continues the glow's rise), colour offsets by
    the harmonic fill (no overshoot, so no false tints)."""
    L = img.mean(-1, keepdims=True)
    Lf = biharmonic(L, hole)
    C = harmonic(img - L, hole, wy=0.08)
    return np.where(hole[..., None], Lf + C, img)


def plate_hole(im, old):
    """The old plate plus its outline: neutral (grey/white/black) pixels within 2 px of it.
    The real gaps between the plate's characters (green grid, white glow) stay."""
    near = nd.binary_dilation(old, iterations=2) & ~old
    sat = im.max(-1) - im.min(-1)
    hole = old.copy()
    for _ in range(3):
        hole |= nd.binary_dilation(hole) & near & (sat < 45)
    return hole


# horizontal grid lines measured on the open ceiling (46, 49-50, 53) continue every 3.5 px
HROWS = (46, 49, 50, 53, 56, 57, 60, 63, 64, 67, 70, 71, 74, 77, 78)
LINE = np.array([8., 247., 49.])     # grid line before the light (90th percentile)
GRID_BG = np.array([0., 8., 0.])     # grid background before the light


def screen(a, b):
    return 255 - (255 - a) * (255 - b) / 255


def ceiling(im, hole, seed=5):
    """TITLE256 ceiling behind the plate: the grid continued under the light.
    Returns (model picture, coverage of grid lines)."""
    H, W = hole.shape
    vis = ~hole
    R, G, B = im[..., 0], im[..., 1], im[..., 2]
    # vertical and slanted lines: straight lines through the open ceiling (rows 28..53, the
    # horizontal-line rows left out) that are on >= 90% of their open samples and on the
    # last three before the plate, i.e. lines that run on behind it
    hl = {29, 32, 34, 35, 39, 42, 43, 46, 47, 49, 50, 52, 53}
    ys = np.array([y for y in range(28, 54) if y not in hl])
    lin = ((G - nd.percentile_filter(G, 20, size=(1, 9))) > 35) & vis
    cand = []
    for xb in np.arange(40, 285, 0.25):
        for k in np.arange(-2.5, 2.51, 0.05):
            xs = np.round(xb + k * (ys - 54)).astype(int)
            if xs.min() < 0 or xs.max() >= W:
                continue
            v = vis[ys, xs]
            if v.sum() < 10:
                continue
            h = lin[ys, xs][v]
            if h.mean() >= 0.9 and h[-3:].all():
                cand.append((h.mean() * v.sum(), xb, k))
    cand.sort(reverse=True)
    lines = []
    for sc, xb, k in cand:
        if all(abs(xb - a) > 1.5 or abs(k - b) > 0.3 for _, a, b in lines):
            lines.append((sc, xb, k))
    cov = np.zeros((H, W))
    for r in HROWS:
        cov[r, :] = 1
    for _, xb, k in lines:
        for y in range(40, 80):
            x = xb + k * (y - 54); i = int(np.floor(x)); f = x - i
            if 0 <= i < W - 1:
                cov[y, i] = max(cov[y, i], 1 - f); cov[y, i + 1] = max(cov[y, i + 1], f)
    # the light: red and blue of the open background rise ~6-7 levels a row towards the
    # plate; per column, the 30th percentile of a 13-px window on rows 42..53, a linear
    # fit (slope 4..7) anchored on the last three open rows, then smoothed across x
    fitr = [y for y in range(42, 54) if y != 48]
    xc = np.arange(W)
    A = {0: np.full(W, np.nan), 2: np.full(W, np.nan)}
    S = {0: np.full(W, np.nan), 2: np.full(W, np.nan)}
    for x in range(40, 285):
        for c, ch in ((0, R), (2, B)):
            pts = []
            for y in fitr:
                v = ch[y, max(0, x - 6):x + 7][vis[y, max(0, x - 6):x + 7]]
                if len(v) > 3:
                    pts.append((y, np.percentile(v, 30)))
            if len(pts) < 4:
                continue
            yv, vv = np.array(pts).T
            b = np.clip(np.polyfit(yv - 53, vv, 1)[0], 4, 7)
            last = np.argsort(yv)[-3:]
            A[c][x] = np.mean(vv[last] - b * (yv[last] - 53)); S[c][x] = b

    def sm(v):
        ok = np.isfinite(v)
        return nd.gaussian_filter1d(np.interp(xc, xc[ok], v[ok]), 6)
    yy = np.arange(H)[:, None]
    lr = np.clip(sm(A[0])[None] + sm(S[0])[None] * (yy - 53), 0, 235)
    lb = np.clip(sm(A[2])[None] + sm(S[2])[None] * (yy - 53), 0, 240)
    light = np.dstack([lr, np.clip(lr + 25, 0, 245), lb])     # open background: G ~ R + 25
    grid = GRID_BG + cov[..., None] * (LINE - GRID_BG)
    model = screen(grid, light)
    # the picture's own fine texture (dither, scan lines): residuals of open background
    # pixels on rows 44..53 within 20 px, added at 60%
    res = np.clip(im - model, -18, 18)
    pm = np.zeros((H, W), bool); pm[44:54, 60:262] = True; pm &= vis & (cov == 0)
    py, px = np.nonzero(pm)
    rng = np.random.default_rng(seed)
    out = model.copy()
    for y, x in zip(*np.nonzero(hole & (yy <= 80) & (xc[None] >= 40) & (xc[None] <= 284))):
        c = np.nonzero(np.abs(px - x) <= 20)[0]
        if len(c) == 0:
            c = np.arange(len(px))
        j = c[rng.integers(len(c))]
        out[y, x] = np.clip(model[y, x] + 0.6 * res[py[j], px[j]], 0, 255)
    return out, cov


def glow_grid(im, old):
    """TITLE256: im HxWx3 float, old: mask of the old logo.  Returns the rebuilt picture."""
    H, W = old.shape
    hole = plate_hole(im, old)
    yy, xx = np.mgrid[0:H, 0:W]
    gr = im[..., 1] - np.maximum(im[..., 0], im[..., 2])
    unknown = hole | nd.binary_dilation(gr > 25, iterations=1) & (yy < 60) & (yy >= 30)
    nan = np.where(unknown[..., None], np.nan, im)
    y0, y1 = 24, 140
    import warnings
    with warnings.catch_warnings():
        warnings.simplefilter('ignore', RuntimeWarning)
        med = np.stack([nd.generic_filter(nan[y0:y1, :, c], np.nanmedian, size=5, mode='nearest')
                        for c in range(3)], -1)
    src = im.copy()
    src[y0:y1] = np.where(np.isnan(med), 0, med)
    solve = nd.binary_dilation(unknown, iterations=1)
    G = glowfill(src, solve)
    out = im.copy()
    res = np.clip(im - np.where(solve[..., None], G, src), -14, 14)
    out[hole] = G[hole]
    for y in range(H):
        for x in np.nonzero(hole[y])[0]:
            for dx in range(1, 60):
                s = next((s for s in (x - dx, x + dx) if 0 <= s < W and not hole[y, s] and not unknown[y, s]), None)
                if s is not None:
                    out[y, x] += res[y, s]
                    break
    # the ceiling: the grid continued under the light, handing over to the glow by row 72
    ceil, _ = ceiling(im, hole)
    w = np.clip((72 - yy) / 10.0, 0, 1)[..., None] * ((xx >= 40) & (xx <= 284))[..., None]
    out[hole] = (w * ceil + (1 - w) * out)[hole]
    return out, hole


def wire_mask(img, region):
    """TITLE2: the old logo = blue fill and red text, grown through neutral pixels (white
    ring, grey bevel, dark shadow; the wireframe is pure green and stays out)."""
    from title import fill_holes
    R, G, B = (img[..., c].astype(int) for c in range(3))
    H, W = R.shape
    Y, X = np.mgrid[0:H, 0:W]
    x0, y0, x1, y1 = region
    inr = (X >= x0) & (X < x1) & (Y >= y0) & (Y < y1)
    fill = (B > R + 40) & (B > 90) & inr
    red = (R > G + 60) & (R > B + 30) & inr
    mx = np.maximum(np.maximum(R, G), B); mn = np.minimum(np.minimum(R, G), B)
    neutral = (mx - mn < 48) & inr
    grow = fill_holes(fill | red)
    for _ in range(4):
        grow |= nd.binary_dilation(grow) & neutral
    old = fill_holes(grow)
    near = nd.binary_dilation(old, iterations=3)
    old |= near & (mx - mn < 48) & (R + G + B >= 30)
    old |= near & (R > G + 30) & (R > B + 20)       # anti-aliasing of the red text
    return old


def wire_lines(img, old, min_run=8, min_score=15):
    R, G, B = (img[..., c].astype(int) for c in range(3))
    H, W = old.shape
    line = (G > R + 50) & (G > B + 50) & ~old
    ys, xs = np.nonzero(old)
    cy, cx = ys.mean(), xs.mean()

    def hit(px, py):
        out = np.zeros(len(px), bool)
        for ox in (-0.5, 0, 0.5):
            for oy in (-0.5, 0, 0.5):
                qx = np.round(px + ox).astype(int); qy = np.round(py + oy).astype(int)
                ok = (qx >= 0) & (qx < W) & (qy >= 0) & (qy < H)
                out[ok] |= line[qy[ok], qx[ok]]
        return out

    found = []
    tt = np.arange(-220, 220, 0.5)
    for th in np.deg2rad(np.arange(0, 180, 0.5)):
        c, s = np.cos(th), np.sin(th)
        for r0 in np.arange(-130, 130, 0.5):
            px = cx + r0 * c - tt * s; py = cy + r0 * s + tt * c
            ok = (px >= 0) & (px < W - 0.5) & (py >= 0) & (py < H - 0.5)
            ins = np.zeros(len(tt), bool)
            ins[ok] = old[np.round(py[ok]).astype(int), np.round(px[ok]).astype(int)]
            if not ins.any():
                continue
            ta, tb = tt[ins].min(), tt[ins].max()
            sa = np.arange(ta - 1, ta - 13, -1.0); sb = np.arange(tb + 1, tb + 13, 1.0)
            ha = hit(cx + r0 * c - sa * s, cy + r0 * s + sa * c)
            hb = hit(cx + r0 * c - sb * s, cy + r0 * s + sb * c)
            ra = len(ha) if ha.all() else int(np.argmin(ha))
            rb = len(hb) if hb.all() else int(np.argmin(hb))
            if ra < min_run or rb < min_run:
                continue
            emp = []
            for sx_ in (sa[:ra], sb[:rb]):
                for off in (-2.0, 2.0):
                    qx = np.round(cx + (r0 + off) * c - sx_ * s).astype(int)
                    qy = np.round(cy + (r0 + off) * s + sx_ * c).astype(int)
                    ok2 = (qx >= 0) & (qx < W) & (qy >= 0) & (qy < H)
                    emp.append(line[qy[ok2], qx[ok2]].mean() if ok2.any() else 0)
            if max(emp[0], emp[1]) < 0.5 and max(emp[2], emp[3]) < 0.5:
                found.append((ra + rb - sum(emp) * 6, th, r0, ta, tb))
    found.sort(key=lambda f: -f[0])
    keep = []
    for f in found:
        if all(abs(f[1] - k[1]) > np.deg2rad(5) or abs(f[2] - k[2]) > 2.5 for k in keep):
            keep.append(f)
    return [k for k in keep if k[0] >= min_score], (cx, cy), np.median(img[line][:, :3], 0)


def wireframe(im, old):
    """TITLE2: im HxWx3 float.  Returns the rebuilt picture and the changed mask."""
    H, W = old.shape
    lines, (cx, cy), col = wire_lines(im, old)
    out = im.copy()
    out[old] = 0
    for _, th, r0, ta, tb in lines:
        c, s = np.cos(th), np.sin(th)
        for t in np.arange(ta - 1, tb + 1, 0.25):
            x = int(round(cx + r0 * c - t * s)); y = int(round(cy + r0 * s + t * c))
            if 0 <= x < W and 0 <= y < H and old[y, x]:
                out[y, x] = col
    return out, old
