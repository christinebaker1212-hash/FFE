"""Extract the title art of the Final Fantasy I-II cartridge (the 1994 Famicom compilation) for every
FF Game Boy port's title screen (docs/gb-title-screen.md): the SquareSoft logo, the FINAL FANTASY
logo's words and numerals, its underline, and the (c) 1994 SQUARE line, each a 4-colour indexed PNG
in tools/gbtitle/art (index 0 the blue background, 1 white, 2 dark grey, 3 red; the owner allowed the
art in the repo, 2026-12-02). The pieces are cut from the cartridge's own screens, run in the NES
emulator (tools/emu, cynes): its logo screen at frame 70 and its title at frame 400.

usage: python3 tools/gbtitle/extract.py "roms/Final Fantasy I, II (Japan).nes"
"""
import os, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, os.path.join(ROOT, 'build', 'emu'))

COLS = [(8, 16, 144), (236, 238, 236), (84, 84, 84), (152, 34, 32)]
GREY_LOGO = (152, 150, 152)                 # (FF II's logo is grey until chosen: taken as white)
PIECES = {                                  # name: (frame, y0, y1, x0, x1) on the 256 x 240 screen
    'squaresoft': (70, 112, 119, 74, 164),
    'final':      (400, 112, 151, 26, 87),
    'fantasy':    (400, 112, 151, 114, 208),
    'num_ii':     (400, 112, 151, 218, 229),
    'num_i':      (400, 32, 71, 221, 226),
    'underline':  (400, 75, 76, 24, 235),
    'copyright':  (400, 192, 199, 80, 167),
}


def frames(rom):
    from cynes import NES
    n = NES(rom)
    out, t = {}, 0
    for f in sorted(set(p[0] for p in PIECES.values())):
        while t < f:
            fr = n.step(1); t += 1
        out[f] = np.array(fr)
    return out


def main():
    rom = sys.argv[1] if len(sys.argv) > 1 else os.path.join(ROOT, 'roms', 'Final Fantasy I, II (Japan).nes')
    fr = frames(rom)
    pal = sum((list(c) for c in COLS), []) + [0] * (768 - 12)
    for name, (f, y0, y1, x0, x1) in PIECES.items():
        a = fr[f][y0:y1 + 1, x0:x1 + 1]
        idx = np.zeros(a.shape[:2], np.uint8)
        for y in range(a.shape[0]):
            for x in range(a.shape[1]):
                c = tuple(int(v) for v in a[y, x])
                if c == GREY_LOGO: c = COLS[1]
                assert c in COLS, '%s: colour %r at %d,%d' % (name, c, x, y)
                idx[y, x] = COLS.index(c)
        im = Image.fromarray(idx, 'P'); im.putpalette(pal)
        im.save(os.path.join(HERE, 'art', name + '.png'))
        print('%-10s %3d x %2d' % (name, a.shape[1], a.shape[0]))


if __name__ == '__main__':
    main()
