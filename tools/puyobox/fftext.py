"""Texts with FFxx commands: memory card messages, Puyo Comi!, and the attract demos of both Puyo Puyo games.
A text is a list of 16-bit codes: below 0xFF00 a glyph (index into a sprite list), from 0xFF00 on a command.
  fftext.py extract IMAGE | draft < lines | list"""
import json, re, struct, sys
import disc, font
from common import Archive, Fit, rows, save, patch_src, ROOT

ARGS = {0x00: 0, 0x02: 0, 0x03: 1, 0x04: 1, 0x0a: 0, 0x11: 2, 0x13: 2, 0x16: 1, 0x17: 1, 0x1c: 1, 0x81: 2}
NAME = {0x03: 'v', 0x04: 'w', 0x11: 'd', 0x13: 'm', 0x16: 's', 0x17: 'b', 0x1c: 'c', 0x81: 'f'}
CODE = {v: k for k, v in NAME.items()}
S16 = lambda v: (v ^ 0x8000) - 0x8000
ZEN = ''.join(chr(c) for c in range(0xff21, 0xff3b)); zen = ZEN.lower()
MENU06 = ['あいうえおくこしすせそちつてと', 'なにねのはひほまみもやよらりる', 'れろわをんがげじずぞだぢでばぷ', 'オタフムモルレングドバボぁぅゃ', 'っィー、。・！１２３４右左下入', '落速色匹消上積連鎖高得点対戦相', '手側降回覚応用']
MENU06[3] = 'オタフムモルレンゲドバボぁぅゃ'
MENU201 = ['、。ー１２３４あいうえおかがき', 'くけげこごさしじすせぞただちっ', 'つてでとどなにのはばぱふぷぺま', 'みもゃやよらるれわをんオゲタバ', 'ボムレン以右下回固合左鎖手出消', '上場相送打転点得入匹目落列連']
MCRD = ['あいえかきくけさしすせたつてなに', 'のはへまよらりるれろをんがだづで', 'ぷっアカクタチトフマメモリロデド', 'ブェォッ作成選見差込失敗上書空不', '足必要中抜ＢＯＸー。？／１２スセ', None, None, 'ポケテションコミダウ８「！」終了']
PCOMI = ['　がぎぐげござじずぜぞだぢづでど', 'ばびぶべぼぱぴぷぺぽ（）＋－．／', '　ガギグゲゴザジズゼゾダヂヅデド', '０１２３４５６７８９：年月日！？', '＠' + ZEN[:15], ZEN[15:] + '『…』～＿', '　' + zen[:15], zen[15:] + 'バビブベボ',
         'パピプペポヴをぁぃぅぇぉゃゅょっ', '　あいうえおかきくけこさしすせそ', 'たちつてとなにぬねのはひふへほま', 'みむめもやゆよらりるれろわん★♥', '　。「」、・ヲァィゥェォャュョッ', 'ーアイウエオカキクケコサシスセソ', 'タチツテトナニヌネノハヒフヘホマ', 'ミムメモヤユヨラリルレロワン～']
PCOMI_R = ['自分編集似顔絵終了', '誰見友人好読込']
ICON = {(256, 96): '○', (272, 96): '□', (352, 96): '✚', (256, 112): '×', (272, 112): '△', (336, 96): '{START}', (336, 112): '{SELECT}'}


def chars(kind):
    """{(u, v): character} of one glyph picture"""
    M = {}; put = lambda L, u0, w=16: [M.__setitem__((u0 + i * w, y * 16), c) for y, l in enumerate(L) if l for i, c in enumerate(l)]
    if kind == 'menu06': put(MENU06, 0)
    if kind == 'menu201': put(MENU201, 256)
    if kind == 'mcrd': put(MCRD, 0); M[106] = '口'
    if kind == 'pcomi': put(PCOMI, 0); put(PCOMI_R, 256); M.update(ICON); M.update({303: '壁', 304: '紙', 305: '戻', 306: '削', 307: '除', 310: '動'})
    return M


