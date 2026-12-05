"""FF2 native build: the Bestiary's data and Strategy pages (owner, 2026-12-02; the rules are FF3's,
docs/bestiary-strategy.md on the FF3 branch, binding for all three games).

Every fact comes from the user's ROM at build time, read the way FF2's own code reads it
(everything8215/ff2; the port's battle code says where):
- the monster's record 0C/87C3 + 10 m through the value tables 0C/8CC3 / 0C/8D03.. (best.stats);
- its special: tab $30 of byte 4's low nibble (0C/9868 field +$1D): bit 0 its hits inflict status 1
  (the other bits), bit 1 status 2, bits 2-5 drain HP, drain MP, ripper, heal (0C/B0xx);
- its actions (0C/A35E): while it has MP and byte 0's bit 7 is clear, one of the 8 entries of
  0C/8D73 + 8 x byte 0, picked by a roll of 0-99 against 100 80 60 40 30 20 10 5 (0C/A718; the
  highest entry whose figure is at least the roll); entry 0 fights, $FE runs, else attack 0C/8336 +
  5 (n - 1): byte 0 the spell + 1, byte 1 its level;
- its drops (05/A9D3): one roll of 0-99 against the chances 05/AA4F, the same rule, into its item set
  05/B800 + 8 x 05/B780[m]; $F0 up is gil (05/B9E0 + 2 (n & 15)), 0 nothing.
The rolls are FF2's (0F/FD11): range x r / 256 rounded, r from the battle's random table, which is a
permutation of 0-255 (0B/97D5), so the chances below are exact.

The Strategy text is strategy_en.py's: English fight strategies written from cour89.com's FF2 notes
(permission and credit: docs/credits.md) and set to what the user's ROM says. Each entry lists the claims
its text relies on; check() tests every one against the ROM and the build stops on a mismatch. {Name}
marks an item or spell, drawn with its in-game icon; an unknown name stops the build."""
import os, json, re
import best

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
PROB = [100, 80, 60, 40, 30, 20, 10, 5]              # 0C/A718 (the actions)
EL_BITS = {'ice': 0x80, 'body': 0x40, 'poison': 0x20, 'death': 0x10, 'bolt': 0x08, 'mind': 0x04,
           'fire': 0x02, 'matter': 0x01}
TYPE_BITS = {'undead': 0x80, 'were': 0x40, 'dragon': 0x20, 'mage': 0x10, 'giant': 0x08, 'heavy': 0x04,
             'aquatic': 0x02, 'aerial': 0x01}
ST1 = [(0x80, 'death'), (0x40, 'stone'), (0x20, 'toad'), (0x10, 'amnesia'), (0x08, 'curse'),
       (0x04, 'venom'), (0x02, 'blind')]
ST2 = [(0x80, 'confusion'), (0x40, 'paralysis'), (0x20, 'mini'), (0x10, 'silence'), (0x08, 'sleep'),
       (0x04, 'poison')]
ST_WORD = {'death': 'Death', 'stone': 'Stone', 'toad': 'Toad', 'amnesia': 'Amnesia', 'curse': 'Curse',
           'venom': 'Venom', 'blind': 'Blind', 'confusion': 'Confusion', 'paralysis': 'Paralysis',
           'mini': 'Mini', 'silence': 'Silence', 'sleep': 'Sleep', 'poison': 'Poison'}


def _json(n):
    return json.load(open(os.path.join(ROOT, 'script', 'ff2', n + '.json')))


def rolls():
    """the chance (of 256) of each roll 0..99 (0F/FD11 with range 99 over a permutation of 0..255)"""
    c = [0] * 100
    for r in range(256):
        c[(2 * 99 * r + 99 + 256) >> 9] += 1
    return c


def slot_chances(table):
    """per entry e: the 256ths of rolls whose highest entry with table[e] >= roll is e"""
    c = rolls()
    out = [0] * 8
    for roll in range(100):
        for e in range(7, -1, -1):
            if table[e] >= roll:
                out[e] += c[roll]
                break
    return out


