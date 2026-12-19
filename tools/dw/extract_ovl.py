"""Extract overlay (*_REL.BIN) strings to script/dw/ovl/NAME.json (same row format as
exe.json; addresses are RAM addresses once the overlay is loaded).
usage: extract_ovl.py JPDIR OUTDIR"""
import sys, os, json, re
sys.path.insert(0, os.path.dirname(__file__))
import exestr, scanstr, overlays

JP = re.compile(r'[\u3040-\u30ff\u4e00-\u9fff\uff01-\uff5e\u3000-\u303f]')
# code/data bytes that happen to decode as text
JUNK = re.compile(r'ｏ|ぅ|ｇ|数け|数ｏ|研撃|精撃|医B|養\{|^　+ａ$')


def main(jp, outdir):
    fc = scanstr.font_chars(os.path.join(jp, 'SLPS_017.97'))
    os.makedirs(outdir, exist_ok=True)
    for name in overlays.OVL:
        if name == 'MOV_REL.BIN':
            continue                        # never loaded (stale build, see notes)
        d = open(os.path.join(jp, name), 'rb').read()
        d4 = d[:len(d) // 4 * 4]
        base = overlays.base_of(d)
        R = exestr.refs_map(d4, base)
        ss = exestr.find_strings(d, base, base, base + len(d), fc)
        out = os.path.join(outdir, name.split('_')[0] + '.json')
        old = {}
        if os.path.exists(out):
            old = {r['addr']: r for r in json.load(open(out))}
        rows = []
        for a, b in ss:
            txt = exestr.decode(b)
            refs = R.get(a, [])
            if not JP.search(txt) or JUNK.search(txt):
                continue
            if not refs and (a & 1 or len(JP.findall(txt)) < 2):
                continue
            row = {'addr': '%08x' % a, 'bytes': len(b),
                   'refs': ' '.join(sorted(set(r[0] for r in refs))) or 'none', 'ja': txt}
            o = old.get(row['addr'])
            row['en'] = o['en'] if o and o['ja'] == txt else ''
            if o and o.get('note'): row['note'] = o['note']
            rows.append(row)
        if not rows:
            continue
        json.dump(rows, open(out, 'w'), ensure_ascii=False, indent=1)
        print(name, len(rows), 'strings', sum(len(JP.findall(r['ja'])) for r in rows), 'chars',
              'none:', sum(r['refs'] == 'none' for r in rows))


if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2])
