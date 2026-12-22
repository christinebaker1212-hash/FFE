"""English text for FF9: glyph codes, widths, wrapping and window headers.

The stored English (script/ff9) uses the signs of tr.py; this module turns a row into the game's bytes:
  /   forced line break    \\/  a real slash    >>  start of the choices (one per forced line)
  ^nn timed pause          @Z..@A  character names       {c}  centre this line (overrides the Japanese pattern)
Layout codes in front of the Japanese and end codes behind it are carried over; 48 (centring width), 0D
(variable line widths), the window size and 02 (typing speed) are computed for the English."""
import json, os, re, struct
import ftext, tr
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.normpath(HERE + '/../..')
FONT = json.load(open(ROOT + '/assets/ff9/font_en.json'))['glyphs']
ASCII = '0123456789+-=*% ABCDEFGHIJKLMNOPQRSTUVWXYZ(!?“:.abcdefghijklmnopqrstuvwxyz),/•~&'
CODE = {c: i for i, c in enumerate(ASCII)}
CODE.update({"'": 126, '”': 127, '_': 128, ']': 129, '[': 130, '‘': 172, '#': 173, ';': 175, '<': 139, '>': 140})
# symbols of the script: from the English font where it has them, else copied from the Japanese fonts
SYM = {'note': 133, 'rarr': 134, 'dia': 137, 'larr': 141, 'uarr': 143, 'heart': 147, 'star': 166, 'dot': 77}
EXTRA = ['orn', 'pis', 'omega', 'club', 'clubo', 'r2']            # codes 178...
EXTRA_SRC = {'orn': '4ebe39ef1bff', 'pis': 'fab98109167e', 'omega': '0c4971c7e941', 'club': '89d434faa6d1',
             'clubo': 'b7300f3765eb', 'r2': 'Ⅱ'}
LIGS = ['Sa', 'la', 'ma', 'nd', 'er', 'St']     # letter pairs in one glyph: name entry has six places a name
EXTRA += LIGS; NGLYPH = 178 + len(EXTRA)
SYM.update({n: 178 + i for i, n in enumerate(EXTRA)})
ADV = [g['advance'] for g in FONT] + [11] * len(EXTRA)     # EXTRA advances: set by the builder
SPEED = 2.0            # typing speed-up built into the exe's table (English glyphs per Japanese glyph)
APOS = {'em', 'cause', 'bout', 's', 'un', 'round', 'rouuund', 'tis', 'twas', 'til', 'neath', 'k', 'n', 'never', 'kinda'}
VAR = {0x06, 0x0E, 0x40, 0x70} | set(range(0x10, 0x1C))
NAMES = tr.NAMES
ICONW = None           # set by icons()

CAP = list(range(80, 100)) + [120, 121, 124]; LOW = list(range(100, 120)) + [122, 123, 125]     # accented letters
CAP_LOW = set(CAP + LOW)
def grid(which):
    """Name entry pages: 6 rows of 15 (capitals first / small letters first), 4 rows of 15 (as the Japanese)."""
    c = lambda t: [CODE[x] for x in t]; dig = c("0123456789") + c("-.'&!")
    if which == 2: return c('ABCDEFGHIJKLMNOPQRSTUVWXYZ    0123456789!?;+-*/%&=•.,:~“”() ')
    a, b = (c('ABCDEFGHIJKLMNOPQRSTUVWXYZ'), CAP) if which == 0 else (c('abcdefghijklmnopqrstuvwxyz'), LOW)
    out = a + c("    ") + c(' ' * 15) + b + c(' ' * 7) + dig
    assert len(out) == 90; return out

def icons(exe):
    """Widths of the button icons, from the tables the drawing code uses (exe without its header)."""
    global ICONW
    w = lambda n: exe[0x58624 + 8 * n + 4]; t = exe[0x5E120:0x5E12C]; ICONW = {}
    for k in range(10): ICONW[0x30 + k] = w(t[k]) + 1
    for k in range(8): ICONW[0x60 + k] = w(t[k]) + 1
    ICONW[0x2F] = w(12) + 1
    for c, (a, b, e) in {0x3A: (4, -8, 0), 0x3B: (4, -8, 0), 0x3C: (1, -5, 0), 0x3D: (6, -10, 0)}.items():
        ICONW[c] = a + w({0x3A: 13, 0x3B: 14, 0x3C: 15, 0x3D: 16}[c]) + b + w(12) + 1
    ICONW[0x4B] = [w(n) + 1 for n in range(256)]

