"""Extract SLPS_017.97 strings to script/dw/exe.json.
usage: extract_exe.py JPDIR OUT.json

Fixed-size tables (names in records, no pointers) are given a hard "max" byte
count; everything else records how it is referenced so the builder can relocate it.
"""
import sys, os, json, re
sys.path.insert(0, os.path.dirname(__file__))
import exestr, scanstr

BASE = 0x80090800
LO, HI = 0x8012eb90, 0x8013f000
# (start, stride, count, field bytes incl. NUL, what)
TABLES = [
    (0x8013364c, 32, 128, 20, 'item name'),
    (0x8013b344, 0x34, 180, 20, 'digimon name'),
    (0x8013148c, 12, 6, 12, 'stat label'),
]
JP = re.compile(r'[\u3040-\u30ff\u4e00-\u9fff\uff01-\uff5e\u3000-\u303f]')


def table_field(a):
    for t0, st, n, fld, what in TABLES:
        if t0 <= a < t0 + st * n and (a - t0) % st == 0:
            return fld, what
    return None


def main(jp, out):
    d = open(os.path.join(jp, 'SLPS_017.97'), 'rb').read(); body = d[0x800:]
    fc = scanstr.font_chars(os.path.join(jp, 'SLPS_017.97'))
    R = exestr.refs_map(body, BASE, code_end=0x80118000)
    ss = exestr.find_strings(body, BASE, LO, HI, fc)
    old = {}
    if os.path.exists(out):
        old = {r['addr']: r for r in json.load(open(out))}
    rows = []
    for a, b in ss:
        txt = exestr.decode(b)
        tf = table_field(a)
        refs = R.get(a, [])
        if not JP.search(txt):
            continue
        if a & 1 and not refs:
            continue                       # odd-aligned unreferenced: data, not text
        row = {'addr': '%08x' % a, 'bytes': len(b)}
        if tf:
            row['max'] = tf[0] - 1; row['what'] = tf[1]
        row['refs'] = ' '.join(sorted(set(r[0] for r in refs))) or 'none'
        row['ja'] = txt
        o = old.get(row['addr'])
        row['en'] = o['en'] if o and o['ja'] == txt else ''
        if o and o.get('note'): row['note'] = o['note']
        rows.append(row)
    with open(out, 'w') as fp:
        json.dump(rows, fp, ensure_ascii=False, indent=1)
    print(len(rows), 'strings', sum(len(JP.findall(r['ja'])) for r in rows), 'chars')


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
