"""FF3 native engine: the Bestiary's Strategy pages (owner, 2026-12-01), laid out at build time.

The words are strategy_en.py's (translations of cour89.com's notes, with this Game Pak's notes); every name
in braces is resolved against the user's ROM (the item / spell names 18/8800, with their in-game icons in
place of the site's marks), and every claim an entry makes is checked against the user's ROM (monster
records 30/8000, their special-attack scripts 30/9200, item sets 10/9B80): the build stops on a mismatch.

Layout: the small font (ui.width) in lines of 144 pixels (the window's cells 1-18), at most 4 icons a line
(ui.s u_text). No credit line in the game (owner, 2026-12-02: docs/credits.md keeps it). Pages
hold up to MAX_LINES lines and as many text tiles as the menus' pool leaves beside the header (ui.s
U_NPOOL); a page break falls between paragraphs or sentences where it can, never leaving a lone line.

Data (banks STR_BANK0..): at STR_BANK0 $4000 an index of 256 x 3 bytes (bank, address; bank 0: none);
an entry: the page count, then per page its line count and lines (a colour byte, 0 white / 1 label, the
codes, 0). An entry never crosses a bank."""
import re
import text
import strategy_en as S

WIDTH = 144
MAX_LINES = 13
POOL = 184                      # ui.s U_NPOOL
HEAD_TILES = 16                 # the header: the name (up to 12 cells) and "n/m" (bst.s st_scr)
EL = {'holy': 0x80, 'earth': 0x40, 'wind': 0x20, 'fire': 0x10, 'ice': 0x08, 'lightning': 0x04, 'dark': 0x02}
ST1 = {'poison': 0x02, 'blind': 0x04, 'mini': 0x08, 'silence': 0x10, 'toad': 0x20, 'stone': 0x40, 'death': 0x80}
ST2 = {'paralysis': 0x80, 'sleep': 0x40, 'confusion': 0x20, 'gradual-stone': 0x06}
GLARE = {0x3E: 'Glare(stone)', 0x44: 'Glare(sleep)', 0x45: 'Glare(confusion)'}


def plain(b):
    """a name's letters without its icon / leading blanks"""
    return re.sub(r'^(\[[0-9A-F]{2}\])?\s*', '', text.decode(b)).strip()


def names(rom):
    """{name: its codes (icon kept, leading blank dropped)} for items and spells 0-255"""
    out = {}
    for i in range(256):
        b = text.item_name(rom, i).lstrip(b'\xff')
        n = plain(b)
        if n and n not in out:
            out[n] = b
    return out


def attack_name(rom, x):
    """a special-attack script entry's name (spells and abilities: names 18/8800 $C8 + x)"""
    if x in GLARE:
        return GLARE[x]
    return plain(text.raw_string(rom, 'names8800', 0xC8 + x))


def facts(rom, m):
    r = rom.b(0x30, 0x8000 + 16 * m, 16)
    sc = rom.b(0x30, 0x9200 + 8 * r[14], 8)
    st = r[10]
    if st & 1:
        sts = {k for k, v in ST2.items() if st & v}
    else:
        sts = {k for k, v in ST1.items() if st & v}
    items = rom.b(0x10, 0x9B80 + 8 * (r[15] & 0x1F), 8)
    return dict(hits=rom.b(0x30, 0x9000 + 3 * r[9], 1)[0], hp=r[1] | r[2] << 8, weak=r[5], resist=r[11] & ~r[5] & 0xFE,
                absorb=(r[11] & ~r[5] & 0xFE) if r[13] & 1 else 0, st=sts,
                casts={attack_name(rom, x) for x in sc} if r[3] else set(),
                drops=[plain(text.item_name(rom, i)) for i in items if i] if r[15] >> 5 else [],
                steal=[plain(text.item_name(rom, i)) for i in items[:4] if i])


