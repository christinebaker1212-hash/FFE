"""The secrets shown in the opening of Puyo Puyo Tsu (scene file PP2_TTL of PUYO2.EXE).

The texts are pictures: P2_INFO4 (messages 0-8) and P2_INFO5 (9-11) hold every character once, in reading order, as
256 sprites of 16 x 16.  FUN_80035b40 shows one sprite every third frame; a table in the program gives, per message,
the first sprite and the number of sprites in each line (0 = end).  English keeps the number of sprites of every
message, so it takes exactly as long, but a sprite holds one to four letters and is as wide as they are.
  scenes.py extract IMAGE"""
import struct, sys
import numpy as np
import disc, fftext, lettering as L
from common import Archive, patch_src, rows, save

GRP, SEQ, FILE = 'PUYO2/PP2_GRP.VDD', 'PUYO2/PP2_SEQ.VDD', 'PP2_TTL'
TABLE = 0x80010ee0; MSG = 12
SHEET = [('P2_INFO4', 0x1a6c, range(9)), ('P2_INFO5', 0x267c, range(9, 12))]
WIDTH, LINES = 141, 7                   # the black panel holds x = 168..311 and seven lines of 24
RAMP = [1, 3, 4, 5, 6, 7, 15]           # black to white in the letters' palette
JA = ['落ちてくるぷよは/レバーで左右に/うごかせる。/下にいれると/はやく落とせる。', 'ボタンをおすと/回転する。/右ボタンで右回転。/左ボタンで左回転。', 'ぷよは上下左右に/４匹以上くっつくと/消えちゃうよ。',
      '左から３列目に/つみあげると/ゲームオーバーだ。', 'ぷよを消すと/相手におじゃまぷよ/がふる。/連鎖をいっぱい/つくると、/おじゃまぷよを/いっぱい送れるぞ。', 'おじゃまぷよは、/ふつうのぷよに/つられて/消えてしまう。',
      '固ぷよは１回では/消えないんだ。', 'でも、こうすれば/いっぺんに/消えてしまうぞ。', '得点ぷよは/ふつうに消えるけど/点が入るんだ。', '相手からの/おじゃまぷよは/こちらからの/おじゃまぷよで/打ち消すことが/できるぞ。',
      'これが出てるときに/ぷよを消すと、/たくさん/おじゃまぷよを/送れるぞ。', 'こんな場合でも/ボタンを２回おすと/上下が入れかわる。']      # read off the pictures


def table(exe, base=0x80010000):
    t = exe[TABLE - base + 0x800:][:MSG * 10]; return [(t[i * 10], [n for n in t[i * 10 + 1:i * 10 + 10] if n]) for i in range(MSG)]


def extract(D):
    T = table(D.get('PUYO2/PUYO2.EXE')); old = {}
    try: old = {r['id']: r for r in rows('scenes')}
    except FileNotFoundError: pass
    R = []
    for i, (first, n) in enumerate(T):
        ja = JA[i].split('/'); assert [len(l) for l in ja] == n, (i, n, ja); q = old.get('tsu:%d' % i, {}); ja = '\n'.join(ja)
        R.append(dict(id='tsu:%d' % i, cells=sum(n), width=WIDTH, lines=LINES, ja=ja, en=q.get('en', '') if q.get('ja', ja) == ja else ''))
    save('scenes', R); print(len(R), 'texts')


wid = lambda s: sum(fftext.SPACE if c == ' ' else fftext.WID[c] for c in s)


def cut(line, n):
    """a line in n pieces of about equal width; a space stays with the letter before it"""
    P = [line[:k] for k in range(len(line) + 1)]; at = [k for k in range(1, len(line)) if line[k] != ' ']; W = wid(line); best = {(0, 0): (0, None)}
    for i in range(1, n + 1):
        for k in (at if i < n else [len(line)]):
            c = [(best[i - 1, j][0] + (wid(P[k]) - wid(P[j]) - W / n) ** 2, j) for j in [0] + at if j < k and (i - 1, j) in best]
            if c: best[i, k] = min(c)
    o = []; k = len(line)
    for i in range(n, 0, -1): j = best[i, k][1]; o.append(line[j:k]); k = j
    return o[::-1]


def share(lines, n):
    """n sprites shared out among the lines by their width"""
    W = [wid(l) for l in lines]; c = [1] * len(W)
    while sum(c) < n: i = max(range(len(W)), key=lambda i: W[i] / c[i]); c[i] += 1
    return c


def letters(s):
    """the pixels of a piece, as palette indices"""
    a = np.full((16, wid(s)), RAMP[0], 'u1'); x = 0
    for c in s:
        if c != ' ': g = np.asarray(fftext.G[c][1]).astype(float)[:16, :fftext.WID[c]]; a[:, x:x + g.shape[1]] = np.array(RAMP, 'u1')[np.round(g / 255 * (len(RAMP) - 1)).astype(int)]
        x += fftext.SPACE if c == ' ' else fftext.WID[c]
    return a


def check(R):
    bad = []
    for r in R:
        l = r['en'].split('\n')
        if not r['en'] or len(l) > r['lines'] or max(map(wid, l)) > r['width'] or len(r['en'].replace(' ', '').replace('\n', '')) < r['cells']: bad.append((r['id'], len(l), max(map(wid, l))))
    return bad


def build(C):
    R = rows('scenes'); assert not check(R), check(R); x = C.exe('PUYO2'); T = table(bytes(x.d)); A = C.arc(SEQ); G = C.arc(GRP); s = bytearray(A.get(FILE)); info = []
    for pic, sheet, msgs in SHEET:
        a = np.full((256, 256), 1, 'u1'); at = {}; X, Y = 0, 0; todo = []
        for i in msgs:
            l = R[i]['en'].split('\n'); n = share(l, R[i]['cells']); p = [q for t, k in zip(l, n) for q in cut(t, k)]; assert len(p) == R[i]['cells'] and len(l) < 9
            t = bytes([T[i][0], *n]); x.put(TABLE + i * 10, t + bytes(10 - len(t))); todo += [(T[i][0] + k, q) for k, q in enumerate(p)]
        room = [0] * 16
        for q in sorted({q for _, q in todo}, key=lambda q: (-wid(q), q)):       # best fit, the widest first
            w = wid(q); r = min((r for r in range(16) if room[r] + w <= 256), key=lambda r: 256 - room[r] - w); at[q] = (room[r], r * 16); a[r * 16:r * 16 + 16, room[r]:room[r] + w] = letters(q); room[r] += w
        for k, q in todo:
            o = sheet + 12 + k * 12; assert struct.unpack_from('<6h', s, o)[2:] == (16, 16, 0, 0); struct.pack_into('<4H', s, o, *at[q], wid(q), 16)
        assert len(G.get(pic)) == 32768; G.set(pic, L.pack(a, 4)); info.append('%s %d%%' % (pic, sum(room) / 40.96))
    A.set(FILE, s); f = x.compile(patch_src('scenes.c'), defs={'SHEETS': '0x800b6710'})['step']
    x.poke(0x80035d1c, 0x0c000000 | f >> 2 & 0x3ffffff, 0x8e020050); x.poke(0x80035d20, 0x02002021, 0x3c030001)       # jal step; move a0, s0
    C.info['opening secrets'] = ', '.join(info)


if __name__ == '__main__': extract(disc.Disc(sys.argv[2]))
