"""Apply overlay translations: setovl.py FILE.txt  ('@NAME ADDR' blocks, '#' comments)
into script/dw/ovl/NAME.json."""
import sys, json, os
ROOT = os.path.normpath(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..'))
tr = {}; cur = None; buf = []
def flush():
    if cur: tr[cur] = '\n'.join(buf).strip('\n')
for ln in open(sys.argv[1], encoding='utf-8').read().split('\n'):
    if ln.startswith('#'):
        continue                      # comment line
    if ln.startswith('@'):
        flush(); f, a = ln[1:].split(); cur = (f, a.lower().rjust(8, '8').replace('88', '80', 1) if len(a) == 6 else a.lower()); buf = []
    elif cur:
        buf.append(ln)
flush()
by = {}
for (f, a), e in tr.items():
    by.setdefault(f, {})[a] = e
for f, m in by.items():
    p = os.path.join(ROOT, 'script', 'dw', 'ovl', f + '.json')
    rows = json.load(open(p)); idx = {r['addr']: r for r in rows}
    bad = [a for a in m if a not in idx]
    for a, e in m.items():
        if a in idx: idx[a]['en'] = e
    json.dump(rows, open(p, 'w'), ensure_ascii=False, indent=1)
    print(f, len(m) - len(bad), 'set', 'unknown', bad)
