"""OP2.STR (the second opening): burned-in Japanese.

1. Elevator buttons, frames 1..47: 閉 (close, pressed by a finger) and 開 (open).
   The camera is static.  Each kanji was located by fitting the IPA Gothic glyph with a
   free affine transform to the frame's dark-stroke map (correlation 0.87..0.94):
     閉: centre (133.76, 81.68), A = [[21.65, 0.63], [0.82, 31.37]] px per em
         (the face is turned away: 0.69 horizontal foreshortening)
     開: centre (266.98, 88.73), A = [[42.19, -1.28], [2.02, 41.88]] (nearly frontal,
         tilted 2.7 degrees)
   閉 stays put until the finger covers it (a translation search on the visible strokes
   finds no shift through frame 27); it goes in by 0.25, 1 and 2 px in frames 28..30
   (PRESS, fitted on the visible face against the untouched picture) and from 31 none
   of it shows (the dark line along the fingertip from there on is the finger's own
   edge: it follows the finger, not the button).
   Each glyph is erased by a harmonic (Laplace) fill of its strokes from the surrounding
   face, solved through the finger so the finger never bleeds in; the English is drawn
   in the same em frame, so it takes the button's perspective, as a multiplicative
   darkening with the original ink/face ratio measured per channel, and the finger
   (skin: R - B) stays in front.  Lettering: the credits' face, Liberation Sans Bold at
   73% width, cap height 0.32 em on both buttons (CLOSE is 1.1 em wide, inside the face).

2. Mom's note, frames 1257..1373 (see the section below): すこし遅くなります。/ 冷蔵庫に
   プリンが / 入ってます。/ おやつに食べてね。/ P.S. / おやつの前には / 手を洗うこと /
   ママより, rewritten in the paper's plane as handwriting.
"""
import json, os
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy import ndimage as nd

import mdec
import fmv

IPAG = '/usr/share/fonts/opentype/ipafont-gothic/ipag.ttf'
EM = 192                       # em raster resolution
PAD = 1                        # em canvas covers [-PAD, 1 + PAD]

BUTTONS = [
    # kanji, english, pose (cx, cy, a, b, c, d), roi (x0, y0, x1, y1), last frame
    ('閉', 'CLOSE', (133.764, 81.676, 21.647, 0.631, 0.824, 31.366), (108, 54, 166, 112), 30),
    ('開', 'OPEN', (266.98, 88.733, 42.193, -1.281, 2.022, 41.878), (228, 50, 308, 128), 47),
]
PRESS = {28: (0.25, 0.0), 29: (1.0, 0.0), 30: (2.0, 0.0)}   # 閉 going in (fitted)
CAP = 0.32                     # cap height, em
SX = 0.73                      # horizontal scale (as the credits roll)
INK_CY = 0.52                  # the kanji's ink centre, em


def _em_canvas():
    n = EM * (1 + 2 * PAD)
    return n, np.zeros((n, n))


def kanji_em(ch):
    n, _ = _em_canvas()
    im = Image.new('L', (n, n))
    ImageDraw.Draw(im).text((PAD * EM, PAD * EM), ch, font=ImageFont.truetype(IPAG, EM), fill=255)
    return np.asarray(im, float) / 255


def text_em(text):
    """English in em space: cap height CAP, centred on the kanji's ink centre."""
    n, _ = _em_canvas()
    hs = 4
    f0 = ImageFont.truetype(fmv.CREDIT_FONT, 1000)
    _, t0, _, b0 = f0.getbbox('H')
    f = ImageFont.truetype(fmv.CREDIT_FONT, int(round(1000 * CAP * EM * hs / (b0 - t0))))
    l, t, r, b = f.getbbox(text)
    _, ht, _, hb = f.getbbox('H')
    im = Image.new('L', (r - l + 8, f.size * 2))
    ImageDraw.Draw(im).text((4 - l, 0), text, font=f, fill=255)
    im = im.resize((max(1, int(round(im.width * SX / hs))), max(1, int(round(im.height / hs)))), Image.LANCZOS)
    a = np.asarray(im, float) / 255
    cap_top, cap_bot = ht / hs, hb / hs
    w = (r - l) * SX / hs
    out = np.zeros((n, n))
    x0 = int(round((PAD + 0.5) * EM - w / 2 - 4 * SX / hs))
    y0 = int(round((PAD + INK_CY) * EM - (cap_top + cap_bot) / 2))
    h_, w_ = a.shape
    out[y0:y0 + h_, x0:x0 + w_] = a[:n - y0, :n - x0]
    return out, w / EM


