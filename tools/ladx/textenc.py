"""English dialogue: tokens -> engine bytes, with the width / line / page checks.

`en` uses the tokens of `ja`: `\\n` line, `{PAGE}`, `{NAME}`, `{END}`, `{ASK}`, arrows, `{ICON:xx}`;
in addition `{X:n}` moves to pixel n of the line, and `{1}` and `{2}` stand before the two answers of a choice."""
import re
import font
DOT = font.DOT; FONT = font            # build.py puts font_ex here for the EX version
def width(c): return FONT.width(c)
WIDTH = 128; MAXLINES = 3           # a third line ends one pixel earlier: the arrow of a full page reaches in there
ARROWS = {'{UP}': 1, '{DOWN}': 2, '{LEFT}': 3, '{RIGHT}': 4}
TOK = re.compile(r'\{[^}]*\}|.', re.S)
SPACE = 3
NAMEW = 5 * 7                       # widest name: five cells of a wide letter
def toks(s): return TOK.findall(s.replace('...', DOT * 3))
def tw(t):
    if t in ARROWS or t.startswith('{ICON'): return 9
    if t == '{NAME}': return NAMEW
    if t == '\x07': return SPACE - 1
    return width(t)
def linew(l):
    x = 0
    for t in toks(l): x = int(t[3:-1]) if t.startswith('{X:') else x + tw(t)
    return x - (1 if l else 0)
def pages(s):
    """[(lines, end)] - an empty last page means the text ends when the page before is full"""
    m = re.fullmatch(r'(.*)(\{END\}|\{ASK\})', s, re.S); assert m, 'no end token: ' + s
    p = [x.split('\n') for x in m[1].split('{PAGE}')]
    if len(p) > 1 and p[-1] == ['']: p.pop()
    return p, m[2]
def japages(s):
    """cells used on each page of the Japanese (32 = full)"""
    p, end = pages(s); out = []
    for n, l in enumerate(p):
        def cells(x): return sum(5 if t == '{NAME}' else 1 for t in TOK.findall(x))
        last = n == len(p) - 1 and not re.search(r'\{PAGE\}\{(END|ASK)\}$', s)
        out.append(32 if not last else 16 * (len(l) - 1) + cells(l[-1]))
    return out, end
def ask(line):
    """x of the two answers: the Japanese columns when they fit"""
    m = re.fullmatch(r'\{1\}(.*)\{2\}(.*)', line); assert m, 'choice line: ' + line
    a, b = linew(m[1]), linew(m[2]); x, y = 32, 72
    if y + b > WIDTH - 1: y = WIDTH - 1 - b
    if x + a + 12 > y: x = y - 12 - a
    assert x >= 10, 'answers too wide: ' + line
    return m[1], m[2], x, y
def frames(cells, first):
    """typing time of the Japanese page: two frames a cell, and the scroll in the middle of a later page"""
    return min(255, max(1, 2 * cells - 1 + (SCROLL if not first and cells > 16 else 0)))
SCROLL = 10
def enc_line(l):
    out = b''; g = 0
    for t in toks(l):
        if t in ' \x07': out += t.encode()
        elif t == '{NAME}': out += b'\x05'; g += 5
        elif t.startswith('{X:'): out += bytes([6, int(t[3:-1])])
        elif t in ARROWS: out += bytes([ARROWS[t]]); g += 1
        elif t.startswith('{ICON:'): out += bytes([0x80 + int(t[6:8], 16) - 0xD6]); g += 1
        else:
            assert t in FONT.GLYPH, 'no glyph for %r in %r' % (t, l); out += t.encode(); g += 1
    return out, g
def squeeze(l, most):
    """EX: a line that is a little too wide gets some of its spaces one pixel narrower (code 7), the last ones first"""
    if FONT is font: return l
    m = re.fullmatch(r'\{X:(\d+)\}([^{]*)', l)       # placed lines: centred or flush right in the DX letters, so here too
    if m and int(m[1]):
        x = int(m[1]); w = sum(font.width(t) for t in toks(m[2])) - 1; d = linew(m[2]) - w; right = 128 - x - w
        if abs(right - x) <= 2: l = '{X:%d}%s' % (max(0, x - (d + 1) // 2), m[2])
        elif right <= 2: l = '{X:%d}%s' % (max(0, x - d), m[2])
    n = linew(l) - most; s = [i for i, c in enumerate(l) if c == ' ' and '{' not in l[l.rfind('}', 0, i) + 1:i]]
    if n <= 0 or n > len(s): return l
    step = len(s) / n; pick = {s[int(k * step)] for k in range(n)}; assert len(pick) == n
    return ''.join('\x07' if i in pick else c for i, c in enumerate(l))
def encode(en, ja, check=True):
    P, end = pages(en); J, jend = japages(ja); err = []
    if end != jend: err.append('end token differs')
    if len(P) != len(J): err.append('%d pages, Japanese %d' % (len(P), len(J)))
    out = b''; prev = 0
    for n, lines in enumerate(P):
        if len(lines) > MAXLINES: err.append('page %d: %d lines' % (n + 1, len(lines)))
        cells = J[n] if n < len(J) else 32
        last = n == len(P) - 1; body = b''; glyphs = 0; tail = b''
        for k, l in enumerate(lines):
            if k: body += b'\n'
            if last and end == '{ASK}' and k == len(lines) - 1:
                a, b, x, y = ask(l)
                e1, g1 = enc_line(a); e2, g2 = enc_line(b)
                body += bytes([6, x]) + e1 + bytes([6, y]) + e2; glyphs += g1 + g2; tail = bytes([x + 16, y + 16])
            else:
                l = squeeze(l, WIDTH - (k == 2))
                if linew(l) > WIDTH - (k == 2): err.append('page %d line %d: %d px: %s' % (n + 1, k + 1, linew(l), l))
                e, g = enc_line(l); body += e; glyphs += g
        layout, turn = len(lines), 5
        if n and len(lines) == 1: layout = 4; turn = 3 if prev == 3 else 2
        prev = len(lines)
        out += bytes([layout | turn << 4, glyphs + len(lines), frames(cells, n == 0), max(1, cells)]) + body
        out += (b'\x0E' + tail if end == '{ASK}' else b'\x0F') if last else b'\x0C'
    if check and err: raise ValueError('; '.join(err))
    return (out, err) if not check else out
def words(l): return re.findall(r'[^ -]*-+|[^ ]+| +', l)
def wrap(par, w=WIDTH):
    """greedy wrap at spaces and after hyphens"""
    if '{X:' in par: return [par]
    lines = []; cur = ''
    for x in words(par):
        if cur and linew((cur + x).rstrip()) > w: lines.append(cur.rstrip()); cur = '' if x.isspace() else x
        else: cur += x
    return lines + [cur.rstrip()]
def fit(par):
    """fewest lines, then the most even ones"""
    n = len(wrap(par)); w = WIDTH
    if n == 1: return wrap(par)
    while w > 40 and len(wrap(par, w - 1)) == n: w -= 1
    return wrap(par, w)