def in_battles(rom):
    """every monster in any of FF3's 512 battles' monster sets (2E/8000 -> 2E/8400 + 6 set, ids at + 2..5; any
    slot, a slot of count 0 too: a monster's Summoning Magic calls from its own set, btlmagic.s eff_summon)"""
    bt, st = rom.b(0x2E, 0x8000, 0x400), rom.b(0x2E, 0x8400, 0x600)
    return {st[6 * bt[2 * i] + 2 + k] for i in range(512) for k in range(4)}


def check(rom, page, m, claims, f):
    for c in [c.strip() for c in claims.split(';') if c.strip()]:
        k, _, v = c.partition(':')
        ok = {'weak': lambda: f['weak'] & EL[v], 'resist': lambda: f['resist'] & EL[v],
              'absorb': lambda: f['absorb'] & EL[v], 'noweak': lambda: not f['weak'],
              'undead': lambda: f['weak'] & 0x80, 'st': lambda: v in f['st'], 'nost': lambda: not f['st'],
              'casts': lambda: v in f['casts'], 'nocast': lambda: not f['casts'],
              'drop': lambda: v in f['drops'], 'steal': lambda: v in f['steal'],
              'resistall': lambda: f['resist'] & 0xFE == 0xFE, 'nobattle': lambda: m not in in_battles(rom)}
        if c.startswith('hp='):
            good = f['hp'] == int(c[3:])
        elif c.startswith('hits='):
            good = f['hits'] == int(c[5:])
        elif c.startswith('hp<'):
            good = f['hp'] < int(c[3:])
        elif c.startswith('hp>'):
            good = f['hp'] > int(c[3:])
        else:
            assert k in ok, 'strategy: page %d: unknown claim %r' % (page, c)
            good = ok[k]()
        assert good, 'strategy: page %d (monster $%02X): %r is not true of the ROM (%s)' % (page, m, c, f)


def encode(s, nm, page):
    """text with {Name}s -> codes"""
    out = bytearray()
    for k, part in enumerate(re.split(r'\{([^}]*)\}', s)):
        if k % 2:
            assert part in nm, 'strategy: page %d: %r is not a name in the ROM' % (page, part)
            out += nm[part]
        else:
            for ch in part:
                assert ch in text.ENC, 'strategy: page %d: %r is not in the font' % (page, ch)
            out += text.encode(part)
    return bytes(out)


def wrap(para, width):
    """codes -> lines (greedy by pixels; words split at spaces)"""
    words = para.split(b'\xff')
    lines, line = [], b''
    for w in words:
        t = line + b'\xff' + w if line else w
        if width(t) <= WIDTH:
            line = t
        else:
            assert line, 'strategy: a word wider than a line'
            lines.append(line)
            line = w
    if line:
        lines.append(line)
    for ln in lines:
        assert width(ln) <= WIDTH and sum(1 for c in ln if 0x50 <= c < 0x80) <= 4
    return lines


def cells(ln, width):
    w = width(ln)                   # (counted whole: an icon's cell may take a pool tile too)
    return (w + 6) // 8 if w else 0


