"""English text -> game codes, with the line layout done and checked.

Written form (script/zelda/*.json, field `en`): the Japanese tokens {XX:YY} unchanged, `\\n` for a
line break the translation insists on; everything else is broken into lines here, at spaces and
after hyphens, so that each stretch between two page stops {0C:18} takes as many key presses
(two lines each) as the Japanese one and breaks fall at the ends of sentences where possible.
{CENTER} at the start of a line centres it, {EM} is one em (8-pixel) blank."""
import re, json, os
from functools import lru_cache
from font import CODE, WIDTH
DOT, OPTION, LINE = 0x91, 0x90, 128
NAME_W, NUM_W = 34, 20              # widest player's name (5 letters), widest number
TOK = re.compile(r'\{([0-9A-F]{2}):([0-9A-F]{2})\}|\{(CENTER|EM)\}|(\n)|(\.\.\.)|(.)', re.S)
JTOK = re.compile(r'\{[0-9A-F]{2}:[0-9A-F]{2}\}')
STOP = '{0C:18}'
RUNNING = ('0D',)                   # groups shown as running text (inventory): one long line
class LayoutError(Exception): pass
# a unit: (bytes, width, palette or None, text)
def pal(attr): return 0 if attr < 2 else 1 if attr < 5 else attr
def units(s, st, callw):
    """st = [colour]; -> list of ('w', units) words, ('s',) spaces, ('n',) breaks, ('o',) options, ('c',) centre"""
    out = []; cur = []; closing = None
    toks = []
    for m in TOK.finditer(s):
        if m[1]: toks.append(('t', int(m[1], 16), int(m[2], 16)))
        elif m[3]: toks.append((m[3],))
        elif m[4]: toks.append(('n',))
        elif m[5]: toks.append(('d',))
        else:
            if m[6] not in CODE: raise LayoutError('character %r' % m[6])
            toks.append((' ',) if m[6] == ' ' else ('ch', m[6]))
    # an opening quote or bracket takes the colour of what it opens
    for i in range(1, len(toks)):
        if toks[i][0] == 't' and toks[i][1] == 9 and pal(toks[i][2]) and toks[i - 1] in (('ch', '"'), ('ch', '(')) and (i < 2 or toks[i - 2][0] != 'ch'):
            toks[i - 1], toks[i] = toks[i], toks[i - 1]
    # a change of palette back to the text colour waits until after the punctuation that follows
    i = 0
    while i < len(toks):
        t = toks[i]
        if t[0] == 't' and t[1] == 9 and pal(t[2]) != pal(st[0]) and 0 < i < len(toks) - 1 and (toks[i - 1][0] in ('ch', 'd') or toks[i - 1][0] == 't' and toks[i - 1][1] == 0x0A):
            j = i + 1
            while j < len(toks) and (toks[j][0] == 'd' or toks[j][0] == 'ch' and (toks[j][1] in '.,!?;:)"\'-~' or toks[j][1] == 's' and toks[j - 1] == ('ch', "'"))): j += 1
            if j > i + 1: toks[i:j] = toks[i + 1:j] + [t]; i = j - 1; continue
        if t[0] == 't' and t[1] == 9: st[0] = t[2]
        i += 1
    col = [None]
    def flush():
        if cur: out.append(('w', tuple(cur))); cur.clear()
    for t in toks:
        k = t[0]
        if k == ' ': flush(); out.append(('s',))
        elif k == 'n': flush(); out.append(('n',))
        elif k == 'CENTER': out.append(('c',))
        elif k == 'EM': cur.append((bytes([0x88]), 8, None, ' '))
        elif k == 'd': cur.append((bytes([DOT] * 3), 12, 'c', '...'))
        elif k == 'ch':
            cur.append((bytes([CODE[t[1]]]), WIDTH[t[1]], 0 if t[1] == '♥' else 'c', t[1]))
            if t[1] == '-' and len(cur) > 1 and cur[-2][3].isalpha(): flush(); out.append(('h',))
        else:
            c, p = t[1], t[2]; b = bytes([c, p])
            if c == 0x0C and p == 0x10: flush(); out.append(('o',)); continue
            w = 0; tx = ''; pl = None
            if c == 9: tx = ('col', p)
            elif c == 6: w = 8; pl = 'c'; tx = '#'
            elif c == 0x0A and p < 2: w = NAME_W; pl = 'c'; tx = 'Name'
            elif c == 0x0A: w = LINE; pl = 'c'; tx = 'PASSW'
            elif c == 0x0C and p in (8, 0x30): w = NUM_W; pl = 'c'; tx = '000'
            elif c == 0x0F: w = callw(p); pl = 'c'; tx = '<call>'
            cur.append((b, w, pl, tx))
    flush(); return out