def facts(rom, m):
    b12, b5 = rom.bank(12), rom.bank(5)
    z = b12[0x07C3 + 10 * m:0x07CD + 10 * m]
    s = best.stats(rom, m)
    spec = b12[0x0D03 + 0x30 + (z[4] & 15)]
    st = set()
    if spec & 1:
        st = {n for b, n in ST1 if spec & b}
    elif spec & 2:
        st = {n for b, n in ST2 if spec & b}
    drain = {2: 'drainhp', 3: 'drainmp', 4: 'ripper', 5: 'heal'}
    sp = {v for k, v in drain.items() if not spec & 3 and spec & (1 << k)}
    mags = {e['id']: e['en'] for e in _json('battle_magic')}
    items = {e['id']: e['en'] for e in _json('names')}
    acts = []                                       # (name, level, 256ths) per distinct action
    if s['mp'] and not z[0] & 0x80:
        ch = slot_chances(PROB)
        tot = {}
        for e in range(8):
            a = b12[0x0D73 + 8 * z[0] + e]
            if a == 0:
                key = ('Fight', 0)
            elif a == 0xFE:
                key = ('Run', 0)
            else:
                at = b12[0x0336 + 5 * (a - 1):0x0336 + 5 * (a - 1) + 5]
                key = (mags.get(at[0] - 1, '?%02X' % at[0]), at[1])
            tot[key] = tot.get(key, 0) + ch[e]
        acts = sorted(tot.items(), key=lambda kv: (-kv[1], kv[0][0] == 'Fight'))
    dch = slot_chances(list(b5[0x2A4F:0x2A57]))
    iset = b5[0x3800 + 8 * b5[0x3780 + m]:0x3808 + 8 * b5[0x3780 + m]]
    drops = {}
    for e in range(8):
        i = iset[e]
        if not i or not dch[e]:
            continue
        if i >= 0xF0:
            g = b5[0x39E0 + 2 * (i & 15)] | b5[0x39E1 + 2 * (i & 15)] << 8
            key = '%d Gil' % g
        else:
            key = re.sub(r'\[[0-9A-F]{2}\]', '', items.get(i, '?%02X' % i)).strip()
        drops[key] = drops.get(key, 0) + dch[e]
    return dict(s, spec=spec, st=st, special=sp, acts=acts, drops=drops,
                undead=bool(s['typ'] & 0x80), types={k for k, v in TYPE_BITS.items() if s['typ'] & v},
                casts={k[0] for k, v in acts if k[0] not in ('Fight', 'Run')}, runs=any(k[0] == 'Run' for k, v in acts))


def check(page, m, claims, f):
    """every claim of an entry against its monster's facts; a mismatch stops the build"""
    for c in [c.strip() for c in claims.split(';') if c.strip()]:
        k, _, v = c.partition(':')
        if re.match(r'^(hp|mp|hits)[=<>]', c):
            key, op, n = re.match(r'^(hp|mp|hits)([=<>])(\d+)$', c).groups()
            n = int(n)
            good = {'=': f[key] == n, '<': f[key] < n, '>': f[key] > n}[op]
        else:
            good = {'weak': lambda: f['weak'] & EL_BITS[v], 'resist': lambda: f['strong'] & EL_BITS[v],
                    'absorb': lambda: f['absorb'] & EL_BITS[v], 'noweak': lambda: not f['weak'],
                    'type': lambda: v in f['types'], 'undead': lambda: f['undead'],
                    'notundead': lambda: not f['undead'],
                    'st': lambda: v in f['st'], 'nost': lambda: not f['st'],
                    'special': lambda: v in f['special'],
                    'casts': lambda: v in f['casts'], 'nocast': lambda: not f['casts'],
                    'runs': lambda: f['runs'], 'drop': lambda: v in f['drops'],
                    'nodrop': lambda: not [d for d in f['drops'] if not d.endswith('Gil')]}[k]()
        if not good:
            raise SystemExit('strategy entry %s (monster %d): claim "%s" does not hold in this ROM' % (page, m, c))


# ---- layout (the menus' renderer, src/vwf.s: a letter advances its width + 1, an icon 9, a space 4)
S_WHITE, S_DIM, S_GOLD, S_ACC, S_COND, S_RIGHT = 0, 1, 2, 3, 4, 8
X0, XR = 8, 151                 # (the window's text area: x 8 .. 151)
ROW0, ROWN = 4, 16              # (text rows in the body window (0, 3, 20, 15); FF1's header window holds the
                                #   name and the page counter on row 1)
POOL = 188                      # (text tiles a page may take: the renderer's $E0 less the header's)
HEAP = 408                      # (text bytes a page may hold: the renderer's heap to 200 bytes, the name and
                                #   the counter among them, then $D800-$D8FF: best.s sp_draw)
ON_HIT = {'drainhp': 'Drains HP', 'drainmp': 'Drains MP', 'ripper': 'Extra damage', 'heal': 'Heals'}


