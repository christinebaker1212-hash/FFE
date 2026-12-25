"""The original beside a port built with --snap (game.s ref_chk -> bgc.s snap: each step's player and camera after
its objects, in cart RAM), compared by the level's step (LevelTime / lvl_time). Unlike orig.py's sampling by
frames, it is exact when the player stage is made ahead (game.s pre_run), also in boss levels.
    python3 tools/spa/build.py roms/spa.ngc --out build/spa_ps.gbc --snap
    python3 tools/spa/test/osnap.py build/spa_ps.gbc LEVEL STEPS [SCRIPT]
SCRIPT as orig.py's ("60:r 20:- 30:ra"; default: right held). The port's keys follow its own pad reads (main.s
read_pad counts them in these builds), so a step made ahead gets its own step's keys."""
import os
import sys
sys.path.insert(0, os.path.dirname(__file__))
from orig import Orig, Port, GTIMER, CAMERA, PLAYER, FIELDS, MASK, val, script
RINGS = 0x67D0                           # (word_67D0)
AT = RG = None
if '--at' in sys.argv:                  # (--at X,Y [--rings N]: both taken there first)
    i = sys.argv.index('--at')
    AT = [int(c) for c in sys.argv[i + 1].split(',')]
    del sys.argv[i:i + 2]
if '--rings' in sys.argv:
    i = sys.argv.index('--rings')
    RG = int(sys.argv[i + 1])
    del sys.argv[i:i + 2]
DM = None
if '--dump' in sys.argv:                # (--dump A-B: the objects near the player at those steps of both)
    i = sys.argv.index('--dump')
    DM = [int(c) for c in sys.argv[i + 1].split('-')]
    del sys.argv[i:i + 2]
SV = None
if '--save' in sys.argv:                # (--save T FILE: the port's state as its step T is seen first, for jit.py --state)
    i = sys.argv.index('--save')
    SV = [int(sys.argv[i + 1]), sys.argv[i + 2]]
    del sys.argv[i:i + 3]
rom, lv, n = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
ks = script(sys.argv[4] if len(sys.argv) > 4 else '%d:r' % n)
n = len(ks)
o, p = Orig(lv, 120), Port(rom, lv, 120)


def om(ad, hx):
    o.e.P((ad - 0x4000) >> 12, 0xD000 + (ad & 0xFFF), hx)


def both():                             # (a step of the original, the port to the same time)
    t = o.time()
    for _ in range(8):
        o.e.f(1)
        if o.time() != t:
            break
    else:                               # (the time stands: a scene)
        p.e.f(8)
        return 0
    for _ in range(40):
        if p.time() >= o.time():
            break
        p.e.f(1)
    return 1


