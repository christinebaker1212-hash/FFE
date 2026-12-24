"""One-picture faults: patches of the screen that differ in a single picture while the pictures before and after it agree
there (each moved by its own scroll), as wrong colours or tiles for a sixtieth of a second look. The bot of lag.py, or
in a one-level build at a boss (--fight) to and fro with jumps. Real one-picture things (flicker the game means, a
sprite's quick frame) show up too: look at the pictures.
    python3 tools/spa/test/flash.py ROM LEVEL FRAMES [--fight] [--min PIXELS] [--out PNG] [--top N]"""
import os
import sys
import tempfile
import numpy as np
from PIL import Image
from emu import Emu, ram


def main():
    a = sys.argv[1:]
    opt = {}
    for k in ('--min', '--out', '--top'):
        if k in a:
            i = a.index(k)
            opt[k] = a[i + 1]
            del a[i:i + 2]
    fight = '--fight' in a
    a = [x for x in a if x != '--fight']
    rom, lv, n = a[0], int(a[1]), int(a[2])
    mn, top = int(opt.get('--min', 60)), int(opt.get('--top', 8))
    R = ram(rom)
    e = Emu(rom)
    if fight:
        e.start()
    else:
        e.start(R, lv)
    e.f(120)
    t = tempfile.mktemp() + '.png'
    hist, found = [], []
    for i in range(n):
        if fight:
            e.f(1, 'r' if i < 240 else ('r' if i % 160 < 80 else 'l') + ('a' if i % 44 < 6 else ''))
            if i % 60 == 0:
                e.P(0, R['rings'], '0A00')
        else:
            e.f(1, 'r' if i % 90 < 80 else 'ra')
        e.shot(t, 1)
        im = np.asarray(Image.open(t).convert('RGB')).astype(np.int32)
        im = im[:, :, 0] << 16 | im[:, :, 1] << 8 | im[:, :, 2]
        hist.append((im, e.r(0xFF43, 1)[0], e.r(0xFF42, 1)[0], i))
        hist = hist[-3:]
        if len(hist) < 3:
            continue
        (p, px, py, _), (c, cx, cy, j), (q, qx, qy, _) = hist

        def at(m, x, y):                                # (the picture m moved to c's scroll; -1 outside)
            dx, dy = (cx - x + 128) % 256 - 128, (cy - y + 128) % 256 - 128
            o = np.full((144, 160), -1, np.int32)
            if abs(dx) < 40 and abs(dy) < 40:
                o[max(0, -dy):144 - max(0, dy), max(0, -dx):160 - max(0, dx)] = \
                    m[max(0, dy):144 - max(0, -dy), max(0, dx):160 - max(0, -dx)]
            return o
        A, B = at(p, px, py), at(q, qx, qy)
        bad = (A == B) & (A >= 0) & (A != c)
        bad[:26, :50] = False                           # (the HUD does not scroll)
        bad[126:, :32] = False
        k = int(bad.sum())
        if k >= mn:
            found.append((k, j, [h[0] for h in hist], bad))
    os.unlink(t)
    ks = sorted(found, key=lambda f: -f[0])
    print('level %d: %d of %d pictures with a one-picture patch of %d pixels or more; worst %s; violations %s' % (
        lv, len(ks), n, mn, [(f[0], f[1]) for f in ks[:top]], e.v()))
    if '--out' in opt and ks:
        ks = ks[:top]
        W = Image.new('RGB', (4 * 164, len(ks) * 148), (255, 0, 255))
        for y, (k, j, h, bad) in enumerate(ks):
            for x, m in enumerate(h + [np.where(bad, 0xFF0000, 0x202020)]):
                W.paste(Image.fromarray(np.stack([m >> 16 & 255, m >> 8 & 255, m & 255], 2).astype(np.uint8)), (164 * x, 148 * y))
        W.save(opt['--out'])
    e.q()


main()
