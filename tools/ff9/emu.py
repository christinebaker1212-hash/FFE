"""Headless libretro frontend for the test runs (SwanStation, the libretro port of DuckStation).

  e = Emu(core_so, 'disc.cue', workdir); e.run(600); e.tap('start'); e.shot('x.png'); e.ram[...]
"""
import ctypes as C, os, sys
import numpy as np

BTN = dict(cross=0, square=1, select=2, start=3, up=4, down=5, left=6, right=7, circle=8, triangle=9,
           l1=10, r1=11, l2=12, r2=13, l3=14, r3=15)

class Info(C.Structure):
    _fields_ = [('path', C.c_char_p), ('data', C.c_void_p), ('size', C.c_size_t), ('meta', C.c_char_p)]
class Var(C.Structure):
    _fields_ = [('key', C.c_char_p), ('value', C.c_char_p)]

class Emu:
    def __init__(self, core, disc, work, opts=None, verbose=False):
        os.makedirs(work, exist_ok=True)
        self.work = work.encode(); self.opts = {k.encode(): v.encode() for k, v in (opts or {}).items()}
        self.keys = set(); self.frame = None; self.fmt = 0; self.n = 0; self.want = False; self._keep = []
        self.verbose = verbose; self.seen = {}
        L = self.L = C.CDLL(core)
        ENV = C.CFUNCTYPE(C.c_bool, C.c_uint, C.c_void_p)
        VID = C.CFUNCTYPE(None, C.c_void_p, C.c_uint, C.c_uint, C.c_size_t)
        AUD = C.CFUNCTYPE(None, C.c_int16, C.c_int16); AUB = C.CFUNCTYPE(C.c_size_t, C.c_void_p, C.c_size_t)
        POL = C.CFUNCTYPE(None); INP = C.CFUNCTYPE(C.c_int16, C.c_uint, C.c_uint, C.c_uint, C.c_uint)
        LOG = C.CFUNCTYPE(None, C.c_int, C.c_char_p, C.c_long, C.c_long, C.c_long, C.c_long)
        def log(lv, fmt, a, b, c, d):
            if self.verbose: sys.stderr.write('[core] %s | %x %x\n' % (fmt.decode('latin1').strip(), a & 0xffffffff, b & 0xffffffff))
        self._log = LOG(log)
        def env(cmd, data):
            cmd &= 0xFFFF
            if cmd == 27: C.cast(data, C.POINTER(C.c_void_p))[0] = C.cast(self._log, C.c_void_p).value; return True
            if cmd in (9, 31, 30): C.cast(data, C.POINTER(C.c_char_p))[0] = self.work; return True
            if cmd == 10: self.fmt = C.cast(data, C.POINTER(C.c_int))[0]; return True
            if cmd == 15:
                v = C.cast(data, C.POINTER(Var))
                k = v[0].key; self.seen[k] = 1
                if k in self.opts: v[0].value = self.opts[k]; return True
                return False
            if cmd == 17: C.cast(data, C.POINTER(C.c_bool))[0] = False; return True
            if cmd == 52: C.cast(data, C.POINTER(C.c_uint))[0] = 0; return True
            if cmd == 3: C.cast(data, C.POINTER(C.c_bool))[0] = True; return True
            return False
        def vid(p, w, h, pitch):
            self.n += 1
            if p and self.want: self.frame = (C.string_at(p, pitch * h), w, h, pitch)
        def inp(port, dev, idx, i):
            if port or dev & 0xFF != 1: return 0
            if i == 256: return sum(1 << k for k in self.keys)
            return 1 if i in self.keys else 0
        self._cb = [ENV(env), VID(vid), AUD(lambda a, b: None), AUB(lambda p, n: n), POL(lambda: None), INP(inp)]
        L.retro_set_environment(self._cb[0]); L.retro_set_video_refresh(self._cb[1]); L.retro_set_audio_sample(self._cb[2])
        L.retro_set_audio_sample_batch(self._cb[3]); L.retro_set_input_poll(self._cb[4]); L.retro_set_input_state(self._cb[5])
        L.retro_init()
        g = Info(disc.encode(), None, 0, None); L.retro_load_game.restype = C.c_bool
        if not L.retro_load_game(C.byref(g)): raise RuntimeError('load failed')
        L.retro_get_memory_data.restype = C.c_void_p; L.retro_get_memory_size.restype = C.c_size_t
        L.retro_serialize_size.restype = C.c_size_t; L.retro_serialize.restype = C.c_bool; L.retro_unserialize.restype = C.c_bool
        self.attach()
    def attach(self):
        p = self.L.retro_get_memory_data(2); n = self.L.retro_get_memory_size(2)
        self.ram = np.ctypeslib.as_array(C.cast(p, C.POINTER(C.c_uint8)), (n,)) if p else None
    def run(self, n=1):
        for _ in range(n): self.L.retro_run()
        if self.ram is None: self.attach()
    def hold(self, *b): self.keys = {BTN[x] for x in b}
    def tap(self, b, down=4, up=8): self.hold(b); self.run(down); self.hold(); self.run(up)
    def image(self):
        from PIL import Image
        self.want = True; self.run(1); self.want = False
        d, w, h, pitch = self.frame
        if self.fmt == 1:
            a = np.frombuffer(d, 'u1').reshape(h, pitch)[:, :w * 4].reshape(h, w, 4); a = a[:, :, [2, 1, 0]]
        else:
            v = np.frombuffer(d, '<u2').reshape(h, pitch // 2)[:, :w].astype('u4')
            a = np.stack([(v >> 11) * 255 // 31, (v >> 5 & 63) * 255 // 63, (v & 31) * 255 // 31], -1).astype('u1')
        return Image.fromarray(a.astype('u1'))
    def shot(self, path): self.image().save(path)
    def r32(self, a): a &= 0x1FFFFF; return int.from_bytes(self.ram[a:a + 4].tobytes(), 'little')
    def r16(self, a): a &= 0x1FFFFF; return int.from_bytes(self.ram[a:a + 2].tobytes(), 'little')
    def mem(self, a, n): a &= 0x1FFFFF; return self.ram[a:a + n].tobytes()
    def save(self, path=None):
        n = self.L.retro_serialize_size(); b = C.create_string_buffer(n)
        assert self.L.retro_serialize(b, C.c_size_t(n))
        if path: open(path, 'wb').write(b.raw)
        return b.raw
    def load(self, s):
        if isinstance(s, str): s = open(s, 'rb').read()
        assert self.L.retro_unserialize(C.create_string_buffer(s, len(s)), C.c_size_t(len(s))); self.attach()
