"""Puyo Comi!: the texts it writes for the player ("auto"), its short labels, and the PocketStation program.

The player's own texts are one byte per character in cells of 16x16: name 10, nickname 5, message 2 lines of 18, profile 12
lines of 18. The PocketStation shows the same bytes with its own 256 letters of 8x8. The ready-made texts of scene file PCOMI1
are written into these cells, so they keep to them: lines of 18, no line inside a word. Three of the four blanks
of the character set become ' " and &, on both machines and on the ABC page of the name entry."""
import struct
import sys

import numpy as np

import disc
import fftext
from common import rows, save

ARC, MEM, BASE = 'PCOMI/PC1_SEQ.VDD', 'PCOMI1', 0x801a6270
TAB = {3: 101, 4: 32, 5: 32, 6: 32, 7: 54, 8: 64, 9: 32, 10: 32, 11: 11}     # pointer table of the header: number of texts
WHAT = {3: 'message', 4: 'skill level', 5: 'catchphrase', 6: 'they call me', 7: 'name', 8: 'nickname', 9: 'your data', 10: 'sample', 11: 'full style'}
CELLS = {3: 36, 4: 90, 5: 90, 6: 90, 7: 10, 8: 5, 9: 18, 10: 36, 11: 216}
OLD = 0x2cfc, 0x508c                          # where the Japanese texts are
NEW = {0x60: "'", 0x90: '"', 0xc0: '&'}
CODE = {**{c: ord(c) for c in 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789:@_ '}, **{v: k for k, v in NEW.items()},
        '!': 0x3e, '?': 0x3f, '/': 0x1f, '(': 0x1a, ')': 0x1b, '+': 0x1c, '-': 0x1d, '.': 0x1e, ',': 0xc4, '~': 0x5e, '★': 0xbe, '♥': 0xbf, '・': 0xc5}
# five codes whose letter exists a second time (katakana he, be, pe, ri = hiragana; the wave dash) become cells of two letters, so
# that names longer than their field are still spelled out; the keyboard gives the twin instead
PAIR = {0xed: 'uk', 0x7e: 'ai', 0x83: 'an', 0xf8: 'le', 0xfe: 'as'}
TWIN = {0xed: 0xad, 0x7e: 0x13, 0x83: 0x18, 0xf8: 0xb8, 0xfe: 0x5e}
PDA = {'PDA': 0, 'PDA_DBG': -0x24}      # the pictures of the test version are 0x24 bytes earlier


def text(b, o):
    m = fftext.chars('pcomi'); s = ''
    while b[o]:
        if b[o] == 255: s += {1: '{name}', 2: '{n}'}[b[o + 1]]; o += 2; continue
        r = struct.unpack_from('<2H', b, 0x5764 + 12 + 12 * b[o]); s += m.get(r) or m[r[0] // 16 + r[1]]; o += 1
    return s, o + 1


def extract(d):
    from common import Ctx
    b = Ctx(d).arc(ARC).get(MEM); old = {(r['id'], r['ja']): r['en'] for r in rows('comi')}; R = []
    for t, n in TAB.items():
        p = struct.unpack_from('<I', b, 4 * t)[0] - BASE
        for i in range(n):
            s, o = text(b, struct.unpack_from('<I', b, p + 4 * i)[0] - BASE)
            if t == 3: s += '|' + text(b, o)[0]
            if t == 11: s = '\n'.join(s[k:k + 18].rstrip('　') for k in range(0, 216, 18))
            R.append(dict(id='%s:%d' % (WHAT[t], i), ja=s))
    for i, s in enumerate(LABEL): R.append(dict(id='label:%d' % i, ja=s))
    for k, s in PJA.items(): R.append(dict(id='pocket:' + k, ja=s))
    for r in R: r['en'] = old.get((r['id'], r['ja']), '')
    save('comi', R)


LABEL = ['「', 'データがないよ', '０', 'あだな：', '：', '＿']
PJA = dict(title='ぷよぷよＢＯＸ「ぷよコミ！」', pick='えらんでね', own='じぶんの', saved='こ\nあります', face='相手と\n向かい\n合わせに\nしてね', psent='プロフィール\nおくったよ', pgot='プロフィール\nもらったよ', msent='メッセージ\nおくったよ',
           mgot='メッセージ\nもらったよ', profile='プロフィール', message='メッセージ', portrait='にがおえ', clock='とけい', get='うけとる', send='おくる', view='みる', wo='を', pfull='プロフィールが\nいっぱいです', mfull='メッセージが\nいっぱいです',
           noport='にがおえは\nありません', nomess='メッセージは\nありません', getting='じゅしん中', sending='そうしん中', have='すでにある\nデータだよ', cancel='キャンセル\nしました', battery='でんちがきれ\nちゃうよ!!')


def pack(s, n):
    """a name in n cells: pairs of letters share a cell only if it would not fit otherwise"""
    q = list(s)
    for c, p in PAIR.items():
        i = 0
        while len(q) > n and i < len(q) - 1:
            if q[i:i + 2] == list(p) and i: q[i:i + 2] = [c]
            i += 1
    assert len(q) <= n, (s, n); return bytes(c if isinstance(c, int) else CODE[c] for c in q)


def cells(t, s):
    """the bytes of a text; a line that ends early is filled with spaces"""
    if CELLS[t] <= 10: return pack(s, CELLS[t])
    o = b''; L = s.split('\n')
    for i, l in enumerate(L):
        q = b''; n = 0; k = 0
        while k < len(l):
            if l.startswith('{name}', k): q += b'\xff\x01'; k += 6; n += 5
            elif l.startswith('{n}', k): q += b'\xff\x02'; k += 3; n += 3
            else: q += bytes([CODE[l[k]]]); k += 1; n += 1
        assert n <= (18 if CELLS[t] >= 18 else CELLS[t]), (WHAT[t], n, l)
        if i < len(L) - 1 or t == 11: assert t == 11 or b'\xff' not in q, l; q += b' ' * (18 - n)
        o += q
    assert len(L) * 18 <= max(18, CELLS[t]), s; return o


def draft(d):
    """English drafts: files d3.txt .. d11.txt, a text per line, `/` for a line break; lines are filled up to 18"""
    R = rows('comi'); I = {r['id']: r for r in R}
    def wrap(s):
        o = []
        for w in s.split(' '):
            if o and len(o[-1]) + 1 + len(w) <= 18: o[-1] += ' ' + w
            else: o.append(w)
        return '\n'.join(o)
    for t in TAB:
        T = open('%s/d%d.txt' % (d, t)).read(); T = [x.strip('\n') if not x.startswith('\n') else x[1:].rstrip('\n') for x in ('\n' + T).split('\n=\n')] if t == 11 else T.rstrip('\n').split('\n')
        assert len(T) == TAB[t], (t, len(T))
        for i, s in enumerate(T):
            if t == 3: n, s = s.split('|')
            if s == '=VERT': c = 'TREASURE', '3 STEPS ', 'W OF BIG', 'ROCK, ', 'N MTN.'; s = ''.join(''.join(c[j][r] for j in range(3)) + ('' if r in (3, 7) else ''.join(c[j][r - (r > 3)] for j in (3, 4))) for r in range(8)); s = s[:18] + '\n' + s[18:]
            elif s == '=TALL': c = 'MY PROFILE,', 'TOPIDOWN.', 'BUT A DASH', "WON'T WORK", 'SO I USED', 'AN ENGLISH', 'I INSTEAD!', 'NOTICE IT?'; s = '\n'.join((' ' + ''.join(' ' + (x[r] if r < len(x) else ' ') for x in c)).rstrip() for r in range(11))
            elif t in (4, 5) and '/' not in s: s = wrap(s)
            elif t == 6: s = 'People call me\n' + s.replace('/', '\n')
            elif t != 11 and t != 9 and 'http' not in s and not s.startswith('--/'): s = s.replace('/', '\n')
            elif 'http' in s: s = s.replace('e/.', 'e\n.')
            elif s.startswith('--/--: "'): s = s.replace('./', '.\n')
            I['%s:%d' % (WHAT[t], i)]['en'] = (n + '|' if t == 3 else '') + s
    for l in open(d + '/dl.txt').read().rstrip('\n').split('\n'): k, s = l.split('=', 1); I[k]['en'] = s.replace('\\n', '\n')
    save('comi', R); check()


def check():
    n = {v: k for k, v in WHAT.items()}; bad = 0
    for r in rows('comi'):
        k = r['id'].split(':')[0]
        if k in n: 
            s = r['en'].split('|')[-1]; assert s, r
            try: cells(n[k], s)
            except AssertionError as e: bad += 1; print(r['id'], e)
        if k == 'message': assert pack(r['en'].split('|')[0], 5), r
        if k == 'full style': assert r['en'].count('\n') < 12, r
    assert not bad


# letters of the PocketStation pictures, 5 rows
S5 = {c: v.split() for c, v in dict(A='010 101 111 101 101', B='110 101 110 101 110', C='011 100 100 100 011', D='110 101 101 101 110', E='111 100 110 100 111', F='111 100 110 100 100', G='011 100 101 101 011', H='101 101 111 101 101', I='1 1 1 1 1',
      K='101 101 110 101 101', L='100 100 100 100 111', M='1001 1111 1111 1001 1001', N='1001 1101 1011 1001 1001', O='111 101 101 101 111', P='111 101 111 100 100', R='110 101 110 101 101', S='011 100 010 001 110', T='111 010 010 010 010',
      U='101 101 101 101 111', V='101 101 101 101 010', W='10001 10001 10101 11011 10001', X='101 101 010 101 101', Y='101 101 010 010 010').items()}
S5.update({'!': '1 1 1 0 1'.split(), '?': '110 001 010 000 010'.split(), ' ': ['00'] * 5, '>': '100 110 111 110 100'.split(), "'": '1 1 0 0 0'.split()})
S7 = {"'": '00100 00100 01000 00000 00000 00000 00000', '"': '01010 01010 01010 00000 00000 00000 00000', '&': '01000 10100 10100 01000 10101 10010 01101'}


P5 = {'u': '000 000 101 101 101 011', 'k': '100 100 101 110 110 101', 'a': '000 000 011 101 101 011', 'i': '10 00 10 10 10 10', 'n': '000 000 110 101 101 101', 'l': '1 1 1 1 1 1',
      'e': '000 000 010 111 100 011', 's': '000 000 011 100 001 110'}
P5 = {k: v.split() for k, v in P5.items()}


def width(s): return sum(len(S5[c][0]) + 1 for c in s) - 1


def put(m, s, x, y):
    for c in s:
        g = np.array([[int(v) for v in r] for r in S5[c]], bool); m[y:y + 5, x:x + g.shape[1]] |= g; x += g.shape[1] + 1


def pocket(b, d, T):
    """pictures, letters and words of the PocketStation program; bit 0 = left, 1 = dark"""
    b = bytearray(b); assert b[4:68] == T['title']['ja'].encode('cp932').ljust(4) + b'\x81\x40' * ((64 - len(T['title']['ja'].encode('cp932'))) // 2)
    t = T['title']['en']; t = ''.join({' ': '　', '"': '”'}.get(c) or chr(ord(c) + 0xfee0) for c in t).replace('”', '“', 1).encode('cp932'); assert len(t) <= 64; b[4:68] = t + b'\x81\x40' * ((64 - len(t)) // 2)
    def get(o, h): return np.unpackbits(np.frombuffer(bytes(b[o + d:o + d + 4 * h]), 'u1').reshape(-1, 1), axis=1, bitorder='little').reshape(h, 32).astype(bool)
    def set_(o, m): b[o + d:o + d + 4 * len(m)] = np.packbits(m.reshape(-1, 8), axis=1, bitorder='little').tobytes()
    def plain(o, k, y=1, h=16):               # two lines, dark on light
        m = get(o, h); L = T['pocket:' + k]['en'].split('\n'); r = 15 if h == 16 else 8; m[:r] = 0
        for i, s in enumerate(L): w = width(s); assert w <= 32, (s, w); put(m, s, (32 - w) // 2, y + 7 * i + (4 if len(L) == 1 and h == 16 else 0))
        set_(o, m)
    def sign(o, k):                           # light letters with a dark edge
        m = np.zeros((16, 32), bool); L = T['pocket:' + k]['en'].split('\n')
        for i, s in enumerate(L):
            w = width(s); assert w <= 30, (s, w); g = np.zeros((18, 34), bool); put(g, s, (32 - w) // 2 + 1 if i == 0 else 32 - w, 2 + 7 * i + 1); e = g.copy()
            for dy in (-1, 0, 1):
                for dx in (-1, 0, 1): e |= np.roll(np.roll(g, dy, 0), dx, 1)
            m |= e[1:17, 1:33]; m &= ~g[1:17, 1:33]
        set_(o, m)
    for o, k in ((0x32b8, 'psent'), (0x32f8, 'pgot'), (0x3338, 'msent'), (0x3378, 'mgot'), (0x33b8, 'profile'), (0x33f8, 'message'), (0x3438, 'portrait'), (0x3478, 'clock'), (0x34b8, 'get'), (0x34f8, 'send'), (0x3538, 'view'), (0x3578, 'wo')): sign(o, k)
    for o, k in ((0x35b8, 'pfull'), (0x35f8, 'mfull'), (0x3638, 'noport'), (0x3678, 'nomess'), (0x3838, 'have'), (0x38b8, 'cancel'), (0x3938, 'battery')): plain(o, k)
    plain(0x37b8, 'getting', 1, 8); plain(0x37d8, 'sending', 1, 8)
    m = get(0x31b8, 32); L = T['pocket:face']['en'].split('\n')
    m[:] = 0                                  # a frame of two halves, one the other turned round
    for x, y, w, h in ((1, 8, 2, 10), (4, 9, 1, 7), (1, 22, 2, 8), (2, 29, 9, 2), (4, 25, 1, 2), (5, 27, 6, 1)): m[y:y + h, x:x + w] = 1; m[33 - y - h:33 - y, 32 - x - w:32 - x] = 1
    for s, x, y in zip(L, (1, 8, 3, 12), (1, 10, 18, 26)): put(m, s, x, y)
    set_(0x31b8, m); set_(0x3238, ~m)
    f = FONT + d                              # 256 letters of 8x8
    for c, v in NEW.items(): assert not any(b[f + 8 * c:f + 8 * c + 8]), hex(c); b[f + 8 * c:f + 8 * c + 7] = bytes(int(r[::-1], 2) for r in S7[v].split())
    for c, p in PAIR.items():
        g = [a + '0' * (6 - len(a) - len(z)) + z for a, z in zip(P5[p[0]], P5[p[1]])]; assert all(len(r) == 6 for r in g); b[f + 8 * c:f + 8 * c + 8] = bytes([0, 0]) + bytes(int(r[::-1], 2) for r in g)
    p, o, s = (T['pocket:' + k]['en'] for k in ('pick', 'own', 'saved')); s = s.replace('\n', ''); assert len(p) == 5 and len(o) == 4 and len(s) == 6
    assert b[0x1244:0x1249] == bytes.fromhex('94b7bd0ea8') and b[0x1fbc:0x1fc8] == bytes.fromhex('0712bda99a91b8af9d000000')
    b[0x1244:0x1249] = bytes(CODE[c] for c in p); b[0x1fbc:0x1fc6] = bytes(CODE[c] for c in o + s)
    for a, old, new in ((0x1cf8, 0xe3a00004, 1), (0x1d00, 0xe3a03004, 5), (0x201c, 0xe3a00004, 1), (0x2024, 0xe3a03004, 5), (0x2150, 0xe3a03003, 4), (0x2154, 0xe3a00006, 3)):     # place and number of letters
        assert struct.unpack_from('<I', b, a)[0] == old, hex(a); b[a] = new
    return bytes(b)


FONT = 0x39b8


def build(C):
    check(); T = {r['id']: r for r in rows('comi')}; T.update(title=T['pocket:title'])
    A = C.arc(ARC); b = bytearray(A.get(MEM)); F = fftext.Fit(b, BASE, 0xa000); F.gap(OLD[0], OLD[1] - OLD[0]); F.join(); at = {}
    def add(q):
        if q not in at: at[q] = F.add(q)
        return at[q]
    for t, n in TAB.items():
        p = struct.unpack_from('<I', b, 4 * t)[0] - BASE
        for i in range(n):
            s = T['%s:%d' % (WHAT[t], i)]['en']; q = b''
            if t == 3: k, s = s.split('|'); q = pack(k, 5) + b'\0'
            struct.pack_into('<I', F.d, p + 4 * i, add(q + cells(t, s) + b'\0'))
    p = struct.unpack_from('<I', b, 8)[0] - BASE
    for i in (0, 1, 3): struct.pack_into('<I', F.d, p + 4 * i, add(bytes(CODE[c] for c in T['label:%d' % i]['en']) + b'\0'))
    k = struct.unpack_from('<I', b, 0)[0] - BASE + 2 * 0x70 + 4 * 16 + 11; assert F.d[k:k + 3] == b'   '; F.d[k:k + 3] = bytes(NEW)
    k = struct.unpack_from('<I', b, 0)[0] - BASE; n = 0
    for i in range(k, k + 0x150):
        if F.d[i] in TWIN: F.d[i] = TWIN[F.d[i]]; n += 1
    assert n == 7, n
    A.set(MEM, F.d); C.info['Puyo Comi texts'] = '%d of 40960 bytes' % len(F.d)
    A = C.arc('PCOMI/PC1_GRP.VDD')
    for n, d in PDA.items(): A.set(n, pocket(A.get(n), d, T))


if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(disc.Disc(sys.argv[2]))
    if sys.argv[1] == 'draft': draft(sys.argv[2])