class Fonts:
    def __init__(s, rom, enc):
        import gfx
        g = gfx.glyphs(rom, enc)
        s.w = [[g[9 * (256 * f + c) + 8] for c in range(256)] for f in (0, 1)]
        s.enc = enc

    def width(s, codes, cond):
        x = 0
        for c in codes:
            w = s.w[1 if cond else 0][c]
            x += 9 if w & 0x80 else (w + 1 if w else 0)
        return max(0, x - 1)

    def text(s, t):
        out = bytearray()
        for ch in t:
            assert ch in s.enc, 'strategy: %r is not in the font' % ch
            out.append(s.enc[ch])
        return bytes(out)


def name_codes(fonts, n):
    """a script name with its [XX] icon -> codes"""
    out = bytearray()
    for k, part in enumerate(re.split(r'\[([0-9A-F]{2})\]', n)):
        out += bytes([int(part, 16)]) if k % 2 else fonts.text(part)
    return bytes(out)


def name_table(fonts):
    """{plain name: codes with its icon} for items and spells (the script's names)"""
    out = {}
    for e in _json('names'):
        plain = re.sub(r'\[[0-9A-F]{2}\]', '', e['en']).strip()
        if plain and plain not in out:
            out[plain] = name_codes(fonts, e['en'].strip())
    return out


def pct(v):
    p = 100 * v / 256
    return '%d%%' % round(p) if p >= 9.95 else '%.1f%%' % p


def data_pages(fonts, f):
    """the data pages: what its hits do, its actions with their chances, its drops with theirs"""
    T = fonts.text
    segs = [(ROW0, X0, S_WHITE, T('On hit'))]
    eff = [ST_WORD[k] for b, k in ST1 + ST2 if k in f['st']] + [ON_HIT[k] for k in ('drainhp', 'drainmp', 'ripper', 'heal') if k in f['special']]
    segs.append((ROW0, XR, S_WHITE | S_RIGHT, T(', '.join(eff) if eff else '-')))
    act = [(ROW0 + 2, X0, S_WHITE, T('Actions'))]
    if not f['acts']:
        act.append((ROW0 + 3, X0, S_WHITE, T('Fight only')))
    else:
        act.append((ROW0 + 2, XR, S_DIM | S_COND | S_RIGHT, T('while it has MP')))
        for k, ((nm, lv), v) in enumerate(f['acts']):
            act.append((ROW0 + 3 + k, X0, S_WHITE, T(nm + (' %d' % lv if lv else ''))))
            act.append((ROW0 + 3 + k, XR, S_WHITE | S_RIGHT, T(pct(v))))
    last = max(r for r, *_ in act)
    drops = sorted(f['drops'].items(), key=lambda kv: -kv[1])
    nm = name_table(fonts)
    def dseg(r0):
        out = [(r0, X0, S_WHITE, T('Drops'))]
        if not drops:
            out.append((r0 + 1, X0, S_WHITE, T('None')))
        for k, (d, v) in enumerate(drops):
            out.append((r0 + 1 + k, X0, S_WHITE, nm[d] if d in nm else T(d)))
            out.append((r0 + 1 + k, XR, S_WHITE | S_RIGHT, T(pct(v))))
        return out
    d = dseg(last + 2)
    if max(r for r, *_ in d) <= ROWN and heap(segs + act + d) <= HEAP:
        return [segs + act + d]
    assert heap(segs + act) <= HEAP and heap(dseg(ROW0)) <= HEAP
    return [segs + act, dseg(ROW0)]


def heap(segs):
    return sum(len(c) + 1 for *_, c in segs)


def wrap(fonts, codes, width):
    words = codes.split(bytes([fonts.enc[' ']]))
    lines, line = [], b''
    sp = bytes([fonts.enc[' ']])
    for w in words:
        t = line + sp + w if line else w
        if fonts.width(t, True) <= width:
            line = t
        else:
            assert line, 'strategy: a word wider than a line'
            lines.append(line)
            line = w
    if line:
        lines.append(line)
    return lines


def encode(fonts, nm, text, page):
    out = bytearray()
    for k, part in enumerate(re.split(r'\{([^}]*)\}', text)):
        if k % 2:
            assert part in nm, 'strategy: entry %s: %r is not a name in the ROM' % (page, part)
            out += nm[part]
        else:
            out += fonts.text(part)
    return bytes(out)