def paginate(paras, width):
    """[(colour, [lines])] -> pages of (colour, line) rows; a blank row between paragraphs. Rows carry
    (colour, line, paragraph end, sentence end); a page break goes after a paragraph where it can, else
    after a sentence, and the last two pages are balanced (no page of the credit alone)"""
    rows = []
    for k, (col, lines) in enumerate(paras):
        if k:
            rows.append((0, b'', True, True, True))
        for i, ln in enumerate(lines):
            rows.append((col, ln, i == len(lines) - 1, ln[-1:] in (b'\xbe', b'\xc4', b'\xc5'), i == 0))

    def fits(rs):
        return len(rs) <= MAX_LINES and sum(cells(r[1], width) for r in rs) <= POOL - HEAD_TILES

    def trim(rs):
        while rs and rs[0][1] == b'': rs = rs[1:]
        while rs and rs[-1][1] == b'': rs = rs[:-1]
        return rs

    # the fewest pages; among those the best breaks (after a paragraph 0, a sentence 3, else 12) and
    # pages of even length; the credit is never a page of its own
    n_rows = len(rows)
    best = {n_rows: (0, 0, None)}
    for i in range(n_rows - 1, -1, -1):
        if rows[i][1] == b'':
            best[i] = best[i + 1]
            continue
        cand = None
        for j in range(i + 1, n_rows + 1):
            pg = trim(rows[i:j])
            if not fits(pg):
                break
            pen = 0 if j == n_rows or rows[j - 1][2] else 3 if rows[j - 1][3] else 12
            if j < n_rows and not rows[j - 1][2] and (rows[j][2] or rows[j - 1][4]):
                pen += 40                   # (a paragraph's last line alone at a page's top, or its first
                                            #   alone at a page's foot)
            if j == n_rows and i > 0 and all(r[0] == 1 for r in pg) and len(pg) <= 2:
                pen += 40
            if j < n_rows:
                pen += (MAX_LINES - 3 - len(pg)) ** 2 // 4
            np_, cost, _ = best[j]
            c = (np_ + 1, cost + pen, j)
            if cand is None or c[:2] < cand[:2]:
                cand = c
        assert cand, 'strategy: a row that fits no page'
        best[i] = cand
    pages, i = [], 0
    while i < n_rows:
        if rows[i][1] == b'':
            i += 1
            continue
        j = best[i][2]
        pages.append(trim(rows[i:j]))
        i = j
    return [[(r[0], r[1]) for r in p] for p in pages]


UP_WHITE, UP_LABEL, UP_YELLOW, UP_GREEN, UP_GREY, UP_RED = 1, 2, 3, 4, 5, 6     # ui.s palettes
RIGHT = 0x80                    # (a segment's attribute: x is its right edge)
EL_ORDER = ('fire', 'ice', 'lightning', 'wind', 'earth', 'holy', 'dark')
# the elements' glyphs (our own drawing: FF3 has no element icons), 8 x 8, and their colours
EL_GLYPH = {
    'fire': ((31, 15, 5), ["...#....", "..##....", "..###.#.", ".#####..", ".##.###.", "###.###.", ".#####..", "..###..."]),
    'ice': ((17, 27, 31), ["...#....", "#..#..#.", ".#.#.#..", "..###...", "#######.", "..###...", ".#.#.#..", "#..#..#."]),
    'lightning': ((31, 28, 7), ["....##..", "...##...", "..##....", ".######.", "....##..", "...##...", "..##....", ".#......"]),
    'wind': ((15, 28, 17), ["........", ".####...", "#....#..", "..###.#.", ".#...#..", "..##.#..", "....#...", "........"]),
    'earth': ((25, 18, 11), ["........", "...##...", "..####..", ".###.##.", "######.#", "#.######", "########", "........"]),
    'holy': ((31, 31, 25), ["...#....", "...#....", "#######.", "...#....", "...#....", "...#....", "...#....", "........"]),
    'dark': ((23, 15, 31), ["..###...", ".##.....", "##......", "##......", "##......", ".##.....", "..###...", "........"]),
}
ST_WORDS = {'poison': 'Poison', 'blind': 'Blind', 'mini': 'Mini', 'silence': 'Silence', 'toad': 'Toad',
            'stone': 'Stone', 'death': 'Death', 'paralysis': 'Paralysis', 'sleep': 'Sleep',
            'confusion': 'Confusion', 'gradual-stone': 'Petrifying'}
DROP_W = (48, 48, 48, 48, 24, 24, 12, 4)    # FF3's drop table (btlwin.s drop_t), of 256
# whether a defeated monster drops anything (35/BC7E): random 0..6 (fix:FBEF, rounded) below the item byte's top
# three bits; FF3's random table is a permutation of 0..255, so these are exact, of 256
DROP_ROLL = (0, 21, 64, 107, 149, 192, 235, 256)
STEAL_W = (48, 48, 48, 112)                 # Steal (btlact2.s act_steal), of 256
EL_X0, EL_DX, EL_ROW = 8, 21, 3             # the element row: glyph sprites on row 3, marks on row 4


