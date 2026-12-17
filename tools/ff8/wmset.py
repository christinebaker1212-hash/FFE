"""World map text: WMSET.OBJ (see docs/ff8-text-engine.md, "World map").

The world map overlay (root 27, LZS) carries a table of the world map data files it reads by
LBA: TEXL, WMY, WMX, RAIL, WMSET, MUSIC5..0 (12 (lba, size) pairs; 0x8009C7C0 copies them to
globals).  WMSET.OBJ is identical on all four discs.  It is read whole to 0x800EA000 and starts
with a table of 49 u32 section offsets (the last is 0); the code reaches every section as
0x800EA000 + table[k] (0x8009C954), so sections may move.  The next fixed buffer is the music
data at 0x801E8000, so the file may grow to 0xFE000 bytes.

Two sections hold text, each as u32 offsets from the section start (count = first / 4, the
last one 0) followed by 0-terminated strings:
  13  messages: Air Station / train / blockade / draw point / vehicle guides / Obel Lake quest
  31  place labels shown when the cursor rests on a location
The text uses one code the field text does not: 0x0D xx, an item name (exe 0x80020CBC with
xx - 0x20; 0xC2 is Fuel).

Section 33 holds message templates (offset table like the text sections; read by 0x800BEC58
and 0x800BEA5C): bytes are section 13 message numbers, 0x0A 0x20..0x23 inserts argument 1..4,
0x0A 0xFF ends.  The draw point and fuel messages are built from them, so the English word
order is set there:
  0  fuel left:      [44] fuel N [45]          -> [44] N
  1  who draws:      [24][25]
  2  choice line:    [28][41] arg3 arg1 arg2
  3  found magic:    [20] magic [21]
  4  stocked:        name [26] magic N [27]     -> name [26] N [45] magic [27]
  5  (new) go to:                               -> [151] place [46]
Root 27 at 0x8009DDF8 copied the place label and appended message 46 ("<place>へ行きますか？");
it now formats template 5 instead (patched below), so the place sits inside the sentence.

usage: wmset.py extract DISC1.bin -> script/ff8/misc/wmset.json (keeps existing `en`)"""
import json, os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import disc, lzs, text, enc

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = os.path.join(ROOT, 'script', 'ff8', 'misc', 'wmset.json')
TEXT_SECTIONS = (13, 31)
NSEC = 49
LOAD, LIMIT = 0x800EA000, 0x801E8000
WMSET_SIZE = 1014520

def file_table(r27):
    """Offset of the 12 (lba, size) pairs in the decompressed root 27 (entry 4 = WMSET)."""
    for o in range(0, len(r27) - 96, 4):
        l, s = struct.unpack_from('<II', r27, o + 32)
        if s == WMSET_SIZE:
            prev = [struct.unpack_from('<II', r27, o + 8 * k) for k in range(12)]
            if all(prev[k][0] < prev[k + 1][0] for k in range(11)): return o
    raise ValueError('world map file table not found')

def sections(w):
    t = struct.unpack_from('<%dI' % NSEC, w, 0)
    assert t[-1] == 0 and t[0] == 4 * NSEC
    ends = list(t[1:-1]) + [len(w)]
    return [w[a:b] for a, b in zip(t[:-1], ends)]

PARAM = text.PARAM | {0x0D}
TEMPLATES = [bytes([44, 10, 0x21]), bytes([24, 25]), bytes([28, 41, 10, 0x22, 10, 0x20, 10, 0x21]),
             bytes([20, 10, 0x20, 21]), bytes([10, 0x20, 26, 10, 0x22, 45, 10, 0x21, 27]),
             bytes([151, 10, 0x20, 46])]
ORIG_TEMPLATES = TEMPLATES[1:4]
GOTO_AT = 0x8009DDF8 - 0x8009A000          # in the decompressed root 27
GOTO_OLD = bytes.fromhex('212000022128200202001124d21e010c346fd1ac21200002cbf9020c2e000524')

def strings(sec):
    n = struct.unpack_from('<I', sec, 0)[0] // 4
    offs = struct.unpack_from('<%dI' % n, sec, 0)
    out = []
    for o in offs[:-1]:
        out.append(bytes(sec[o:sec.index(b'\0', o)]))
    assert offs[-1] == 0
    return out

