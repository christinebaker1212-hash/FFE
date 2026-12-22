"""Load script/ff9/src/system*.txt (group/number text) into script/ff9/system.json.
< > are the highlight codes {29} {28}; item help uses line macros: +status, ~status, @element, 2half, 0null,
*absorb, ^boost.  Battle item help (itembtl) is derived from the item help."""
import glob, json, os, re, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import tr
MAC = {'+': 'Has the added effect of %s.', '~': 'Holds the power of %s.', '@': 'Attack element: %s.', '2': 'Halves %s damage.',
       '0': 'Nullifies %s damage.', '*': 'Absorbs %s damage.', '^': 'Boosts %s attacks.'}
KEEP = re.compile(r'fork|x')
def lst(x):
    l = ['{29}%s{28}' % w for w in x.split(', ')]
    return l[0] if len(l) < 2 else ', '.join(l[:-1]) + ' and ' + l[-1]
def help_(t):
    out = []
    for l in re.split(r'(?<!\\)/', t):
        if re.match(r'[+~@20*^][A-Z]', l): l = 'Halves damage of all elements.' if l == '2All' else MAC[l[0]] % lst(l[1:])
        out.append(l)
    return '/'.join(out)
def main():
    p = tr.ROOT + '/system.json'; rows = tr.load(p); by = {r['id']: r for r in rows}; new = {}; raw = {}
    for f in sorted(glob.glob(tr.ROOT + '/src/system*.txt')):
        g = None
        for l in open(f).read().split('\n'):
            if l.startswith('## '): g = l[3:]; continue
            if not l: continue
            n, t = l.split(' ', 1); i = '%s:%s' % (g, n); raw[i] = t
            assert i in by, i
            if g == 'itemhelp': t = help_(t)
            new[g, by[i]['ja']] = t.replace('<', '{29}').replace('>', '{28}')
    for i in range(256):                                     # battle item help
        t = raw.get('itemhelp:%d' % i) or raw.get({148: 'itemhelp:113', 165: 'itemhelp:157', 195: 'itemhelp:113', 202: 'itemhelp:187', 207: 'itemhelp:200', 217: 'itemhelp:113'}.get(i, 'itemhelp:224'))
        if t:
            l = [x for x in t.split('/') if not re.match(r'[+~@20*^][A-Z]', x)]
            if i >= 224 or 85 <= i <= 87: l = l[:1]
            new['itembtl', by['itembtl:%d' % i]['ja']] = '/'.join(l).replace('<', '{29}').replace('>', '{28}')
    miss = 0
    for r in rows:
        g = r['id'].split(':')[0]; k = (g, r['ja'])
        if k in new: r['en'] = new[k]
        elif re.search('[\u3041-\u30fe\u4e00-\u9fff]', r['ja']): miss += 1; print('missing', r['id'], r['ja'][:40].replace('\n', '/'))
    tr.save(p, rows); print(len(rows), 'rows,', miss, 'missing')
main()
