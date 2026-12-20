"""Measure the homographies of Mom's note in OP2.STR (frames 1257..1373) and write
data/op2_note_H.json (canonical paper 200 x 280 units -> frame pixels, OpenCV pixel
convention: pixel centres at integers).  Needs OpenCV (pip install opencv-python-headless);
only this measuring step does, the movie rewrite itself uses numpy/scipy.

  python3 track_note.py OP2.raw

Pass 1: the paper's four corners in frame 1257 (found by thresholding the paper and
fitting a quadrilateral: (138,34) (78,122) (203,151) (227,48)) give the first homography;
every frame is then registered by ECC (homography model, coarse to fine) to the paper
rectified from 1257, with the paper plus a margin of table as the input mask and the
hand and its toy (dark blobs) masked out.  Pass 2: a template is made as the per-pixel
median of all the rectified frames (2 px per unit, hand pixels left out) and every frame
is registered again to it.  Corner paths are smooth to 0.03 px except where the camera
really accelerates (1284..1293)."""
import json, os, sys
import numpy as np
import cv2
import mdec
from fmv_op2 import frame_rgb

F0, F1 = 1257, 1373
CW, CH, MG = 200, 280, 24
CORNERS_1257 = [[138, 34], [78, 122], [203, 151], [227, 48]]
CRIT = (cv2.TERM_CRITERIA_EPS | cv2.TERM_CRITERIA_COUNT, 400, 1e-7)


def handmask(a):
    dark = cv2.morphologyEx((a.mean(2) < 90).astype(np.uint8), cv2.MORPH_OPEN, np.ones((5, 5), np.uint8))
    return cv2.dilate(dark, np.ones((5, 5), np.uint8))


def register(T, Sh, frames, Hinit, tvalid=None, sigmas=(2.5, 1.2, 0.7)):
    """ECC of every frame to template T (template px -> canonical: Sh)."""
    out = {}
    for f in sorted(frames):
        a = frames[f]; H = Hinit(f, out)
        m = np.zeros(a.shape[:2], np.uint8)
        if tvalid is None:
            cm = np.float32([[-MG + 2, -MG + 2], [-MG + 2, CH + MG - 2], [CW + MG - 2, CH + MG - 2], [CW + MG - 2, -MG + 2]])
            c = cv2.perspectiveTransform(cm[None].astype(np.float64), H)[0]
            cv2.fillConvexPoly(m, np.round(c * 16).astype(np.int32), 255, shift=4)
        else:
            tv = cv2.warpPerspective(tvalid, H @ Sh, (a.shape[1], a.shape[0]), flags=cv2.INTER_NEAREST)
            m[tv > 0] = 255
        m[handmask(a) > 0] = 0
        W = (H @ Sh).astype(np.float32)
        s = 1 / Sh[0, 0]
        for sig in sigmas:
            gT = cv2.GaussianBlur(T, (0, 0), sig * s); gI = cv2.GaussianBlur(a.mean(2), (0, 0), sig)
            _, W = cv2.findTransformECC(gT, gI, W, cv2.MOTION_HOMOGRAPHY, CRIT, m, 1)
        out[f] = W.astype(np.float64) @ np.linalg.inv(Sh)
    return out


def main(raw_path, out_path):
    st = mdec.Str(open(raw_path, 'rb').read())
    frames = {f: frame_rgb(st, f).astype(np.float32) for f in range(F0, F1 + 1)}
    canon = np.float32([[0, 0], [0, CH], [CW, CH], [CW, 0]])
    H0 = cv2.getPerspectiveTransform(canon, np.float32(CORNERS_1257)).astype(np.float64)
    # pass 1: template = the paper of frame 1257 at 1 px per unit
    Sh1 = np.array([[1, 0, -MG], [0, 1, -MG], [0, 0, 1.]])
    T1 = cv2.warpPerspective(frames[F0].mean(2), H0 @ Sh1, (CW + 2 * MG, CH + 2 * MG),
                             flags=cv2.INTER_LINEAR | cv2.WARP_INVERSE_MAP)
    H1 = register(T1, Sh1, frames, lambda f, out: out.get(f - 1, H0))
    # pass 2: template = median of the rectified frames, 2 px per unit
    S = 2.0
    Sh = np.array([[1 / S, 0, -MG], [0, 1 / S, -MG], [0, 0, 1.]])
    TW, TH = int((CW + 2 * MG) * S), int((CH + 2 * MG) * S)
    stack, valid = [], []
    for f in range(F0, F1 + 1, 2):
        a = frames[f]; M = H1[f] @ Sh
        stack.append(cv2.warpPerspective(a.mean(2), M, (TW, TH), flags=cv2.INTER_CUBIC | cv2.WARP_INVERSE_MAP))
        ok = cv2.erode((1 - handmask(a)).astype(np.float32), np.ones((3, 3), np.uint8))
        valid.append(cv2.warpPerspective(ok, M, (TW, TH), flags=cv2.INTER_NEAREST | cv2.WARP_INVERSE_MAP) > 0.5)
    stack, valid = np.array(stack), np.array(valid)
    with np.errstate(all='ignore'):
        T = np.nanmedian(np.where(valid, stack, np.nan), 0).astype(np.float32)
    tvalid = valid.sum(0) >= 3
    T[~tvalid] = np.nanmean(T)
    tv = cv2.erode(tvalid.astype(np.uint8), np.ones((5, 5), np.uint8))
    H2 = register(T, Sh, frames, lambda f, out: H1[f], tvalid=tv, sigmas=(1.5, 0.8))
    data = dict(canon=[CW, CH], note='canonical paper (u,v) -> frame (x,y), pixel centres at integers; '
                'tools/dw/track_note.py', H={str(f): [round(x, 9) for x in H2[f].ravel()] for f in sorted(H2)})
    json.dump(data, open(out_path, 'w'), indent=0)


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else
         os.path.join(os.path.dirname(os.path.abspath(__file__)), 'data', 'op2_note_H.json'))
