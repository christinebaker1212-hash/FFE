"""Drive the stock DuckStation (Flathub build) for the test runs: Xvfb for the display, xdotool for
the pad, DuckStation's own GDB server for memory and breakpoints, its frame-step hotkey for time.

  d = Duck(cue, bios_dir, root); d.wait(5); d.tap('start'); d.shot('x.png'); d.mem(0x80010000, 64)
"""
import atexit, os, re, signal, socket, subprocess, time

KEYS = dict(cross='x', circle='c', square='s', triangle='d', start='Return', select='space', up='Up', down='Down',
            left='Left', right='Right', l1='q', r1='w', l2='e', r2='r')
KEYS2 = dict(cross='1', circle='2', square='3', triangle='4', start='5', select='6', up='i', down='k', left='j', right='l')          # second pad: key('2')...
QT = {'Return': 'Return', 'space': 'Space', 'Up': 'UpArrow', 'Down': 'DownArrow', 'Left': 'LeftArrow', 'Right': 'RightArrow'}

INI = """[Main]
SettingsVersion = 3
SetupWizardIncomplete = false
EmulationSpeed = {speed}
FastForwardSpeed = 0
SyncToHostRefreshRate = false
PauseOnFocusLoss = false
DisableBackgroundInput = false
ConfirmPowerOff = false
SaveStateOnExit = false
ApplyGameSettings = false
AutoEnablePatches = false
EnableDiscordPresence = false
[AutoUpdater]
CheckAtStartup = false
[BIOS]
SearchDirectory = {bios}
PathNTSCJ = scph5500.bin
PatchFastBoot = true
[GPU]
Renderer = Software
[Display]
VSync = false
ShowOSDMessages = false
CropMode = None
AspectRatio = Auto (Game Native)
[Audio]
Backend = Null
[Debug]
EnableGDBServer = true
GDBServerPort = {port}
[MemoryCards]
Card1Type = Shared
Card2Type = None
[Pad1]
Type = AnalogController
{pad}
[Pad2]
Type = DigitalController
{pad2}
[Hotkeys]
FastForward = Keyboard/Tab
FrameStep = Keyboard/F5
TogglePause = Keyboard/F6
SaveGlobalState1 = Keyboard/F1
LoadGlobalState1 = Keyboard/F2
SaveGlobalState2 = Keyboard/F3
LoadGlobalState2 = Keyboard/F4
SwitchToNextDisc = Keyboard/F8
SwitchToPreviousDisc = Keyboard/F7
"""

def prims(ram, a):
    """Decode a linked primitive list: [(kind, x, y, w, h, u, v, tpage, clut, rgb, address)]; quads give their box and first corner's uv."""
    import struct
    out = []; tp = 0; n = 0; a &= 0xFFFFFF
    while a != 0xFFFFFF and n < 200000:
        n += 1; a &= 0x1FFFFC; t = struct.unpack_from('<I', ram, a)[0]; k = t >> 24; w = struct.unpack_from('<%dI' % k, ram, a + 4); i = 0
        while i < k:
            c = w[i]; op = c >> 24; rgb = c & 0xFFFFFF; s16 = lambda v: (v & 0x7FF) - ((v & 0x400) << 1); xy = lambda v: (s16(v), s16(v >> 16))
            if 0x20 <= op < 0x40:
                gour, quad, tex = op >> 4 & 1, op >> 3 & 1, op >> 2 & 1; nv = 3 + quad; P = []; UV = []; j = i + 1
                for q in range(nv):
                    if gour and q: j += 1
                    P.append(xy(w[j])); j += 1
                    if tex: UV.append(w[j]); j += 1
                x0, y0 = min(p[0] for p in P), min(p[1] for p in P); x1, y1 = max(p[0] for p in P), max(p[1] for p in P)
                if tex:
                    us = [v & 255 for v in UV]; vs = [v >> 8 & 255 for v in UV]
                    out.append(('Q%02X' % op, x0, y0, x1 - x0, y1 - y0, min(us), min(vs), UV[1] >> 16, UV[0] >> 16, rgb, a, max(us) - min(us), max(vs) - min(vs)))
                else: out.append(('F%02X' % op, x0, y0, x1 - x0, y1 - y0, 0, 0, 0, 0, rgb, a, 0, 0))
                i = j
            elif 0x60 <= op < 0x80:
                size = op >> 3 & 3; tex = op >> 2 & 1; x, y = xy(w[i + 1]); j = i + 2; uv = 0
                if tex: uv = w[j]; j += 1
                if size == 0: W, H = w[j] & 0xFFFF, w[j] >> 16; j += 1
                else: W = H = {1: 1, 2: 8, 3: 16}[size]
                out.append((('S' if tex else 'T') + '%02X' % op, x, y, W, H, uv & 255, uv >> 8 & 255, tp, uv >> 16, rgb, a, W, H)); i = j
            elif 0x40 <= op < 0x60:
                if op & 8:
                    while i < k and w[i] & 0xF000F000 != 0x50005000: i += 1
                    i += 1
                else: i += 4 if op & 16 else 3
            elif op == 0xE1: tp = c & 0x1FF; i += 1
            elif op == 0xA0: i = k
            elif op == 0x02: i += 3
            elif op == 0x80: i += 4
            else: i += 1
        a = t & 0xFFFFFF
    return out

