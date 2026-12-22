"""Pictures with lettering: Japanese painted out, English (assets/ff9/pics, made by lettering.py) laid on.
patch(file id, contents) -> new contents or None; the size never changes."""
import os, struct
import numpy as np
from PIL import Image
from movies import PIC, blur

def asset(n): return np.asarray(Image.open(PIC + n + '.png')).astype('f4') / 255
def rgb(c): c = np.asarray(c).astype('i4'); return np.stack([c & 31, c >> 5 & 31, c >> 10 & 31], -1).astype('f4')
def c15(a, dither=True):
    """0..31 float RGB -> 15 bit colour with the same kind of ordered dither the originals have"""
    B = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16 + 1 / 32; h, w = a.shape[:2]
    t = np.tile(B, (h // 4 + 1, w // 4 + 1))[:h, :w, None] if dither else .5; v = np.clip(np.floor(a + t), 0, 31).astype('u2'); return v[..., 0] | v[..., 1] << 5 | v[..., 2] << 10
class Tim:
    """TIM inside a file: .i indices (or 16 bit colours), .pal palettes; store() writes it back"""
    def __init__(s, x, p):
        s.x = x; m, f = struct.unpack_from('<II', x, p); assert m == 0x10; q = p + 8; s.pal = None; s.k = f & 7
        if f & 8: n, _, _, w, h = struct.unpack_from('<I4H', x, q); s.pal = np.frombuffer(bytes(x[q + 12:q + 12 + w * h * 2]), '<u2').reshape(-1, (16, 256)[s.k]); q += n
        _, s.vx, s.vy, w, h = struct.unpack_from('<I4H', x, q); s.at = q + 12; s.n = w * h * 2; b = np.frombuffer(bytes(x[s.at:s.at + s.n]), 'u1')
        s.i = np.stack([b & 15, b >> 4], -1).reshape(h, w * 4).copy() if s.k == 0 else b.reshape(h, w * 2).copy() if s.k == 1 else b.view('<u2').reshape(h, w).copy()
    def store(s):
        b = (s.i[:, ::2] | s.i[:, 1::2] << 4).astype('u1') if s.k == 0 else s.i; b = b.tobytes(); assert len(b) == s.n; s.x[s.at:s.at + s.n] = b
def near(pal, c, ok=None):
    """indices of the palette colours closest to c (0..31 RGB)"""
    d = ((rgb(pal)[None, None] - c[:, :, None]) ** 2 * np.array([2, 4, 1.])).sum(-1)
    if ok is not None: d = np.where(ok, d, 1e9)
    return d.argmin(-1)
def grow(m, n=1, diag=True):
    for k in range(n):
        p = np.pad(m, 1); q = p[1:-1, 1:-1] | p[:-2, 1:-1] | p[2:, 1:-1] | p[1:-1, :-2] | p[1:-1, 2:]
        if diag and k % 2 == 0: q |= p[:-2, :-2] | p[2:, 2:] | p[:-2, 2:] | p[2:, :-2]
        m = q
    return m

def fill(d, m, w, it=120):
    """d continued smoothly into m from the pixels where w holds"""
    w = (w & ~m).astype('f4'); q = np.where(w > 0, d, 0).astype('f4'); s = lambda a: a[:-2, 1:-1] + a[2:, 1:-1] + a[1:-1, :-2] + a[1:-1, 2:]
    known = w.copy()
    while True:
        n = s(np.pad(known, 1)); f = m & (known == 0) & (n > 0)
        if not f.any(): break
        v = s(np.pad(q * known, 1)); q[f] = v[f] / n[f]; known[f] = 1
    n = np.maximum(s(np.pad(known, 1)), 1)
    for _ in range(it): q = np.where(m, s(np.pad(q * known, 1)) / n, q)
    return np.where(m, q, d)
def smooth(a, m, w=None, it=600): return np.stack([fill(a[..., k], m, ~m if w is None else w, it) for k in range(3)], -1)
def heal(a, m, tile=14, reach=60, seed=1):
    """Paints out m: every tile is copied from the nearest-looking spot of the same picture and its edges are evened out."""
    a = a.copy(); H, W = m.shape; m = m.copy(); bad = m.copy(); r = 7; rng = np.random.default_rng(seed)
    T = {(y // tile, x // tile) for y, x in zip(*np.nonzero(m))}
    while T:                                                  # the tile with most known pixels around it comes first
        def known(t): y, x = t[0] * tile, t[1] * tile; return (~m[max(0, y - r):y + tile + r, max(0, x - r):x + tile + r]).mean()
        t = max(sorted(T), key=known); T.remove(t); y0, x0 = max(0, t[0] * tile - r), max(0, t[1] * tile - r); y1, x1 = min(H, t[0] * tile + tile + r), min(W, t[1] * tile + tile + r)
        z = a[y0:y1, x0:x1]; mm = m[y0:y1, x0:x1]; core = np.zeros_like(mm); cy, cx = t[0] * tile - y0, t[1] * tile - x0; core[cy:cy + tile, cx:cx + tile] = True; core &= mm; best = None; w = ~mm
        ys = np.arange(max(-y0, -reach), min(H - y1, reach) + 1); xs = np.arange(max(-x0, -reach), min(W - x1, reach) + 1)
        for dy in ys[::3] if w.any() else []:
            for dx in xs[::3]:
                if bad[y0 + dy:y1 + dy, x0 + dx:x1 + dx][grow(core)].any(): continue
                e = ((a[y0 + dy:y1 + dy, x0 + dx:x1 + dx] - z) ** 2).sum(-1); g = w & ~bad[y0 + dy:y1 + dy, x0 + dx:x1 + dx]
                if g.sum() < 30: continue
                e = e[g].mean() + .0004 * (dx * dx + dy * dy)
                if best is None or e < best[0]: best = e, dy, dx
        if best: _, dy, dx = best; c = a[y0 + dy:y1 + dy, x0 + dx:x1 + dx]; ok = w & ~bad[y0 + dy:y1 + dy, x0 + dx:x1 + dx]
        else: c = np.zeros_like(z); ok = w
        for k in range(3): z[..., k] = np.where(core, c[..., k] + fill(z[..., k] - c[..., k], core, ok if (ok & grow(core)).any() else w), z[..., k])
        m[y0:y1, x0:x1] &= ~core
    return np.clip(a, 0, 31)
def box(shape, *b):
    m = np.zeros(shape, bool)
    for x0, y0, x1, y1 in b: m[y0:y1, x0:x1] = True
    return m

# ---------------------------------------------------------------- the pictures
def system(x):
    """file 10000: the notice beside the SELECT button, written with the outlined capitals of the same sheet"""
    t = Tim(x, 0xF644); old = t.i.copy(); y = 24; text = 'TO CHOOSE'; at = {'T': (0, 31), 'O': (112, 24), 'C': (16, 24), 'H': (56, 24), 'S': (144, 24), 'E': (32, 24)}
    t.i[22:32, 152:226] = 0; px = 153
    for c in text:
        if c == ' ': px += 5; continue
        gx, gy = at[c]; t.i[y:y + 7, px:px + 8] = old[gy:gy + 7, gx:gx + 8]; px += 8
    return t.store()
def cards(x, at=0x64800):
    """file 1100: "Please discard a card" of the card game; disc 4 has the same sheet once more in file 12100 (Blackjack after THE END)"""
    t = Tim(x, at); pal = t.pal[0]; r = np.s_[168:186, 136:256]; used = np.unique(t.i[r]); ok = np.zeros(256, bool); ok[used] = True
    a = asset('discard'); f = np.linspace(1, .86, 18)[:, None, None]; c = a[..., None] * (np.array([30, 28, 21.]) * f); i = near(pal, c, ok); i[a < .06] = 0; m = box((18, 120), (0, 0, 120, 16)); m[:, :2] = False; t.i[r] = np.where(m, i, t.i[r]); return t.store()
def continents(x):
    """files 10002/10006: names of the continents shown over the world map, each with a blurred glow"""
    a = asset('continents')
    for k in range(4):
        c = a[k * 64:k * 64 + 64]
        for o, g in ((0x3D0D4, c), (0x3E114, np.clip(blur(c, 1, 2) * 1.9, 0, 1))):
            t = Tim(x, o + 0x2080 * k); assert t.i.shape == (64, 128); i = near(t.pal[0], np.repeat(g[..., None] * 31, 3, 2)); i[g < .04] = 0; t.i[:] = i; t.store()
def title(x):
    """file 60: katakana below the logo of the title screen"""
    T = [Tim(x, p) for p in (0x11CCC, 0x13AEC, 0x1590C, 0x1772C)]; a = np.concatenate([rgb(t.pal[0][t.i]) for t in T], 1); w = np.ones(a.shape[:2], bool); w[:100] = False; h = smooth(a, box(a.shape[:2], (1, 101, 95, 115)), w)
    for k, t in enumerate(T):
        n = near(t.pal[0], h[:, k * 32:k * 32 + 32]); m = box(t.i.shape, (0, 101, 32, 115)); m[:, :max(0, 1 - k * 32)] = False; m[:, max(0, 95 - k * 32):] = False; t.i = np.where(m, n, t.i).astype('u1'); t.store()
    t = Tim(x, 0x1954C); t.i[56:72, 146:248] = t.i[69, 60]; t.store()
def discs(n, x):
    """files 40-43: pictures that ask for a disc"""
    p = len(x) - 160 * 224 * 4; y = np.frombuffer(bytes(x[p:]), '<u2').reshape(2, 224, 160); v = np.concatenate([y[0], y[1]], 1); a = rgb(v); out = a.copy(); l = a.mean(-1)
    logo, text = [((231, 41, 305, 48), (116, 158, 236, 186)), ((56, 201, 134, 212), (92, 36, 210, 59)), ((54, 42, 129, 54), (179, 184, 299, 218)), ((226, 202, 304, 214), (192, 86, 312, 113))][n]
    m = box(l.shape, logo); w = np.ones(l.shape, bool); w[:logo[1]] = False
    if n == 2: out = heal(out, m)
    else:                                                     # plain surroundings: even colour from the sides (and from below)
        if n == 0: w[48:] = False; out[48:50, 289:305] = out[50, 289:305]
        out = smooth(out, m, w)
    c = np.zeros((224, 320), 'f4'); q = asset('disc'); base = [178, 53, 207, 104][n]; x0 = [117, 92, 180, 193][n]; w = min(120, 320 - x0); c[base - 17:base + 9, x0:x0 + w] = q[:, :w]
    b = box(l.shape, text)
    if n in (1, 3):                                           # white on a black band
        out[b] = 0; out = out * (1 - c[..., None]) + 31 * c[..., None]
        if n == 1: out[34:36, 96:210] = out[33, 96:210]
    else:
        s = b & grow((a.max(-1) < [15, 12][n // 2]) & b, 2); out = smooth(out, s); g = np.clip(blur(c, 2, 2) * 2.2, 0, .92)[..., None]; out = out * (1 - g) + 31 * g; out = out * (1 - c[..., None])
    ch = (np.abs(out - a).max(-1) > .01); v = np.where(ch, c15(out) | v & 0x8000, v).astype('<u2'); x[p:] = v[:, :160].tobytes() + v[:, 160:].tobytes()
#        darkest channel of the white letters; boxes: the word, then the saying
KANJI = [(19, (12, 6, 66, 106), (270, 8, 308, 148)), (26, (256, 2, 308, 98), (46, 36, 94, 218), (34, 54, 47, 202)), (19, (12, 6, 64, 98), (242, 6, 304, 206)), (21, (254, 6, 306, 108), (8, 0, 74, 218)),
         (26, (254, 4, 310, 104), (18, 12, 74, 212)), (20, (10, 6, 62, 110), (244, 6, 310, 130)), (20, (250, 6, 306, 112), (10, 4, 64, 224)), (20, (10, 6, 66, 108), (254, 6, 308, 206))]
def portraits(n, x):
    """files 12000/12001: one word and a saying for each of the eight heroes"""
    A = asset('cards')
    for j, o in enumerate((0x28, 0x2303C, 0x46050, 0x69064)):
        k = n * 4 + j; t = Tim(x, o); v = t.i; a = rgb(v); assert v.shape == (224, 320); l = a.min(-1); m = np.zeros(l.shape, bool)
        for i, b in enumerate(KANJI[k][1:]): b = box(l.shape, b); m |= b & grow((l >= KANJI[k][0]) & b, 3 if i else 5)
        out = heal(a, m); c = A[k * 224:k * 224 + 224]; s = np.clip(blur(c, 2, 2) * 1.5, 0, .72)[..., None]; out = out * (1 - s); out = out * (1 - c[..., None]) + 31 * c[..., None]
        t.i = np.where(np.abs(out - a).max(-1) > .01, c15(out) | v & 0x8000, v).astype('<u2'); t.store()
def wrong_disc(x):
    """overlay 62: the warning after "please insert this disc" when another disc is in (256 colours, 194 x 168, without a TIM header)"""
    x = bytearray(x); pal = np.frombuffer(bytes(x[0xC:0x20C]), '<u2'); v = np.frombuffer(bytes(x[0x20C:0x20C + 194 * 168]), 'u1').reshape(168, 194).copy(); r = np.s_[70:107, 38:128]
    c = rgb(pal); ok = c.max(-1) - c.min(-1) <= 1; ok[1:7] = False; a = asset('wrongdisc')
    old = v[r]; t = near(pal, np.repeat(a[..., None] * 31, 3, 2), ok); keep = c[old].max(-1) - c[old].min(-1) > 3     # (coloured: the edge of the !!)
    v[r] = np.where(keep & (a < .05), old, t); x[0x20C:0x20C + v.size] = v.tobytes(); return bytes(x)
FILES = (40, 41, 42, 43, 60, 1100, 10000, 10002, 10006, 12000, 12001, 12100)
def patch(fid, x):
    x = bytearray(x); n = len(x)
    if fid == 10000: system(x)
    elif fid == 1100: cards(x)
    elif fid == 12100: cards(x, 0x89698)
    elif fid in (10002, 10006): continents(x)
    elif fid == 60: title(x)
    elif fid in (40, 41, 42, 43): discs(fid - 40, x)
    elif fid in (12000, 12001): portraits(fid - 12000, x)
    else: return None
    assert len(x) == n; return bytes(x)
