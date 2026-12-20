"""dw_logo_src.png (the DIGIMON WORLD logo with the "Next Order" subtitle, supplied by the
project owner) -> dw_logo.png: the main logo and its cubes, subtitle removed.

The subtitle is the opaque component(s) below the arch (alpha >= 250 splits it from the
letters).  Its white glow overlaps the main logo's own glow, so inside a 30-px band around
the subtitle the main logo's glow is rebuilt from the glow profile measured on the rest of
the outline (median alpha against distance from the opaque body, pure white)."""
import os
import numpy as np
from PIL import Image
from scipy import ndimage as nd

HERE = os.path.dirname(os.path.abspath(__file__))
PROFILE = [255, 228, 172, 136, 106, 84, 66, 52, 38, 27, 19, 13, 8, 5, 4, 1, 0]


def cut(src):
    a = np.array(Image.open(src).convert('RGBA')).astype(float)
    lab, n = nd.label(a[..., 3] >= 250)
    sub = np.zeros(lab.shape, bool)
    for i, (sy, sx) in enumerate(nd.find_objects(lab)):
        if sy.start >= 300 and sx.start > 150 and sx.stop < 830:
            sub |= lab == i + 1
    main = (lab > 0) & ~sub
    zone = nd.binary_dilation(sub, iterations=30) & ~main
    halo = np.interp(nd.distance_transform_edt(~main), np.arange(len(PROFILE)), PROFILE)
    a[zone, :3] = 255
    a[zone, 3] = halo[zone]
    ys, xs = np.nonzero(a[..., 3] > 0.5)
    return a[ys.min():ys.max() + 1, xs.min():xs.max() + 1].round().astype(np.uint8)


if __name__ == '__main__':
    Image.fromarray(cut(os.path.join(HERE, 'dw_logo_src.png'))).save(os.path.join(HERE, 'dw_logo.png'))
