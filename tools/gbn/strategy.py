"""FF1 native engine: the Bestiary's Strategy pages (owner, 2026-12-02; FF3's design, docs/bestiary-strategy.md
on the FF3 work and the prompt docs/bestiary-strategy-prompt.md), laid out at build time.

The words are strategy_en.py's: fight strategies for FF1's monsters as this game plays them, begun as
translations of the 攻略法 notes of "ファイナルファンタジー1 完全攻略" (cour89.com/ff1/, a guide to the PSP /
mobile releases; credited in docs/credits.md, not in the game) and set to the user's ROM. Every name in braces
is resolved against the game's own item / weapon / armour / spell names (drawn with their icons), and every
claim an entry makes is checked against the user's ROM (the enemy records, AI records, weapon records): the
build stops on a mismatch, an unknown name or a character the small font cannot draw.

Layout: the battle's small font (battle.vwf_source; a glyph's width + 1, a blank 3 pixels), lines of 144
pixels, 6 lines a page (extras.s bd_strat: a line every other row, tiles $92-$FD). A page breaks after a
paragraph or a sentence where it can and never leaves one line alone on a page.

Data (banks STR_BANK0..): at STR_BANK0 $4000 an index of 128 x 3 bytes (bank, address; bank 0: none); an
entry: the page count, a pointer per page, the pages (lines with $0A between, 0 at the end). An entry never
crosses a bank."""
import re
import battle, names, text

STR_BANK0 = 220                                 # (on to 231 at most: 119-215 are the post-game's banks)
WIDTH, LINES = 144, 6
ELEM = {'status': 0x01, 'stone': 0x02, 'time': 0x04, 'death': 0x08, 'fire': 0x10, 'ice': 0x20, 'bolt': 0x40,
        'earth': 0x80}
CAT = {'dragon': 0x02, 'giant': 0x04, 'undead': 0x08, 'were': 0x10, 'water': 0x20, 'mage': 0x40, 'regen': 0x80}
AIL = ['death', 'stone', 'poison', 'blind', 'numb', 'sleep', 'mute', 'confuse']   # FF1's ailment bits 0-7


def glyphs(rom, ff3):
    """{code: (width, 8 row bytes)}: the battle's small font ($21-$93) and the icons ($01-$1F, their tiles'
    low plane as the battle draws them; White Magic as its battle copy, code 2)"""
    src = battle.vwf_source()
    nums = [int(x) for x in re.findall(r'\d+', src.split(':', 1)[1])]
    out = {}
    for i, code in enumerate(range(0x21, 0x94)):
        g = nums[9 * i:9 * i + 9]
        out[code] = (g[0], bytes(g[1:]))
    cgb = text.font_banks(rom, ff3)[1]
    for code in range(1, 0x20):
        src_code = 2 if code == 3 else code
        out[code] = (8, bytes(cgb[16 * src_code + 2 * y] for y in range(8)))
    return out


def glyph_source(rom, ff3):
    """sg_glyphs (extras.s sg_line): codes $01-$93, 9 bytes each (width, 8 rows)"""
    g = glyphs(rom, ff3)
    b = bytearray()
    for code in range(1, 0x94):
        w, rows = g.get(code, (0, bytes(8)))
        b += bytes([w]) + rows
    return 'section bank 107, $77B4\nsg_glyphs:\n' + ''.join(
        '            db ' + ', '.join(str(v) for v in b[k:k + 18]) + '\n' for k in range(0, len(b), 18))


def name_table(rom):
    """{name: its codes (icon first)} for the key items, items, weapons, armour and spells"""
    import ff1_items
    out = {}
    for k, n in ff1_items.T.items():
        if n and 1 <= k <= 255 and n not in out:
            out[n] = names.name_codes(rom, k)
    return out


def facts(rom, img, e):
    st = img[0x0C00 + 20 * e:0x0C00 + 20 * e + 20]
    f = dict(hp=st[4] | st[5] << 8, exp=st[0] | st[1] << 8, gil=st[2] | st[3] << 8, hits=max(1, st[10]),
             dmg=st[12], weak=st[18], resist=st[19], cat=st[16], df=st[9], ev=st[8], acc=st[11], mdef=st[17], st={AIL[b] for b in range(8) if st[15] >> b & 1},
             casts=set(), spells=set(), skills=set(), magic=0, skill=0)
    if st[7] != 0xFF:
        rec = img[0x1600 + 16 * st[7]:0x1600 + 16 * st[7] + 16]
        plain = lambda b: re.sub(r'^[\x00-\x1f]', '', b.decode('latin1'))
        sp = {plain(battle_name(img, x)) for x in rec[2:10] if x != 0xFF}
        ab = set()
        for x in rec[11:15]:                        # (a skill also by its effect: Glare(stone), ...)
            if x == 0xFF: continue
            n = plain(battle_name(img, 0x42 + x)); ab.add(n)
            r = img[0x1900 + 8 * (0x42 + x):0x1900 + 8 * (0x42 + x) + 8]
            if r[4] == 3: ab |= {'%s(%s)' % (n, AIL[b]) for b in range(8) if r[1] >> b & 1}
            elif r[4] == 1: ab.add('%s(damage)' % n)
        if rec[0] and sp: f['spells'] = sp; f['magic'] = rec[0]
        if rec[1] and ab: f['skills'] = ab; f['skill'] = rec[1]
        f['casts'] = f['spells'] | f['skills']
    return f


