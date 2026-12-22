"""Translation desk for script/ff9 (all wording comes from the Japanese; nothing else is consulted).

  tr.py show FILE [N]   print the next N untranslated strings of a file, compact form
  tr.py put FILE < t    lines "number=english" (numbers as shown); fills every row with the same Japanese
  tr.py stat            progress

Compact form of the Japanese: leading layout codes and trailing end codes are dropped (the builder carries
them over), {02:02}......{42} is shown as …, uncoded …… as ‥, a new line as /, {41:nn} (pause) as ^nn,
character names {10}-{17} as @Z @V @D @S @F @Q @E @A, choices as >>first/second.
English uses the same signs.  When the Japanese is one speaker with one speech, only the speech is
written: name line and quotes are added here.  \\/ is a real slash."""
import glob, json, os, re, sys
HERE = os.path.dirname(os.path.abspath(__file__)); ROOT = os.path.normpath(HERE + '/../../script/ff9')
NAMES = dict(zip('ZVDSFQEA', range(0x10, 0x18)))
HEAD = re.compile(r'^(?:\{(?!1[0-7]\}|2[0-8]\}|41:|0E:|40:|06:|3[0-9A-D]\}|6[0-7]\}|43:|44:|49:|4A:|4B:|08\}|2F\}|18\}|19\}|1A\}|1B\})[^}]*\})+')
TAIL = re.compile(r'(?:\{(?:01:..|09|04|46|42|0F:..)\})+$')
LETTER = '{4B:1B}{44:00}{49:10}{4B:1C}{49:08}{44:00}{4B:1D}{4A:08}{43:04}{02:03}'
SPK = os.path.join(ROOT, 'speakers.json')

def files(f=None):
    if f in ('system', 'battle'): return ['%s/%s.json' % (ROOT, f)]
    if f: return ['%s/field/%s.json' % (ROOT, f)]
    return sorted(glob.glob(ROOT + '/field/*.json')) + [ROOT + '/battle.json', ROOT + '/system.json']

def compact(ja):
    s = HEAD.sub('', ja); s = TAIL.sub('', s)
    s = s.replace('/', '\\/').replace('{F8}', '')
    s = re.sub(r'\{02:02\}((?:…|\n)+)\{42\}', lambda m: m[1].replace('……', '…'), s)
    s = re.sub(r'\{02:02\}((?:……)+)', lambda m: m[1].replace('……', '…'), s).replace('……', '‥').replace('…{42}', '…')
    s = re.sub(r'\{41:(..)\}', r'^\1', s)
    for c, v in NAMES.items(): s = s.replace('{%02X}' % v, '@' + c)
    s = re.sub(r'\n?\{08\}(　*)', '>>', s)
    if '>>' in s: a, b = s.split('>>', 1); s = a + '>>' + re.sub(r'\n　+', '\n', b)
    return s.replace('\n', '/')

def split(c):
    """(speaker, speech) when the string is a single speech."""
    m = re.match(r'^([^「/]*)/「([^「]*)$', c)
    if m and '>>' not in m[1]: return m[1], m[2]
    m = re.match(r'^「([^「]*)$', c)
    return ('', m[1]) if m else (None, c)

def load(p): return json.load(open(p))
def save(p, rows):
    with open(p, 'w') as f: f.write('[\n' + ',\n'.join(json.dumps(r, ensure_ascii=False) for r in rows) + '\n]\n')

def blank(c): return not re.sub(r'\{[^}]*\}|\^..|[/　0-9…‥]', '', c)

def pending(f):
    seen, out = set(), []
    for r in load(files(f)[0]):
        c = compact(r['ja'])
        if r['en'] or blank(c) or c in seen: continue
        seen.add(c); out.append((r['id'], c))
    return out

def speakers(): return json.load(open(SPK)) if os.path.exists(SPK) else {}

def expand(c, en):
    """The stored English for compact Japanese c."""
    who, _ = split(c)
    if en.startswith('!!!'): return en[3:]
    if who is None: return en
    a, *b = en.split('>>', 1)
    n = '"' + a + '"' + ''.join('>>' + x for x in b)
    if who == '': return n
    sp = speakers(); k = who
    m = re.match(r'黒魔道士(\d+)号$', k)
    if m: return 'Black Mage No. %s/%s' % (m[1], n)
    if k == '{06:0000}' or not re.sub(r'@.|[!?0-9]', '', who): return who + '/' + n
    if k not in sp: raise SystemExit('speaker missing: ' + k)
    return sp[k] + '/' + n

def main():
    cmd = sys.argv[1]
    if cmd == 'show':
        n = int(sys.argv[3]) if len(sys.argv) > 3 else 150; last = None
        for i, c in pending(sys.argv[2])[:n]:
            who, t = split(c)
            if who is None: print('%s|%s' % (i, c)); last = None
            elif who == last: print('%s=%s' % (i, t))
            else: print('%s=[%s]%s' % (i, who, t)); last = who
    elif cmd == 'put':
        f = sys.argv[2]; new = {}
        ja = {r['id']: compact(r['ja']) for r in load(files(f)[0])}
        for l in sys.stdin.read().split('\n'):
            if not l.strip(): continue
            i, t = re.split('[=|]', l, maxsplit=1); assert i in ja, i
            t = t.replace('{L}', LETTER).replace('{Q}', '{43:02}{06:0000}/{43:04}"')
            if re.search('[^\\x20-\\x7e]', t): print('?? non-ASCII: ' + l); continue
            for k in set(re.findall(r'\{(?:4[0]|0E|06)[^}]*\}|\{(?:18|19|1A|1B)\}|@.', ja[i])):
                if k not in expand(ja[i], t): print('?? %s lacks %s' % (i, k))
            for k in set(re.findall(r'\{(?:0F|46|FE|05|01)[^}]*\}', ja[i])):
                if ja[i].count(k) != t.count(k): print('?? %s signal %s' % (i, k))
            if len(re.findall(r'\^..', ja[i])) != len(re.findall(r'\^..', t)): print('?? %s pauses' % i)
            if ('>>' in ja[i]) != ('>>' in t) or ('>>' in t and t.split('>>')[1].count('/') != ja[i].split('>>')[1].count('/')): print('?? %s choices' % i)
            new[ja[i]] = expand(ja[i], t)
        k = 0
        for p in files():
            rows = load(p); ch = False
            for r in rows:
                if not r['en']:
                    e = new.get(compact(r['ja']))
                    if e: r['en'] = e; ch = True; k += 1
            if ch: save(p, rows)
        print(len(new), 'strings,', k, 'rows; left in', f, len(pending(f)))
    elif cmd == 'stat':
        a = b = 0
        for p in files():
            f = os.path.basename(p)[:-5]; rows = [r for r in load(p) if not blank(compact(r['ja']))]
            d = sum(bool(r['en']) for r in rows); a += d; b += len(rows)
            if d < len(rows): print(f, '%d/%d' % (d, len(rows)), end='  ')
        print('\ntotal %d/%d' % (a, b))
if __name__ == '__main__': main()
