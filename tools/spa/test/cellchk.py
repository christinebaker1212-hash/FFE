"""Sonic Pocket Adventure: every background cell of a level as the build made it against the NGPC's two planes, all over
the map, without an emulator: the level's banks from build/spa_cache (the newest, or --cache FILE), drawn with the colours
of the region a cell is seen in; a cycling colour is compared state by state. The error: the root of the mean square of
the pixels' differences (0-255); places where cells over --min stand together, the worst first (sum over its cells).
    cellchk.py LEVEL [--min 60] [--top 20] [--out PNG] [--at X,Y] [--cache FILE]       (X, Y as the objects': Y up)"""
import glob
import os
import pickle
import sys

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
sys.path.insert(0, ROOT + '/tools/spa')
import convert as C
import rom as RM

a = sys.argv[1:]


def opt(n, d=None):
    return a[a.index(n) + 1] if n in a else d


lv = int(a[0])
rom = RM.Rom(ROOT + '/roms/spa.ngc')
L = C.Level(rom, lv)
fn = opt('--cache') or max(glob.glob(ROOT + '/build/spa_cache/%02d_*.pkl' % lv), key=os.path.getmtime)
rel = pickle.load(open(fn, 'rb'))[0]
h, reg = rel[0], rel[2002]
W, H = L.lv['size_x'] * 4, L.lv['size_y'] * 4
NS = max([len(t[1]) for t in L.cyc_tags] + [1])


def u(b, o):
    return b[o] | b[o + 1] << 8


rgbs = {}


def states(c):
    """a colour's values over its cycle: NS x 3"""
    if c not in rgbs:
        t = L.cyc_tags[(c >> 12) - 1][1] if c >> 12 else (c,)
        rgbs[c] = np.array([RM.rgb(t[i % len(t)] & 0xFFF) for i in range(NS)], np.int16)
    return rgbs[c]


def rgb555(o):
    v = u(h, o)
    return np.array([[(v >> s & 31) * 255 // 31 for s in (0, 5, 10)]] * NS, np.int16)


hp = [np.stack([rgb555(0x10 + 8 * p + 2 * k) for k in range(4)]) for p in range(8)]
if reg:
    fp = [np.stack([states(c) for c in p]) for p in reg['pals']]
SQ, MARGIN = 64, 24


def pals(cx, cy):
    if not reg:
        return hp
    x = min(max(0, 8 * cx - 160 - MARGIN) // SQ + 1, reg['nx'] - 1)
    x0, x1 = max(0, 8 * cx - 184) // SQ, min(reg['nx'] - 1, (8 * cx + 32) // SQ)
    y0, y1 = max(0, 8 * cy - 168) // SQ, min(reg['ny'] - 1, (8 * cy + 32) // SQ)
    z = reg['zones'][reg['rows'][min((y0 + y1) // 2, y1)][min((x0 + x1) // 2, x1)]]
    return [fp[v] for v in z]


memo, orig = {}, {}
A = np.zeros((H * 8, W * 8, NS, 3), np.int16)
B = np.zeros_like(A)
for cy in range(H):
    r3 = h[0xE00 + 3 * (cy >> 2):][:3]
    row, o0 = rel[r3[0]], (r3[1] | r3[2] << 8) - 0x4000
    for cx in range(W):
        k = L.entry(cx, cy)
        if k not in orig:
            px = C.merged_cell(L.tiles, len(L.tiles), L.p1, L.p2, L.bg, *k)
            orig[k] = np.array([[states(c) for c in r] for r in px])
        A[8 * cy:8 * cy + 8, 8 * cx:8 * cx + 8] = orig[k]
        bl = u(row, o0 + 2 * (cx >> 2))
        c = u(rel[h[8] + bl // 512], 32 * (bl % 512) + 2 * ((cy & 3) * 4 + (cx & 3)))
        if c not in memo:
            d = rel[h[9] + c // 1024][16 * (c % 1024):][:16]
            memo[c] = np.array([[(d[2 * y] >> 7 - x & 1) | (d[2 * y + 1] >> 7 - x & 1) << 1 for x in range(8)] for y in range(8)])
        B[8 * cy:8 * cy + 8, 8 * cx:8 * cx + 8] = pals(cx, cy)[h[0x100 + c] & 7][memo[c]]
err = ((A - B).astype(np.float32) ** 2).mean(axis=(2, 3)).reshape(H, 8, W, 8).mean(axis=(1, 3)) ** .5
# squares: a cell's border where the NGPC's colour goes on into the next cell and ours jumps, 5 pixels or more
A0, B0 = A[:, :, 0].astype(np.int32), B[:, :, 0].astype(np.int32)
sqr = np.zeros((H, W), np.int32)
for ax in (0, 1):
    n = A0.shape[ax]
    i, j = np.arange(7, n - 1, 8), np.arange(8, n, 8)
    same = (np.take(A0, i, ax) == np.take(A0, j, ax)).all(axis=2)
    jump = np.abs(np.take(B0, i, ax) - np.take(B0, j, ax)).max(axis=2) > 40
    m = (same & jump)
    m = m.reshape(H - 1, W, 8).sum(axis=2) >= 5 if ax == 0 else m.reshape(H, 8, W - 1).sum(axis=1) >= 5
    if ax == 0:
        sqr[:-1] += m; sqr[1:] += m
    else:
        sqr[:, :-1] += m; sqr[:, 1:] += m
lim = float(opt('--min', 60))
bad = err > lim
if '--squares' in a:                                # (those in place of the error)
    err, lim, bad = sqr * 40.0, 60, sqr > 1
seen, places = set(), []
for cy, cx in zip(*np.nonzero(bad)):
    if (cx, cy) in seen:
        continue
    q, it = [(cx, cy)], []
    seen.add((cx, cy))
    while q:
        x, y = q.pop()
        it.append((x, y))
        for i in range(x - 2, x + 3):
            for j in range(y - 2, y + 3):
                if 0 <= i < W and 0 <= j < H and bad[j, i] and (i, j) not in seen:
                    seen.add((i, j))
                    q.append((i, j))
    places.append((float(sum(err[y, x] - lim / 2 for x, y in it)), it))
places.sort(key=lambda t: -t[0])
print('level %d: %d cells of %d over %d, %d places; mean error %.2f; borders that jump: %d' % (lv, bad.sum(), W * H, lim, len(places), err.mean(), sqr.sum() // 2))
if '--count' in a:
    print('  over 30 / 40 / 50 / 60 / 80:', *[int((err > v).sum()) for v in (30, 40, 50, 60, 80)])
    sys.exit()
top = [(s, sum(x for x, y in it) // len(it), sum(y for x, y in it) // len(it), len(it)) for s, it in places[:int(opt('--top', 20))]]
if '--at' in a:
    X, Y = map(int, opt('--at').split(','))
    top = [(0, X // 8, (8 * H - Y) // 8, 0)]
for s, x, y, n in top:
    print('  %5d,%5d: %3d cells, %6d' % (8 * x, 8 * (H - y), n, s))
if '--out' in a:
    im = Image.new('RGB', (2 * 346, max(1, (len(top) + 1) // 2) * 126), (255, 0, 255))
    for i, (s, x, y, n) in enumerate(top):
        X, Y = max(0, min(W * 8 - 168, 8 * x - 84)), max(0, min(H * 8 - 120, 8 * y - 60))
        for j, q in enumerate((A, B)):
            im.paste(Image.fromarray(q[Y:Y + 120, X:X + 168, 0].astype(np.uint8)), (i % 2 * 346 + j * 170, i // 2 * 126))
    im.resize((im.width * 2, im.height * 2), 0).save(opt('--out'))
