"""OP1.STR, the end of the opening movie: the Japanese logo's arrival, redone with the
DIGIMON WORLD logo (newlogo.py).

Measured on the original (frame numbers are the STR's):
  3430..3465  a white glowing outline of the logo's plate shape comes out of the clouds;
  3466..3517  the outline (static, x 85..237, rows 67..110) on black, filled with green
              scrolling code;
  3518..3530  a light streak flashes across (row ~88), the code fades out and the coloured
              logo fades in, washed out, with a white bloom;
  3525..3540  the coloured logo zooms in about (160.5, 93.5): scale (from the width of the
              red DIGIMONWORLD line, checked against its row, which the zoom centre
              predicts within 0.5 px) s = 0.536637 + 0.016823 t + 0.000957 t^2, t = f - 3525
              (residual <= 0.007); the outline stage is the same logo at s = 0.5366;
  3540..3592  the logo holds on black (final: x 17..303, rows 46..123);
  3593..3608  it fades to black.

Every frame is rebuilt from the original frame itself:
  background: the original's logo footprint is filled from the surroundings
    (titlebg.glowfill on a 2x-reduced grid: clouds, the streak and the gradient are
    smooth), so the streak and gradient continue behind the new logo;
  outline stage (to 3529): the old plate is the katakana filled with code; its line is
    crisp (1 px, L ~ 250) along the デ and ルド blocks and the bottom.  Measured on each
    frame: the line (median of its pixels over the background), the glow outside and
    inside (medians per 0.5 px of distance to the nearest line pixel, only where a drawn
    line is the nearest edge, code left out) and the inside's level.  They are drawn as
    one profile of signed distance along the new plate (newlogo.plate(): the letters'
    body without the particles, the two words one shape), whose edge distance is
    sub-pixel, so the line comes out anti-aliased; the green code (ge > 45) is tiled into
    the new inside in 4-px steps (the code's grid), from at most 24 px away, so it
    arrives left to right as in the original;
  colour stage (from 3518): frame ~ a * final + b + k * background * darkness(final),
    with a, b fitted on the final logo's colour classes (k-means on frame 3570) seen
    through the zoom and k (the black plate letting the background through, ~1.5) on the
    black class; the same map recolours the new logo; the bloom outside the original's
    edge is laid outside the new logo's; light in front of the logo (streak, glint) is
    the original's positive residual, smoothed, laid on the new logo;
  hand-over (3518..3529): the colour logo's opacity is how far the original's colours
    have come (chroma of its red text and blue tiles against the final's); the outline
    stage fades by the same amount.
"""
import numpy as np
from scipy import ndimage as nd
import mdec
import newlogo
import titlebg

FRAMES = (3428, 3612)
FINAL = 3570
SIL_REF = 3500
ZC = (160.5, 93.5)           # zoom centre
FIN_C = (160.5, 84.5)        # final logo centre (middle of rows 46..123)
WIDTH = 250.0                # letters' width of the new logo at the final scale
S0 = 0.536637
LAST_OUTLINE = 3529


def scale(f):
    t = min(max(f - 3525, 0), 15)
    return min(1.0, S0 + 0.016823 * t + 0.000957 * t * t)


def centre(s):
    return FIN_C[0], ZC[1] + s * (FIN_C[1] - ZC[1])


def frame_rgb(st, f):
    q, ver, mbs, _ = mdec.parse_frame(st.frame_data(f), st.w, st.h)
    Y, U, V = mdec.decode_yuv(q, ver, mbs, st.w, st.h)
    return mdec.yuv_to_rgb(Y.clip(0, 255), U.clip(0, 255), V.clip(0, 255)).astype(float)


def sdist(mask):
    """signed distance: > 0 outside the mask, <= 0 inside (pixel centres)."""
    return nd.distance_transform_edt(~mask) - nd.distance_transform_edt(mask)


