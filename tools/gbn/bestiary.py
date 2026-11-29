"""The Bestiary's detail page (extras.s bs_detail; owner, 2026-11-29): per monster its spells, its special
attacks, what its attack inflicts and where it is met, laid out at build time from the user's ROMs (FF1's:
the enemy and AI records, the encounter domains, the maps' spiked tiles; Dawn of Souls': the shrines' battle
sets, pgbattle.py) into ROM bank BSD_BANK: $4000 FF1's 128 pointers, $4100 the Dawn of Souls page's (by its
rows, build.py bs_dos), the texts ($0A between rows, 0 at the end) from $4200."""
import battle, data, ui

BSD_BANK = 118
COLS, VCOL, ROWS, MAXLEN = 18, 8, 13, 320       # text columns 1-18; values from column 9 (offset 8); 13 rows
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


def text(img, e, places):
    """monster e of the battle data bank image img: its page's rows"""
    st = img[0x0C00 + 20 * e:0x0C00 + 20 * e + 20]
    rows = []
    ai = st[7]
    if ai != 0xFF:
        rec = img[0x1600 + 16 * ai:0x1600 + 16 * ai + 16]
        sp, ab = [], []
        for s in rec[2:10]:
            if s != 0xFF and s not in sp: sp.append(s)
        for a in rec[11:15]:
            if a != 0xFF and a not in ab: ab.append(a)
        if sp and rec[0]: rows += lines('Spells', [strtab_get(img, 0x7400, s) for s in sp])
        if ab and rec[1]: rows += lines('Skills', [strtab_get(img, 0x7400, 0x42 + a) for a in ab])
    ail = [AILS[b] for b in range(8) if st[15] >> b & 1]
    if ail: rows += lines('Inflict', [battle.enc(a) for a in ail])
    rows += lines('Found', [battle.enc(p) for p in places] or [battle.enc('Unknown')])
    if len(rows) > ROWS:                                # (the places shortened first: a row kept)
        keep = ROWS - (len(rows) - len(lines('Found', [battle.enc(p) for p in places])))
        rows = rows[:len(rows) - len(lines('Found', [battle.enc(p) for p in places]))] + \
            lines('Found', [battle.enc(p) for p in places])[:max(1, keep)]
    assert len(rows) <= ROWS, (e, rows)
    s = b'\n'.join(r.rstrip(b' ') for r in rows) + b'\0'
    assert len(s) <= MAXLEN, (e, len(s))
    return s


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
    texts = [text(img, e, places[e]) for e in range(128)]
    dtexts = [text(i_, e, p) for i_, e, p in (dos_rows or [])]
    out = bytearray(b'\xff' * 0x4000)
    at = 0x4200
    body = bytearray()
    for k, t in enumerate(texts):
        out[2 * k:2 * k + 2] = (at + len(body)).to_bytes(2, 'little'); body += t
    for k, t in enumerate(dtexts):
        out[0x100 + 2 * k:0x100 + 2 * k + 2] = (at + len(body)).to_bytes(2, 'little'); body += t
    assert 0x200 + len(body) + MAXLEN <= 0x4000, len(body)      # (extras.s copies MAXLEN bytes)
    out[0x200:0x200 + len(body)] = body
    return bytes(out)
