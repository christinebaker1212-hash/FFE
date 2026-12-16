"""Translation helper for script/ff8/field/*.json.

  tr.py todo FIELD [MAX]   print untranslated messages of FIELD (one per unique ja), filling
                           any whose identical ja is already translated elsewhere
  tr.py put FILE           read a batch file and store the translations, then propagate each
                           to every message with the identical ja (all fields)
  tr.py check [FIELD...]   validate translated messages (tokens, lines, pages, characters, width)
  tr.py stats              progress

Batch file: entries start with a line '@FIELD ID'; the text follows up to the next '@' line
(trailing newline removed).  Lines starting with '#' outside entries are comments.

Width: glyph advance is the width nibble (measure routine 0x8002e4a0; icons add 1).  English widths come from
font_en, Japanese from the system font (13 for per-field kanji).  Message windows are sized
from their text (0x8002e4a0 measures max line width and line count), so English lines may be
wider than the Japanese ones; a line is flagged when it is wider than MAXW (screen-safe)."""
import glob, json, os, re, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
ROOT = os.path.join(HERE, '..', '..')
FIELD = os.path.join(ROOT, 'script', 'ff8', 'field')
TOK = re.compile(r'\{[0-9A-F]{2}(?::[0-9A-F]{2})?\}')
ALLOWED = set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 .,!?'\"-:;()/%&+…\n")
# Symbols allowed only where the Japanese line has them too (signs, diagrams, per-field glyphs).
SYMBOLS = set('[]=*~#_◎★☆■◆▽□▼♂♪→↑※Ⅲ￣')
NAMES = {'{03:30}': 'Squall', '{03:34}': 'Rinoa', '{03:38}': 'Laguna', '{03:40}': 'Griever',
         '{03:60}': 'Angelo', '{03:35}': 'Selphie'}
MAXW, SLACK = 288, 16

def load(name):
    return json.load(open(os.path.join(FIELD, name + '.json'), encoding='utf-8'))

def save(name, rows):
    with open(os.path.join(FIELD, name + '.json'), 'w', encoding='utf-8') as fh:
        json.dump(rows, fh, ensure_ascii=False, indent=1); fh.write('\n')

def all_fields():
    return sorted(os.path.basename(p)[:-5] for p in glob.glob(os.path.join(FIELD, '*.json')))

_jw = _ew = None
def widths():
    global _jw, _ew
    if _jw is None:
        from table import TABLE
        import font_en
        _ew = {c: w for c, (g, w) in font_en.sheet_glyphs().items()}
        _ew["'"] = _ew.get('’', 3); _ew['"'] = _ew.get('“', 6); _ew[' '] = font_en.SPACE_WIDTH
        _jw = {}
        p = os.path.join(ROOT, 'assets', 'ff8', 'sysfont_widths.hex')
        if os.path.exists(p):
            d = bytes.fromhex(open(p).read().strip())
            for k, ch in TABLE.items():
                g = k[0] - 0x20 if len(k) == 1 else 224 + (k[0] - 0x19) * 224 + (k[1] - 0x20)
                b = d[g // 2]; _jw.setdefault(ch, (b & 15 if g % 2 == 0 else b >> 4))
    return _jw, _ew

def line_w(s, table, default):
    s = TOK.sub(lambda m: NAMES.get(m.group(0), ''), s)
    return sum(table.get(c, default) for c in s)

def pages(s):
    return s.split('{01}')

def check_one(ja, en):
    errs = []
    if sorted(TOK.findall(ja)) != sorted(TOK.findall(en)):
        errs.append('tokens %s != %s' % (TOK.findall(ja), TOK.findall(en)))
    if ja.count('{01}') != en.count('{01}'): errs.append('pages')
    if ja.count('\n') != en.count('\n'): errs.append('lines %d != %d' % (ja.count('\n'), en.count('\n')))
    ok_sym = set('[]=~*_') if set('【】［］＝～＊＿') & set(ja) else set()
    bad = set(TOK.sub('', en)) - ALLOWED - ((SYMBOLS & set(ja)) | ok_sym)
    if bad: errs.append('chars %s' % ''.join(sorted(bad)))
    jw, ew = widths()
    for pj, pe in zip(pages(ja), pages(en)):
        lim = max([line_w(l, jw, 13) for l in pj.split('\n')] + [MAXW])
        for l in pe.split('\n'):
            w = line_w(l, ew, 8)
            if w > lim: errs.append('wide %d>%d: %s' % (w, lim, l))
    return errs

def index_ja():
    idx = {}
    for n in all_fields():
        for r in load(n):
            if r['en']: idx.setdefault(r['ja'], r['en'])
    return idx

def todo(name, mx=10 ** 9):
    idx = index_ja()
    rows = load(name); changed = False; seen = set(); k = 0
    for r in rows:
        if r['en'] or not r['ja'].strip(): continue
        if r['ja'] in idx: r['en'] = idx[r['ja']]; changed = True; continue
        if r['ja'] in seen: continue
        seen.add(r['ja']); k += 1
        if k > mx: break
        print('@%s %d' % (name, r['id'])); print(r['ja'])
    if changed: save(name, rows)

def put(path):
    ent = []; cur = None
    for line in open(path, encoding='utf-8').read().split('\n'):
        if line.startswith('@'):
            f, i = line[1:].split(); cur = [f, int(i), []]; ent.append(cur)
        elif cur is not None: cur[2].append(line)
    tr = {}
    cache = {}
    def rows_of(f):
        if f not in cache: cache[f] = load(f)
        return cache[f]
    for f, i, lines in ent:
        while lines and lines[-1] == '': lines.pop()
        r = rows_of(f)[i]
        # keep the same number of trailing newlines as the Japanese
        en = '\n'.join(lines) + '\n' * (len(r['ja']) - len(r['ja'].rstrip('\n')))
        for e in check_one(r['ja'], en): print('%s %d: %s' % (f, i, e))
        tr[r['ja']] = en
    n = 0
    for f in all_fields():
        rows = rows_of(f); ch = False
        for r in rows:
            if r['ja'] in tr and r['en'] != tr[r['ja']]: r['en'] = tr[r['ja']]; ch = True; n += 1
        if ch: save(f, rows)
    print('stored %d entries, %d messages updated' % (len(ent), n))

def check(names):
    for f in names or all_fields():
        for r in load(f):
            if r['en']:
                for e in check_one(r['ja'], r['en']): print('%s %d: %s' % (f, r['id'], e))

def stats():
    t = d = 0; fd = 0; fl = all_fields()
    for f in fl:
        rows = load(f); t += len(rows); k = sum(1 for r in rows if r['en'] or not r['ja'].strip()); d += k
        fd += k == len(rows)
    print('%d/%d messages, %d/%d fields complete' % (d, t, fd, len(fl)))

if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == 'todo': todo(a[1], int(a[2]) if len(a) > 2 else 10 ** 9)
    elif a[0] == 'put': put(a[1])
    elif a[0] == 'check': check(a[1:])
    elif a[0] == 'stats': stats()
