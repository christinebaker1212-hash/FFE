"""FF8 battle text: monster files (c0m) from the battle file table in root entry 26.

Each monster file starts with a section count (11) and u32 section offsets.
Section 7 (index 6) begins with the monster's name (24-byte field, 0-terminated).
Section 8 (index 7, AI) starts with 4 u32s: count, AI offset, text-offset-list offset,
text offset; the text offsets are u16 relative to the text start, strings 0-terminated.

Rows in script/ff8/battle/monsters.json: id = monster * 100 + k, k = 0 is the name,
k >= 1 the battle texts.  The battle files are identical on all four discs.

usage: battle.py extract DISC.bin"""
import json, os, struct, sys
sys.path.insert(0, os.path.dirname(__file__))
import disc, text

ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
OUT = os.path.join(ROOT, 'script', 'ff8', 'battle')
FIRST, LAST = 167, 310          # monster files in the battle table
NAME_BYTES = 24
NAME_MAX = 128                  # battle target-list width (px)
# texts shown by AI opcode 0x18: a fixed-width box at the top of the screen, and a line wider than
# 145 px is not drawn at all (the box stays empty).  Opcode lengths traced from the interpreter
# (root 26, jump table 0x8009AF90); 0x18 is used only by these monsters.
TOP_TEXT = {9208, 9209, 9210, 9211, 11302, 11701, 11702, 11703, 11704, 11705,
            13201, 13202, 13203, 13204, 13205, 13406}
TOP_TEXT_MAX = 145

def table(d):
    r = d.root_file(26)
    o, n = disc.longest_table(r, d.img_lba, d.img_lba + d.img_size // 2048)
    return [struct.unpack_from('<II', r, o + 8 * i) for i in range(n)]

def sections(x):
    n = struct.unpack_from('<I', x, 0)[0]
    offs = list(struct.unpack_from('<%dI' % n, x, 4)) + [len(x)]
    return [(offs[k], offs[k + 1]) for k in range(n)]

def texts(s8):
    """(text-offset-list position, text start, [raw strings])."""
    if len(s8) < 16: return None
    _, _, b, c = struct.unpack_from('<4I', s8, 0)
    if not b <= c <= len(s8): return None
    m = (c - b) // 2
    out = []
    for t in struct.unpack_from('<%dH' % m, s8, b):
        e = s8.find(b'\0', c + t)
        out.append(s8[c + t:e])
    return b, c, out

def extract(binp):
    d = disc.FF8Disc(binp)
    tab = table(d); rows = []
    for i in range(FIRST, LAST + 1):
        x = d.get(*tab[i]); sec = sections(x)
        if len(sec) != 11: continue
        a, b = sec[6]
        rows.append({'id': (i - FIRST) * 100, 'file': i, 'kind': 'name',
                     'ja': text.decode(x[a:a + NAME_BYTES].split(b'\0')[0]), 'en': '', 'bytes': NAME_BYTES - 1, 'max': NAME_MAX})
        a, b = sec[7]; t = texts(x[a:b])
        for k, s in enumerate(t[2] if t else []):
            rows.append({'id': (i - FIRST) * 100 + k + 1, 'file': i, 'kind': 'text', 'ja': text.decode(s), 'en': ''})
            if rows[-1]['id'] in TOP_TEXT: rows[-1]['max'] = TOP_TEXT_MAX
    os.makedirs(OUT, exist_ok=True)
    p = os.path.join(OUT, 'monsters.json')
    if os.path.exists(p):
        old = {r['id']: r for r in json.load(open(p, encoding='utf-8'))}
        for r in rows:
            o = old.get(r['id'])
            if o and o['ja'] == r['ja']: r['en'] = o['en']
    json.dump(rows, open(p, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(len(rows), 'rows')

if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(sys.argv[2])
