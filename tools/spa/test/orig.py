"""The original (the owner's ROM in the NGPC emulator, build/ext/beetle-ngp-libretro through build/sbsh3) beside the
port, the same input step by step: the player's state compared (position with its fractions, speeds, angle,
flags, action) and, with --pic, pictures side by side.
    python3 tools/spa/test/orig.py LEVEL SCRIPT [--rom build/spa.gbc] [--all] [--pic OUT.png EVERY] [--from STEP]
SCRIPT: items N:keys, N game steps with the keys held (r l u d, a = jump, - none), e.g. "60:r 20:- 30:ra 100:r".
LEVEL 0-12. A level other than 0: a scratch copy of the ROM in build/ (git-ignored) with LevelTable's entry
copied over entry 0, so the title's START goes there.
Both games make a step every second frame. The port's player stage can run a step ahead (game.s pre_run):
its player steps are counted as fc_tick + pre_f, and its state is taken when that count goes up."""
import os
import sys
from emu import Emu, ram, ROOT

CORE = os.path.join(ROOT, 'build', 'ext', 'beetle-ngp-libretro', 'mednafen_ngp_libretro.so')
NGC = os.path.join(ROOT, 'roms', 'spa.ngc')
LEVELTABLE = 0x39DE1A - 0x200000                # (14 bytes a level)
PLAYER = 0x6708                                 # PlayerObject (the port's PL has the same offsets)
GTIMER = 0x4000
# the fields compared: name, offset, bytes
FIELDS = [('flags', 0x0B, 1), ('angle', 0x10, 1), ('x.f', 0x11, 1), ('x', 0x12, 2), ('sprfl', 0x14, 1), ('y.f', 0x15, 1),
          ('y', 0x16, 2), ('gsp', 0x18, 2), ('xsp', 0x1A, 2), ('ysp', 0x1C, 2), ('move', 0x49, 1)]
MASK = {'flags': 0xFE, 'sprfl': 0xC0}           # (bits the port does not keep: +0B bit 0, +14 below bit 6)
KEYS = {'a': 'b', 'b': 'a'}                     # (the NGPC's A is libretro B)


class Orig:
    def __init__(self, level=0):
        rom = NGC
        if level:
            b = bytearray(open(NGC, 'rb').read())
            b[LEVELTABLE:LEVELTABLE + 14] = b[LEVELTABLE + 14 * level:LEVELTABLE + 14 * level + 14]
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
        # into the level: the player object's X set and standing for a while
        idle, last = 0, None
        for i in range(900):
            e.f(1)
            p = self.mem(PLAYER, 0x20)
            st = (p[0x12:0x14], p[0x16:0x18], p[0:4])
            ok = p[0x12:0x14] not in (b'\x00\x00', b'\xff\xff') and p[0:4] != b'\xff\xff\xff\xff'
            idle = idle + 1 if st == last and ok else 0
            last = st
            if idle >= 60:
                break
        # the frame after which a step's result shows: the global timer's change
        t = self.mem(GTIMER, 2)
        for i in range(8):
            e.f(1)
            u = self.mem(GTIMER, 2)
            if u != t:
                break
            t = u

    def mem(self, a, n=1):
        i = a - 0x4000
        return self.e.R(i >> 12, 0xD000 + (i & 0xFFF), n)

    def step(self, keys):
        """a game step with the keys held: two frames"""
        k = ''.join(KEYS.get(c, c) for c in keys) or '-'
        self.e.f(2, k)
        self.steps += 1
        return self.mem(PLAYER, 0x50)


class Port:
    def __init__(self, rom, level=0):
        self.e, self.R = Emu(rom), ram(rom)
        e, R = self.e, self.R
        e.start()
        e.P(0, R['cur_level'], '%02X' % ((level - 1) % 13))     # the level loaded anew (as same.py)
        e.P(0, R['lvl_state'], '04')
        idle, t = 0, e.r(R['fc_tick'], 1)[0]
        for i in range(2000):
            e.f(1)
            u = e.r(R['fc_tick'], 1)[0]
            if u != t and idle >= 8:
                break
            idle = idle + 1 if u == t else 0
            t = u
        e.f(120)                                    # (standing, as the original's wait)
        self.t = e.r(R['fc_tick'], 1)[0]
        self.k = e.r(R['pre_f'], 1)[0]
        self.lag0 = e.r(R['lag_n'], 1)[0]

    def step(self, keys):
        """the frames until the next player step is made, the keys held"""
        e, R = self.e, self.R
        for i in range(600):
            e.f(1, keys or '-')
            t = e.r(R['fc_tick'], 1)[0]
            k = e.r(R['pre_f'], 1)[0]
            d = ((t - self.t) & 255) + k - self.k
            self.t, self.k = t, k
            if d > 0:
                break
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
    o, p = Orig(lv), Port(rom, lv)
    ims, bad = [], 0
    for n, k in enumerate(keys):
        po, pp = o.step(k), p.step(k)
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
