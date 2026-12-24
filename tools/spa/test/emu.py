"""Sonic Pocket Adventure (GBC port) tests: a driver for the SameBoy runner build/sbsh3 (tools/spa/setup_env.sh).
Emu(rom).f(n, keys) runs n frames with the keys held (letters: r l u d a b t = Start, s = Select; '-' none),
.r(addr, n) reads memory, .R(bank, addr, n) a WRAM bank, .P(bank, addr, hex) pokes, .v() the VRAM/OAM checker's
count of violations, .shot(png) a screenshot, .save / .load a state (only for the same build)."""
import os
import re
import subprocess

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), '..', '..', '..'))


class Emu:
    def __init__(self, rom=None, core=None, model=None, exe='sbsh3'):
        env = dict(os.environ)
        if core:
            env['SBSH_CORE'] = core
        self.rom = rom or os.path.join(ROOT, 'build', 'spa.gbc')
        a = [os.path.join(ROOT, 'build', exe), self.rom]
        a += ['--model', model] if model else []
        self.p = subprocess.Popen(a, stdin=subprocess.PIPE, stdout=subprocess.PIPE, stderr=open(os.environ['EMU_ERR'], 'a') if 'EMU_ERR' in os.environ else subprocess.DEVNULL,
                                  cwd=ROOT, env=env, text=True)

    def cmd(self, s):
        self.p.stdin.write(s + '\n')
        self.p.stdin.flush()
        return self.p.stdout.readline().strip()

    def f(self, n=1, keys='-'):
        return self.cmd('f %d %s' % (n, keys))

    def r(self, a, n=1):
        return bytes.fromhex(self.cmd('r %X %d' % (a, n)))

    def R(self, bank, a, n=1):
        return bytes.fromhex(self.cmd('R %X %X %d' % (bank, a, n)))

    def P(self, bank, a, hx):
        return self.cmd('P %X %X %s' % (bank, a, hx))

    def c(self, off, n=1):
        """cart RAM"""
        return bytes.fromhex(self.cmd('c %X %d' % (off, n)))

    def C(self, off, hx):
        return self.cmd('C %X %s' % (off, hx))

    def v(self):
        return self.cmd('v')

    def shot(self, png, scale=2):
        from PIL import Image
        png = os.path.abspath(png)
        t = png + '.ppm'
        self.cmd('s ' + t)
        im = Image.open(t)
        im.resize((im.width * scale, im.height * scale), Image.NEAREST).save(png)
        os.remove(t)

    def save(self, p):
        return self.cmd('S ' + p)

    def load(self, p):
        return self.cmd('L ' + p)

    def q(self):
        try:
            self.cmd('q')
        except Exception:
            pass

    def start(self, R=None, level=0):
        """from power on to the first level in play (PRESS "A" BUTTON: A, the menu's START: A); then to level
        `level` (0-12)"""
        self.f(700)
        self.f(4, 'a')
        self.f(200)
        self.f(4, 'a')
        self.f(200)
        Q = R or (ram(self.rom) if os.path.exists(os.path.splitext(self.rom)[0] + '.ram') else None)
        if Q and 'dm_on' in Q:                  # (the presses missed: the demo, or the title still: A again)
            for k in range(40):
                t0 = self.r(Q['lvl_time'], 2)
                self.f(20)
                if not self.r(Q['dm_on'], 1)[0] and self.r(Q['lvl_time'], 2) != t0:
                    break
                self.f(4, 'a')
                self.f(150)
        if level:
            self.P(0, R['cur_level'], '%02X' % (level - 1))
            self.P(0, R['lvl_state'], '04')
            self.f(300)


def ram(rom):
    """the RAM labels of a build (build.py writes ROM.ram beside the ROM)"""
    d = {}
    for l in open(re.sub(r'\.gbc$', '.ram', rom)):
        a, n = l.split()
        d[n] = int(a, 16)
    return d
