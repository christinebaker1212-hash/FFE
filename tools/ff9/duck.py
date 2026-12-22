"""Drive the stock DuckStation (Flathub build) for the test runs: Xvfb for the display, xdotool for
the pad, DuckStation's own GDB server for memory and breakpoints, its frame-step hotkey for time.

  d = Duck(cue, bios_dir, root); d.wait(5); d.tap('start'); d.shot('x.png'); d.mem(0x80010000, 64)
"""
import atexit, os, re, signal, socket, subprocess, time

KEYS = dict(cross='x', circle='c', square='s', triangle='d', start='Return', select='space', up='Up', down='Down',
            left='Left', right='Right', l1='q', r1='w', l2='e', r2='r')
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

class Duck:
    def __init__(self, cue, bios, root, disp=77, port=2345, speed=1.0, extra=()):
        self.root = os.path.abspath(root); data = self.root + '/duckstation'; os.makedirs(data, exist_ok=True)
        pad = '\n'.join('%s = Keyboard/%s' % (n[0].upper() + n[1:], QT.get(k, k.upper())) for n, k in KEYS.items())
        open(data + '/settings.ini', 'w').write(INI.format(speed=speed, bios=bios, port=port, pad=pad))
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
                       self.root.encode() in open('/proc/%s/environ' % pid, 'rb').read():
                        self.rb = (int(pid), int(m.group(1), 16)); break
                except OSError: pass
        return self.rb
    def ram(self, addr=0, n=0x200000):
        """Read emulated RAM without pausing the machine."""
        pid, base = self.rambase()
        with open('/proc/%d/mem' % pid, 'rb') as f: f.seek(base + (addr & 0x1FFFFF)); return f.read(n)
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
        self.log.close()
