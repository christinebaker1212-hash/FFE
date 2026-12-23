"""Extract every message of the two Japanese Zelda ROMs into script/zelda/<game>_text.json.
   python3 tools/zelda/extract.py AGES.gbc SEASONS.gbc
Existing `en` values are kept for rows whose `ja` is unchanged.

The addressing is the game's own (getTextAddress, 3F:4F15 in Ages): a table of 100 group
offsets, each group a table of 16-bit text offsets, added to one of two bases chosen by the
group number.  All three constants are read out of the code, not assumed."""
import sys, json, os, hashlib
sys.path.insert(0, os.path.dirname(__file__))
from table import CHARS, KANJI
SHA = {'ages': '596aa066ccee9fae71643576f7526baa22d26d6d', 'seasons': '08bf49d7e225c695f64d38131cb720decb84b663'}
OUT = os.path.join(os.path.dirname(__file__), '../../script/zelda')
class Rom:
    def __init__(s, name, d):
        assert hashlib.sha1(d).hexdigest() == SHA[name], 'not the untouched Japanese ROM: ' + name
        s.name, s.d = name, d
        k = d.find(bytes.fromhex('d5faa3cb210040dfcd')); assert k // 0x4000 == 0x3F
        # bank of the tables: `ld a,bank` in the bank-0 byte reader called at k+8
        rd = d[k + 9] | d[k + 10] << 8
        assert d[rd:rd + 4] == bytes.fromhex('f097f53e'); s.tabbank = d[rd + 4]
        lang = 0x3F * 0x4000 + (d[k + 0x25] | d[k + 0x26] << 8) - 0x4000
        assert d[k + 0x24] == 0x21 and len(set(d[lang + i * 4:lang + i * 4 + 4] for i in range(4))) == 1
        s.base1 = d[lang] * 0x4000 + (d[lang + 1 + 0] | d[lang + 2] << 8)
        assert d[k + 0x30] == 0xFE and d[k + 0x32] == 0x38 and d[k + 0x34] == 0x21 and d[k + 0x37] == 0x1E
        s.split = d[k + 0x31]; s.base2 = d[k + 0x38] * 0x4000 + (d[k + 0x35] | d[k + 0x36] << 8)
        s.tab = s.tabbank * 0x4000
        g = []; i = 0; mn = 1 << 30
        while i * 2 < mn: v = s.w(s.tab + i * 2); g.append(v); mn = min(mn, v); i += 1
        s.groups = g
    def w(s, o): return s.d[o] | s.d[o + 1] << 8
    def addr(s, g, i):
        return (s.base1 if g < s.split else s.base2) + s.w(s.tab + s.groups[g] + 2 * i)
    def group_len(s, g):
        """entries up to the next group's table (or the first text byte)"""
        nxt = sorted(set(s.groups) | {min(s.base1 - s.tab, s.base2 - s.tab)})
        return (nxt[nxt.index(s.groups[g]) + 1] - s.groups[g]) // 2
    def decode(s, o, depth=0):
        """-> (string, end offset); dictionary codes 02-05 are expanded, all others kept"""
        out = []
        while True:
            c = s.d[o]; o += 1
            if c == 0: return ''.join(out), o
            if c == 1: out.append('\n'); continue
            if c < 0x10:
                p = s.d[o]; o += 1
                if 2 <= c <= 5:
                    assert depth < 8; out.append(s.decode(s.addr(c - 2, p), depth + 1)[0]); continue
                if c == 6 and p < 0x80: out.append(KANJI[p]); continue
                out.append('{%02X:%02X}' % (c, p))
                if c == 7: return ''.join(out), o       # jump: nothing after it is read
                continue
            out.append(CHARS.get(c, '[%02X]' % c))
def load(paths):
    r = {}
    for p in paths:
        d = open(p, 'rb').read(); h = hashlib.sha1(d).hexdigest()
        n = [k for k, v in SHA.items() if v == h]; assert n, 'unknown ROM %s %s' % (p, h)
        r[n[0]] = Rom(n[0], d)
    return r
def rows(r):
    seen = {}; out = []; empty = r.groups[0]
    for g in range(len(r.groups)):
        if g and r.groups[g] == empty: continue         # unused group: points at group 0
        for i in range(r.group_len(g)):
            a = r.addr(g, i); tid = '%02X%02X' % (g, i)
            if a in seen: seen[a]['same'].append(tid); continue
            e = {'id': tid, 'same': [], 'off': '%05X' % a, 'ja': r.decode(a)[0]}; seen[a] = e; out.append(e)
    return out
if __name__ == '__main__':
    for n, r in load(sys.argv[1:]).items():
        new = rows(r); p = os.path.join(OUT, n + '_text.json'); old = {}
        if os.path.exists(p): old = {e['id']: e for e in json.load(open(p))}
        for e in new:
            o = old.get(e['id']); e['en'] = o['en'] if o and o['ja'] == e['ja'] else ''
        json.dump(new, open(p, 'w'), ensure_ascii=False, indent=1)
        print(n, 'table bank %02X base1 %05X base2 %05X split %02X groups %d rows %d' % (r.tabbank, r.base1, r.base2, r.split, len(r.groups), len(new)))
