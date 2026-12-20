#!/usr/bin/env python3
"""Headless scripted libretro runner (built for Beetle PSX / mednafen_psx_libretro).

Usage as a library:

    from play import Emu
    e = Emu(core, disc_cue, system_dir)
    e.run(120)                      # frames
    e.press('START', frames=4)      # hold a button, then release
    e.hold(['RIGHT'], 30, port=1)   # second controller
    e.shot('out.png')               # screenshot of the last frame
    e.save('x.state'); e.load('x.state')
    e.peek(0x8013a000, 4); e.poke(0x80010000, b'\x00')
    e.pin(0x800c1234, b'\x00\x00')  # rewritten every frame
    e.find(b'...')                  # search main RAM

As a CLI it runs a script file (Python, with `e` bound to the emulator):

    python3 tools/play.py --core CORE --disc X.cue --bios DIR script.py [args]

Environment variables PLAY_CORE / PLAY_BIOS give defaults for --core / --bios.
"""
import ctypes as C
import os, sys, struct, time

RETRO_DEVICE_JOYPAD = 1
BUTTONS = {'B': 0, 'Y': 1, 'SELECT': 2, 'START': 3, 'UP': 4, 'DOWN': 5, 'LEFT': 6,
           'RIGHT': 7, 'A': 8, 'X': 9, 'L': 10, 'R': 11, 'L2': 12, 'R2': 13,
           'L3': 14, 'R3': 15}
# PlayStation names (libretro RetroPad layout as used by Beetle PSX)
PSX = {'CROSS': 'B', 'CIRCLE': 'A', 'SQUARE': 'Y', 'TRIANGLE': 'X',
       'L1': 'L', 'R1': 'R'}


class GameInfo(C.Structure):
    _fields_ = [('path', C.c_char_p), ('data', C.c_void_p), ('size', C.c_size_t),
                ('meta', C.c_char_p)]


class Variable(C.Structure):
    _fields_ = [('key', C.c_char_p), ('value', C.c_char_p)]


class SystemAVInfo(C.Structure):
    _fields_ = [('base_width', C.c_uint), ('base_height', C.c_uint),
                ('max_width', C.c_uint), ('max_height', C.c_uint),
                ('aspect', C.c_float), ('fps', C.c_double), ('sample_rate', C.c_double)]


ENV_CB = C.CFUNCTYPE(C.c_bool, C.c_uint, C.c_void_p)
VIDEO_CB = C.CFUNCTYPE(None, C.c_void_p, C.c_uint, C.c_uint, C.c_size_t)
AUDIO_CB = C.CFUNCTYPE(None, C.c_int16, C.c_int16)
AUDIOB_CB = C.CFUNCTYPE(C.c_size_t, C.c_void_p, C.c_size_t)
POLL_CB = C.CFUNCTYPE(None)
STATE_CB = C.CFUNCTYPE(C.c_int16, C.c_uint, C.c_uint, C.c_uint, C.c_uint)
LOG_CB = C.CFUNCTYPE(None, C.c_int, C.c_char_p)  # variadic; we only print fmt


class LogCallback(C.Structure):
    _fields_ = [('log', C.c_void_p)]


DEFAULT_OPTS = {
    # accuracy: interpreter CPU, no overclock, no hacks
    'beetle_psx_cpu_dynarec': 'disabled',
    'beetle_psx_renderer': 'software',
    'beetle_psx_internal_resolution': '1x(native)',
    'beetle_psx_cd_access_method': 'sync',
    'beetle_psx_cd_fastload': '2x(native)',
    'beetle_psx_skip_bios': 'disabled',
    'beetle_psx_cpu_freq_scale': '100%(native)',
    'beetle_psx_gte_overclock': 'disabled',
    'beetle_psx_memcard_left_index': '0',
    'beetle_psx_use_mednafen_memcard0_method': 'libretro',
    'beetle_psx_enable_memcard1': 'enabled',
    'beetle_psx_frame_duping': 'disabled',
    'beetle_psx_dither_mode': '1x(native)',
    'beetle_psx_crop_overscan': 'disabled',
    'beetle_psx_analog_toggle': 'disabled',
}


