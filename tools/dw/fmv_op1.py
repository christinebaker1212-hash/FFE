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
  background: the original's logo footprint (dilated 14 px) is filled from the
    surroundings (titlebg.glowfill on a 2x-reduced grid: clouds, the streak and the
    gradient are smooth), so the streak and gradient continue behind the new logo;
  outline stage: the original's glow, as a function of signed distance from its outline
    (median of frame - background per 0.5 px bin), is laid around the new logo's outline;
    the inside keeps the original's darkening (median ratio to the background) and its
    green code, tiled into the new shape in steps of 4 px (the code's text grid);
  colour stage: the original's logo pixels are regressed on the final logo (sampled
    through the zoom) as a * final + b, which carries the washed-out fade-in and the
    fade-out; the same a, b recolour the new logo; the bloom outside the original's edge,
    per distance bin, is laid outside the new logo's edge; the streak crossing in front of
    the logo (row medians of the positive residual) is added on top of it;
  hand-over (3518..3530): the two are mixed by the share of green code left (against its
    level in 3500..3515).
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
        self.H, self.W = L.shape
        g = []
        for f in range(3500, 3516):
            g.append(self.code_energy(frame_rgb(self.st, f)))
        self.g_ref = float(np.mean(g))
        self.cache = {}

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
        """rgb: the original frame (float); returns the edited frame and the changed mask."""
        s = scale(f)
        logo, body = self.new_logo(s)
        sil_w = 0.0
        if f <= 3530:
            g = self.code_energy(rgb)
            sil_w = 1.0 if f < 3518 else float(np.clip(g / self.g_ref, 0, 1))
        col_w = 0.0 if f < 3518 else 1.0 - sil_w
        Fw, Mw = self.warp_final(s) if col_w > 0 else (None, None)
        hole = np.zeros(body.shape, bool)
        if sil_w > 0:
            hole |= nd.binary_dilation(self.Msil, iterations=14)
        if col_w > 0:
            hole |= nd.binary_dilation(Mw, iterations=14)
        bg = fill_bg(rgb, hole)
        out = bg.copy()
        res = rgb - bg
        if sil_w > 0:
            out_s = self.outline_stage(rgb, bg, res, body)
        if col_w > 0:
            out_c = self.colour_stage(f, rgb, bg, res, logo, body, Fw, Mw)
        if sil_w > 0 and col_w > 0:
            out = sil_w * out_s + col_w * out_c
        elif sil_w > 0:
            out = out_s
        else:
            out = out_c
        changed = hole | (logo[..., 3] > 0)
        return np.where(changed[..., None], np.clip(out, 0, 255), rgb), changed

    def outline_stage(self, rgb, bg, res, body):
        d_old = sdist(self.Msil)
        ring = (d_old > -3) & (d_old <= 14)
        c, m = profile(d_old[ring], res[ring], -3, 14)
        d_new = sdist(body)
        out = bg + np.where((d_new > -3)[..., None], apply_profile(d_new, c, m), 0)
        # inside: darkened background + the original's code, tiled into the new shape
        inner_old = nd.binary_erosion(self.Msil, iterations=4)
        ge = rgb[..., 1] - np.maximum(rgb[..., 0], rgb[..., 2])
        plain = inner_old & (ge < 12)
        ratio = np.median(rgb[plain] / np.maximum(bg[plain], 1), 0) if plain.sum() > 20 else np.ones(3)
        code = rgb - bg * ratio
        inner_new = d_new <= -3
        sy, sx = self.code_map(inner_new, inner_old)
        ok = sy >= 0
        out[ok] = bg[ok] * ratio + code[sy[ok], sx[ok]]
        return out

    def code_map(self, inner_new, inner_old):
        """for each pixel of the new inside, a source pixel of the old inside at a shift
        of whole 4-px steps (nearest first)."""
        key = inner_new.tobytes()
        if getattr(self, '_cm_key', None) == key:
            return self._cm
        H, W = inner_new.shape
        sy = -np.ones((H, W), int); sx = -np.ones((H, W), int)
        yy, xx = np.mgrid[0:H, 0:W]
        left = inner_new.copy()
        shifts = sorted(((dy, dx) for dy in range(-40, 41, 4) for dx in range(-160, 161, 4)),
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

    def colour_stage(self, f, rgb, bg, res, logo, body, Fw, Mw):
        inner = nd.binary_erosion(Mw, iterations=2)
        x = Fw[inner].mean(-1); y = rgb[inner].mean(-1)
        if inner.sum() > 50 and x.std() > 5:
            a, b = np.polyfit(x, y, 1)
        else:
            a, b = 1.0, 0.0
        if f < 3527:                        # washed-out and half hidden: take 3527's fit
            if not hasattr(self, 'ab3527'):
                self.ab3527 = self._fit(3527)
            a, b = self.ab3527
        d_old = sdist(Mw)
        ring = (d_old > 0) & (d_old <= 14)
        c, m = profile(d_old[ring], res[ring], 0.5, 14)
        m = np.clip(m, 0, None)
        d_new = sdist(body)
        out = bg + np.where((d_new > 0)[..., None], apply_profile(d_new, c, m), 0)
        al = logo[..., 3:4] / 255.0
        out = out * (1 - al) + np.clip(a * logo[..., :3] + b, 0, 255) * al
        # streak in front: positive residual of the original logo against a*final+b, per row
        r = rgb - (a * Fw + b)
        rows = np.zeros((self.H, 3))
        for yy in range(self.H):
            sel = inner[yy]
            if sel.sum() >= 8:
                rows[yy] = np.clip(np.median(r[yy, sel], 0), 0, None)
        rows = nd.uniform_filter1d(rows, 3, axis=0)
        out = out + rows[:, None, :] * body[..., None]
        return out

    def _fit(self, f):
        rgb = frame_rgb(self.st, f)
        Fw, Mw = self.warp_final(scale(f))
        inner = nd.binary_erosion(Mw, iterations=2)
        a, b = np.polyfit(Fw[inner].mean(-1), rgb[inner].mean(-1), 1)
        return a, b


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