# Names that are too long for their list boxes use a second set of letters, one pixel closer together: two-byte codes FA xx.
TIGHT = {'item': 87, 'cmd': 70, 'abil': 92, 'support': 92, 'keyitem': 104,
         **{'choco:%d' % k: 96 for k in range(9, 33)},             # list of the chocograph menu
         'nameent:0': 54, 'party:0': 54, 'choco:0': 54, 'shop1:2': 54, 'shop1:6': 54}          # group -> width that needs them
BOX = {'choco:%d' % k: (149, 4) for k in range(57, 81)}; BOX['save:18'] = 182, 3
BOX.update({'cardgame:36': (147, 4), 'cardgame:39': (147, 2), 'cardgame:50': (147, 4), 'abilmenu:9': (147, 3), 'abilmenu:10': (147, 4), 'itemmenu:8': (147, 3), 'itemmenu:9': (129, 2), 'itemmenu:10': (129, 2)})   # help boxes confined to half the screen (rectangles given to 800357F8)                  # fixed boxes: width, lines
def tight_ok(c): return c < 178 and c not in CAP_LOW and (ADV[c] == 7 or c in map(CODE.get, 'inrktfs ') and ADV[c] > 3)
def tight(b):
    """Encoded plain name -> (bytes in the close letters, width)."""
    out = bytearray(); w = 0
    if b[:2] == b'\xF9\x43': out += b[:3]; b = b[3:]                 # shifted name
    for c in b.rstrip(b'\xFF'):
        assert c < 0xF7; t = tight_ok(c); out += bytes([0xFA, c]) if t else bytes([c]); w += ADV[c] - t
    return bytes(out) + b'\xFF', w

def step(c, a, x):
    """x after control code c."""
    if c == 0x43: return x + (a[0] if a[0] < 128 else a[0] - 256)
    if c == 0x44: return a[0]
    if c == 0x71: return x + 18
    if c == 0x4B: return x + ICONW[0x4B][a[0]]
    return x + ICONW.get(c, 0) if isinstance(ICONW.get(c, 0), int) else x

TOK = re.compile(r'\{([0-9A-F]{2})(?::([0-9A-F]*))?\}|\{(\w+)\}|\^([0-9A-F]{2})|@([ZVDSFQEA])|(\\/)|(>>)|(.)', re.S)

def lex(en):
    """-> atoms: ('c', code, args) ('g', glyph) ('sp',) ('br',) ('page',) ('choice',) ('centre',)"""
    out = []; prev = ''; text = re.sub(r'\{[^}]*\}|\^[0-9A-F]{2}', '', en); pos = 0
    for m in TOK.finditer(en):
        cc, a, name, w, who, sl, ch, c = m.groups()
        if cc:
            k = int(cc, 16)
            if k == 0xFE: out.append(('page',)); prev = ''
            elif k == 0xF8: out.append(('c', 0x43, b'\x01'))
            else: out.append(('c', k, bytes.fromhex(a or '')))
            if k in VAR: prev = 'x'
        elif name:
            if name == 'c': out.append(('centre',))
            else: out.append(('g', SYM[name])); prev = 'x'
        elif w: out.append(('c', 0x41, bytes([int(w, 16)])))
        elif who: out.append(('c', NAMES[who], b'')); prev = 'x'
        elif sl: out.append(('g', CODE['/'])); prev = '/x'
        elif ch: out.append(('choice',)); prev = ''
        elif c == '/': out.append(('br',)); prev = ''
        elif c == ' ': out.append(('sp',)); prev = ' '
        else:
            if c == '"': c = '“' if prev in ('', ' ', '(', '[', '-', '~', '‘', '=') else '”'
            elif c == "'" and prev in ('', ' ', '(', '[', '“', '-', '~', '.') :
                rest = en[m.end():]; wd = re.match(r"[A-Za-z]+", rest)
                if wd and wd[0].lower() not in APOS and "'" in rest: c = '‘'
                elif prev != '.' and re.match(r'\.\.|\d{3}', rest) and "'" in rest: c = '‘'             # '...text
            if c not in CODE: raise ValueError('no glyph for %r in %r' % (c, en))
            out.append(('g', CODE[c])); prev = c
    return out

