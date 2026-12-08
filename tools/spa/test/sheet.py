"""A sheet of screenshots of a test run (to look at): frames A to B, every STEP-th, with the lag frames found.
    python3 tools/spa/test/sheet.py ROM OUT.png A B STEP [--boss]
The input: the lag check's bot; --boss: the boss test build's (prof.py)."""
import sys
from PIL import Image
from emu import Emu, ram

if __name__ == '__main__':
    rom, out, a, b, st = sys.argv[1], sys.argv[2], int(sys.argv[3]), int(sys.argv[4]), int(sys.argv[5])
    bo = '--boss' in sys.argv
    R = ram(rom)
    e = Emu(rom)
    e.start()
    ims, lagw, last = [], [], e.r(R['lag_n'], 1)[0]
    for i in range(b):
        if bo:
            e.f(1, 'r' if i < 150 else ('a' if i % 40 < 4 else ('r' if i % 80 < 40 else 'l')))
        else:
            e.f(1, 'r' if i % 90 < 80 else 'ra')
        l = e.r(R['lag_n'], 1)[0]
        if l != last:
            lagw.append(i)
            last = l
        if i >= a and (i - a) % st == 0:
            e.shot(out + '.tmp.png', 1)
            ims.append(Image.open(out + '.tmp.png').copy())
    print('lag at', lagw, 'violations', e.v())
    W = Image.new('RGB', (160 * 6, 144 * ((len(ims) + 5) // 6)))
    for i, im in enumerate(ims):
        W.paste(im, ((i % 6) * 160, (i // 6) * 144))
    W.save(out)
    e.q()