# program, archive, member, load address, sheet, glyph picture, archive of the picture, member, bytes per row, text width and lines
STORES = {
    'box': ('SLPS_031.14', 'FIL_SEQ.VDD', 'MCRD1BX', 0x800a6800, 11, 'mcrd', 'FIL_GRP.VDD', 'MCRD01', 128, 224, 4),
    'official': ('KOUSIKI', 'KOUSIKI/KOU_SEQ.VDD', 'MCRD1OF', 0x801b0270, 9, 'mcrd', 'KOUSIKI/KOU_GRP.VDD', 'MCRD01', 128, 224, 4),
    'tsu': ('PUYO2', 'PUYO2/PP2_SEQ.VDD', 'MCRD1', 0x801b0270, 97, 'mcrd', 'PUYO2/PP2_GRP.VDD', 'MCRD01', 128, 224, 4),
    'comicard': ('PCOMI', 'PCOMI/PC1_SEQ.VDD', 'MCRD1', 0x801b0270, 1, 'mcrd', 'PCOMI/PC1_GRP.VDD', 'MCRD01', 128, 224, 4),
    'comi': ('PCOMI', 'PCOMI/PC1_SEQ.VDD', 'PCOMI1', 0x801a6270, 4, 'pcomi', 'PCOMI/PC1_GRP.VDD', 'PCOMI03', 384, 256, 9),
    'comi2': ('PUYO2', 'PUYO2/PP2_SEQ.VDD', 'PCOMI1', 0x801a6270, 100, 'pcomi', 'PUYO2/PP2_GRP.VDD', 'PCOMI03', 384, 256, 9),
    'demo1': ('PUYO1', 'PUYO1/PP1_SEQ.VDD', 'MENU1', 0x801a6270, 114, 'menu06', None, None, 0, 148, 6),
    'demo2': ('PUYO2', 'PUYO2/PP2_SEQ.VDD', 'MENU1', 0x801a6270, 82, 'menu06', None, None, 0, 148, 6),
    'rules1': ('PUYO1', 'PUYO1/PP1_SEQ.VDD', 'MENU2', 0x801a6270, 115, 'menu201', None, None, 0, 148, 7),
    'rules2': ('PUYO2', 'PUYO2/PP2_SEQ.VDD', 'MENU2', 0x801a6270, 83, 'menu201', None, None, 0, 148, 7)}


