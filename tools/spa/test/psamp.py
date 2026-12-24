"""Where a release build's time goes, sampled by the emulator (SameBoy with SB_SAMP: one sample a line, none while the
CPU halts), so the game runs exactly as shipped, on any level, bosses too.
    python3 tools/spa/test/psamp.py ROM LEVEL [FRAMES] [--in NAME] [--lag] [--top N] [--byobj] [--prog ADDR] [--from FRAME]
    [--fight]
The bot of lag.py; by routine: lines a step (2 frames), or with --in NAME by the routine's local labels. --lag: only the
frames of steps that lagged. --fight: ROM a one-level build at a boss (build.py --one --level L --pos X,Y): to and fro
in the arena with jumps, 50 rings always. RAM code (bow.s, WRAM 7) by build.py's BOW labels in the .sym file."""
import bisect
import collections
import os
import struct
import sys
import tempfile
from emu import Emu, ram, ROOT
from samp import symbols


def main():
    a = sys.argv[1:]
    opt = {}
    for k in ('--in', '--top', '--from', '--prog'):
        if k in a:
            i = a.index(k)
            opt[k] = a[i + 1]
            del a[i:i + 2]
    lagm = '--lag' in a
    a = [x for x in a if x != '--lag']
    rom, lv, n = a[0], int(a[1]), int(a[2]) if len(a) > 2 else 1500
    fight = '--fight' in a
    a = [x for x in a if x != '--fight']
    byobj = '--byobj' in a                          # (by the object program running: its address at the slot)
    a = [x for x in a if x != '--byobj']
    fn = tempfile.mktemp()
    os.environ['SB_SAMP'] = fn
    R = ram(rom)
    if byobj or '--prog' in opt:                    # (--prog ADDR: only while the object program there runs)
        os.environ['SB_SAMPO'] = '%X' % R['oi']
    top, loc = symbols(rom)
    e = Emu(rom, core=os.path.join(ROOT, 'build', 'sameboy_samp.so'))
    if fight:
        e.start()
        e.f(400)
        e.f(240 + int(opt.get('--from', 0)), 'r')
    else:
        e.start(R, lv)
        e.f(200)
        e.f(int(opt.get('--from', 0)), 'r')
    marks, bsteps, btk = [], 0, e.r(R['fc_tick'], 1)[0]
    lg = e.r(R['lag_n'], 1)[0]
    lags = []
    for i in range(n):
        t = e.r(R['fc_tick'], 1)[0]
        bsteps += (t - btk) & 255
        btk = t
        if fight:
            e.f(1, ('r' if i % 160 < 80 else 'l') + ('a' if i % 44 < 6 else ''))
            if i % 30 == 0:
                e.P(0, R['rings'], '3200')
        else:
            e.f(1, 'r' if i % 90 < 80 else 'ra')
        l = e.r(R['lag_n'], 1)[0]
        if l != lg:
            lags.append(i)
            lg = l
    e.q()
    d = open(fn, 'rb').read()
    os.unlink(fn)
    s = [struct.unpack_from('<5H', d, k) for k in range(0, len(d) - 9, 10)]
    end = s[-1][0]
    want = None
    if lagm:
        want = {end - n + i + k for i in lags for k in (-2, -1, 0)}
    cnt, cl, tot = collections.Counter(), collections.Counter(), 0

    def name(t, b, pc):
        L = t.get(b, [])
        i = bisect.bisect(L, (pc, '\xff')) - 1
        return L[i][1] if i >= 0 else '%02X:%04X' % (b, pc)
    top = {b: sorted(v) for b, v in top.items()}
    loc = {b: sorted(v) for b, v in loc.items()}
    for fr, lyw, b, pc, st in s:
        if fr <= end - n or want is not None and fr not in want:
            continue
        if pc >= 0xC000:
            b = lyw >> 8 if 0xD000 <= pc < 0xE000 else 0
        tot += 1
        if '--prog' in opt and st != int(opt['--prog'], 16):
            continue
        t = name(top, b, pc)
        if byobj:
            t = 'object %04X' % st if st else 'no object'
        cnt[t] += 1
        if t == opt.get('--in'):
            cl[name(loc, b, pc)] += 1
    st = (len(want) * 2 / 3 / 2) if want else bsteps
    print('%d frames, %d steps, %d lag frames, busy %.0f lines a step' % (n, bsteps, len(lags), tot / max(1, st)))
    for t, c in (cl if '--in' in opt else cnt).most_common(int(opt.get('--top', 40))):
        print('%7.2f  %s' % (c / max(1, st), t))


main()
