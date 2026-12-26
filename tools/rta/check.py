"""Checks of a finished build.
usage: check.py jp.gba en.gba patch.bps sym.json [--merge]
--merge copies the English of script/rta/en/*.txt into the "en" fields of script/rta/*.json (for reading the script side by side)."""
import sys, os, json, re, struct, hashlib
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(HERE, '..'))
from text import load, rows, key, S
from table import MAP
import extract_rom, extract_games as G
class Strings:
    """the table of English strings in the built ROM; its place comes from sym.json, which build.py leaves in its work folder"""
    def __init__(s, R, sym):
        o, s.d = sym['STR_OFF'] - 0x08000000, sym['STR_DATA'] - 0x08000000; s.n = (s.d - o) // 4; s.R = R; s.off = struct.unpack_from('<%dI' % s.n, R, o)
        s.n = next((i for i in range(1, s.n) if s.off[i] <= s.off[i - 1]), s.n); s.off = s.off[:s.n]
    def all(s):
        for o in s.off: yield s.R[s.d + o:s.R.index(0, s.d + o)]
JAPANESE = re.compile('[\u3041-\u3096\u30a1-\u30fa\u4e00-\u9fff]')
bad = []
def ck(name, ok, note=''):
    print(('ok    ' if ok else 'FAIL  ') + name, note)
    if not ok: bad.append(name)

jp, en = (open(p, 'rb').read() for p in sys.argv[1:3]); patch = open(sys.argv[3], 'rb').read()
ck('source is the untouched Japanese ROM', hashlib.sha1(jp).hexdigest() == extract_rom.SHA1)
import bps
ck('patch applied to the source gives the build, byte for byte', bps.apply(jp, patch) == en, hashlib.sha1(en).hexdigest())
ck('cartridge header checksum', en[0xbd] == -(sum(en[0xa0:0xbd]) + 0x19) & 255 and en[0xa0:0xbd] == jp[0xa0:0xbd])

# 1. the Japanese in script/ is the Japanese in the ROM
_, R = extract_rom.main(sys.argv[1]); old = {r['id']: r['ja'] for r in rows('rom')}
ck('rom.json: Japanese matches the ROM', {r['id']: r['ja'] for r in R} == old, '%d strings' % len(old))
E, table = {}, {}
for g in (*G.GAMES, 'samples'):
    B = jp[slice(*G.SAMPLES)] if g == 'samples' else G.lz77(jp, G.GAMES[g][0])[0]
    ck(g + '.json: Japanese matches the ROM', [(r['id'], r['ja']) for r in G.rows(B)[0]] == [(r['id'], r['ja']) for r in rows(g)], '%d strings' % len(rows(g)))

# 2. every Japanese string has become a token of an English one
T = Strings(en, json.load(open(sys.argv[4])))
def token(u):
    """u16 list -> (id, units) or None"""
    c = u[0]
    if c & 0x8000: i, n = c & 0x7fff, 1
    elif 0x860 <= c < 0x8ff: i, n = c - 0x860, 1
    elif 0x900 < c < 0xa00 and u[1] & 255 >= 0x20: i, n = ((c & 255) - 1) * 224 + (u[1] & 255) - 0x20, 2
    else: return None
    return (i, n) if i < T.n else None
txt = load('rom'); left = []; keep = []; same = {r['ja'] for r in rows('rom') if txt.get(r['id']) == '='}; inner = set()
for o, f in extract_rom.FIELDS.items():
    p = o
    for n in f: inner.add('%06x' % p) if p != o else 0; p += 2 * n
for r in rows('rom'):
    if r['id'] in inner: continue
    o = int(r['id'], 16); u = struct.unpack_from('<%dH' % (r['cells'] + 1), en, o); t = token(u)
    if t is None: (keep if txt.get(r['id']) == '=' or r['id'] not in txt and r['ja'] in same else left).append((r['id'], r['ja']))
    elif any(x not in (0xff, 0xfe, 0x8ff) for x in u[t[1]:r['cells']]): left.append((r['id'], r['ja'], 'remains'))
ck('ROM strings: all English', not left, '%s; kept on purpose: %d' % (left[:4], len(keep)))
for g in (*G.GAMES, 'samples'):
    if g == 'samples': B = en[slice(*G.SAMPLES)]
    else:
        p = {'tutorial': 0x18bc8, 'jewel': 0xfeb0}[g]; a = struct.unpack_from('<I', en, p)[0] - 0x08000000; B = G.lz77(en, a)[0]
    left = []
    for r in rows(g):
        o = int(r['id'].split(':')[1], 16); b = B[o:o + r['bytes']]
        ok = b[0] == 9 and ((b[1] - 1) * 224 + b[2] - 0x20) < T.n if r['bytes'] > 2 else b[0] == 8 and b[1] >= 0x60
        if not ok or 0 in b or B[o + r['bytes']]: left.append(r['id'])
    ck(g + ': all English, record sizes unchanged', not left and len(B) == len(jp[slice(*G.SAMPLES)] if g == 'samples' else G.lz77(jp, G.GAMES[g][0])[0]), left[:4])
    ck(g + ': no 16 bytes ff in a row (would look like an erased save chip)', b'\xff' * 16 not in B)
odd = []
for t in T.all():
    i = 0
    while i < len(t):
        c = t[i]
        if c == 1: odd.append(t); i += 3; continue                      # a glyph of the Japanese font
        if c in (4, 6, 0x13) or 0x0b <= c <= 0x10: i += 2; continue     # codes with one operand
        if c > 0x7e: odd.append(t)
        i += 1
ck('English strings hold no Japanese', not odd, '%d strings %s' % (T.n, odd[:4]))

# 3. pointers: every pointer to a text of the original still points at a string start
ptr = [i for i in range(0, 0x140000, 4) if 0x080f0000 <= struct.unpack_from('<I', jp, i)[0] < 0x08140000]
moved = [hex(i) for i in ptr if en[i:i + 4] != jp[i:i + 4]]; ok = 0
starts = {int(r['id'], 16) for r in rows('rom')}
broken = []
for i in ptr:
    a = struct.unpack_from('<I', jp, i)[0] - 0x08000000
    if a not in starts: continue
    b = struct.unpack_from('<I', en, i)[0] - 0x08000000
    if '%06x' % a in dict(keep): continue
    if not 0 <= b < len(en) - 4 or token(struct.unpack_from('<2H', en, b)) is None:
        if '%06x' % a not in inner: broken.append((hex(i), hex(a)))
    else: ok += 1
ck('text pointers resolve', not broken, '%d checked, %d repointed %s' % (ok, len(moved), broken[:4]))

if '--merge' in sys.argv:
    for g in ('rom', *G.GAMES, 'samples'):
        t = load(g); rs = rows(g); by = {}
        for r in rs:
            k = key(r['id'])
            if k in t: by.setdefault((r.get('group'), r['ja']), t[k]); by.setdefault(r['ja'], t[k])
        for r in rs:
            e = t.get(key(r['id']), by.get((r.get('group'), r['ja']), by.get(r['ja'], '')))
            r['en'] = r['ja'] if e == '=' else e
        with open(os.path.join(S, g + '.json'), 'w', encoding='utf-8') as f: f.write('[\n' + ',\n'.join(json.dumps(r, ensure_ascii=False) for r in rs) + '\n]\n')
        print('merged', g, len(rs), 'rows,', sum(not r['en'] for r in rs), 'empty', [r['id'] for r in rs if not r['en']][:8])
print('%d failed' % len(bad)); sys.exit(bool(bad))
