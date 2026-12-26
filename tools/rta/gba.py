"""Python driver for gbadrv.so (mGBA 0.10). See docs/rta-text-engine.md, 'Tested with'."""
import ctypes as C, os, subprocess
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__))
KEYS = dict(A=1, B=2, SELECT=4, START=8, RIGHT=16, LEFT=32, UP=64, DOWN=128, R=256, L=512)

def _lib():
    so = os.path.join(os.environ.get('RTA_BUILD', '/tmp'), 'gbadrv.so'); src = os.path.join(HERE, 'gbadrv.c')
    if not os.path.exists(so) or os.path.getmtime(so) < os.path.getmtime(src):
        subprocess.check_call(['gcc', '-O2', '-shared', '-fPIC', '-o', so + '.%d' % os.getpid(), src, '-lmgba'])
        os.replace(so + '.%d' % os.getpid(), so)
    import shutil, tempfile          # one private copy per core, the driver has global state
    t = tempfile.NamedTemporaryFile(suffix='.so', delete=False); t.close(); shutil.copy(so, t.name)
    l = C.CDLL(t.name); os.unlink(t.name)
    l.drv_video.restype = C.POINTER(C.c_uint32 * (240 * 160)); l.drv_regs.restype = C.POINTER(C.c_uint32 * 16)
    l.drv_romrd.restype = C.POINTER(C.c_uint32); l.drv_exec.restype = C.POINTER(C.c_uint8)
    l.drv_frame.restype = l.drv_hitpc.restype = C.c_uint32
    for f in ('drv_write8', 'drv_write16', 'drv_write32', 'drv_poke'): getattr(l, f).argtypes = [C.c_uint32, C.c_uint32]
    l.drv_watch.argtypes = [C.c_uint32, C.c_uint32, C.c_int]; l.drv_bp.argtypes = [C.c_uint32]
    l.drv_read.argtypes = [C.c_uint32, C.c_char_p, C.c_int]
    return l

class Gba:
    def __init__(s, rom, sav=''):
        s.l = _lib(); r = s.l.drv_open(rom.encode(), sav.encode()); assert r == 0, r
    def frames(s, n=1): s.l.drv_frames(n)
    def keys(s, *k): s.l.drv_keys(sum(KEYS[x] for x in k))
    def press(s, *k, hold=4, wait=12):
        """press('A') or press('DOWN','A') = both together"""
        s.keys(*k); s.frames(hold); s.keys(); s.frames(wait)
    def seq(s, text, hold=4, wait=12):
        for k in text.split():
            if k.isdigit(): s.frames(int(k))
            else:
                n = 1
                if '*' in k: k, n = k.split('*')
                for _ in range(int(n)): s.press(*k.split('+'), hold=hold, wait=wait)
    def image(s):
        b = bytes(s.l.drv_video().contents)
        return Image.frombuffer('RGBX', (240, 160), b, 'raw', 'RGBX', 0, 1).convert('RGB')
    def shot(s, path, scale=1):
        im = s.image()
        if scale > 1: im = im.resize((240 * scale, 160 * scale), 0)
        im.save(path)
    def read(s, a, n):
        b = C.create_string_buffer(n); s.l.drv_read(a, b, n); return b.raw
    def u8(s, a): return s.read(a, 1)[0]
    def u16(s, a): return int.from_bytes(s.read(a, 2), 'little')
    def u32(s, a): return int.from_bytes(s.read(a, 4), 'little')
    def w8(s, a, v): s.l.drv_write8(a, v)
    def w16(s, a, v): s.l.drv_write16(a, v)
    def w32(s, a, v): s.l.drv_write32(a, v)
    def save(s):
        b = C.create_string_buffer(s.l.drv_statesize()); s.l.drv_save(b); return b.raw + s.sram()          # state + save chip
    def load(s, b):
        n = s.l.drv_statesize()
        if len(b) > n: s.setsram(b[n:])
        s.l.drv_load(b[:n])
    def sram(s):
        p = C.c_void_p(); n = s.l.drv_sram(C.byref(p)); return C.string_at(p, n)
    def setsram(s, b): s.l.drv_setsram(b, len(b))
    def regs(s): return list(s.l.drv_regs().contents)
    def trace(s, on=1): s.l.drv_trace(on)
    def romreads(s, size):
        return C.string_at(s.l.drv_romrd(), size * 4)
    def watch(s, lo, hi, kind=3): s.l.drv_watch(lo, hi, kind)
    def unwatch(s): s.l.drv_unwatch()
    def log(s):
        class L(C.Structure): _fields_ = [(n, C.c_uint32) for n in ('pc', 'addr', 'val', 'sw', 'lr', 'sp')]
        p = C.POINTER(L)(); n = s.l.drv_log(C.byref(p))
        return [(p[i].pc, p[i].addr, p[i].val, p[i].sw & 255, p[i].sw >> 8, p[i].lr) for i in range(n)]
    def bp(s, *a):
        s.l.drv_bp(0)
        for x in a: s.l.drv_bp(x)
    def runbp(s, n=60): return s.l.drv_hitpc() if s.l.drv_runbp(n) else 0
    def exec(s, n, size): return C.string_at(s.l.drv_exec(n), size // 2)
