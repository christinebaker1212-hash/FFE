"""Decode FF8 (Japan) message bytes to text with FFE tokens.
0x00 end, 0x01 {01} new page, 0x02 newline, 0x03-0x06/0x09/0x0A/0x0C/0x0E xx -> {XX:YY}, 0x0B xx yy -> {0B:XX:YY},
0x19-0x1B xx kanji pages, 0x1C xx per-field kanji (from a map, else 〓)."""
import os, sys
sys.path.insert(0, os.path.dirname(__file__))
from table import TABLE

PARAM = {0x03, 0x04, 0x05, 0x06, 0x09, 0x0A, 0x0C, 0x0E}   # 0x0A: battle/menu variable, 0x0C: G.F. name
PARAM2 = {0x0B}                                     # menu: 2-byte parameter (Information link)
# SeeD written tests: 0x0B takes one byte (answer / choice marker)
SEED_PARAM, SEED_PARAM2 = PARAM | {0x0B}, set()

def decode(s, xmap=None, param=PARAM, param2=PARAM2):
    out = []; i = 0
    while i < len(s):
        b = s[i]
        if b == 0x02: out.append('\n'); i += 1
        elif b in param and i + 1 < len(s): out.append('{%02X:%02X}' % (b, s[i + 1])); i += 2
        elif b in param2 and i + 2 < len(s): out.append('{%02X:%02X:%02X}' % (b, s[i + 1], s[i + 2])); i += 3
        elif 0x19 <= b <= 0x1B and i + 1 < len(s):
            out.append(TABLE.get((b, s[i + 1]), '{%02X:%02X}' % (b, s[i + 1]))); i += 2
        elif b == 0x1C and i + 1 < len(s):
            k = '%02X' % s[i + 1]
            out.append((xmap or {}).get(k) or '〓'); i += 2
        elif b < 0x20: out.append('{%02X}' % b); i += 1
        else: out.append(TABLE[(b,)]); i += 1
    return ''.join(out)

def field_kanji_codes(msgs):
    """The 0x1C codes a field's messages use, in order of first use."""
    seen = []
    for s in msgs:
        i = 0
        while i < len(s):
            b = s[i]
            if b == 0x1C and i + 1 < len(s):
                if s[i + 1] not in seen: seen.append(s[i + 1])
                i += 2
            elif (0x19 <= b <= 0x1B or b in PARAM) and i + 1 < len(s): i += 2
            else: i += 1
    return seen
