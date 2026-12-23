"""The Japanese lettering drawn into tiles, redrawn in English.  Every sheet is decoded from
the game, painted and put (uncompressed) into the space the Japanese text has left; the
header entries that load it are pointed there."""
import gfx, font, bigfont
SMALL, BIG = 'small', 'big'
def cells(n, w, tall):
    """tile number -> (x, y) of its cell in a sheet w cells wide; tall: 8x16 pairs in columns"""
    if not tall: return [(t % w, t // w) for t in range(n)]
    return [(t // 2 % w, t // 2 // w * 2 + t % 2) for t in range(n)]
def topx(data, pos):
    px = {}
    for t, (cx, cy) in enumerate(pos):
        for r in range(8):
            l, h = data[t * 16 + r * 2], data[t * 16 + r * 2 + 1]
            for c in range(8): px[cx * 8 + c, cy * 8 + r] = l >> (7 - c) & 1 | (h >> (7 - c) & 1) << 1
    return px
def frompx(px, pos):
    out = bytearray()
    for cx, cy in pos:
        for r in range(8):
            l = h = 0
            for c in range(8): v = px[cx * 8 + c, cy * 8 + r]; l = l << 1 | v & 1; h = h << 1 | v >> 1
            out += bytes([l, h])
    return bytes(out)
def small(px, s, x, y, colour, bold=False):
    """y = row of the capitals' top"""
    for c in s:
        for j, r in enumerate(font.ROWS[c]):
            for i, p in enumerate(r):
                if p == '#':
                    for k in range(1 + bold): px[x + i + k, y - 1 + j] = colour
        x += font.WIDTH[c] + bold
def swidth(s, bold=False): return sum(font.WIDTH[c] + bold for c in s) - 1
def clean(px, w, h, keep=()):
    """take the black lettering off a wooden sign: every inked pixel gets the wood colour of the
    best matching surroundings elsewhere on the same sign (rows y-1..y+1, so the grain runs on).
    keep = pixels that belong to the sign (frame)"""
    hole = {k for k, c in px.items() if c == 3 and k not in keep}
    edge = {(x, y) for x, y in px if px[x, y] == 2 and k_near(hole, x, y) and (x, y) not in keep}
    hole |= edge; out = dict(px)
    near = [(i, j) for j in range(-2, 3) for i in range(-3, 4) if (i, j) != (0, 0)]
    good = {k for k in px if k not in hole and k not in keep and px[k] < 2}
    while hole:
        # the most surrounded pixel first
        k = max(sorted(hole), key=lambda k: sum((k[0] + i, k[1] + j) in out and (k[0] + i, k[1] + j) not in hole for i, j in near))
        x, y = k; ctx = [(i, j, out[x + i, y + j]) for i, j in near if (x + i, y + j) in out and (x + i, y + j) not in hole]
        best = None
        for cy in (y, y - 1, y + 1):
            for cx in range(w):
                if (cx, cy) not in good: continue
                e = 0; n = 0
                for i, j, c in ctx:
                    if (cx + i, cy + j) in good: e += c != px[cx + i, cy + j]; n += 1
                if n * 3 < len(ctx): continue
                q = ((e + 1) / (n + 1) + .02 * (cy != y), abs(cx - x))
                if best is None or q < best[0]: best = (q, px[cx, cy])
        out[k] = best[1] if best else 0; hole.discard(k)
    return out
def k_near(s, x, y): return any((x + i, y + j) in s for i in (-1, 0, 1) for j in (-1, 0, 1))
# ---- the wooden signs: (bank, address in Ages, storage, tiles) -> parts (first tile, cells wide, English)
SIGNS = [
    (0x38, 0x4540, 0x80, 32, [(0, 16, 'Choose a File')]),            # ファイルをえらぼう
    (0x38, 0x4721, 0x40, 10, [(0, 5, 'Copy')]),                      # コピー
    (0x38, 0x47A6, 0x80, 10, [(0, 5, 'Erase')]),                     # けす
    (0x38, 0x51E4, 0x40, 10, [(0, 5, 'Quit')]),                      # やめる
    (0x38, 0x670B, 0x40, 20, [(0, 5, 'Quit')]),                      # やめる
    (0x38, 0x5012, 0x80, 32, [(0, 16, 'Copy What Where?')]),         # どれをどこにコピー?
    (0x38, 0x4E58, 0x80, 32, [(0, 16, 'Erase Which?')]),             # どれを けす?
    (0x38, 0x655C, 0x80, 32, [(0, 16, 'Linking!!')]),                # 通信中!!
    (0x38, 0x679F, 0x80, 32, [(0, 16, 'Link Complete!')]),           # 通信完了!
    (0x38, 0x695C, 0x80, 32, [(0, 16, 'Link Failed')]),              # 通信失敗
    (0x38, 0x6181, 0x80, 32, [(0, 16, 'Secret Word Memories')]),     # おもいでのあいことば (Ages only)
    (0x38, 0x5D55, 0x80, 32, [(0, 16, 'Game Over')]),                # ゲームオーバー
    (0x38, 0x5F0F, 0x40, 32, [(0, 4, ('Secret', 'Word')), (8, 12, 'Wrong Secret Word')]),   # あいことば / あいことばがちがいます
    (0x38, 0x60EF, 0x80, 10, [(0, 5, 'Name')]),                      # 名前
    (0x38, 0x5274, 0x80, 104, [(0, 16, 'Which One?'), (32, 12, 'New Game'), (56, 12, 'Say Secret Word'), (80, 12, 'Use Link Cable')]),
    (0x38, 0x5833, 0xC0, 104, [(0, 16, 'Save'), (32, 12, "Don't Save, Go On"), (56, 12, 'Save and Go On'), (80, 12, 'Save and Quit')]),
    (0x38, 0x7234, 0x80, 48, [(16, 14, 'Secret Word List')]),        # あいことば いちらん
]
_cache = {}
def sign(data, w, en):
    """one sign of w x 2 tiles with new lettering"""
    k = (data, en)
    if k in _cache: return _cache[k]
    W = w * 8; pos = cells(w * 2, w, True); px = topx(data, pos)
    rows = {y for y in range(16) if all(px[x, y] == 3 for x in range(W))}
    cols = {x for x in (0, W - 1) if sum(px[x, y] == 3 for y in range(16)) > 10}
    keep = {(x, y) for x, y in px if y in rows or x in cols or y == 15 or (x in (0, W - 1) and y > 12)}
    ink = [x for (x, y), c in px.items() if c == 3 and (x, y) not in keep and 1 < y < 14]
    out = _clean(data, px, W, keep)
    if isinstance(en, tuple):
        for i, s in enumerate(en): small(out, s, (W - swidth(s)) // 2, 1 + 7 * i, 3)
    else:
        lo, hi = 10 if w == 5 and en != 'Name' or w == 12 and max(rows, default=0) < 3 and rows else 2, W - 1; mid = (min(ink) + max(ink) + 1) / 2
        gap = 2 if bigfont.width(en, 2) <= (hi - lo) * .9 and w > 5 else 1
        sp = 3 if bigfont.width(en, gap) <= hi - lo - 3 * (w == 16) else 2
        n = bigfont.width(en, gap, sp); assert n <= hi - lo, (en, n, hi - lo)
        x = max(lo, min(hi - n, round(mid - n / 2)))
        bigfont.draw(out, en, x, 4 if lo == 10 else 3 if not any(c in 'gpy,' for c in en) else 2, 3, gap, sp)
    _cache[k] = frompx(out, pos); return _cache[k]
def _clean(data, px, W, keep):
    """clean() with its result kept in the temporary directory (it is slow)"""
    import os, tempfile, hashlib, json
    h = hashlib.sha1(data + repr(sorted(keep)).encode() + CLEANVER).hexdigest()
    p = os.path.join(tempfile.gettempdir(), 'zelda_sign_%s.json' % h); pos = cells(W // 4, W // 8, True)
    if os.path.exists(p): return topx(bytes.fromhex(json.load(open(p))), pos)
    o = clean(px, W, 16, keep); json.dump(frompx(o, pos).hex(), open(p, 'w')); return o
CLEANVER = b'1'
# ---- dungeon map plates (header set, lines)
PLATES = {
 'ages': {0x10: 'Maka Path', 0x11: 'Tomb of|Souls', 0x12: 'Wing|Dungeon', 0x13: 'Moonshadow|Shrine', 0x14: 'Skull|Dungeon', 0x15: 'Crown|Dungeon',
          0x16: "Mermaid's|Cave", 0x17: "Lord|Jabu-Jabu's|Belly", 0x18: 'Ancient|Tomb', 0x19: 'Dark|Tower', 0x1A: 'Ritual|Chamber', 0x1B: "Hero's|Cave"},
 'seasons': {0x10: "Hero's|Cave", 0x11: 'Root|Dungeon', 0x12: "Snake's|Remains", 0x13: "Poison|Moth's Lair", 0x14: 'Dungeon of|the Dancing|Dragon',
          0x15: "Unicorn's|Cave", 0x16: 'Ancient|Ruins', 0x17: "Adventurer's|Tomb", 0x18: 'Sword and|Shield|Dungeon', 0x19: "Gorgon's|Castle", 0x1A: 'Ritual|Chamber'}}
PLATEPOS = [(t % 16 % 8, t // 16 + 3 * (t % 16 // 8)) for t in range(32)] + [(t - 32, 2) for t in range(32, 40)]
def blankplates(datas):
    """[with "LV.n", without] plate, unlettered: each pixel's commonest colour over all plates"""
    P = [topx(d, PLATEPOS) for d in datas]; o = {}
    for k in P[0]: v = [p[k] for p in P]; o[k] = max(sorted(set(v)), key=v.count)
    for x in range(8, 56):                           # the ornaments are only in the corners and at the sides
        for y in range(9, 36):
            if 14 <= x < 50 or 13 <= y < 31: o[x, y] = 0
    return o
def haslv(px): return sum(px[x, y] == 3 for x in range(16, 48) for y in range(1, 8)) > 20
def plate(data, en, blank):
    old = topx(data, PLATEPOS); lv = haslv(old); px = dict(blank)
    for x in range(16, 48):                          # "LV.n", or the plain top edge
        for y in range(9): px[x, y] = old[x, y] if lv or y < 3 else 0
    l = en.split('|'); bold = max(swidth(s, True) for s in l) <= 54
    top, h = (9, 28) if lv else (3, 34); pitch = 9 if len(l) > 2 else 10; y = top + (h - pitch * len(l) + 2) // 2
    for s in l:
        n = swidth(s, bold); assert n <= 56, (s, n); small(px, s, (65 - n) // 2, y, 3, bold); y += pitch
    return frompx(px, PLATEPOS)
# ---- subscreen
def oval(px, x0, s, wavy):
    """a 32 x 16 sign: the middle is rebuilt from its sides, then lettered"""
    if wavy:
        for y in range(16):
            for x in range(8, 24): px[x0 + x, y] = px[x0 + (x - 8 if x < 16 else x + 8), y]
        for y in (0, 1, 14, 15):
            for x in range(8, 24): px[x0 + x, y] = px[x0 + 7, y]
    else:
        for x in range(8, 24):
            for y in range(16): px[x0 + x, y] = px[x0 + 7, y] if y < 3 or y > 12 else 2
    f = bigfont.NARROW if bigfont.mini(s, bigfont.CAPS)[1] > 25 else bigfont.CAPS
    o, n = bigfont.mini(s, f); a = x0 + (33 - n) // 2; b = 6
    for x, y in o:
        for i in (-1, 0, 1):
            for j in (-1, 0, 1): px[a + x + i, b + y + j] = 3
    for x, y in o: px[a + x, b + y] = 1
def savebutton(data):
    pos = cells(8, 4, True); px = {k: 0 for k in topx(data, pos)}; t = {}
    bigfont.draw(t, 'Save', 2, 3, 2, 2)
    for x, y in t:
        for i in (-1, 0, 1):
            for j in (-1, 0, 1):
                if (x + i, y + j) in px: px[x + i, y + j] = 3
    for x, y in t: px[x, y] = 1 if (x, y - 1) not in t and (x - 1, y) not in t else 2
    return frompx(px, pos)
# ---- the store for new sheets
class Store:
    """raw data in the space of the old text; header entries are pointed to it"""
    def __init__(s, p, rom):
        import extract, collections
        s.p = p; iv = [(a, rom.decode(a)[1]) for g in range(len(rom.groups)) for i in range(rom.group_len(g)) for a in [rom.addr(g, i)]]
        s.at = min(a for a, b in iv); s.end = max(b for a, b in iv)
        cov = bytearray(s.end - s.at)
        for a, b in iv: cov[a - s.at:b - s.at] = b'\1' * (b - a)
        gaps = [i for i, c in enumerate(cov) if not c]; assert len(gaps) <= 2 and all(p.jp[s.at + i] == 0 for i in gaps)
        p.d[s.at:s.end] = b'\xFF' * (s.end - s.at); s.at = (s.at + 15) & ~15
        s.heads = [h for c in (False, True) for l in gfx.headers(p.jp, c) for h in l]; s.used = {}
        # the objects' own table (bank 3F, 3 bytes: bank and mode, address; always 32 tiles): the entry
        # of the era / season signs gives its place
        q, i = (b'\x6A\x53\x57', 0x70) if p.name == 'ages' else (b'\xE8\x7F\x97', 0x55); f = 0x3F * 0x4000
        k = p.jp.index(q, f); assert p.jp.find(q, k + 1) < 0; s.objects = k - 3 * i, {'ages': 0xE0, 'seasons': 0xC7}[p.name]
    def add(s, data):
        if s.at // 0x4000 != (s.at + len(data) - 1) // 0x4000: s.at = (s.at // 0x4000 + 1) * 0x4000
        o = s.at; s.at = (s.at + len(data) + 15) & ~15; assert s.at <= s.end and o // 0x4000 <= 0x3F
        s.p.d[o:o + len(data)] = data; return o // 0x4000, 0x4000 + o % 0x4000
    def get(s, bank, a, mode, n): return gfx.decompress(s.p.jp, bank, a, mode, n)[0]
    def replace(s, bank, a, data):
        """every header entry that loads bank:a now loads `data`"""
        b, t = s.add(data); k = 0
        for o, bk, m, src, dst, v, n in s.heads:
            if (bk, src) != (bank, a): continue
            assert n * 16 <= max(len(data), n * 16) and len(data) <= 0x800, (hex(a), n); k += 1
            s.p.d[o:o + 3] = bytes([b, t >> 8, t & 255]); s.p.d[o + 5] = s.p.d[o + 5] & 0x80 | (len(data) // 16 - 1)
        assert k, 'no header loads %02X:%04X' % (bank, a)
        o, n = s.objects
        for i in range(o, o + 3 * n, 3):
            if (s.p.jp[i] & 0x3F, s.p.jp[i + 1] << 8 | s.p.jp[i + 2]) != (bank, a): continue
            full = data + s.get(bank, a, s.p.jp[i] & 0xC0, 32)[len(data):]; b, t = s.add(full)
            s.p.d[i:i + 3] = bytes([b, t >> 8, t & 255]); s.objs = getattr(s, 'objs', []) + [(i - o) // 3]
    def same(s, data):
        """(bank, address) of the header entry with this content"""
        for o, bk, m, src, dst, v, n in s.heads:
            if bk and n * 16 == len(data) and 0x4000 <= src < 0x8000:
                try: q = s.get(bk, src, m, n)
                except IndexError: continue
                if q == data: return bk, src
def draw(p, st, ages):
    """everything above, for one game.  ages: untouched Ages ROM (the lists give its addresses)"""
    A = lambda b, a, m, n: gfx.decompress(ages, b, a, m, n)[0]
    def put(b, a, m, n, f):
        d = A(b, a, m, n); w = st.same(d)
        if w is None: return False
        new = f(d); assert len(new) == len(d); st.replace(*w, new); return True
    def signs(parts):
        def f(d):
            d = bytearray(d)
            for t, w, en in parts: d[t * 16:(t + 2 * w) * 16] = sign(bytes(d[t * 16:(t + 2 * w) * 16]), w, en)
            return bytes(d)
        return f
    for b, a, m, n, parts in SIGNS:
        ok = put(b, a, m, n, signs(parts)); assert ok or (p.name == 'seasons' and a == 0x6181), hex(a)
    a, en = {'ages': (0x636D, 'Secret Word to Holodrum'), 'seasons': (0x4FDC, 'Secret Word to Labrenne')}[p.name]
    st.replace(0x38, a, signs([(0, 16, en)])(st.get(0x38, a, 0x80, 32)))      # ホロドラム / ラブレンヌへのあいことば (ending)
    old = {}
    for i, en in PLATES[p.name].items(): (o, b, m, a, dst, v, n), = gfx.headers(p.jp, True)[i]; old[i] = b, a, st.get(b, a, m, n)
    blank = blankplates([d for b, a, d in old.values()])
    for i, en in PLATES[p.name].items(): st.replace(*old[i][:2], plate(old[i][2], en, blank))
    def bar(d):                                      # カナ かな OK もどる
        pos = cells(len(d) // 16, 16, False); px = topx(d, pos)
        for x in list(range(40, 72)) + list(range(88, 112)):
            for y in range(8): px[x, y] = 3
        small(px, 'Back', 88 + (24 - swidth('Back', True)) // 2, 0, 1, True); return frompx(px, pos)
    assert put(0x38, 0x4830, 0x40, 0x60, bar)
    def speed(d):                                    # メッセージひょうじのはやさ, おそい, はやい
        pos = cells(32, 16, False); px = {k: 2 for k in topx(d, pos)}
        s = 'Message Display Speed'; small(px, s, (104 - swidth(s)) // 2, 4, 3)
        for i, s in enumerate(('Slow', 'Fast')): small(px, s, 104 + (24 - swidth(s, True)) * i, i * 8, 1, True)
        return frompx(px, pos)
    assert put(0x38, 0x4D46, 0x40, 0x20, speed)
    assert put(0x29, 0x5CE6, 0x40, 8, savebutton)
    heads = {(b, a): (m, n) for o, b, m, a, dst, v, n in gfx.headers(p.jp, True)[8]}
    b, a, words = (0x2A, 0x5357, ('NOW', 'PAST')) if p.name == 'ages' else (0x28, 0x7F97, ('SPRING', 'SUMMER', 'AUTUMN', 'WINTER'))
    m, n = heads[b, a]; pos = cells(n, 16, True); px = topx(st.get(b, a, m, n), pos); assert n * 4 == 32 * len(words)
    for i, s in enumerate(words): oval(px, i * 32, s, s == 'PAST')
    st.replace(b, a, frompx(px, pos))
# ---- screens: tiles, map and attributes together
class Screen:
    """the background picture a header set builds, editable by pixel"""
    def __init__(s, st, heads):
        s.st, s.heads, s.v = st, [h for h in heads if h[4] >= 0x8000], bytearray(0x4000)
        for o, b, m, a, dst, vb, n in s.heads:
            q = st.get(b, a, m, n); k = s.at(dst, vb); s.v[k:k + len(q)] = q
        s.was = bytes(s.v); s.px = {(x, y): s.bit(x, y)[2] for x in range(160) for y in range(144)}
    def at(s, dst, vb): return dst - 0x8000 + vb * 0x2000
    def bit(s, x, y):
        c = 0x1800 + y // 8 * 32 + x // 8; t, q = s.v[c], s.v[c + 0x2000]; r, b = y % 8, 7 - x % 8
        if q & 0x40: r = 7 - r
        if q & 0x20: b = 7 - b
        k = (t * 16 if t >= 128 else 0x1000 + t * 16) + (q >> 3 & 1) * 0x2000 + r * 2
        return k, b, s.v[k] >> b & 1 | (s.v[k + 1] >> b & 1) << 1
    def write(s):
        """the picture back into its tiles; a tile shown twice must have come out the same"""
        for (x, y), c in s.px.items():
            k, b, old = s.bit(x, y)
            if old != c: s.v[k] = s.v[k] & ~(1 << b) | (c & 1) << b; s.v[k + 1] = s.v[k + 1] & ~(1 << b) | (c >> 1) << b
        for (x, y), c in s.px.items(): assert s.bit(x, y)[2] == c, ('tile used twice', x, y)
        for o, b, m, a, dst, vb, n in s.heads:
            k = s.at(dst, vb); q = bytes(s.v[k:k + n * 16])
            if q != s.was[k:k + n * 16]: s.st.replace(b, a, q)
def title(p, st):
    s = Screen(st, gfx.headers(p.jp, True)[2]); px = s.px
    for x in range(64, 110):                         # ゼルダの伝説: the English logo is above it already
        for y in range(73, 86): px[x, y] = 0
    for x in (62, 63):
        for y in range(75, 84): px[x, y] = 0
    for x in range(14, 65):                          # ふしぎの木の実
        for y in range(89, 101): px[x, y] = 1
    o, n = bigfont.mini('MYSTERIOUS', bigfont.CAPS); X = 40 - n // 2
    for x, y in o: px[X + x, 89 + y] = 3
    for x in range(73, 78):
        for y in range(88, 101): px[x, y] = 0
    for x in range(78, 146):                         # 時空の章 / 大地の章
        for y in range(88, 102):
            if y > 88 or px[x, y] == 3: px[x, y] = 0 if x < 92 else 1
    ink = set(); L = []
    for y0, t in zip((89, 96), ('CHAPTER OF', 'TIME AND SPACE') if p.name == 'ages' else ('CHAPTER OF', 'THE EARTH')):
        o, n = bigfont.mini(t, bigfont.CAPS, 3); ink |= {(115 - n // 2 + x, y0 + y) for x, y in o}
        L.append(116 - n // 2 + n)
    for x in range(78, max(L)):
        for y in range(88, 102): px[x, y] = 0
    for k in ink: px[k] = 3
    # brown sprites 木, 実 -> FRUIT (one pixel of the T is left to the background); furigana sprites off
    o, n = bigfont.mini('FRUIT', bigfont.NARROW); assert n == 17
    for x, y in o:
        if x == 16: px[32 + x, 96 + y] = 3
    s.write()
    (b, a, m, k), = [(b, a, m, k) for q, b, m, a, dst, v, k in s.heads if dst == 0x8380 and v == 0]
    d = bytearray(st.get(b, a, m, k)); T = lambda t: (t - 0x38) * 16
    for t in (0x44, 0x4C, 0x4E, 0x58, 0x48, 0x4A): d[T(t):T(t) + 32] = b'\0' * 32
    for x, y in o:
        if x < 16: d[T(0x48 + x // 8 * 2 + 1) + y * 2] |= 0x80 >> x % 8      # colour 1, rows 96-100 of the screen
    st.replace(b, a, bytes(d))
    q = p.jp.index(bytes.fromhex('68354802' '68424a02')); assert p.jp.count(bytes.fromhex('6835480268424a02')) == 1
    p.d[q + 1], p.d[q + 5] = 32 + 8, 40 + 8
