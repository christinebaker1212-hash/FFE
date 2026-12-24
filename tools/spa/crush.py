"""Where the terrain alone can crush Sonic (CheckBGDeath: walls pushing into him from both sides, or from above and
below), a bit for each 32 x 32 block a position of his in it would die at: few places of a level (0-1 %), so that the
engine makes the eight wall scans only there and beside solid objects (src/tails.s bg_death). Worked out from the
converted level's own collision data (build.py: the grid, the merged blocks' collision tiles, LINE_BANK's tables),
with the checks of src/coll.s chk1-chk4 (8 pixels), both planes, standing and rolling radii."""
import hashlib
import os
import pickle

RADII = ((7, 13), (7, 10))


def _work(ids, lines):
    import numpy as np
    L = np.frombuffer(lines, np.int8).reshape(-1, 256)
    h, w = ids.shape[1] * 8, ids.shape[2] * 8
    bad = np.zeros((h, w), bool)

    def shift(a, dx, dy):                           # a at (x + dx, y + dy), y top down
        b = np.zeros_like(a)
        b[max(0, -dy):h - max(0, dy), max(0, -dx):w - max(0, dx)] = \
            a[max(0, dy):h - max(0, -dy), max(0, dx):w - max(0, -dx)]
        return b

    def scan(v, dx, dy, neg):
        res, done = np.zeros_like(v), np.zeros(v.shape, bool)
        for k in range(8):
            s = shift(v, dx * k, dy * k)
            hit = ((s < 0) if neg else (s > 0)) & ~done
            res[hit] = s[hit] + (-k if neg else k)
            done |= hit
        return res
    y = np.arange(h)[:, None]
    x = np.arange(w)[None, :]
    row = 8 * (7 - ((h - 1 - y) & 7)) + (x & 7)
    for pl in (0, 1):
        if not ids[pl].any():
            continue
        t = ids[pl][y >> 3, x >> 3]
        hv, vv = L[t, 2 + row].copy(), L[t, 66 + row].copy()
        hv[hv == 127] = 0
        vv[vv == 127] = 0
        c1, c2 = scan(hv, -1, 0, True), scan(hv, 1, 0, False)
        c3, c4 = scan(vv, 0, 1, True), scan(vv, 0, -1, False)
        for rw, rh in RADII:
            r = np.minimum(shift(c1, rw + 1, -rh), shift(c1, rw + 1, rh))
            q = np.maximum(shift(c2, -rw - 1, -rh), shift(c2, -rw - 1, rh))
            u = np.minimum(shift(c3, rw, -rh - 1), shift(c3, -rw, -rh - 1))
            f = np.maximum(shift(c4, rw, rh + 1), shift(c4, -rw, rh + 1))
            bad |= ((r != 0) & (q != 0) & (r != -q)) | ((u != 0) & (f != 0) & (u != -f))
    return bad


def bits(bank, hdr, coll, sx, sy, lines, cdir):
    """bank(n) -> a bank's bytes; hdr, coll: the level's header and collision banks; sx, sy its size in blocks
    -> 32 bytes a block row (bit x & 7 of byte x >> 3), and the number of blocks marked"""
    h = bank(hdr)
    ids = bytearray()
    grid = []
    for r in range(sy):
        b, a = h[0xE00 + 3 * r], h[0xE01 + 3 * r] | h[0xE02 + 3 * r] << 8
        g = bank(b)[a - 0x4000:a - 0x4000 + 2 * sx]
        for c in range(sx):
            m = g[2 * c] | g[2 * c + 1] << 8
            ids += bank(coll + (m >> 9))[32 * (m & 511):32 * (m & 511) + 32]
    key = hashlib.sha1(bytes(ids) + bytes(lines) + open(os.path.abspath(__file__), 'rb').read()).hexdigest()[:16]
    cf = os.path.join(cdir, 'crush_%s.pkl' % key)
    if os.path.exists(cf):
        return pickle.load(open(cf, 'rb'))
    import numpy as np
    a = np.frombuffer(bytes(ids), np.uint8).reshape(sy, sx, 2, 4, 4)
    bad = _work(a.transpose(2, 0, 3, 1, 4).reshape(2, sy * 4, sx * 4), lines)
    blk = bad.reshape(sy, 32, sx, 32).any(axis=(1, 3))
    out = bytearray(32 * sy)
    for r in range(sy):
        for c in range(sx):
            if blk[r, c]:
                out[32 * r + (c >> 3)] |= 1 << (c & 7)
    v = (bytes(out), int(blk.sum()))
    os.makedirs(cdir, exist_ok=True)
    pickle.dump(v, open(cf, 'wb'))
    return v