def slow_dots(at):
    """Every run of three or more dots is typed slowly, as the Japanese {02:02}......{42}."""
    out = []; i = 0; dot = ('g', CODE['.'])
    while i < len(at):
        j = i
        while j < len(at) and at[j] == dot: j += 1
        if j - i >= 3: out += [('c', 2, b'\x03')] + at[i:j] + [('c', 0x42, b'')]; i = j
        else: out.append(at[i]); i += 1
    return out

def atomw(a, x):
    if a[0] == 'g': return x + ADV[a[1]]
    if a[0] == 'sp': return x + ADV[15]
    if a[0] == 'c': return step(a[1], a[2], x)
    return x

def width(at, x=0):
    m = x
    for a in at: x = atomw(a, x); m = max(m, x)
    return m

VARW = {0x06: 60, 0x0E: 80, 0x40: 27, 0x70: 25}      # room assumed for a variable while wrapping
def estw(at):
    """Width with room for the variables (names: 40 px)."""
    return width(at) + sum(VARW.get(a[1], 44) for a in at if a[0] == 'c' and a[1] in VAR)

def words(line):
    """Split at break opportunities: [(space before?, atoms)]"""
    out = [[False, []]]
    for i, a in enumerate(line):
        if a[0] == 'sp' and any(x[0] == 'g' or (x[0] == 'c' and x[1] in VAR) for x in out[-1][1]): out.append([True, []])
        else:
            out[-1][1].append(a)
            if a == ('g', 11) and 0 < i < len(line) - 2 and line[i - 1][0] == 'g' and line[i - 1][1] in LET \
                    and line[i + 1][0] == 'g' and line[i + 1][1] in LET and line[i - 2:i - 1] != [('sp',)] and i > 2: out.append([False, []])
    return out
LET = set(range(16, 42)) | set(range(48, 74))

def fill(ws, W, ind):
    """Greedy lines of width <= W; continuation lines are indented by ind."""
    L = []; cur = []
    for sp, w in ws:
        t = cur + ([('sp',)] if sp and cur else []) + w
        if cur and estw(t) + (ind if L else 0) > W: L.append(cur); cur = list(w)
        else: cur = t
    L.append(cur)
    return L

def fixed(line): return any(a[0] == 'c' and a[1] in (0x44, 0x49, 0x4A, 0x71) for a in line)

def wrap(paras, jl, least=3, cap=None):
    """paras: [(atoms, indent of its continuation lines)] -> lines, balanced; jl = lines of the Japanese,
    least = line count always allowed (3 for speech; menus keep to the Japanese count)"""
    if not paras: return []
    ws = [None if fixed(p) else words(p) for p, _ in paras]
    def run(W): return [[p] if w is None else fill(w, W, i) for (p, i), w in zip(paras, ws)]
    goal = max(jl, least)
    for W in (cap,) if cap else (184, 208, 232, 252, 262):
        L = run(W); n = sum(map(len, L))
        if n <= goal: break
    if n > 13 and n > jl: W = 284; L = run(W)
    cnt = [len(l) for l in L]; lo = 40; hi = W
    while lo < hi:
        m = (lo + hi) // 2
        if [len(l) for l in run(m)] == cnt and max(estw(x) + (i if k else 0) for l, (p, i) in zip(run(m), paras) for k, x in enumerate(l) if not fixed(x) or True) <= max(m, max([estw(p) for (p, i), w in zip(paras, ws) if w is None], default=0)): hi = m
        else: lo = m + 1
    return run(hi)

def split(at, kind):
    out = [[]]
    for a in at:
        if a[0] == kind: out.append([])
        else: out[-1].append(a)
    return out

def visible(line): return any(a[0] == 'g' or (a[0] == 'c' and (a[1] in VAR or a[1] in ICONW)) for a in line)

def glyphs(ja): return max(1, len(re.sub(r'\{[^}]*\}|\n|\^..', '', ja)))

