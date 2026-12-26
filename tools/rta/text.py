"""English text for the build: reads script/rta/en/*.txt, lays out messages, turns text into engine bytes."""
import os, re, json, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.join(HERE, '../..'); S = os.path.join(ROOT, 'script/rta')
sys.path.insert(0, HERE)
from font_en import N, C, width
KIND = {'B': 'keyword', 'C': 'class', 'D': 'item', 'E': 'skill', 'F': 'monster', '10': 'map'}
SYM = str.maketrans({'♥': '{', '♪': '|', '♠': '}'})

def load(name):
    out = {}
    p = os.path.join(S, 'en', name + '.txt')
    if not os.path.exists(p): return out
    for l in open(p, encoding='utf-8'):
        l = l.rstrip('\n')
        if not l or l[0] == '#': continue
        k, _, t = l.partition(' '); assert k not in out, (name, k); out[k] = t
    return out
def rows(name): return json.load(open(os.path.join(S, name + '.json'), encoding='utf-8'))
def key(i): return i[3:8] if i.startswith('msg') else i.replace(':', '')

TOK = re.compile(r'\{([+*]?)(B|C|D|E|F|10)(\d+)\}')
def plain(t, names):
    """text with the names filled in, for measuring"""
    def f(m):
        s = names[(m.group(2), int(m.group(3)))]
        return s.upper() if m.group(1) == '*' else s[0].upper() + s[1:] if m.group(1) == '+' else s
    return re.sub(r'\^(<\d+>)?', '', TOK.sub(f, t)).translate(SYM)
def tobytes(t):
    if t[0:1] == '@':                               # pattern: @1.. other piece, @L last piece, @n @m @o numbers
        out = bytearray(b'\5'); i = 1
        while i < len(t):
            c = t[i]; i += 1
            if c == '@':
                k = t[i]; i += 1
                out += {'n': b'\7', 'm': b'\x08', 'o': b'\x09', '+': b'\2'}.get(k) or b'\6' + k.encode()
            else: assert c in N, (c, t); out += c.encode()
        return bytes(out)
    out = bytearray(); i = 0; t = t.translate(SYM) if '{' not in t else t
    while i < len(t):
        m = TOK.match(t, i)
        if m:
            if m.group(1): out.append(2 if m.group(1) == '+' else 3)
            out += bytes([int(m.group(2), 16), int(m.group(3))]); i = m.end(); continue
        if t[i] == '^':                             # ^ centred in 128 pixels, ^<20> in 20 cells
            m = re.compile(r'\^(?:<(\d+)>)?').match(t, i); out += bytes([4, int(m.group(1) or 16)]); i = m.end(); continue
        c = t[i]; i += 1
        if t[i - 1:i + 1] == '`s': out.append(0x16); i += 1; continue      # plural s: not drawn after the number 1
        if c == '`':                                # `5 = column 5; ` alone = condensed letters from here on
            if t[i:i + 1].isdigit(): out += bytes([0x13, int(t[i])]); i += 1
            else: out.append(0x14)
            continue
        c = {'♥': '{', '♪': '|', '♠': '}'}.get(c, c)
        assert c == '\n' or (c in N and ord(c) < 128), (c, t)
        out += c.encode()
    return bytes(out)
def strip(ts, cells):
    """fields at fixed columns: 13 column, 14 / 15 condensed / normal letters"""
    out = b''; col = 0
    for t, n in zip(ts, cells):
        if col: out += bytes([0x13, col])
        out += (b'\x14' if width(t, N) - 1 > 8 * n else b'\x15') + tobytes(t); col += n
    return out
W = 128
def fits(t, names, w=W): return width(plain(t, names), C) - 1 <= w
def nice(t, names, w=W): return width(plain(t, names), N) - 1 <= w
def wrap(t, names, w=W, ok=fits):
    out = []; cur = ''
    for x in t.split(' '):
        n = cur + ' ' + x if cur else x
        if cur and not ok(n, names, w): out.append(cur); cur = x
        else: cur = n
    return out + [cur]
def message(k, t, names, err, maxlines=8, perpage=2, w=W):
    """pages '|', forced breaks '\\' -> lines; rewraps a page only when a line is too wide"""
    lines = []
    pages = t.split('|')
    for i, p in enumerate(pages):
        ls = p.split('\\')
        if any(not fits(x, names, w) for x in ls) or len(ls) == 1 and not nice(p, names, w):
            j = ' '.join(x for x in ls if x); ls = wrap(j, names, w, nice)
            if len(ls) > perpage: ls = wrap(j, names, w)
        if len(ls) > perpage or any(not fits(x, names, w) for x in ls):
            err.append((k, i, [(x, width(plain(x, names), C)) for x in ls]))
        if i < len(pages) - 1: ls += [''] * (perpage - len(ls))
        lines += ls
    if len(lines) > maxlines: err.append((k, 'lines', len(lines)))
    return '\n'.join(lines)
