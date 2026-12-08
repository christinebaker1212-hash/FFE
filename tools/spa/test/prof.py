"""Step-time profile of a --prof build (src/game.s prof_mk: the line each stage of the game step ended on, the
last 16 steps kept in WRAM 3 $DC00). For each level's bot minute: the steps' length in lines (a step has 2 frames:
298 lines after its V-Blank work) and the worst step's stages.
    python3 tools/spa/build.py --prof --out build/spa_prof.gbc
    python3 tools/spa/test/prof.py build/spa_prof.gbc [FRAMES] [WORKERS]
With a boss build (--one --level 1 --pos 5250,560 --boss1 --prof): prof.py ROM --boss (one more mark: bow.s)."""
import sys
from concurrent.futures import ThreadPoolExecutor
from emu import Emu, ram

NAMES = ['start', 'hd_pause', 'oam+pal', 'sprup', 'fc_up', 'flush', 'hd_res', 'mapcopy', 'plr', 'objload', 'obj',
         'ringc', 'ringa', 'time', 'lvl', 'scroll', 'spr']
BNAMES = NAMES[:15] + ['scroll', 'boss', 'spr']
LONG = 6          # the longest steps listed per level (those of 285 lines or more)


def steps_of(e, seen, nm):
    out = []
    ring = e.R(3, 0xDC00, 1024)
    for k in range(16):
        rec = ring[k * 64:k * 64 + 64]
        key = bytes(rec[:36])
        if key in seen:
            continue
        seen.add(key)
        t = [(rec[2 * j], rec[2 * j + 1]) for j in range(nm)]
        v0 = t[0][1]
        out.append([((v - v0) & 255) * 154 + (ly - 144 if ly >= 144 else ly + 10) for ly, v in t])
    return out


def one(args):
    rom, R, lv, n = args
    e = Emu(rom)
    e.start(R, lv)
    lag0 = e.r(R['lag_n'], 1)[0]
    seen, steps = set(), []
    for i in range(n):
        e.f(1, 'r' if i % 90 < 80 else 'ra')
        if i % 24 == 23:
            steps += steps_of(e, seen, 17)
    lag = (e.r(R['lag_n'], 1)[0] - lag0) & 255
    e.q()
    return lv, lag, steps


def report(lv, lag, steps, names=NAMES):
    last = len(names) - 1
    steps = [s for s in steps if s[last] < 2000]
    if not steps:
        print(lv, 'no steps')
        return
    tot = sorted(s[last] for s in steps)
    w = max(steps, key=lambda s: s[last])
    d = [w[0]] + [w[i] - w[i - 1] for i in range(1, last + 1)]
    print('level %2d: steps %4d lag %d  median %3d  95%% %3d  max %3d lines (of 298)  worst: %s' % (
        lv, len(tot), lag, tot[len(tot) // 2], tot[int(len(tot) * .95)], tot[-1],
        ' '.join('%s %d' % (names[i], d[i]) for i in range(last + 1) if d[i] >= 8)))
    for w in sorted(steps, key=lambda s: -s[last])[:LONG]:
        if w[last] < 285:
            break
        d = [w[0]] + [w[i] - w[i - 1] for i in range(1, last + 1)]
        print('    %3d lines: %s' % (w[last], ' '.join('%s %d' % (names[i], d[i]) for i in range(last + 1) if d[i] >= 8)))


def boss(rom):
    """the boss test build: run right, then jumps to and fro in the arena"""
    R = ram(rom)
    e = Emu(rom)
    e.start()
    seen, steps = set(), []
    lag0 = None
    for i in range(1210):
        e.f(1, 'r' if i < 150 else ('a' if i % 40 < 4 else ('r' if i % 80 < 40 else 'l')))
        if i == 150:
            lag0 = e.r(R['lag_n'], 1)[0]
        if i % 16 == 15 and i > 300 and e.r(R['bo_v'], 1)[0] & 1:
            steps += steps_of(e, seen, 18)
    lag = (e.r(R['lag_n'], 1)[0] - lag0) & 255
    print('violations', e.v())
    e.q()
    report(1, lag, steps, BNAMES)
    b = sorted(s[16] - s[15] for s in steps if s[17] < 2000 and s[16] - s[15] > 2)
    if b:
        print('the boss overlay: %d steps, median %d, most %d lines' % (len(b), b[len(b) // 2], b[-1]))


if __name__ == '__main__':
    rom = sys.argv[1]
    if '--boss' in sys.argv:
        boss(rom)
    else:
        n = int(sys.argv[2]) if len(sys.argv) > 2 else 3600
        R = ram(rom)
        with ThreadPoolExecutor(int(sys.argv[3]) if len(sys.argv) > 3 else 4) as ex:
            for r in ex.map(one, [(rom, R, lv, n) for lv in range(13)]):
                report(*r)
