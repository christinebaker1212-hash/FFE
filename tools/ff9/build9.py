"""Build the English FF9 images: python3 tools/ff9/build9.py OUTDIR d1.bin [d2.bin d3.bin d4.bin]

Each source image is the untouched Japanese disc.  Text comes from script/ff9, fonts and pictures from
assets/ff9; nothing else is needed.  See docs/ff9-text-engine.md."""
import hashlib, json, multiprocessing as mp, os, re, struct, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import img, font, ftext, script, stores, enc, disc, patches, places, labels, movies, pics, tables, titles, effects
from glyphtab import MAIN
from glyphtab import MAIN
from xref import refs
ROOT = os.path.normpath(HERE + '/../..'); SCR = ROOT + '/script/ff9'; ASSETS = ROOT + '/assets/ff9'
G = json.load(open(HERE + '/glyphs.json'))
RES, RES_END = 0x80083480, 0x8008D600        # free resident RAM (see docs): engine additions, then strings
rows = lambda p: {r['id']: r for r in json.load(open(p))}
LOG = []

# ---------------------------------------------------------------- 0xDB containers
def words(x, base=0, out=None):
    """(position, origin) of all offset words of a container and its nested containers."""
    out = [] if out is None else out
    if x[base:base + 1] != b'\xDB': return out
    for k in range(x[base + 1]):
        p = base + 4 + 4 * k; out.append((p, p)); o = p + (struct.unpack_from('<I', x, p)[0] & 0xFFFFFF)
        t, c = x[o], x[o + 1]; q = o + 4 + (2 * c + 3) // 4 * 4
        for i in range(c + 1): out.append((q + 4 * i, q + 4 * i if i < c else q))
        if t == 0x1B:
            for i in range(c): words(x, q + 4 * i + (struct.unpack_from('<I', x, q + 4 * i)[0] & 0xFFFFFF), out)
    return out

def objects(x, base=0, pre=()):
    for t, k, a, b in img.db_parse(x, base):
        yield pre, t, k, a, b
        if t == 0x1B: yield from objects(x, a, pre + (k,))

def splice(x, a, b, new):
    """Replace x[a:b] (an object) and move everything behind it."""
    d = len(new) - (b - a); mv = lambda p: p + d if p >= b else p
    W = [(p, g, struct.unpack_from('<I', x, p)[0]) for p, g in words(x)]
    y = bytearray(x[:a] + new + x[b:])
    for p, g, w in W:
        assert not a <= p < b
        t = g + (w & 0xFFFFFF); struct.pack_into('<I', y, mv(p), (w & 0xFF000000) | (mv(t) - mv(g)))
    return bytes(y)

def pad4(b): return bytes(b) + bytes(-len(b) % 4)

# ---------------------------------------------------------------- text objects
def carry(b, p):
    """A Japanese string without words, unchanged but for the glyph codes."""
    out = bytearray()
    for k, v, at in ftext.tokens(b, p):
        if k == 'c': out += bytes([0xF9, v[0]]) + v[1]
        elif k == 'g': c = MAIN[v]; out += b'\xF9\x43\x09' if c == '　' else bytes(a[1] for a in enc.lex(c))
        else: out.append({'nl': 0xF7, 'px': 0xF8, 'page': 0xFE, 'end': 0xFF}[k])
    return bytes(out)

# windows that draw the digit being changed on top of the digits of another window: (file, main) -> overlays
DIGITS = {('023', 153): (154, 155), ('070', 204): (205, 206, 207), ('741', 204): (205, 206, 207), ('166', 105): (106, 107),
          ('358', 873): (874, 875), ('945', 250): (251, 252), ('945', 275): (276,)}
def digits(h, body):
    """Screen position of every number 5-7 of a window (or of the gap left for a number)."""
    X, Y = struct.unpack_from('<HB', h, h.index(b'\xF9\x03') + 2); x = y = 0; out = {}
    for k, v, at in ftext.tokens(body, 0):
        if k == 'g': x += enc.ADV[v]
        elif k == 'nl': x = 0; y += 16
        elif k == 'px': x += 1
        elif k == 'c' and v[0] == 0x40: out[v[1][0]] = X + x, Y + y; x += 7
        elif k == 'c' and v[0] == 0x43:
            if v[1][0] == 0x24: out['gap'] = X + x, Y + y
            x += v[1][0]
        elif k == 'c' and v[0] in enc.ICONW: x += enc.ICONW[v[0]]
    return out