def setline(items, colour, options=None):
    """-> (bytes, width, colour after).  Widens the spaces before a change of palette so that the
    change falls on a cell edge (a cell has one palette)."""
    out = []; pen = 0; cellpal = {}; spaces = []; ipal = colour; no = 0; centre = False; lastpal = None; loose = False
    items = list(items)
    if items and items[0] == ('c',): centre = True; items = items[1:]
    if centre: pen = (LINE + 1 - setline(items, colour)[1]) // 2
    start = pen
    if centre: out.append(None)
    for it in items:
        if it[0] == 's': spaces.append(len(out)); out.append(WIDTH[' ']); pen += WIDTH[' ']; continue
        if it[0] == 'h': continue
        if it[0] == 'o':
            want = options[no] * 8 if options and no < len(options) else 0; no += 1
            p = (pen + 7) & ~7
            if want > p: p = want
            if p > pen: out.append(bytes([2, p]))
            out.append(bytes([0x0C, 0x10])); pen = p + 8; spaces = []; continue
        for b, w, pl, tx in it[1]:
            if isinstance(tx, tuple): ipal = tx[1]; out.append(b); continue
            if w and pl is not None:
                P = pal(ipal) if pl == 'c' else pl
                if pen & 7 and cellpal.get(pen >> 3, P) != P:
                    g = 8 - (pen & 7)
                    if loose: g = 7          # behind a name or a number the game itself makes the gap
                    elif spaces:
                        n = len(spaces)
                        for k, x in enumerate(spaces): out[x] += g // n + (k >= n - g % n)
                    pen += g; spaces = []
                if lastpal not in (None, P): spaces = []      # what is settled before a change stays
                lastpal = P
                for c in range(pen >> 3, (pen + max(w - 2, 0) >> 3) + 1): cellpal[c] = P
            out.append(b); pen += w; loose |= tx in ('Name', '000', 'PASSW', '<call>')
    r = b''
    for x in out:
        if x is None: r += bytes([2, start]) if start else b''
        elif isinstance(x, int):
            while x > 15: r += b'\x8F'; x -= 15
            r += b' ' if x == WIDTH[' '] else bytes([0x80 + x])
        else: r += x
    return r, pen, ipal
END = re.compile(r'[.!?♥♪~]["\')]*$')
WEAK = set('a an the of to in on at by for with from and or but my your his her its our their this that is are was be if as so no not i you we he she it'.split())
def text_of(it): return ''.join(u[3] for u in it[1] if isinstance(u[3], str))
def dp(items, colour, target, offset, mx):
    """break a paragraph (no forced breaks) into lines. offset = lines already on the page before
    it.  -> {number of lines: (cost, [lines])}"""
    n = len(items); 
    brk = [i for i in range(n) if items[i][0] in 'sh'] 
    cols = [colour] * (n + 1); c = colour
    for i, it in enumerate(items):
        cols[i] = c
        if it[0] == 'w':
            for u in it[1]:
                if isinstance(u[3], tuple): c = u[3][1]
    cols[n] = c
    starts = [0] + [i + 1 for i in brk]; ends = brk + [n]
    best = {(0, 0): (0, None)}                       # (start index, lines) -> cost, back
    order = [0]; res = {}
    for s in starts:
        states = [(l, best[(s, l)][0]) for l in range(40) if (s, l) in best]
        if not states: continue
        for e in ends:
            if e <= s: continue
            seg = items[s:e]; w = setline(seg, cols[s])[1]
            if w > mx + 1 and any(x[0] in 'sh' for x in seg): break
            if w > mx + 1: raise LayoutError('word too wide: ' + text_of(seg[0]))
            words = [text_of(x) for x in seg if x[0] == 'w']
            if not words: continue
            last = words[-1]; fin = END.search(last) and last != "Mt."; base = 40 if last == "Mt." else 0
            if e < n:
                if fin or base: pass
                elif re.search(r'[,;:]["\']*$|\.\.\.$|-$', last): base = 6
                else: base = 18 + (12 if last.lower().strip('"\'(') in WEAK else 0)
                if not fin: base += (max(0, LINE - w) / LINE) ** 2 * 50
            elif len(words) == 1 and s and len(last) < 6: base += 15
            # a sentence that starts late in the line and is cut
            if e < n and not fin:
                k = [i for i, x in enumerate(words) if END.search(x)]
                if k and len(words) - 1 - k[-1] <= 2: base += 12
            if e < n and items[e][0] == 'h': base += 12
            for l, c0 in states:
                b = base
                if e < n and (l + 1 + offset) % 2 == 0 and not fin: b += 10
                key = (e + 1 if e < n else n + 1, l + 1); v = c0 + b
                if key not in best or v < best[key][0]: best[key] = (v, (s, l, e))
    for l in range(1, 40):
        if (n + 1, l) in best:
            seq = []; k = (n + 1, l)
            while best[k][1]: s, l0, e = best[k][1]; seq.append((s, e)); k = (s, l0)
            res[l] = (best[(n + 1, l)][0], [(items[s:e], cols[s]) for s, e in reversed(seq)])
    return res, cols[n]
