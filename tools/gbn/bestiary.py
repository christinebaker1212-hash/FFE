"""The Bestiary's detail page (extras.s bs_detail; owner, 2026-11-29): per monster its spells, its special
attacks, what its attack inflicts and where it is met, laid out at build time from the user's ROMs (FF1's:
the enemy and AI records, the encounter domains, the maps' spiked tiles; Dawn of Souls': the shrines' battle
sets, pgbattle.py) into ROM bank BSD_BANK: $4000 FF1's 128 pointers, $4100 the Dawn of Souls page's (by its
rows, build.py bs_dos), the texts ($0A between rows, 0 at the end) from $4200."""
import battle, data, ui

BSD_BANK = 118
BSD_BANK2 = 216                                 # (the Dawn of Souls page's entries)
BSD_MORE = {BSD_BANK: [117], BSD_BANK2: [217]}  # (where each spills over; 119-215: the post-game's banks)
COLS, VCOL, ROWS, MAXLEN = 18, 9, 13, 320       # text columns 1-18; values from column 10 (offset 9); 13 rows
AILS = ['Death', 'Stone', 'Poison', 'Blind', 'Numb', 'Sleep', 'Mute', 'Confuse']    # FF1's ailment bits 0-7
# FF1's battles met by talking (no domain, no floor tile): their places (the project's place names)
TALK_PLACES = {15: ['Pravoka'], 16: ['Pravoka'], 60: ['Earth Cave'], 105: ['Temple of Chaos'], 113: ['Northwest Castle'],
               119: ['Earth Cave'], 121: ['Gurgu Volcano'], 123: ['Undersea Shrine'], 125: ['Floating Castle'],
               120: ['Temple of Chaos'], 122: ['Temple of Chaos'], 124: ['Temple of Chaos'],
               126: ['Temple of Chaos'], 127: ['Temple of Chaos']}


def strtab_get(img, base, k):
    """string k of a battle.strtab at `base` in the bank image img (bank addresses $4000-$7FFF)"""
    p = img[base - 0x4000 + 2 * k] | img[base - 0x4000 + 2 * k + 1] << 8
    o = p - 0x4000
    return bytes(img[o:img.index(0, o)])


def lines(label, items):
    """`label` at column 1 and the items from column 9 when they all fit there, one row each or several to
    a row; else the label on its own row and the items packed below from column 2 (an item that starts
    with an icon needs no space before it)"""
    room = COLS - VCOL
    def pack(its, width):
        out, cur = [], b''
        for it in its:
            sep = b'' if (not cur or it[:1] < b' ') else b' '
            if cur and len(cur) + len(sep) + len(it) > width:
                out.append(cur); cur = it
            else:
                cur = cur + sep + it
        if cur: out.append(cur)
        return out
    lab = battle.enc(label)
    below = [lab] + [b' ' + r for r in pack(items, COLS - 1)]
    if all(len(it) <= room for it in items):
        rows = pack(items, room)
        if len(rows) <= len(below):                 # (beside the label unless that takes more rows)
            return [(lab if i == 0 else b'').ljust(VCOL, b' ') + r for i, r in enumerate(rows)]
    return below


def pct(n, d):
    return '%d%%' % int(100 * n / d + 0.5)


