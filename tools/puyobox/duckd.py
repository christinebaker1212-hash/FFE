"""One long-running DuckStation session that takes Python snippets over a unix socket.
  start:  python3 duckd.py serve SOCK CUE BIOSDIR ROOT [speed] [display]
  use:    python3 duckd.py SOCK < snippet.py      (names: d, k('up'), snap(), sheet(path), img(), ram(a, n), word(a[, v]), time)"""
import io, os, socket, sys, time, traceback, contextlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

def serve(sock, cue, bios, root, speed='1', disp='77'):
    import duck
    from PIL import Image
    d = duck.Duck(cue, bios, root, speed=float(speed), disp=int(disp), port=2300 + int(disp)); im = []; env = {}
    def img():
        for n in range(8):
            try: d.shot(root + '/_s.png'); return Image.open(root + '/_s.png').convert('RGB')
            except OSError: time.sleep(.1)
    def snap(scale=.5, box=(32, 46, 764, 608)):
        i = img().crop(box); im.append(i.resize((int(i.width * scale), int(i.height * scale))))
    def sheet(path, cols=4):
        if not im: return
        w, h = im[0].size; o = Image.new('RGB', (w * cols, h * ((len(im) + cols - 1) // cols)))
        for n, i in enumerate(im): o.paste(i, (n % cols * w, n // cols * h))
        o.save(path); im.clear()
    def word(a, v=None, n=4):
        if v is None: return int.from_bytes(d.ram(a, n), 'little')
        d.poke(a, v.to_bytes(n, 'little'))
    def k(*names, gap=.35, hold=.06):
        for n in names: d.key(n, hold, gap)
    OT = {'GOCHA1': 0x80078770, 'GOCHA2': 0x8005F440, 'HORI2': 0x8005F108, 'HORI4': 0x8005F3BC, 'KOUSIKI': 0x80054BB0, 'MINPUYO': 0x8005FA70,
          'PCOMI': 0x80031178, 'PUYO1': 0x8006E34C, 'PUYO2': 0x8006D248, 'QUEST': 0x80093BF8, 'SLPS': 0x80145844}
    SIG = {}
    def exe():
        """Which executable is in RAM: compares the bytes at each DrawOTag with the files next to the session root (EXES dir)."""
        import glob
        if not SIG:
            for f in glob.glob(os.environ.get('PUYO_EXES', '') + '/**/*', recursive=True):
                n = os.path.basename(f).split('.')[0].split('_')[0]
                if n in OT and os.path.isfile(f) and open(f, 'rb').read(8) == b'PS-X EXE':
                    b = open(f, 'rb').read(); base = int.from_bytes(b[24:28], 'little'); SIG[n] = b[OT[n] - base + 0x800:][:512]
        r = d.ram(); return [n for n, x in SIG.items() if r[OT[n] & 0x1FFFFF:][:512] == x]
    def ot(calls=1):
        e = exe(); return d.ot(OT[e[0]], calls)
    def vpng(path):
        import numpy as np
        a = d.vram(); Image.fromarray(np.stack([(a & 31) << 3, (a >> 5 & 31) << 3, (a >> 10 & 31) << 3], -1).astype('u1')).save(path)
    while d.rambase() is None: time.sleep(.2)
    time.sleep(3)
    for w, n in d.windows():
        if 'Puyo' in n or 'uckStation' in n: d.xdo('windowfocus', w)
    env.update(im=im, word=word, d=d, img=img, exe=exe, ot=ot, vpng=vpng, ram=d.ram, k=k, snap=snap, sheet=sheet, time=time, sys=sys)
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
        except OSError: pass
        c.close()
    d.close(); os.unlink(sock)

if __name__ == '__main__':
    if sys.argv[1] == 'serve': serve(*sys.argv[2:])
    else:
        c = socket.socket(socket.AF_UNIX); c.connect(sys.argv[1]); c.sendall(sys.stdin.buffer.read()); c.shutdown(socket.SHUT_WR)
        while (b := c.recv(65536)): sys.stdout.write(b.decode())
