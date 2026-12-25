"""Every kind of object, played with: Sonic put above it in both games, dropped, the same keys; each step's player and
camera compared (as osnap.py, whose --snap build it needs), one place after the other in the same run.
    python3 tools/spa/test/drop.py ROM LEVEL LIST [--only NAME] [--dump A-B: the objects near him at those steps]
LIST: a file of lines "LEVEL|NAME|X,Y|SCRIPT" (those of the level, sorted by X).
A life lost in either: the next places in a run started anew."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from orig import Orig, Port, GTIMER, CAMERA, PLAYER, FIELDS, MASK, val, script

rom, lv = sys.argv[1], int(sys.argv[2])
only = sys.argv[sys.argv.index('--only') + 1].split(',') if '--only' in sys.argv else None
DM = [int(c) for c in sys.argv[sys.argv.index('--dump') + 1].split('-')] if '--dump' in sys.argv else None
L = [l.strip().split('|') for l in open(sys.argv[3])]
L = [(n, [int(c) for c in xy.split(',')], script(k)) for l, n, xy, k in L if int(l) == lv and (not only or n in only)]
L.sort(key=lambda a: a[1][0])
o = p = None
SA = '--samp' in sys.argv               # (--samp [--in NAME] [--byobj]: where the late steps' time goes, as psamp.py)
if SA:
    import collections
    import struct
    import tempfile
    from emu import ram, ROOT
    from samp import symbols
    SF = tempfile.mktemp()
    os.environ['SBSH_CORE'] = os.path.join(ROOT, 'build', 'sameboy_samp.so')
    os.environ['SB_SAMP'] = SF
    if '--byobj' in sys.argv:
        os.environ['SB_SAMPO'] = '%X' % ram(rom)['oi']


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


def travel(X, Y, way=0):
    """both to X, Y: 12 px a step at most (their cameras follow); way 0 straight, 1 up / down first, 2 across
    first; 0 when one of them is not in play"""
    p.e.cmd('p FF75 10')
    q = o.mem(PLAYER, 0x50)
    x, y = val(q, 0x12, 2), val(q, 0x16, 2)
    miss = 0
    n = 12 + (max(abs(X - x), abs(Y - y)) if way == 0 else abs(X - x) + abs(Y - y) + 24) // 12
    for i in range(n + 60):
        if i >= n and p.time() == o.time():     # (let go at the same time in both)
            break
        dx, dy = max(-12, min(12, X - x)), max(-12, min(12, Y - y))
        x += dx if way != 1 or not dy else 0
        y += dy if way != 2 or not dx else 0
        hx, hy = '%02X%02X' % (x & 255, x >> 8), '%02X%02X' % (y & 255, y >> 8)
        om(PLAYER, 'C6AA39')            # (free of what held him: PlrState .. p_leave)
        p.e.P(0, 0xC400, LEAVE)
        for f, v in ((0x0B, '00'), (0x10, '000000'[:4]), (0x12, hx), (0x15, '00'), (0x16, hy), (0x18, '000000000000'),
                     (0x3A, hy), (0x3E, '7800')):
            om(PLAYER + f, '03' if f == 0x0B else v)            # (in the air)
            p.e.P(0, 0xC400 + f, '02' if f == 0x0B else v)
        if p.time() > o.time():
            for _ in range(8):
                o.e.f(1)
                if o.time() >= p.time():
                    break
        elif not both():
            miss += 1
            if miss > 6:
                return 0
    for f, v in ((0x11, '00' + hx), (0x15, '00' + hy), (0x18, '000000000000')):
        om(PLAYER + f, v)
        p.e.P(0, 0xC400 + f, v)
    om(PLAYER + 0x49, '00')
    p.e.P(0, 0xC449, '00')
    om(0x67D0, '3200')
    p.e.P(0, p.R['rings'], '3200')
    gt = int.from_bytes(o.mem(GTIMER, 2), 'little') + p.time() - o.time() + 1    # (the port counts after its objects)
    p.e.P(0, p.R['g_timer'], '%02X%02X' % (gt & 255, gt >> 8))
    p.e.P(0, p.R['rng_s1'], o.mem(0x4D36, 4).hex())
    return 1


NF = [0]
LEAVE = [l.split()[0].split(':')[1] for l in open(rom[:-4] + '.sym') if l.split()[1:2] == ['p_leave']][0]
LEAVE = LEAVE[2:] + LEAVE[:2]


def dump(w, t):
    if not DM or not DM[0] <= t <= DM[1]:
        return
    b = o.mem(0x4000, 0x3000) if w == 'O' else p.e.R(4, 0xD100, 28 * 0x80)
    q = o.mem(PLAYER, 0x50) if w == 'O' else p.e.r(0xC400, 0x50)
    X, Y = val(q, 0x12, 2), val(q, 0x16, 2)
    print(w, t, 'gt', val(b, 0, 2) if w == 'O' else val(p.e.r(p.R['g_timer'], 2), 0, 2), X, '%d.%02X' % (Y, q[0x15]), 'spd', *(val(q, i, 2) for i in (0x18, 0x1A, 0x1C)), 'fl %02X' % q[0x0B], 'pl', q[:4].hex(), q[0x20:0x50].hex())
    if w == 'O':
        ad, k, R = val(b, 0x20, 2), 0, []
        while 0x4026 <= ad < 0x7000 and k < 60:
            if ad != PLAYER:
                R.append(('%X' % ad, b[ad - 0x4000:ad - 0x4000 + 0x50]))
            ad, k = val(b, ad - 0x4000 + 6, 2), k + 1
    else:
        R = [('%4d' % k, b[k * 128:k * 128 + 0x50]) for k in range(28) if b[k * 128] | b[k * 128 + 1]]
    for n, c in R:
        if abs(val(c, 0x12, 2) - X) < 70 and abs(val(c, 0x16, 2) - Y) < 70:
            print('   ', n, val(c, 0x12, 2), val(c, 0x16, 2), c[:3][::-1].hex(), c[0x0B:].hex())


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
        dump('O', last - t0)
        O[last] = (o.mem(PLAYER, 0x50), o.mem(CAMERA, 4))
    FR.clear()
    LG, lp = [], p.e.r(p.R['lag_n'], 1)[0]
    P, cnt = {}, int(p.e.cmd('c 100 1'), 16)
    rd, rl, pt = 0, p.e.r(0xC780, 1)[0], t0
    for i in range(2 * n + 40):
        p.e.f(1, ks[min(rd, n - 1)] or '-')
        dump('P', p.time() - t0)
        lc = p.e.r(p.R['lag_n'], 1)[0]
        if lc != lp:
            FR.append(i)
            LG.append((p.time() - t0, val(p.e.r(0xC412, 2), 0, 2), val(p.e.r(0xC416, 2), 0, 2)))
            lp = lc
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
        NF[0] = i + 1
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
    if len(LG) > 9:
        first += '\n      late steps: ' + ' '.join('%d(%d,%d)' % a for a in LG[::max(1, len(LG) // 9)])
    m = len(set(O) & set(P))
    if m < len(O) - 2:
        first += '\n      only %d of %d steps in the port' % (m, len(O))
    return bad, m, first, dead or p.time() < t0 or p.e.r(p.R['death'], 1)[0]


def prof(n):
    import bisect
    p.e.q()
    d = open(SF, 'rb').read()
    os.unlink(SF)
    s = [struct.unpack_from('<5H', d, k) for k in range(0, len(d) - 9, 10)]
    end = s[-1][0]
    want = {end - n + 1 + i + k for i in FR for k in (-2, -1, 0)}
    top, loc = symbols(rom)
    top, loc = {b: sorted(v) for b, v in top.items()}, {b: sorted(v) for b, v in loc.items()}
    IN = sys.argv[sys.argv.index('--in') + 1] if '--in' in sys.argv else None

    def nm(t, b, pc):
        l = t.get(b, [])
        i = bisect.bisect(l, (pc, '\xff')) - 1
        return l[i][1] if i >= 0 else '%02X:%04X' % (b, pc)
    c = collections.Counter()
    for fr, lyw, b, pc, st in s:
        if fr in want:
            if pc >= 0xC000:
                b = lyw >> 8 if 0xD000 <= pc < 0xE000 else 0
            t = nm(top, b, pc)
            if '--byobj' in sys.argv:
                t = 'object %04X' % st if st else 'no object'
            if IN:
                if t != IN:
                    continue
                t = nm(loc, b, pc)
            c[t] += 1
    print('%d late steps, lines each: %.0f' % (len(FR), sum(c.values()) / max(1, len(FR))))
    for t, k in c.most_common(36):
        print('%7.1f  %s' % (k / max(1, len(FR)), t))


FR = []
lag = 0
for name, (x, y), ks in L:
    for way in (0, 1, 2):
        if o is None:
            o, p = Orig(lv, 120), Port(rom, lv, 120)
        if travel(x, y, way):
            break
        o = None
    if o is None:
        print(name, x, y, 'not reached', flush=True)
        continue
    l0 = p.e.r(p.R['lag_n'], 1)[0]
    bad, m, first, dead = play(ks)
    if SA:
        prof(NF[0])
        break
    lg = (p.e.r(p.R['lag_n'], 1)[0] - l0) & 255
    print('%-10s %5d %5d  steps %3d  differ %3d  lag %d%s%s' % (name, x, y, m, bad, lg, '  dead' if dead else '', first), flush=True)
    if dead or bad:
        o = None
print('done', flush=True)
