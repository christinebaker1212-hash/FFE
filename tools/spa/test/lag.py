"""Lag check: a minute of a simple bot (right, a jump every 90 frames) on each level; the lag frames counted
(lag_n: a game step that ran over by a frame or more; late pictures, late_n: one that ran over by
less, the game's pace kept, the picture between left out: tails.s late_chk), the VRAM/OAM checker's violations, where the camera got to,
and whether the game stopped stepping (a hang).
    python3 tools/spa/test/lag.py [ROM] [FRAMES] [WORKERS] [--steps [--period N]] [--levels A,B,..]
--steps: the bot's input by the player's game step (a jump every 45 steps), not by frame: the same route in every
build, whatever its lag, so two builds' lag can be compared (by frame, a lag frame moves every later jump)."""
import sys
from concurrent.futures import ThreadPoolExecutor
from emu import Emu, ram, ROOT


def one(args):
    rom, R, lv, n = args
    e = Emu(rom)
    e.start(R, lv)
    last = e.r(R['lag_n'], 1)[0]
    lags, where, late, LN = 0, [], 0, R.get('late_n')
    n0 = e.r(LN, 1)[0] if LN else 0
    tick, still, froze = e.r(R['fc_tick'], 1)[0], 0, None
    steps, tk = 0, tick
    for i in range(n):
        if BYSTEP:                                  # (the player's step to come: the steps made + the one made ahead)
            t = e.r(R['fc_tick'], 1)[0]
            steps += (t - tk) & 255
            tk = t
            k = steps + e.r(R['pre_f'], 1)[0]
            e.f(1, 'r' if k % PERIOD < PERIOD - 5 else 'ra')
        else:
            e.f(1, 'r' if i % 90 < 80 else 'ra')
        if LN and i % 30 == 29:
            t = e.r(LN, 1)[0]
            late += (t - n0) & 255
            n0 = t
        if i % 30 == 29:
            t = e.r(R['fc_tick'], 1)[0]             # (no game step for 10 seconds: a hang, or the game is over)
            still = still + 1 if t == tick else 0
            tick = t
            if still == 20 and froze is None:
                froze = i - 600
            l = e.r(R['lag_n'], 1)[0]
            if l != last:
                lags += (l - last) & 255
                where.append((steps if BYSTEP else i, int.from_bytes(e.r(R['cam_x'], 2), 'little')))
                last = l
    r = 'level %2d: lag %2d, late pictures %3d, violations %s, camera X %5d, lag at (%s, X) %s%s' % (
        lv, lags, late, e.v(), int.from_bytes(e.r(R['cam_x'], 2), 'little'), 'step' if BYSTEP else 'frame', where[:6],
        '' if froze is None else '  NO GAME STEPS from frame %d on' % froze)
    e.q()
    return r


BYSTEP = '--steps' in sys.argv
if BYSTEP:
    sys.argv.remove('--steps')
PERIOD = 45                                         # (--period N: a jump every N steps, with --steps)
if '--period' in sys.argv:
    i = sys.argv.index('--period')
    PERIOD = int(sys.argv[i + 1])
    del sys.argv[i:i + 2]

LEVELS = list(range(13))                            # (--levels A,B,..: only those)
if '--levels' in sys.argv:
    i = sys.argv.index('--levels')
    LEVELS = [int(x) for x in sys.argv[i + 1].split(',')]
    del sys.argv[i:i + 2]

if __name__ == '__main__':
    rom = sys.argv[1] if len(sys.argv) > 1 else ROOT + '/build/spa.gbc'
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 3600
    R = ram(rom)
    with ThreadPoolExecutor(int(sys.argv[3]) if len(sys.argv) > 3 else 4) as ex:
        for r in ex.map(one, [(rom, R, lv, n) for lv in LEVELS]):
            print(r)