def load(D):
    r27 = lzs.decompress(D.root_file(27))
    o = file_table(r27)
    l, s = struct.unpack_from('<II', r27, o + 32)
    return r27, o, D.get(l, s)

def extract(path):
    D = disc.FF8Disc(path)
    _, _, w = load(D)
    secs = sections(w)
    old = {}
    if os.path.exists(OUT):
        old = {r['id']: r for r in json.load(open(OUT, encoding='utf-8'))}
    rows = []
    for s in TEXT_SECTIONS:
        for k, b in enumerate(strings(secs[s])):
            rid = '%d:%d' % (s, k)
            r = {'id': rid, 'ja': text.decode(b, param=PARAM), 'en': old.get(rid, {}).get('en', '')}
            for key in ('keep', 'note'):
                if key in old.get(rid, {}): r[key] = old[rid][key]
            rows.append(r)
    for rid, r in old.items():
        if r.get('new') and rid not in {x['id'] for x in rows}: rows.append(r)
    json.dump(rows, open(OUT, 'w', encoding='utf-8'), ensure_ascii=False, indent=1)
    print(len(rows), 'rows ->', OUT)

def text_section(strs):
    n = len(strs) + 1
    blob = bytearray(); where = {}
    for s in strs:
        if s not in where: where[s] = len(blob); blob += s + b'\0'
    head = 4 * n
    out = struct.pack('<%dI' % n, *([head + where[s] for s in strs] + [0])) + blob
    return out + bytes(-len(out) % 4)

def templates(sec):
    n = struct.unpack_from('<I', sec, 0)[0] // 4
    offs = struct.unpack_from('<%dI' % n, sec, 0)
    return [bytes(sec[o:sec.index(b'\x0a\xff', o)]) for o in offs[:-1]]

def template_section(ts):
    n = len(ts) + 1
    offs = []; p = 4 * n; blob = b''
    for t in ts: offs.append(p); blob += t + b'\x0a\xff'; p += len(t) + 2
    out = struct.pack('<%dI' % n, *(offs + [0])) + blob
    return out + bytes(-len(out) % 4)

def build(w, rows):
    secs = sections(w)
    byid = {r['id']: r for r in rows}
    for s in TEXT_SECTIONS:
        new = []
        old = strings(secs[s])
        k = 0
        while k < len(old) or '%d:%d' % (s, k) in byid:
            r = byid.get('%d:%d' % (s, k))
            b = old[k] if k < len(old) else b''
            new.append(b if r is None or r.get('keep') or not r.get('en') else enc.encode(r['en']))
            k += 1
        secs[s] = text_section(new)
    assert templates(secs[33])[1:4] == ORIG_TEMPLATES, 'template section changed'
    assert len(strings(secs[13])) == 152, 'message 151 (template 5) missing'
    secs[33] = template_section(TEMPLATES)
    offs = []; p = 4 * NSEC
    for x in secs: offs.append(p); p += len(x)
    out = struct.pack('<%dI' % NSEC, *(offs + [0])) + b''.join(secs)
    if LOAD + len(out) > LIMIT:
        raise ValueError('WMSET %d bytes overruns 0x%08X' % (len(out), LIMIT))
    return out

def apply(b):
    """Rebuild WMSET; it is stored as a builder 'w' entry and root 27's table is repointed
    after placement (see build.py)."""
    D = b.D
    r27, o, w = load(D)
    rows = json.load(open(OUT, encoding='utf-8'))
    nw = build(w, rows)
    r27 = bytearray(r27)
    assert bytes(r27[GOTO_AT:GOTO_AT + 32]) == GOTO_OLD, 'root 27 code differs'
    import asm
    code = [asm.addiu('v0', 'zero', 2), asm.sw('v0', 28468, 'a2'), asm.addu('a2', 's1', 'zero'),
            asm.addu('a0', 's0', 'zero'), asm.addiu('a1', 'zero', 5), asm.jal(0x800BEC58),
            asm.addu('a3', 'zero', 'zero'), asm.addiu('s1', 'zero', 2)]
    r27[GOTO_AT:GOTO_AT + 32] = struct.pack('<8I', *code)
    b.wmset = (r27, o, nw)

if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(sys.argv[2])
