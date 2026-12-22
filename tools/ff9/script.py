"""FF9 script extraction (python3 tools/ff9/script.py extract d1.bin d2.bin d3.bin d4.bin).

Writes script/ff9/field/<file id>.json (world map: world.json) and script/ff9/battle.json.  A row is
{id, ja, en, w, l}: ja is the whole string with every control code as a {..} token ({F8} = 1 px, {FE} = page,
\\n = new line), w and l the pixel width and line count of the Japanese record.  Existing translations are
kept when their ja is unchanged.  The four discs are compared: a file id must hold the same text everywhere."""
import hashlib, json, os, re, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import img, font, ftext as text
from glyphtab import MAIN
G = json.load(open(HERE + '/glyphs.json'))
ROOT = os.path.join(HERE, '..', '..', 'script', 'ff9')

def walk(x, pre=()):
    for t, k, a, b in img.db_parse(x):
        yield pre, t, k, x[a:b]
        if t == 0x1B: yield from walk(x[a:b], pre + (k,))

def area_chars(objs):
    """Characters of the area font of a field/world file (from the glyph bitmaps)."""
    f = [o for _, t, _, o in objs if t == 0x0D]; tm = [o for _, t, _, o in objs if t == 0x04]
    if not f: return []
    im, _, pos, _ = next(t for t in map(font.tim, tm) if t[2][0] == 896); y0 = pos[1] - 256; out = []
    for u, v, b2, b3 in font.table(f[0]):
        h = hashlib.sha1(font.glyph(im, (u, v - y0, b2, b3)).tobytes()).hexdigest()[:12]
        out.append(G['area'].get(h, '〓'))
    return out

def rows8(d, ar):
    out = []
    for h, wl, o, z in text.entries(d):
        assert z == 0
        out.append((text.decode(d[4:], ar, MAIN, h), wl & 4095, wl >> 12))
    return out

def rows4(d, ar):
    n = struct.unpack_from('<I', d, 0)[0]; out = []
    for k in range(n):
        o, wl = struct.unpack_from('<HH', d, 4 + 4 * k)
        out.append((text.decode(d[4:], ar, MAIN, o), wl & 4095, wl >> 12))
    return out

def merge(path, rows):
    old = {}
    if os.path.exists(path):
        for r in json.load(open(path)): old[r['id']] = r
    out = []
    for i, ja, w, l in rows:
        r = dict(id=i, ja=ja, en='', w=w, l=l); o = old.get(i)
        if o and o['ja'] == ja: r['en'] = o['en']
        out.append(r)
    save(path, out)

def save(path, rows):
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w') as f:
        f.write('[\n' + ',\n'.join(json.dumps(r, ensure_ascii=False) for r in rows) + '\n]\n')

def system(d):
    """Rows of every executable/overlay store, and the byte ranges they cover."""
    import stores
    F = {'exe': d.exe()[0x800:]}
    for i, e in d.dirs[0][2].items(): F[e[0]] = d.file(0, i)
    F['m10001'] = d.file(1, 22); rows, cov = [], {}
    for g, copies in stores.GROUPS.items():
        first = None
        for c in copies:
            r = []; b = F[c[1]]; B = stores.base_of(c[1])
            for k in range(c[4] if len(c) == 4 + 1 else c[6] if c[0] == 'tab' else c[3]):
                if c[0] == 'block':
                    assert struct.unpack_from('<I', b, c[2] - B)[0] == c[3], (g, c)
                    o, wl = struct.unpack_from('<HH', b, c[2] - B + 4 + 4 * k); p = c[2] - B + 4 + o
                else:
                    q = c[4] - stores.base_of(c[3]) + c[5] * k; o = struct.unpack_from('<H', F[c[3]], q)[0]
                    wl = struct.unpack_from('<H', F[c[3]], q + c[7])[0] if c[7] else 0; p = c[2] - B + o
                r.append(('%s:%d' % (g, k), text.decode(b, G['battle'], MAIN, p), wl & 4095, wl >> 12))
                cov.setdefault(c[1], []).append((p + B, text.end(b, p) + B))
            if first is None: first = r
            assert [x[1] for x in r] == [x[1] for x in first], (g, c)
        rows += first
    return rows, cov, F

def extract(discs):
    seen = {}
    for n, p in enumerate(discs, 1):
        d = img.FF9Disc(p)
        for i, e in d.dirs[2][2].items():
            x = d.file(2, i); objs = list(walk(x)); t = [o for _, ty, _, o in objs if ty == 6][0]
            r = [('%d' % k,) + v for k, v in enumerate(rows8(t, area_chars(objs)))]
            key = 'field/%03d' % e[0]; assert seen.setdefault(key, r) == r, key
        r = [x for x in system(d)[0]]; assert seen.setdefault('system', r) == r
        for i, e in d.dirs[3][2].items():
            objs = list(walk(d.file(3, i))); t = [o for _, ty, _, o in objs if ty == 6][0]
            r = [('%d' % k,) + v for k, v in enumerate(rows8(t, area_chars(objs)))]
            assert seen.setdefault('field/world', r) == r
        for i, e in d.dirs[5][2].items():
            for _, ty, k, o in walk(d.file(5, i)):
                if ty != 6: continue
                r = [('%d:%d' % (e[0], q),) + v for q, v in enumerate(rows4(o, G['battle']))]
                assert seen.setdefault(('b', e[0]), r) == r, e[0]
    bat = [r for k in sorted(k for k in seen if k[0] == 'b') for r in seen[k]]
    for k, r in seen.items():
        if k[0] != 'b': merge('%s/%s.json' % (ROOT, k), r)
    merge(ROOT + '/battle.json', bat)
    return seen, bat

if __name__ == '__main__' and sys.argv[1] == 'extract':
    s, b = extract(sys.argv[2:])
    f = [r for k, v in s.items() if k[0] != 'b' for r in v]
    print('files', sum(k[0] != 'b' for k in s), 'strings', len(f), 'scenes', sum(k[0] == 'b' for k in s), 'strings', len(b),
          'unread glyphs', sum('〓' in r[1] for r in f + b))
