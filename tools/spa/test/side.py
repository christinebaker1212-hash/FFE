"""The original and the port side by side: the same keys step by step, a picture of each every EVERY steps from step FROM.
    python3 tools/spa/test/side.py LEVEL "KEYS" OUT.png [--from N] [--every N] [--rom ROM] [--t0 N] [--rings N]
KEYS as orig.py's ("60:r 20:- 30:ra"). OUT: rows of the original above the port, a red line where Sonic or the camera differ
(printed too). --rings: so many rings in both, set every 20 steps (a fight without a death)."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from orig import *
from PIL import Image, ImageDraw


def main():
    a = sys.argv
    opt = lambda n, d: int(a[a.index(n) + 1]) if n in a else d
    lv, ks, out = int(a[1]), script(a[2]), a[3]
    fr, ev, t0, rg = opt('--from', 0), opt('--every', 10), opt('--t0', 120), opt('--rings', -1)
    rom = a[a.index('--rom') + 1] if '--rom' in a else os.path.join(ROOT, 'build', 'spa.gbc')
    o, p = Orig(lv, t0), Port(rom, lv, t0)
    p.e.P(0, p.R['g_timer'], o.mem(GTIMER, 2).hex())
    t = out + '.t.png'
    A, B, L, first = [], [], [], None
    for i, k in enumerate(ks):
        if rg >= 0 and i % 20 == 0:
            o.e.P(2, 0xD7A8, '%02X00' % rg)          # ($67A8)
            p.e.P(0, p.R['rings'], '%02X00' % rg)
        tm = o.time()
        po, pp = o.step(k), p.step(k, ks[i + 1] if i + 1 < len(ks) else k)
        for j in range(6):                      # (the original's own slow steps: to the step's end by its clock)
            if o.time() != tm or o.time() > p.time() - 1:
                break
            o.e.f(1, ''.join(KEYS.get(c, c) for c in k) or '-')
            po = o.mem(PLAYER, 0x50)
        co, cp = o.mem(CAMERA, 4), p.e.r(p.R['scam_x'], 2) + p.e.r(p.R['scam_y'], 2)
        d = [f for f in ('x', 'y') for n, of, ln in FIELDS if n == f and val(po, of, ln) != val(pp, of, ln)] + (['cam'] if co != cp else [])
        if d and first is None:
            first = i
            print('step', i, 'differs:', d, val(po, 0x12, 2), val(pp, 0x12, 2), val(po, 0x16, 2), val(pp, 0x16, 2), co.hex(), cp.hex())
        if i >= fr and (i - fr) % ev == 0:
            for e, W in ((o.e, A), (p.e, B)):
                e.shot(t, 1)
                W.append(Image.open(t).convert('RGB'))
            L.append((i, bool(d)))
    os.path.exists(t) and os.remove(t)
    c = 8
    rows = (len(A) + c - 1) // c
    W = Image.new('RGB', (c * 163, rows * 312), (255, 0, 255))
    g = ImageDraw.Draw(W)
    for n in range(len(A)):
        x, y = 163 * (n % c), 312 * (n // c)
        W.paste(A[n], (x, y + 9))
        W.paste(B[n], (x, y + 162))
        g.rectangle((x, y, x + 159, y + 8), (200, 0, 0) if L[n][1] else (0, 0, 0))
        g.text((x + 2, y - 2), str(L[n][0]), (255, 255, 255))
    W.save(out)
    print('steps', len(ks), 'pictures', len(A), 'first difference', first, 'lag', (p.e.r(p.R['lag_n'], 1)[0] - p.lag0) & 255)
    o.e.q()
    p.e.q()


main()
