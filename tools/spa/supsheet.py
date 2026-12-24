"""Super Sonic's sprite frames from the owner's sprite sheet (sprites by Extrachaos97) (a picture in roms/, git-ignored like the ROM: drawn in
this game's style, in Super Sonic's NGPC colours). Each of the player's frames (sonic.frame_pixels) is found on the
sheet by its colours (numpy correlation: the shoes, gloves, eyes and skin weigh more than the yellow, whose quills
were redrawn), and the sheet's figures it lands on become that frame's Super version, in the frame's own place (so
the game's hit boxes, offsets and animations stay as they are). Frames not found well enough keep Sonic's picture
(with Super's palettes). plr.s sup_spr shows them while Super's palettes do; spr.s finds them as frame ids $100 +."""
import os
from collections import deque

import numpy as np

import sonic

SHEET = os.path.join(os.path.dirname(__file__), '..', '..', 'roms', 'supersonic_sheet.png')
# the sheet's colours -> the frames' colour codes (sonic.frame_pixels: 1-3 part 1, 4-6 part 2; Super's palettes
# $110 / $112: white, yellow, black; skin, red, green)
CODES = {(0xF0, 0xF0, 0xF0): 1, (0xF0, 0xD0, 0x00): 2, (0x00, 0x00, 0x00): 3,
         (0xF0, 0xA0, 0x40): 4, (0xF0, 0x40, 0x00): 5, (0x00, 0x80, 0x00): 6}
WEIGHT = {1: 2.0, 2: 0.5, 3: 1.0, 4: 2.0, 5: 2.0, 6: 2.0}
SKIP = {0x84}                       # (Tails, in a scene: no Super version)
MIN_SCORE = 0.55


def sheet_codes(path=SHEET):
    from PIL import Image
    im = Image.open(path).convert('RGB')
    a = np.asarray(im)
    s = np.zeros(a.shape[:2], np.int8)
    for rgb, c in CODES.items():
        s[(a[:, :, 0] == rgb[0]) & (a[:, :, 1] == rgb[1]) & (a[:, :, 2] == rgb[2])] = c
    return s


def blobs(s):
    """each figure (8-connected) -> its number in an array (0 none)"""
    h, w = s.shape
    lab = np.zeros((h, w), np.int32)
    n = 0
    for y in range(h):
        for x in range(w):
            if s[y, x] and not lab[y, x]:
                n += 1
                q = deque([(y, x)])
                lab[y, x] = n
                while q:
                    b, a = q.popleft()
                    for dy in (-1, 0, 1):
                        for dx in (-1, 0, 1):
                            d, c = b + dy, a + dx
                            if 0 <= d < h and 0 <= c < w and s[d, c] and not lab[d, c]:
                                lab[d, c] = n
                                q.append((d, c))
    return lab, n


def _frame_array(px):
    xs = [p[0] for p in px]
    ys = [p[1] for p in px]
    x0, y0 = min(xs), min(ys)
    f = np.zeros((max(ys) - y0 + 1, max(xs) - x0 + 1), np.int8)
    for (x, y), c in px.items():
        f[y - y0, x - x0] = c
    return f, x0, y0


def match(rom, path=SHEET, report=None):
    """{frame id: {(x, y): code}} for the frames found on the sheet"""
    if not os.path.exists(path):
        return {}
    s = sheet_codes(path)
    lab, _ = blobs(s)
    H, W = s.shape
    ph, pw = H + 64, W + 64
    sf = {c: np.fft.rfft2((s == c).astype(np.float32), (ph, pw)) for c in CODES.values()}
    out = {}
    for fid in range(sonic.NFRAMES):
        px = sonic.frame_pixels(rom, fid)
        if not px or fid in SKIP:
            continue
        f, fx0, fy0 = _frame_array(px)
        fh, fw = f.shape
        acc = np.zeros((ph, pw), np.float32)
        tot = 0.0
        for c in CODES.values():
            m = (f == c).astype(np.float32)
            if not m.any():
                continue
            tot += WEIGHT[c] * m.sum()
            ff = np.fft.rfft2(m[::-1, ::-1], (ph, pw))
            acc += WEIGHT[c] * np.fft.irfft2(sf[c] * ff, (ph, pw))
        # acc[y + fh - 1, x + fw - 1]: the frame's top left at (x, y) on the sheet
        v = acc[fh - 1:fh - 1 + H, fw - 1:fw - 1 + W]
        y, x = np.unravel_index(np.argmax(v), v.shape)
        score = float(v[y, x]) / tot
        if report is not None:
            report.append((fid, score, x, y))
        if score < MIN_SCORE:
            continue
        win = lab[max(y - 8, 0):y + fh + 8, max(x - 8, 0):x + fw + 8]
        foot = lab[y:y + fh, x:x + fw][f[:min(fh, H - y), :min(fw, W - x)] > 0]
        ids, cnt = np.unique(foot[foot > 0], return_counts=True)
        keep = {int(i) for i, k in zip(ids, cnt) if k >= 6 or k * 3 >= (lab == i).sum()}
        sp = {}
        for b in keep:
            for yy, xx in zip(*np.nonzero(lab == b)):
                sp[(int(xx) - x + fx0, int(yy) - y + fy0)] = int(s[yy, xx])
        out[fid] = sp
    for fid, bl in BY_HAND.items():
        out[fid] = _by_hand(rom, s, lab, fid, bl)
    for fid, a in TURNED.items():
        out[fid] = _turned(rom, s, lab, fid, *a)
    _derive(rom, out)
    return out


