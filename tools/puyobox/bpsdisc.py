"""BPS patches between two disc images of the same size (sector by sector; tools/bps.py would need far too much memory).
A sector that moved is copied from its old place, so the patch holds only new data.
  bpsdisc.py make ORIGINAL NEW OUT.bps | apply ORIGINAL PATCH.bps OUT"""
import os, re, sys, zlib
import numpy as np
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..'))
import bps
RAW = 2352


def make(src, tgt):
    assert len(src) == len(tgt) and not len(src) % RAW
    a = np.frombuffer(src, 'u1').reshape(-1, RAW); b = np.frombuffer(tgt, 'u1').reshape(-1, RAW); same = (a == b).all(1); home = {}
    for i in range(len(a)): home.setdefault(src[i * RAW + 24:i * RAW + 2072], i)
    out = bytearray(b'BPS1') + bps._num(len(src)) + bps._num(len(tgt)) + bps._num(0); ops = []                     # [kind, length, data or source position]
    def op(k, n, v=None):
        if ops and ops[-1][0] == k and k < 2: ops[-1][1] += n; ops[-1][2] = ops[-1][2] + v if k else None
        elif n: ops.append([k, n, v])
    def part(p, q):
        """bytes p..q: equal runs of eight or more from the same place, the rest as new data"""
        e = np.frombuffer(src[p:q], 'u1') == np.frombuffer(tgt[p:q], 'u1'); c = np.flatnonzero(np.diff(np.concatenate(([0], e.view('u1'), [0])).astype('i1'))).reshape(-1, 2); x = 0
        for s, t in c:
            if t - s >= 8: op(1, int(s) - x, tgt[p + x:p + int(s)]) if s > x else None; op(0, int(t - s)); x = int(t)
        if x < q - p: op(1, q - p - x, tgt[p + x:q])
    i = 0
    while i < len(a):
        p = i * RAW
        if same[i]: op(0, RAW); i += 1; continue
        h = home.get(tgt[p + 24:p + 2072])
        if h is None or h == i: part(p, p + RAW)
        else: part(p, p + 24); op(2, 2048, h * RAW + 24); part(p + 2072, p + RAW)
        i += 1
    at = 0
    for k, n, v in ops:
        out += bps._num((n - 1) << 2 | k)
        if k == 1: assert len(v) == n; out += v
        if k == 2: d = v - at; out += bps._num(abs(d) << 1 | (d < 0)); at = v + n
    for x in (src, tgt): out += (zlib.crc32(x) & 0xffffffff).to_bytes(4, 'little')
    return bytes(out + (zlib.crc32(out) & 0xffffffff).to_bytes(4, 'little'))


if __name__ == '__main__':
    r = lambda i: open(sys.argv[i], 'rb').read()
    open(sys.argv[4], 'wb').write(make(r(2), r(3)) if sys.argv[1] == 'make' else bps.apply(r(2), r(3)))
