"""Painting English signs into the 8-bpp stage backgrounds.

The stage pictures are painted art with a 256-colour palette, so lettering
is removed by repainting its pixels from the surface around it (a smooth
least-squares fit of the surface colour plus the surface's own grain), and
new lettering is composited in RGB (anti-aliased, optionally with a darker
rim) and mapped back to the nearest palette colour. Occluding art (trees,
wires in front of a sign) is protected by the `allowed` test.
"""
import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

S = 4


class Painter:
    def __init__(self, c):
        self.c = c
        self.opaque_ix = [i for i in range(len(c.raw)) if c.raw[i] != 0]
        self.P = np.array([c.pal[i] for i in self.opaque_ix], float)
        self.cache = {}

    # --- pixels -----------------------------------------------------------
    def rgb(self, x, y):
        return self.c.pal[self.c.get(x, y)]

    def opaque(self, x, y):
        return 0 <= x < self.c.w and 0 <= y < self.c.h and self.c.raw[self.c.get(x, y)] != 0

    def index(self, rgb):
        key = tuple(int(round(v)) for v in rgb)
        if key not in self.cache:
            d = ((self.P - np.array(key, float)) ** 2).sum(1)
            self.cache[key] = self.opaque_ix[int(d.argmin())]
        return self.cache[key]

    def put(self, x, y, rgb):
        self.c.set(x, y, self.index(rgb))

    # --- removing lettering -------------------------------------------------
    def inpaint(self, holes, samples, deg=2, seed=1, grain=1.0):
        """Repaint holes from a degree-`deg` polynomial fit of the sample
        pixels' colours, plus residual grain drawn from the samples. Samples
        may lie inside the holes (to resurface a whole panel)."""
        holes = sorted(set(holes))
        samples = sorted(set(samples))
        if not holes:
            return
        xs = np.array([p[0] for p in samples], float)
        ys = np.array([p[1] for p in samples], float)
        mx, my = xs.mean(), ys.mean()
        sc = max(xs.std(), ys.std(), 1.0)

        def basis(x, y):
            u, v = (x - mx) / sc, (y - my) / sc
            return np.stack([u ** i * v ** j for i in range(deg + 1)
                             for j in range(deg + 1 - i)], -1)
        A = basis(xs, ys)
        Y = np.array([self.rgb(*p) for p in samples], float)
        coef, *_ = np.linalg.lstsq(A, Y, rcond=None)
        res = Y - A @ coef
        res = res[np.abs(res).max(1) < 3 * np.abs(res).mean() + 1]   # no screws, specks
        rng = np.random.default_rng(seed)
        hx = np.array([p[0] for p in holes], float)
        hy = np.array([p[1] for p in holes], float)
        fit = basis(hx, hy) @ coef
        pick = res[rng.integers(0, len(res), len(holes))] * grain
        for (x, y), v in zip(holes, fit + pick):
            self.put(x, y, np.clip(v, 0, 255))

    def diffuse(self, holes, source, iters=300, seed=1, grain=0.6, reach=4):
        """Repaint holes by harmonic fill: each hole pixel becomes the mean of
        its 4 neighbours that are holes or `source` pixels (other neighbours,
        e.g. dark poles in front of a sign, give no colour). Grain is taken
        from source pixels within `reach` of each hole."""
        holes = set(holes)
        if not holes:
            return
        val = {}
        for q in holes:
            val[q] = np.zeros(3)
        src = {q: np.array(self.rgb(*q), float) for q in source if q not in holes}
        nb = {}
        for (x, y) in holes:
            nb[(x, y)] = [n for n in ((x - 1, y), (x + 1, y), (x, y - 1), (x, y + 1))
                          if n in holes or n in src]
        # start from the mean of the nearest source pixels
        mean = np.mean(list(src.values()), 0) if src else np.zeros(3)
        for q in holes:
            val[q] = mean.copy()
        for _ in range(iters):
            new = {}
            for q in holes:
                ns = nb[q]
                if ns:
                    new[q] = sum(val[n] if n in holes else src[n] for n in ns) / len(ns)
                else:
                    new[q] = val[q]
            val = new
        rng = np.random.default_rng(seed)
        for (x, y) in sorted(holes):
            near = [src[(x + dx, y + dy)] for dx in range(-reach, reach + 1)
                    for dy in range(-reach, reach + 1) if (x + dx, y + dy) in src]
            g = 0
            if len(near) > 3:
                near = np.array(near)
                g = (near[rng.integers(len(near))] - near.mean(0)) * grain
            self.put(x, y, np.clip(val[(x, y)] + g, 0, 255))

    # --- new lettering ---------------------------------------------------------
    def text(self, s, font, size, centre, ink, rim=None, rim_w=1.0, sx=1.0,
             angle=0.0, shear=0.0, allowed=None, rough=0.0, seed=1, grad=None,
             max_w=None, max_h=None, spacing=0, rise=0.0):
        """Draw s centred on centre=(x, y). ink: RGB, or (top RGB, bottom RGB)
        for a vertical gradient. rim: RGB of an outline rim_w pixels wide.
        angle: degrees anticlockwise; shear: horizontal slant (x += shear*y);
        rise: baseline slope with upright verticals (y -= rise*x), the look of
        a sign seen at an angle.
        Returns the 1x bbox of the drawn pixels."""
        cov, rimcov = self.render(s, font, size, sx, angle, shear, rim, rim_w, rough, seed,
                                  spacing, rise)
        h, w = cov.shape
        if max_w is not None and w > max_w or max_h is not None and h > max_h:
            raise ValueError('sign text %r is %dx%d, room %sx%s' % (s, w, h, max_w, max_h))
        ox = int(round(centre[0] - w / 2))
        oy = int(round(centre[1] - h / 2))
        if isinstance(ink[0], (tuple, list)):
            top, bot = np.array(ink[0], float), np.array(ink[1], float)
        else:
            top = bot = np.array(ink, float)
        rows = np.nonzero(cov.max(1) > 0)[0]
        r0, r1 = (rows[0], rows[-1]) if len(rows) else (0, 1)
        for j in range(h):
            t = 0 if r1 == r0 else min(1, max(0, (j - r0) / (r1 - r0)))
            inkc = top * (1 - t) + bot * t
            for i in range(w):
                a = cov[j, i]
                r = rimcov[j, i] if rimcov is not None else 0
                if a < 0.04 and r < 0.04:
                    continue
                x, y = ox + i, oy + j
                if not self.opaque(x, y) or (allowed and not allowed(x, y)):
                    continue
                v = np.array(self.rgb(x, y), float)
                if r > 0:
                    v = v * (1 - r) + np.array(rim, float) * r
                v = v * (1 - a) + inkc * a
                self.put(x, y, v)
        return (ox, oy, ox + w, oy + h)

    @staticmethod
    def render(s, font, size, sx=1.0, angle=0.0, shear=0.0, rim=None, rim_w=1.0,
               rough=0.0, seed=1, spacing=0, rise=0.0):
        if font.endswith('.png'):               # a ready drawing: size = its height
            im = Image.open(font).convert('L')
            im = im.resize((round(im.size[0] * size * S / im.size[1]), size * S), Image.LANCZOS)
            return Painter._finish(im, sx, angle, shear, rim, rim_w, rough, seed, rise)
        f = ImageFont.truetype(font, size * S)
        lines = s.split('\n')
        lh = int(size * S * 1.15)
        W = max(int(f.getlength(t)) + spacing * S * len(t) for t in lines) + 16 * S
        im = Image.new('L', (W, lh * len(lines) + 16 * S), 0)
        d = ImageDraw.Draw(im)
        for k, t in enumerate(lines):
            tw = f.getlength(t) + spacing * S * (len(t) - 1)
            x = 8 * S + (W - 16 * S - tw) / 2
            for ch in t:
                d.text((x, 8 * S + k * lh), ch, font=f, fill=255)
                x += f.getlength(ch) + spacing * S
        return Painter._finish(im, sx, angle, shear, rim, rim_w, rough, seed, rise)

    @staticmethod
    def _finish(im, sx, angle, shear, rim, rim_w, rough, seed, rise):
        im = im.crop(im.getbbox())
        if sx != 1.0:
            im = im.resize((max(1, int(im.size[0] * sx)), im.size[1]), Image.LANCZOS)
        pad = 6 * S
        big = Image.new('L', (im.size[0] + 2 * pad, im.size[1] + 2 * pad), 0)
        big.paste(im, (pad, pad))
        if shear:
            big = big.transform(big.size, Image.AFFINE, (1, -shear, shear * big.size[1] / 2, 0, 1, 0),
                                Image.BICUBIC)
        if angle:
            big = big.rotate(angle, Image.BICUBIC, expand=True)
        if rise:
            W, H = big.size
            k = abs(rise)
            f = -W * k if rise > 0 else 0.0
            d = rise
            big = big.transform((W, H + int(W * k) + 1), Image.AFFINE, (1, 0, 0, d, 1, f),
                                Image.BICUBIC)
        a = np.asarray(big, float) / 255
        if rough:
            rng = np.random.default_rng(seed)
            sm = rng.random((a.shape[0] // (2 * S) + 2, a.shape[1] // (2 * S) + 2))
            n = np.asarray(Image.fromarray((sm * 255).astype(np.uint8)).resize(
                (a.shape[1], a.shape[0]), Image.BICUBIC), float) / 255 - 0.5
            bl = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).filter(
                ImageFilter.GaussianBlur(S / 2)), float) / 255
            a = np.clip((bl + rough * n - 0.5) * 4 + 0.5, 0, 1)
        img = Image.fromarray((a * 255).astype(np.uint8))
        rimg = None
        if rim is not None:
            k = int(round(rim_w * S)) * 2 + 1
            rimg = img.filter(ImageFilter.MaxFilter(k))
        bb = (rimg or img).getbbox()
        img = img.crop(bb)
        w, h = (img.size[0] + S - 1) // S, (img.size[1] + S - 1) // S

        def down(m):
            b = Image.new('L', (w * S, h * S), 0)
            b.paste(m, (0, 0))
            return np.asarray(b.resize((w, h), Image.BOX), float) / 255
        cov = down(img)
        rimcov = down(rimg.crop(bb)) if rimg is not None else None
        return cov, rimcov


