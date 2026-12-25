#!/usr/bin/env python3
"""Headless test runner: boot a disc image in a libretro core (Beetle PSX)
and follow a script of button presses, saving screenshots.

    python3 tools/kakuge/play.py CORE.so GAME.cue SYSTEM_DIR SCRIPT OUTDIR

SYSTEM_DIR holds the BIOS (scph5500.bin for the Japanese disc). SCRIPT is a
text file, one command per line:

    wait N            run N frames
    press BTN [N]     hold BTN for N frames (default 6), then release for 6
    hold BTN|none N   hold BTN for N frames without releasing afterwards
    shot NAME         save OUTDIR/NAME.png
    save NAME / load NAME   savestate to / from OUTDIR/NAME.state
    dump ADDR LEN NAME      main RAM (hex address and length) to OUTDIR/NAME.bin
    sram NAME               memory card 1 to OUTDIR/NAME.mcr
    poke ADDR HEX           write bytes (hex string) to main RAM
    pin ADDR HEX / unpin    write those bytes again every frame (unpin: stop all)
    # comment

Buttons: up down left right cross circle square triangle start select l1 r1 l2 r2;
prefix 2/ for controller 2 (press 2/circle, press right+2/left).
"""
import ctypes as C
import os
import sys

RETRO_DEVICE_JOYPAD = 1
BTN = {'b': 0, 'cross': 0, 'y': 1, 'square': 1, 'select': 2, 'start': 3, 'up': 4,
       'down': 5, 'left': 6, 'right': 7, 'a': 8, 'circle': 8, 'x': 9, 'triangle': 9,
       'l': 10, 'l1': 10, 'r': 11, 'r1': 11, 'l2': 12, 'r2': 13}


class GameInfo(C.Structure):
    _fields_ = [('path', C.c_char_p), ('data', C.c_void_p), ('size', C.c_size_t),
                ('meta', C.c_char_p)]


class Variable(C.Structure):
    _fields_ = [('key', C.c_char_p), ('value', C.c_char_p)]


ENV = C.CFUNCTYPE(C.c_bool, C.c_uint, C.c_void_p)
VIDEO = C.CFUNCTYPE(None, C.c_void_p, C.c_uint, C.c_uint, C.c_size_t)
AUDIO = C.CFUNCTYPE(None, C.c_int16, C.c_int16)
AUDIO_BATCH = C.CFUNCTYPE(C.c_size_t, C.c_void_p, C.c_size_t)
POLL = C.CFUNCTYPE(None)
STATE = C.CFUNCTYPE(C.c_int16, C.c_uint, C.c_uint, C.c_uint, C.c_uint)

OPTIONS = {
    b'beetle_psx_renderer': b'software',
    b'beetle_psx_skip_bios': b'enabled',
    b'beetle_psx_cd_access_method': b'sync',
    b'beetle_psx_frame_duping': b'disabled',
    b'beetle_psx_crop_overscan': b'disabled',
}


