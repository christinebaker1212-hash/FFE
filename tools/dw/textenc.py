"""English text -> game bytes for the patched Digimon World text engine.

Text conventions in script/dw/*.json "en" fields:
  \\n          line break (0d 00)
  {CC:XX}     control code CC with argument byte XX, copied exactly from "ja"
  ○ × □ △     controller button icons (original font glyphs, kept by the engine)
  　 ０-９     12 px cells (blank / centred digit) for fixed-position layouts
  {PAGE}      start a new message page (script text only: the builder chains pages)
Everything else must be printable ASCII. Lines are measured in pixels with the
proportional font; continuation lines inside a quotation are indented by the
width of the opening quote (code 0x60), like the Japanese full-width space.
"""
import re, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import font

ICONS = {'○': b'\x82\x81', '×': b'\x82\x82', '□': b'\x82\x83', '△': b'\x82\x84',
         '　': b'\x81\x40'}          # full-width space: 12 px blank (fixed-slot layouts)
# full-width digits: drawn as the English digit centred in a 12 px cell; only for cells the
# game overwrites at a fixed x (the memory card slot number "１" -> "２")
ICONS.update({chr(0xff10 + i): bytes([0x82, 0x4f + i]) for i in range(10)})
INDENT = '`'                      # drawn blank, advance = width of '"'
TOKEN = re.compile(r'\{([0-9A-F]{2})(?::([0-9A-F]{2,6}))?\}|\{PAGE\}|\{X:(\d+)\}')

# widest expansion of each inserted value, in pixels (checked against the tables)
NAME_MAX = {0x05: 70, 0x06: 70, 0x07: 110, 0x08: 120, 0x09: 120, 0x11: 120, 0x12: 120}   # 05 player name, 06 partner name
DIGITS = {0x04: 3, 0x0A: 6, 0x0B: 4, 0x10: 5, 0x13: 3, 0x14: 3, 0x15: 3}
DIGIT_W = 6


def char_w(c):
    if c in ICONS:
        return 12
    if c == INDENT:
        return font.ADV['"']
    return font.ADV[c]


def split_units(line):
    """Split a line into ('t', text) / ('k', code, argbytes) units."""
    out = []; p = 0
    for m in TOKEN.finditer(line):
        if m.start() > p:
            out.append(('t', line[p:m.start()]))
        if m.group(0) == '{PAGE}':
            out.append(('page',))
        elif m.group(3):
            out.append(('x', int(m.group(3))))
        else:
            out.append(('k', int(m.group(1), 16), bytes.fromhex(m.group(2) or '')))
        p = m.end()
    if p < len(line):
        out.append(('t', line[p:]))
    return out


def unit_w(u):
    if u[0] == 't':
        return sum(char_w(c) for c in u[1])
    if u[0] == 'k':
        k = u[1]
        if k in DIGITS:
            return DIGITS[k] * DIGIT_W
        if k in NAME_MAX:
            return NAME_MAX[k]
        if k == 0x0F:
            return 6
    return 0


def line_w(line):
    x = 0
    for u in split_units(line):
        x = max(x, u[1]) if u[0] == 'x' else x + unit_w(u)
    return x


def pad(n):
    """Filler bytes for exactly n blank pixels."""
    out = ''
    for ch, w in (('_', 6), (' ', 3), ('}', 2), ('{', 1)):
        k, n = divmod(n, w)
        out += ch * k
    return out.encode()


def add_indents(lines):
    """Continuation lines inside an open quotation start with the quote-width indent."""
    res = []; inq = False
    for ln in lines:
        body = ln.lstrip(INDENT)
        res.append(INDENT + body if (inq and body and not body.startswith('"')) else body)
        if TOKEN.sub('', body).count('"') % 2:
            inq = not inq
    return res


def wrap(text, limit):
    """Wrap each \\n-separated line to `limit` pixels at spaces (indent included)."""
    ind = char_w(INDENT)
    lines = []
    for para in text.split('\n'):
        cur = ''
        for w in para.split(' '):
            cand = w if cur == '' else cur + ' ' + w
            if cur and line_w(cand) + ind > limit:
                lines.append(cur); cur = w
            else:
                cur = cand
        lines.append(cur)
    return '\n'.join(add_indents(lines))


def encode_line(line):
    b = bytearray(); x = 0; tight = False
    for u in split_units(line):
        if u[0] == 'x':
            if u[1] < x:
                raise ValueError('text before {X:%d} is %dpx wide: %r' % (u[1], x, line))
            b += pad(u[1] - x); x = u[1]
            continue
        x += unit_w(u)
        if u[0] == 'k' and u[1] in (0x02, 0x1E):
            tight = u[1] == 0x02          # drawstr: ASCII advance - 1 while on
        if tight and u[0] == 't':
            x -= sum(1 for c in u[1] if c not in ICONS and c != ' ')
        if u[0] == 't':
            for c in u[1]:
                if c in ICONS:
                    b += ICONS[c]
                else:
                    o = ord(c)
                    if not (0x20 <= o < 0x7f):
                        raise ValueError('bad char %r in %r' % (c, line))
                    b.append(o)
        elif u[0] == 'k':
            b.append(u[1]); b += u[2]
    return bytes(b)


def encode_msg(text):
    """Encode one page (no {PAGE}) to message bytes ending 0d 00 00 00."""
    lines = text.split('\n')
    return b''.join(encode_line(l) + b'\x0d\x00' for l in lines) + b'\x00\x00'


def check_lines(text, limit, maxbytes=60):
    probs = []
    for l in text.split('\n'):
        w = line_w(l)
        if w > limit:
            probs.append('line %dpx > %d: %r' % (w, limit, l))
        if len(encode_line(l)) > maxbytes:
            probs.append('line %d bytes: %r' % (len(encode_line(l)), l))
    return probs