def warp(G, p, roi, ss=3):
    """coverage of em-space raster G seen through pose p, over the frame box roi."""
    cx, cy, a, b, c, d = p
    Ai = np.linalg.inv(np.array([[a, b], [c, d]]))
    x0, y0, x1, y1 = roi
    ys, xs = np.mgrid[y0:y1, x0:x1].astype(float)
    acc = np.zeros(xs.shape)
    o = (np.arange(ss) + 0.5) / ss - 0.5
    for oy in o:
        for ox in o:
            X = xs + 0.5 + ox - cx; Y = ys + 0.5 + oy - cy
            u = Ai[0, 0] * X + Ai[0, 1] * Y + 0.5; v = Ai[1, 0] * X + Ai[1, 1] * Y + 0.5
            acc += nd.map_coordinates(G, [(v + PAD) * EM - 0.5, (u + PAD) * EM - 0.5], order=1, cval=0)
    return acc / ss / ss


def finger(rgb, ref=None):
    """the finger: warm pixels (R - B > 5; the button face is bluish grey, R - B < 0),
    the largest blob, closed and filled.  With the untouched reference picture (the
    camera is static), also everything that changed (the finger's dark underside is
    hardly warm), minus the kanji strokes still showing (thin and dark both in the
    reference (give or take a pixel) and now, luma within 40): touching the fingertip they share its 2x2 chroma and look warm."""
    rb = rgb[..., 0] - rgb[..., 2]
    m = rb > 5
    if ref is not None:
        d = np.abs(rgb.mean(-1) - ref.mean(-1))      # luma: chroma bleeds over 2x2
        m |= d > 20
    m = nd.binary_opening(m)
    lab, n = nd.label(m)
    if not n:
        return np.zeros(m.shape)
    m = lab == 1 + np.argmax(nd.sum(m, lab, range(1, n + 1)))
    if m.sum() < 30:
        return np.zeros(m.shape)
    m = nd.binary_fill_holes(nd.binary_closing(m, iterations=2))
    if ref is not None:                       # a stroke still showing
        m &= ~((nd.grey_dilation(strokes(ref), size=(3, 3)) > 25) & (strokes(rgb) > 20) & (d < 40))
        m = nd.binary_fill_holes(m)           # only along the finger's edge
    return nd.gaussian_filter(m.astype(float), 0.4)


def strokes(rgb):
    """dark thin strokes: grey closing minus the picture"""
    L = rgb.mean(2)
    return np.maximum(nd.grey_closing(L, size=(5, 5)) - L, 0)


def harmonic_fill(img, unknown, iters=600):
    """Laplace fill of the unknown pixels from the known ones (per channel)."""
    out = img.copy()
    known = ~unknown
    # start from a normalised-convolution guess
    for c in range(img.shape[2]):
        ch = img[..., c]
        num = nd.gaussian_filter(np.where(known, ch, 0), 3)
        den = nd.gaussian_filter(known.astype(float), 3)
        out[..., c] = np.where(unknown, num / np.maximum(den, 1e-6), ch)
    k = np.array([[0, .25, 0], [.25, 0, .25], [0, .25, 0]])
    for _ in range(iters):
        for c in range(img.shape[2]):
            sm = nd.convolve(out[..., c], k, mode='nearest')
            out[..., c] = np.where(unknown, sm, img[..., c])
    return out


