"""Run a ROM under the strict bus model (strict.c) and report every access real hardware forbids.
usage: audit.py ROM.gbc cgb|gb TOUR [START STEP]   TOUR: boot, dialogue, menus, album, names, badsave, ending, fuzz; EX also: rush, secret"""
import ctypes as C, sys, os, json, random, subprocess, tempfile
H = os.path.dirname(os.path.abspath(__file__))
NAMES = ['VRAM access while drawing', 'OAM access while drawing', 'read of RAM never written', 'access to FEA0-FEFF', 'echo RAM', 'save RAM while locked', 'LCD off outside VBlank', 'illegal opcode / stray jump',
         'write to 6000-7FFF', 'GDMA while drawing / bad source', 'unknown I/O register', 'bank out of range', 'bus used during OAM DMA', 'stack outside RAM', 'HALT that never ends']
class Ev(C.Structure): _fields_ = [(k, C.c_int) for k in ('type', 'bank', 'pc', 'addr', 'ly', 'dot', 'n')] + [('frame', C.c_uint), ('tag', C.c_int)]
KEY = dict(right=1, left=2, up=4, down=8, a=16, b=32, select=64, start=128)
class Box:
    def __init__(s, data, cgb, seed=1, sram='ff'):
        t = tempfile.mkdtemp(); so = t + '/s.so'; subprocess.check_call(['gcc', '-O2', '-w', '-shared', '-fPIC', '-o', so, H + '/strict.c']); s.L = C.CDLL(so)
        (C.c_uint8 * len(data)).in_dll(s.L, 'rom')[:] = data; C.c_uint32.in_dll(s.L, 'romsize').value = len(data); s.data = data
        r = random.Random(seed); (C.c_uint8 * 0x8000).in_dll(s.L, 'sram')[:] = bytes(r.randrange(256) for _ in range(0x8000)) if sram == 'random' else b'\xff' * 0x8000
        s.L.boot(int(cgb), seed); s.cgb = cgb
    def tag(s, v): C.c_int.in_dll(s.L, 'tag').value = v
    def run(s, n=1): return s.L.run(n)
    def keys(s, v): C.c_uint8.in_dll(s.L, 'keys').value = v
    def press(s, k, n=5, after=12): s.keys(sum(KEY[x] for x in k.split('+'))); s.run(n); s.keys(0); s.run(after)
    def __getitem__(s, a): return s.L.peek(a)
    def __setitem__(s, a, v): s.L.poke(a, v)
    def save(s): b = C.create_string_buffer(s.L.snapsize()); s.L.save(b); return b
    def load(s, b): s.L.load(b)
    def events(s):
        n = C.c_int.in_dll(s.L, 'nev').value; return [e for e in (Ev * 4096).in_dll(s.L, 'ev')[:n]]
def newgame(g):
    g.tag(-1); g.run(320); g.press('start'); g.run(420); g.press('start'); g.run(130); g.press('a'); g.run(110); g.press('a'); g.press('start'); g.run(130); g.press('a'); g.run(70); g.press('a')
    for i in range(80):
        g.run(20)
        if g[0xc19f]: break
    talk(g, 1500)
def talk(g, n=3000):
    for i in range(n):
        s = g[0xc19f] & 0x7f
        if s in (9, 12, 13): g.run(3); g.press('a', 4, 3)
        g.run(1)
        if not s and i > 25: return True
    return False
def say(g, n, bot=0):
    for a, v in ((0xc16f, 0), (0xc170, 0), (0xc164, 0), (0xc108, 0), (0xc112, n >> 8), (0xc173, n & 255), (0xc5ab, 15), (0xc19f, 0x81 if bot else 1)): g[a] = v
def outside(g):
    for a, v in ((0xd401, 0), (0xd402, 0), (0xd403, 0xa2), (0xd404, 0x50), (0xd405, 0x52), (0xc16b, 0), (0xc16c, 0), (0xc11c, 3)): g[a] = v
    g.run(300)
