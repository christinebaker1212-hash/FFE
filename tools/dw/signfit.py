"""Measuring tool for map-sign redraws (development only; needs scipy).

For a sign we measure the plane it sits on twice, independently:
  1. the surface's own edges (panel / board / cloth borders), fitted as lines;
  2. the Japanese lettering's supporting lines (the line touching the glyph tops from
     above and the one touching the glyph bottoms from below).
Both must agree on the perspective (the top and bottom lines of each pair converge
toward the same side at similar rates).  The quad from (2), closed by the surface's
side edges from (1), is what mapsigns uses as the target of the English text block, via
a full homography.  overlay() draws every fitted line and the projected design grid on
an enlarged crop of the original so the fit can be checked by eye before painting.

    python3 signfit.py JPDIR NAME [atlas K] x0 y0 x1 y1 OUT
"""
import numpy as np


def fit_line(pts):
    """Total-least-squares line through points (x, y); returns (point, unit direction)."""
    p = np.asarray(pts, float)
    c = p.mean(0)
    _, _, vt = np.linalg.svd(p - c)
    d = vt[0]
    if d[0] < 0:
        d = -d
    return c, d


def robust_line(pts, iters=3, tol=1.0):
    pts = np.asarray(pts, float)
    keep = np.ones(len(pts), bool)
    for _ in range(iters):
        c, d = fit_line(pts[keep])
        n = np.array([-d[1], d[0]])
        r = np.abs((pts - c) @ n)
        new = r <= max(tol, np.percentile(r, 80))
        if new.sum() < 2 or (new == keep).all():
            break
        keep = new
    return fit_line(pts[keep])


def y_at(line, x):
    c, d = line
    return c[1] + (x - c[0]) * d[1] / d[0]


def x_at(line, y):
    c, d = line
    return c[0] + (y - c[1]) * d[0] / d[1]


def edge_points(mask, side, lo, hi):
    """First mask pixel from the given side ('top', 'bottom', 'left', 'right') along
    each column (top/bottom) or row (left/right) in [lo, hi)."""
    pts = []
    for k in range(lo, hi):
        v = mask[:, k] if side in ('top', 'bottom') else mask[k, :]
        idx = np.nonzero(v)[0]
        if not len(idx):
            continue
        j = idx[0] if side in ('top', 'left') else idx[-1]
        pts.append((k, j) if side in ('top', 'bottom') else (j, k))
    return pts


def glyphs(ink, merge=2):
    """Glyph boxes: connected ink components after dilation by `merge` px."""
    from scipy import ndimage as nd
    lab, n = nd.label(nd.binary_dilation(ink, iterations=merge) if merge > 0 else ink)
    out = []
    for s in nd.find_objects(lab):
        sub = ink[s]
        ys, xs = np.nonzero(sub)
        if len(ys) < 6:
            continue
        out.append(np.stack([xs + s[1].start, ys + s[0].start], 1))
    return out


def supporting_line(points, below=True):
    """Line through two of the points with all others on one side (below=True: the
    line lies above all points, i.e. touches the tops), minimising the summed gap."""
    p = np.asarray(points, float)
    best = None
    for i in range(len(p)):
        for j in range(i + 1, len(p)):
            if abs(p[j, 0] - p[i, 0]) < 4:
                continue
            k = (p[j, 1] - p[i, 1]) / (p[j, 0] - p[i, 0])
            yl = p[i, 1] + k * (p[:, 0] - p[i, 0])
            gap = (p[:, 1] - yl) if below else (yl - p[:, 1])
            if (gap < -0.6).any():
                continue
            s = gap.sum()
            if best is None or s < best[0]:
                best = (s, i, j)
    _, i, j = best
    return fit_line(p[[i, j]])


def glyph_band(ink, merge=2, binw=6):
    """Top and bottom supporting lines of the lettering (the lines touching it from above
    and from below), from the extreme pixels of each binw-wide column bin of each glyph,
    plus the glyph pixel lists."""
    gs = glyphs(ink, merge)
    tops, bots = [], []
    for g in gs:
        for b0 in range(g[:, 0].min(), g[:, 0].max() + 1, binw):
            q = g[(g[:, 0] >= b0) & (g[:, 0] < b0 + binw)]
            if not len(q):
                continue
            tops.append(q[q[:, 1] == q[:, 1].min()].mean(0))
            bots.append(q[q[:, 1] == q[:, 1].max()].mean(0))
    return supporting_line(tops, True), supporting_line(bots, False), gs


def intersect(l1, l2):
    (c1, d1), (c2, d2) = l1, l2
    A = np.array([d1, -d2]).T
    t = np.linalg.solve(A, c2 - c1)
    return c1 + t[0] * d1


def quad(top, bottom, left, right):
    """Corners TL, TR, BR, BL of the quad bounded by four lines."""
    return np.array([intersect(top, left), intersect(top, right),
                     intersect(bottom, right), intersect(bottom, left)])


def homography(src, dst):
    """3x3 H with dst ~ H @ src for 4 point pairs."""
    A = []
    for (x, y), (u, v) in zip(src, dst):
        A.append([x, y, 1, 0, 0, 0, -u * x, -u * y, -u])
        A.append([0, 0, 0, x, y, 1, -v * x, -v * y, -v])
    _, _, vt = np.linalg.svd(np.array(A, float))
    H = vt[-1].reshape(3, 3)
    return H / H[2, 2]


def overlay(rgb, lines, quads=(), grid=None, scale=4, path=None, pts=()):
    """Enlarged crop with fitted lines (red), quads (green) and an optional projected
    design grid (cyan: (H, w, h, step))."""
    from PIL import Image, ImageDraw
    h, w = rgb.shape[:2]
    im = Image.fromarray(np.clip(rgb, 0, 255).astype(np.uint8)).resize((w * scale, h * scale), Image.NEAREST)
    d = ImageDraw.Draw(im)
    S = lambda p: (p[0] * scale + scale / 2, p[1] * scale + scale / 2)
    for ln in lines:
        c, dd = ln
        a, b = c - dd * 400, c + dd * 400
        d.line([S(a), S(b)], fill=(255, 40, 40), width=1)
    for q in quads:
        d.line([S(p) for p in list(q) + [q[0]]], fill=(40, 255, 40), width=1)
    if grid is not None:
        H, gw, gh, step = grid
        P = lambda x, y: (lambda v: v[:2] / v[2])(H @ np.array([x, y, 1.0]))
        for x in np.arange(0, gw + 0.01, step):
            d.line([S(P(x, 0)), S(P(x, gh))], fill=(0, 220, 255), width=1)
        for y in np.arange(0, gh + 0.01, step):
            d.line([S(P(0, y)), S(P(gw, y))], fill=(0, 220, 255), width=1)
    for p in pts:
        x, y = S(p); d.ellipse([x - 2, y - 2, x + 2, y + 2], fill=(255, 255, 0))
    if path:
        im.save(path)
    return im


def describe(name, top, bot):
    """Print the slopes; for a plane in perspective the two lines converge."""
    st = top[1][1] / top[1][0]; sb = bot[1][1] / bot[1][0]
    print('%s: top slope %+.4f  bottom slope %+.4f  (difference %+.4f)' % (name, st, sb, sb - st))