def frame_rgb(st, f):
    q, ver, mbs, _ = mdec.parse_frame(st.frame_data(f), st.w, st.h)
    Y, U, V = mdec.decode_yuv(q, ver, mbs, st.w, st.h)
    return mdec.yuv_to_rgb(Y.clip(0, 255), U.clip(0, 255), V.clip(0, 255)).astype(float)


class Buttons:
    def __init__(self, raw):
        st = mdec.Str(raw)
        self.ref = np.median([frame_rgb(st, f) for f in range(1, 19)], 0)   # no finger yet
        self.b = []
        for ch, en, pose, roi, last in BUTTONS:
            T, width = text_em(en)
            self.b.append(dict(K=kanji_em(ch), T=T, pose=np.array(pose), roi=roi, last=last,
                               width=width, ratio=None))

    def swept(self, i):
        b = self.b[i]
        if 'swept' not in b:
            m = np.zeros((b['roi'][3] - b['roi'][1], b['roi'][2] - b['roi'][0]), bool)
            for dx in (-1, 0, 1, 2, 3, 4):
                for dy in (-3, -2, -1, 0, 1):
                    p = b['pose'].copy(); p[0] += dx; p[1] += dy
                    m |= warp(b['K'], p, b['roi'], ss=1) > 0.03
            b['swept'] = m
        return b['swept']

    def edit(self, f, rgb):
        out = rgb.copy()
        changed = np.zeros(rgb.shape[:2], bool)
        for i, b in enumerate(self.b):
            if f > b['last']:
                continue
            x0, y0, x1, y1 = b['roi']
            sub = rgb[y0:y1, x0:x1]
            p = b['pose'].copy()
            ref = self.ref[y0:y1, x0:x1]
            if i == 0 and f in PRESS:               # the button going in
                dx, dy = PRESS[f]
                p[0] += dx; p[1] += dy
                face = nd.binary_dilation(warp(b['K'], b['pose'], b['roi'], ss=1) > 0.03, iterations=4)
                sh = np.stack([nd.shift(ref[..., c], (dy, dx), order=1, mode='nearest') for c in range(3)], -1)
                ref = np.where(face[..., None], sh, ref)
            g = warp(b['K'], p, b['roi'])
            t = warp(b['T'], p, b['roi'])
            sk = finger(sub, ref)
            fing = sk > 0.02
            hole = nd.binary_dilation(g > 0.03, iterations=1)
            bg = harmonic_fill(sub, hole | fing)
            if b['ratio'] is None:                  # ink / face, per channel, from frame 1
                core = (g > 0.9) & ~fing
                b['ratio'] = np.median(sub[core] / np.maximum(bg[core], 1), axis=0)
            new = bg * (1 - t[..., None] * (1 - b['ratio']))
            vis = 1 - sk                            # the finger stays in front
            new = sub + (new - sub) * vis[..., None]
            m = (hole | (t > 0.003)) & (sk < 0.98)
            o = out[y0:y1, x0:x1]
            o[m] = new[m]
            changed[y0:y1, x0:x1] |= m
        return out, changed