def blocks(img, e, places):
    """monster e's data, as blocks of rows (a block never split across pages): its attack, what it does
    on its turn (FF1 Enemy_DoAi, btl3.s bt_en_ai: a spell when random 0..128 is under the magic rate,
    else a skill when another is under the skill rate, else Fight; spells and skills each in their
    list's order, a counter each, $FF entries skipped), where it is met"""
    st = img[0x0C00 + 20 * e:0x0C00 + 20 * e + 20]
    out = []
    atk = [battle.enc('Attack').ljust(VCOL, b' ') + battle.enc('%d x%d' % (st[12], max(1, st[10]))),
           battle.enc('Accuracy').ljust(VCOL, b' ') + battle.enc('%d' % st[11]),
           battle.enc('Mag.Def').ljust(VCOL, b' ') + battle.enc('%d' % st[17])]
    ail = [AILS[b] for b in range(8) if st[15] >> b & 1]
    atk += lines('Inflict', [battle.enc(a) for a in ail] or [battle.enc('None')])
    out.append(atk)
    ai = st[7]
    act = []                                            # (blocks: the spells, the skills, Fight with the last)
    pm = ps = 0
    if ai != 0xFF:
        rec = img[0x1600 + 16 * ai:0x1600 + 16 * ai + 16]
        sp = [x for x in rec[2:10] if x != 0xFF]
        ab = [x for x in rec[11:15] if x != 0xFF]
        if sp and rec[0]:
            pm = rec[0] / 129
            act.append(order('Spells', pm, [strtab_get(img, 0x7400, x) for x in sp]))
        if ab and rec[1]:
            ps = (1 - pm) * rec[1] / 129
            nm = {x: strtab_get(img, 0x7400, 0x42 + x).strip() for x in ab}
            base = dict(nm)
            for x in dict.fromkeys(ab):                 # (one name, different effects: Glare(Stone), ...;
                                                        #   a skill listed twice tagged once)
                if len({img[0x1900 + 8 * (0x42 + y):0x1900 + 8 * (0x42 + y) + 5] for y in ab if base[y] == base[x]}) > 1:
                    r = img[0x1900 + 8 * (0x42 + x):0x1900 + 8 * (0x42 + x) + 8]
                    eff = [AILS[b] for b in range(8) if r[1] >> b & 1] if r[4] == 3 else ['Dmg']
                    nm[x] = nm[x] + battle.enc('(%s)' % '/'.join(eff))
            act.append(order('Skills', ps, [nm[x] for x in ab]))
    if act:
        act[-1] = act[-1] + [battle.enc('Fight').ljust(VCOL, b' ') + battle.enc(pct(1 - pm - ps, 1))]
    else:
        act = [[battle.enc('Fight only')]]
    out += act
    out.append(lines('Found', [battle.enc(p) for p in places] or [battle.enc('Unknown')]))
    return out


def order(label, p, names):
    """'Spells 31%' and the list below, one per row in fixed columns (owner, 2026-12-02: evenly spaced): the
    turn number at column 2, a spell's icon at column 3, the name from column 4 (one name alone, unnumbered,
    when it is the only one)"""
    head = battle.enc(label).ljust(VCOL, b' ') + battle.enc(pct(p, 1))
    one = len(set(names)) == 1
    rows = []
    for i, n in enumerate(names[:1] if one else names):
        lead = b' ' + (b' ' if one else battle.enc('%d' % (i + 1)))
        r = lead + (n if n[:1] < b' ' else b' ' + n)
        k = n.find(battle.enc('('))
        if len(r) > COLS and k > 0:                     # (a name with its effect too long for the row: the
            rows.append(lead + b' ' + n[:k])             #   effect on the next, under the name)
            r = b'   ' + n[k:]
        assert len(r) <= COLS, r
        rows.append(r)
    return [head] + rows


def pages(img, e, places):
    """the data pages: blocks packed onto pages of ROWS rows, a blank row between blocks"""
    pgs, cur = [], []
    for blk in blocks(img, e, places):
        need = len(blk) + (1 if cur else 0)
        if cur and len(cur) + need > ROWS:
            pgs.append(cur); cur = []
        if cur: cur.append(b'')
        cur += blk
        while len(cur) > ROWS:                          # (a block longer than a page: split)
            pgs.append(cur[:ROWS]); cur = cur[ROWS:]
    if cur: pgs.append(cur)
    out = []
    for pg in pgs:
        t = b'\n'.join(r.rstrip(b' ') for r in pg) + b'\0'
        assert len(t) <= MAXLEN, (e, len(t))
        out.append(t)
    return out