class Emu:
    def __init__(self, core, disc, system_dir, save_dir=None, opts=None, verbose=False):
        self.verbose = verbose
        self.opts = dict(DEFAULT_OPTS)
        if opts:
            self.opts.update(opts)
        self._optbuf = {}
        self.sysdir = C.create_string_buffer(os.path.abspath(system_dir).encode())
        self.savedir = C.create_string_buffer(os.path.abspath(save_dir or system_dir).encode())
        self.lib = C.CDLL(os.path.abspath(core))
        self.frame = None   # (w, h, pitch, bytes)
        self.pixfmt = 0
        self.inputs = [set(), set()]
        self.pins = {}
        self.frames = 0
        self.hooks = []
        l = self.lib
        self._env = ENV_CB(self._env_cb)
        self._video = VIDEO_CB(self._video_cb)
        self._audio = AUDIO_CB(lambda l_, r_: None)
        self._audiob = AUDIOB_CB(lambda d, n: n)
        self._poll = POLL_CB(lambda: None)
        self._state = STATE_CB(self._state_cb)
        self._log = LOG_CB(self._log_cb)
        self._logstruct = LogCallback(C.cast(self._log, C.c_void_p))
        l.retro_set_environment(self._env)
        l.retro_set_video_refresh(self._video)
        l.retro_set_audio_sample(self._audio)
        l.retro_set_audio_sample_batch(self._audiob)
        l.retro_set_input_poll(self._poll)
        l.retro_set_input_state(self._state)
        l.retro_init()
        self.gi = GameInfo(os.path.abspath(disc).encode(), None, 0, None)
        l.retro_load_game.restype = C.c_bool
        if not l.retro_load_game(C.byref(self.gi)):
            raise RuntimeError('retro_load_game failed')
        for p in (0, 1):
            l.retro_set_controller_port_device(p, RETRO_DEVICE_JOYPAD)
        l.retro_get_memory_data.restype = C.c_void_p
        l.retro_get_memory_size.restype = C.c_size_t
        l.retro_serialize_size.restype = C.c_size_t
        l.retro_serialize.restype = C.c_bool
        l.retro_unserialize.restype = C.c_bool
        self.ram_ptr = l.retro_get_memory_data(2)
        self.ram_size = l.retro_get_memory_size(2)
        self.ram = (C.c_uint8 * self.ram_size).from_address(self.ram_ptr)

    # ---- callbacks ----
    def _log_cb(self, level, fmt):
        if self.verbose:
            sys.stderr.write('[core] ' + fmt.decode(errors='replace'))

    def _env_cb(self, cmd, data):
        cmd &= 0xFFFF
        if cmd == 9 or cmd == 31:   # system dir / save dir
            C.cast(data, C.POINTER(C.c_void_p))[0] = C.addressof(self.sysdir if cmd == 9 else self.savedir)
            return True
        if cmd == 10:   # pixel format
            self.pixfmt = C.cast(data, C.POINTER(C.c_int))[0]
            return True
        if cmd == 15:   # get variable
            v = C.cast(data, C.POINTER(Variable))[0]
            key = v.key.decode()
            if key in self.opts:
                b = self._optbuf.setdefault(key, C.create_string_buffer(self.opts[key].encode()))
                C.cast(data, C.POINTER(C.c_void_p))[1] = C.addressof(b)
                return True
            C.cast(data, C.POINTER(C.c_void_p))[1] = None
            return False
        if cmd == 17:   # variable update
            C.cast(data, C.POINTER(C.c_bool))[0] = False
            return True
        if cmd == 27:   # log interface
            C.cast(data, C.POINTER(C.c_void_p))[0] = C.cast(self._log, C.c_void_p).value
            return True
        if cmd == 3:    # can dupe
            C.cast(data, C.POINTER(C.c_bool))[0] = True
            return True
        if cmd == 52:   # core options version
            C.cast(data, C.POINTER(C.c_uint))[0] = 0
            return True
        return False

    def _video_cb(self, data, w, h, pitch):
        if data:
            self.frame = (w, h, pitch, C.string_at(data, pitch * h))

    def _state_cb(self, port, device, index, id_):
        if port > 1 or device != RETRO_DEVICE_JOYPAD:
            return 0
        if id_ == 256:  # bitmask
            m = 0
            for b in self.inputs[port]:
                m |= 1 << BUTTONS[b]
            return m
        for b in self.inputs[port]:
            if BUTTONS[b] == id_:
                return 1
        return 0

    # ---- control ----
    @staticmethod
    def _names(btns):
        if isinstance(btns, str):
            btns = [btns]
        return {PSX.get(b.upper(), b.upper()) for b in btns}

    def run(self, n=1):
        for _ in range(n):
            for a, v in self.pins.items():
                self.poke(a, v)
            self.lib.retro_run()
            self.frames += 1
            for h in self.hooks:
                h(self)

    def hold(self, btns, frames, port=0):
        self.inputs[port] = self._names(btns)
        self.run(frames)
        self.inputs[port] = set()

    def press(self, btns, frames=3, after=10, port=0):
        self.hold(btns, frames, port)
        self.run(after)

    def seq(self, items, port=0):
        """items: list of 'BTN', 'BTN*frames', 'wait:N', or (btns, frames, after)."""
        for it in items:
            if isinstance(it, tuple):
                self.press(*it, port=port)
            elif it.startswith('wait:'):
                self.run(int(it[5:]))
            elif '*' in it:
                b, n = it.split('*')
                self.press(b.split('+'), int(n), port=port)
            else:
                self.press(it.split('+'), port=port)

    # ---- memory ----
    def _off(self, addr):
        return (addr & 0x1FFFFFFF) & (self.ram_size - 1)

    def peek(self, addr, n=1):
        o = self._off(addr)
        return bytes(self.ram[o:o + n])

    def u8(self, a): return self.peek(a, 1)[0]
    def u16(self, a): return struct.unpack('<H', self.peek(a, 2))[0]
    def u32(self, a): return struct.unpack('<I', self.peek(a, 4))[0]

    def poke(self, addr, data):
        o = self._off(addr)
        C.memmove(self.ram_ptr + o, bytes(data), len(data))

    def pin(self, addr, data):
        self.pins[addr] = bytes(data)

    def unpin(self, addr=None):
        if addr is None:
            self.pins.clear()
        else:
            self.pins.pop(addr, None)

    def card(self):
        """Memory card 1 (libretro SAVE_RAM) contents."""
        n = self.lib.retro_get_memory_size(0)
        return C.string_at(self.lib.retro_get_memory_data(0), n)

    def set_card(self, data):
        n = self.lib.retro_get_memory_size(0)
        assert len(data) == n, (len(data), n)
        C.memmove(self.lib.retro_get_memory_data(0), data, n)

    def find(self, pat, start=0):
        b = bytes(self.ram)
        res = []
        i = b.find(pat, start)
        while i >= 0:
            res.append(0x80000000 + i)
            i = b.find(pat, i + 1)
        return res

    def dump_ram(self):
        return bytes(self.ram)

    # ---- states ----
    def save(self, path):
        n = self.lib.retro_serialize_size()
        buf = C.create_string_buffer(n)
        assert self.lib.retro_serialize(buf, n)
        open(path, 'wb').write(buf.raw)

    def load(self, path):
        d = open(path, 'rb').read()
        buf = C.create_string_buffer(d, len(d))
        assert self.lib.retro_unserialize(buf, len(d))

    # ---- video ----
    def image(self):
        from PIL import Image
        w, h, pitch, data = self.frame
        if self.pixfmt == 1:   # XRGB8888
            im = Image.frombuffer('RGBX', (w, h), data, 'raw', 'BGRX', pitch, 1)
            return im.convert('RGB')
        elif self.pixfmt == 2:  # RGB565
            im = Image.frombuffer('RGB', (w, h), data, 'raw', 'BGR;16', pitch, 1)
            return im
        im = Image.frombuffer('RGB', (w, h), data, 'raw', 'BGR;15', pitch, 1)
        return im

    def shot(self, path, scale=1):
        im = self.image()
        if scale != 1:
            from PIL import Image
            im = im.resize((im.width * scale, im.height * scale), Image.NEAREST)
        im.save(path)
        return path


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument('--core', default=os.environ.get('PLAY_CORE'))
    ap.add_argument('--disc', required=True)
    ap.add_argument('--bios', default=os.environ.get('PLAY_BIOS'))
    ap.add_argument('--save-dir')
    ap.add_argument('-v', action='store_true')
    ap.add_argument('script')
    ap.add_argument('args', nargs='*')
    a = ap.parse_args()
    e = Emu(a.core, a.disc, a.bios, a.save_dir, verbose=a.v)
    g = {'e': e, 'args': a.args, '__name__': '__play__', '__file__': a.script}
    sys.argv = [a.script] + a.args
    exec(compile(open(a.script).read(), a.script, 'exec'), g)


if __name__ == '__main__':
    main()
