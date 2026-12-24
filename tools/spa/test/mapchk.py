"""The background map on screen against the map mirror (WRAM: MAPT, MAPA): each frame, the visible cells whose tile and attribute
were not in the mirror together, at that place, in any of the last 8 frames: a copy gone wrong or shown half made.
    python3 tools/spa/test/mapchk.py ROM LEVEL FRAMES [--fight] [--min CELLS]
The bot as lag.py's; --fight: a one-level build at a boss, to and fro with jumps, 10 rings."""
import sys
from emu import Emu, ram


def main():
    a = [x for x in sys.argv[1:] if x != '--fight']
    fight, mn = '--fight' in sys.argv, 6
    if '--min' in a:
        i = a.index('--min')
        mn = int(a[i + 1])
        del a[i:i + 2]
    rom, lv, n = a[0], int(a[1]), int(a[2])
    R, e = ram(rom), Emu(rom)
    e.start() if fight else e.start(R, lv)
    e.f(200)
    H, bad = [], []
    for i in range(n):
        if fight:
            e.f(1, 'r' if i < 240 else ('r' if i % 160 < 80 else 'l') + ('a' if i % 44 < 6 else ''))
            if i % 60 == 0:
                e.P(0, R['rings'], '0A00')
        else:
            e.f(1, 'r' if i % 90 < 80 else 'ra')
        m = e.r(R['MAPT'] if 'MAPT' in R else 0xC800, 2048)
        H = (H + [m])[-8:]
        lc, sx, sy = e.r(0xFF40, 1)[0], e.r(0xFF43, 1)[0], e.r(0xFF42, 1)[0]
        if not lc & 0x80 or len(H) < 8:
            continue
        off = '9C00' if lc & 8 else '9800'
        t, at = (bytes.fromhex(e.cmd('V %d %s 1024' % (b, off))) for b in (0, 1))
        k = 0
        for y in range(1, 17):
            for x in range(1, 19):
                q = ((sy // 8 + y) & 31) * 32 + ((sx // 8 + x) & 31)
                if not any(h[q] == t[q] and h[1024 + q] == at[q] for h in H):
                    k += 1
        if k >= mn:
            bad.append((i, k))
    print('%s level %d: %d of %d frames with %d cells or more not the mirror\'s %s' % (rom, lv, len(bad), n, mn, bad[:8]), flush=True)
    e.q()


main()
