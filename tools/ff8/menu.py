"""FF8 (Japan) menu archive: root file 22 of every disc (identical on all four).

Text stores found by structure (offsets are inside root 22):
  * 2-level files (u16 N, N u16 offsets to string tables; table = u16 n, n u16 offsets to
    0-terminated strings, all offsets relative to their own table): 0x000000, 0x000800
    (main menu, junction, config, shop ... labels and help lines)
  * 1-level string tables (u16 n, n u16 offsets): 0x1A7000 (Weapons Monthly / weapon remodel),
    0x1A9800 (battle tutorial), 0x1AA000 (card game tutorial), 0x1AB000 (Moogle story),
    0x1AC000-0x1BB800 (SeeD written tests, 2 KB each: every entry starts with an answer byte,
    stored as `answer`, and 0x0B takes one parameter there), 0x1CF800 / 0x1D0800 (junction / G.F. tutorials)
  * Information (dictionary) records: u32 count + u32 refs at 0x1BC000, ref = chunk << 16 | offset;
    chunk bases 0x1BC800 0x1C0000 0x1C3800 0x1C7000 0x1CA000 0x1CC800.  Record = 4 x u16
    (links + a size word) then a title and a body, each 0-terminated.  {0B:hi:lo} in a body is a
    link to record (hi - 0x20) * 224 + (lo - 0x20).

usage: menu.py extract DISC.bin   -> script/ff8/menu/<name>.json  (keeps existing `en`)"""
import json, os, re, struct, sys
sys.path.insert(0, os.path.dirname(__file__))
import text

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = os.path.join(ROOT, 'script', 'ff8', 'menu')
MENU_ROOT = 22
FILES2 = [0x000000, 0x000800]
TABLES1 = [0x1A7000, 0x1A9800, 0x1AA000, 0x1AB000] + list(range(0x1AC000, 0x1BC000, 0x800)) + [0x1CF800, 0x1D0800]
SEED_TESTS = set(range(0x1AC000, 0x1BC000, 0x800))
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

LABEL_MIN = 70      # short menu labels: the command column is as wide as ジャンクション (70)
SENTENCE = re.compile(r'(ます|です|ない|せん|メニュー|説明|[。？！…]|[をがにはで])')
BAR_MIN = 288
# name-entry character grid (000800 ids 1054-1152): every glyph of the English font may appear
NAME_GRID_CHARS = '*=~·“”'
# Weapons Monthly archive rows whose text is a narrow column beside an Occult Fan photo
OCCULT_COLUMNS = {96, 97, 98, 101, 105, 108, 109, 110}
# tutorial pages laid out beside pictures: each multi-line text keeps its own width (+1 character)
PICTURE_PAGES = {'1A9800', '1AA000', '1AB000'}       # help bars / messages: one window line

def caps(name, rows):
    """Width cap per row.
    2-level menu files: a single-line label (no sentence ending or particle, and not the help
    bar that follows a label at the next, odd id) narrower than 100 may be as wide as the
    widest label of its sub-table (they share a column), and at least LABEL_MIN.  Anything else
    (help bars, message boxes, window titles) gets max(ja, BAR_MIN).
    Page-style tables (tutorials, SeeD tests, Information bodies) share one window, so every
    line of the table is held to the widest ja line of that table; text that runs beside a
    picture (battle/card/Chocobo tutorials, Occult Fan columns) keeps its own width plus one
    character; Information titles get
    max(ja, BAR_MIN).
    The one-kana tags after the shop owners' lines (ジ junk shop, ア item shop) are marked
    `keep`: they are written back unchanged."""
    if name in ('%06X' % b for b in FILES2):
        col = {}
        ids = {x['id'] for x in rows}
        for x in rows:
            # odd id right after a label = that label's help bar
            help_ = x['id'] % 2 and x['id'] - 1 in ids
            x['label'] = not help_ and '\n' not in x['ja'] and not SENTENCE.search(x['ja'])
            if x['label']: col[x['id'] // 1000] = max(col.get(x['id'] // 1000, 0), x['max'])
        for x in rows:
            short = x.pop('label') and x['max'] < 100
            x['max'] = max(x['max'], max(LABEL_MIN, col[x['id'] // 1000]) if short else BAR_MIN)
    elif name == 'info':
        body = max([x['max'] for x in rows if x['id'] % 2] + [0])
        for x in rows:
            x['max'] = body if x['id'] % 2 else max(x['max'], BAR_MIN)
    else:
        top = max([x['max'] for x in rows] + [0])
        for x in rows:
            # Occult Fan pages: the text runs in columns beside photos, so each row keeps its own width
            columns = x['id'] in OCCULT_COLUMNS if name == '1A7000' else name in PICTURE_PAGES
            x['max'] = min(x['max'] + 13, top) if columns and '\n' in x['ja'] else top
    if name == '000800':
        for x in rows:
            if 1054 <= x['id'] <= 1152: x['chars'] = NAME_GRID_CHARS
            if 4000 <= x['id'] < 5000 and x['ja'] in ('ジ', 'ア'): x['keep'] = True; x['en'] = x['ja']
    return rows

def extract(bin_path):
    import disc, tr
    D = disc.FF8Disc(bin_path)
    r = D.root_file(MENU_ROOT)
    jw, ew = tr.widths()
    groups = {}
    for b in FILES2: groups['%06X' % b] = [(i, cstr(r, a)) for i, a in file2(r, b)]
    prefix = {}
    for b in TABLES1:
        if b in SEED_TESTS:
            # each entry starts with one byte (the correct answer: 0 = Yes, 1 = No; 0 elsewhere)
            groups['%06X' % b] = [(i, cstr(r, a + 1)) for i, a in table1(r, b)]
            prefix['%06X' % b] = {i: r[a] for i, a in table1(r, b)}
        else: groups['%06X' % b] = [(i, cstr(r, a)) for i, a in table1(r, b)]
    info = []
    for i, a, hdr, t, b in info_records(r):
        info += [(2 * i, t), (2 * i + 1, b)]
    groups['info'] = info
    os.makedirs(OUT, exist_ok=True)
    # the question window is the same for every test: hold all questions to the widest ja line
    seed_names = {'%06X' % b for b in SEED_TESTS}
    seed_top = max(tr.line_w(l, jw, 13) for n in seed_names - {'1AC000'} for i, s in groups[n]
                   for l in text.decode(s, param=text.SEED_PARAM, param2=text.SEED_PARAM2).split('\n'))
    for name, items in groups.items():
        rows = []
        for i, s in items:
            seed = name in prefix
            ja = text.decode(s, param=text.SEED_PARAM, param2=text.SEED_PARAM2) if seed else text.decode(s)
            mx = max([tr.line_w(l, jw, 13) for l in ja.split('\n')] + [0])
            rows.append({'id': i, 'ja': ja, 'en': '', 'max': mx})
            if seed: rows[-1]['answer'] = prefix[name][i]
        rows = caps(name, rows)
        if name in seed_names and name != '1AC000':
            for x in rows: x['max'] = seed_top
        path = os.path.join(OUT, name + '.json')
        if os.path.exists(path):
            old = {x['id']: x['en'] for x in json.load(open(path, encoding='utf-8'))}
            for x in rows:
                if not x.get('keep'): x['en'] = old.get(x['id'], '')
        with open(path, 'w', encoding='utf-8') as fh:
            json.dump(rows, fh, ensure_ascii=False, indent=1); fh.write('\n')
    print(len(groups), 'menu text files,', sum(len(v) for v in groups.values()), 'strings')

if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(sys.argv[2])
