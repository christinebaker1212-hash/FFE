"""FF8 Libra (Scan) descriptions.

The text is not in the monster files: it sits at the end of the Libra spell-effect overlays,
battle files 807 (the spell) and 835 (a second copy of the same effect code), which are
LZS-compressed and decompressed to 0x801A0000 when the effect starts.  The overlay's
function at 0x801AA058 (807) takes the description index from the target's battle entry
(+203) and returns base + u16 table[index]; the table (160 entries) is directly followed by
the base, and the strings run to the end of the file.  The overlay's own variables start
0x14 bytes after the file end (0x801DA50C..0x801DDD50 in 807), so the English, which does not
fit the old space, spills to SPILL (0x801E0000); everything from the file end up to 0x801FE000
is zero while the effect runs (checked in RAM during a Libra cast), and the u16 offsets reach
up to base + 0xFFFF.  The file grows by the zero gap + the spilled strings; the loader streams
the compressed file through a CD buffer at 0x80087210 and decompresses to 0x801A0000, so a
larger file does not overwrite its own input.

The Libra screen draws the name and the description in engine text windows set up at
0x801A887C (807): name (170, 30, 136 x 28), description (170, 52, 136 x 128), i.e. 120 px of
text and 7 lines of 16 px; a longer text scrolls up and loses its first lines.  Both windows are
widened to WIN_W (to the screen edge: 134 px of text) and the description is made WIN_H tall
(8 lines, the last ending above the info line of the window at (16, 180, 296 x 28)).

Rows in script/ff8/battle/libra.json: id = description index, ja, en (already wrapped, as the
window does not wrap: at most LINE_MAX px per line and MAX_LINES lines).

usage: libra.py extract DISC.bin"""
import json, os, struct, sys
sys.path.insert(0, os.path.dirname(__file__))
import disc, enc, lzs, text

ROOT = os.path.join(os.path.dirname(__file__), '..', '..')
PATH = os.path.join(ROOT, 'script', 'ff8', 'battle', 'libra.json')
FILES = (807, 835)
LOAD = 0x801A0000
SPILL = 0x801E0000
WIN_W, WIN_H = 150, 144
LINE_MAX = WIN_W - 16
MAX_LINES = (WIN_H - 16) // 16

# addiu sp,-24; lui v0,T; addiu v0,T; andi a0,0xff; sll a0,1; addu a0,v0; lui a1,B; sw ra;
# lhu a0,0(a0); jal; addiu a1,B
SIG = [(0xFFFFFFFF, 0x27BDFFE8), (0xFFFF0000, 0x3C020000), (0xFFFF0000, 0x24420000),
       (0xFFFFFFFF, 0x308400FF), (0xFFFFFFFF, 0x00042040), (0xFFFFFFFF, 0x00822021),
       (0xFFFF0000, 0x3C050000), (0xFFFFFFFF, 0xAFBF0010), (0xFFFFFFFF, 0x94840000),
       (0xFC000000, 0x0C000000), (0xFFFF0000, 0x24A50000)]

# addiu s1,zero,170; addiu v0,zero,30; addiu s0,zero,136  (window x, name y, window w)
WIN_SIG = (0x241100AA, 0x2402001E, 0x24100088)
# addiu v0,zero,52; sh v0,18(sp); addiu v0,zero,128     (description y, h)
DESC_SIG = (0x24020034, 0xA7A20012, 0x24020080)

def find(x, words, start=0, end=None):
    pat = b''.join(struct.pack('<I', w) for w in words)
    hits = []; i = x.find(pat, start, end)
    while i >= 0:
        if i % 4 == 0: hits.append(i)
        i = x.find(pat, i + 4, end)
    assert len(hits) == 1, hits
    return hits[0]

def patch_windows(out):
    i = find(out, WIN_SIG)
    struct.pack_into('<I', out, i + 8, 0x24100000 | WIN_W)
    j = find(out, DESC_SIG, i, i + 0x80)
    struct.pack_into('<I', out, j + 8, 0x24020000 | WIN_H)

def s16(v): return v - 0x10000 if v & 0x8000 else v

