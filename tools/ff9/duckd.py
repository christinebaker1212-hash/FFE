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
    def k(*names, gap=.35, hold=.06):
        for n in names: d.key(n, hold, gap)
    while d.rambase() is None: time.sleep(.2)
    time.sleep(4)
    for w, n in d.windows():
        if 'Disc' in n: d.xdo('windowfocus', w)
    env = dict(d=d, img=img, until=until, newgame=newgame, k=k, snap=snap, sheet=sheet, time=time, sys=sys)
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
        c.sendall(out.getvalue().encode()); c.close()
    d.close(); os.unlink(sock)

if sys.argv[1] == 'serve': serve(*sys.argv[2:])
else:
    c = socket.socket(socket.AF_UNIX); c.connect(sys.argv[1]); c.sendall(sys.stdin.buffer.read()); c.shutdown(socket.SHUT_WR)
    while (b := c.recv(65536)): sys.stdout.write(b.decode())