def battle_name(img, k):
    import bestiary
    return bestiary.strtab_get(img, 0x7400, k)


def weapon(rom, nm):
    """weapon nm's (element, category) from its record"""
    import ff1_items
    eq = names.equip_tables(rom)
    for k, n in ff1_items.T.items():
        if n == nm and 28 <= k <= 67:
            w = eq['wstat'][8 * (k - 28):8 * (k - 28) + 8]
            return w[4], w[5]
    raise SystemExit('strategy: no weapon named %r' % nm)


def item_spell(rom, item, spell):
    """weapon / armour `item` casts `spell` when used (its record's spell byte: the spell's index + 1)"""
    import ff1_items
    eq = names.equip_tables(rom)
    for k, n in ff1_items.T.items():
        if n != item: continue
        b = eq['wstat'][8 * (k - 28) + 3] if 28 <= k <= 67 else (eq['astat'][4 * (k - 68) + 3] if 68 <= k <= 107 else 0)
        return b and ff1_items.T.get(176 + b - 1) == spell
    raise SystemExit('strategy: no item named %r' % item)


def check(rom, page, e, claims, f):
    for c in [c.strip() for c in claims.split(';') if c.strip()]:
        k, _, v = c.partition(':')
        if k == 'weak': good = f['weak'] & ELEM[v]
        elif k == 'resist': good = f['resist'] & ELEM[v]
        elif k == 'noweak': good = not f['weak']
        elif k == 'cat': good = f['cat'] & CAT[v]
        elif k == 'st': good = v in f['st']
        elif k == 'nost': good = not f['st']
        elif k == 'casts': good = v in f['casts']
        elif k == 'nocast': good = not f['casts']
        elif k == 'good':                           # a weapon whose element it is weak to or whose
            el, ca = weapon(rom, v)                 #   category it has
            good = (el & f['weak']) or (ca & f['cat'])
        elif k == 'noresist': good = not f['resist'] & ELEM[v]
        elif k == 'uses':                           # an item that casts a spell when used: uses:Item=Spell
            good = item_spell(rom, *v.split('='))
        elif k == 'bad':                            # a weapon of an element it resists
            el, ca = weapon(rom, v)
            good = el & f['resist']
        elif re.match(r'(hp|hits|exp|gil|dmg|df|ev|acc|mdef)[=<>]', c):
            m = re.match(r'(hp|hits|exp|gil|dmg|df|ev|acc|mdef)([=<>])(\d+)$', c)
            assert m, c
            a, op, n = f[m.group(1)], m.group(2), int(m.group(3))
            good = a == n if op == '=' else (a < n if op == '<' else a > n)
        else:
            raise SystemExit('strategy page %d: unknown claim %r' % (page, c))
        if not good:
            raise SystemExit('strategy page %d (monster %d): claim %r does not hold (%r)' % (page, e, c, f))


def encode(s, nt, page):
    """the text's codes: {Name} as the game's codes (icon first), letters as the font's"""
    out = bytearray()
    for part in re.split(r'(\{[^}]+\})', s):
        if part.startswith('{'):
            n = part[1:-1]
            if n not in nt:
                raise SystemExit('strategy page %d: unknown name %r' % (page, n))
            out += nt[n]
        else:
            out += bytes(text.code_of(ch) for ch in part)
    return bytes(out)


def width(codes, g):
    w = 0
    for c in codes:
        if c == 0x20: w += 3
        else:
            if c not in g or not g[c][0]:
                raise SystemExit('strategy: no glyph for code %02X' % c)
            w += g[c][0] + 1
    return w - 1 if w else 0


def wrap(codes, g):
    """greedy lines of WIDTH pixels; a name's icon stays with its name"""
    words = codes.split(b' ')
    lines, cur = [], b''
    for wd in words:
        t = cur + b' ' + wd if cur else wd
        if cur and width(t, g) > WIDTH:
            lines.append(cur); cur = wd
        else:
            cur = t
    if cur: lines.append(cur)
    for ln in lines:
        assert width(ln, g) <= WIDTH, ln
    return lines


