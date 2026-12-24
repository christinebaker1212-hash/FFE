"""The background palettes by region (regions.py, regpal.s) checked while Sonic is flown over a level's places: after every step
the palette numbers in RAM (RG_CUR) against the camera's square, and the console's palette memory (from a saved state)
against those palettes' colours in the ROM.
    python3 tools/spa/test/regchk.py ROM LEVEL [--speed N] [--max PLACES]"""
import os
import sys
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')]
from emu import *
import rom as RM
a = sys.argv
rom, lv = a[1], int(a[2])
opt = lambda n, d: int(a[a.index(n) + 1]) if n in a else d
SP, D = opt('--speed', 24), 0x5900
R, r = ram(rom), RM.Rom(os.path.join(ROOT, 'roms', 'spa.ngc'))
G = open(rom, 'rb').read()
t, P = r.ptr(0x19F796 + 4 * lv), set()
for off in {r.u16(t + 2 + 2 * k) for k in range(r.b[t] * r.b[t + 1])} - {0}:
    q = t + 2 + off
    for j in range(r.b[q + 1]):
        P.add((r.u16(q + 4 + 10 * j) // 160 * 160 + 80, r.u16(q + 6 + 10 * j) // 144 * 144 + 72))
P = sorted(P)[:opt('--max', 9999)]
tmp = os.path.join(ROOT, 'build', 'rc%d.st' % os.getpid())
off = None


def start():
    global e, B
    e = Emu(rom)
    e.start(R, lv)
    e.f(200)
    B = G[e.r(R['lvl_bank'], 1)[0] * 0x4000:][:0x4000]


u16 = lambda p: B[p - 0x4000] | B[p - 0x3FFF] << 8


def colours(n, pn):
    p = u16(D + 5) + 4 * n
    cy, first, q = B[p - 0x4000], B[p - 0x3FFF], u16(p + 2)
    s = [pn[i] for i in range(4) if cy >> i & 1]
    q += 8 * ((s[0] if s else 0) + (first * s[1] if len(s) > 1 else 0))
    return B[q - 0x4000:q - 0x3FF8]


def want(cx, cy):
    f = lambda v, n: min(n - 1, (v >> 6 if v < 0x8000 else 0))
    x, y = f(cx, B[D + 1 - 0x4000]), f(cy, B[D + 2 - 0x4000])
    z = B[u16(u16(D + 7) + 2 * y) + x - 0x4000]
    p = u16(D + 3) + 8 * z
    return B[p - 0x4000:p - 0x3FF8]


def put(X, Y):
    h, hy = '%02X%02X' % (X & 255, X >> 8), '%02X%02X' % (Y & 255, Y >> 8)
    for o, v in ((0x11, '00'), (0x12, h), (0x15, '00'), (0x16, hy), (0x18, '000000000000'), (0x3A, hy), (0x3E, '7800')):
        e.P(0, 0xC400 + o, v)


def pos():
    q = e.r(0xC412, 6)
    return q[0] | q[1] << 8, q[4] | q[5] << 8


start()
assert B[D + 1 - 0x4000], 'no regions on this level'
x, y = pos()
n = bad = badn = run = 0
for X, Y in P:
    for k in range(700):
        x += max(-SP, min(SP, X - x))
        y += max(-SP, min(SP, Y - y))
        put(x, y)
        e.f(2)
        if e.r(R['death'], 1)[0]:
            e.q()
            start()
            x, y = pos()
            break
        g = e.R(6, 0xDDA8, 16)
        c = e.r(R['cam_x'], 2) + e.r(R['cam_y'], 2)
        w = want(c[0] | c[1] << 8, c[2] | c[3] << 8)
        exp = b''.join(colours(v, g[11:15]) for v in g[:8])
        e.save(tmp)
        st = open(tmp, 'rb').read()
        if off is None:                                     # (its place in the state: the first copy of palettes 0-3)
            off = st.find(exp[:32])
            off = off if off >= 0 else None
        n += 1
        if off is not None and not g[8]:
            got = st[off:off + 64]
            m = [i for i in range(8) if any((got[8 * i + 2 * j] | got[8 * i + 2 * j + 1] << 8) & 0x7FFF != (exp[8 * i + 2 * j] | exp[8 * i + 2 * j + 1] << 8) & 0x7FFF for j in range(4))]
            run = run + 1 if m else 0
            if run == 4:
                bad += 1
                print('colours', m, 'at', (x, y), 'camera', c.hex(), 'cur', g.hex(), flush=True)
        if bytes(g[:8]) != w:
            badn += 1
            if badn < 6 and k > 2:
                print('numbers', bytes(g[:8]).hex(), w.hex(), 'camera', c.hex(), flush=True)
        if (x, y) == (X, Y):
            break
os.remove(tmp)
print('level %d: %d places, %d steps, wrong colours %d times, other numbers in %d steps%s' % (lv, len(P), n, bad, badn, '' if off is not None else ' (PALETTE MEMORY NOT FOUND)'))
