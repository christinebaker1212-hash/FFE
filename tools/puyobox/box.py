#!/usr/bin/env python3
"""The party games (GOCHA1, GOCHA2, HORI2, HORI4, MINPUYO share this code): help lines of the option menus, the words of the
menus (picture BOXOPT) and the special attacks.  script/puyobox/box.json

help:N    47 slots of 60 bytes in the program, 'rr' new line, 'ee' end; written letter by letter into video memory (832,480) 256 x 32
attack:N  two rows each: name and description ('nn' new line), records of 0x84 bytes built at start; drawn from SP_FONT, 12 x 12
label:N   sprite N of BOXOPT; the English words are drawn into the picture at new places

box.py extract IMAGE       box.py draft HELP ATTACK LABELS"""
import struct, sys, re, os
import disc, font, sigs, fftext
from fftext import G, WID, LET, SPACE
from common import rows, save, patch_src, ROOT

EXES = 'GOCHA1 GOCHA2 HORI2 HORI4 MINPUYO'.split()
GRP = dict(GOCHA1='GOCHA1/TUU_GRP.VDD', GOCHA2='GOCHA2/GOTY_GRP.VDD', HORI2='HORI2/HORI2GRP.VDD', HORI4='HORI4/HORI4GRP.VDD', MINPUYO='MINPUYO/MIN_GRP.VDD')
# addresses in GOCHA1.EXE; the other programs are searched for the same code
HELP_TASK, ATTACK, SHOW = 0x80022a6c, 0x8003c724, 0x80040400
A1 = dict(MENU=0x800be5c0, LINE=0x800be5c4, HOLD=0x800be5e8, DRAW=0x8009f928, SHEETS=0x800bde68, end_task=0x80013574, get_packet=0x8007c010, put_packet=0x8007c000, names=0x800d7ad8)
SMALL = font.glyphs('roboto-condensed-500', 11, 12, 9, metric=True); SMALL[' '] = (3, None)
AREAS = [(0, 0, 256, 128), (0, 144, 256, 80), (256, 0, 256, 224)]       # of BOXOPT: words and the old letters of the help line
LIST = struct.pack('<4H2h', 512, 120, 120, 120, 0, 0) + struct.pack('<4H2h', 632, 120, 120, 120, 0, 0)

width = lambda s: sum(SPACE if c == ' ' else WID[c] for c in s)
small = lambda s: sum(SMALL[c][0] for c in s)


