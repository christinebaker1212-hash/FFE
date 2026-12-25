"""Every kind of object, played with: Sonic put above it in both games, dropped, the same keys; each step's player and
camera compared (as osnap.py, whose --snap build it needs), one place after the other in the same run.
    python3 tools/spa/test/drop.py ROM LEVEL LIST [--only NAME]
LIST: a file of lines "LEVEL|NAME|X,Y|SCRIPT" (those of the level, sorted by X).
A life lost in either: the next places in a run started anew."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from orig import Orig, Port, GTIMER, CAMERA, PLAYER, FIELDS, MASK, val, script

rom, lv = sys.argv[1], int(sys.argv[2])
only = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else None
L = [l.strip().split('|') for l in open(sys.argv[3])]
L = [(n, [int(c) for c in xy.split(',')], script(k)) for l, n, xy, k in L if int(l) == lv and (not only or n in only)]
L.sort(key=lambda a: a[1][0])
o = p = None


def om(ad, hx):
    o.e.P((ad - 0x4000) >> 12, 0xD000 + (ad & 0xFFF), hx)


def both():
    t = o.time()
    for _ in range(8):
        o.e.f(1)
        if o.time() != t:
            break
    else:
        return 0
    for _ in range(40):
        if p.time() >= o.time():
            break
        p.e.f(1)
    return o.time() > t and p.time() == o.time()


def travel(X, Y):
    """both to X, Y: 12 px a step at most (their cameras follow); 0 when one of them is not in play"""
    p.e.cmd('p FF75 10')
    q = o.mem(PLAYER, 0x50)
    x, y = val(q, 0x12, 2), val(q, 0x16, 2)
    miss = 0
    for i in range(12 + max(abs(X - x), abs(Y - y)) // 12):
        x += max(-12, min(12, X - x))
        y += max(-12, min(12, Y - y))
        hx, hy = '%02X%02X' % (x & 255, x >> 8), '%02X%02X' % (y & 255, y >> 8)
        for f, v in ((0x0B, '00'), (0x10, '000000'[:4]), (0x12, hx), (0x15, '00'), (0x16, hy), (0x18, '000000000000'),
                     (0x3A, hy), (0x3E, '7800')):
            if f == 0x0B:
                continue
            om(PLAYER + f, v)
            p.e.P(0, 0xC400 + f, v)
        if not both():
            miss += 1
            if miss > 40:
                return 0
    for f, v in ((0x11, '00' + hx), (0x15, '00' + hy), (0x18, '000000000000')):
        om(PLAYER + f, v)
        p.e.P(0, 0xC400 + f, v)
    om(0x67D0, '3200')
    p.e.P(0, p.R['rings'], '3200')
    gt = int.from_bytes(o.mem(GTIMER, 2), 'little')
    p.e.P(0, p.R['g_timer'], '%02X%02X' % (gt & 255, gt >> 8))
    p.e.P(0, p.R['rng_s1'], o.mem(0x4D36, 4).hex())
    p.e.P(0, p.R['ctr_a'], o.mem(0x6930, 1).hex())
    p.e.P(0, p.R['ctr_b'], o.mem(0x6932, 1).hex())
    return 1


def play(ks):
    n = len(ks)
    O, last, half, t0 = {}, o.time(), 0, o.time()
    tr = lambda i: ''.join({'a': 'b', 'b': 'a'}.get(c, c) for c in ks[min(i, n - 1)]) or '-'
    dead = 0
    for i in range(n):
        k, half = half, 0
        while k < 2 or (o.time() == last and k < 8):
            o.e.f(1, tr(i))
            k += 1
        if o.time() <= last:
            dead = 1
            break
        if k > 2:
            o.e.f(1, tr(i + 1))
            half = 1
        last = o.time()
        O[last] = (o.mem(PLAYER, 0x50), o.mem(CAMERA, 4))
    P, cnt = {}, int(p.e.cmd('c 100 1'), 16)
    rd, rl, pt = 0, p.e.r(0xC780, 1)[0], t0
    for i in range(2 * n + 40):
        p.e.f(1, ks[min(rd, n - 1)] or '-')
        if i == 6:
            p.e.cmd('p FF75 0')
        r = p.e.r(0xC780, 1)[0]
        rd, rl = rd + ((r - rl) & 255), r
        c = int(p.e.cmd('c 100 1'), 16)
        while (c - cnt) & 255 >= 2:
            b = bytes.fromhex(p.e.cmd('c %X 32' % ((cnt & 7) * 32)))
            pl = bytes(0x0B) + b[:20] + b[27:28] + bytes(3) + b[28:29] + bytes(0x49 - 0x24) + b[20:21] + b[29:31]
            t = val(b, 25, 2)
            if t > pt:
                P.setdefault(t, (pl, b[21:25]))
            cnt = (cnt + 1) & 255
        if p.time() < t0 or p.time() > last + 1:
            break
    bad, first = 0, ''
    for t in sorted(O):
        if t not in P:
            continue
        (po, co), (pp, cp) = O[t], P[t]
        d = [f for f, of, ln in FIELDS if (val(po, of, ln) ^ val(pp, of, ln)) & MASK.get(f, 0xFFFF)]
        if co != cp:
            d.append('camera')
        if d:
            bad += 1
            if bad <= 2:
                first += '\n      step %d of %d: ' % (t - t0, n) + '  '.join('%s %d/%d' % (f, val(po, of, ln), val(pp, of, ln))
                                                                       for f, of, ln in FIELDS if f in d) + (' camera' if co != cp else '')
    m = len(set(O) & set(P))
    if m < len(O) - 2:
        first += '\n      only %d of %d steps in the port' % (m, len(O))
    return bad, m, first, dead or p.time() < t0 or p.e.r(p.R['death'], 1)[0]


lag = 0
for name, (x, y), ks in L:
    if o is None:
        o, p = Orig(lv, 120), Port(rom, lv, 120)
    if not travel(x, y):
        print(name, x, y, 'not reached', flush=True)
        o = None
        continue
    l0 = p.e.r(p.R['lag_n'], 1)[0]
    bad, m, first, dead = play(ks)
    lg = (p.e.r(p.R['lag_n'], 1)[0] - l0) & 255
    print('%-10s %5d %5d  steps %3d  differ %3d  lag %d%s%s' % (name, x, y, m, bad, lg, '  dead' if dead else '', first), flush=True)
    if dead or bad:
        o = None
print('done', flush=True)
