#!/usr/bin/env python3
"""The comic scenes before the matches (PUYO1.EXE and PUYO2.EXE, one script file per opponent).

Script operation E0: {E0, side, 0, 0, pointer} -> {x, y, w, h} (in 8-pixel units; w in letters of 16 pixels, h in
lines of 24) and then two-byte codes:  tN speed, wN wait, qN wait after the text, rr new line, ss space,
xx (PUYO1) / mm (PUYO2) clear, cc stop but leave the bubble open, ee end; anything else is a character, looked up in
the scene's own list of up to 80 characters (operation E1).  Each character is a sprite of the scene's picture:
sprite 0x1E + index, 80 rectangles at 0x510 of the script, always the 128 x 160 pixels at (640, 0) of the picture.

manzai.py extract      writes script/puyobox/manzai1.json and manzai2.json"""
import struct, sys, re, os, json
import disc, font
from common import rows, save, Archive, Fit, patch_src, ROOT

BASE = {'PUYO1': 0x801b5270, 'PUYO2': 0x801b5270}
SEQ = {'PUYO1': ('PUYO1/PP1_SEQ.VDD', 36), 'PUYO2': ('PUYO2/PP2_SEQ.VDD', 39)}
GRP = {'PUYO1': 'PUYO1/PP1_GRP.VDD', 'PUYO2': 'PUYO2/PP2_GRP.VDD'}
RECTS = 0x510


def ops(b, base):
    """(offset, opcode, argument, target offset) of the text operations"""
    for o in range(0x8d0, len(b) - 7, 4):
        if b[o] in (0xe0, 0xe1) and b[o + 1] < 4 and b[o + 2:o + 4] == b'\0\0':
            p = struct.unpack_from('<I', b, o + 4)[0] - base
            if 0x8d0 <= p < len(b): yield o, b[o], b[o + 1], p


def decode(b, p):
    """-> (geometry, text, end)"""
    g = tuple(b[p:p + 4]); o = p + 4; s = ''
    while 1:
        c = b[o:o + 2]; o += 2; k = c[:1]
        if c == b'ee': return g, s, o
        if k == b'c': return g, s + '{stay}', o
        if k in b'twq': s += '{%s:%d}' % (k.decode(), c[1])
        elif c == b'rr': s += '\n'
        elif c == b'ss': s += '\u3000'
        elif c in (b'xx', b'mm'): s += '{clr}'
        else: s += c.decode('cp932')


def scenes(ex, A):
    lo = SEQ[ex][1]
    for i in range(lo, lo + 17): yield i, A.M[i][0].split('.')[0], A.get(i)


def extract(D):
    for ex in BASE:
        A = Archive(SEQ[ex][0], D.get(SEQ[ex][0])); R = []
        for i, n, b in scenes(ex, A):
            for o, op, arg, p in ops(b, BASE[ex]):
                if op == 0xe0:
                    g, s, e = decode(b, p); R.append({'id': '%s:%04X' % (n, p), 'box': '%d,%d,%d,%d' % g, 'ja': s, 'en': ''})
        path = 'manzai' + ex[-1]
        old = {r['id']: r for r in rows(path)} if os.path.exists(os.path.join(ROOT, 'script', 'puyobox', path + '.json')) else {}
        for r in R:
            q = old.get(r['id'])
            if q and q['ja'] == r['ja']: r['en'] = q['en']
        save(path, R); print(ex, len(R), 'texts')


FONT = ('roboto-condensed-500', 14, 16, 12)
CHARS = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789!?,.'\"-~:()&"
SPACE = 4
TOK = re.compile(r'\{[^}]*\}|\n|[^{\n]')


def letters():
    """packed letters: {char: (index, width)}, the 80 rectangles and the 128-pixel-wide picture (values 0..15)"""
    G = font.glyphs(*FONT, metric=True); x = y = 0; R = []; P = [[0] * 128 for _ in range(96)]; W = {}
    for i, c in enumerate(CHARS):
        w, im = G[c]
        if c == 'm': w -= 1; im = im.crop((0, 0, w, 16))
        if x + w > 128: x = 0; y += 16
        d = im.tobytes()
        for r in range(16): P[y + r][x:x + w] = [round(v / 17) for v in d[r * w:r * w + w]]
        R.append((640 + x, y, w, 16, 0, 0)); W[c] = (i, w); x += w
    assert y + 16 <= 80 and len(R) <= 80; return W, R + [(640, 0, 1, 1, 0, 0)] * (80 - len(R)), P[:y + 16]


def width(s, W): return sum(SPACE if c == ' ' else W[c][1] for c in TOK.findall(s) if len(c) == 1 and c != '\n')


def encode(s):
    o = b''
    for t in TOK.findall(s):
        if t[0] != '{': o += t.encode('ascii')
        elif t == '{clr}': o += b'\3'
        elif t == '{stay}': return o + b'\2'
        else: o += bytes([{'t': 4, 'w': 5, 'q': 6}[t[1]], int(t[3:-1])])
    return o + b'\1'


def check(R, W):
    bad = []
    for r in R:
        x, y, w, h = map(int, r['box'].split(',')); f = lambda s: [t for t in TOK.findall(s) if t[0] == '{']
        if f(r['ja']) != f(r['en']): bad.append((r['id'], 'tokens', r['en']))
        for page in r['en'].split('{clr}'):
            L = page.split('\n')
            if len(L) > h: bad.append((r['id'], 'lines', page))
            for l in L:
                if width(l, W) > w * 16: bad.append((r['id'], width(l, W), w * 16, l))
    return bad