def cells(line): return len(JTOK.sub('', line)) + line.count('{06:') + 3 * line.count('{0A:') + 3 * line.count('{0C:08}')
def section(en, ja, st, callw, offset, mx, callee, heart):
    """one stretch between page stops -> bytes, lines, notes"""
    jl = ja.split('\n'); target = len(jl) + offset
    its = units(en, st, callw); paras = [[]]
    for it in its:
        if it[0] == 'n': paras.append([])
        else: paras[-1].append(it)
    # option positions of the Japanese lines
    jopt = []
    for l in jl:
        if '{0C:10}' in l:
            pos = []; k = 0
            for m in re.finditer(r'\{([0-9A-F]{2}):([0-9A-F]{2})\}|.', l):
                if m[0] == '{0C:10}': pos.append(k); k += 1
                elif m[1] is None or m[1] == '06': k += 1
            jopt.append(pos)
    # combine paragraphs
    colour = st[1]; combos = {0: (0, [])}
    for pi, p in enumerate(paras):
        while p and p[0][0] == 's': p = p[1:]
        while p and p[-1][0] == 's': p = p[:-1]
        if not p:
            combos = {l + 1: (c, v + [([], colour)]) for l, (c, v) in combos.items()}; continue
        if p[0][0] == 'c' or any(x[0] == 'o' for x in p):
            # options / centred: one line, unless a centred one is too long
            q = p; c2 = colour
            for x in q:
                if x[0] == 'w':
                    for u in x[1]:
                        if isinstance(u[3], tuple): c2 = u[3][1]
            if p[0][0] == 'c' and setline(p[1:], colour)[1] > mx + 1:
                r, c2 = dp(p[1:], colour, 0, 0, mx); m = min(r)
                seg = [([('c',)] + list(a), b) for a, b in r[m][1]]
            else: seg = [(p, colour)]
            combos = {l + len(seg): (c, v + seg) for l, (c, v) in combos.items()}; colour = c2; continue
        new = {}; c2 = colour
        for l, (c, v) in combos.items():
            r, c2 = dp(p, colour, 0, l + offset, mx)
            for k, (cost, lines) in r.items():
                pg = 0
                if l + k not in new or c + cost < new[l + k][0]: new[l + k] = (c + cost, v + lines)
        # keep it small
        combos = {l: x for l, x in new.items() if l <= min(new) + 6}; colour = c2
    want = (target + 1) // 2
    def score(l): t = l + offset; return combos[l][0] + 9 * abs(t - target) + 100000 * abs((t + 1) // 2 - want)
    l = min(combos, key=score); notes = []
    if (l + offset + 1) // 2 != want: notes.append('%d lines for %d' % (l + offset, target))
    out = b''; oi = 0; widths = []; shown = []
    for i, (seg, c) in enumerate(combos[l][1]):
        opt = None
        if any(x[0] == 'o' for x in seg): opt = jopt[oi] if oi < len(jopt) else None; oi += 1
        b, w, _ = setline(seg, c, opt)
        if w > LINE + 1 and opt: b, w, _ = setline(seg, c, None)
        if w > LINE + 1: notes.append('line %d is %d px' % (i + 1, w))
        if heart is not None and i in heart and w > 113: notes.append('heart line %d px' % w)
        out += (b'\1' if i else b'') + b; widths.append(w); shown.append(''.join(' ' if x[0] == 's' else '>' if x[0] == 'o' else text_of(x) if x[0] == 'w' else '' for x in seg))
    st[1] = st[0]
    return out, l, notes, shown
def layout(s, e, info):
    """info: callw(id) -> width, offset(id) -> lines the called text leaves on the page"""
    notes = []; ja = e['ja'] if e else s; g = e['id'][:2] if e else '--'
    a = JTOK.findall(s); b = JTOK.findall(ja)
    f = lambda t: [x for x in t if x[:3] != '{09' and x != '{0A:00}']
    if f(a) != f(b):
        notes.append('tokens %s for %s' % (' '.join(f(a)), ' '.join(f(b))) if sorted(f(a)) != sorted(f(b)) else 'token order')
    if ('{0A:00}' in a) != ('{0A:00}' in b): notes.append('name')
    k = lambda t: sum(t.count('{09:0%d}' % i) for i in (1, 2, 3, 4))
    if k(a) < k(b) - 1 or bool(k(a)) != bool(k(b)): notes.append('colours %d for %d' % (k(a), k(b)))
    if g in RUNNING:
        # name, then the description as one line
        p = s.split('\n'); st = [0, 0]; o = b''
        for i, l in enumerate(p):
            u = units(l, st, info.callw); r, w, _ = setline(u, 0)
            if i == 0 and w > LINE + 1: notes.append('name %d px' % w)
            o += (b'\1' if i == 1 else b'   ' if i else b'') + r
        return o + b'\0', notes, p
    es = s.split(STOP); js = ja.split(STOP)
    if len(es) != len(js): notes.append('%d stops for %d' % (len(es) - 1, len(js) - 1)); js = (js + [''] * 99)[:len(es)]
    st = [info.colour(e), info.colour(e)]; out = b''; shown = []
    for i, (x, y) in enumerate(zip(es, js)):
        nl = y.startswith('\n') and i
        if nl: y = y[1:]
        if i and x.startswith('\n'): x = x[1:]
        off = 0; m = re.match(r'(\{09:..\}|\{0C:..\})*\{0F:([0-9A-F]{2})\}', x)
        if m: off = info.offset(e, m[2])
        heart = None
        if '{0C:28}' in y: k = y[:y.index('{0C:28}')].count('\n'); heart = {k & ~1, k | 1} if k & 1 else {k, k + 1}
        if y == '' and x == '': r = b''; sh = []
        else: r, n, no, sh = section(x, y, st, info.callw_for(e), off, LINE, None, heart); notes += ['[%d] %s' % (i, z) for z in no]
        out += (b'\x0C\x18' if i else b'') + (b'\1' if nl else b'') + r; shown += sh + (['|'] if i < len(es) - 1 else [])
    return out + b'\0', notes, shown
class Info:
    """what the layout must know about other rows"""
    def __init__(s, rows): s.by = {t: r for r in rows for t in [r['id']] + r['same']}
    def colour(s, e): return 0
    def callw_for(s, e):
        def f(p):
            if p >= 0xFC:                       # chosen by the game: Repair's lines name one of three items
                return max(sum(WIDTH[c] for c in s.by[i]['en']) for i in ('5C12', '5C13', '5C14')) if p == 0xFF and e['id'][:2] == '5C' and '5C14' in s.by else 0
            r = s.by.get('%s%02X' % (e['id'][:2], p)); t = (r and r['en'] or '').split(STOP)[-1].split('\n')[-1]
            if not t: return 0
            return min(LINE, sum(WIDTH.get(c, 0) for c in JTOK.sub('', t)))
        return f
    def callw(s, p): return 0
    def offset(s, e, p):
        r = s.by.get('%s%s' % (e['id'][:2], p))
        if not r or p >= 'FC': return 0
        return r['ja'].split(STOP)[-1].count('\n')
def encode(s, e=None, info=None):
    if e is not None and (s[:1] == '#' or e['id'] < '0400'): return bytes(CODE.get(c, 0x20) for c in s) + b'\0'
    return layout(s, e, info or Info([]))[0]
