"""The player's step made ahead (game.s pre_run), stopped by the V-Blank at every place it can be: the state after the
step must always be the same. A --snap build (main.s snap_jit).
    python3 tools/spa/test/jit.py build/spa_ps.gbc LEVEL "SCRIPT" T[,T..] [--fine N] [--from LINE] [--to LINE]
--obj [--from B --to B]: the wait before the objects instead, B x 256 + c times 4 cycles.
The step after the level's step T is begun at each line from --from (100) to 143, at every N-th (12) 4 cycles."""
import os
import sys
import tempfile
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from orig import Port, val, script

a = sys.argv
rom, lv, ks, ts = a[1], int(a[2]), script(a[3]), [int(t) for t in a[4].split(',')]
fine = int(a[a.index('--fine') + 1]) if '--fine' in a else 12
fr = int(a[a.index('--from') + 1]) if '--from' in a else 100
to = int(a[a.index('--to') + 1]) if '--to' in a else 144
p = Port(rom, lv, 120)
e, R = p.e, p.R
if '--rng' in a:
    e.P(0, R['rng_s1'], a[a.index('--rng') + 1])
rd, rl = 0, e.r(0xC780, 1)[0]
st = tempfile.mktemp('.st')


OB = '--obj' in a                       # (--obj: the wait before the objects instead)


def run(k, line, c):                    # (four frames on: the entries of the steps' states)
    e.load(st)
    e.cmd('p %s %X' % ('FF74' if OB else 'FF72', line))
    e.cmd('p FF73 %X' % c)
    e.f(5, k)
    b = bytes.fromhex(e.cmd('c 0 256'))
    return {val(b, 32 * i + 25, 2): b[32 * i:32 * i + 25] for i in range(8)}


bad = n = 0
ST = a[a.index('--state') + 1] if '--state' in a else None      # (osnap.py --save's: SCRIPT its keys, T its time)
if OB:
    fr, to = (0 if fr == 100 else fr), (16 if to == 144 else to)
for T in ts:
    while not ST and p.time() < T:
        e.f(1, ks[min(rd, len(ks) - 1)] or '-')
        r = e.r(0xC780, 1)[0]
        rd, rl = rd + ((r - rl) & 255), r
    if ST:
        e.load(ST)
    e.save(st)
    k = ks[min(rd, len(ks) - 1)] or '-'
    ref = run(k, 0, 0)
    for line in range(fr, to):
        for c in range(0, 256 if OB else 57, fine):
            q = run(k, line, c)
            n += 1
            for t in (T + 1, T + 2):
                if t in q and t in ref and q[t] != ref[t]:
                    bad += 1
                    if bad <= 12:
                        print('T', t, 'line', line, c, ref[t].hex(), q[t].hex())
                    break
os.path.exists(st) and os.remove(st)
print('runs', n, 'different', bad)