HEADCODES = {0x03, 0x07, 0x0B, 0x0D, 0x4F, 0x5F} | set(range(0x50, 0x5D))
ONE = re.compile(r'\{([0-9A-F]{2})(?::([0-9A-F]*))?\}')

class Text:
    """One encoded string: .head (header codes), .body, .w, .lines"""

def encode(ja, en, jl=1, ratio=None, strict=False, cap=None):
    jp0 = ja.split('{08}')[0]
    head = tr.HEAD.match(ja); head = head[0] if head else ''
    rest = ja[len(head):]
    tail = tr.TAIL.search(rest); tail = tail[0] if tail else ''
    H = [(int(m[1], 16), bytes.fromhex(m[2] or '')) for m in ONE.finditer(head)]
    T = [(int(m[1], 16), bytes.fromhex(m[2] or '')) for m in ONE.finditer(tail)]
    hdr = [(c, a) for c, a in H if c in HEADCODES]; lead = [(c, a) for c, a in H if c not in HEADCODES and c not in (0x48,)]
    core = rest[:len(rest) - len(tail)] if tail else rest
    coded = '{02:02}…' in ja
    if lead and lead[-1] == (2, b'\x02') and core.startswith('…'): lead.pop()
    if not en and re.search('…', core) and not re.search('[ぁ-んァ-ヶ一-龥]', core):        # only dots
        en = re.sub(r'……|…', '...', re.sub(r'\{(02:..|42)\}', '', core).replace('　', '')).replace('\n', '/').replace('「', '"').replace('」', '"')
        en = re.sub(r'\{F8\}', '', en)
    at = lex(en)
    ng = sum(a[0] in ('g', 'sp') for a in at); r = ratio or max(1.0, ng / glyphs(ja))
    at = [('c', 2, bytes([min(255, max(1, round(a[2][0] * r)))])) if a[0] == 'c' and a[1] == 2 else a for a in at]
    lead = [(c, bytes([min(255, max(1, round(a[0] * r)))]) if c == 2 else a) for c, a in lead]
    if coded: at = slow_dots(at)
    # centring pattern of the Japanese, page by page, choices left out
    jp = re.split(r'\{FE\}|\{00:..\}', ja); ep = []; cur = []
    for a in at:
        cur.append(a)
        if a[0] == 'page' or (a[0] == 'c' and a[1] == 0): ep.append(cur); cur = []
    ep.append(cur)
    has4F = any(c == 0x4F for c, _ in hdr)
    body = bytearray(); fixedw = 0; vlist = []; maxl = 1; T_ = Text(); warn = []; ink = 0
    for c, a in lead: body += bytes([0xF9, c]) + a
    for pi, pg in enumerate(ep):
        stop = None
        if pg and (pg[-1][0] == 'page' or (pg[-1][0] == 'c' and pg[-1][1] == 0)): stop = pg[-1]; pg = pg[:-1]
        ch = split(pg, 'choice'); text = split(ch[0], 'br'); opts = split(ch[1], 'br') if len(ch) > 1 else []
        J = jp[min(pi, len(jp) - 1)].split('{08}')[0]
        jf = ['{48' in l for l in J.split('\n') if re.sub(r'\{(?!1[0-9A-B]|0E|40|06|3|6|2F)[^}]*\}|　', '', l)]
        vis = [any(a[0] == 'g' or a[0] == 'centre' or a[0] == 'c' and (a[1] in VAR or 0x30 <= a[1] < 0x40 or 0x60 <= a[1] < 0x70 or a[1] == 0x2F) for a in l) for l in text]; nv = sum(vis)     # (picture rows, code 4B, don't count on either side)
        if any(('centre',) in l for l in text): cen = [('centre',) in l for l in text]
        elif not any(jf): cen = [False] * len(text)
        else:
            k = 0; cen = []
            for v in vis:
                if not v: cen.append(False); continue
                if all(jf): f = True
                elif len(jf) == nv: f = jf[k]
                elif jf[0] and not any(jf[1:]): f = k == 0
                elif not jf[0] and all(jf[1:]): f = k > 0
                else: warn.append('centring %s vs %d lines' % (''.join('.#'[x] for x in jf), nv)); f = jf[min(k, len(jf) - 1)]
                cen.append(f); k += 1
        text = [[a for a in l if a[0] != 'centre'] for l in text]
        if text == [[]] and opts and '{08}' in ja and not re.sub(r'\{[^}]*\}', '', J): text = []; cen = []
        # speech: continuation lines line up after the opening quote
        paras = []; ind = 0
        for l in text:
            g = [a for a in l if a[0] == 'g']; first = 0
            if ind: first = ind
            if g and g[0] == ('g', 45) and not ind: ind = ADV[45]; first = 0
            paras.append((l, ind, first))
            if ind and g and (g[-1] == ('g', 127) or ('g', 127) in g): ind = 0
        W = wrap([([('c', 0x43, bytes([f]))] + l if f and l and not cf else l, i) for (l, i, f), cf in zip(paras, cen)], jl - len(opts), 1 if strict else min(3, max(1, 13 - len(opts))), cap)
        lines = []
        for k, (ls, (l, i, f), cf) in enumerate(zip(W, paras, cen)):
            for q, x in enumerate(ls):
                x = list(x)
                while x and x[-1] == ('sp',): x.pop()
                if q and i and not cf: x = [('c', 0x43, bytes([i]))] + x
                lines.append((x, cf, 0))
        for k, o in enumerate(opts): lines.append(([('c', 0x43, b'\x12')] + o, False, k + 1))
        first = True
        for x, cf, op in lines:
            if not first: body.append(0xF7)
            first = False
            if op == 1: body += b'\xF9\x08'
            v = b''.join(bytes([a[1]]) + (bytes([a[2][0] << 4 | a[2][1]]) if a[1] == 6 else a[2]) for a in x if a[0] == 'c' and a[1] in VAR)
            w = width(x); T_.x = w; ink = max(ink, estw(x))
            if cf and visible(x): body += b'\xF9\x48' + struct.pack('<H', w) + v + b'\xFF'
            if strict: fixedw = max(fixedw, w)                  # menus: no 0D lists, the code adds the names itself
            elif v or (op and has4F and op < 16): vlist.append((w | (op << 12 if has4F and op < 16 else 0), v))
            else: fixedw = max(fixedw, w)
            for a in x:
                if a[0] == 'g': body.append(a[1])
                elif a[0] == 'sp': body.append(15)
                else: body += bytes([0xF9, a[1]]) + a[2]
        # (the record keeps lines & 15; with a 4F mask the engine subtracts the disabled choices, mod 256)
        maxl = max(maxl, len(lines)); T_.pre = len(lines) - len(opts); T_.jpre = len(re.split(r'\n', jp0)) - 1
        if stop: body += b'\xFE' if stop[0] == 'page' else bytes([0xF9, 0]) + stop[2]
        T_.nopt = len(opts)
    for c, a in T: body += bytes([0xF9, c]) + a
    if not (T and T[-1][0] in (1, 4, 9)): body.append(0xFF)
    if vlist and not fixedw: fixedw = min(w & 0xFFF for w, _ in vlist)
    T_.hdr = [(c, a) for c, a in hdr if c != 0x0D]; T_.vlist = vlist; T_.w = fixedw; T_.lines = maxl
    T_.has4F = has4F
    T_.body = bytes(body); T_.warn = warn; T_.ink = ink; T_.ratio = ng / glyphs(ja); T_.ng = ng
    return T_

def header(t, jw=0):
    """Header bytes: the Japanese layout codes with new 0D widths and a window position that fits."""
    out = bytearray()
    for c, a in t.hdr:
        if c == 3: a = place(a, jw, t.w)
        out += bytes([0xF9, c]) + a
    if t.vlist:
        out += b'\xF9\x0D' + b''.join(struct.pack('<H', w) + v + b'\xFF' for w, v in t.vlist) + b'\xFF\xFF'
    return bytes(out)

def place(a, jw, w):
    """03 x16 y8: keep centred windows centred and everything on the screen (320 wide)."""
    x, y = struct.unpack('<HB', a)
    if abs(x + (jw + 9) / 2 - 160) <= 4: x = round(160 - (w + 9) / 2)
    x = max(4, min(x, 320 - 4 - (w + 9)))
    return struct.pack('<HB', x, y)
