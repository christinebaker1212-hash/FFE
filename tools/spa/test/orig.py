"""The original (the owner's ROM in the NGPC emulator, build/ext/beetle-ngp-libretro through build/sbsh3) beside the
port, the same input step by step: the player's state compared (position with its fractions, speeds, angle,
flags, action) and, with --pic, pictures side by side.
    python3 tools/spa/test/orig.py LEVEL SCRIPT [--rom build/spa.gbc] [--all] [--pic OUT.png EVERY] [--from STEP]
    [--t0 N] [--off K]
SCRIPT: items N:keys, N game steps with the keys held (r l u d, a = jump, - none), e.g. "60:r 20:- 30:ra 100:r".
LEVEL 0-12. A level other than 0: a scratch copy of the ROM in build/ (git-ignored) in which the level's start
(sub_39E1AB) takes that number in place of the one it is given, so the title's START goes there.
Both run without input to the level's step N (--t0, 120: LevelTime / lvl_time), the port K steps more (--off), so
that the objects are in the same phase when the script starts.
A life lost (the level's time back at its start in either): both run on without input to the level's step N again,
and the script goes on from there (the steps the restart took are not compared).
Both games make a step every second frame. The port's player stage can run a step ahead (game.s pre_run):
its player steps are counted as fc_tick + pre_f, and its state is taken when that count goes up, or a frame
later when the step was made ahead (after that step's objects, which can move the player: springs, hits)."""
import os
import sys
from emu import Emu, ram, ROOT

CORE = os.path.join(ROOT, 'build', 'ext', 'beetle-ngp-libretro', 'mednafen_ngp_libretro.so')
NGC = os.path.join(ROOT, 'roms', 'spa.ngc')
LVSET = 0x39E1AB - 0x200000                     # sub_39E1AB: LD A, (XIZ+0Ch) / LD (CurLevel), A
PLAYER = 0x6708                                 # PlayerObject (the port's PL has the same offsets)
LTIME = 0x67CC                                  # LevelTime: the level's steps (the port's lvl_time)
# the fields compared: name, offset, bytes
FIELDS = [('flags', 0x0B, 1), ('angle', 0x10, 1), ('x.f', 0x11, 1), ('x', 0x12, 2), ('sprfl', 0x14, 1), ('y.f', 0x15, 1),
          ('y', 0x16, 2), ('gsp', 0x18, 2), ('xsp', 0x1A, 2), ('ysp', 0x1C, 2), ('move', 0x49, 1)]
MASK = {'flags': 0xFE, 'sprfl': 0xC0}           # (bits the port does not keep: +0B bit 0, +14 below bit 6)
KEYS = {'a': 'b', 'b': 'a'}                     # (the NGPC's A is libretro B)


class Orig:
    def __init__(self, level=0, t0=120):
        rom = NGC
        if level:
            b = bytearray(open(NGC, 'rb').read())
            assert b[LVSET:LVSET + 3] == bytes.fromhex('8e0c21')
            b[LVSET:LVSET + 3] = bytes([0x21, level, 0])        # LD A, level / NOP
            rom = os.path.join(ROOT, 'build', 'spa_lv%d.ngc' % level)
            open(rom, 'wb').write(b)
        self.e = e = Emu(rom, core=CORE)
        e.f(600)
        e.f(4, 't')
        e.f(200)
        e.f(4, 'b')
        e.f(200)
        e.f(4, 'b')
        self.steps = 0
        # into the level, to its step t0 (LevelTime counts the steps): the frame it shows on
        for i in range(3000):
            e.f(1)
            if int.from_bytes(self.mem(LTIME, 2), 'little') == t0 and self.mem(PLAYER, 4) != b'\xff\xff\xff\xff':
                break
        else:
            raise SystemExit('the original did not reach the level')

    def mem(self, a, n=1):
        i = a - 0x4000
        return self.e.R(i >> 12, 0xD000 + (i & 0xFFF), n)

    def time(self):
        return int.from_bytes(self.mem(LTIME, 2), 'little')

    def again(self, t0, last):
        """a life lost: on, without input, to the level's start again (its time back below the last one seen) and
        to its step t0"""
        for i in range(6000):
            if self.time() < min(last, t0):
                break
            self.e.f(1)
        for i in range(3000):
            if self.time() == t0:
                return
            self.e.f(1)
        raise SystemExit('the original did not start the level again')

    def step(self, keys):
        """a game step with the keys held: two frames"""
        k = ''.join(KEYS.get(c, c) for c in keys) or '-'
        self.e.f(2, k)
        self.steps += 1
        return self.mem(PLAYER, 0x50)


