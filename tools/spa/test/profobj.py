"""Object programs' time in a --profobj build (src/obj.s prof_o1: lines per program, WRAM 7 $DC00): the bot's FRAMES
frames on level LV, then the programs by their longest single run.
    python3 tools/spa/build.py --profobj --out build/spa_po.gbc
    python3 tools/spa/test/profobj.py build/spa_po.gbc LV [FRAMES] [--period N] [--from FRAME]
--period: lag.py's --steps bot (a jump every N player steps); --from: the table cleared at that frame"""
import re
import sys
from emu import Emu, ram

if __name__ == '__main__':
    rom, lv = sys.argv[1], int(sys.argv[2])
    n = int(sys.argv[3]) if len(sys.argv) > 3 and not sys.argv[3].startswith('--') else 600
    period = int(sys.argv[sys.argv.index('--period') + 1]) if '--period' in sys.argv else 0
    frm = int(sys.argv[sys.argv.index('--from') + 1]) if '--from' in sys.argv else 0
    R = ram(rom)
    names = {}
    for l in open(re.sub(r'\.gbc$', '.sym', rom)):
        m = re.match(r'([0-9a-f]+):([0-9a-f]{4}) (\S+)', l)
        if m and '.' not in m.group(3):
            names[(int(m.group(1), 16), int(m.group(2), 16))] = m.group(3)
    e = Emu(rom)
    e.start()
    if lv:                                          # (the table cleared: this level's start and play only)
        e.P(0, R['cur_level'], '%02X' % (lv - 1))
        e.P(0, R['lvl_state'], '04')
        e.f(2)
    e.P(7, 0xDC00, '00' * 512)
    e.f(298 if lv else 0)
    steps, tk = 0, e.r(R['fc_tick'], 1)[0]
    for i in range(n):
        if i == frm and frm:
            e.P(7, 0xDC00, '00' * 512)
        if period:
            t0 = e.r(R['fc_tick'], 1)[0]
            steps += (t0 - tk) & 255
            tk = t0
            k = steps + e.r(R['pre_f'], 1)[0]
            e.f(1, 'r' if k % period < period - 5 else 'ra')
        else:
            e.f(1, 'r' if i % 90 < 80 else 'ra')
    t = e.R(7, 0xDC00, 512)
    e.q()
    rows = []
    for k in range(64):
        a, b, mx, tot, st = t[8 * k] | t[8 * k + 1] << 8, t[8 * k + 2], t[8 * k + 3], t[8 * k + 4] | t[8 * k + 5] << 8, t[8 * k + 6] | t[8 * k + 7] << 8
        if a:
            rows.append((mx, tot, st, names.get((b, a)) or names.get((0, a)) or '%02X:%04X' % (b, a)))
    for mx, tot, st, nm in sorted(rows, reverse=True):
        print('%-24s most %3d lines, %5d lines in %5d runs' % (nm, mx, tot, st))
