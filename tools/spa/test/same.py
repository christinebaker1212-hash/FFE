"""Two builds side by side with the same input (the lag check's bot): the pictures compared every STEP game steps on
each level (changes to the engine's speed must not change what is shown; a tile arriving a frame apart shows as a
difference at one point only), and each build's lag frames.
    python3 tools/spa/test/same.py ROM_A ROM_B [FRAMES] [STEP] [WORKERS]"""
import os
import sys
from concurrent.futures import ThreadPoolExecutor
from emu import Emu, ram


class Run:
    """an emulator driven by its game steps (fc_tick): the bot's input and the sample points go by step, so that a
    lag frame or a load a frame longer in one build does not put the two runs apart"""
    def __init__(self, rom, lv):
        self.e, self.R = Emu(rom), ram(rom)
        self.e.start()
        self.e.P(0, self.R['cur_level'], '%02X' % ((lv - 1) & 255))      # the level loaded anew: its first step is step 1
        self.e.P(0, self.R['lvl_state'], '04')
        idle, t = 0, self.e.r(self.R['fc_tick'], 1)[0]
        for i in range(2000):
            self.e.f(1)
            u = self.e.r(self.R['fc_tick'], 1)[0]
            if u != t and idle >= 8:
                break
            idle = idle + 1 if u == t else 0
            t = u
        self.t = u
        self.steps = 1
        self.lag0 = self.e.r(self.R['lag_n'], 1)[0]
        self.dead = False                           # (no step for 20 s: the game is over)
        self.lag0 = self.e.r(self.R['lag_n'], 1)[0]

    def to(self, k):
        idle = 0
        while self.steps < k and not self.dead:
            self.e.f(1, 'r' if self.steps % 45 < 40 else 'ra')
            t = self.e.r(self.R['fc_tick'], 1)[0]
            idle = idle + 1 if t == self.t else 0
            self.dead = idle > 1200
            self.steps += (t - self.t) & 255
            self.t = t

    def pic(self, f):
        self.e.cmd('s ' + f)
        return open(f, 'rb').read()

    def lag(self):
        return (self.e.r(self.R['lag_n'], 1)[0] - self.lag0) & 255


def one(args):
    ra, rb, lv, n, st = args
    rs = [Run(ra, lv), Run(rb, lv)]
    diff, pts = [], 0
    tmp = '/tmp/same_%d_%d_' % (os.getpid(), lv)
    for k in range(st, n // 2, st):
        pic = []
        for j, r in enumerate(rs):
            r.to(k)
            pic.append(r.pic('%s%d.ppm' % (tmp, j)))
        if rs[0].dead or rs[1].dead:
            break
        pts += 1
        if pic[0] != pic[1]:
            diff.append(k)
    lag = [r.lag() for r in rs]
    for r in rs:
        r.e.q()
    for j in (0, 1):
        try:
            os.remove('%s%d.ppm' % (tmp, j))
        except OSError:
            pass
    return 'level %2d: %d of %d pictures differ (at steps %s); lag %d -> %d' % (lv, len(diff), pts, diff[:8], lag[0], lag[1])


if __name__ == '__main__':
    ra, rb = sys.argv[1], sys.argv[2]
    n = int(sys.argv[3]) if len(sys.argv) > 3 else 3600
    st = int(sys.argv[4]) if len(sys.argv) > 4 else 7
    with ThreadPoolExecutor(int(sys.argv[5]) if len(sys.argv) > 5 else 2) as ex:
        for r in ex.map(one, [(ra, rb, lv, n, st) for lv in range(13)]):
            print(r)