def tour(g, t, start=0, step=1):
    note = []
    if t == 'boot': newgame(g); g.tag(1); g.press('right', 30); outside(g); g.run(200)
    if t == 'dialogue':
        newgame(g); g.press('right', 30); outside(g); b = g.save()
        for n in range(start, 0x2B0, step):
            g.load(b); g.run(2 + n % 4); g.tag(n); say(g, n, n >> 1 & 1)
            if not talk(g): note.append('dialogue %03X did not close' % n)
    if t == 'rush':                        # EX: fastest message speed, A and B hammered while the letters come
        newgame(g); g.press('right', 30); outside(g); g[0xdb59] = 5; b = g.save()
        for n in range(start, 0x2B0, step):
            g.load(b); g.run(2 + n % 4); g.tag(0x5000 + n); say(g, n, n >> 1 & 1)
            for i in range(900):
                g.keys((0, 16, 0, 32)[i >> 1 & 3]); g.run(1)
                if not g[0xc19f] & 0x7f and i > 25: break
            else: note.append('dialogue %03X did not close' % n)
            g.keys(0)
    if t == 'secret':                      # EX: the secret pages of the file screen, a word typed at random, the speeds
        r = random.Random(start); g.run(320); g.press('start'); g.run(420); g.press('start'); g.run(130); g.press('a'); g.run(110); g.press('a'); g.press('right'); g.press('a'); g.press('start'); g.run(130); g.tag(0x6000)
        for i in range(4):
            if g[0xdba6] == 3: break
            g.press('down')
        for i in range(3):
            if g[0xd000] == 2: break
            g.press('right')
        note.append('row %d column %d' % (g[0xdba6], g[0xd000])); seen = set()
        g.run(17); g.press('a', 5, 30); note.append('opened' if (g[0xdb95], g[0xdb96]) == (2, 0x21) else 'NOT OPENED'); b = g.save(); pages = set(); P = lambda: pages.add(g[0xd200])
        def go(k): g.press(k, 3, 14); P()
        def word(w):
            y = x = 0
            for i in w:
                while y != i >> 4: g.press('down', 3, 3); y = y + 1 & 3
                while x != i & 15: g.press('right', 3, 3); x = x + 1 & 15
                g.press('a', 3, 3)
            go('start')
        W = [24, 55, 36, 33, 18, 42, 6, 4, 63, 61, 55, 34, 31, 62, 57, 46, 34, 24, 19, 63]      # a finished game of Ages
        g.tag(0x6100); go('a'); go('a'); go('a'); word(W); note.append('after the word: page %d' % g[0xd200])
        go('a'); go('a'); go('a'); word(W); note.append('again: page %d' % g[0xd200]); go('a'); go('a'); go('a'); word(W[:-1] + [0]); note.append('wrong: page %d' % g[0xd200]); go('a')
        go('down'); go('a'); note.append('hear, nothing earned: page %d' % g[0xd200]); g.load(b); sr = (C.c_uint8 * 0x8000).in_dll(g.L, 'sram')
        sr[0x105 + 0x300] = 8; sr[0x105 + 0x305] = 7
        for i in range(8): sr[0x105 + 0x365 + i] = 2
        b = g.save(); go('a'); go('down'); go('a'); note.append('hear: page %d' % g[0xd200]); go('a'); go('down'); g.run(20)
        for i in range(6): go('right')
        go('a'); g.tag(0x6200)
        for n in range(24):                # each time from the first secret page: a walk of random buttons
            g.load(b); g.run(1 + n % 3)
            for i in range(60):
                g.press(r.choice(('a', 'a', 'a', 'up', 'down', 'left', 'right', 'start') if i % 12 else ('b',)), r.randrange(1, 5), r.randrange(1, 9)); seen.add((g[0xdb95], g[0xdb96])); pages.add(g[0xd200])
                if g[0xdb95] != 2: break
        note.append('modes ' + ' '.join('%X.%X' % x for x in sorted(seen)) + ' pages ' + ' '.join(map(str, sorted(pages))))
    if t == 'menus':
        newgame(g); g.press('right', 30); outside(g); b = g.save()
        for n, ks in enumerate(('start start', 'start select select start', 'select a a b b', 'a+b+start+select a', 'a+b+start+select down a start start a', 'a+b+start+select down a start start down down down right a a', 'a+b+start+select down a start start down down down a down a')):
            g.load(b); g.tag(0x1000 + n)
            for k in ks.split(): g.press(k, 8, 170)
            g.run(200)
        g.load(b); g.tag(0x1010); g[0xdb5a] = 0; g[0xdb94] = 8; g.run(900); g.press('a'); g.run(400)
    if t == 'album':                       # list, a photo, print it (nothing answers on the link), back
        newgame(g); g.press('right', 30); outside(g); g.tag(0x1020); g[0xdc0c] = 255; g[0xdc0d] = 15; g[0xdb95] = 0x0D; g[0xdb96] = 0; g.run(200); note.append('mode %02X.%d' % (g[0xdb95], g[0xdb96]))
        for i in range(12):
            for k in ('a', 'a', 'a', 'a', 'b', 'right' if i % 6 < 5 else 'down'): g.press(k, 6, 60)
        note.append('mode %02X.%d' % (g[0xdb95], g[0xdb96])); g.press('b', 6, 300); note.append('mode %02X.%d' % (g[0xdb95], g[0xdb96]))
    if t == 'names':                       # any bytes at all as the player's name
        r = random.Random(start); newgame(g); g.press('right', 30); outside(g); b = g.save()
        for n in range(60):
            g.load(b); g.tag(0x4000 + n); nm = [r.randrange(256) for _ in range(5)]
            for k, c in enumerate(nm): g[0xdb4f + k] = c
            say(g, r.choice((0x03, 0x54, 0x298, 0x2A7, 0x270, 0x1D8)), n & 1)
            if not talk(g): note.append('stuck with name %s' % bytes(nm).hex())
        note.append('60 names')
    if t == 'badsave':                     # the cartridge's save RAM full of noise
        g.run(320); g.press('start'); g.run(420); g.press('start'); g.run(200); note.append('mode %02X.%d files %s' % (g[0xdb95], g[0xdb96], bytes(g[0xdb80 + i] for i in range(15)).hex()))
        g.press('a', 5, 200); note.append('mode %02X.%d' % (g[0xdb95], g[0xdb96]))
    if t == 'ending':
        newgame(g); g.tag(0x2000); g[0xdb95] = 1; g[0xdb96] = 0
        for i in range(2600):
            g.run(8); s = g[0xc19f] & 0x7f
            if s in (9, 12, 13): g.press('a', 4, 4)
        note.append('ends in mode %d.%d' % (g[0xdb95], g[0xdb96]))
    if t == 'fuzz':
        r = random.Random(start); newgame(g); g.press('right', 30); outside(g); g.tag(0x3000 + start); last = -1
        for i in range(1500):
            g.keys(r.choice([r.randrange(256), 0, 1 << r.randrange(8), 3, 12, 15, 255])); g.run(r.randrange(1, 12))
        g.keys(0); a = g[0xffe7]; g.run(5); note.append('main loop alive' if g[0xffe7] != a else 'MAIN LOOP STOPPED pc=%04X' % g.L.info(0))
    return note
def report(data, cgb, t, start=0, step=1, **k):
    if t == 'badsave': k = dict(seed=start + 1, sram='random')
    g = Box(data, cgb, **k); note = tour(g, t, start, step)
    ev = {(NAMES[e.type], e.bank, e.pc): (e.addr, e.ly, e.dot, e.n, e.tag) for e in g.events()}
    return ev, note, g.L.info(5), C.c_int.in_dll(g.L, 'stopped').value
if __name__ == '__main__':
    d = open(sys.argv[1], 'rb').read(); a = [int(x) for x in sys.argv[4:]]
    ev, note, sp, st = report(d, sys.argv[2] == 'cgb', sys.argv[3], *a)
    print(os.path.basename(sys.argv[1]), *sys.argv[2:], '| kinds', len(ev), '| lowest stack %04X' % sp, '| crashed' if st else '| no crash', note)
    for k, v in sorted(ev.items(), key=str): print('   %-34s %3d:%04X  at %04X line %d dot %d, %d times, in %X' % (k + v))