class Duck:
    def __init__(self, cue, bios, root, disp=77, port=2345, speed=1.0, extra=()):
        self.root = os.path.abspath(root); data = self.root + '/duckstation'; os.makedirs(data, exist_ok=True)
        pad = '\n'.join('%s = Keyboard/%s' % (n[0].upper() + n[1:], QT.get(k, k.upper())) for n, k in KEYS.items())
        pad2 = '\n'.join('%s = Keyboard/%s' % (n[0].upper() + n[1:], k.upper()) for n, k in KEYS2.items())
        ini = INI if not os.environ.get('PUYO_TAP') else INI + '[ControllerPorts]\nMultitapMode = %s\n' % os.environ['PUYO_TAP'] + ''.join('[Pad%d]\nType = DigitalController\nCircle = Keyboard/%d\n' % (i, 7 + i % 3) for i in range(3, 9))      # four players
        open(data + '/settings.ini', 'w').write(ini.format(speed=speed, bios=bios, port=port, pad=pad, pad2=pad2))
        self.env = dict(os.environ, DISPLAY=':%d' % disp)
        self.x = subprocess.Popen(['Xvfb', ':%d' % disp, '-screen', '0', '1024x800x24', '-nolisten', 'tcp'],
                                  stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        time.sleep(1)
        self.log = open(self.root + '/run.log', 'wb')
        loc = lambda ref: subprocess.run(['flatpak', 'info', '-l', ref], capture_output=True, text=True).stdout.strip()
        app, rt = loc('org.duckstation.DuckStation'), loc('org.freedesktop.Platform//26.08')
        # the Flathub files run on their own runtime with bwrap: no session or system bus is needed
        gl = loc('org.freedesktop.Platform.GL.default//26.08'); GL = '/usr/lib/x86_64-linux-gnu/GL/default'
        cmd = ['bwrap', '--ro-bind', rt + '/files', '/usr', '--ro-bind', app + '/files', '/app',
               '--tmpfs', '/usr/lib/x86_64-linux-gnu/GL', '--ro-bind', gl + '/files', GL,
               '--setenv', '__EGL_VENDOR_LIBRARY_DIRS', GL + '/share/glvnd/egl_vendor.d', '--setenv', 'LIBGL_DRIVERS_PATH', GL + '/lib/dri',
               '--setenv', 'LIBGL_ALWAYS_SOFTWARE', '1', '--symlink', 'usr/lib', '/lib',
               '--symlink', 'usr/lib64', '/lib64', '--symlink', 'usr/bin', '/bin',
               '--proc', '/proc', '--dev', '/dev', '--bind', '/tmp', '/tmp', '--dir', '/run/user/0',
               '--setenv', 'XDG_RUNTIME_DIR', '/run/user/0', '--setenv', 'HOME', self.root, '--setenv', 'XDG_DATA_HOME', self.root, '--setenv', 'XDG_CONFIG_HOME', self.root, '--setenv', 'PATH', '/app/bin:/usr/bin',
               '--unsetenv', 'LD_LIBRARY_PATH', '--setenv', 'QT_QPA_PLATFORM', 'xcb', '--unsetenv', 'WAYLAND_DISPLAY']
        for f in sorted(os.listdir(rt + '/files/etc')):
            if f != 'ld.so.cache' and os.path.exists(rt + '/files/etc/' + f): cmd += ['--ro-bind', rt + '/files/etc/' + f, '/etc/' + f]
        for d in {self.root, os.path.dirname(os.path.abspath(cue)), os.path.abspath(bios)}:
            if not d.startswith('/tmp/'): cmd += ['--bind', d, d]
        # like flatpak: a loader cache that knows the Mesa extension (DuckStation refuses LD_LIBRARY_PATH)
        conf, cache = self.root + '/ld.so.conf', self.root + '/ld.so.cache'
        open(conf, 'w').write(GL + '/lib\n/app/lib\n/usr/lib/x86_64-linux-gnu\n/usr/lib64\n/usr/lib\n')
        subprocess.run(cmd + ['ldconfig', '-X', '-f', conf, '-C', cache], check=True, stderr=subprocess.DEVNULL)
        cmd += ['--ro-bind', cache, '/etc/ld.so.cache']
        cmd += ['duckstation-qt', '-earlyconsole', '-batch', '-fastboot', *extra, '--', os.path.abspath(cue)]
        self.p = subprocess.Popen(cmd, env=self.env, stdout=self.log, stderr=self.log, start_new_session=True)
        self.port = port; self.s = None; self.rb = None; self.closed = False
        atexit.register(self.close); signal.signal(signal.SIGTERM, lambda *a: exit(143))
    def xdo(self, *a): return subprocess.run(['xdotool', *map(str, a)], env=self.env, capture_output=True, text=True).stdout.split()
    def windows(self): return [(w, ' '.join(self.xdo('getwindowname', w))) for w in self.xdo('search', '--onlyvisible', '--name', '')]
    def wait(self, sec): time.sleep(sec)
    def key(self, name, hold=0.08, gap=0.12):
        k = KEYS.get(name, name); self.xdo('keydown', k); time.sleep(hold); self.xdo('keyup', k); time.sleep(gap)
    tap = key
    def shot(self, path): subprocess.run(['import', '-window', 'root', path], env=self.env, check=True)
    # --- GDB remote protocol (attaching pauses the machine; cont() lets it run again)
    def gdb(self, cmd):
        if self.s is None: self.s = socket.create_connection(('127.0.0.1', self.port), 10)
        self.s.sendall(b'$' + cmd.encode() + b'#%02x' % (sum(cmd.encode()) & 255)); return self._reply()
    def _reply(self):
        b = b''
        while True:
            c = self.s.recv(1)
            if c == b'': raise EOFError('gdb closed')
            if c == b'$': b = b''
            elif c == b'#': self.s.recv(2); self.s.sendall(b'+'); return b.decode()
            elif c != b'+': b += c
    def rambase(self):
        """(pid, host address) of the emulated 2 MB RAM, from DuckStation's own log line."""
        if self.rb is None:
            m = re.search(rb'RAM is mapped at 0x([0-9a-f]+)', open(self.root + '/run.log', 'rb').read())
            for pid in filter(str.isdigit, os.listdir('/proc') if m else []):
                try:
                    if os.path.basename(os.readlink('/proc/%s/exe' % pid)) == 'duckstation-qt' and \
                       b'HOME=' + self.root.encode() + b'\0' in open('/proc/%s/environ' % pid, 'rb').read():
                        with open('/proc/%s/mem' % pid, 'rb') as f: f.seek(int(m.group(1), 16)); f.read(4)        # not one that is just closing
                        self.rb = (int(pid), int(m.group(1), 16)); break
                except OSError: pass
        return self.rb
    def ram(self, addr=0, n=0x200000):
        """Read emulated RAM without pausing the machine."""
        pid, base = self.rambase()
        with open('/proc/%d/mem' % pid, 'rb') as f: f.seek(base + (addr & 0x1FFFFF)); return f.read(n)
    def vram(self):
        """The 1024 x 512 x 16 bit VRAM of the software renderer (static data of this DuckStation build)."""
        import numpy as np
        pid = self.rambase()[0]
        base = next(int(l.split('-')[0], 16) for l in open('/proc/%d/maps' % pid) if l.rstrip().endswith('/duckstation-qt'))
        with open('/proc/%d/mem' % pid, 'rb') as f: f.seek(base + 0xBB6000); return np.frombuffer(f.read(1 << 20), '<u2').reshape(512, 1024).copy()
    def ot(self, fn, calls=1):
        """Stops at the game's DrawOTag (address fn) and decodes the drawing primitives of the next `calls` lists."""
        out = []; self.gdb('Z0,%x,4' % fn)
        for _ in range(calls):
            self.cont(); self.s.settimeout(10); self._reply(); g = self.gdb('g')
            while len(g) < 304: g = self._reply()
            a = int.from_bytes(bytes.fromhex(g[32:40]), 'little'); out.append(prims(self.ram(), a))
        self.gdb('z0,%x,4' % fn); self.cont(); self.detach(); return out
    def poke(self, addr, data):
        pid, base = self.rambase()
        try:
            with open('/proc/%d/mem' % pid, 'r+b', 0) as f: f.seek(base + (addr & 0x1FFFFF)); f.write(data)
        except OSError:                                          # the page holds compiled code and is write-protected: ask the emulator
            self.gdb('M%x,%x:%s' % (0x80000000 | addr & 0x1FFFFF, len(data), data.hex())); self.cont()
    def mem(self, addr, n):
        out = b''
        while n > 0:
            k = min(n, 1024); out += bytes.fromhex(self.gdb('m%x,%x' % (addr, k))); addr += k; n -= k
        return out
    def cont(self):
        if self.s: self.s.sendall(b'$c#63')
    def detach(self):
        if self.s: self.s.close(); self.s = None
    def close(self):
        if self.closed: return
        self.closed = True
        self.detach()
        for p in (self.p, self.x):
            try: p.terminate(); p.wait(10)
            except Exception:
                try: os.killpg(p.pid, signal.SIGKILL) if p is self.p else p.kill()
                except OSError: pass
        for pid in filter(str.isdigit, os.listdir('/proc')):     # the sandbox may leave the emulator itself running
            try:
                if os.path.basename(os.readlink('/proc/%s/exe' % pid)) == 'duckstation-qt' and \
                   b'HOME=' + self.root.encode() + b'\0' in open('/proc/%s/environ' % pid, 'rb').read(): os.kill(int(pid), signal.SIGKILL)
            except OSError: pass
        self.log.close()