def el_tiles():
    """7 sprite tile pairs (GB 2bpp: colour 3 the glyph, colour 1 its shadow down-right; a blank tile below, the
    menus' sprites being 8 x 16) and 7 OBJ palettes"""
    tiles, pals = bytearray(), bytearray()
    for e in EL_ORDER:
        (r, g, b), rows = EL_GLYPH[e]
        px = [[0] * 9 for _ in range(9)]
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == '#':
                    px[y + 1][x + 1] = px[y + 1][x + 1] or 1
        for y, row in enumerate(rows):
            for x, ch in enumerate(row):
                if ch == '#':
                    px[y][x] = 3
        for y in range(8):
            lo = sum(1 << (7 - x) for x in range(8) if px[y][x] & 1)
            hi = sum(1 << (7 - x) for x in range(8) if px[y][x] & 2)
            tiles += bytes([lo, hi])
        tiles += bytes(16)              # (the menus' sprites are 8 x 16: the tile below blank)
        for c in ((0, 0, 0), (0, 0, 3), (12, 12, 12), (r, g, b)):
            v = c[0] | c[1] << 5 | c[2] << 10
            pals += bytes([v & 255, v >> 8])
    return bytes(tiles), bytes(pals)


def fix(b):
    """codes the small font draws: the English insert's $C9 ("'s" as one tile) as ' and s"""
    return b.replace(bytes([text.LIG_S]), text.APOS_S)


def ab_codes(rom, x):
    raw = text.raw_string(rom, 'names8800', 0xC8 + x)
    return fix(bytes(c for c in raw if c >= 0x50))


_ORDER = {}


def in_order(rom):
    """the monsters that use their script in order (31/A866: battles whose count byte, 2E/8000 + 2 id + 1, has
    bit 6 set - FF3's boss battles), and are met in no random encounter (the groups the world maps and dungeon
    maps use: 2E/9D40, 2E/9CF0, 2E/9D00, 2E/92F0; 8 battle ids a group at 2E/94F0, + 256 outside world 0)"""
    if id(rom) in _ORDER:
        return _ORDER[id(rom)]
    bt, st, cn = rom.b(0x2E, 0x8000, 0x400), rom.b(0x2E, 0x8400, 0x600), rom.b(0x2E, 0x8A00, 0x100)

    def mons(i):
        c = bt[2 * i + 1]
        ms, cnt = st[6 * bt[2 * i] + 2:6 * bt[2 * i] + 6], cn[4 * (c & 0x3F):4 * (c & 0x3F) + 4]
        return {ms[k] for k in range(4) if cnt[k]}, bool(c & 0x40)
    sets, one = rom.b(0x2E, 0x94F0, 0x800), rom.b(0x2E, 0x9D40, 16)
    reach = set()
    for g, offs in ([(g, (0,)) for g in list(one[0:2]) + list(rom.b(0x2E, 0x9CF0, 16))] +
                    [(g, (256,)) for g in list(one[2:6]) + list(rom.b(0x2E, 0x9D00, 64))] +
                    [(g, (0, 256)) for g in rom.b(0x2E, 0x92F0, 0x200)]):
        reach |= {b + o for b in sets[8 * g:8 * g + 8] for o in offs}
    flagged, rnd = set(), set()
    for i in range(512):
        ms, f = mons(i)
        if f:
            flagged |= ms
        elif i in reach:
            rnd |= ms
    _ORDER[id(rom)] = flagged - rnd
    return _ORDER[id(rom)]


