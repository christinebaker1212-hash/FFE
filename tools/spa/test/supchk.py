"""Super Sonic as shown, frame by frame: every picture of a run is searched for the figure he should be showing (the
frame spr.s has, or the one of the pictures before: the upload's delay), in his palettes, at his place; what does not
match pixel by pixel is a fault (tiles half uploaded, a sprite dropped, a wrong palette, a wrong figure).
    python3 tools/spa/test/supchk.py LEVEL "SCRIPT" [--at X,Y] [--rom R] [--film OUT.png EVERY] [--sonic]
SCRIPT as orig.py's (N:keys, N game steps: 2 frames each), from the moment he is Super (--sonic: not turned Super)."""
import os
import sys
import numpy as np
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
from emu import Emu, ram, ROOT
import sonic
import supsheet
from rom import Rom
from build import SUP_PALS

a = sys.argv
lv = int(a[1])
script = [(int(p.split(':')[0]), p.split(':')[1]) for p in a[2].split()]
opt = lambda n, d=None: a[a.index(n) + 1] if n in a else d
gb = opt('--rom', ROOT + '/build/spa.gbc')
film = opt('--film')
every = int(a[a.index('--film') + 2]) if film else 1
r = Rom(os.path.join(ROOT, 'roms', 'spa.ngc'))
SUP, EX = supsheet.match(r), supsheet.extras(r)


def fig(fid):
    """(xs, ys, codes) of spr.s's frame id ($100 +: Super's)"""
    k, f = fid >> 8, fid & 255
    px = EX[k].get(f) or (SUP.get(f) if k else None) or sonic.frame_pixels(r, f)
    return np.array([(x, y, c) for (x, y), c in px.items()]).T


FIG = {}
R = ram(gb)
e = Emu(gb)
raw = open(gb, 'rb').read()[2 * 0x4000 + SUP_PALS - 0x4000:][:5 * 32]
f5 = lambda v: v << 3 | v >> 2
SETS = []
for s in range(5):
    t = np.zeros((7, 3), int)
    for c in range(6):
        o = 32 * s + (8 if c > 2 else 0) + 2 * (c % 3 + 1)
        w = raw[o] | raw[o + 1] << 8
        t[c + 1] = [f5(w & 31), f5(w >> 5 & 31), f5(w >> 10 & 31)]
    SETS.append(t)
e.start(R, 0)
if lv:
    e.P(0, R['cur_level'], '%02X' % (lv - 1))
    e.P(0, R['lvl_state'], '04')
    e.f(400)
if '--at' in a:
    X, Y = map(int, a[a.index('--at') + 1].split(','))
    PX, PY = (int.from_bytes(e.r(0xC400 + o, 2), 'little') for o in (0x12, 0x16))
    while (PX, PY) != (X, Y):
        PX += max(-12, min(12, X - PX))
        PY += max(-12, min(12, Y - PY))
        e.P(0, 0xC412, '%02X%02X' % (PX & 255, PX >> 8))
        e.P(0, 0xC416, '%02X%02X' % (PY & 255, PY >> 8))
        e.P(0, 0xC418, '000000000000')
        e.f(1)
    e.f(60)
if '--sonic' not in a:
    e.P(0, R['ss_emr'], 'BF')
    e.P(0, R['rings'], 'E703')
seq = ([(12, 'a'), (6, '-'), (2, 'a'), (50, '-')] if '--sonic' not in a else []) + script
tmp = '/tmp/supchk%d.ppm' % os.getpid()
hist, bad, shots, n, best0, scx = [], [], [], 0, None, []


def shot():
    e.cmd('s ' + tmp)
    b = open(tmp, 'rb').read()
    return np.frombuffer(b[-160 * 144 * 3:], np.uint8).reshape(144, 160, 3).astype(int)


for steps, keys in seq:
    for _ in range(steps * 2):
        e.f(1, keys)
        n += 1
        im = shot()
        cur = int.from_bytes(e.r(R['spr_cur'], 2), 'little')
        q = e.r(R['spr_sx'], 4)
        sx, sy = (int.from_bytes(q[i:i + 2], 'little', signed=True) for i in (0, 2))
        sf = e.r(R['plr_spr'] + 1, 1)[0]
        ps = e.r(0xC44F, 1)[0] & 15
        hist = ([(cur, sf >> 6, ps)] + [h for h in hist if h != (cur, sf >> 6, ps)])[:6]
        res = (-1,)
        ps_all = [int.from_bytes(e.r(R['p_psx'], 1), 'little')]
        for k, (fid, fl, _p) in enumerate(hist):
            if fid not in FIG:
                FIG[fid] = fig(fid)
            x, y, c = FIG[fid]
            if fl & 2:
                x = -1 - x
            if fl & 1:
                y = -1 - y
            for dy in range(-13, 14):
                for dx in range(-13, 14):
                    if abs(dx) + abs(dy) > 16:
                        continue
                    X, Y = x + sx + dx, y + sy + dy
                    m = (X >= 0) & (X < 160) & (Y >= 16) & (Y < 144)
                    if m.sum() < 20:
                        continue
                    pix = im[Y[m], X[m]]
                    for st in {h[2] for h in hist if h[2] < 5}:
                        v = (np.abs(pix - SETS[st][c[m]]).max(1) <= 8).mean()
                        if v > res[0]:
                            res = (v, fid, dx, dy, st, k)
                if res[0] == 1:
                    break
            if res[0] == 1:
                break
        if res[0] < 0.98 and res[0] >= 0:
            bad.append((n, keys, round(float(res[0]), 2)) + res[1:] + (sx, sy))
        if film and n % every == 0:
            shots.append((n, im.astype(np.uint8), sx, sy, res))
print('frames', n, 'not whole', len(bad), 'lag', e.r(R['lag_n'], 1)[0], e.v())
for b in bad[:60]:
    print('  frame %d %s %.2f  id %03X at %+d %+d set %d age %d  screen %d %d' % b)
if film:
    from PIL import Image, ImageDraw
    cols = 14
    W = Image.new('RGB', (cols * 72 * 2, -(-len(shots) // cols) * 72 * 2))
    d = ImageDraw.Draw(W)
    for i, (k, im, sx, sy, res) in enumerate(shots):
        t = Image.new('RGB', (72, 72), (255, 0, 255))
        t.paste(Image.fromarray(im), (36 - sx, 40 - sy))
        W.paste(t.resize((142, 142), 0), (i % cols * 144, i // cols * 144))
        d.text((i % cols * 144 + 2, i // cols * 144 + 2), '%d %03X %.2f' % (k, res[1] if len(res) > 1 else 0, res[0]),
               fill=(255, 0, 0) if res[0] < .98 else (255, 255, 0))
    W.save(film)
e.q()
if os.path.exists(tmp):
    os.remove(tmp)
