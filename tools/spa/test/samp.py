"""Where the time goes, from a --samp build (src/bgc.s samp_isr, from main.s samp_vec: the timer samples the program counter every
2000 M-cycles into WRAM 7 $D400-$DEFF): the bot's FRAMES frames on level LV, the samples by routine (and by local
label with --loc); --in NAME: only the samples taken with routine NAME (a top-level label) on... the samples whose
own routine is NAME.
    python3 tools/spa/build.py --samp --out build/spa_samp.gbc
    python3 tools/spa/test/samp.py build/spa_samp.gbc LV [FRAMES] [--loc] [--in NAME] [--all] [--from FRAME] [--byobj]
    [--prog NAME] [--stage NAME] [--bystage] [--period N] [--samp6] [--boss DX] [--super]
--stage: only the samples of that stage of the step (prof.py's names: plr, obj, scroll, spr ...); --bystage: by stage;
--heavy N: only the steps with N samples or more (a sample: 8.75 lines; 31: 271 lines), with --stage / --bystage / --loc
--prog: only the samples taken while an object with that program (as --byobj names it) ran; --byobj: the samples in the object loop by the object's program; --from: only from that frame on"""
import bisect
import collections
import re
import sys
from emu import Emu, ram
from prof import NAMES as PN
NAMES = PN + ['wait', 'wait']                # (after the step's last mark: the player's stage ahead, the wait)
S6 = '--samp6' in sys.argv            # (a --samp6 build: the ring in WRAM 5 $D000-$DDFF, its pointer at $DFF0)
SB, SBASE, SN, SPTR, SEVERY = (5, 0xD000, 0x1C0, 0xDFF0, 8) if S6 else (7, 0xD400, 0x160, 0xDFF0, 12)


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
    a = [x for i, x in enumerate(sys.argv[3:]) if not x.startswith('--') and sys.argv[i + 2] not in ('--in', '--from', '--prog', '--stage', '--heavy', '--period', '--boss')]
    n = int(a[0]) if a else 1800
    only = sys.argv[sys.argv.index('--in') + 1] if '--in' in sys.argv else None
    R = ram(rom)
    top, loc = symbols(rom)
    e = Emu(rom)
    e.start(R, lv)
    if '--boss' in sys.argv:                        # (--boss DX: from a star post DX pixels before the boss's entry)
        sys.path.insert(0, 'tools/spa')
        import boss
        from rom import Rom
        bx, by, _ = boss.boss_entry(Rom('roms/spa.ngc'), lv)
        px = bx - int(sys.argv[sys.argv.index('--boss') + 1])
        w = lambda v: '%02X%02X' % (v & 255, (v >> 8) & 255)
        e.P(0, R['lp_id'], '07'); e.P(0, R['lp_x'], w(px)); e.P(0, R['lp_y'], w(by))
        e.P(0, 0xC416, '1000')
        for k in range(80):
            e.f(10)
            pp = e.r(0xC412, 2)
            if abs((pp[0] | pp[1] << 8) - px) < 40:
                break
    if S6:
        e.P(5, 0xDFF2, '5A')
    sup = '--super' in sys.argv                     # (--super: all Emeralds and 99 rings, the jump pressed again: Super)
    if sup:
        e.P(0, R['ss_emr'], '3F')
    cnt, cl = collections.Counter(), collections.Counter()
    last = None
    lagm = '--lag' in sys.argv                      # (only the 5 frames before each lag frame found)
    frm = int(sys.argv[sys.argv.index('--from') + 1]) if '--from' in sys.argv else 0
    byobj = '--byobj' in sys.argv                   # (by the object program running: the slot's, read with the samples)
    n0 = n - frm
    prog = sys.argv[sys.argv.index('--prog') + 1] if '--prog' in sys.argv else None     # (only that program's objects)
    pr = lambda prg, o: (prg[o * 0x80 + 2], prg[o * 0x80] | prg[o * 0x80 + 1] << 8)
    stage = sys.argv[sys.argv.index('--stage') + 1] if '--stage' in sys.argv else None  # (only that stage's samples)
    bystage = '--bystage' in sys.argv
    heavy = int(sys.argv[sys.argv.index('--heavy') + 1]) if '--heavy' in sys.argv else 0  # (only steps of N samples +)
    cur, pstage, nheavy = [], 0, 0
    inobj = '--inobj' in sys.argv                   # (only the samples taken in the object loop)
    lg = e.r(R['lag_n'], 1)[0]
    period = int(sys.argv[sys.argv.index('--period') + 1]) if '--period' in sys.argv else 0
    bsteps, btk = 0, e.r(R['fc_tick'], 1)[0]
    for i in range(n):
        if period:                                  # (--period N: lag.py's --steps bot, a jump every N steps)
            t = e.r(R['fc_tick'], 1)[0]
            bsteps += (t - btk) & 255
            btk = t
            k = bsteps + e.r(R['pre_f'], 1)[0]
            e.f(1, 'r' if k % period < period - 5 else 'ra')
        elif sup:
            if i % 600 == 5:
                e.P(0, R['rings'], '6300')
            e.f(1, 'ra' if i % 90 < 8 or 20 <= i % 90 < 24 else 'r')
        else:
            e.f(1, 'r' if i % 90 < 80 else 'ra')
        if lagm:
            l = e.r(R['lag_n'], 1)[0]
            if l != lg:
                lg = l
                p = int.from_bytes(e.R(SB, SPTR, 2), 'little')
                ring = e.R(SB, SBASE, SN * 8)
                k = (p - SBASE) // 8
                for j in range(88):
                    q = (k - 1 - j) % SN
                    sm = ring[q * 8:q * 8 + 8]
                    pc, bank = sm[0] | sm[1] << 8, sm[6]
                    t = name(top, bank, pc)
                    if bystage:                     # (--lag --bystage: the lagging steps' samples by stage)
                        t = 'stage ' + NAMES[min(sm[5], len(NAMES) - 1)]
                    elif stage and NAMES[min(sm[5], len(NAMES) - 1)] != stage:
                        continue
                    cnt[t] += 1
                    if only is None or t == only:
                        cl[name(loc, bank, pc)] += 1
        elif i % SEVERY == SEVERY - 1 and i >= frm:
            p = int.from_bytes(e.R(SB, SPTR, 2), 'little')
            ring = e.R(SB, SBASE, SN * 8)
            k = (p - SBASE) // 8
            if last is None:
                last = k
            prg = e.R(4, 0xD100, 28 * 0x80) if byobj or prog else None
            while last != k:
                s = ring[last * 8:last * 8 + 8]
                pc, bank = s[0] | s[1] << 8, s[6]
                t = name(top, bank, pc)
                if heavy:                           # (the samples by step: a step ends when the stage number falls)
                    if s[5] < pstage:
                        if sum(1 for x in cur if x[2]) >= heavy:
                            nheavy += 1
                            for t2, l2, busy in cur:
                                if busy:
                                    cnt[t2] += 1
                                    cl[l2] += 1
                        cur = []
                    pstage = s[5]
                    if '--bystage' in sys.argv:
                        t = 'stage ' + NAMES[min(s[5], len(NAMES) - 1)]
                    busy = s[5] < 17 and not (s[5] == 16 and t == 'game_loop')    # (not the waits)
                    if not stage or NAMES[min(s[5], len(NAMES) - 1)] == stage:
                        cur.append((t, name(loc, bank, pc), busy))
                    else:
                        cur.append(('(other stages)', '(other stages)', busy))
                    last = (last + 1) % SN
                    continue
                if inobj and s[4] >= 28:
                    last = (last + 1) % SN
                    continue
                if stage and NAMES[min(s[5], len(NAMES) - 1)] != stage:
                    last = (last + 1) % SN
                    continue
                if bystage:
                    t = 'stage ' + NAMES[min(s[5], len(NAMES) - 1)]
                if prog and (s[4] >= 28 or name(loc, *pr(prg, s[4])) != prog):
                    last = (last + 1) % SN
                    continue
                if byobj and s[4] < 28:
                    t = 'object ' + name(loc, *pr(prg, s[4]))
                cnt[t] += 1
                if only is None or t == only:
                    cl[name(loc, bank, pc)] += 1
                last = (last + 1) % SN
    e.q()
    tot = sum(cnt.values())
    if heavy:
        print('%d steps of %d busy samples (%d lines) or more: %.1f samples a step' % (nheavy, heavy, heavy * 8.75, tot / max(1, nheavy)))
        for t, c in (cl if '--loc' in sys.argv else cnt).most_common(None if '--all' in sys.argv else 45):
            print('%-28s %5.1f%%  %6.1f lines a step' % (t, 100 * c / tot, c / max(1, nheavy) * 8.75))
        sys.exit()
    print('%d samples (17.6 a frame)' % tot)
    for t, c in (cl if '--loc' in sys.argv or only else cnt).most_common(None if '--all' in sys.argv else 40):
        if lagm:
            print('%-28s %5.1f%%' % (t, 100 * c / tot))
        else:
            print('%-28s %5.1f%%  %6.1f lines a step' % (t, 100 * c / tot, c / tot * 308 * (tot / (n0 * 17.56))))