def data_pages(rom, m, width):
    """the monster's data pages: [(flags, [(row, x, attr, codes)])]; flags bit 0: the element row"""
    r = rom.b(0x30, 0x8000 + 16 * m, 16)
    f = facts(rom, m)
    enc = text.encode
    pct = lambda v: enc('%d%%' % int(v + 0.5))
    a = []
    for k, e in enumerate(EL_ORDER):
        bit = EL[e]
        mk, col = (('Weak', UP_GREEN) if f['weak'] & bit else ('Abs', UP_RED) if f['absorb'] & bit else
                   ('Res', UP_GREY) if f['resist'] & bit else ('-', UP_WHITE))
        cx = EL_X0 + k * EL_DX + 9
        a.append((EL_ROW + 1, cx - width(enc(mk)) // 2, col, enc(mk)))
    hits = f['hits']
    a.append((6, 8, UP_LABEL, enc('Attack')))
    att = '%d hit%s' % (hits, '' if hits == 1 else 's')
    sts = [ST_WORDS[k] for k in ('poison', 'blind', 'mini', 'silence', 'toad', 'stone', 'death', 'paralysis',
                                  'sleep', 'confusion', 'gradual-stone') if k in f['st']]
    if sts and width(enc(att + ', ' + ', '.join(sts))) <= 152 - 56:
        a.append((6, 56, UP_WHITE, enc(att + ', ' + ', '.join(sts))))
        row = 7
    else:
        a.append((6, 56, UP_WHITE, enc(att)))
        row = 7
        if sts:
            a.append((7, 56, UP_WHITE, enc(', '.join(sts))))
            row = 8
    cp = rom.b(0x39, 0xB2AE + m, 1)[0]
    a.append((row, 8, UP_LABEL, enc('Capacity')))
    a.append((row, 152, UP_WHITE | RIGHT, enc(str(cp))))
    row += 2
    rate = r[3]
    sc = list(rom.b(0x30, 0x9200 + 8 * r[14], 8))
    a.append((row, 8, UP_LABEL, enc('Uses')))
    if not rate:
        a.append((row, 40, UP_WHITE, enc('Fight only')))
    elif m in in_order(rom) and len(set(sc)) > 1:
        a.append((row, 40, UP_WHITE, enc('In this order, %d%% of turns' % rate)))
        for k, x in enumerate(sc):
            rr, cx = row + 1 + k // 2, 8 + (k % 2) * 72
            a.append((rr, cx, UP_YELLOW, enc(str(k + 1))))
            nmc = ab_codes(rom, x)
            assert width(nmc) <= 64, 'strategy: monster $%02X: %r too wide for two columns' % (m, nmc)
            a.append((rr, cx + 8, UP_WHITE, nmc))
    else:
        agg = {}
        for x in sc:
            key = ab_codes(rom, x)
            agg[key] = agg.get(key, 0) + rate / 8
        rows = sorted(agg.items(), key=lambda t: -t[1]) + [(enc('Fight'), 100 - rate)]
        for k, (nmc, v) in enumerate(rows):
            a.append((row + 1 + k, 16, UP_WHITE, nmc))
            a.append((row + 1 + k, 152, UP_YELLOW | RIGHT, pct(v)))
    assert max(s_[0] for s_ in a) <= 16, 'strategy: monster $%02X: its data page runs past row 16' % m
    pages = [(1, a)]
    items = rom.b(0x10, 0x9B80 + 8 * (r[15] & 0x1F), 8)

    def pc1(v):                                 # under 10%: one decimal (a drop can be 0.1%)
        return enc('%d%%' % int(v + 0.5)) if v >= 9.95 else enc('%.1f%%' % v)

    def block(label, ws, scale):
        agg = {}
        for i, w in zip(items, ws):
            if i and scale:                     # (item 0: nothing - Steal fails, no drop)
                agg[i] = agg.get(i, 0) + w
        out = [(label, None)]
        for i, w in sorted(agg.items(), key=lambda t: -t[1]):
            nmc = fix(text.item_name(rom, i).lstrip(b'\xff'))
            v = pc1(w * scale * 100 / 65536)
            assert 16 + width(nmc) + 4 <= 152 - width(v), 'strategy: %r too wide' % nmc
            out.append((nmc, v))
        if not agg:
            out.append((enc('None'), b''))
        return out
    b_, row = [], 3
    # Drops: the chance a defeated monster leaves each item (the roll, then the slot); Steal: which item a
    # successful Steal takes (its success depends on the thief's level and job level, not on the monster)
    for blk in (block('Drops', DROP_W, DROP_ROLL[r[15] >> 5]), block('Steal', STEAL_W, 256)):
        if b_ and row + len(blk) - 1 > 16:
            if row - 1 + len(blk) - 1 <= 16:    # fits without the blank row between the blocks
                row -= 1
            else:
                pages.append((0, b_))
                b_, row = [], 3
        for k, (nmc, v) in enumerate(blk):
            if v is None:
                b_.append((row, 8, UP_LABEL, enc(nmc)))
            else:
                b_.append((row, 16, UP_WHITE, nmc))
                if v:
                    b_.append((row, 152, UP_YELLOW | RIGHT, v))
            row += 1
        row += 1
    pages.append((0, b_))
    return pages


def page_bytes(flags, segs):
    b = bytearray([flags])
    for row, x, attr, codes in segs:
        assert sum(1 for c in codes if 0x50 <= c < 0x80) <= 4
        b += bytes([row, x, attr]) + codes + b'\0'
    return bytes(b + b'\xff')


def build(rom, width, bank0):
    """every monster's pages after its picture: its data pages (from the ROM), then its strategy (if any)"""
    nm = names(rom)
    seen = set()
    strat = {}
    for page, m, body, claims in S.ENTRIES:
        assert m not in seen, 'strategy: monster $%02X twice' % m
        seen.add(m)
        check(rom, page, m, claims, facts(rom, m))
        strat[m] = paginate([(0, wrap(encode(body, nm, page), width))], width)
    entries = {}
    for m in range(N_MON):
        pages = [page_bytes(fl, sg) for fl, sg in data_pages(rom, m, width)]
        for p in strat.get(m, []):
            pages.append(page_bytes(0, [(3 + k, 8, UP_WHITE, ln) for k, (col, ln) in enumerate(p)]))
        assert len(pages) <= 8, 'strategy: monster $%02X: %d pages' % (m, len(pages))
        entries[m] = bytes([len(pages)]) + b''.join(pages)
    tiles, pals = el_tiles()
    banks = {bank0: bytearray(0x400)}
    idx = banks[bank0]
    idx[EL_TILES - 0x4000:EL_TILES - 0x4000 + len(tiles)] = tiles
    idx[EL_PALS - 0x4000:EL_PALS - 0x4000 + len(pals)] = pals
    bank, data = bank0, banks[bank0]
    for m in sorted(entries):
        e = entries[m]
        if len(data) + len(e) > 0x4000:
            bank += 1
            data = banks.setdefault(bank, bytearray())
        a = 0x4000 + len(data)
        data += e
        idx[3 * m:3 * m + 3] = bytes([bank, a & 255, a >> 8])
    for b in banks.values():
        b.extend(bytes(0x4000 - len(b)))
    return banks, {m: e[0] for m, e in entries.items()}


N_MON = 0xE7                    # FF3's monsters $00-$E6 (bst.s BS_N)
EL_TILES = 0x4300               # (STR_BANK0: the element glyphs' tiles, 7 x 2 x 16)
EL_PALS = 0x43E0                #   their OBJ palettes, 7 x 8


if __name__ == '__main__':
    import sys, os
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
    from data import Rom
    import ui
    rom = Rom(os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'build', 'ff3_en.nes'))
    banks, npages = build(rom, ui.width, 130)
    print('banks', sorted(banks), 'pages', sum(npages.values()), 'max', max(npages.values()))
    if len(sys.argv) > 1:
        m = int(sys.argv[1], 0)
        nm = names(rom)
        for page, mm, body, claims in S.ENTRIES:
            if mm == m:
                for k, p in enumerate(paginate([(0, wrap(encode(body, nm, page), ui.width))], ui.width)):
                    print('--- page', k + 1)
                    for col, ln in p: print('%s %3d %s' % ('*' if col else ' ', cells(ln, ui.width), text.decode(ln)))