class Core:
    def __init__(self, path, sysdir):
        self.lib = C.CDLL(path)
        self.sysdir = C.c_char_p(os.path.abspath(sysdir).encode())
        self.pixfmt = 0
        self.frame = None
        self.pressed = set()
        self.pins = {}
        self._keep = []
        self._cb()
        self.lib.retro_init()

    def _cb(self):
        def env(cmd, data):
            cmd &= 0xFFFF
            if cmd in (9, 31):          # system / save directory
                C.cast(data, C.POINTER(C.c_char_p))[0] = self.sysdir.value
                return True
            if cmd == 10:               # pixel format
                self.pixfmt = C.cast(data, C.POINTER(C.c_int))[0]
                return True
            if cmd == 15:               # GET_VARIABLE
                v = C.cast(data, C.POINTER(Variable))[0]
                val = OPTIONS.get(v.key)
                if os.environ.get('PLAY_DEBUG'):
                    print('option', v.key, val, file=sys.stderr)
                if val is None:
                    return False
                buf = C.create_string_buffer(val)
                self._keep.append(buf)
                C.cast(data, C.POINTER(C.c_void_p))[1] = C.addressof(buf)
                return True
            if cmd == 3:                # GET_CAN_DUPE
                C.cast(data, C.POINTER(C.c_bool))[0] = True
                return True
            if cmd == 17:               # GET_VARIABLE_UPDATE
                C.cast(data, C.POINTER(C.c_bool))[0] = False
                return True
            if cmd == 52:               # GET_CORE_OPTIONS_VERSION
                C.cast(data, C.POINTER(C.c_uint))[0] = 0
                return True
            return False

        def video(data, w, h, pitch):
            if data:
                self.frame = (C.string_at(data, pitch * h), w, h, pitch)

        self.cbs = (ENV(env), VIDEO(video), AUDIO(lambda l, r: None),
                    AUDIO_BATCH(lambda d, n: n), POLL(lambda: None),
                    STATE(lambda port, dev, idx, i: 1 if dev == RETRO_DEVICE_JOYPAD
                          and (port, i) in self.pressed else 0))
        self.lib.retro_set_environment(self.cbs[0])
        self.lib.retro_set_video_refresh(self.cbs[1])
        self.lib.retro_set_audio_sample(self.cbs[2])
        self.lib.retro_set_audio_sample_batch(self.cbs[3])
        self.lib.retro_set_input_poll(self.cbs[4])
        self.lib.retro_set_input_state(self.cbs[5])

    def load(self, game):
        gi = GameInfo(os.path.abspath(game).encode(), None, 0, None)
        if not self.lib.retro_load_game(C.byref(gi)):
            raise RuntimeError('retro_load_game failed')
        self.lib.retro_set_controller_port_device(0, RETRO_DEVICE_JOYPAD)
        self.lib.retro_set_controller_port_device(1, RETRO_DEVICE_JOYPAD)

    def ram(self):
        self.lib.retro_get_memory_data.restype = C.c_void_p
        return self.lib.retro_get_memory_data(2)

    def run(self, n=1):
        for _ in range(n):
            if self.pins:
                ram = self.ram()
                for a, b in self.pins.items():
                    C.memmove(ram + a, b, len(b))
            self.lib.retro_run()

    def shot(self, path):
        from PIL import Image
        data, w, h, pitch = self.frame
        if self.pixfmt == 1:            # XRGB8888
            im = Image.frombuffer('RGBX', (w, h), data, 'raw', 'BGRX', pitch, 1).convert('RGB')
        else:                           # RGB565 / 0RGB1555
            im = Image.frombuffer('RGB', (w, h), data, 'raw',
                                  'BGR;16' if self.pixfmt == 2 else 'BGR;15', pitch, 1)
        im.save(path)

    def save_state(self, path):
        n = self.lib.retro_serialize_size()
        buf = C.create_string_buffer(n)
        assert self.lib.retro_serialize(buf, C.c_size_t(n))
        open(path, 'wb').write(buf.raw)

    def load_state(self, path):
        d = open(path, 'rb').read()
        assert self.lib.retro_unserialize(d, C.c_size_t(len(d)))


def main(core, game, sysdir, script, outdir):
    os.makedirs(outdir, exist_ok=True)
    c = Core(core, sysdir)
    c.load(game)
    for line in open(script):
        w = line.split('#')[0].split()
        if not w:
            continue
        op = w[0]
        if op == 'wait':
            c.run(int(w[1]))
        elif op == 'press':
            c.pressed = {(1, BTN[b[2:]]) if b.startswith('2/') else (0, BTN[b])
                         for b in w[1].split('+')}
            c.run(int(w[2]) if len(w) > 2 else 6)
            c.pressed = set()
            c.run(6)
        elif op == 'hold':            # hold BTN[+BTN]|none N: no release afterwards
            c.pressed = set() if w[1] == 'none' else {
                (1, BTN[b[2:]]) if b.startswith('2/') else (0, BTN[b]) for b in w[1].split('+')}
            c.run(int(w[2]))
        elif op == 'shot':
            if c.frame is None:         # straight after load: no frame drawn yet
                c.run(1)
            c.shot(os.path.join(outdir, w[1] + '.png'))
            print('shot', w[1], flush=True)
        elif op == 'dump':            # dump ADDR LEN NAME: main RAM to OUTDIR/NAME.bin
            a, n = int(w[1], 16) & 0x1FFFFF, int(w[2], 16)
            c.lib.retro_get_memory_data.restype = C.c_void_p
            ram = c.lib.retro_get_memory_data(2)
            open(os.path.join(outdir, w[3] + '.bin'), 'wb').write(C.string_at(ram + a, n))
        elif op == 'poke':            # poke ADDR HEX: write bytes to main RAM
            a, b = int(w[1], 16) & 0x1FFFFF, bytes.fromhex(w[2])
            C.memmove(c.ram() + a, b, len(b))
        elif op == 'pin':
            c.pins[int(w[1], 16) & 0x1FFFFF] = bytes.fromhex(w[2])
        elif op == 'unpin':
            c.pins = {}
        elif op == 'sram':            # sram NAME: memory card 1 (save RAM) to OUTDIR/NAME.mcr
            c.lib.retro_get_memory_data.restype = C.c_void_p
            c.lib.retro_get_memory_size.restype = C.c_size_t
            p, n = c.lib.retro_get_memory_data(0), c.lib.retro_get_memory_size(0)
            open(os.path.join(outdir, w[1] + '.mcr'), 'wb').write(C.string_at(p, n) if p else b'')
        elif op == 'save':
            c.save_state(os.path.join(outdir, w[1] + '.state'))
        elif op == 'load':
            c.load_state(os.path.join(outdir, w[1] + '.state'))
        else:
            raise SystemExit('unknown command: ' + line)


if __name__ == '__main__':
    if len(sys.argv) != 6:
        sys.exit(__doc__)
    main(*sys.argv[1:])
