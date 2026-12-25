#!/usr/bin/env python3
"""Two linked consoles (tools/gb/sameboy/sblink.c) for the Duel Room: a driver, and a script run from the shell.
usage: link.py ROM [--off N] CMD ...   CMD: fN[:keys0[:keys1]] frames, sPATH the two pictures side by side (PNG),
rSYM[:n] a variable of both, x0 / x1 the cable, duel: to the linked Duel Room's menu"""
import os, re, struct, subprocess, sys, zlib

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))
BOOT = 'build/ext/SameBoy/build/bin/BootROMs/cgb_boot.bin'


def ppm(p):
    b = open(p, 'rb').read()
    _, wh, _, d = b.split(b'\n', 3)
    w, h = map(int, wh.split())
    return w, h, d


def png(path, w, h, rgb):
    raw = b''.join(b'\0' + rgb[3 * w * y:3 * w * (y + 1)] for y in range(h))
    ch = lambda t, d: struct.pack('>I', len(d)) + t + d + struct.pack('>I', zlib.crc32(t + d))
    open(path, 'wb').write(b'\x89PNG\r\n\x1a\n' + ch(b'IHDR', struct.pack('>IIBBBBB', w, h, 8, 2, 0, 0, 0)) +
                           ch(b'IDAT', zlib.compress(raw)) + ch(b'IEND', b''))


class Pair:
    def __init__(self, rom, off=0, rom2=None):
        self.p = subprocess.Popen([os.path.join(ROOT, 'build', 'sblink'), rom, rom2 or rom, os.path.join(ROOT, BOOT), str(off)],
                                  stdin=subprocess.PIPE, stdout=subprocess.PIPE, text=True, bufsize=1)
        self.syms, self.fr = {}, 0
        for l in open(rom[:-4] + '.sym'):
            if ':' in l:
                a, n = l.split()
                self.syms[n] = tuple(int(v, 16) for v in a.split(':'))
        eq = {'LKV': 0xDF00}                            # (link.s, duel.s, dplay.s: the link's variables, WRAM 5)
        for f in ('link.s', 'duel.s', 'dplay.s'):
            for l in open(os.path.join(ROOT, 'tools', 'spa', 'src', f)):
                m = re.match(r'(\w+)\s*= (LKV|DUV) \+ (\d+)', l)
                if m:
                    eq[m[1]] = eq[m[2]] + int(m[3])
        self.syms.update((n, (5, a)) for n, a in eq.items())
        for l in open(rom[:-4] + '.ram'):
            a, n = l.split()
            self.syms.setdefault(n, (4 if n[:2] == 'o_' else 5, int(a, 16)))

    def cmd(self, s):
        self.p.stdin.write(s + '\n')
        while True:
            r = self.p.stdout.readline()
            assert r, s
            if re.fullmatch(r'ok.*|[0-9A-F ]+', r.strip()):      # (else a note of the emulator's own)
                return r.strip()
            self.notes = getattr(self, 'notes', []) + [(self.fr, r.strip())]

    def f(self, n, k0='-', k1='-'):
        self.fr = int(self.cmd('f %d %s %s' % (n, k0 or '-', k1 or '-')).split()[1])

    def addr(self, a):
        return self.syms[a][1] if isinstance(a, str) else a

    def r(self, c, a, n=1):
        return bytes.fromhex(self.cmd('r %d %X %d' % (c, self.addr(a), n)))

    def R(self, c, bank, a, n=1):
        return bytes.fromhex(self.cmd('R %d %d %X %d' % (c, bank, self.addr(a), n)))

    def V(self, c, bank, a, n=1):
        """VRAM"""
        return bytes.fromhex(self.cmd('V %d %d %X %d' % (c, bank, a, n)))

    def P(self, c, bank, a, b):
        return self.cmd('P %d %d %X %s' % (c, bank, self.addr(a), b.hex()))

    def x(self, on):
        return self.cmd('x %d' % on)

    def shot(self, path):
        t = '/tmp/sbl_%d_' % os.getpid()
        pic = []
        for c in (0, 1):
            self.cmd('s %d %s%d' % (c, t, c))
            pic.append(ppm(t + str(c)))
            os.unlink(t + str(c))
        w, h = pic[0][:2]
        out = b''.join(pic[0][2][3 * w * y:3 * w * (y + 1)] + b'\xff\0\0' * 4 + pic[1][2][3 * w * y:3 * w * (y + 1)] for y in range(h))
        png(path, 2 * w + 4, h, out)

    def tap(self, k0, k1='-', n=8):
        self.f(4, k0, k1)
        self.f(n)

    def rooms(self):
        """from power on to Room Select, both"""
        self.f(400)
        for _ in range(3):
            self.tap('a', 'a', 40)
        self.f(60)

    def close(self):
        self.p.stdin.write('q\n')
        self.p.wait()


def main():
    a = sys.argv[1:]
    off = 0
    if '--off' in a:
        i = a.index('--off')
        off = int(a[i + 1])
        del a[i:i + 2]
    P = Pair(a[0], off)
    for c in a[1:]:
        if c[0] == 'f':
            v = (c[1:].split(':') + ['-', '-'])[:3]
            P.f(int(v[0]), v[1], v[2])
        elif c[0] == 's':
            P.shot(c[1:])
        elif c[0] == 'x':
            P.x(int(c[1]))
        elif c[0] == 'r':
            n, k = (c[1:].split(':') + ['1'])[:2]
            ad = P.syms[n][1]
            print(P.fr, n, *(P.R(i, P.syms[n][0] or 1, ad, int(k)).hex() if ad >= 0xD000 and ad < 0xE000 else P.r(i, ad, int(k)).hex() for i in (0, 1)))
        elif c == 'duel':
            P.rooms()
    P.close()


if __name__ == '__main__':
    main()
