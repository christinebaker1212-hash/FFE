"""Extract every string in the ROM itself -> script/rta/rom.json (existing translations are kept when ja is unchanged).
usage: extract_rom.py jp.gba"""
import sys, os, re, json, struct, hashlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from table import MAP, REV
SHA1 = 'bb8781959c82e58963b40263061d4a3155f6e880'
# (low, high, group).  0x12d168-0x134b8c is the kana -> kanji dictionary of the name editor and stays Japanese.
RANGES = [(0x0fc658, 0x0fe99c, 'narration'), (0x0fe99c, 0x0fead2, 'tutorial'), (0x0ffaac, 0x103800, 'chatter'), (0x103dc0, 0x103ea4, 'field'), (0x10442c, 0x104438, 'field'), (0x104684, 0x1046ae, 'church'),
          (0x1046ae, 0x104894, 'church'), (0x104930, 0x104a34, 'inn'), (0x104a7a, 0x104d7e, 'shop'), (0x10a9bc, 0x10ad80, 'staff'), (0x10e076, 0x10f5a4, 'objects'),
          (0x10f5f0, 0x10f9c0, 'startup'), (0x10fc2c, 0x10fc88, 'editor'), (0x10fd2c, 0x10fd98, 'editor'), (0x1104a0, 0x1105f2, 'cable'), (0x1106a4, 0x1107ee, 'options'),
          (0x110900, 0x11090e, 'play'), (0x110970, 0x11097c, 'play'), (0x110a10, 0x110a1c, 'play'), (0x110a70, 0x110b2c, 'play'), (0x110be8, 0x110ca4, 'play'), (0x110d28, 0x110f4c, 'play'),
          (0x110f78, 0x1110c0, 'options'), (0x1110dc, 0x111226, 'options'), (0x11124c, 0x11139c, 'cable'), (0x1113ec, 0x1114f0, 'play'),
          (0x111550, 0x1116a0, 'main'), (0x111b04, 0x11a500, 'editor'), (0x11a500, 0x11b780, 'editor'), (0x1260f0, 0x126454, 'backgrounds'),
          (0x129500, 0x129540, 'battle'), (0x1296d0, 0x129d78, 'effects'), (0x129f40, 0x129f80, 'battle'), (0x12a118, 0x12a3b8, 'battle'), (0x12a440, 0x12a4c4, 'battle'),
          (0x12a5dc, 0x12a620, 'field'), (0x12a710, 0x12a97c, 'field'), (0x12aa10, 0x12aef4, 'field'), (0x12b160, 0x12b260, 'field'), (0x12b3dc, 0x12b908, 'field'),
          (0x12baec, 0x12bbf0, 'field'), (0x12bc0c, 0x12bc16, 'field'), (0x12bd98, 0x12bda2, 'field'), (0x12be30, 0x12be3a, 'field'), (0x12bedc, 0x12bee6, 'field'), (0x12bf88, 0x12bf92, 'field'), (0x12c038, 0x12c042, 'field'), (0x12c3c0, 0x12c404, 'save'), (0x12c44c, 0x12c474, 'save'), (0x135780, 0x1359f0, 'editor'), (0x135a90, 0x135fe4, 'main')]
SKIP = {0x10e05c}
NOISE = set('‼倍培斧穀よ嬢飲亜哀')
# runs of cells with no terminators between the fields: address -> field lengths
FIELDS = {0x10442c: (2, 3), 0x104684: (6, 7, 2, 2, 3), 0x104930: (2, 3), 0x104a7c: (2, 3), 0x104a86: (2, 2, 3, 2, 3),
          0x104ab0: (3, 2, 2, 1, 4, 2), 0x104ade: (3, 2, 2, 1, 4, 2)}

# save point window: drawn by a fixed count, no terminators; and two strings hidden behind pointers
COUNTED = [(0x110e30, 7, 'play'), (0x11bb74, 5, 'editor'), (0x10fe02, 7, 'save'), (0x10fe10, 6, 'save'), (0x10fe1c, 7, 'save'),
           *((0xf01e6 + 10 * i, 1, 'editor') for i in range(5))]             # default skill element names of a blank project

def main(rom):
    R = open(rom, 'rb').read(); assert hashlib.sha1(R).hexdigest() == SHA1, 'not the untouched Japanese ROM'
    u = lambda o: R[o] | R[o + 1] << 8
    def text(o, n): return ''.join('\n' if u(o + 2 * i) == 10 else MAP.get(u(o + 2 * i)) or '{%04x}' % u(o + 2 * i) for i in range(n))
    refs = set()
    for i in range(0, 0x140000, 4):
        v = struct.unpack_from('<I', R, i)[0]
        if 0x080f0000 <= v < 0x08140000: refs.add(v - 0x08000000)
    out = []
    def add(o, n, grp, cap):
        t = text(o, n)
        if '{' in t or o in SKIP or set(t) <= NOISE | set('　・') : return
        if not re.search('[ぁ-んァ-ヶ一-龠○]', t): 
            if not re.search('[A-Za-z]{2}|[個計]', t): return
        out.append(dict(id='%06x' % o, group=grp, ja=t, cells=n, room=cap))
    for lo, hi, grp in RANGES:
        o = lo
        while o < hi:
            if u(o) == 0: o += 2; continue
            s = o
            while u(o): o += 2
            e = o
            while u(e) == 0 and e < hi: e += 2
            # pointer tables in front of a string: skip pairs whose high half is 0x0810-0x0813
            while (o - s) >= 4 and s % 4 == 0 and 0x0810 <= u(s + 2) <= 0x0813 and s not in refs: s += 4
            if s >= o: continue
            n = (o - s) // 2
            # unpointed terminators: a run may hold several pointed-to strings
            cuts = [s] + [p for p in range(s + 2, o, 2) if p in refs and grp not in ('narration',)] + [o]
            for a, b in zip(cuts, cuts[1:]):
                if a in FIELDS:
                    p = a
                    for k in FIELDS[a]: add(p, k, grp, k); p += 2 * k
                    if p < b: add(p, (b - p) // 2, grp, (b - p) // 2)
                else: add(a, (b - a) // 2, grp, (b - a) // 2 if b != o else max((b - a) // 2, (e - a) // 2 - 1))
    for a, n, grp in COUNTED: add(a, n, grp, n)
    return R, out

def merge(path, rows):
    old = {}
    if os.path.exists(path): old = {(r['id'], r['ja']): r.get('en', '') for r in json.load(open(path, encoding='utf-8'))}
    for r in rows: r['en'] = old.get((r['id'], r['ja']), '')
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write('[\n' + ',\n'.join(json.dumps(r, ensure_ascii=False) for r in rows) + '\n]\n')
    print(path, len(rows), 'rows,', sum(1 for r in rows if not r['en']), 'untranslated')
if __name__ == '__main__':
    _, rows = main(sys.argv[1])
    merge(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../script/rta/rom.json'), rows)