def find(b):
    """[(start, end)] of the texts of a member: the longest runs that parse up to FF00"""
    h = struct.unpack('<%dH' % (len(b) // 2), b[:len(b) // 2 * 2]); good = {}
    for s in range(len(h)):
        i = s; g = c = 0
        while i < len(h) and h[i] != 0xff00:
            x = h[i]
            if x >= 0xff00 and x - 0xff00 in ARGS: i += 1 + ARGS[x - 0xff00]; c += 1; continue
            if x >= 0x200: g = -1; break
            g += x > 0; i += 1
        if i < len(h) and g > 3 and c > 1: good.setdefault(i, s)
    for e, s in good.items():
        while h[s] == 0: good[e] = s = s + 1                     # padding before the text
    return [(2 * s, 2 * e + 2) for e, s in good.items()]


def sheet(b, base, n):
    """offsets of the operations that give sheet n its sprite list, and the offset of the list"""
    o = [m.start() for m in re.finditer(rb'\x28\x12\x97\x00' + re.escape(struct.pack('<I', n)), b) if m.start() % 4 == 0]
    p = {struct.unpack_from('<I', b, k + 12)[0] - base for k in o}; assert len(p) == 1, (n, o, p); return o, p.pop()


def rect(b, lst, code): return struct.unpack_from('<4H2h', b, lst + 12 + code * 12)


def decode(b, s, e, lst, M):
    h = struct.unpack_from('<%dH' % ((e - s) // 2 - 1), b, s); o = ''; i = 0
    while i < len(h):
        x = h[i]; i += 1
        if x >= 0xff00:
            x -= 0xff00; a = h[i:i + ARGS[x]]; i += ARGS[x]
            o += '\n' if x == 2 else '{clr}' if x == 10 else '{%s:%s}' % (NAME[x], ','.join(str(S16(v)) for v in a)); continue
        c = M.get(x) or (M.get(rect(b, lst, x)[:2]) if x else '　'); o += c or '{g:%d}' % x
    return o


def member(D, st, cache={}):
    if st[1] not in cache: cache[st[1]] = Archive(st[1], D.get(st[1]))
    return cache[st[1]].get(st[2])


def extract(D):
    old = {r['id']: r for r in rows('fftext')} if __import__('os').path.exists(ROOT + '/script/puyobox/fftext.json') else {}; by = {r['ja']: r['en'] for r in old.values()}; R = []
    for k, st in STORES.items():
        b = member(D, st); _, lst = sheet(b, st[3], st[4]); M = chars(st[5])
        for s, e in find(b):
            i = '%s:%04X' % (k, s); ja = decode(b, s, e, lst, M); R.append(dict(id=i, ja=ja, en=by.get(ja, '')))
    save('fftext', R); print(len(R), 'texts,', len({r['ja'] for r in R}), 'different')



FONT = ('roboto-condensed-500', 14, 16, 12)
SPACE = 4
TOK = re.compile(r'\{[^}]*\}|\n|[^{\n]')
KEEP = lambda s: [t for t in re.findall(r'\{[^}]*\}', s) if t[1] not in 'mxdv']      # must be the same in Japanese and English


def glyphs():
    G = dict(font.glyphs(*FONT, metric=True)); w, im = G['m']; G['m'] = (w - 1, im.crop((0, 0, w - 1, 16))); return G


G = glyphs(); LET = [chr(c) for c in range(33, 127)]; WID = {c: G[c][0] for c in LET}


def lines(s):
    """[(line, right edge in pixels)] page by page"""
    o = []; pg = []; x = 0; t = ''
    for k in TOK.findall(s):
        if k == '\n' or k == '{clr}':
            pg.append((t, x)); x = 0; t = ''
            if k == '{clr}': o.append(pg); pg = []
        elif k[0] == '{':
            if k[1] == 'x': assert int(k[3:-1]) >= x, (k, x, s); x = int(k[3:-1])
            elif k[1] == 'm': x += int(k[3:-1].split(',')[0])
            elif k in ('{START}', '{SELECT}'): x += 16
        else: x += SPACE if k == ' ' else WID.get(k, 16)
        t += k
    pg.append((t, x)); o.append(pg); return o


def check(R):
    bad = []
    for r in R:
        st = STORES[r['id'].split(':')[0]]; en = r['en']
        if KEEP(r['ja']) != KEEP(en): bad.append((r['id'], 'tokens', KEEP(r['ja']), KEEP(en)))
        for pj, pe in zip(lines(re.sub('[^{\n]', ' ', '')) if 0 else r['ja'].split('{clr}'), lines(en)):
            text = [t for t in pe if re.sub(r'\{[^}]*\}', '', t[0])]
            if len(text) > st[10]: bad.append((r['id'], 'lines', len(text), pe))
            for t, x in pe:
                if x > st[9]: bad.append((r['id'], x, st[9], t))
        if '{m:' in r['ja'] and st[5] == 'mcrd' and '{x:' not in en and r['ja'].count('\n') - len(re.findall(r'\{m:64,(\d+)', r['ja'])) and False: bad.append((r['id'], 'x'))
    return bad


def encode(s, code, other):
    """code: {letter: 16-bit code without the space behind it}; a space widens the letter before it"""
    o = []; x = 0
    for k in TOK.findall(s):
        if k == '\n': o.append(0xff02); x = 0
        elif k == '{clr}': o.append(0xff0a); x = 0
        elif k in code: o.append(code[k]); x += WID.get(k, SPACE)
        elif k == ' ':
            if wide(code) and o and o[-1] < 0xff00 and o[-1] >> 9 and (o[-1] >> 9) + SPACE < 0x7f: o[-1] += SPACE << 9
            elif ' ' in code: o.append(code[' '])
            else: o += [0xff13, SPACE, 0]
            x += SPACE
        elif k[0] == '{' and k[1:3] == 'x:': o += [0xff13, int(k[3:-1]) - x & 0xffff, 0]; x = int(k[3:-1])
        elif k[0] == '{' and k[2:3] == ':' and k[1] in CODE:
            a = [int(v) for v in k[3:-1].split(',')]; o += [0xff00 | CODE[k[1]]] + [v & 0xffff for v in a]; x += a[0] if k[1] == 'm' else 0
        else: o.append(other[k]); x += 16
    return struct.pack('<%dH' % (len(o) + 1), *o, 0xff00)


def wide(code): return code['A'] >> 9 > 0


def place(area):
    """letters packed into the free areas (x, y, w, h) of a picture: {letter: (u, v)}"""
    P = {}; it = [(x, y + r, x + w) for x, y, w, h in area for r in range(0, h, 16)]; x, y, e = it.pop(0)
    for c in LET:
        if x + WID[c] > e: x, y, e = it.pop(0)
        P[c] = (x, y); x += WID[c]
    return P


AREA = {'mcrd': [(0, 0, 256, 80), (0, 112, 256, 16)], 'pcomi': [(256, 48, 224, 48), (256, 32, 144, 16)]}


def draw(d, stride, c, u, v):
    """one outlined letter (values 1 = outline, 2..13 = grey)"""
    w, im = G[c]; p = im.load(); f = lambda x, y: p[x, y] if 0 <= x < w and 0 <= y < 16 else 0
    for y in range(16):
        for x in range(w):
            a = f(x, y); q = round(a * 13 / 255); q = q if q > 1 else 1 if max(f(x + i, y + j) for i in (-1, 0, 1) for j in (-1, 0, 1)) > 90 else 0
            o = (v + y) * stride + (u + x >> 1); s = (u + x & 1) * 4; d[o] = d[o] & ~(15 << s) | q << s


# the text object: lb of the advance (a0 or v1), node in s0, object in s1
ADV = {'SLPS_031.14': (0x80134728, 4), 'PUYO2': (0x800523d0, 3), 'PCOMI': (0x80029044, 3), 'KOUSIKI': (0x80041c34, 3)}
# MoveImage call of the demo text, MoveImage, LoadImage
DEMO = {'PUYO1': (0x80058ee8, 0x8006e0c4), 'PUYO2': (0x80051bac, None)}


def advance(x, ex):
    va, r = ADV[ex]; assert x.word(va) == 0x82200084 | r << 16
    t = x.alloc(36); x.put(t, struct.pack('<9I', 0x96010004, 0, 0x00010242 | r << 11, 0x302101ff, 0x14000002 | r << 21, 0xa6010004, 0x82200084 | r << 16, 0x03e00008, 0))
    x.put(va, struct.pack('<I', 0x0c000000 | t >> 2 & 0x3ffffff))


def demo(x, ex):
    import sigs
    va, mv = DEMO[ex]; p1 = sigs.Prog(bytes(x.d)); i = p1.i(va); e = p1.end(va); calls = [k for k in range(i, e) if p1.W[k] >> 26 == 3 and p1.W[k + 1] >> 26 == 9 or p1.W[k] >> 26 == 3]
    lab = lambda t: b'MoveImage\0'
    name = x.d.find(b'MoveImage\0'); li = x.d.find(b'LoadImage\0'); f = {}
    for nm, o in (('MoveImage', name), ('LoadImage', li)):
        a = o - 0x800 + x.base; hi = a + 0x8000 >> 16; lo = a & 0xffff
        c = [k for k in range(len(p1.W) - 6) if p1.W[k] >> 26 == 15 and p1.W[k] & 0xffff == hi and any(p1.W[k + j] >> 26 == 9 and p1.W[k + j] & 0xffff == lo for j in range(1, 5))]
        assert len(c) >= 1, (nm, c); k = c[0]
        while not (p1.W[k] >> 16 == 0x27bd and p1.W[k] & 0x8000): k -= 1
        f[nm] = x.base + 4 * k
    k = [k for k in calls if (p1.W[k] & 0x3ffffff) << 2 | 0x80000000 == f['MoveImage']]; assert len(k) == 1, (ex, k, f)
    ptr = x.alloc(384); adv = x.alloc(96); put = [0] * 96; w = bytearray(96)
    for c in [' '] + LET:
        n = ord(c) - 31; w[n] = SPACE if c == ' ' else WID[c]
        if c == ' ': continue
        q = [round(v / 17) for v in G[c][1].tobytes()]; b = bytearray()
        for y in range(16): r = q[y * w[n]:(y + 1) * w[n]] + [0]; b += bytes(r[i] | r[i + 1] << 4 for i in range(0, w[n], 2))
        put[n] = x.alloc(len(b), 1); x.put(put[n], bytes(b))
    x.put(ptr, struct.pack('<96I', *put)); x.put(adv, bytes(w))
    s = x.compile(patch_src('fftext.c'), dict(LoadImage=f['LoadImage'], glyph=ptr, adv=adv)); x.call(x.base + 4 * k[0], s['letter'], f['MoveImage'])


def insert(C, key, R, limit):
    st = STORES[key]; base = st[3]; A = C.arc(st[1]); b = A.get(st[2]); ops, lst = sheet(b, base, st[4]); M = chars(st[5]); F = Fit(b, base, limit); T = find(b)
    for s, e in T: F.gap(s, e - s)
    # letters take the places of Japanese characters in the sprite list; the pictures of these characters are gone or unused
    if st[5] == 'mcrd': free = [c for c in range(1, 128) if rect(b, lst, c)[:2] in M and rect(b, lst, c)[2:4] == (16, 16) and M[rect(b, lst, c)[:2]] not in '○×□' and rect(b, lst, c)[1] != 80]
    else: free = [c for c in range(1, 128) if rect(b, lst, c)[:2] in M and rect(b, lst, c)[2:4] == (16, 16)] if st[5] != 'pcomi' else []
    if st[5] == 'pcomi':                        # every character is needed by the name entry: a longer list at the end
        L = b[lst:lst + 12 + 312 * 12]; P = place(AREA['pcomi']); L += b''.join(struct.pack('<4H2h', *P[c], WID[c], 16, 0, 0) for c in LET); F.gaps.append([lst, 12 + 312 * 12])
        p = F.add(L, 4); code = {c: 312 + i | WID[c] << 9 for i, c in enumerate(LET)}
        for o in ops: struct.pack_into('<I', F.d, o + 12, p)
    else:
        code = {}; used = ''.join(re.sub(r'\{[^}]*\}', '', R['%s:%04X' % (key, s)]['en']) for s, e in T); use = [c for c in LET if st[5] == 'mcrd' or c in used]
        assert len(free) > len(use) - (st[5] == 'mcrd'), (key, len(free), len(use))
        for c, i in zip(use, free):
            if st[5] == 'mcrd': P = place(AREA['mcrd']); r = (*P[c], WID[c], 16, 0, 0); code[c] = i | WID[c] << 9
            else: n = ord(c) - 31; r = (n * 4 & 255, n >> 6, 16, 16, 0, 0); code[c] = i
            struct.pack_into('<4H2h', F.d, lst + 12 + i * 12, *r)
        if st[5] != 'mcrd': i = free[len(use)]; struct.pack_into('<4H2h', F.d, lst + 12 + i * 12, 4, 0, 16, 16, 0, 0); code[' '] = i
        q = b[lst + 24:lst + 24 + 127 * 12] if st[5] == 'mcrd' else None
        for ex in ('SLPS_031.14', 'KOUSIKI') if q else ():       # these programs hold a second copy of the list
            x = C.exe(ex); o = C.D.get(x.file).find(q); assert o > 0; x.d[o:o + len(q)] = F.d[lst + 24:lst + 24 + len(q)]
    other = {c: k for k in range(1, 312) if lst + 24 + k * 12 <= len(b) and (c := M.get(k) or M.get(rect(b, lst, k)[:2]))}
    F.join(); new = {}; at = {}
    for s, e in T:
        x = encode(R['%s:%04X' % (key, s)]['en'], code, other)
        if x not in at: at[x] = F.add(x)
        new[base + s] = at[x]
    if st[5] in ('menu06', 'menu201'):          # a grey palette behind the ones this screen loads
        t = b.find(struct.pack('<I', base + T[0][0])); L = [m.start() for m in re.finditer(rb'\x33\x10\xc0\x00.\x1f\x1f\x1f', b, re.S) if m.start() < t]; l = L[-1]; n = b[l + 4]
        p = struct.unpack_from('<I', b, l + 8)[0] - base; F.d[l + 4] = n + 1
        struct.pack_into('<I', F.d, l + 8, F.add(b[p:p + n * 32] + struct.pack('<16H', 0, *(0x8000 | round(v * 28 / 15) * 0x421 for v in range(1, 16))), 4))
        q = b.find(b'\x10\x80\x6e\x00\x00\x0c', t) if st[5] == 'menu06' else b.rfind(b'\x10\x80\x6e\x00\x00\x0c', 0, t); assert abs(q - t) < 32
        struct.pack_into('<H', F.d, q + 4, 0xc00 | n << 4)
    hit = set()
    for o in range(0, len(b) - 3, 4):
        w = struct.unpack_from('<I', b, o)[0]
        if w in new and not any(s <= o < e for s, e in T): struct.pack_into('<I', F.d, o, new[w]); hit.add(w)
    C.info['%s texts' % key] = '%d, pointers to %d, %d of %d bytes (was %d)' % (len(T), len(hit), len(F.d), limit, len(b))
    A.set(st[2], F.d)


LIMIT = {'mcrd': 0x5000, 'pcomi': 0xa000, 'menu06': 0xa000, 'menu201': 0xa000}


def build(C):
    R = {r['id']: r for r in rows('fftext')}; bad = check(R.values()); assert not bad, '\n'.join(map(str, bad))
    for ex in ADV: advance(C.exe(ex), ex)
    for ex in DEMO: demo(C.exe(ex), ex)
    pics = set()
    for k, st in STORES.items():
        insert(C, k, R, LIMIT[st[5]] if k != 'box' else 0x1800)
        if st[6]:
            if (st[6], st[7]) in pics: continue
            pics.add((st[6], st[7])); A = C.arc(st[6]); d = bytearray(A.get(st[7])); P = place(AREA[st[5]])
            for x, y, w, h in AREA[st[5]]:
                for j in range(y, y + h): d[j * st[8] + x // 2:j * st[8] + (x + w) // 2] = bytes(w // 2)
            for c in LET: draw(d, st[8], c, *P[c])
            A.set(st[7], d)


def draft(small, big):
    """English drafts: `japanese core>english` lines, and `#japanese part` / `english with all tokens` pairs for the long ones"""
    S = dict(l.rstrip('\n').split('>', 1) for l in open(small) if '>' in l); B = open(big).read().rstrip('\n').split('\n'); B = [(B[i][1:].replace('\\n', '\n'), B[i + 1].replace('/', '\n')) for i in range(0, len(B), 2)]; R = rows('fftext')
    for r in R:
        ja = r['ja']; m = [e for p, e in B if p in ja]
        if m: assert len(m) == 1, ja; r['en'] = m[0]; continue
        lead = re.match(r'(　|\{[^}]*\})*', ja)[0]; core = ja[len(lead):]; tail = ''
        q = re.search(r'\n\{m:64,(\d+)\}(はい|差込口１)\{m:(\d+),0\}(いいえ|差込口２)$', core)
        if q: core = core[:q.start()]
        else: core = core.rstrip('\n'); tail = '\n'
        en = S[core.replace('\n', '\\n')].replace('/', '\n')
        if q:                                   # the answers keep their height
            y = (core.count('\n') + 1) * 16 + int(q[1]) - (en.count('\n') + 1) * 16; tail = '\n{m:0,%d}{x:%d}%s{x:%d}%s' % (y, *((64, 'Yes', 144, 'No') if q[2] == 'はい' else (64, 'Slot 1', 144, 'Slot 2')))
        r['en'] = lead.replace('　', '') + en + tail
        r['en'] = r['en'].replace('{v:-1}', '{v:-2}')
    save('fftext', R); bad = check(R); print(len(bad), 'problems'); [print(b) for b in bad[:40]]


if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(disc.Disc(sys.argv[2]))
    if sys.argv[1] == 'draft': draft(*sys.argv[2:4])
    if sys.argv[1] == 'list':
        seen = {}
        for r in rows('fftext'):
            if r['ja'] not in seen: seen[r['ja']] = 1; print(len(seen), r['id'], repr(r['ja'])[1:-1])