if AT:
    q = o.mem(PLAYER, 0x50)
    x, y = val(q, 0x12, 2), val(q, 0x16, 2)
    for i in range(40 + max(abs(AT[0] - x), abs(AT[1] - y)) // 12):
        x += max(-12, min(12, AT[0] - x))
        y += max(-12, min(12, AT[1] - y))
        hx, hy = '%02X%02X' % (x & 255, x >> 8), '%02X%02X' % (y & 255, y >> 8)
        for f, v in ((0x11, '00'), (0x12, hx), (0x15, '00'), (0x16, hy), (0x18, '000000000000'), (0x3A, hy), (0x3E, '7800')):
            om(PLAYER + f, v)
            p.e.P(0, 0xC400 + f, v)
        both()
    for i in range(80):                 # (on the ground, the camera still)
        both()
    i = 0
    for _ in range(1500):               # (a scene at the place: until the time runs)
        i = i + 1 if both() else 0
        if i > 20:
            break
    if RG is not None:
        om(RINGS, '%02X00' % RG)
        p.e.P(0, p.R['rings'], '%02X00' % RG)
    q, r = o.mem(PLAYER, 0x50), p.e.r(0xC400, 0x50)
    print('at', val(q, 0x12, 2), val(q, 0x16, 2), 'port', val(r, 0x12, 2), val(r, 0x16, 2), 'time', o.time(), p.time())
gt = int.from_bytes(o.mem(GTIMER, 2), 'little') + 1      # (the port counts it after its objects)
p.e.P(0, p.R['g_timer'], '%02X%02X' % (gt & 255, gt >> 8))
p.e.P(0, p.R['rng_s1'], o.mem(0x4D36, 4).hex())     # (the random numbers' state)


def odump(t):
    q = o.mem(PLAYER, 0x50)
    X, Y = val(q, 0x12, 2), val(q, 0x16, 2)
    print('O', t, X, Y, 'spd', val(q, 0x18, 2), val(q, 0x1A, 2), val(q, 0x1C, 2), 'state', q[:3][::-1].hex())
    ad, k = val(o.mem(0x4020, 2), 0, 2), 0
    while 0x4026 <= ad < 0x7000 and k < 60:
        b = o.mem(ad, 0x50)
        if abs(val(b, 0x12, 2) - X) < 90 and abs(val(b, 0x16, 2) - Y) < 90 and ad != PLAYER:
            print('   %X' % ad, val(b, 0x12, 2), val(b, 0x16, 2), b[:3][::-1].hex(), b[0x0B:].hex())
        ad, k = val(b, 6, 2), k + 1


def pdump(t):
    q = p.e.r(0xC400, 0x50)
    X, Y = val(q, 0x12, 2), val(q, 0x16, 2)
    print('P', t, X, Y, 'spd', val(q, 0x18, 2), val(q, 0x1A, 2), val(q, 0x1C, 2), 'state', q[:2][::-1].hex())
    b = p.e.R(4, 0xD100, 28 * 0x80)
    for k in range(28):
        c = b[k * 128:k * 128 + 0x50]
        if (c[0] | c[1]) and abs(val(c, 0x12, 2) - X) < 90 and abs(val(c, 0x16, 2) - Y) < 90:
            print('   %2d' % k, val(c, 0x12, 2), val(c, 0x16, 2), c[:3][::-1].hex(), c[0x0B:].hex())


O, last, half = {}, o.time(), 0
tr = lambda i: ''.join({'a': 'b', 'b': 'a'}.get(c, c) for c in ks[min(i, n - 1)]) or '-'
stop = 0
for i in range(n):                      # (by its own clock: the original has late steps too)
    k = half                            # (frames of this step gone already)
    half = 0
    while k < 2 or (o.time() == last and k < 8 and not stop):
        o.e.f(1, tr(i))
        k += 1
    if o.time() == last:                # (the time stands: a death, the act's end)
        stop = 1
    elif k > 2:                         # (a late one: the rest of its objects in the next frame)
        o.e.f(1, tr(i + 1))
        half = 1
    po = o.mem(PLAYER, 0x50)
    if o.time() < last:                 # (the level anew, after a death: the first time through is compared)
        break
    last = o.time()
    if DM and DM[0] <= last <= DM[1]:
        odump(last)
    O.setdefault(last, (po, o.mem(CAMERA, 4)))   # (the time stands still from a death on: its first step only)
P, last = {}, 0
cnt = int(p.e.cmd('c 100 1'), 16)
rd, rl = 0, p.e.r(0xC780, 1)[0]
for i in range(2 * n + 40):
    p.e.f(1, ks[min(rd, n - 1)] or '-')
    r = p.e.r(0xC780, 1)[0]
    rd, rl = rd + ((r - rl) & 255), r
    if SV and p.time() >= SV[0]:
        p.e.save(SV[1])
        print('saved: time', p.time(), 'keys', ks[min(rd, n - 1)] or '-')
        SV = None
    if DM and DM[0] <= p.time() <= DM[1]:
        pdump(p.time())
    c = int(p.e.cmd('c 100 1'), 16)
    while (c - cnt) & 255 >= 2:         # (the newest entry may be half written at the frame's end)
        b = bytes.fromhex(p.e.cmd('c %X 32' % ((cnt & 7) * 32)))
        pl = bytes(0x0B) + b[:20] + b[27:28] + bytes(3) + b[28:29] + bytes(0x49 - 0x24) + b[20:21] + b[29:31]
        t = val(b, 25, 2)
        if t < last:
            last = 1 << 20
        else:
            last = t
            P.setdefault(t, (pl, b[21:25]))
        cnt = (cnt + 1) & 255
bad = abad = 0
ROMB = open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', '..', 'roms', 'spa.ngc'), 'rb').read()
amap = {}                               # (the port's script addresses -> the original's, as first seen)


def ani(po, pp):                        # Sonic's animation: the script's place, its timer; or the angled frames
    a, q = int.from_bytes(po[0x1E:0x21], 'little'), int.from_bytes(pp[0x1E:0x20], 'little')
    if (a & 0xFFFF == 0xFFFF) != (q == 0xFFFF):
        return 'script %X/%X' % (a, q)
    if q == 0xFFFF:
        return '' if po[0x4A:0x4C] == pp[0x4A:0x4C] else 'frame %s/%s' % (po[0x4A:0x4C].hex(), pp[0x4A:0x4C].hex())
    m = amap.setdefault(q, a)
    if m != a:
        return 'place %X/%X (%X)' % (a, q, m)
    if ROMB[a - 0x200000] == 0x0C and ROMB[a - 0x200000 + 3:a - 0x200000 + 5] == b'\3\0':
        return ''                       # (a picture shown for ever: the timer is not looked at)
    return '' if po[0x23] in (pp[0x23], 255) else 'timer %d/%d' % (po[0x23], pp[0x23])


for t in sorted(O):
    if t not in P: continue
    (po, co), (pp, cp) = O[t], P[t]
    d = [f for f, of, ln in FIELDS if (val(po, of, ln) ^ val(pp, of, ln)) & MASK.get(f, 0xFFFF)]
    if co != cp: d.append('camera')
    if d:
        bad += 1
        if bad <= 20:
            print('time %d' % t, '  '.join('%s %d/%d' % (f, val(po, of, ln), val(pp, of, ln)) for f, of, ln in FIELDS if f in d),
                  'camera %s/%s' % (co.hex(), cp.hex()) if 'camera' in d else '')
    x = ani(po, pp)
    if x:
        abad += 1
        if abad <= 12: print('time %d ani' % t, x)
print('compared', len(set(O) & set(P)), 'of', len(O), 'differ', bad, 'ani', abad, 'lag', (p.e.r(p.R['lag_n'], 1)[0] - p.lag0) & 255)
