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
from orig import Orig, Port, GTIMER, CAMERA, FIELDS, MASK, val, script
rom, lv, n = sys.argv[1], int(sys.argv[2]), int(sys.argv[3])
ks = script(sys.argv[4] if len(sys.argv) > 4 else '%d:r' % n)
n = len(ks)
o, p = Orig(lv, 120), Port(rom, lv, 120)
gt = int.from_bytes(o.mem(GTIMER, 2), 'little')
p.e.P(0, p.R['g_timer'], '%02X%02X' % (gt & 255, gt >> 8))
O, last = {}, 0
for i in range(n):
    po = o.step(ks[i])
    if o.time() < last:                 # (the level anew, after a death: the first time through is compared)
        break
    last = o.time()
    O.setdefault(last, (po, o.mem(CAMERA, 4)))   # (the time stands still from a death on: its first step only)
P, last = {}, 0
cnt = int(p.e.cmd('c 100 1'), 16)
rd, rl = 0, p.e.r(0xC780, 1)[0]
for i in range(2 * n + 40):
    p.e.f(1, ks[min(rd, n - 1)] or '-')
    r = p.e.r(0xC780, 1)[0]
    rd, rl = rd + ((r - rl) & 255), r
    c = int(p.e.cmd('c 100 1'), 16)
    while (c - cnt) & 255 >= 2:         # (the newest entry may be half written at the frame's end)
        b = bytes.fromhex(p.e.cmd('c %X 32' % ((cnt & 7) * 32)))
        pl = bytes(0x0B) + b[:20] + bytes(0x49 - 0x1F) + b[20:21]
        t = val(b, 25, 2)
        if t < last:
            last = 1 << 20
        else:
            last = t
            P.setdefault(t, (pl, b[21:25]))
        cnt = (cnt + 1) & 255
bad = 0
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
print('compared', len(set(O) & set(P)), 'of', len(O), 'differ', bad, 'lag', (p.e.r(p.R['lag_n'], 1)[0] - p.lag0) & 255)