def op2_editor(log=None):
    state = {}

    def ed(f, Y, U, V):
        if 1 <= f <= 47:
            if 'b' not in state:
                state['b'] = Buttons(ed.raw)
            e = state['b']
        elif NOTE_FRAMES[0] <= f <= NOTE_FRAMES[1]:
            if 'n' not in state:
                state['n'] = Note(ed.raw)
            e = state['n']
        else:
            return set()
        rgb = mdec.yuv_to_rgb(Y.clip(0, 255), U.clip(0, 255), V.clip(0, 255)).astype(float)
        new, ch = e.edit(f, rgb)
        if not ch.any():
            return set()
        y2, u2, v2 = mdec.rgb_to_yuv(new)
        H, W = Y.shape
        Y[ch] = y2[ch]
        cc = ch.reshape(H // 2, 2, W // 2, 2).any((1, 3))
        U[cc] = u2[cc]; V[cc] = v2[cc]
        return fmv.dirty_mbs(ch)
    ed.frames = set(range(1, 48)) | set(range(NOTE_FRAMES[0], NOTE_FRAMES[1] + 1))
    return ed


# ---- 2. Mom's note, frames 1257..1373 ------------------------------------------------
# The note lies on the table; the camera moves.  Each frame's homography (canonical paper
# 200 x 280 units -> frame) was measured by ECC registration (tools/dw/track_note.py) to
# a template of the paper made from the frames themselves, the hand masked out; corner
# paths are smooth to 0.03 px except where the camera really accelerates (1284..1293).
# The Japanese ink is found on the same template (median of the rectified frames), erased
# per frame by a harmonic fill, and the English is written in the paper's plane with a
# handwriting face (Patrick Hand, OFL), thickened to the felt pen's 1.9-unit stroke, a
# little per-letter wobble, on the Japanese lines' centres and left margins.  Occluders
# (the hand and the toy it holds) are what is much darker than the paper around it.
NOTE_FRAMES = (1257, 1373)
NOTE_FONT = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'fonts', 'PatrickHand-Regular.ttf')
NOTE_DATA = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'data', 'op2_note_H.json')
NCW, NCH = 200, 280
NOTE_CAP = 14.0                # cap height, units (the kana are ~17-21 tall)
NOTE_PEN = 0.35                # stroke growth each side, units
# (left x, line centre y, text): the Japanese lines' left margins and centres
NOTE_LINES = [(16.5, 28.0, "I'll be a little late."),
              (16.5, 58.0, "There's pudding in"),
              (16.5, 85.0, "the fridge."),
              (16.5, 111.0, "Have it for a snack."),
              (25.0, 169.0, "P.S."),
              (31.5, 195.0, "Wash your hands"),
              (31.5, 218.0, "before your snack."),
              (None, 262.0, "From Mom")]          # None: centred under the Japanese 'ママより'
NOTE_SIGN_CX = 149.0
NPX = 8                        # canonical raster, px per unit
NOTE_RATIO_FRAME = 1340        # the ink/paper ratio is measured here (large and sharp)
TS, TMG = 2.0, 24              # template: px per unit, margin units


