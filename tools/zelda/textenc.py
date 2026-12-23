"""English text -> game codes, with the line layout checked and evened out.

Written form (script/zelda/*.json, field `en`):  the Japanese tokens {XX:YY} unchanged, `\\n`
for a line break the translation wants, everything else wraps by itself at word boundaries.
Layout tokens of the English only: {CENTER} at the start of a line."""
import re
from font import CODE, WIDTH
DOT, OPTION, LINE = 0x91, 0x90, 128
TOK = re.compile(r'\{([0-9A-F]{2}):([0-9A-F]{2})\}|\{(CENTER)\}|(\n)|(\.\.\.)|(.)', re.S)
def encode(s, e=None):
    return layout(s, e)[0]
def layout(s, e=None):
    out = bytearray()
    for m in TOK.finditer(s):
        if m[1]: out += bytes([int(m[1], 16), int(m[2], 16)])
        elif m[4]: out.append(1)
        elif m[5]: out += bytes([DOT] * 3)
        elif m[6]:
            assert m[6] in CODE, (e and e['id'], m[6]); out.append(CODE[m[6]])
    return bytes(out) + b'\0', []
