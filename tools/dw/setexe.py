"""Set EXE/overlay translations: setexe.py JSON FILE.txt...  Blocks: '@<addr>' then the English
(lines joined with \\n); lines starting with '#' are comments."""
import sys, json
def parse(path):
    out = {}; cur = None; buf = []
    for ln in open(path, encoding='utf-8').read().split('\n'):
        if ln.startswith('#'):
            continue                      # comment line
        if ln.startswith('@'):
            if cur is not None: out[cur] = '\n'.join(buf).strip('\n')
            cur = ln[1:].split()[0].lower().rjust(8, '8').replace('88', '80', 1) if len(ln[1:].split()[0]) == 6 else ln[1:].split()[0].lower(); buf = []
        elif cur is not None:
            buf.append(ln)
    if cur is not None: out[cur] = '\n'.join(buf).strip('\n')
    return out
if __name__ == '__main__':
    js = sys.argv[1]; rows = json.load(open(js)); tr = {}
    for p in sys.argv[2:]: tr.update(parse(p))
    idx = {r['addr']: r for r in rows}; n = 0; bad = []
    for a, e in tr.items():
        if a in idx: idx[a]['en'] = e; n += 1
        else: bad.append(a)
    json.dump(rows, open(js, 'w'), ensure_ascii=False, indent=1)
    print(n, 'set; unknown', bad)
