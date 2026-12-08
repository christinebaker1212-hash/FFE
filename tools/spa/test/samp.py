"""Where the time goes, from a --samp build (src/main.s samp_isr: the timer samples the program counter every
2000 M-cycles into WRAM 7 $D400-$DEFF): the bot's FRAMES frames on level LV, the samples by routine (and by local
label with --loc); --in NAME: only the samples taken with routine NAME (a top-level label) on... the samples whose
own routine is NAME.
    python3 tools/spa/build.py --samp --out build/spa_samp.gbc
    python3 tools/spa/test/samp.py build/spa_samp.gbc LV [FRAMES] [--loc] [--in NAME] [--all] [--from FRAME] [--byobj]
    [--prog NAME]
--prog: only the samples taken while an object with that program (as --byobj names it) ran; --byobj: the samples in the object loop by the object's program; --from: only from that frame on"""
import bisect
import collections
import re
import sys
from emu import Emu, ram


def symbols(rom):
    top, loc = {}, {}
    for l in open(re.sub(r'\.gbc$', '.sym', rom)):
        m = re.match(r'([0-9a-f]+):([0-9a-f]{4}) (\S+)', l)
        if m:
            b, a, n = int(m.group(1), 16), int(m.group(2), 16), m.group(3)
            loc.setdefault(b, []).append((a, n))
            if '.' not in n:
                top.setdefault(b, []).append((a, n))
    for d in (top, loc):
        for b in d:
            d[b].sort()
    return top, loc


def name(tab, bank, pc):
    b = 0 if pc < 0x4000 else bank
    if pc >= 0x8000:
        return 'RAM %04X' % (pc & 0xFFC0)
    t = tab.get(b)
    if not t:
        return '%02X:%04X' % (b, pc & 0xFF00)
    i = bisect.bisect_right(t, (pc, '~')) - 1
    return t[i][1] if i >= 0 else '%02X:%04X' % (b, pc)


if __name__ == '__main__':
    rom, lv = sys.argv[1], int(sys.argv[2])
    a = [x for i, x in enumerate(sys.argv[3:]) if not x.startswith('--') and sys.argv[i + 2] not in ('--in', '--from', '--prog')]
    n = int(a[0]) if a else 1800
    only = sys.argv[sys.argv.index('--in') + 1] if '--in' in sys.argv else None
    R = ram(rom)
    top, loc = symbols(rom)
    e = Emu(rom)
    e.start(R, lv)
    cnt, cl = collections.Counter(), collections.Counter()
    last = None
    lagm = '--lag' in sys.argv                      # (only the 5 frames before each lag frame found)
    frm = int(sys.argv[sys.argv.index('--from') + 1]) if '--from' in sys.argv else 0
    byobj = '--byobj' in sys.argv                   # (by the object program running: the slot's, read with the samples)
    n0 = n - frm
    prog = sys.argv[sys.argv.index('--prog') + 1] if '--prog' in sys.argv else None     # (only that program's objects)
    pr = lambda prg, o: (prg[o * 0x80 + 2], prg[o * 0x80] | prg[o * 0x80 + 1] << 8)
    inobj = '--inobj' in sys.argv                   # (only the samples taken in the object loop)
    lg = e.r(R['lag_n'], 1)[0]
    for i in range(n):
        e.f(1, 'r' if i % 90 < 80 else 'ra')
        if lagm:
            l = e.r(R['lag_n'], 1)[0]
            if l != lg:
                lg = l
                p = int.from_bytes(e.R(7, 0xDFF0, 2), 'little')
                ring = e.R(7, 0xD400, 0xB00)
                k = (p - 0xD400) // 8
                for j in range(88):
                    q = (k - 1 - j) % 0x160
                    sm = ring[q * 8:q * 8 + 8]
                    pc, bank = sm[0] | sm[1] << 8, sm[6]
                    t = name(top, bank, pc)
                    cnt[t] += 1
                    if only is None or t == only:
                        cl[name(loc, bank, pc)] += 1
        elif i % 12 == 11 and i >= frm:
            p = int.from_bytes(e.R(7, 0xDFF0, 2), 'little')
            ring = e.R(7, 0xD400, 0xB00)
            k = (p - 0xD400) // 8
            if last is None:
                last = k
            prg = e.R(4, 0xD100, 28 * 0x80) if byobj or prog else None
            while last != k:
                s = ring[last * 8:last * 8 + 8]
                pc, bank = s[0] | s[1] << 8, s[6]
                t = name(top, bank, pc)
                if inobj and s[4] >= 28:
                    last = (last + 1) % 0x160
                    continue
                if prog and (s[4] >= 28 or name(loc, *pr(prg, s[4])) != prog):
                    last = (last + 1) % 0x160
                    continue
                if byobj and s[4] < 28:
                    t = 'object ' + name(loc, *pr(prg, s[4]))
                cnt[t] += 1
                if only is None or t == only:
                    cl[name(loc, bank, pc)] += 1
                last = (last + 1) % 0x160
    e.q()
    tot = sum(cnt.values())
    print('%d samples (17.6 a frame)' % tot)
    for t, c in (cl if '--loc' in sys.argv or only else cnt).most_common(None if '--all' in sys.argv else 40):
        if lagm:
            print('%-28s %5.1f%%' % (t, 100 * c / tot))
        else:
            print('%-28s %5.1f%%  %6.1f lines a step' % (t, 100 * c / tot, c / tot * 308 * (tot / (n0 * 17.56))))