def text8(old, R, name, area):
    """Field/world object: u32 n, n x {header, lines<<12|width, text, 0}."""
    n = struct.unpack_from('<I', old, 0)[0]; out = bytearray(); rec = []; seen = {}
    for k in range(n):
        r = R[str(k)]
        if not r['en'] and not re.search('[ぁ-んァ-ヶ一-龥…]', re.sub(r'\{[^}]*\}', '', r['ja'])):          # word tables, counters, blanks
            a, wl, b, _ = struct.unpack_from('<4H', old, 4 + 8 * k); h = old[4 + a:4 + b]
            m = next((m for (f, m), o in DIGITS.items() if f == name and k in o), None)
            if m is not None:
                q = R[str(m)]; q = enc.encode(q['ja'], q['en'], q['l']); assert q.lines == R[str(m)]['l'], (name, m, q.lines)
                q = digits(enc.header(q, R[str(m)]['w']), bytes(q.body)); v = int(re.search(r'\{40:(..)\}', r['ja'])[1], 16)
                i = h.index(b'\xF9\x03') + 2; h = h[:i] + struct.pack('<HB', *q[v if v in q else 'gap']) + h[i + 3:]
            if r['ja'] == '{04}': body = tables.convert(old, 4 + b, area)
            else: body = carry(old, 4 + b)
            key = (h, body)
            if key not in seen: seen[key] = len(out); out += h + body
            o = seen[key]; rec.append(struct.pack('<4H', 8 * n + o, wl, 8 * n + o + len(h), 0)); continue
        t = enc.encode(r['ja'], r['en'], r['l']); h = enc.header(t, r['w'])
        key = (h, t.body)
        if key not in seen: seen[key] = len(out); out += h + t.body
        o = seen[key]; rec.append(struct.pack('<4H', 8 * n + o, (t.lines & 15) << 12 | min(t.w, 4095), 8 * n + o + len(h), 0))
        check('%s:%d' % (name, k), t, r)
    assert 8 * n + len(out) < 65536, (name, len(out))
    return pad4(struct.pack('<I', n) + b''.join(rec) + out)

def text4(R, ids, limit=None, strict=False):
    """Battle/menu object: u32 n, n x {offset, lines<<12|width}."""
    n = len(ids); out = bytearray(); rec = []; seen = {}
    for i in ids:
        r = R[i]; t = one(i, r, strict); b = enc.header(t, r['w']) + t.body
        if b not in seen: seen[b] = len(out); out += b
        rec.append(struct.pack('<HH', 4 * n + seen[b], (t.lines & 15) << 12 | min(t.w, 4095)))
    return struct.pack('<I', n) + b''.join(rec) + bytes(out)

PAPER = 152, 83                                               # room for text on the key item parchment
def parchment(i, r, PAPER=PAPER, tries=((0, 16), (0, 15), (0, 14), (1, 16), (1, 15), (1, 14), (1, 13), (1, 12))):
    """The long key item text: at most 152 px wide and 83 px high.  '/' separates blocks that keep their own lines;
    the source line (=...=) goes to the right edge.  Longer texts get close-set letters and a smaller line pitch."""
    blocks = [bytes(enc.encode("一", b, 1, 1, strict=True, cap=9999).body[:-1]) for b in r['en'].strip('/').split('/')]
    def w(b, close):
        x = k = 0
        while k < len(b):
            if b[k] == 0xF9: assert b[k + 1] in range(0x10, 0x18) or b[k + 1] in range(0x20, 0x2A), (i, b.hex()); x += 44 if b[k + 1] < 0x18 else 0; k += 2
            else: x += enc.ADV[b[k]] - (close and enc.tight_ok(b[k])); k += 1
        return x
    def wrap(b, close, W):
        out = []; cur = b''
        for q in b.split(b'\x0F'):
            z = cur + b'\x0F' + q if cur else q
            if cur and w(z, close) > W: out.append(cur); cur = q
            else: cur = z
        return out + [cur]
    for close, pitch in tries:
        L = [wrap(b, close, PAPER[0]) for b in blocks]; n = sum(map(len, L))
        if (n - 1) * pitch + 11 <= PAPER[1]: break
    else: LOG.append((i, 'parchment', n, 'lines')); 
    out = bytes([0xF9, 0x4A, 5]) if n > 5 else b''; k = 0; ink = 0   # the longer ones start higher, clear of the ornament
    for b, ls in zip(blocks, L):
        W = PAPER[0]                                          # even lines: the narrowest width with this many lines
        while len(ls) > 1 and W > 60 and len(z := wrap(b, close, W - 1)) == len(ls): W -= 1; ls = z
        for l in ls:
            x = w(l, close); ink = max(ink, x)
            if x > PAPER[0]: LOG.append((i, 'parchment', x, 'px'))
            if k: out += b'\xF7' + (bytes([0xF9, 0x4A, 16 - pitch]) if pitch < 16 else b'')
            if b[0] == enc.CODE['='] and k and x < PAPER[0]: out += bytes([0xF9, 0x43, PAPER[0] - x])
            q = 0
            while q < len(l):
                if l[q] == 0xF9: out += l[q:q + 2]; q += 2
                else: out += bytes([0xFA, l[q]]) if close and enc.tight_ok(l[q]) else l[q:q + 1]; q += 1
            k += 1
    t = enc.Text(); t.hdr = []; t.vlist = []; t.body = out + b'\xFF'; t.w = t.ink = ink; t.lines = n; t.close = close, pitch; return t

