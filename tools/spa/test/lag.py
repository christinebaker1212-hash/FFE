"""Lag check: a minute of a simple bot (right, a jump every 90 frames) on each level; the lag frames counted
(lag_n: a game step that ran past its two frames), the VRAM/OAM checker's violations, where the camera got to.
    python3 tools/spa/test/lag.py [ROM] [FRAMES] [WORKERS]"""
import sys
from concurrent.futures import ThreadPoolExecutor
from emu import Emu, ram, ROOT


def one(args):
    rom, R, lv, n = args
    e = Emu(rom)
    e.start(R, lv)
    last = e.r(R['lag_n'], 1)[0]
    lags, where = 0, []
    for i in range(n):
        e.f(1, 'r' if i % 90 < 80 else 'ra')
        if i % 30 == 29:
            l = e.r(R['lag_n'], 1)[0]
            if l != last:
                lags += (l - last) & 255
                where.append((i, int.from_bytes(e.r(R['cam_x'], 2), 'little')))
                last = l
    r = 'level %2d: lag %2d, violations %s, camera X %5d, lag at (frame, X) %s' % (
        lv, lags, e.v(), int.from_bytes(e.r(R['cam_x'], 2), 'little'), where[:6])
    e.q()
    return r


if __name__ == '__main__':
    rom = sys.argv[1] if len(sys.argv) > 1 else ROOT + '/build/spa.gbc'
    n = int(sys.argv[2]) if len(sys.argv) > 2 else 3600
    R = ram(rom)
    with ThreadPoolExecutor(int(sys.argv[3]) if len(sys.argv) > 3 else 4) as ex:
        for r in ex.map(one, [(rom, R, lv, n) for lv in range(13)]):
            print(r)
