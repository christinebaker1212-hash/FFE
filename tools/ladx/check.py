"""Check a built English ROM against the script.
usage: check.py [--ex=AGES.gbc,SEASONS.gbc] JP.gbc EN.gbc PATCH.bps

Works from the finished ROM, not from the builder's data: walks the text table, decodes every entry and
compares it with script/ladx/dialogue.json; checks limits, characters, page counts, header and patch."""
import sys, os, json, hashlib, re
H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..')]
import bps, build, textenc as X, font, extract
jp, en, patch = (open(a, 'rb').read() for a in [x for x in sys.argv[1:] if not x.startswith('--ex')][:3]); bad = []; EX = next((build.oracle(x[5:].split(',')) for x in sys.argv if x.startswith('--ex=')), False)
def check(name, ok, note=''):
    print('%-62s %s' % (name, 'ok' if ok else 'FAILED'), note)
    if not ok: bad.append(name)
rows = json.load(open(H + '/../../script/ladx/dialogue.json')); byid = {e['id']: e for e in rows}
menus = json.load(open(H + '/../../script/ladx/menus.json'))
check('source is the Japanese Rev 2 ROM', hashlib.sha1(jp).hexdigest() == build.SHA1)
check('patch applied to the source gives the ROM', bps.apply(jp, patch) == en)
x = 0
for i in range(0x134, 0x14D): x = (x - en[i] - 1) & 255
check('header checksum', x == en[0x14D])
check('global checksum', (sum(en) - en[0x14E] - en[0x14F]) & 0xFFFF == en[0x14E] << 8 | en[0x14F])
check('size byte matches the file', len(en) == 0x8000 << en[0x148])
check('script: the Japanese is what the ROM holds', all(extract.decode(extract.raw(jp, int(e['id'], 16))[2]) == e['ja'] for e in rows))
if EX:
    import font_ex; X.FONT = font_ex
    check('header: colour only, no Super Game Boy', en[0x143] == 0xC0 and en[0x146] == 0 and en[0x134:0x13F].rstrip(b'\0') == b'ZELDA EX')
# ---- walk the table in the built ROM
rom, r = build.build(jp, ex=EX); check('build is reproducible', rom == en)
tab = 0x40 * 0x4000 + r.labels['TextTable'] - 0x4000; inv = {v: k for k, v in X.ARROWS.items()}
def walk(i):
    b, p = en[tab + 3 * i], en[tab + 3 * i + 1] | en[tab + 3 * i + 2] << 8
    assert 0x41 <= b < 0x80 and 0x4000 <= p < 0x8000, 'pointer %03X' % i
    o = b * 0x4000 + p - 0x4000; end = (b + 1) * 0x4000; out = []
    while True:
        layout, n, fr, cells = en[o] & 15, en[o + 1], en[o + 2], en[o + 3]; o += 4; s = ''
        while en[o] not in (0x0C, 0x0E, 0x0F):
            c = en[o]; o += 1
            if c == 6: s += '{X:%d}' % en[o]; o += 1
            elif c == 5: s += '{NAME}'
            elif c == 10: s += '\n'
            elif c in inv: s += inv[c]
            elif c >= 0x80: s += '{ICON:%02X}' % (c - 0x80 + 0xD6)
            else: s += chr(c)
            assert o < end, 'entry %03X runs out of its bank' % i
        out.append((layout, s)); t = en[o]; o += 1
        if t != 0x0C: return out, t
def norm(s): return s.replace(X.DOT, '.').replace('\x07', ' ')
wrong = []; wide = []; chars = set(); npages = 0
for e in rows:
    pg, end = walk(int(e['id'], 16)); src = byid[e.get('same_as', e['id'])]
    P, tok = X.pages(src['en']); npages += len(P); want = []
    for n, l in enumerate(P):
        l = list(l)
        if n == len(P) - 1 and tok == '{ASK}':
            a, b, x1, x2 = X.ask(l[-1]); l[-1] = '{X:%d}%s{X:%d}%s' % (x1, a, x2, b)
        want.append('\n'.join(norm(X.squeeze(q, X.WIDTH - (k == 2))) if not (tok == '{ASK}' and n == len(P) - 1 and k == len(l) - 1) else q for k, q in enumerate(l)))
        for k, q in enumerate(l):
            if X.linew(X.squeeze(q, X.WIDTH - (k == 2))) > X.WIDTH: wide.append((e['id'], q))
    if [norm(s) for _, s in pg] != want or end != (0x0E if tok == '{ASK}' else 0x0F): wrong.append(e['id'])
    if len(P) != len(X.pages(src['ja'])[0]): wrong.append(e['id'] + ' pages')
    if len(max(P, key=len)) > X.MAXLINES: wide.append((e['id'], 'lines'))
    chars |= set(re.sub(r'\{[^}]*\}', '', src['en']))
check('all %d table entries decode to the English script' % len(rows), not wrong, wrong[:5] or '')
check('every line within %d px, every page within %d lines' % (X.WIDTH, X.MAXLINES), not wide, wide[:5] or '')
ok = set("ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 \n.,!?'\"-:;()/%&+")
check('only the allowed characters', chars <= ok, sorted(chars - ok) or '')
check('menus: every row translated, no Japanese', all(m.get('en') and not re.search('[\u3000-\u9fff\uff00-\uffef]', m['en']) for m in menus))
left = [e['id'] for e in rows if any(extract.raw(jp, int(e['id'], 16))[2:][0]) and (lambda b, p, t: any(en[build.off(b, p):build.off(b, p) + len(t)]))(*extract.raw(jp, int(e['id'], 16)))]
check('the Japanese text store is empty', not left, left[:5] or '')
print('%d entries, %d pages, %d bytes of ROM, patch %d bytes' % (len(rows), npages, len(en), len(patch)))
print('source SHA-1', hashlib.sha1(jp).hexdigest()); print('result SHA-1', hashlib.sha1(en).hexdigest())
sys.exit(bool(bad))