def locate(x):
    """(table offset, base offset, count) in a decompressed overlay."""
    n = len(x) // 4
    w = struct.unpack_from('<%dI' % n, x)
    hits = [i for i in range(n - len(SIG)) if all(w[i + k] & m == v for k, (m, v) in enumerate(SIG))]
    assert len(hits) == 1, hits
    i = hits[0]
    t = ((w[i + 1] & 0xFFFF) << 16) + s16(w[i + 2] & 0xFFFF) - LOAD
    b = ((w[i + 6] & 0xFFFF) << 16) + s16(w[i + 10] & 0xFFFF) - LOAD
    return t, b, (b - t) // 2

def strings(x):
    t, b, n = locate(x)
    offs = struct.unpack_from('<%dH' % n, x, t)
    return [x[b + o:x.index(b'\0', b + o)] for o in offs]

def table(d):
    r = d.root_file(26)
    o, n = disc.longest_table(r, d.img_lba, d.img_lba + d.img_size // 2048)
    return [struct.unpack_from('<II', r, o + 8 * i) for i in range(n)]

def extract(binp):
    d = disc.FF8Disc(binp)
    tab = table(d)
    ss = [strings(lzs.decompress(d.get(*tab[f]))) for f in FILES]
    assert all(s == ss[0] for s in ss)
    rows = [{'id': i, 'ja': text.decode(s), 'en': ''} for i, s in enumerate(ss[0])]
    if os.path.exists(PATH):
        old = {r['id']: r for r in json.load(open(PATH, encoding='utf-8'))}
        for r in rows:
            o = old.get(r['id'])
            if o and o['ja'] == r['ja']: r['en'] = o['en']
    json.dump(rows, open(PATH, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(len(rows), 'rows')

def check(rows):
    """Lines wider than LINE_MAX px or more than MAX_LINES lines (Griever's slot counted as 'Griever')."""
    import re, tr
    _, ew = tr.widths()
    names = dict(tr.NAMES); names['{03:50}'] = 'Griever'
    errs = []
    for r in rows:
        ls = r['en'].split('\n')
        if len(ls) > MAX_LINES: errs.append('%d: %d lines' % (r['id'], len(ls)))
        for l in ls:
            w = sum(ew.get(c, 8) for c in re.sub(r'\{03:..\}', lambda m: names.get(m.group(0), 'Squall'), l))
            if w > LINE_MAX: errs.append('%d: %d px: %s' % (r['id'], w, l))
    return errs

def build(x, rows):
    """The overlay with the English descriptions (x decompressed)."""
    t, b, n = locate(x)
    old = strings(x)
    assert len(rows) == n
    errs = check(rows)
    if errs: raise ValueError('Libra text: ' + '; '.join(errs))
    for r, s in zip(rows, old): assert text.decode(s) == r['ja'], r['id']
    enc_ = [enc.encode(r['en']) if r.get('en') else s for r, s in zip(rows, old)]
    room_a = len(x) - b                   # the old string area, up to the file end
    spill = SPILL - LOAD
    room_c = b + 0x10000 - spill          # u16 reach from the base
    a = bytearray(); c = bytearray(); where = {}
    for s in sorted(set(enc_), key=lambda s: (-len(s), s)):
        i = a.find(s + b'\0')
        if i >= 0: where[s] = i; continue
        i = c.find(s + b'\0')
        if i >= 0: where[s] = spill - b + i; continue
        if len(a) + len(s) + 1 <= room_a: where[s] = len(a); a += s + b'\0'
        else: where[s] = spill - b + len(c); c += s + b'\0'
    if len(c) > room_c: raise ValueError('Libra text %d bytes over' % (len(c) - room_c))
    out = bytearray(x[:b]) + a
    out += bytes(len(x) - len(out))
    if c:
        out += bytes(spill - len(out)) + c
        out += bytes(-len(out) % 4)
    for k, e in enumerate(enc_): struct.pack_into('<H', out, t + 2 * k, where[e])
    patch_windows(out)
    return bytes(out)

def apply(b):
    p = PATH
    if not os.path.exists(p): return
    rows = json.load(open(p, encoding='utf-8'))
    for f in FILES:
        raw = b.D.get(*b.btab[f])
        x = lzs.decompress(raw)
        nx = build(x, rows)
        if nx != x:
            b.new[('b', f)] = lzs.compress_best(nx)
            b.notes.append('Libra: file %d %d -> %d bytes' % (f, len(x), len(nx)))

if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(sys.argv[2])