def ff1_places(rom, pg_extra=None):
    """FF1's 128 monsters -> their places: the encounter domains of the maps with random battles (the
    overworld's: World Map; the sea's: Sea), the maps' spiked floor tiles, the talk battles; then, with the
    Dawn of Souls ROM, the shrines whose battle sets have them (pg_extra)"""
    forms = rom.rd(battle.BANK_DOMAINS, battle.FORMATIONS, 128 * 16)
    doms = rom.rd(battle.BANK_DOMAINS, battle.DOMAINS, 128 * 8)
    rates = battle.battle_rates(rom)
    pl = [[] for _ in range(128)]
    def add(f, name, side=None):
        fd = forms[16 * f:16 * f + 16]
        ty = fd[0] >> 4
        for g in range(1 if ty >= 3 else 4):
            if ty < 3:
                q = fd[14 + g] if side == 1 and g < 2 else (0 if side == 1 else fd[6 + g])
                if not q: continue
            e = fd[2 + g]
            if e < 128 and name not in pl[e]: pl[e].append(name)
    rnd = set()                                        # (maps with random-battle floor tiles)
    for m in range(data.N_MAPS):
        ts = rom.rd(data.BANK_SMINFO, data.TILESETS + m)
        prop = rom.rd(data.BANK_SMINFO, data.SM_PROP + 256 * ts, 256)
        if any((prop[2 * mt] & 0x1E) == 0x0A and prop[2 * mt + 1] & 0x80 for mt in set(data.std_map(rom, m))):
            rnd.add(m)
    for d in range(128):
        if d < 64: name = 'World Map'
        elif d < 66: name = 'Sea'                      # (main.s: the sea $40-$41, the rivers $42)
        elif d == 66: name = 'River'
        else:
            m = d - 64
            if m >= len(ui.LOC_MAP) or not rates[m + 1] or m not in rnd: continue   # (map m: rate m + 1,
            name = ui.LOC_NAMES[ui.LOC_MAP[m]]                                      #   as main.s reads it)
        for v in doms[8 * d:8 * d + 8]:
            add(v & 0x7F, name, v >> 7)
    for m in range(data.N_MAPS):                       # spiked tiles: a fixed formation
        ts = rom.rd(data.BANK_SMINFO, data.TILESETS + m)
        prop = rom.rd(data.BANK_SMINFO, data.SM_PROP + 256 * ts, 256)
        for mt in set(data.std_map(rom, m)):
            p0, p1 = prop[2 * mt], prop[2 * mt + 1]
            if (p0 & 0x1E) == 0x0A and not p1 & 0x80:
                add(p1, ui.LOC_NAMES[ui.LOC_MAP[m]])
    for e, ps in TALK_PLACES.items():
        for p in ps:
            if p not in pl[e]: pl[e].append(p)
    for e, ps in (pg_extra or {}).items():
        for p in ps:
            if p not in pl[e]: pl[e].append(p)
    # (the dungeons first, then the World Map, the Sea, the rivers)
    return [sorted(p, key=lambda n: n in ('World Map', 'Sea', 'River')) for p in pl]


def bank(rom, dos_rows=None):
    """the bank's bytes; dos_rows: per row of the Dawn of Souls page (data bank image, local id, places)"""
    import postgame
    pg_extra = {}
    if postgame.GBA_PATH:
        import shrines
        for s, part, bk, r in postgame.battles(rom):
            for rec in r['recs']:
                if rec < 128:
                    pg_extra.setdefault(rec, [])
                    n = shrines.SHRINES[s]['name']
                    if n not in pg_extra[rec]: pg_extra[rec].append(n)
    img = battle.data_bank(rom)
    places = ff1_places(rom, pg_extra)
    ents = [pages(img, e, places[e]) for e in range(128)]
    dents = [pages(i_, e, p) for i_, e, p in (dos_rows or [])]
    return pack(ents, BSD_BANK), pack(dents, BSD_BANK2)


def pack(ents, bank0):
    """{bank: bytes}: at bank0 $4000 an index of 3 bytes per entry (bank, address); an entry: the page count, a
    pointer per page, the pages; an entry never crosses a bank (and extras.s may copy MAXLEN past a page)"""
    out = {bank0: bytearray(b'\xff' * 0x4000)}
    spare = list(BSD_MORE[bank0])
    bk, at = bank0, 0x4000 + 3 * max(1, len(ents))
    for k, pgs in enumerate(ents):
        tab = bytearray([len(pgs)]); p0 = at + 1 + 2 * len(pgs); blob = bytearray()
        for t in pgs:
            tab += (p0 + len(blob)).to_bytes(2, 'little'); blob += t
        if at + len(tab) + len(blob) + MAXLEN > 0x8000:
            assert spare, 'bestiary: no room'
            bk, at = spare.pop(0), 0x4000
            out[bk] = bytearray(b'\xff' * 0x4000)
            tab = bytearray([len(pgs)]); p0 = at + 1 + 2 * len(pgs); blob = bytearray()
            for t in pgs:
                tab += (p0 + len(blob)).to_bytes(2, 'little'); blob += t
        out[bk][at - 0x4000:at - 0x4000 + len(tab) + len(blob)] = tab + blob
        out[bank0][3 * k:3 * k + 3] = bytes([bk]) + at.to_bytes(2, 'little')
        at += len(tab) + len(blob)
    return out