def strategy_pages(fonts, nm, text, page):
    """the text in paragraphs ('\n\n'), the condensed letters, lines of the window's width; pages of at
    most the window's rows and the pool's tiles, broken after a paragraph or a sentence where they can"""
    rows = []                                           # (FF1's page: 'Strategy' on its first row)
    for k, para in enumerate(text.split('\n\n')):
        if k:
            rows.append(b'')
        rows += wrap(fonts, encode(fonts, nm, para, page), XR - X0 + 1)
    cells = lambda ln: (fonts.width(ln, True) + 7) // 8
    pages, cur = [], []
    for ln in rows:
        if cur and (len(cur) >= ROWN - ROW0 or sum(map(cells, cur + [ln])) > POOL
                    or sum(len(x) + 1 for x in cur + [ln]) > HEAP):
            pages.append(cur)
            cur = []
        if not cur and ln == b'':
            continue
        cur.append(ln)
    if cur:
        pages.append(cur)
    if len(pages) == 2:                                 # (two pages: split near the middle, after a
        rs = [ln for ln in rows]                        #   sentence where possible: no lone last line)
        fits = lambda pg: (len(pg) <= ROWN - ROW0 and sum(map(cells, pg)) <= POOL
                           and sum(len(x) + 1 for x in pg) <= HEAP)
        ends = {fonts.enc[c] for c in '.!?:' if c in fonts.enc}
        best = None
        for i in range(1, len(rs)):
            a, b = [x for x in rs[:i]], [x for x in rs[i:]]
            while b and b[0] == b'': b = b[1:]
            while a and a[-1] == b'': a = a[:-1]
            if not a or not b or not fits(a) or not fits(b):
                continue
            pen = abs(len(a) - len(b)) + (0 if a[-1][-1:] and a[-1][-1] in ends else 4)
            if best is None or pen < best[0]:
                best = (pen, a, b)
        if best:
            pages = [best[1], best[2]]
    return [[(ROW0, X0, S_WHITE, fonts.text('Strategy'))] +
            [(ROW0 + 1 + i, X0, S_WHITE | S_COND, ln) for i, ln in enumerate(p) if ln] for p in pages]


def bank_data(rom, enc, first_bank, nbanks):
    """{bank: bytes}: at the first bank's $4000 the index (128 x 3: bank, address), then the entries:
    the page count; per page its segments (row, x, style, codes, 0), a 0 row ending the page"""
    import strategy_en as SE
    fonts = Fonts(rom, enc)
    nm = name_table(fonts)
    by = {}
    for page, m, text, claims in SE.ENTRIES:
        assert m not in by, 'strategy: monster %d twice' % m
        by[m] = (page, text, claims)
    banks = {first_bank: bytearray(3 * 128)}
    cur, idx = first_bank, banks[first_bank]
    for m in range(128):
        f = facts(rom, m)
        pages = data_pages(fonts, f)
        if m in by:
            page, text, claims = by[m]
            check(page, m, claims, f)
            pages += strategy_pages(fonts, nm, text, page)
        blob = bytearray([len(pages)])
        for pg in pages:
            for r, x, st, codes in pg:
                assert 0 not in codes, 'strategy: a 0 code in a segment'
                blob += bytes([r, x, st]) + codes + b'\0'
            blob.append(0)
        if len(banks[cur]) + len(blob) > 0x4000:
            cur += 1
            assert cur < first_bank + nbanks, 'strategy: the pages need more than %d banks' % nbanks
            banks[cur] = bytearray()
        a = 0x4000 + len(banks[cur])
        idx[3 * m:3 * m + 3] = bytes([cur, a & 0xFF, a >> 8])
        banks[cur] += blob
    return {b: bytes(v) for b, v in banks.items()}


if __name__ == '__main__':
    import sys
    sys.path.insert(0, os.path.join(ROOT, 'tools', 'gb')); sys.path.insert(0, HERE)
    import build
    rom = build.Rom(os.path.join(ROOT, 'build', 'ff2_en.nes'))
    names = {e['id']: e['en'] for e in _json('monsters')}
    for m in range(128):
        f = facts(rom, m)
        el = lambda bits: ','.join(k for k, v in EL_BITS.items() if bits & v)
        print('%3d %-16s hp %5d mp %4d hits %d atk %3d df %3d | weak %s res %s abs %s | %s | st %s %s | acts %s | drops %s' % (
            m, names[m], f['hp'], f['mp'], f['hits'], f['atk'], f['df'], el(f['weak']), el(f['strong']), el(f['absorb']),
            ','.join(sorted(f['types'])), ','.join(sorted(f['st'])), ','.join(sorted(f['special'])),
            ' '.join('%s%s:%.0f%%' % (k[0], (' %d' % k[1]) if k[1] else '', 100 * v / 256) for k, v in f['acts']),
            ' '.join('%s:%.1f%%' % (k, 100 * v / 256) for k, v in f['drops'].items())))
