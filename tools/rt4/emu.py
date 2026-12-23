"""Headless scripted driver for the SwanStation (DuckStation) libretro core.

usage: emu.py --sys BIOSDIR --core CORE.so --cue GAME.cue [--load ST] [--card1 MCR] CMD...
CMD:  N            run N frames            press:BTN[+BTN][,hold[,after]]
      shot:FILE    screenshot (PNG)        save:FILE / load:FILE   savestate
      ram:FILE     dump 2 MB main RAM      vram: not exposed by the core
      poke:ADDR=HEX   peek:ADDR,LEN        seq:FILE  read commands from a file
BTN: up down left right x o s t l1 r1 l2 r2 start select
"""
import ctypes as C, sys, os, argparse, numpy as np
BT = dict(x=0, s=1, select=2, start=3, up=4, down=5, left=6, right=7, o=8, t=9, l1=10, r1=11, l2=12, r2=13, l3=14, r3=15)
OPT = {
 'swanstation_GPU_Renderer': 'Software', 'swanstation_BIOS_PatchFastBoot': 'false',
 'swanstation_Console_Region': 'Auto', 'swanstation_CDROM_LoadImageToRAM': 'false',
 'swanstation_GPU_UseThread': 'false', 'swanstation_GPU_TrueColor': 'false',
 'swanstation_GPU_ScaledDithering': 'false', 'swanstation_GPU_ResolutionScale': '1',
 'swanstation_CPU_ExecutionMode': 'Recompiler', 'swanstation_Display_CropMode': 'Overscan',
 'swanstation_MemoryCards_Card1Type': 'Libretro', 'swanstation_MemoryCards_Card2Type': 'None',
 'swanstation_Display_ShowOSDMessages': 'false', 'swanstation_CDROM_ReadSpeedup': '1',
}
class SysInfo(C.Structure):
    _fields_ = [('n', C.c_char_p), ('v', C.c_char_p), ('e', C.c_char_p), ('full', C.c_bool), ('blk', C.c_bool)]
class GameInfo(C.Structure):
    _fields_ = [('path', C.c_char_p), ('data', C.c_void_p), ('size', C.c_size_t), ('meta', C.c_char_p)]
class Var(C.Structure):
    _fields_ = [('key', C.c_char_p), ('value', C.c_char_p)]