HELP = 156, 43                                                # the help box of the battle screen: three lines
def battle_help(i, r):
    n = len(LOG); t = parchment(i, r, HELP, ((0, 16),))       # the Japanese blocks on their own lines if they fit
    if len(LOG) > n: del LOG[n:]; t = parchment(i, dict(r, en=r['en'].replace('/', ' ')), HELP, ((0, 16), (1, 16)))
    return t

def codes(r):
    """A row of codes, icons, digits and signs only: the bytes of the Japanese."""
    t = enc.Text(); t.hdr = []; t.vlist = []; t.w = r['w']; t.ink = t.w; t.lines = r['l']; t.body = bytearray()
    for m in re.finditer(r'\{([0-9A-F]{2})(?::([0-9A-F]*))?\}|(\n)|(.)', r['ja']):
        if m[1]: t.body += bytes([0xF9, int(m[1], 16)]) + bytes.fromhex(m[2] or '')
        elif m[3]: t.body.append(0xF7)
        else: t.body += bytes(a[1] for a in enc.lex(m[4]) if a[0] == 'g')
    t.body = bytes(t.body) + b'\xFF'; return t

def one(i, r, strict=True):
    if i in NAMES: r = dict(r, en=NAMES[i])
    if i in GRID:
        t = enc.Text(); t.hdr = []; t.vlist = []; t.body = bytes(enc.grid(GRID[i])) + b'\xFF'; t.w = r['w']; t.lines = 1; return t
    if not r['en'] and r['ja'].strip(' ') and not re.search('[ぁ-んァ-ヶ一-龥…]', r['ja']): return codes(r)
    j = max(1, r['l'], r['ja'].count('\n') + 1 if strict else 1)
    if i.startswith('keylong:') and r['en']: return parchment(i, r)
    if i.split(':')[0] in ('itembtl', 'cmdhelp', 'abilhelp') and r['en']: return battle_help(i, r)
    cap = enc.BOX.get(i, (None, 99)); t = enc.encode(r['ja'], r['en'], j, strict=strict, cap=cap[0]); check(i, t, r)
    if cap[0] and (t.ink > cap[0] or t.lines > cap[1]): LOG.append((i, 'box', t.ink, t.lines))
    lim = enc.TIGHT.get(i, enc.TIGHT.get(i.split(':')[0]))
    if lim and t.w > lim:
        t.body, t.w = enc.tight(t.body); t.ink = t.w
        if t.w > lim + 1: LOG.append((i, 'name', t.w, r['en']))
    return t

NAMES = {'names:3': '{St}einer', 'names:7': '{Sa}{la}{ma}{nd}{er}'}          # six glyphs at most
GRID = {'nameent:15': 0, 'nameent:16': 1, 'nameent:17': 2}

def check(i, t, r):
    if re.search('[ぁ-んァ-ヶ一-龥]', re.sub(r'\{[^}]*\}', '', r['ja'])) and not r['en']: LOG.append((i, 'untranslated'))
    if t.warn: LOG.append((i, t.warn[0]))
    if t.ink > 288 or (t.ink > 262 and t.lines < 12 and t.ink > r['w']): LOG.append((i, 'wide', t.ink, r['w']))
    if t.lines > 13 and t.lines > r['l'] and not t.has4F: LOG.append((i, 'tall', t.lines, r['l']))