def layout(txt, nt, g, page):
    """the pages: paragraphs ('\\n') wrapped; pages of LINES lines broken after a paragraph, else after a
    sentence's end, never leaving a lone line"""
    lines, ends = [], []                            # ends[i]: line i ends a paragraph (2) / a sentence (1)
    for para in txt.split('\n'):
        cod = encode(para.strip(), nt, page)
        groups = [cod]
        if len(wrap(cod, g)) > LINES:               # (longer than a page: in groups of whole sentences,
            sents = re.split(rb'(?<=[.!?]) ', cod)  #   each within a page, so pages end at a sentence)
            groups, cur = [], b''
            for st in sents:
                t = cur + b' ' + st if cur else st
                if cur and len(wrap(t, g)) > LINES:
                    groups.append(cur); cur = st
                else:
                    cur = t
            groups.append(cur)
        for gi, grp in enumerate(groups):
            ls = wrap(grp, g)
            for i, ln in enumerate(ls):
                lines.append(ln)
                ends.append((2 if gi == len(groups) - 1 else 1) if i == len(ls) - 1 else
                            (1 if ln.rstrip().endswith((b'.', b'!', b'?')) else 0))
    n = len(lines)
    INF = float('inf')
    best = [(INF, None)] * (n + 1)                  # best[j]: (cost, cut before j) for lines[:j]
    best[0] = (0, None)
    for j in range(1, n + 1):
        for k in range(max(0, j - LINES), j):
            if best[k][0] == INF: continue
            size = j - k
            c = best[k][0] + 1000                   # (fewest pages first)
            if j < n:                               # (where this page ends)
                c += {2: 0, 1: 30, 0: 200}[ends[j - 1]]
            if size == 1 and n > 1: c += 600        # (no lone line on a page)
            c += (LINES - size) * (LINES - size)    # (pages evenly filled)
            if c < best[j][0]: best[j] = (c, k)
    cuts, j = [], n
    while j: cuts.append(j); j = best[j][1]
    cuts = [0] + cuts[::-1]
    pages = [lines[cuts[i]:cuts[i + 1]] for i in range(len(cuts) - 1)]
    return pages


def banks(rom, ff3, img):
    """{bank: bytes} of the Strategy data"""
    import strategy_en as S
    g = glyphs(rom, ff3)
    nt = name_table(rom)
    seen = set()
    entries = {}
    for page, e, txt, claims in S.ENTRIES:
        assert e not in seen, 'strategy: monster %d twice' % e
        seen.add(e)
        check(rom, page, e, claims, facts(rom, img, e))
        pgs = layout(txt, nt, g, page)
        assert pgs and len(pgs) <= 8, (page, len(pgs))
        blob = bytearray([len(pgs)])
        body = bytearray()
        for p in pgs:
            t = b'\n'.join(p) + b'\0'
            assert len(t) <= 320, (page, len(t))    # (extras.s copies BSD_MAX bytes)
            body.append(len(t))
            body += t
        entries[e] = pgs
    out = {STR_BANK0: bytearray(b'\xff' * 0x4000)}
    idx = out[STR_BANK0]
    idx[0:384] = bytes(384)
    bk, at = STR_BANK0, 0x4180
    for e in sorted(entries):
        pgs = entries[e]
        texts = [b'\n'.join(p) + b'\0' for p in pgs]
        size = 1 + 2 * len(texts) + sum(len(t) for t in texts)
        if at + size + 320 > 0x8000:                # (extras.s copies BSD_MAX bytes past a page's start)
            bk += 1; at = 0x4000
            out[bk] = bytearray(b'\xff' * 0x4000)
        blob = bytearray([len(texts)])
        p0 = at + 1 + 2 * len(texts)
        body = bytearray()
        for t in texts:
            blob += (p0 + len(body)).to_bytes(2, 'little'); body += t
        blob += body
        out[bk][at - 0x4000:at - 0x4000 + len(blob)] = blob
        idx[3 * e:3 * e + 3] = bytes([bk]) + at.to_bytes(2, 'little')
        at += len(blob)
    return out


def preview(rom, ff3, img, e):
    """the pages of monster e as text (for checking the layout)"""
    import strategy_en as S
    g = glyphs(rom, ff3); nt = name_table(rom)
    for page, e2, txt, claims in S.ENTRIES:
        if e2 == e:
            return [[ln.decode('latin1') for ln in p] for p in layout(txt, nt, g, page)]
