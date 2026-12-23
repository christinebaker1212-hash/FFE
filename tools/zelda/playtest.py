"""Show every message in the running game and compare the text box, pixel by pixel, with the
message data in the built ROM.
   GBEMU=dir python3 tools/zelda/playtest.py ROM STATE GAME K/N [ID..]    -> one line per problem
STATE = a save state of that game on the field with no box open; K/N = the K-th of N shares."""
import sys, os, json, re, numpy as np      # numpy before tools/gbc is on the path (dis.py)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import *
import font, textenc
GL = {}
for ch, c in font.CODE.items():
    GL[c] = (np.array([[p == '#' for p in r.ljust(9, '.')] for r in font.ROWS[ch]]) if font.ROWS[ch][0] else np.zeros((10, 9), bool), font.WIDTH[ch])
GL[textenc.DOT] = (GL[ord('.')][0], 4)
NAME = b'Link\0'; CHILD = b'Bipin'
class Rom:
    def __init__(s, d): s.d = d; s.t = 0x40 * 0x4000
    def data(s, tid):
        d, t = s.d, s.t; g = tid >> 8; o = t + (d[t + g * 2] | d[t + g * 2 + 1] << 8) + 3 * (tid & 255)
        return d[o + 2] * 0x4000 + (d[o] | d[o + 1] << 8) - 0x4000
class Line:
    def __init__(s): s.m = np.zeros((10, 150), bool); s.care = np.ones(150, bool); s.pen = 0; s.txt = ''
    def put(s, c):
        if 0x81 <= c <= 0x8F: s.pen += c - 0x80; return
        if c not in GL: raise ValueError('code %02X' % c)
        g, w = GL[c]
        if s.pen + 9 <= 150: s.m[:, s.pen:s.pen + 9] |= g
        s.pen += w; s.txt += '.' if c == textenc.DOT else chr(c) if c >= 0x20 else '#'
    def wild(s): s.care[s.pen:] = False; s.txt += '*'
def lines(rom, tid):
    """message -> expected lines (as drawn), option count"""
    out = [Line()]; opt = [0]; stack = []; a = rom.data(tid); d = rom.d; n = 0
    while n < 5000:
        n += 1; c = d[a]; a += 1; L = out[-1]
        if c == 0:
            if stack: a = stack.pop(); continue
            break
        if c == 1: out.append(Line()); continue
        if c >= 0x20 or 0x14 <= c < 0x20: L.put(c); continue
        p = d[a]; a += 1
        if c == 2: L.pen = p
        elif c == 6: L.wild()
        elif c == 7:
            if p >= 0xFC: L.wild(); break
            a = rom.data(tid & 0xFF00 | p)
        elif c == 0x0F:
            if p >= 0xFC: L.wild(); continue
            stack.append(a); a = rom.data(tid & 0xFF00 | p)
        elif c == 0x0A:
            if p < 2:
                for x in (NAME, CHILD)[p].rstrip(b'\0'): L.put(x)
            else: L.wild()
        elif c == 0x0C and p in (8, 0x30, 0x28): L.wild()
        elif c == 0x0C and p == 0x18: out.append(None); out.append(Line())
        elif c == 0x0C and p == 0x10: opt[0] += 1; L.care[L.pen:L.pen + 8] = False; L.pen += 8
        elif c == 0x0C and p in (0x20, 0x21, 0x22, 0x23): pass
        elif c == 8 or c == 0x0B: L.wild()
    r = [l for l in out if l is not None and (l.txt.strip() or not l.care.all())]
    return r, opt[0], stack
def boxlines(im):
    """the two text lines of the box on screen -> [10 x 150 masks] or None"""
    a = np.array(im).astype(int).sum(2) == 0
    a = np.concatenate([a, np.ones((16, a.shape[1]), bool)])         # the lowest box runs off the screen
    for y in range(0, 114):
        if a[y:y + 5, 8:152].all() and a[y + 36:y + 40, 8:140].all() and a[y:y + 40, 8:14].all():
            return [~a[y + 5 + k:y + 15 + k, 16:144] for k in (0, 16)], y
    return None, None
def same(l, m):
    w = m.shape[1]; e = l.m[:, :w]; k = l.care[:w]
    return (e[:, k] == m[:, k]).all()
def run(g, st, rom, tid):
    exp, opts, _ = lines(rom, tid); g.load(st)
    for i in range(5): g.wram[0x602 + i] = NAME[i]; g.wram[0x609 + i] = CHILD[i]
    g.wram[0x60E] = 0
    g.show(tid); g.run(3); seen = []; idle = 0; last = None; t = 0; press = 0; bad = []
    def take():
        ls, y = boxlines(g.img())
        if ls is None: bad.append('no box'); return
        for m in ls: seen.append(m)
    while g.busy() and t < 6000 and press < 60:
        g.run(1); t += 1; k = (g.state(), g.vars(0xD0D0), g.vars(0xD0C1)); idle = idle + 1 if k == last else 0; last = k
        if g.waiting() or idle > 90: g.run(2); take(); g.run(2, 'a'); g.run(2); press += 1; idle = 0
    if g.busy(): bad.append('did not end (state %02X)' % g.state())
    for m in seen:                                  # nothing on the box that is not in the message
        if m.any() and not any(same(l, m) for l in exp): bad.append('drawn but not expected: line %d' % (next(i for i, x in enumerate(seen) if x is m) + 1)); break
    miss = [l.txt for l in exp if not any(same(l, m) for m in seen)]
    if opts and not miss: bad = [b for b in bad if not b.startswith('drawn')]      # the choice arrow
    if miss: bad.append('not seen: ' + ' / '.join(miss[:3]) + (' (+%d)' % (len(miss) - 3) if len(miss) > 3 else ''))
    return bad, seen, exp, press
if __name__ == '__main__':
    f, state, game, share = sys.argv[1:5]; ids = sys.argv[5:]; k, n = map(int, share.split('/'))
    rows = [r for r in textenc.json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../script/zelda/%s_text.json' % game))) if r['id'] >= '0400' and r['ja'] and r['id'][:2] not in textenc.RUNNING]
    if ids: rows = [r for r in rows if r['id'] in ids]
    else: rows = rows[k::n]
    g = Z(f); st = open(state, 'rb').read(); rom = Rom(g.rom); nb = 0
    for r in rows:
        b, seen, exp, pr = run(g, st, rom, int(r['id'], 16))
        if b: nb += 1; print(r['id'], '; '.join(b), flush=True)
        if ids:
            print(r['id'], pr, 'presses', [l.txt for l in exp])
            for m in seen[:4]: print('\n'.join(''.join('#' if x else '.' for x in l) for l in m)) if 'v' in os.environ else 0
    print('share', share, len(rows), 'messages,', nb, 'with notes', flush=True)
