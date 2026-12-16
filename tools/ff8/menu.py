"""FF8 (Japan) menu archive: root file 22 of every disc (identical on all four).

Text stores found by structure (offsets are inside root 22):
  * 2-level files (u16 N, N u16 offsets to string tables; table = u16 n, n u16 offsets to
    0-terminated strings, all offsets relative to their own table): 0x000000, 0x000800
    (main menu, junction, config, shop ... labels and help lines)
  * 1-level string tables (u16 n, n u16 offsets): 0x1A7000 (Weapons Monthly / weapon remodel),
    0x1A9800 (battle tutorial), 0x1AA000 (card game tutorial), 0x1AB000 (Moogle story),
    0x1AC000-0x1BB800 (SeeD written tests, 2 KB each), 0x1CF800 / 0x1D0800 (junction / G.F. tutorials)
  * Information (dictionary) records: u32 count + u32 refs at 0x1BC000, ref = chunk << 16 | offset;
    chunk bases 0x1BC800 0x1C0000 0x1C3800 0x1C7000 0x1CA000 0x1CC800.  Record = 4 x u16
    (links + a size word) then a title and a body, each 0-terminated.  {0B:hi:lo} in a body is a
    link to record (hi - 0x20) * 224 + (lo - 0x20).

usage: menu.py extract DISC.bin   -> script/ff8/menu/<name>.json  (keeps existing `en`)"""
import json, os, struct, sys
sys.path.insert(0, os.path.dirname(__file__))
import text

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = os.path.join(ROOT, 'script', 'ff8', 'menu')
MENU_ROOT = 22
FILES2 = [0x000000, 0x000800]
TABLES1 = [0x1A7000, 0x1A9800, 0x1AA000, 0x1AB000] + list(range(0x1AC000, 0x1BC000, 0x800)) + [0x1CF800, 0x1D0800]
INFO_INDEX = 0x1BC000
INFO_CHUNKS = [0x1BC800, 0x1C0000, 0x1C3800, 0x1C7000, 0x1CA000, 0x1CC800]

def cstr(r, a):
    return r[a:r.index(b'\0', a)]

def table1(r, b):
    n = struct.unpack_from('<H', r, b)[0]
    return [(i, b + o) for i, o in enumerate(struct.unpack_from('<%dH' % n, r, b + 2)) if o]

def file2(r, b):
    N = struct.unpack_from('<H', r, b)[0]
    out = []
    for k, o in enumerate(struct.unpack_from('<%dH' % N, r, b + 2)):
        if o: out += [(k * 1000 + i, a) for i, a in table1(r, b + o)]
    return out

def info_records(r):
    n = struct.unpack_from('<I', r, INFO_INDEX)[0]
    refs = struct.unpack_from('<%dI' % n, r, INFO_INDEX + 4)
    recs = []
    for i, x in enumerate(refs):
        a = INFO_CHUNKS[x >> 16] + (x & 0xFFFF)
        hdr = struct.unpack_from('<4H', r, a)
        t = cstr(r, a + 8); b = cstr(r, a + 9 + len(t))
        recs.append((i, a, hdr, t, b))
    return recs

def extract(bin_path):
    import disc, tr
    D = disc.FF8Disc(bin_path)
    r = D.root_file(MENU_ROOT)
    jw, ew = tr.widths()
    groups = {}
    for b in FILES2: groups['%06X' % b] = [(i, cstr(r, a)) for i, a in file2(r, b)]
    for b in TABLES1: groups['%06X' % b] = [(i, cstr(r, a)) for i, a in table1(r, b)]
    info = []
    for i, a, hdr, t, b in info_records(r):
        info += [(2 * i, t), (2 * i + 1, b)]
    groups['info'] = info
    os.makedirs(OUT, exist_ok=True)
    for name, items in groups.items():
        rows = []
        for i, s in items:
            ja = text.decode(s)
            mx = max([tr.line_w(l, jw, 13) for l in ja.split('\n')] + [0])
            rows.append({'id': i, 'ja': ja, 'en': '', 'max': mx})
        path = os.path.join(OUT, name + '.json')
        if os.path.exists(path):
            old = {x['id']: x['en'] for x in json.load(open(path, encoding='utf-8'))}
            for x in rows: x['en'] = old.get(x['id'], '')
        with open(path, 'w', encoding='utf-8') as fh:
            json.dump(rows, fh, ensure_ascii=False, indent=1); fh.write('\n')
    print(len(groups), 'menu text files,', sum(len(v) for v in groups.values()), 'strings')

if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(sys.argv[2])
