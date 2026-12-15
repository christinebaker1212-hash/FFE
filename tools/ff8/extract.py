"""Extract the field text of all four FF8 (Japan) discs to script/ff8/field/<field>.json.
usage: extract.py OUTDIR DISC1.bin [DISC2.bin ...]
Each file is a list of {id, ja, en}; an existing `en` is kept.  script/ff8/fields.json
indexes the fields (discs, message count, per-field kanji codes)."""
import json, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import disc, text

def main(outdir, bins):
    kmap_path = os.path.join(outdir, 'field_kanji.json')
    kmap = json.load(open(kmap_path, encoding='utf-8')) if os.path.exists(kmap_path) else {}
    fields = {}
    for b in bins:
        D = disc.FF8Disc(b)
        for idx, name, x in D.fields():
            msgs = disc.parse_msd(x[slice(*disc.dat_sections(x)[8])])
            f = fields.setdefault(name, {'discs': [], 'msgs': msgs})
            assert f['msgs'] == msgs, name
            f['discs'].append(D.disc_no)
    os.makedirs(os.path.join(outdir, 'field'), exist_ok=True)
    index = {}
    for name in sorted(fields):
        f = fields[name]; msgs = f['msgs']
        codes = ['%02X' % c for c in text.field_kanji_codes(msgs)]
        index[name] = {'discs': f['discs'], 'messages': len(msgs), 'field_kanji': codes}
        if not msgs: continue
        path = os.path.join(outdir, 'field', name + '.json')
        old = {e['id']: e for e in json.load(open(path, encoding='utf-8'))} if os.path.exists(path) else {}
        rows = []
        for i, s in enumerate(msgs):
            rows.append({'id': i, 'ja': text.decode(s, kmap.get(name)), 'en': old.get(i, {}).get('en', '')})
        with open(path, 'w', encoding='utf-8') as fh:
            json.dump(rows, fh, ensure_ascii=False, indent=1); fh.write('\n')
    with open(os.path.join(outdir, 'fields.json'), 'w', encoding='utf-8') as fh:
        json.dump(index, fh, ensure_ascii=False, indent=1); fh.write('\n')
    if not os.path.exists(kmap_path):
        with open(kmap_path, 'w', encoding='utf-8') as fh: fh.write('{}\n')
    print(len(fields), 'fields,', sum(1 for f in fields.values() if f['msgs']), 'with text,',
          sum(len(f['msgs']) for f in fields.values()), 'messages')

if __name__ == '__main__':
    main(sys.argv[1], sys.argv[2:])
