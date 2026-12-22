"""One long-running DuckStation session that takes Python snippets over a unix socket.
  start:  python3 tools/ff9/duckd.py serve SOCK CUE BIOSDIR ROOT [speed] [display]
  use:    python3 tools/ff9/duckd.py SOCK < snippet.py      (names: d, k('up'), snap(), sheet(path), time)"""
import io, os, socket, sys, time, traceback, contextlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

def serve(sock, cue, bios, root, speed='5', disp='77'):
    import duck
    from PIL import Image
    d = duck.Duck(cue, bios, root, speed=float(speed), disp=int(disp), port=2300 + int(disp)); im = []
    def snap(scale=.5):
        d.shot(root + '/_s.png'); i = Image.open(root + '/_s.png').convert('RGB').crop((32, 46, 764, 608))
        im.append(i.resize((int(732 * scale), int(562 * scale))))
    def sheet(path, cols=4):
        if not im: return
        w, h = im[0].size; o = Image.new('RGB', (w * cols, h * ((len(im) + cols - 1) // cols)))
        for n, i in enumerate(im): o.paste(i, (n % cols * w, n // cols * h))
        o.save(path); im.clear()
    def img():
        d.shot(root + '/_s.png'); return Image.open(root + '/_s.png').convert('RGB').crop((32, 46, 764, 608))
    def until(f, sec=30, step=.15):
        t = time.time()
        while time.time() - t < sec:
            if f(img()): return True
            time.sleep(step)
        return False
    def newgame():
        """From the attract loop to a running new game: wait for the title menu, put the hand on NEW GAME."""
        hand = lambda i, y: sum(sum(i.getpixel((x, yy))) > 500 for x in range(226, 262, 2) for yy in range(y, y + 24, 2)) > 40
        for _ in range(12):
            i = img()
            if hand(i, 408): k('down', hold=.1, gap=.3); continue
            if hand(i, 364): k('circle', gap=1); return True
            k('start', gap=1.2)
        return False
    def word(a, v=None):
        if v is None: return int.from_bytes(d.ram(a, 4), 'little')
        d.poke(a, v.to_bytes(4, 'little'))
    def jump(id, kind=1):
        """From a running field: 1 field, 2 battle, 3 world."""
        H = 0x8FA50; S = word((word((word(H + 0x8E4) & 0x1FFFFF) + 0xC) & 0x1FFFFF) + 0x14) & 0x1FFFFF
        d.poke(S + 0xA, id.to_bytes(2, 'little')); d.poke(S + 0x4A, bytes([kind]))
        if kind != 2: word(0x8F800, word(0x8F800) | 2); return
        for o, v in ((0x1E, 4), (0, 0x43), (4, 0x3C), (0x14, 0x1919)): d.poke(0xCC6E8 + o, v.to_bytes(2, 'little'))   # as 800B0704
        d.poke(S + 0x41, b'\0'); word(0x75370, word(0x75370) | 0x4000000)
    def battle(id):
        """Any battle scene from a field that lists at least one: rewrites that entry of the map's sector list."""
        import img as fimg
        if 'D' not in env: env['D'] = fimg.FF9Disc(cue.replace('.cue', '.bin'))
        e = next(e for e in env['D'].dirs[5][2].values() if e[0] == id)
        p = word(0x8FA50 + 0x7E4) & 0x1FFFFF; n = word(p) >> 16
        for q in range(p + 4, p + 4 + 16 * n, 16):
            if word(q) >> 24 == 0 and word(q) >> 16 == 0x11:
                word(q, 0x110000 | id); word(q + 4, e[2]); word(q + 8, e[3])
        jump(id, 2)
    def field(id):
        """Any field from a running one: rewrites the first neighbour map and its text in the map's sector list."""
        import img as fimg, struct, importlib.util as iu
        sp = iu.spec_from_file_location('ff9disc', os.path.join(os.path.dirname(os.path.abspath(__file__)), 'disc.py')); disc = iu.module_from_spec(sp); sp.loader.exec_module(disc)
        if 'D' not in env: env['D'] = fimg.FF9Disc(cue.replace('.cue', '.bin'))
        D = env['D']
        if 'TXT' not in env:                                    # field -> text file, from every map's own list
            env['TXT'] = T = {}
            for i, e in D.dirs[4][2].items():
                if not e[3]: continue
                x = D.file(4, i)
                for o in disc.lists(x):
                    n = struct.unpack_from('<H', x, o + 2)[0]
                    for q in range(o + 4, o + 4 + 16 * n, 16):
                        a, _, _, b = struct.unpack_from('<4I', x, q)
                        if a >> 16 == 5 and b >> 16 == 6: T[a & 0xFFFF] = b & 0xFFFF
        m = next(e for e in D.dirs[4][2].values() if e[0] == id); t = next((e for e in D.dirs[2][2].values() if e[0] == env['TXT'].get(id)), None)
        p = word(0x8FA50 + 0x7E4) & 0x1FFFFF; n = word(p) >> 16; done = 0
        for q in range(p + 4, p + 4 + 16 * n, 16):
            w = word(q)
            if w >> 16 == 5 and word(q + 8):
                word(q, 0x50000 | id); word(q + 4, m[2]); word(q + 8, m[3]); word(q + 12, 0x60000 | t[0] if t else 0); done |= 1
            if w >> 16 == 6 and t: word(q, 0x60000 | t[0]); word(q + 4, t[2]); word(q + 8, t[3]); done |= 2
        jump(id); return done, t and t[0]
    def call(fn, a0=0, a1=0, at=0x800477F0):
        """Calls a game routine from the event loop (the common exit of all script commands) with a GDB breakpoint."""
        import struct
        J = lambda op, t: op << 26 | (t & 0xFFFFFFF) >> 2
        d.poke(0x8D700, struct.pack('<5I', J(3, fn), 0, J(2, at), 0, 0))
        g = d.gdb('g'); d.gdb('Z0,%x,4' % at); d.cont(); d.s.settimeout(20); r = d._reply(); d.s.settimeout(None)
        g = d.gdb('g'); n = 0
        while len(g) < 38 * 8 and n < 6: g = d._reply() if n % 2 else d.gdb('g'); n += 1            # a second stop message may come first
        q = lambda i: g[8 * i:8 * i + 8]; W = lambda v: struct.pack('<I', v).hex()
        R = [q(i) for i in range(len(g) // 8)]; R[4], R[5], R[37] = W(a0), W(a1), W(0x8008D700)
        out = d.gdb('G' + ''.join(R)); d.gdb('z0,%x,4' % at); d.cont(); return r, q(37), out
    def menu(id, sub=0):
        """Script command MENU: 1 name entry, 2 shop, 4 save ..."""
        return call(0x800323A8, id, sub)
    def k(*names, gap=.35, hold=.06):
        for n in names: d.key(n, hold, gap)
    while d.rambase() is None: time.sleep(.2)
    time.sleep(4)
    for w, n in d.windows():
        if 'Disc' in n: d.xdo('windowfocus', w)
    env = dict(im=im, word=word, jump=jump, battle=battle, field=field, call=call, menu=menu, d=d, img=img, until=until, newgame=newgame, k=k, snap=snap, sheet=sheet, time=time, sys=sys)
    if os.path.exists(sock): os.unlink(sock)
    s = socket.socket(socket.AF_UNIX); s.bind(sock); s.listen(1)
    while d.p.poll() is None:
        c, _ = s.accept(); src = b''
        while (b := c.recv(65536)): src += b
        out = io.StringIO()
        with contextlib.redirect_stdout(out):
            try: exec(src.decode(), env)
            except SystemExit: c.sendall(b'closed'); break
            except Exception: traceback.print_exc(file=out)
        try: c.sendall(out.getvalue().encode())
        except OSError: pass                                     # the client gave up waiting
        c.close()
    d.close(); os.unlink(sock)

if sys.argv[1] == 'serve': serve(*sys.argv[2:])
else:
    c = socket.socket(socket.AF_UNIX); c.connect(sys.argv[1]); c.sendall(sys.stdin.buffer.read()); c.shutdown(socket.SHUT_WR)
    while (b := c.recv(65536)): sys.stdout.write(b.decode())