def fill_bg(rgb, hole):
    """smooth fill of `hole` on a 2x-reduced grid, upsampled into the hole."""
    H, W = hole.shape
    sm = rgb.reshape(H // 2, 2, W // 2, 2, 3).mean((1, 3))
    hs = hole.reshape(H // 2, 2, W // 2, 2).any((1, 3))
    hs = nd.binary_dilation(hs)
    f = titlebg.glowfill(sm, hs)
    up = nd.zoom(f, (2, 2, 1), order=1)
    out = rgb.copy()
    out[hole] = np.clip(up[hole], 0, 255)
    return out


def profile(d, val, lo, hi, step=0.5):
    """median of val (N x 3) per distance bin; returns (centres, medians)."""
    c = np.arange(lo, hi + 1e-9, step)
    m = np.zeros((len(c), 3))
    for i, x in enumerate(c):
        sel = np.abs(d - x) <= step / 2
        if sel.sum() >= 3:
            m[i] = np.median(val[sel], 0)
        elif i:
            m[i] = m[i - 1]
    return c, m


def apply_profile(d, c, m):
    return np.stack([np.interp(d, c, m[:, k], left=m[0, k], right=0.0) for k in range(3)], -1)


class Op1Logo:
    def __init__(self, raw):
        self.st = mdec.Str(raw)
        F = frame_rgb(self.st, FINAL)
        self.F = F
        L = F.mean(-1)
        self.Mfin = nd.binary_fill_holes(nd.binary_closing(L > 12, iterations=2))
        S = frame_rgb(self.st, SIL_REF).mean(-1)
        self.Msil = nd.binary_fill_holes(nd.binary_closing(S > 60, iterations=2))
        # the old plate: the katakana filled with code; the デ and ルド blocks and the
        # bottom edge carry a crisp 1-px line (L ~ 250), the middle letters' tops only a
        # soft glow.  Inside: the level-40 contour of the average of 3496..3511 (closed,
        # filled), 5 px outside the line (median over the line's pixels, L >= 190).
        Sa = np.mean([frame_rgb(self.st, f).mean(-1) for f in range(3496, 3512)], 0)
        p = nd.binary_fill_holes(nd.binary_closing(np.pad(Sa >= 40, 10), iterations=2))[10:-10, 10:-10]
        self.d_c = sdist(p) + 5.0
        self.ridge = (Sa >= 190) & (np.abs(self.d_c) <= 3)
        self.d_r = nd.distance_transform_edt(~self.ridge)
        self.plate_old = p
        self.H, self.W = L.shape
        self.cache = {}

    def warp_dist(self, mask, s):
        H, W = mask.shape
        yy, xx = np.mgrid[0:H * 4, 0:W * 4].astype(float)
        yy = (yy + 0.5) / 4 - 0.5; xx = (xx + 0.5) / 4 - 0.5
        qy = ZC[1] + (yy - ZC[1]) / s; qx = ZC[0] + (xx - ZC[0]) / s
        m4 = nd.map_coordinates(mask.astype(float), [qy, qx], order=1, cval=0) >= 0.5
        d4 = nd.distance_transform_edt(~m4) - nd.distance_transform_edt(m4)
        return d4.reshape(H, 4, W, 4).mean((1, 3)) / 4.0

    def code_energy(self, rgb):
        inner = nd.binary_erosion(self.Msil, iterations=3)
        ge = rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2])
        return float(np.clip(ge[inner], 0, None).mean())

    # ---- geometry --------------------------------------------------------------------
    def new_logo(self, s):
        cx, cy = centre(s)
        key = round(s, 4)
        if key not in self.cache:
            rgba, x0, y0 = newlogo.place(WIDTH * s, cx, cy)
            full = np.zeros((self.H, self.W, 4))
            h, w = rgba.shape[:2]
            ya, yb = max(0, y0), min(self.H, y0 + h); xa, xb = max(0, x0), min(self.W, x0 + w)
            full[ya:yb, xa:xb] = rgba[ya - y0:yb - y0, xa - x0:xb - x0]
            body = nd.binary_fill_holes(full[..., 3] >= 200)
            self.cache = {key: (full, body)}
        return self.cache[key]

    def warp_final(self, s):
        """the final frame and its logo mask seen through the zoom at scale s."""
        yy, xx = np.mgrid[0:self.H, 0:self.W].astype(float)
        qy = ZC[1] + (yy - ZC[1]) / s
        qx = ZC[0] + (xx - ZC[0]) / s
        Fw = np.stack([nd.map_coordinates(self.F[..., k], [qy, qx], order=1, cval=0) for k in range(3)], -1)
        Mw = nd.map_coordinates(self.Mfin.astype(float), [qy, qx], order=1, cval=0) >= 0.5
        return Fw, Mw

    # ---- per frame -------------------------------------------------------------------
    def edit(self, f, rgb):
        """rgb: the original frame (float); returns the edited frame and the changed mask.
        Up to LAST_OUTLINE the outline stage (measured on the frame itself, so the code's
        fade-out and the flash follow the original); from 3518 the coloured logo is laid
        over it at the opacity the original's colours have reached (presence), while the
        outline stage fades by the same amount."""
        s = scale(f)
        logo, body = self.new_logo(s)
        outline = f <= LAST_OUTLINE
        colour = f >= 3518
        Fw, Mw = self.warp_final(s) if colour else (None, None)
        hole = np.zeros(body.shape, bool)
        if outline:
            hole |= nd.binary_dilation(self.plate_old, iterations=17)
        if colour:
            hole |= nd.binary_dilation(Mw, iterations=14)
        bg = fill_bg(rgb, hole)
        res = rgb - bg
        out = self.outline_stage(rgb, bg, res, body) if outline else None
        if outline and colour:              # the colour logo's own edge takes over
            out = bg + (out - bg) * (1.0 - self.presence(rgb, s))
        if colour:
            out = self.colour_stage(f, rgb, bg, res, logo, body, Fw, Mw, base=out)
        changed = hole | (logo[..., 3] > 0)
        if outline:
            changed |= self.sil_dist(S0) <= 16
        return np.where(changed[..., None], np.clip(out, 0, 255), rgb), changed

    def sil_dist(self, s):
        """signed distance (< 0 inside) to the edge of the new logo's plate
        (newlogo.plate(): the letters' body without the particles, one shape), sub-pixel:
        its coverage upsampled 4x, traced, averaged back."""
        key = round(s, 4)
        if getattr(self, '_sd_key', None) != key:
            cx, cy = centre(s)
            cov, x0, y0 = newlogo.place_plate(WIDTH * s, cx, cy)
            full = np.zeros((self.H, self.W))
            h, w = cov.shape
            ya, yb = max(0, y0), min(self.H, y0 + h); xa, xb = max(0, x0), min(self.W, x0 + w)
            full[ya:yb, xa:xb] = cov[ya - y0:yb - y0, xa - x0:xb - x0]
            a4 = nd.zoom(full, 4, order=1) >= 0.5
            d4 = nd.distance_transform_edt(~a4) - nd.distance_transform_edt(a4)
            self._sd_key, self._sd = key, d4.reshape(self.H, 4, self.W, 4).mean((1, 3)) / 4.0
        return self._sd

    def outline_stage(self, rgb, bg, res, body, s=S0):
        """The original's outline, measured on this frame and drawn along the new plate:
        its line (the median of the line's pixels over the background), its glow outside
        and inside (medians per 0.5 px of distance to the nearest line pixel, only where
        that line is the nearest edge, code left out) and the level of its inside
        (median, code left out); the green code is tiled into the new inside.  The old
        logo's whole footprint is the smooth fill (bg)."""
        ge = rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2])
        d_r, d_c, ridge = self.d_r, self.d_c, self.ridge
        ins = d_c < 0                          # inside the line
        code_px = ins & (ge > 45)
        near = d_r <= np.abs(d_c) + 2          # the nearest edge is a drawn line
        line = np.median(res[ridge], 0) if ridge.any() else np.zeros(3)
        cs = np.arange(0.5, 14.01, 0.5)

        def prof(sel):
            """(distances, medians) for the bins with enough samples (on a 1-px line the
            half-pixel bins are nearly empty)"""
            xs, ms = [], []
            for x in cs:
                q = sel & (np.abs(d_r - x) <= 0.25)
                if q.sum() >= 20:
                    xs.append(x); ms.append(np.median(res[q], 0))
            return np.array(xs), np.array(ms).reshape(-1, 3)
        xo, mo = prof(near & ~ins)
        mo = mo * np.clip((14 - xo) / 4.0, 0, 1)[:, None]          # tail to 0
        deep = (d_c < -6) & ~code_px
        level = np.median(res[deep], 0) if deep.sum() > 20 else np.zeros(3)
        xi, mi = prof(near & ins & ~code_px & ~ridge)
        # one profile over signed distance: inside glow, the line at 0, outside glow; read
        # at the new edge's sub-pixel distances it is anti-aliased by itself
        X = np.concatenate([-xi[::-1], [0.0], xo, [16.0]])
        M = np.concatenate([mi[::-1], line[None], mo, np.zeros((1, 3))])
        d_new = self.sil_dist(s)
        out = bg.copy()
        for k in range(3):
            out[..., k] += np.interp(d_new, X, M[:, k], left=level[k], right=0.0)
        # the code: the original's, less its inside level, tiled in 4-px steps
        code = np.where(code_px[..., None], np.clip(rgb - (bg + level), 0, None), 0)
        inner_new = d_new <= -2.5
        inner_old = d_c <= -4
        sy, sx = self.code_map(inner_new, inner_old)
        ok = sy >= 0
        out[ok] += code[sy[ok], sx[ok]]
        return out

    def code_map(self, inner_new, inner_old):
        """for each pixel of the new inside, a source pixel of the old inside at a shift
        of whole 4-px steps (nearest first, at most 8 px up/down and 24 px across)."""
        key = inner_new.tobytes()
        if getattr(self, '_cm_key', None) == key:
            return self._cm
        H, W = inner_new.shape
        sy = -np.ones((H, W), int); sx = -np.ones((H, W), int)
        yy, xx = np.mgrid[0:H, 0:W]
        left = inner_new.copy()
        # near shifts only, so the code keeps the original's left-to-right arrival
        shifts = sorted(((dy, dx) for dy in range(-8, 9, 4) for dx in range(-24, 25, 4)),
                        key=lambda t: (t[0] ** 2 + t[1] ** 2))
        for dy, dx in shifts:
            ty, tx = yy + dy, xx + dx
            ok = left & (ty >= 0) & (ty < H) & (tx >= 0) & (tx < W)
            ok[ok] &= inner_old[ty[ok], tx[ok]]
            sy[ok] = ty[ok]; sx[ok] = tx[ok]
            left &= ~ok
            if not left.any():
                break
        self._cm_key, self._cm = key, (sy, sx)
        return sy, sx

    def classes(self):
        """the final logo split into its colour classes (k-means on the final frame's logo
        pixels, edges left out): masks in final-frame coordinates."""
        if not hasattr(self, '_cls'):
            inner = nd.binary_erosion(self.Mfin, iterations=1)
            px = self.F[inner]
            rng = np.random.default_rng(0)
            cen = px[rng.choice(len(px), 7, replace=False)]
            for _ in range(30):
                lab = ((px[:, None] - cen[None]) ** 2).sum(-1).argmin(1)
                cen = np.array([px[lab == k].mean(0) if (lab == k).any() else cen[k] for k in range(len(cen))])
            full = -np.ones(self.Mfin.shape, int); full[inner] = lab
            # a class pixel counts only where its 3x3 neighbourhood is the same class
            # (robust to the zoom's sub-pixel error)
            self._cls = [nd.binary_erosion(full == k) for k in range(len(cen))]
        return self._cls

    def colour_map(self, rgb, bg, s):
        """frame ~ a * final + b + k * background * darkness(final), darkness = 1 - lum/60:
        the logo's colours are opaque, washed towards white early on (b > 0, a < 1) and
        dimmed in the fade-out (a < 1); its black plate lets the background through,
        brightened (k ~ 1.5).  a, b (shared by the channels) are fitted on the colour
        classes' medians, k on the black class."""
        yy, xx = np.mgrid[0:self.H, 0:self.W].astype(float)
        qy = ZC[1] + (yy - ZC[1]) / s
        qx = ZC[0] + (xx - ZC[0]) / s
        X, Y, D = [], [], []
        for m in self.classes():
            mw = nd.map_coordinates(m.astype(float), [qy, qx], order=1, cval=0) >= 0.99
            if mw.sum() < 6:
                continue
            fc = self.F[m].mean(0)
            if fc.mean() < 40:
                D.append((fc, rgb[mw], bg[mw]))
            else:
                X.append(fc); Y.append(np.median(rgb[mw], 0))
        a, b, k = 1.0, 0.0, 0.0
        if len(X) >= 2:
            X = np.concatenate(X); Y = np.concatenate(Y)
            a, b = np.polyfit(X, Y, 1)
        if D:
            fc, px, bb = D[0]
            num = (px - (a * fc + b)).sum(); den = bb.sum()
            k = float(np.clip(num / den, 0, 3)) if den > 50 * len(px) * 0.05 else 0.0
        return float(a), float(b), k

    def presence(self, rgb, s):
        """how far the coloured logo has faded in (0..1): the chroma of its red text and
        blue tiles against the final's (red 188, blue 165)."""
        yy, xx = np.mgrid[0:self.H, 0:self.W].astype(float)
        qy = ZC[1] + (yy - ZC[1]) / s
        qx = ZC[0] + (xx - ZC[0]) / s
        v = []
        for m in self.classes():
            fc = self.F[m].mean(0)
            mw = nd.map_coordinates(m.astype(float), [qy, qx], order=1, cval=0) >= 0.99
            if mw.sum() < 6:
                continue
            px = np.median(rgb[mw], 0)
            if fc[0] > 200 and fc[1] < 60:
                v.append((px[0] - (px[1] + px[2]) / 2) / (fc[0] - (fc[1] + fc[2]) / 2))
            elif fc[2] > 140 and fc[0] < 20:
                v.append((px[2] - px[0]) / (fc[2] - fc[0]))
        return float(np.clip(np.mean(v), 0, 1)) if v else 1.0

    @staticmethod
    def darkness(rgb):
        # only near-black passes the background (the original's grey, lum 150, does not)
        return np.clip(1 - rgb.mean(-1, keepdims=True) / 60.0, 0, 1)

    def colour_stage(self, f, rgb, bg, res, logo, body, Fw, Mw, base=None):
        s = scale(f)
        if f < 3527:                        # washed-out and half hidden: take 3527's map
            if not hasattr(self, 'ab3527'):
                r7 = frame_rgb(self.st, 3527)
                _, m7 = self.warp_final(scale(3527))
                self.ab3527 = self.colour_map(r7, fill_bg(r7, nd.binary_dilation(m7, iterations=14)), scale(3527))
            a, b, k = self.ab3527
        else:
            a, b, k = self.colour_map(rgb, bg, s)
        # bloom outside the original's edge, laid outside the new logo's edge
        d_old = sdist(Mw)
        ring = (d_old > 0) & (d_old <= 14)
        c, m = profile(d_old[ring], res[ring], 0.5, 14)
        m = np.clip(m, 0, None)
        d_new = sdist(body)
        out = bg + np.where((d_new > 0)[..., None], apply_profile(d_new, c, m), 0)
        if base is not None:                # the hand-over: over the outline stage
            out = base
        al = logo[..., 3:4] / 255.0 * (self.presence(rgb, s) if f < 3532 else 1.0)
        L = logo[..., :3]
        out = out * (1 - al) + np.clip(a * L + b + k * bg * self.darkness(L), 0, 255) * al
        # light in front of the logo (the streak, the glint, the white edge glow): the
        # original's positive residual against a * final + b, smoothed (normalised
        # convolution over the original's logo), laid on the new logo where it stands
        yy, xx = np.mgrid[0:self.H, 0:self.W].astype(float)
        qy = ZC[1] + (yy - ZC[1]) / s
        qx = ZC[0] + (xx - ZC[0]) / s
        inner = np.zeros(Mw.shape, bool)       # flat colour areas only (no thin edges)
        for m in self.classes():
            inner |= nd.map_coordinates(m.astype(float), [qy, qx], order=1, cval=0) >= 0.99
        r = np.clip(rgb - (a * Fw + b + k * bg * self.darkness(Fw)), 0, None) * inner[..., None]
        sg = 2.0
        num = np.stack([nd.gaussian_filter(r[..., k], sg) for k in range(3)], -1)
        den = nd.gaussian_filter(inner.astype(float), sg)[..., None]
        lift = np.where(den > 0.05, num / np.maximum(den, 1e-6), 0)
        out = out + lift * al
        return out


def op1_editor(log=None):
    state = {}

    def ed(f, Y, U, V):
        if not FRAMES[0] <= f < FRAMES[1]:
            return set()
        if 'o' not in state:
            state['o'] = Op1Logo(ed.raw)
        rgb = mdec.yuv_to_rgb(Y.clip(0, 255), U.clip(0, 255), V.clip(0, 255)).astype(float)
        new, changed = state['o'].edit(f, rgb)
        if not changed.any():
            return set()
        y2, u2, v2 = mdec.rgb_to_yuv(new)
        H, W = Y.shape
        Y[changed] = y2[changed]
        cc = changed.reshape(H // 2, 2, W // 2, 2).any((1, 3))
        U[cc] = u2[cc]; V[cc] = v2[cc]
        ys, xs = np.nonzero(changed)
        return {(mx, my) for mx in range(xs.min() // 16, xs.max() // 16 + 1)
                for my in range(ys.min() // 16, ys.max() // 16 + 1)}
    return ed
