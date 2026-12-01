"""FF3 native engine: the Bestiary's Strategy pages (owner, 2026-12-01), laid out at build time.

The words are strategy_en.py's (translations of cour89.com's notes, with this Game Pak's notes); every name
in braces is resolved against the user's ROM (the item / spell names 18/8800, with their in-game icons in
place of the site's marks), and every claim an entry makes is checked against the user's ROM (monster
records 30/8000, their special-attack scripts 30/9200, item sets 10/9B80): the build stops on a mismatch.

Layout: the small font (ui.width) in lines of 144 pixels (the window's cells 1-18), at most 4 icons a line
(ui.s u_text); the text, then "Note: ..." and the credit as paragraphs of their own (label colour). Pages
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
    return dict(hp=r[1] | r[2] << 8, weak=r[5], resist=r[11] & ~r[5] & 0xFE,
                absorb=(r[11] & ~r[5] & 0xFE) if r[13] & 1 else 0, st=sts,
                casts={attack_name(rom, x) for x in sc} if r[3] else set(),
                drops=[plain(text.item_name(rom, i)) for i in items])


def check(rom, page, m, claims, f):
    for c in [c.strip() for c in claims.split(';') if c.strip()]:
        k, _, v = c.partition(':')
        ok = {'weak': lambda: f['weak'] & EL[v], 'resist': lambda: f['resist'] & EL[v],
              'absorb': lambda: f['absorb'] & EL[v], 'noweak': lambda: not f['weak'],
              'undead': lambda: f['weak'] & 0x80, 'st': lambda: v in f['st'], 'nost': lambda: not f['st'],
              'casts': lambda: v in f['casts'], 'nocast': lambda: not f['casts'],
              'drop': lambda: v in f['drops'], 'steal': lambda: v in f['drops'][:4]}
        if c.startswith('hp<'):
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


def build(rom, width, bank0):
    nm = names(rom)
    seen = set()
    entries = {}
    for page, m, body, note, claims in S.ENTRIES:
        assert m not in seen, 'strategy: monster $%02X twice' % m
        seen.add(m)
        check(rom, page, m, claims, facts(rom, m))
        paras = [(0, wrap(encode(body, nm, page), width))]
        if note:
            paras.append((1, wrap(encode('Note: ' + note, nm, page), width)))
        paras.append((1, wrap(encode(S.CREDIT, nm, page), width)))
        pages = paginate(paras, width)
        assert len(pages) <= 9, 'strategy: page %d: %d pages' % (page, len(pages))
        b = bytearray([len(pages)])
        for p in pages:
            b.append(len(p))
            for col, ln in p:
                b += bytes([col]) + ln + b'\0'
        entries[m] = bytes(b)
    banks = {bank0: bytearray(0x300)}
    idx = banks[bank0]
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
        for page, mm, body, note, claims in S.ENTRIES:
            if mm == m:
                paras = [(0, wrap(encode(body, nm, page), ui.width))]
                if note: paras.append((1, wrap(encode('Note: ' + note, nm, page), ui.width)))
                paras.append((1, wrap(encode(S.CREDIT, nm, page), ui.width)))
                for k, p in enumerate(paginate(paras, ui.width)):
                    print('--- page', k + 1)
                    for col, ln in p: print('%s %3d %s' % ('*' if col else ' ', cells(ln, ui.width), text.decode(ln)))