class Port:
    def __init__(self, rom, level=0, t0=120):
        self.e, self.R = Emu(rom), ram(rom)
        e, R = self.e, self.R
        e.start()
        e.P(0, R['cur_level'], '%02X' % ((level - 1) % 13))     # the level loaded anew (as same.py)
        e.P(0, R['lvl_state'], '04')
        for i in range(300):                        # (the load: the level's time back at 0)
            e.f(1)
            if not any(e.r(R['lvl_time'], 2)) and i > 30:
                break
        for i in range(3000):                       # to its player step t0 (lvl_time and the step made ahead)
            e.f(1)
            if int.from_bytes(e.r(R['lvl_time'], 2), 'little') + e.r(R['pre_f'], 1)[0] >= t0:
                break
        self.t = e.r(R['fc_tick'], 1)[0]
        self.k = e.r(R['pre_f'], 1)[0]
        self.lag0 = e.r(R['lag_n'], 1)[0]

    def time(self):
        return int.from_bytes(self.e.r(self.R['lvl_time'], 2), 'little')

    def again(self, t0, last):
        e, R = self.e, self.R
        for i in range(6000):
            if self.time() < min(last, t0):
                break
            e.f(1)
        for i in range(3000):
            if self.time() + e.r(R['pre_f'], 1)[0] >= t0:
                break
            e.f(1)
        self.t = e.r(R['fc_tick'], 1)[0]
        self.k = e.r(R['pre_f'], 1)[0]

    def step(self, keys, nxt=None):
        """the frames until the next player step is made, the keys held. A step made ahead (pre_run: the objects
        of that step have not run yet): one frame more, the next step's keys held (the pad is read by the player's
        stage only), so that the state is the one after the step's objects, as the original's"""
        e, R = self.e, self.R
        for i in range(600):
            e.f(1, keys or '-')
            t = e.r(R['fc_tick'], 1)[0]
            k = e.r(R['pre_f'], 1)[0]
            d = ((t - self.t) & 255) + k - self.k
            self.t, self.k = t, k
            if d > 0:
                break
        if self.k:
            e.f(1, (keys if nxt is None else nxt) or '-')
            self.t = e.r(R['fc_tick'], 1)[0]
            self.k = e.r(R['pre_f'], 1)[0]
        return e.r(0xC400, 0x50)                   # (defs.s PL)


def script(s):
    out = []
    for it in s.split():
        n, _, k = it.partition(':')
        out += [k.replace('-', '')] * int(n)
    return out


def val(p, o, n):
    v = int.from_bytes(p[o:o + n], 'little')
    return v - 65536 if n == 2 and v >= 32768 else v


if __name__ == '__main__':
    a = sys.argv
    lv, keys = int(a[1]), script(a[2])
    rom = a[a.index('--rom') + 1] if '--rom' in a else os.path.join(ROOT, 'build', 'spa.gbc')
    frm = int(a[a.index('--from') + 1]) if '--from' in a else 0
    pic = a[a.index('--pic') + 1] if '--pic' in a else None
    every = int(a[a.index('--pic') + 2]) if pic else 0
    t0 = int(a[a.index('--t0') + 1]) if '--t0' in a else 120
    off = int(a[a.index('--off') + 1]) if '--off' in a else 0
    o, p = Orig(lv, t0), Port(rom, lv, t0 + off)
    ims, bad = [], 0
    lo, lp = o.time(), p.time()
    for n, k in enumerate(keys):
        po, pp = o.step(k), p.step(k, keys[n + 1] if n + 1 < len(keys) else k)
        to, tp = o.time(), p.time()
        if to < lo or tp < lp:                      # a life lost (the level's time back): both from its start again
            print('step %4d: the level again (the original%s, the port%s)' % (
                n + 1, '' if to < lo else ' not yet', '' if tp < lp else ' not yet'))
            o.again(t0, lo)
            p.again(t0 + off, lp)
            lo, lp = o.time(), p.time()
            continue
        lo, lp = to, tp
        d = [f for f, of, ln in FIELDS if (val(po, of, ln) ^ val(pp, of, ln)) & MASK.get(f, 0xFFFF)]
        if (d or '--all' in a) and n >= frm:
            bad += bool(d)
            if bad <= 40 or '--all' in a:
                print('step %4d keys %-3s %s' % (n + 1, k or '-', '  '.join(
                    '%s %d/%d' % (f, val(po, of, ln), val(pp, of, ln)) for f, of, ln in FIELDS
                    if f in d or ('--all' in a and f in ('x', 'y', 'gsp', 'xsp', 'ysp', 'angle')))))
        if pic and n % every == every - 1:
            from PIL import Image
            row = []
            for e in (o.e, p.e):
                e.shot(pic + '.t.png', 2)
                row.append(Image.open(pic + '.t.png').convert('RGB'))
            ims.append(row)
    print('%d steps, %d differ; the port: lag %d' % (len(keys), bad, (p.e.r(p.R['lag_n'], 1)[0] - p.lag0) & 255))
    o.e.q()
    p.e.q()
    if pic and ims:
        from PIL import Image
        os.remove(pic + '.t.png')
        w, h = ims[0][0].width + ims[0][1].width + 8, max(ims[0][0].height, ims[0][1].height) + 4
        per = max(1, min(3, len(ims)))
        sh = Image.new('RGB', (w * per, h * ((len(ims) + per - 1) // per)), (64, 64, 64))
        for i, (x, y) in enumerate(ims):
            sh.paste(x, ((i % per) * w, (i // per) * h))
            sh.paste(y, ((i % per) * w + x.width + 4, (i // per) * h))
        sh.save(pic)