def disc_pixels(cx, cy, r):
    return [(x, y) for y in range(int(cy - r), int(cy + r) + 2)
            for x in range(int(cx - r), int(cx + r) + 2)
            if (x - cx) ** 2 + (y - cy) ** 2 <= r * r]


def dilate(pts, n=1):
    s = set(pts)
    for _ in range(n):
        s |= {(x + dx, y + dy) for (x, y) in s for dx in (-1, 0, 1) for dy in (-1, 0, 1)}
    return s


def follow(thumb, before, after, scale, origin, min_delta=6):
    """Carry an edit of a big picture over to its thumbnail: thumb shows
    the big picture scaled by scale=(sx, sy) from origin=(x, y) (found by
    fitting). The box-filtered difference between the edited and original
    big pictures marks what changed; there the thumbnail takes the
    box-filtered edited picture, and everywhere else it keeps its own
    retouching."""
    sx, sy = scale
    x, y = origin
    box = (x, y, x + thumb.w / sx, y + thumb.h / sy)
    b = np.asarray(before.image().resize((thumb.w, thumb.h), Image.BOX, box=box), float)
    a = np.asarray(after.image().resize((thumb.w, thumb.h), Image.BOX, box=box), float)
    d = a - b
    p = Painter(thumb)
    for j in range(thumb.h):
        for i in range(thumb.w):
            if np.abs(d[j, i]).max() >= min_delta and p.opaque(i, j):
                p.put(i, j, a[j, i])
