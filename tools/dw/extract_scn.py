"""Extract DG.SCN / MAPHEAD.SCN messages to script/dw/scn/NNN.json (deduplicated).
usage: extract_scn.py JPDIR OUTDIR"""
import sys, os, json, collections
sys.path.insert(0, os.path.dirname(__file__))
import scn, scanstr

def collect(jp):
    fc = scanstr.font_chars(os.path.join(jp, 'SLPS_017.97'))
    order = []; where = collections.defaultdict(list); text = {}
    mh = open(os.path.join(jp, 'SCN/MAPHEAD.SCN'), 'rb').read()
    dg = open(os.path.join(jp, 'SCN/DG.SCN'), 'rb').read()
    srcs = [('M', 0, mh, 0, len(mh))]
    for i, (a, b) in enumerate(scn.sections(dg)):
        if i: srcs.append(('D', i, dg, a, b))
    for tag, sec, data, a, b in srcs:
        for s, e, t in scn.find_blocks(data, fc, a, b):
            key = bytes(data[s + 2:e])
            if key not in text:
                order.append(key); text[key] = scn.tok_text(t)
            where[key].append('%s%03d:%04x' % (tag, sec, s - a))
    return order, where, text

if __name__ == '__main__':
    jp, out = sys.argv[1], sys.argv[2]
    os.makedirs(out, exist_ok=True)
    order, where, text = collect(jp)
    N = 100
    for f in range(0, len(order), N):
        rows = []
        for k, key in enumerate(order[f:f + N]):
            rows.append({'id': f + k, 'at': where[key], 'ja': text[key], 'en': ''})
        path = os.path.join(out, '%03d.json' % (f // N))
        if os.path.exists(path):
            old = {r['id']: r for r in json.load(open(path))}
            for r in rows:
                if r['id'] in old and old[r['id']]['ja'] == r['ja']:
                    r['en'] = old[r['id']].get('en', '')
        with open(path, 'w') as fp:
            json.dump(rows, fp, ensure_ascii=False, indent=1)
    print(len(order), 'messages')
