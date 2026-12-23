"""Working tools of the translation.
   tr.py show GAME GROUP[,GROUP]       untranslated messages in short form (--all: every one)
   tr.py put GAME FILE                 enter translations: lines `ID|text` in short form
   tr.py check [GAME]                  layout notes of every translated message
   tr.py view GAME ID..                the lines as they will be broken
Short form: / = line break, | = page stop {0C:18}, @ = the player's name, <3X> = X in colour 3
(back to the message's plain colour), {C22} = {0C:22}, ^ = centred line."""
import sys, os, json, re
sys.path.insert(0, os.path.dirname(__file__))
import textenc
D = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../script/zelda/%s_text.json')
GAMES = ('ages', 'seasons')
def load(n): return json.load(open(D % n))
def save(n, r): json.dump(r, open(D % n, 'w'), ensure_ascii=False, indent=1)
def short(s):
    s = s.replace('{0C:18}\n', '|').replace('{0C:18}', '{P}').replace('\n', '/').replace('{0A:00}', '@').replace('　', ' ').replace('{CENTER}', '^')
    s = re.sub(r'\{09:0([1-4])\}([^{}/|]*)\{09:00\}', r'<\1\2>', s)
    return re.sub(r'\{0([9CEAF]):(..)\}', r'{\1\2}', s)
def full(s):
    s = re.sub(r'<([1-4])([^<>]*)>', r'{09:0\1}\2{09:00}', s)
    s = re.sub(r'\{([9CEAF])([0-9A-F]{2})\}', r'{0\1:\2}', s)
    return s.replace('|', '{0C:18}\n').replace('{P}', '{0C:18}').replace('/', '\n').replace('\\', '/').replace('@', '{0A:00}').replace('^', '{CENTER}')
def main(a):
    cmd = a.pop(0)
    if cmd == 'show':
        al = '--all' in a; n, gs = [x for x in a if x != '--all'][:2]
        for e in load(n):
            if e['id'][:2] in gs.split(',') and e['ja'] and (al or not e['en']):
                print(e['id'] + ('+%d' % len(e['same']) if e['same'] else '') + '|' + short(e['ja']) + ('\n     = ' + short(e['en']) if al and e['en'] else ''))
    elif cmd == 'put':
        n, f = a; R = {g: load(g) for g in GAMES}; by = {t: e for e in R[n] for t in [e['id']] + e['same']}; cnt = 0; bad = []; touched = []
        for l in open(f, encoding='utf8'):
            l = l.rstrip('\n')
            if not l: continue
            i, t = l.split('|', 1)
            if i not in by: bad.append('no row ' + i); continue
            ja = by[i]['ja']; old = by[i]['en']; t = full(t)
            for g in GAMES:
                for e in R[g]:
                    if e['ja'] == ja and (e is by[i] or e['en'] in ('', old)): e['en'] = t; cnt += 1
            touched.append(by[i])
        for g in GAMES: save(g, R[g])
        print(len(touched), 'entered,', cnt, 'rows'); print('\n'.join(bad)); report(n, R[n], touched)
        for g in GAMES: print(g, 'left:', sum(1 for e in R[g] if e['id'] >= '0400' and e['ja'] and not e['en']))
    elif cmd == 'check':
        for g in a or GAMES: r = load(g); report(g, r, [e for e in r if e['id'] >= '0400' and e['en']])
    elif cmd == 'view':
        n = a.pop(0); r = load(n); by = {t: e for e in r for t in [e['id']] + e['same']}
        for i in a: print(i, *textenc.layout(by[i]['en'], by[i], textenc.Info(r))[1:], sep='\n  ')
def report(n, r, rows):
    info = textenc.Info(r)
    for e in rows:
        try: _, no, sh = textenc.layout(e['en'], e, info)
        except textenc.LayoutError as x: no = [str(x)]; sh = []
        if no: print(n, e['id'], '; '.join(no), '::', ' / '.join(sh))
if __name__ == '__main__': main(sys.argv[1:])