def extract(D):
    b = D.get('GOCHA1/GOCHA1.EXE'); R = []; o = 0x83ea0
    for i in range(46): s = b[o + i * 60:o + i * 60 + 60]; R.append({'id': 'help:%d' % i, 'ja': s[:s.index(b'ee')].decode('cp932').replace('rr', '\n'), 'en': ''})
    o = b.find('スラッシュ\0'.encode('cp932'))          # name, description, name, ...; two short names lie among the small data
    for n in range(54):
        w = {28: 'バリア', 42: 'カット'}.get(n); q = b.index(b'\0' + w.encode('cp932') + b'\0', 0x80000) + 1 if w else o; e = b.index(b'\0', q)
        R.append({'id': 'attack:%d%s' % (n // 2, ' text' if n & 1 else ''), 'ja': b[q:e].decode('cp932').replace('nn', '\n'), 'en': ''}); o = o if w else e + 4 & ~3
    p = os.path.join(ROOT, 'script', 'puyobox', 'box.json'); old = {r['id']: r for r in rows('box')} if os.path.exists(p) else {}
    for r in R:
        if r['id'] in old and old[r['id']]['ja'] == r['ja']: r['en'] = old[r['id']]['en']
    save('box', R + [r for r in old.values() if r['id'].startswith('label')]); print(len(R))


def check(R):
    bad = []
    for r in R:
        k = r['id'].split(':')[0]; L = r['en'].split('\n'); n, w, f = {'help': (2, 252, width), 'attack': (3 if 'text' in r['id'] else 1, 142, small), 'label': (1, 144, width)}[k]
        if not r['en'] or len(L) > n: bad.append((r['id'], 'lines'))
        bad += [(r['id'], f(l), l) for l in L if f(l) > w]
    return bad


def labels(R):
    """the English words packed into BOXOPT: {sprite: (x, y, w)}, and the picture lines"""
    P = {}; it = [(x, y + r, x + w) for x, y, w, h in AREAS for r in range(0, h, 16)]; pos = [x for x, y, e in it]; seen = {}
    for r in sorted((r for r in R if r['id'].startswith('label')), key=lambda r: -width(r['en'])):
        w = width(r['en']) + 1 & ~1
        if r['en'] in seen: P[int(r['id'][6:])] = seen[r['en']]; continue
        i = next(i for i, (x, y, e) in enumerate(it) if pos[i] + w <= e); P[int(r['id'][6:])] = seen[r['en']] = (pos[i], it[i][1], w); pos[i] += w
    return P


def boxopt(d, R, P):
    d = bytearray(d)
    for x, y, w, h in AREAS:
        for j in range(y, y + h): d[j * 384 + x // 2:j * 384 + (x + w) // 2] = bytes(w // 2)
    for r in R:
        if not r['id'].startswith('label'): continue
        x, y, _ = P[int(r['id'][6:])]
        for c in r['en']:
            if c != ' ': fftext.draw(d, 384, c, x, y)
            x += SPACE if c == ' ' else WID[c]
    return d


def spfont(d):
    """the small letters of the attack texts in SP_FONT: {letter: (u, v)}"""
    d = bytearray(d); d[:144 * 128] = bytes(144 * 128); x = y = 0; P = {}; ramp = [0, 0, 3, 7, 8, 10, 11, 12, 14, 15]
    for c in LET:
        w, im = SMALL[c]; p = im.load()
        if x + w > 254: x = 0; y += 13
        P[c] = (x, y)
        for j in range(12):
            for i in range(w): v = ramp[round(p[i, j] * 9 / 255)]; o = (y + j) * 128 + (x + i >> 1); d[o] |= v << (x + i & 1) * 4
        x += w + 1
    return d, P


def old_texts(x, R):
    """The attack names stay as the programs' measure of the frame round the name (6 pixels a byte), so each becomes
    its English name at that length; the old descriptions and help lines are no longer read and are cleared."""
    for r in R:
        if not r['id'].startswith('attack') or not r['ja']: continue
        j = r['ja'].replace('\n', 'nn').encode('cp932'); o = [i for i in range(0x800, len(x.d), 4) if x.d.startswith(j + b'\0', i)]
        if len(o) > 1: o = [i for i in o if x.d[i - 1] in (0, 0x80)]           # a name can also end a longer one
        assert len(o) == 1, (x.file, r['id'], len(o)); n = 0 if 'text' in r['id'] else -(-small(r['en']) // 6); assert n <= len(j), r
        x.d[o[0]:o[0] + len(j)] = (r['en'].encode() + bytes(b' ' * 32))[:n].ljust(len(j), b'\0')
    o = x.d.find('ゲームをはじめます。'.encode('cp932')); assert o > 0; x.d[o:o + 46 * 60] = bytes(46 * 60)


def build(C):
    R = rows('box'); bad = check(R); assert not bad, bad; T = {r['id']: r['en'] for r in R}; P = labels(R); X1 = sigs.Prog(C.D.get('GOCHA1/GOCHA1.EXE')); sp = None
    for ex in EXES:
        x = C.exe(ex); B = sigs.Prog(C.D.get(x.file)); m = {}
        for f in (HELP_TASK, ATTACK, SHOW): a = f if ex == 'GOCHA1' else sigs.find(X1, B, f); m[f] = a; m.update({k: k for k in A1.values()} if ex == 'GOCHA1' else sigs.carry(X1, B, f, a))
        for k, q in (('LINE', 4), ('HOLD', 0x28)): m.setdefault(A1[k], m[A1['MENU']] + q)
        A = C.arc(GRP[ex]); i = next(i for i, e in enumerate(A.M) if e[0].startswith('SP_FONT')); new, sp = spfont(A.get(i)); A.set(i, new)
        i = next(i for i, e in enumerate(A.M) if e[0].startswith('BOXOPT')); A.set(i, boxopt(A.get(i), R, P))
        big = max(f[1] for f in x.free) - 8; hold = x.alloc(big)          # keep the largest hole for the code
        def text(s, at={}):
            b = s.encode('ascii') + b'\0'; a = x.alloc(len(b), 1); x.put(a, b); return a
        hl = x.alloc(46 * 4); x.put(hl, struct.pack('<46I', *(text(T['help:%d' % i]) for i in range(46))))
        at = x.alloc(54 * 4); x.put(at, struct.pack('<54I', *(text(T['attack:%d%s' % (i // 2, ' text' if i & 1 else '')]) for i in range(54))))
        tb = [x.alloc(96) for _ in range(3)]
        for k, t in enumerate(tb): x.put(t, bytes([3 if k == 2 else 0] + [SMALL[c][0] if k == 2 else sp[c][k] for c in LET] + [0]))
        g, adv = fftext.ramfont(x, fftext.outlined)
        x.release(hold, big); s = x.compile(patch_src('box.c'), dict({k: m[v] for k, v in A1.items()}, LoadImage=x.symbol('LoadImage'), glyph=g, adv=adv, help=hl, attack=at, su=tb[0], sv=tb[1], sw=tb[2]))
        x.divert(m[HELP_TASK], s['help_task']); x.divert(m[ATTACK], s['attack_text'])
        old_texts(x, R)
        l = x.d.find(LIST); assert l > 0 and x.d.find(LIST, l + 1) < 0
        for r in R:
            if not r['id'].startswith('label'): continue
            n = int(r['id'][6:]); u, v, w = P[n]; o = l + n * 12; ow = struct.unpack_from('<H', x.d, o + 4)[0]; struct.pack_into('<4H2h', x.d, o, u, v, w, 16, w - ow if r.get('side') == 'r' else 0, 0)
    C.info['party game texts'] = len(R)


if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(disc.Disc(sys.argv[2]))
    if sys.argv[1] == 'draft':
        H, A, L = (open(f, encoding='utf8').read().rstrip('\n').split('\n') for f in sys.argv[2:5]); R = [r for r in rows('box') if not r['id'].startswith('label')]
        for i, l in enumerate(H): R[i]['en'] = (H[int(l[1:])] if l[0] == '=' else l).replace('/', '\n')
        for i, l in enumerate(A): R[46 + 2 * i]['en'], R[47 + 2 * i]['en'] = l.replace('/', '\n').split('>')
        for l in L: n, ja, en, *s = l.split('|'); R.append(dict({'id': 'label:' + n, 'ja': ja, 'en': en}, **({'side': 'r'} if s else {})))
        save('box', R); [print(b) for b in check(R)]
