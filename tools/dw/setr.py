"""Set translations: setr.py FILE.txt, where FILE.txt has blocks
   @<id>
   <english, may span lines>
separated by blank-line-free '@' headers. Lines are joined with \\n."""
import sys, json, glob, os
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..', 'script', 'dw', 'scn')

def parse(path):
    out = {}; cur = None; buf = []
    for ln in open(path, encoding='utf-8').read().split('\n'):
        if ln.startswith('@'):
            if cur is not None: out[cur] = '\n'.join(buf).strip('\n')
            cur = int(ln[1:].split()[0]); buf = []
        elif cur is not None:
            buf.append(ln)
    if cur is not None: out[cur] = '\n'.join(buf).strip('\n')
    return out

if __name__ == '__main__':
    tr = {}
    for p in sys.argv[1:]: tr.update(parse(p))
    n = 0
    for p in sorted(glob.glob(os.path.join(ROOT, '*.json'))):
        rows = json.load(open(p)); ch = False
        for r in rows:
            if r['id'] in tr:
                r['en'] = tr.pop(r['id']); ch = True; n += 1
        if ch:
            with open(p, 'w') as fp: json.dump(rows, fp, ensure_ascii=False, indent=1)
    print(n, 'set;', 'unknown ids', sorted(tr) if tr else 'none')
