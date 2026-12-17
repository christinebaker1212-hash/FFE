"""Encode translated script text into FF8 (Japan) bytes for insertion.

English letters, digits and punctuation go through font_en (the English system font).
Other characters (signs and symbols the Japanese line already had: ■ □ ▼ ◎ → ...) keep their
Japanese code: the main table (single byte or 0x19-0x1B page) or, in a field, the field's own
0x1C bank (script/ff8/field_kanji.json).  Rows marked `keep` are re-encoded from `ja`."""
import json, os, re, sys
sys.path.insert(0, os.path.dirname(__file__))
import font_en
from table import TABLE

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
INV = {}
for k, v in TABLE.items(): INV.setdefault(v, bytes(k))
_FK = None
def field_bank(field):
    global _FK
    if _FK is None:
        _FK = json.load(open(os.path.join(ROOT, 'script', 'ff8', 'field_kanji.json'), encoding='utf-8'))
    return {v: bytes([0x1C, int(k, 16)]) for k, v in _FK.get(field, {}).items()}

TOK = re.compile(r'\{([0-9A-F]{2})((?::[0-9A-F]{2}){0,2})\}')

def ja_bytes(s, bank=None):
    """Japanese script text -> bytes (for rows kept as they are)."""
    out = bytearray(); i = 0
    while i < len(s):
        m = TOK.match(s, i)
        if m:
            out.append(int(m.group(1), 16)); out += bytes(int(x, 16) for x in m.group(2).split(':')[1:])
            i = m.end(); continue
        ch = s[i]
        if ch == '\n': out.append(2)
        elif bank and ch in bank: out += bank[ch]
        else: out += INV[ch]
        i += 1
    return bytes(out)

# Straight quotes become curly ones by what stands before them.  A token is transparent for this
# when it only changes colour or timing; a page break starts afresh; a token that inserts text
# (name, number, icon, item, magic, place) counts as a word, so `{03:30}'s` and `{0E:22}"` close
# -- except `"` directly followed by a letter or digit (`{03:30}"Maybe."`: speaker then speech).
OPEN_AFTER = ' \n([“‘-—'
INSERTS = {0x03, 0x04, 0x05, 0x0A, 0x0C, 0x0D, 0x0E}

def encode(en, field=None):
    bank = field_bank(field) if field else {}
    out = bytearray(); prev = ' '; i = 0; after_insert = False
    while i < len(en):
        m = TOK.match(en, i)
        if m:
            code = int(m.group(1), 16)
            out.append(code); out += bytes(int(x, 16) for x in m.group(2).split(':')[1:])
            i = m.end()
            if code == 0x01: prev = ' '; after_insert = False
            elif code in INSERTS: prev = 'a'; after_insert = True
            continue
        ch = en[i]
        if ch == '\n': out.append(2); prev = ' '; after_insert = False
        else:
            c = ch
            if c == '"':
                nxt = en[i + 1:i + 2]
                c = '“' if prev in OPEN_AFTER or (after_insert and nxt.isalnum()) else '”'
            elif c == "'": c = '‘' if prev in OPEN_AFTER else '’'
            after_insert = False
            if c in font_en.CODE: out.append(font_en.CODE[c])
            elif ch in bank: out += bank[ch]
            elif ch in INV and len(INV[ch]) == 2: out += INV[ch]
            elif ch in INV: out += INV[ch]
            else: raise KeyError('no code for %r' % ch)
            prev = c
        i += 1
    return bytes(out)

def row_bytes(r, field=None):
    if r.get('keep') or not r.get('en'):
        return ja_bytes(r['ja'], field_bank(field) if field else None)
    return encode(r['en'], field)