# frames the colours do not find (redrawn on the sheet), by the sheet's figures (blob numbers, sheet_codes' order;
# < 0: mirrored), by the sheet's own panels: the figure-8 "loop" legs of the top-speed run are Super's flying dash (the
# panel of four: two level, two tilted; owner, 2026-12-13); push (four steps, the ROM's feet), crouch, balance (two
# poses, both edges), the act clear's finger; lying / flying. The dash's 90 degree versions follow in _derive.
BY_HAND = {0x0E: 122, 0x0F: 123, 0x10: 122, 0x11: 123,
           0x3B: 161, 0x3C: 159, 0x3D: 162, 0x3E: 160, 0x43: 69,
           0x3F: 152, 0x40: 154, 0x41: 152, 0x56: 152, 0x57: 154, 0x58: 154,
           0x53: 155, 0x54: 156, 0x6F: -148, 0x70: -143}
FEET = {0x40: 0x3F, 0x41: 0x3F, 0x57: 0x56, 0x58: 0x56, 0x54: 0x53}     # (feet still: over that frame's)
FRONT = {0x0E, 0x0F, 0x10, 0x11, 0x6F, 0x70}    # (placed by the front edge; the others by their feet)
# the dash's tilted figures (45 degrees down): the ROM's downhill frames 33-36 (they face left: mirrored), and turned a
# quarter its uphill ones 2F-32: only flips and quarter turns, every pixel the sheet's. {frame: (figure, _tf turn, the
# level frame it is the tilted version of, degrees turned (up +))}
TURNED = {0x2F: (126, 1, 0x0E, 45), 0x30: (131, 1, 0x0F, 45), 0x31: (126, 1, 0x10, 45), 0x32: (131, 1, 0x11, 45),
          0x33: (126, 4, 0x0E, -45), 0x34: (131, 4, 0x0F, -45), 0x35: (126, 4, 0x10, -45), 0x36: (131, 4, 0x11, -45)}


def _by_hand(rom, s, lab, fid, b):
    """figure b in frame fid's place: bottoms level; fronts (right edges) level, or the shoes over the ROM's (the
    bottom rows' middle: its red and white)"""
    px = sonic.frame_pixels(rom, FEET.get(fid, fid))
    yy, xx = np.nonzero(lab == abs(b))
    fig = {(int(x), int(y)): int(s[y, x]) for y, x in zip(yy, xx)}
    if b < 0:
        fig = {(-x, y): c for (x, y), c in fig.items()}
    dy = max(p[1] for p in px) - max(p[1] for p in fig)
    if fid in FRONT:
        dx = max(p[0] for p in px) - max(p[0] for p in fig)
    else:
        def shoes(q):
            y1 = max(p[1] for p in q)
            xs = [x for x, y in q if y >= y1 - 1]
            return min(xs) + max(xs)
        dx = (shoes(px) - shoes(fig)) // 2
    return {(x + dx, y + dy): c for (x, y), c in fig.items()}


def _centre(rom):
    """what the ROM's frames turn around (its 90 degree run $37 is the level one $0E turned): (x, y) x 2"""
    a, b = sonic.frame_pixels(rom, 0x0E), sonic.frame_pixels(rom, 0x37)
    fa, vx, vy = _frame_array(a)
    fb, ux, uy = _frame_array(b)
    assert np.rot90(fa).shape == fb.shape
    p, q = ux - vy, uy + fa.shape[1] - 1 + vx         # (x, y) -> (y + p, q - x)
    return p + q, q - p


def _eye(px):
    """the eye's green (the uppermost of the frame's greens' groups: the first 4 rows from its top)"""
    g = [p for p, c in px.items() if c == 6]
    y0 = min(y for _, y in g)
    g = [p for p in g if p[1] < y0 + 4]
    return sum(p[0] for p in g) / len(g), sum(p[1] for p in g) / len(g)