SYMS = {'PUYO1': dict(G_FLY=0x800b47a8, G_BUBBLE=0x800b47c4, G_LETTERS=0x800b47c8, G_TAIL=0x800b47cc, G_DONE=0x80095acc, G_SHEET=0x80095ac0, G_W=0x80095ac8, G_H=0x80095ad0,
                      G_X=0x80095ad4, G_Y=0x80095ad8, new_task=0x800153ec, end_task=0x800155a8, draw_bubble=0x80017b24, sound=0x800639d0, letter_task=0x800189b0),
        'PUYO2': dict(G_FLY=0x800b6b88, G_BUBBLE=0x800b6ba4, G_LETTERS=0x800b6ba8, G_TAIL=0x800b6bac, G_DONE=0x80097d64, G_SHEET=0x80097d58, G_W=0x80097d60, G_H=0x80097d68,
                      G_X=0x80097d6c, G_Y=0x80097d70, new_task=0x80014cf0, end_task=0x80014eac, draw_bubble=0x80016448, sound=0x8005fc58, letter_task=0x80017400)}
OP = {'PUYO1': (0x80089310, 0x80017f2c), 'PUYO2': (0x8008b360, 0x80016850)}


def patch(C, ex):
    x = C.exe(ex); W, R, P = letters(); T = {r['id']: r for r in rows('manzai' + ex[-1])}; bad = check(T.values(), W); assert not bad, bad
    g = x.alloc(96); a = x.alloc(96); adv = [SPACE] + [W[chr(c)][1] if chr(c) in W else 0 for c in range(33, 128)]
    x.put(g, bytes(W[chr(c)][0] if chr(c) in W else 79 for c in range(32, 128))); x.put(a, bytes(adv))
    s = x.compile(patch_src('manzai.c'), dict(SYMS[ex], glyph=g, adv=a), {'LAYER': '0x3c' if ex == 'PUYO1' else '1', **({'P1': 1} if ex == 'PUYO1' else {})})
    x.poke(OP[ex][0], s['say'], OP[ex][1])
    A = C.arc(SEQ[ex][0]); G = C.arc(GRP[ex]); grey = b'\0\0' + b''.join(struct.pack('<H', 0x8000 | v * 0x421) for v in [round(k * 31 / 15) for k in range(1, 16)])
    for i, n, b in scenes(ex, A):
        F = Fit(b, BASE[ex], max(len(b), 0x2c58)); O = list(ops(b, BASE[ex])); assert b[0x1f8:0x218] == b'\0\0' + b'\0\x80' * 15, n
        F.d[0x1f8:0x218] = grey; k = b.find(b[0x1f8:0x218], 0x398)          # palette 3 is unused filler; the scenes load a second table later
        t = b.find(b[0x198:0x1f8], 0x200); assert k % 4 == 0 and (t < 0 or k == t + 0x60), n; F.d[k:k + 0x20] = grey
        F.d[RECTS:RECTS + 960] = b''.join(struct.pack('<6h', *r) for r in R)
        for o, op, arg, p in O:
            if op == 0xe1: e = b.index(b'ee', p) + 4; F.d[p:e] = b'\x82\xa0' + b'e' * 4 + bytes(e - p - 6); F.gap(p + 8, e - p - 8)
            else: _, _, e = decode(b, p); F.gap(p, e - p)
        F.join(); seen = {}
        for o, op, arg, p in O:
            if op != 0xe0 or p in seen: continue
            r = T['%s:%04X' % (n, p)]; seen[p] = F.add(bytes(map(int, r['box'].split(','))) + encode(r['en']))
        for o, op, arg, p in O:
            if op == 0xe0: struct.pack_into('<I', F.d, o + 4, seen[p])
        A.set(i, F.d)
    for i, m in enumerate(G.M):
        if '_' not in m[0] or not m[0].startswith('MZ_') or m[0].startswith('MZ_ARLE'): continue
        d = bytearray(G.get(i))
        for y in range(80):
            q = P[y] if y < len(P) else [0] * 128; d[y * 512 + 320:y * 512 + 384] = bytes(q[k] | q[k + 1] << 4 for k in range(0, 128, 2))
        G.set(i, d)
    C.info[ex + ' manzai'] = len(T)


def build(C):
    for ex in BASE: patch(C, ex)


if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(disc.Disc(sys.argv[2]))
    if sys.argv[1] == 'draft':                  # English lines for the rows of manzai1, in order; manzai2 takes the same texts
        R = rows('manzai1'); L = [l.rstrip('\n').replace('/', '\n') for l in sys.stdin]; assert len(L) == len(R); E = {}
        for r, l in zip(R, L):
            r['en'] = l; E[r['ja']] = l; q = r['ja'].split('{clr}{w:1}'); e = l.split('{clr}{w:1}')
            for a, b in zip(q, e): E.setdefault(a, b); E.setdefault('{q:53}' + a, '{q:53}' + b)
        save('manzai1', R); Q = rows('manzai2')
        for r in Q: r['en'] = E[r['ja']]
        save('manzai2', Q); W, _, P = letters(); print(len(P), 'rows of letters'); [print(b) for b in check(R + Q, W)]