ENV = C.CFUNCTYPE(C.c_bool, C.c_uint, C.c_void_p)
VID = C.CFUNCTYPE(None, C.c_void_p, C.c_uint, C.c_uint, C.c_size_t)
AUD = C.CFUNCTYPE(None, C.c_int16, C.c_int16)
AUB = C.CFUNCTYPE(C.c_size_t, C.c_void_p, C.c_size_t)
POL = C.CFUNCTYPE(None)
INP = C.CFUNCTYPE(C.c_int16, C.c_uint, C.c_uint, C.c_uint, C.c_uint)
LOGF = C.CFUNCTYPE(None, C.c_int, C.c_char_p)
class LogCB(C.Structure): _fields_ = [('log', LOGF)]
class Emu:
    def __init__(s, core, sysdir, cue, savedir=None, opts=None, verbose=False):
        s.opt = dict(OPT); s.opt.update(opts or {})
        s.sysd = C.create_string_buffer(sysdir.encode()); s.savd = C.create_string_buffer((savedir or sysdir).encode())
        s.keep = {}; s.btn = set(); s.frame = None; s.fmt = 0; s.verbose = verbose; s.n = 0; s.audio_peak = 0
        s.L = L = C.CDLL(core)
        s.cbs = [ENV(s._env), VID(s._vid), AUD(lambda a, b: None), AUB(s._aub), POL(lambda: None), INP(s._inp)]
        s.logcb = LOGF(s._log)
        L.retro_set_environment(s.cbs[0]); L.retro_set_video_refresh(s.cbs[1]); L.retro_set_audio_sample(s.cbs[2])
        L.retro_set_audio_sample_batch(s.cbs[3]); L.retro_set_input_poll(s.cbs[4]); L.retro_set_input_state(s.cbs[5])
        L.retro_init()
        gi = GameInfo(cue.encode(), None, 0, None)
        L.retro_load_game.argtypes = [C.c_void_p]; L.retro_load_game.restype = C.c_bool
        assert L.retro_load_game(C.byref(gi)), 'load failed'
        L.retro_get_memory_data.restype = C.c_void_p; L.retro_get_memory_size.restype = C.c_size_t
        L.retro_serialize_size.restype = C.c_size_t
        L.retro_serialize.argtypes = [C.c_void_p, C.c_size_t]; L.retro_unserialize.argtypes = [C.c_void_p, C.c_size_t]
        L.retro_serialize.restype = C.c_bool; L.retro_unserialize.restype = C.c_bool
        L.retro_set_controller_port_device(0, 1)
    def _log(s, lv, m):
        if s.verbose or lv >= 2: sys.stderr.write('core[%d] %s\n' % (lv, m.decode('utf8', 'replace').rstrip()))
    def _aub(s, d, n):
        a = np.ctypeslib.as_array(C.cast(d, C.POINTER(C.c_int16)), (n * 2,)) if n else None
        if n: s.audio_peak = max(s.audio_peak, int(np.abs(a.astype(int)).max()))
        return n
    def _env(s, cmd, d):
        cmd &= 0xffff
        if cmd in (9, 31):
            C.cast(d, C.POINTER(C.c_char_p))[0] = C.cast(s.sysd if cmd == 9 else s.savd, C.c_char_p); return True
        if cmd == 10: s.fmt = C.cast(d, C.POINTER(C.c_int))[0]; return True
        if cmd == 15:
            v = C.cast(d, C.POINTER(Var))
            k = v[0].key.decode()
            if k in s.opt:
                b = s.keep.setdefault(k, s.opt[k].encode()); v[0].value = b; return True
            return False
        if cmd == 17: C.cast(d, C.POINTER(C.c_bool))[0] = False; return True
        if cmd == 27: C.cast(d, C.POINTER(LogCB))[0].log = s.logcb; return True
        if cmd == 3: C.cast(d, C.POINTER(C.c_bool))[0] = True; return True
        return False
    def _vid(s, d, w, h, p):
        if not d: return
        s.frame = (C.string_at(d, p * h), w, h, p)
    def _inp(s, port, dev, idx, i):
        if port or dev != 1: return 0
        if i == 256: return sum(1 << b for b in s.btn)
        return 1 if i in s.btn else 0
    def run(s, n=1):
        for _ in range(n): s.L.retro_run(); s.n += 1
    def press(s, names, hold=3, after=12):
        s.btn = {BT[x] for x in names.split('+')}; s.run(hold); s.btn = set(); s.run(after)
    def image(s):
        b, w, h, p = s.frame
        if s.fmt == 1:
            a = np.frombuffer(b, np.uint8).reshape(h, p)[:, :w * 4].reshape(h, w, 4)[:, :, [2, 1, 0]]
        else:
            a = np.frombuffer(b, np.uint16).reshape(h, p // 2)[:, :w]
            if s.fmt == 2: a = np.dstack([(a >> 11) << 3, ((a >> 5) & 63) << 2, (a & 31) << 3]).astype(np.uint8)
            else: a = np.dstack([((a >> 10) & 31) << 3, ((a >> 5) & 31) << 3, (a & 31) << 3]).astype(np.uint8)
        from PIL import Image
        return Image.fromarray(np.ascontiguousarray(a))
    def ram(s): return C.string_at(s.L.retro_get_memory_data(2), 0x200000)
    def poke(s, a, b): C.memmove(s.L.retro_get_memory_data(2) + (a & 0x1fffff), b, len(b))
    def save(s, f):
        n = s.L.retro_serialize_size(); b = C.create_string_buffer(n)
        assert s.L.retro_serialize(b, n); open(f, 'wb').write(b.raw)
    def load(s, f):
        d = open(f, 'rb').read(); b = C.create_string_buffer(d, len(d)); assert s.L.retro_unserialize(b, len(d))
    def card(s): return C.string_at(s.L.retro_get_memory_data(0), 131072)
    def setcard(s, d): C.memmove(s.L.retro_get_memory_data(0), d, 131072)
    def do(s, cmds):
        for c in cmds:
            k, _, a = c.partition(':')
            if k.isdigit(): s.run(int(k))
            elif k == 'press':
                q = a.split(','); s.press(q[0], *[int(x) for x in q[1:]])
            elif k == 'shot': s.image().save(a)
            elif k == 'save': s.save(a)
            elif k == 'load': s.load(a)
            elif k == 'ram': open(a, 'wb').write(s.ram())
            elif k == 'card': open(a, 'wb').write(s.card())
            elif k == 'setcard': s.setcard(open(a, 'rb').read())
            elif k == 'poke': x, y = a.split('='); s.poke(int(x, 16), bytes.fromhex(y))
            elif k == 'peek':
                x, y = a.split(','); x = int(x, 16) & 0x1fffff; print(a, s.ram()[x:x + int(y)].hex())
            elif k == 'seq': s.do(open(a).read().split())
            else: raise SystemExit('bad cmd ' + c)
if __name__ == '__main__':
    p = argparse.ArgumentParser(); p.add_argument('--sys', required=True); p.add_argument('--core', required=True)
    p.add_argument('--cue', required=True); p.add_argument('--save'); p.add_argument('-v', action='store_true')
    a, cmds = p.parse_known_args()
    e = Emu(a.core, a.sys, a.cue, a.save, verbose=a.v); e.do(cmds)
