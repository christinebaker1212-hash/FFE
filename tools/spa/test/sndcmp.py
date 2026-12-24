"""The sounds asked for in both games, the original in the emulator beside the port: Sonic taken to each place of a level
(pictour.py's), then let go with the same keys for some steps; each PlaySound's number (the original's from its queue to
the Z80 through the loaded group's table, SeqIDBuffer; the port's from snd.s SNDQ). The places where a number was asked
for in one game only.
    python3 tools/spa/test/sndcmp.py LEVEL [--rom ROM] [--at X,Y_X,Y..] [--steps N] [--max N] [--all]"""
import collections
import os
import sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.argv.insert(2, os.devnull)
src = open(os.path.join(HERE, 'pictour.py')).read()
exec(compile(src[:src.index('\nstart()\nres = []')], 'pictour.py', 'exec'))
N = int(opt('--steps', '70'))
Q_IDS, Q_BUF, Q_WR = 0x6970, 0x69EC, 0x69FD
SG = 0xD280


class Log:
    """the numbers asked for since the last look (at most 15 between two looks)"""
    def __init__(self):
        self.a = o.mem(Q_WR)[0]
        self.b = e.R(7, SG + 24, 1)[0]
        self.O, self.P = [], []

    def look(self, n):
        w = o.mem(Q_WR)[0]
        if w != self.a:
            q, t = o.mem(Q_BUF, 16), o.mem(Q_IDS, 128)
            while self.a != w:
                c = q[self.a]
                self.a = (self.a + 1) & 15
                v = c & 0xFE
                self.O.append((n, 'c%02X' % c if v >= 0x80 else int.from_bytes(t[v:v + 2], 'little')))
        w = e.R(7, SG + 24, 1)[0]
        if w != self.b:
            q = e.R(7, SG + 64, 32)
            while self.b != w:
                v = int.from_bytes(q[self.b:self.b + 2], 'little')
                self.b = (self.b + 2) & 31
                self.P.append((n, v if 0x20 <= v < 0x8000 and v != 0x7F else 'c'))


start()
only = collections.Counter()
ALL = '--all' in a
i = 0
for X, Y in P:
    ok = True
    for i in range(900):
        x += max(-24, min(24, X - x))
        y += max(-24, min(24, Y - y))
        put(x, y)
        if step():
            ok = False
            break
        if (x, y) == (X, Y) and i > 3:
            break
    if not ok:
        start()
        continue
    for i in range(6):
        put(x, y)
        step()
    e.P(1, R['rings'], '3200')
    j = 0x67A8 - 0x4000
    o.e.P(j >> 12, 0xD000 + (j & 0xFFF), '3200')
    L = Log()
    dead = False
    for n in range(N):
        k = ('r' if n < N * 6 // 10 else 'l') + ('a' if n % 24 < 5 else '')
        t = o.time()
        for _ in range(12):
            o.step(k)
            if o.time() != t:
                break
        for _ in range(40):
            if p.time() >= o.time():
                break
            e.f(1, k)
        L.look(n)
        if o.time() < t or o.mem(0x67AE)[0] or e.r(R['death'], 1)[0]:
            dead = True
            break
    p.t, p.k = e.r(R['fc_tick'], 1)[0], e.r(R['pre_f'], 1)[0]
    q = o.mem(0x6708, 0x50)
    x, y = val(q, 0x12, 2), val(q, 0x16, 2)
    A = {v for n, v in L.O if isinstance(v, int)}
    B = {v for n, v in L.P if isinstance(v, int)}
    pp = e.r(0xC400, 0x50)
    d = (val(pp, 0x12, 2) - x, val(pp, 0x16, 2) - y)
    rg = val(o.mem(0x67A8, 2), 0, 2), val(e.r(R['rings'], 2), 0, 2)
    if (A != B and not dead) or ALL:                 # (dead: the port's last step not seen)
        print(('rings %d / %d ' % rg if rg[0] != rg[1] else '') + '%5d,%5d: original only %s  port only %s  both %s  apart %s' % (X, Y, [
            '%X@%s' % (v, ','.join(str(n) for n, w in L.O if w == v)) for v in sorted(A - B)], [
            '%X@%s' % (v, ','.join(str(n) for n, w in L.P if w == v)) for v in sorted(B - A)],
            ['%X' % v for v in sorted(A & B)], d), flush=True)
        if d == (0, 0):
            only.update(['orig %X' % v for v in A - B] + ['port %X' % v for v in B - A])
    if dead or d != (0, 0) or int.from_bytes(q[:3], 'little') not in (0x39AAF7, 0x399EE5, 0x399EF2, 0x39AA86):
        # (or held by something, a slot machine say: not taken along to the next place)
        start()
print('level %d: at places where both Sonics stayed together: %s' % (lv, dict(only)))
