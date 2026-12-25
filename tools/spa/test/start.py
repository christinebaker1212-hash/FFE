#!/usr/bin/env python3
"""The game started as a player does (the other tests start in a level): power on, the title, START; Zone Select after
a save is not needed. Fails unless the first act's card ends and the play's clock runs; then the act again after a soft
reset. usage: start.py [ROM] [--shot PREFIX]"""
import sys
import emu


def begin(e):
    e.f(420)                    # (SEGA)
    e.f(4, 'a')
    e.f(150)                    # (the title: PRESS, the menu)
    e.f(4, 'a')
    e.f(700)                    # (the load, the card)


def main():
    a = sys.argv[1:]
    pre = None
    if '--shot' in a:
        i = a.index('--shot')
        pre = a[i + 1]
        del a[i:i + 2]
    e = emu.Emu(a[0] if a else None)
    bad = 0
    for k in range(2):
        begin(e)
        t0 = int.from_bytes(e.r(0xC0DB, 2), 'little')
        e.f(60)
        t1 = int.from_bytes(e.r(0xC0DB, 2), 'little')
        st = e.r(0xC0DD)[0]
        print('start %d: the clock %d -> %d, lvl_state %d' % (k + 1, t0, t1, st))
        if not 25 <= t1 - t0 <= 31 or st:
            bad = 1
        if pre:
            e.shot('%s%d.png' % (pre, k), 1)
        e.f(6, 'abst')          # (the soft reset)
    print('BAD' if bad else 'ok')
    sys.exit(bad)


if __name__ == '__main__':
    main()