def note_text():
    """English ink coverage over the canonical paper, NPX px per unit."""
    hs = 2
    f0 = ImageFont.truetype(NOTE_FONT, 1000)
    _, t0, _, b0 = f0.getbbox('H')
    f = ImageFont.truetype(NOTE_FONT, int(round(1000 * NOTE_CAP * NPX * hs / (b0 - t0))))
    _, ht, _, hb = f.getbbox('H')
    W, H = NCW * NPX * hs, NCH * NPX * hs
    canvas = np.zeros((H, W))
    rng = np.random.RandomState(1997)
    for x, cy, s in NOTE_LINES:
        width = f.getlength(s)
        if x is None:
            x = NOTE_SIGN_CX - width / (NPX * hs) / 2
        pen = x * NPX * hs
        base = cy * NPX * hs + (hb - ht) / 2           # baseline: caps centred on cy
        for i, ch in enumerate(s):
            adv = f.getlength(s[:i + 1]) - f.getlength(s[:i])
            if ch != ' ':
                g = Image.new('L', (int(f.size * 2), int(f.size * 2)))
                ImageDraw.Draw(g).text((f.size // 2, f.size), ch, font=f, fill=255, anchor='ls')
                g = g.rotate(rng.uniform(-2.0, 2.0), resample=Image.BICUBIC,
                             center=(f.size // 2 + adv / 2, f.size))
                a = np.asarray(g, float) / 255
                dy = int(round(rng.uniform(-0.35, 0.35) * NPX * hs))
                X0 = int(round(pen)) - f.size // 2; Y0 = int(round(base)) - f.size + dy
                ys, xs = slice(max(Y0, 0), min(Y0 + a.shape[0], H)), slice(max(X0, 0), min(X0 + a.shape[1], W))
                canvas[ys, xs] = np.maximum(canvas[ys, xs], a[ys.start - Y0:ys.stop - Y0, xs.start - X0:xs.stop - X0])
            pen += adv
    # felt pen: grow the strokes, then back to NPX px per unit
    r = NOTE_PEN * NPX * hs
    yy, xx = np.mgrid[-int(r) - 1:int(r) + 2, -int(r) - 1:int(r) + 2]
    canvas = nd.grey_dilation(canvas, footprint=(xx ** 2 + yy ** 2) <= r * r)
    return canvas.reshape(H // hs, hs, W // hs, hs).mean((1, 3))


def _apply_h(H, x, y):
    d = H[2, 0] * x + H[2, 1] * y + H[2, 2]
    return (H[0, 0] * x + H[0, 1] * y + H[0, 2]) / d, (H[1, 0] * x + H[1, 1] * y + H[1, 2]) / d


def occluder(rgb, inpaper, ink, R):
    """the hand and its toy over the paper.  R: the paper's expected relative luma here
    (1 on bare paper, ~0.3 on a stroke core), from the template.  Occluders are what is
    much darker than expected; strokes inside them are swallowed by closing/filling;
    shadowed paper, where the strokes still show, is taken back out."""
    L = rgb.mean(-1)
    pl = nd.maximum_filter(np.where(inpaper & (R > 0.95), nd.grey_closing(L, size=(5, 5)), 0), size=41)
    pl = nd.gaussian_filter(pl, 6)
    o = inpaper & (L < 0.6 * pl * R)
    o = nd.binary_opening(o, iterations=1)
    lab, n = nd.label(o)
    if n:
        sz = nd.sum(o, lab, range(1, n + 1))
        o = np.isin(lab, 1 + np.nonzero(sz >= 30)[0])
    o = nd.binary_fill_holes(nd.binary_closing(o, iterations=3))
    # paper in the hand's shadow is dark too, but its writing still shows: where expected
    # stroke cores are visibly darker than their surroundings, it is paper, not hand
    Lc = nd.grey_closing(L, size=(5, 5))
    core = (R < 0.55) & o & (Lc > 12)
    vis = core & (1 - L / np.maximum(Lc, 1) > 0.35 * (1 - R))
    if vis.sum() >= 4:
        ref = np.median(Lc[vis])
        shade = nd.binary_dilation(vis, iterations=5) & o & (Lc > 0.6 * ref) & (Lc < 1.6 * ref)
        o &= ~shade
        o = nd.binary_opening(o, iterations=1)
        lab, n = nd.label(o)
        if n:
            sz = nd.sum(o, lab, range(1, n + 1))
            o = np.isin(lab, 1 + np.nonzero(sz >= 30)[0])
    return nd.binary_dilation(o, iterations=1) & inpaper


class Note:
    def __init__(self, raw):
        d = json.load(open(NOTE_DATA))
        self.H = {int(k): np.array(v, float).reshape(3, 3) for k, v in d['H'].items()}
        self.st = mdec.Str(raw)
        self.T = self.template()
        # the paper's own level: smooth, fitted around the ink (normalised convolution,
        # ink re-estimated twice), so that dense kanji do not pull it down
        T = self.T
        paper = nd.gaussian_filter(nd.grey_closing(T, size=(9, 9)), 3)
        for _ in range(3):
            keep = (T > paper - 8).astype(float)
            paper = nd.gaussian_filter(T * keep, 6) / np.maximum(nd.gaussian_filter(keep, 6), 1e-3)
        self.strength = np.clip(paper - self.T, 0, None)
        self.R = np.clip(self.T / np.maximum(paper, 1), 0, 1)       # relative luma
        ink = self.strength > 14
        ink[:, :int((TMG + 2) * TS)] = False; ink[:, int((TMG + NCW - 2) * TS):] = False
        ink[:int((TMG + 2) * TS)] = False; ink[int((TMG + NCH - 2) * TS):] = False
        self.ink = nd.binary_dilation(ink, iterations=2)          # 1 unit
        self.C = note_text()
        self.ratio = None
        self.edit(NOTE_RATIO_FRAME, frame_rgb(self.st, NOTE_RATIO_FRAME))   # sets the ratio

    def template(self):
        """median of the rectified frames (luma), template px TS per unit, margin TMG."""
        th, tw = int((NCH + 2 * TMG) * TS), int((NCW + 2 * TMG) * TS)
        v, u = np.mgrid[0:th, 0:tw].astype(float)
        u = u / TS - TMG; v = v / TS - TMG
        stack = []
        for f in range(NOTE_FRAMES[0], NOTE_FRAMES[1] + 1, 2):
            L = frame_rgb(self.st, f).mean(-1)
            hand = nd.binary_dilation(nd.binary_opening(L < 90, iterations=2), iterations=3)
            x, y = _apply_h(self.H[f], u, v)
            s = nd.map_coordinates(L, [y, x], order=1, cval=np.nan)
            ok = nd.map_coordinates((~hand).astype(float), [y, x], order=0, cval=0) > 0.5
            stack.append(np.where(ok, s, np.nan))
        with np.errstate(all='ignore'):
            T = np.nanmedian(np.array(stack), 0)
        return np.where(np.isnan(T), np.nanmean(T), T)

    def edit(self, f, rgb):
        if f not in self.H:
            return rgb, np.zeros(rgb.shape[:2], bool)
        H = self.H[f]; Hi = np.linalg.inv(H)
        h, w = rgb.shape[:2]
        cx, cy = _apply_h(H, np.array([0, 0, NCW, NCW]), np.array([0, NCH, NCH, 0]))
        x0, x1 = max(int(np.floor(cx.min())) - 2, 0), min(int(np.ceil(cx.max())) + 3, w)
        y0, y1 = max(int(np.floor(cy.min())) - 2, 0), min(int(np.ceil(cy.max())) + 3, h)
        ys, xs = np.mgrid[y0:y1, x0:x1].astype(float)
        u, v = _apply_h(Hi, xs, ys)
        inpaper = (u > 2) & (u < NCW - 2) & (v > 2) & (v < NCH - 2)
        J = nd.map_coordinates(self.ink.astype(float), [(v + TMG) * TS, (u + TMG) * TS], order=1, cval=0) > 0.3
        J = nd.binary_dilation(J, iterations=1) & inpaper
        ss = 4; t = np.zeros(u.shape)
        o = (np.arange(ss) + 0.5) / ss - 0.5
        for oy in o:
            for ox in o:
                uu, vv = _apply_h(Hi, xs + ox, ys + oy)
                t += nd.map_coordinates(self.C, [vv * NPX - 0.5, uu * NPX - 0.5], order=1, cval=0)
        t /= ss * ss
        sub = rgb[y0:y1, x0:x1]
        R = nd.map_coordinates(self.R, [(v + TMG) * TS, (u + TMG) * TS], order=1, cval=1)
        occ = occluder(sub, inpaper, J, R)
        unknown = (J | occ) & inpaper
        bg = harmonic_fill(sub, unknown, iters=400)
        if self.ratio is None:                       # ink / paper on the strokes' cores
            k = nd.map_coordinates(self.strength, [(v + TMG) * TS, (u + TMG) * TS], order=1, cval=0)
            core = (k > np.percentile(self.strength[self.ink], 90)) & ~occ & inpaper
            self.ratio = np.median(sub[core] / np.maximum(bg[core], 1), axis=0)
        new = bg * (1 - t[..., None] * (1 - self.ratio))
        m = (J | (t > 0.003)) & inpaper & ~occ
        out = rgb.copy()
        out[y0:y1, x0:x1][m] = new[m]
        changed = np.zeros(rgb.shape[:2], bool)
        changed[y0:y1, x0:x1] = m
        return out, changed