# ---------------------------------------------------------------- font
def build_font(x, area):
    """Directory 1 file 10000: English glyphs in the main font, symbols of the script behind them."""
    ob = list(objects(x)); T = next(o for o in ob if o[1] == 13); M = next(o for o in ob if o[1] == 4 and o[2] == 0)
    x = bytearray(x); tb = font.table(x[T[3]:T[4]]); im, cl, pos, cp = font.tim(bytes(x[M[3]:M[4]])); old = im.copy()
    E = np.array(Image.open(ASSETS + '/font_en.png')); J = json.load(open(ASSETS + '/font_en.json'))['glyphs']
    new = np.zeros(im.shape, 'u1'); new[:E.shape[0]] = E; tab = []
    for i, g in enumerate(J):
        r, q = divmod(i, 16); w = g['w'] if i != 15 else 0          # width 0: nothing to draw (space)
        tab.append((q * 16, r * 13, w | g['xoff'] << 4, (g['advance'] - 1) << 4))
    for n, name in enumerate(enc.EXTRA):
        i = 178 + n; r, q = divmod(i, 16)
        if name in enc.LIGS:
            c, e = (enc.CODE[l] for l in name); cell = lambda k: E[k // 16 * 13:k // 16 * 13 + 13, k % 16 * 16:k % 16 * 16 + 16]
            g = np.zeros((13, 32), 'u1'); g[:, J[c]['xoff']:J[c]['xoff'] + J[c]['w']] = cell(c)[:, :J[c]['w']]; at = J[c]['advance'] + J[e]['xoff']
            m = cell(e)[:, :J[e]['w']]; z = g[:, at:at + J[e]['w']]; z[m > 0] = m[m > 0]; a = J[c]['advance'] + J[e]['advance']; assert not g[:, 15:].any(), name
            new[r * 13:r * 13 + 13, q * 16:q * 16 + 16] = g[:, :16]; tab.append((q * 16, r * 13, 15, (a - 1) << 4)); enc.ADV[i] = a; continue
        s = enc.EXTRA_SRC[name]
        g, a = (font.glyph(old, tb[MAIN.index(s)]), (tb[MAIN.index(s)][3] >> 4) + 1) if len(s) == 1 else area[name]
        cols = np.nonzero(g.any(0))[0]; w = min(15, cols[-1] + 1); new[r * 13:r * 13 + 13, q * 16:q * 16 + 16] = g[:, :16]
        tab.append((q * 16, r * 13, w, (a - 1) << 4)); enc.ADV[i] = a
    raw = (new[:, 0::2] | new[:, 1::2] << 4).tobytes(); p = M[4] - len(raw)
    q = M[3] + 8 + struct.unpack_from('<I', x, M[3] + 8)[0] + 12; x[q:q + len(raw)] = raw
    for i, e in enumerate(tab): struct.pack_into('<4B', x, T[3] + 12 + 4 * i, *e)
    blank = (0, 0, 0, 0)
    for i in range(len(tab), len(tb)): struct.pack_into('<4B', x, T[3] + 12 + 4 * i, *tab[enc.CODE['?']])
    for c in filter(enc.tight_ok, range(178)): u, v, w, a = tab[c]; struct.pack_into('<4B', x, T[3] + 12 + 4 * (247 + c), u, v, w, a - 16)
    return bytes(x)

ACC = 'AAAAEEEEIIIIOOOOUUUUaaaaeeeeiiiioooouuuuCNcn'          # codes 80-123: acute, grave, circumflex, diaeresis
def build_battle_font(x):
    """Directory 1 file 1: the battle screen's own font (character names).  Letters of the English font;
    accented letters and the pairs of the name entry are put together from them."""
    ob = list(objects(x)); T = next(o for o in ob if o[1] == 13); M = next(o for o in ob if o[1] == 4 and o[2] == 0)
    x = bytearray(x); n = struct.unpack_from('<I', x, T[3] + 8)[0]; H = 12
    E = np.array(Image.open(ASSETS + '/font_en_battle.png')); J = json.load(open(ASSETS + '/font_en_battle.json'))['glyphs']
    F = np.array(Image.open(ASSETS + '/font_en.png')); FJ = json.load(open(ASSETS + '/font_en.json'))['glyphs']
    cell = lambda k: E[k // 16 * H:k // 16 * H + H, k % 16 * 16:k % 16 * 16 + 16]
    low = lambda k: np.array([0, 3, 1, 1], 'u1')[F[k // 16 * 13:k // 16 * 13 + 13, k % 16 * 16:k % 16 * 16 + 16]]   # main font in battle colours
    G = {k: (cell(k), J[k]['w'] if k != 15 else 0, J[k]['xoff'], J[k]['advance']) for k in range(80)}
    MARK = [[(1, 2), (2, 1)], [(1, 0), (2, 1)], [(1, 1), (2, 0), (2, 2)], [(2, 0), (2, 2)]]
    for q, ch in enumerate(ACC):
        b, w, xo, adv = G[enc.CODE[ch]]; g = b.copy()
        if ch in 'Cc': m = [(11, 1), (10, 1)] if ch == 'C' else [(11, 1)]
        else:
            m = [(1, 0), (1, 1), (2, 2), (1, 3)] if ch in 'Nn' else MARK[q % 4]
            if ch.isupper(): g = np.vstack([np.zeros((3, 16), 'u1'), b[[1, 2, 4, 5, 7, 8, 9, 10, 11]]])
            if ch == 'i': g[:4] = 0; g = np.hstack([np.zeros((H, 1), 'u1'), g[:, :15]]); w, adv = 4, 5
        c = max(0, (w - 3) // 2)
        for r, k in m: g[r, min(15, c + k)] = 3
        G[80 + q] = (g, max(w, c + 3), xo, adv)
    for k, (a, b) in {124: ('O', 'E'), 125: ('s', 's')}.items():
        g = np.zeros((H, 32), 'u1'); l, w1, _, a1 = G[enc.CODE[a]]; r, w2, _, a2 = G[enc.CODE[b]]
        o = a1 - 4 if k == 124 else a1 - 1; g[:, :w1] = l[:, :w1]; z = g[:, o:o + w2]; z[r[:, :w2] > 0] = r[:, :w2][r[:, :w2] > 0]; G[k] = (g[:, :16], 15, 0, min(16, o + a2))
    for k in (126, 172): G[k] = (low(k)[1:], FJ[k]['w'], FJ[k]['xoff'], FJ[k]['advance'])
    for k in (127, 45): G[k] = G[enc.CODE['”']] if enc.CODE['”'] < 80 else G[45]
    G[175] = (np.vstack([G[enc.CODE[':']][0][:8], G[enc.CODE[',']][0][8:]]), max(G[enc.CODE[k]][1] for k in ':,'), G[enc.CODE[',']][2], G[enc.CODE[',']][3])
    for l in enc.LIGS:                                       # St fits in battle letters; the others need the narrow ones
        c, e = (enc.CODE[z] for z in l); st = l == 'St'; g = np.zeros((H, 32), 'u1')
        A, B = (G[c], G[e]) if st else [(low(k)[1:], FJ[k]['w'], FJ[k]['xoff'], FJ[k]['advance']) for k in (c, e)]
        g[:, A[2]:A[2] + A[1]] = A[0][:, :A[1]]; at = A[3] + B[2]; z = g[:, at:at + B[1]]; z[B[0][:, :B[1]] > 0] = B[0][:, :B[1]][B[0][:, :B[1]] > 0]
        assert not g[:, 15:].any(), l; G[enc.SYM[l]] = (g[:, :16], 15, 0, min(16, A[3] + B[3]))
    new = np.zeros((120, 256), 'u1'); tab = {}
    for n_, (k, (g, w, xo, adv)) in enumerate(sorted(G.items())):
        r, q = divmod(n_, 16); new[r * H:r * H + H, q * 16:q * 16 + 16] = g; tab[k] = (q * 16, r * H, w | xo << 4, (adv - 1) << 4)
    raw = (new[:, 0::2] | new[:, 1::2] << 4).tobytes(); q = M[3] + 8 + struct.unpack_from('<I', x, M[3] + 8)[0] + 12; x[q:q + len(raw)] = raw
    for c in filter(enc.tight_ok, range(178)): tab[247 + c] = tab.get(c, tab[enc.CODE["?"]])
    for k in range(n): struct.pack_into('<4B', x, T[3] + 12 + 4 * k, *tab.get(k, tab[enc.CODE['?']]))
    return bytes(x), new

def name_font(x):
    """The program draws the names of the battle status list itself, from a sheet of 256 cells of 16x16 dots
    (2 bits; 1 body, 2 soft, 3 outline; 12 rows are used) in file 10001 of directory 1, and a table offset<<4 | width-1
    at 80010BC0.  Here: the letters of the main font with an outline.  Returns the sheet and the table."""
    ob = list(objects(x)); T = next(o for o in ob if o[1] == 13); M = next(o for o in ob if o[1] == 4 and o[2] == 0)
    im = font.tim(bytes(x[M[3]:M[4]]))[0]; out = np.zeros((256, 16, 16), 'u1'); tab = bytearray(b'\x07' * 256)
    for k in range(178 + len(enc.EXTRA)):
        u, v, wx, adv = struct.unpack_from('<4B', x, T[3] + 12 + 4 * k); w = min(wx & 15, 14); a = (adv >> 4) + 1
        if not w: tab[k] = a - 1; continue
        c = im[v:v + 13, u:u + w]; body = np.zeros((14, 16), 'u1'); body[1:, 1:1 + w] = np.where(c == 1, 1, np.where(c == 2, 2, 0))
        ink = np.pad(body > 0, 1); ring = np.zeros((14, 16), bool)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1): ring |= ink[1 + dy:15 + dy, 1 + dx:17 + dx]
        g = np.where(body > 0, body, np.where(ring, 3, 0)); q = np.nonzero(g.any(0))[0]
        out[k, :12] = g[TOP:TOP + 12]; tab[k] = q[0] << 4 | q[-1] - q[0]
    f = out.reshape(-1, 4); return (f[:, 0] | f[:, 1] << 2 | f[:, 2] << 4 | f[:, 3] << 6).astype('u1').tobytes(), bytes(tab), out
TOP = 2

def symbols():
    """Symbols copied from the Japanese area fonts (assets/ff9/symbols.json): name -> (bitmap, advance)."""
    J = json.load(open(ASSETS + '/symbols.json'))
    return {n: (np.array([['.123'.index(c) for c in r] for r in v['rows']], 'u1'), v['advance']) for n, v in J.items()}

# ---------------------------------------------------------------- executable and overlays
# groups whose strings live in the resident pool, shared by every overlay; the rest stay in their overlay
SHARED = {'item', 'keyitem', 'itemhelp', 'abil', 'abilhelp', 'support', 'cmd'}
MOVED = {'btltarget', 'names', 'menu', 'card', 'savedisc', 'debug', 'cardgame', 'poem', 'choco', 'config', 'cardmenu', 'save', 'party', 'nameent'}

class Code:
    """A code file with its load address."""
    def __init__(s, key, b): s.key, s.b, s.base = key, bytearray(b), stores.base_of(key)
    def u32(s, a, v=None):
        if v is None: return struct.unpack_from('<I', s.b, a - s.base)[0]
        struct.pack_into('<I', s.b, a - s.base, v)
    def u16(s, a, v): struct.pack_into('<H', s.b, a - s.base, v)
    def put(s, a, x): s.b[a - s.base:a - s.base + len(x)] = x

def repoint(F, key, old, new):
    """Change every lui/addiu pair that builds address old (in the file itself, and everywhere for the exe)."""
    n = 0
    for k, c in F.items():
        if k == 'm10001' or (key != 'exe' and k not in (key, 'exe')): continue
        for pc, kind, v, hi in refs(bytes(c.b), c.base, old, old + 1):
            if pc == 0x8006C48C: continue                     # a function of overlay 51, same number by chance
            assert kind == 'addiu', (k, hex(pc), kind)
            w = c.u32(pc); rs = w >> 21 & 31; lw = c.u32(hi); assert lw >> 26 == 0xF and (lw >> 16 & 31) == rs
            for q in range(hi + 4, pc, 4):                    # the high half must serve this pair only
                x = c.u32(q); assert not uses(x, rs), (k, hex(q), hex(pc))
            if (w >> 16 & 31) != rs:
                for q in range(pc + 4, pc + 4 * 12, 4):
                    x = c.u32(q)
                    if uses(x, rs): assert False, ('late use', k, hex(q), hex(pc))
                    if writes(x) == rs or x >> 26 in (2, 3, 4, 5, 6, 7) or x == 0x03E00008: break
            c.u32(hi, lw & 0xFFFF0000 | (new + 0x8000 >> 16 & 0xFFFF)); c.u32(pc, w & 0xFFFF0000 | new & 0xFFFF); n += 1
    assert n, (key, hex(old)); return n

def uses(w, r):
    op = w >> 26; rs = w >> 21 & 31; rt = w >> 16 & 31
    if op == 0: return rs == r or rt == r
    if op in (4, 5) or op >= 0x28: return rs == r or rt == r
    if op in (2, 3, 0xF): return False
    return rs == r
def writes(w):
    op = w >> 26
    if op == 0: return w >> 11 & 31
    if op in range(8, 16) or op in range(0x20, 0x27): return w >> 16 & 31
    return -1

def merge(l, gap=3):
    out = []
    for a, b in sorted(set(l)):
        if out and a <= out[-1][1] + gap: out[-1][1] = max(b, out[-1][1])
        else: out.append([a, b])
    return out

class Space:
    def __init__(s, ranges): s.r = [list(r) for r in ranges]; s.at = {}
    def add(s, b, lo, hi):
        """Place a string inside [lo, hi); identical strings are shared."""
        if b in s.at and lo <= s.at[b] < hi: return s.at[b]
        for r in sorted(s.r, key=lambda r: r[1] - r[0]):
            if r[1] - r[0] >= len(b) and lo <= r[0] and r[0] + len(b) <= hi:
                a = r[0]; r[0] += len(b); s.at[b] = a; s.w(a, b); return a
        raise SystemExit('no room for %d bytes at %x: %s' % (len(b), lo, [(hex(a), z - a) for a, z in s.r]))

def build_code(d, SY):
    _, cov, raw = script.system(d); F = {k: Code(k, b) for k, b in raw.items()}
    exe = F['exe']; assert not any(exe.b[RES - exe.base:RES_END - exe.base]), 'resident area is not empty'
    code_end = patches.apply(F, RES)
    sp = {k: Space(merge(v)) for k, v in cov.items()}
    for k in sp: sp[k].w = F[k].put; [F[k].put(a, bytes(b - a)) for a, b in sp[k].r]
    pool = Space([[code_end + 3 & ~3, RES_END]]); pool.w = exe.put
    for g in sorted(SHARED):                                  # tables: one copy of the strings, all bases moved
        base = RES & ~0xFFFF | RES & 0xFFFF
        for k in range(tabn(stores.GROUPS[g][0])):
            i = '%s:%d' % (g, k); t = one(i, SY[i]); a = pool.add(enc.header(t) + t.body, RES, RES + 0x8000)   # offsets are read signed (lh)
            for c in stores.GROUPS[g]: setrec(F, c, k, a - RES, t)
        for c in {(c[1], c[2]) for c in stores.GROUPS[g]}: repoint(F, c[0], c[1], RES)
    # whole blocks into the resident pool
    for g in sorted(MOVED):
        ids = ['%s:%d' % (g, k) for k in range(stores.GROUPS[g][0][3])]
        x = text4(SY, ids, strict=True); a = pool.r[0][0] + 3 & ~3; pool.r[0][0] = a + len(x); assert pool.r[0][0] <= RES_END
        exe.put(a, x)
        for c in stores.GROUPS[g]: repoint(F, c[1], c[2], a)
    rest = [(g, c) for g, cs in stores.GROUPS.items() if g not in SHARED | MOVED for c in cs]
    for n, (g, c) in enumerate(rest):                         # tables: base at the overlay's big free range
        if c[0] == 'tab':
            lo = max(sp[c[1]].r, key=lambda r: r[1] - r[0])[0] & ~3; repoint(F, c[1], c[2], lo); rest[n] = (g, c[:2] + (lo,) + c[3:])
    for g, c in sorted(rest, key=lambda t: t[1][0] != 'block'):
        f = c[1]
        for k in range(c[3] if c[0] == 'block' else tabn(c)):
            i = '%s:%d' % (g, k); t = one(i, SY[i])
            if c[0] == 'block':
                lo = c[2] + 4; a = sp[f].add(enc.header(t) + t.body, lo, lo + 65536)
                F[f].u16(lo + 4 * k, a - lo); F[f].u16(lo + 4 * k + 2, (t.lines & 15) << 12 | min(t.w, 4095))
            else: a = sp[f].add(enc.header(t) + t.body, c[2], c[2] + 65536); setrec(F, c, k, a - c[2], t)
    print('resident: code to %X, strings free %d' % (code_end, pool.r[0][1] - pool.r[0][0]), {k: sum(b - a for a, b in s.r) for k, s in sp.items()})
    LOG.append(('resident area', 'free', sum(b - a for a, b in pool.r)))
    def spare(b): a = pool.add(b, RES, RES_END); return a
    return {k: c.b for k, c in F.items()}, spare

def tabn(c): return c[6]
def setrec(F, c, k, off, t):
    q = c[4] + c[5] * k; assert off < 0x8000, (c, k, hex(off))   # some readers use lh
    F[c[3]].u16(q, off)
    if c[7]: F[c[3]].u16(q + c[7], (t.lines & 15) << 12 | min(t.w, 4095))

# ---------------------------------------------------------------- one disc
BATTLE = {}
def one_file(a):
    """New contents of a field, world or battle file."""
    dr, i, k, x = a; LOG.clear(); o = [(a, b) for _, t, _, a, b in objects(x) if t == 6]
    if not o: return dr, i, k, None, [], 0, len(x)
    assert len(o) == 1; old = x[o[0][0]:o[0][1]]
    if dr == 5: new = pad4(text4(BATTLE[k], ['%d:%d' % (k, q) for q in range(struct.unpack_from('<I', old, 0)[0])]))
    else: name = '%03d' % k if dr == 2 else 'world'; new = text8(old, rows('%s/field/%s.json' % (SCR, name)), name, script.area_chars([(None, t, q, x[a:b]) for _, t, q, a, b in objects(x)]))
    y = splice(x, *o[0], new); return dr, i, k, y, list(LOG), max(b for *_, a, b in objects(y)), len(x)

def picture(a): return a[0], pics.patch(a[1], a[2])
def files(d):
    """{(dir, index): new contents}, exe"""
    out = {}; enc.icons(d.exe()[0x800:])
    todo = [(i, e[0], d.file(1, i)) for i, e in d.dirs[1][2].items() if e[0] in pics.FILES]; assert set(pics.FILES) - {e for _, e, _ in todo} == ({10002} if 10006 in {e[0] for e in d.dirs[1][2].values()} else {10006, 12100})   # the last disc has other world data and Blackjack
    with mp.get_context('fork').Pool() as pool: out.update({(1, i): y for i, y in pool.imap_unordered(picture, todo)})
    out[1, 21] = build_font(out[1, 21], symbols()); out[1, 1] = build_battle_font(d.file(1, 1))[0]
    tasks = [(dr, i, e[0], d.file(dr, i)) for dr in (2, 3) for i, e in d.dirs[dr][2].items()]
    for i, r in rows(SCR + '/battle.json').items(): BATTLE.setdefault(int(i.split(':')[0]), {})[i] = r
    tasks += [(5, i, e[0], d.file(5, i)) for i, e in d.dirs[5][2].items()]; big = []
    with mp.get_context('fork').Pool() as pool:
        for dr, i, k, y, log, used, n in pool.imap_unordered(one_file, tasks, 4):
            LOG.extend(log)
            if y: out[dr, i] = y
            if dr == 5 and y: big.append((used, k, n))
    for dr in (3, 4):                                         # place names in the event headers
        for i, e in d.dirs[dr][2].items():
            if e[3] and (y := places.patch(out.get((dr, i)) or d.file(dr, i))): out[dr, i] = y
    for i, e in d.dirs[4][2].items():                         # title cards
        if e[3] and e[0] in titles.FILES: out[4, i] = titles.apply(e[0], out.get((4, i)) or d.file(4, i), objects)
    for i, e in d.dirs[13][2].items():
        if e[3] and e[0] in effects.FILES: out[13, i] = effects.apply(e[0], d.file(13, i))
    for i, e in d.dirs[1][2].items():
        if e[0] in (10002, 10006) and (y := places.regions(out.get((1, i)) or d.file(1, i))): out[1, i] = y
    assert max(big)[0] <= 0x2800, max(big)
    print('battle files, largest', sorted(big)[-5:], 'grown past their sectors', sum(u > l for u, _, l in big))
    C, spare = build_code(d, rows(SCR + '/system.json')); sheet, tab, _ = name_font(out[1, 21])
    T = labels.table(); used = set()                          # small menu labels
    for i, e in d.dirs[0][2].items():
        if e[0] in C: out[0, i] = bytes(C[e[0]])
        if e[0] == 62: out[0, i] = pics.wrong_disc(out.get((0, i)) or d.file(0, i))
        if e[3] and (y := labels.patch(e[0], out.get((0, i)) or d.file(0, i), T, used, spare)): out[0, i] = bytes(y)
    assert used == set(T), set(T) - used
    x = bytearray(out[1, 21]); o = next(o for o in objects(x) if o[1:3] == (4, 10003)); q = o[3] + 8 + struct.unpack_from('<I', x, o[3] + 8)[0]
    vx, vy, vw, vh = struct.unpack_from('<4H', x, q + 4); assert (vx, vw) == (960, 64); q += 12 + (384 - vy) * 128
    x[q:q + 24 * 128] = labels.tiles(x[q:q + 24 * 128]); out[1, 21] = bytes(x)
    x = bytearray(C['m10001']); o = next(o for o in objects(x) if o[1:3] == (0, 20)); assert o[4] - o[3] == len(sheet); x[o[3]:o[4]] = sheet; out[1, 22] = bytes(x)
    e = bytearray(C['exe']); e[0xBC0:0xBC0 + 227] = tab[:227]
    return out, d.exe()[:0x800] + bytes(e)

def main(outdir, srcs):
    os.makedirs(outdir, exist_ok=True)
    for n, p in enumerate(srcs, 1):
        d = img.FF9Disc(p); k = int(d.exe_name[-1]) + 1; f, exe = files(d); dst = '%s/ff9_en_disc%d.bin' % (outdir, k)
        mv = disc.rebuild(p, dst, f, exe); movies.patch(d, dst, mv); json.dump(mv, open(dst[:-4] + '.moves.json', 'w'))
        open(dst[:-4] + '.cue', 'w').write('FILE "%s" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n' % os.path.basename(dst))
        print('disc', k, dst, 'moved by', mv[-1][1] - mv[-1][0], 'sectors')
        for l in sorted(set(LOG), key=str): print('  !', *l)
        LOG.clear()

if __name__ == '__main__': main(sys.argv[1], sys.argv[2:])
