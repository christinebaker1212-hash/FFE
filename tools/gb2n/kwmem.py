"""The Words screen's keyword memory (who said a word, where): our own English names for FF2's people
(the script's spellings) and places, laid out at build time. The places come from the user's ROM: every map
is grouped under the world-map entrance that leads to it (maps reached through their doors, stairs and
entrances, 00/B480 and the maps' entrance cells), and each entrance group is named here.

Blob (TALK bank, KM_BASE): who[96] (person $00-$5F -> name index, 0 none), where[256] (map -> place
index, 0 none), then names and places, 32 bytes each (0-terminated, under 24), index 1 first."""

WHO = {'Hilda': [0x01, 0x02, 0x03, 0x04, 0x05], 'Cid': [0x07, 0x26, 0x27], 'Minwu': [0x08, 0x09, 0x0A],
       'Gordon': [0x0B, 0x0C, 0x0D, 0x0E, 0x0F], 'Paul': [0x10, 0x11, 0x12], 'Josef': [0x13],
       'Leila': [0x14, 0x16, 0x17, 0x18], 'Richard': [0x19], 'the Dark Knight': [0x1A, 0x1B, 0x1D],
       'the King': [0x20], 'Nelly': [0x22], 'the barkeep': [0x30], 'Scott': [0x31], 'Tobul': [0x34],
       'a rebel': [0x35], 'Goatus': [0x3F], 'Bogen': [0x36]}
TOWNSPERSON = 'a townsperson'           # people $60 and up (index len(WHO) + 1)

# world-map entrance (00/B480 index) -> place
PLACE = {0x00: 'Altea', 0x02: 'Gatea', 0x03: 'Palm', 0x04: 'Poft', 0x05: 'Bafsk', 0x06: 'Salamand',
         0x07: 'Mysidia', 0x08: 'Chocobo Forest', 0x09: 'the camp', 0x0D: 'Finn', 0x0E: 'Finn Castle',
         0x0F: 'Deist', 0x10: 'Kashuon', 0x12: 'Palamecia Castle', 0x13: 'Deist Cave',
         0x14: 'Mysidian Tower', 0x15: 'Semite Falls', 0x17: 'Leviathan', 0x18: 'Great Battleship',
         0x19: 'Mysidia Cave', 0x1A: 'Snow Cave', 0x1D: 'Jade Passage'}


def map_links(rom, tprop_of):
    """map -> maps its entrances lead to: cells whose properties are an entrance ($80-$9F) or a door
    ($20 / $30 below $40) name the map in their second byte. tprop_of(m) -> (fmap, tprop) as loaded"""
    links = {}
    for m in range(256):
        fm, tp = tprop_of(m)
        out = set()
        for mt in set(fm):
            p44, p45 = tp[2 * mt], tp[2 * mt + 1]
            if (p44 & 0xE0) == 0x80 or (p44 < 0x40 and (p44 & 0x30) in (0x20, 0x30)):
                out.add(p45)
        links[m] = out
    return links


def tprop_of(rom, M, m):
    """map m's metatiles and tile properties as the field loads them (fld.s map_load / trig_init:
    00/8B00, metatiles $26 / $37's trigger, triggers $39-$3F numbered from the map's bytes 7 on)"""
    b0 = rom.bank(0)
    pr = b0[0x2000 + 16 * m:0x2010 + 16 * m]
    fm = bytearray(c for r in M.metamap(rom, m) for c in r)
    tp = bytearray(b0[0x0B00:0x0C00])
    tp[0x4D] = tp[0x6F] = pr[6]
    tn = [0x80, 0xA0, 0xB0, 0xC0, 0xD0, 0xE0, 0xF0]
    k = 0
    for i, mt in enumerate(fm):
        if mt < 0x39:
            continue
        t = mt - 0x39
        tid = pr[7 + k] if k < 9 else 0
        k += 1
        off = tn[t]
        tn[t] += 2
        tp[(off + 1) & 0xFF] = tid
        fm[i] = (off >> 1) & 0x7F
    return fm, tp


def groups(rom, links):
    b0 = rom.bank(0)
    root = {}
    for i in range(64):
        m = b0[0x3480 + i]
        if i and m == 0:
            continue
        st = [m]
        while st:
            a = st.pop()
            if a in root:
                continue
            root[a] = i
            st += sorted(links.get(a, ()))
    return root


def shared(rom, links):
    """maps reached from the entrances of two named places that are no entrance's own map"""
    b0 = rom.bank(0)
    tops = {b0[0x3480 + i] for i in range(64)}
    reach = {}
    for i in range(64):
        m = b0[0x3480 + i]
        if (i and m == 0) or i not in PLACE:
            continue
        seen, st = set(), [m]
        while st:
            a = st.pop()
            if a in seen:
                continue
            seen.add(a)
            st += sorted(b for b in links.get(a, ()) if b not in tops)   # (not into another place)
        for a in seen:
            reach.setdefault(a, set()).add(PLACE[i])
    return sorted(m for m, v in reach.items() if len(v) > 1 and m not in tops)


def blob(rom, enc, links):
    root = groups(rom, links)
    names = list(WHO) + [TOWNSPERSON]
    places = sorted(set(PLACE.values()))
    who = bytearray(96)
    for k, n in enumerate(WHO):
        for p in WHO[n]:
            who[p] = k + 1
    where = bytearray(256)
    for m, e in root.items():
        if e in PLACE:
            where[m] = places.index(PLACE[e]) + 1
    for m in shared(rom, links):                  # (an interior two towns share, as Palm's and Poft's
        where[m] = 0                              #   shops: no place of its own, no banner)
    def s32(t):
        b = bytes(enc[c] for c in t)
        assert len(b) < 24, t
        return b + bytes(32 - len(b))
    out = bytes(who) + bytes(where) + b''.join(s32(n) for n in names) + b''.join(s32(p) for p in places)
    return out, len(names), len(WHO) + 1