def _turned(rom, s, lab, fid, b, k, level, deg):
    """figure b turned by _tf's k, its eye where the level dash's is once turned by deg around the ROM's centre"""
    yy, xx = np.nonzero(lab == b)
    fig = {(int(x), int(y)): int(s[y, x]) for y, x in zip(yy, xx)}
    x0, y0 = int(xx.min()), int(yy.min())
    w, h = int(xx.max()) - x0 + 1, int(yy.max()) - y0 + 1
    pts = _tf_pts([(x - x0, y - y0) for x, y in fig], k, w, h)
    out = dict(zip(pts, fig.values()))
    cx, cy = (v / 2 for v in _centre(rom))
    ex, ey = _eye(_by_hand(rom, s, lab, level, BY_HAND[level]))
    a = np.radians(deg)
    tx = cx + (ex - cx) * np.cos(a) + (ey - cy) * np.sin(a)
    ty = cy - (ex - cx) * np.sin(a) + (ey - cy) * np.cos(a)
    if k >= 4:                                        # (shown flipped: sonic's cells mirror x to -1 - x)
        tx = -1 - tx
    gx, gy = _eye_of(fig, out)
    dx, dy = int(round(tx - gx)), int(round(ty - gy))
    return {(x + dx, y + dy): c for (x, y), c in out.items()}


def _eye_of(fig, out):
    """the eye (by the figure upright: _eye) in the turned figure's own places"""
    g = [i for i, c in enumerate(fig.values()) if c == 6]
    pts = list(out)
    return sum(pts[i][0] for i in g) / len(g), sum(pts[i][1] for i in g) / len(g)


def _tf_pts(pts, k, w, h):
    """np.rot90(a, k % 4) (then a[:, ::-1] if k >= 4) on points (x, y) of a w x h array"""
    for _ in range(k % 4):
        pts = [(y, w - 1 - x) for x, y in pts]
        w, h = h, w
    if k >= 4:
        pts = [(w - 1 - x, y) for x, y in pts]
    return pts


def _tf(a, k):
    a = np.rot90(a, k % 4)
    return a[:, ::-1] if k >= 4 else a


def _derive(rom, out):
    """frames that are another frame turned or mirrored (exactly, in the ROM) take that frame's Super version
    the same way (pixel for pixel)"""
    F = {}
    for fid in range(sonic.NFRAMES):
        px = sonic.frame_pixels(rom, fid)
        if px and fid not in SKIP:
            F[fid] = (px,) + _frame_array(px)
    for _ in range(3):
        for u, (pu, au, ux, uy) in F.items():
            if u in out:
                continue
            for v, (pv, av, vx, vy) in F.items():
                if v not in out:
                    continue
                for k in range(8):
                    b = _tf(av, k)
                    if b.shape != au.shape or ((au == b) & (au > 0)).sum() < 0.97 * max((au > 0).sum(), (b > 0).sum()):
                        continue
                    h, w = av.shape
                    sp = out[v]
                    pts = _tf_pts([(x - vx, y - vy) for x, y in sp], k, w, h)
                    out[u] = {(x + ux, y + uy): c for (x, y), c in zip(pts, sp.values())}
                    break
                if u in out:
                    break


# the turning Super sequence (plr.s p_sup): the sheet's first row after the ball: curled and arms out in Sonic's colours
# (frames $85 / $86, drawn with Sonic's palettes: the normal set), the white flash and Super with arms out (frames $87 /
# $88, the Super set). Each figure by a point on it (x, y on the sheet), placed on Sonic's upright frame $4A (the
# spring's): bottoms level, centres level.
EXTRA_BASE = 0x4A
EXTRA = {0x85: (0, (40, 60)), 0x86: (0, (62, 60)), 0x87: (1, (85, 60)), 0x88: (1, (105, 60))}
NEXTRA = 0x89
SCODES = {(0xF0, 0xF0, 0xF0): 1, (0x50, 0x50, 0xF0): 2, (0x00, 0x00, 0x00): 3,
          (0xF0, 0xC0, 0x20): 4, (0xF0, 0x00, 0x00): 5, (0x00, 0x80, 0x00): 6}


def extras(rom, path=SHEET):
    """{0: {frame: pixels}, 1: {...}}: the extra frames of each set (sonic.sprite_banks)"""
    out = {0: {}, 1: {}}
    if not os.path.exists(path):
        return out
    from PIL import Image
    a = np.asarray(Image.open(path).convert('RGB'))
    s = np.zeros(a.shape[:2], np.int8)
    for codes in (CODES, SCODES):
        for rgb, c in codes.items():
            s[(a[:, :, 0] == rgb[0]) & (a[:, :, 1] == rgb[1]) & (a[:, :, 2] == rgb[2])] = c
    lab, _ = blobs(s)
    px = sonic.frame_pixels(rom, EXTRA_BASE)
    xs = [p[0] for p in px]
    ys = [p[1] for p in px]
    cx2, by = min(xs) + max(xs), max(ys)
    for fid, (kind, (x, y)) in EXTRA.items():
        b = lab[y, x]
        assert b, 'supsheet: no figure at %d, %d' % (x, y)
        yy, xx = np.nonzero(lab == b)
        dx = (cx2 - xx.min() - xx.max()) // 2
        dy = by - yy.max()
        out[kind][fid] = {(int(x0) + dx, int(y0) + dy): int(s[y0, x0]) for y0, x0 in zip(yy, xx)}
    return out
