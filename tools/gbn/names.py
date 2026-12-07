"""FF1 native build: item / spell / class names with FF3's icons.

Names: the project's English (translations/ff1_items.py), one table for FF1's whole name list
(items 1-27, weapons 28-67, armour 68-107, gold 108-175, spells 176-239, classes 240-251).
Icons: FF3's weapon / armour / item / white / black magic icons, read from the user's FF3 ROM
at build time (font tiles $60-$75 of FF3's menu graphics) and placed at font codes that the
text never uses. Which icon a name gets: weapons by FF1's battle graphic of the weapon (ROM),
armour by FF1's armour type table (ROM), bracelets / rings by name, spells by their place in
a level (FF1: 4 white, then 4 black)."""
import hashlib, os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', '..', 'translations'))
import data

FF3_SHA1 = 'c4443fc24625e3c2bb859525eb44b6b3a80e7c35'
FF3_FONT = 0x1B000                    # FF3's menu font tiles (file offset after the header)
# icon -> (native font code, FF3 tile)
ICONS = {
    'item': (0x01, 0x72), 'white': (0x03, 0x74), 'black': (0x04, 0x75),
    'shield': (0x05, 0x60), 'helmet': (0x06, 0x61), 'armour': (0x07, 0x62),
    'gloves': (0x08, 0x63), 'bracelet': (0x09, 0x64), 'sword': (0x19, 0x6B),
    'knife': (0x1A, 0x69), 'axe': (0x1B, 0x6A), 'hammer': (0x1C, 0x67),
    'staff': (0x1D, 0x68), 'rod': (0x1E, 0x66), 'claw': (0x1F, 0x73),
    'key': (0x0E, None),                # (our own drawing: KEY)
    'robe': (0x0F, None),               # (the owner's set: clothes and robes)
}
ICON_CODES = [c for c, _ in ICONS.values()]
# FF1 weapon battle graphic (weapon data byte 6, high bits) -> icon
WPN_GFX = {0x80: 'sword', 0x84: 'sword', 0x88: 'sword', 0x8C: 'sword', 0x90: 'sword',
           0x94: 'hammer', 0x98: 'knife', 0x9C: 'axe', 0xA0: 'staff', 0xA4: 'rod', 0xA8: 'claw'}
ARM_TYPE = {0: 'armour', 1: 'shield', 2: 'helmet', 3: 'gloves'}
BANK_EQUIP, WEAPONS = 0x0C, 0x8000    # 40 x 8 bytes
NAMES_BANK = 4


def ff3_rom(path=None):
    path = path or os.path.join(HERE, '..', '..', 'roms', 'Final Fantasy III (Japan).nes')
    if not os.path.exists(path): return None
    d = open(path, 'rb').read()
    if hashlib.sha1(d).hexdigest() != FF3_SHA1:
        print('warning: %s is not the expected FF3 ROM: no icons' % path); return None
    return d[16:]


# The items' icon: a drawstring bag (owner, 2026-11-22). FF3's own consumables have no icon
# (their names start with a blank; its red ball is the summon-magic icon), so this one is our
# own drawing in FF3's icon colours: '.' background (2), '#' outline (3), 'o' fill (1).
BAG = ['........',
       '..#.#...',
       '...#....',
       '..#o#...',
       '.#ooo#..',
       '#oo#oo#.',
       '#ooooo#.',
       '.#####..']


# Key items' icon (owner's audit, 2026-11-25: their own, not the consumables' bag): a key, our
# own drawing in the same colours
KEY = ['........',
       '.##.....',
       '#oo#....',
       '#o.#####',
       '#oo#o#o#',
       '.##..#.#',
       '........',
       '........']


# The owner's icon set (2026-11-25: "please use these icons for items and weapons"): the item,
# six weapons and six armours, 8 x 8 each, white ink '#' and grey 'o' on the window ('.').
# They replace FF3's tiles and the bag for these categories; key items and white / black magic
# keep theirs.
OWNER_ICONS = {
    'item':     ['...###..', '....#...', '....#...', '...###..', '..#####.', '..#####.', '...###..', '...###..'],
    'sword':    ['##......', '###.....', '.###....', '..###..#', '...####.', '....##..', '....#.#.', '...#...#'],
    'hammer':   ['....#...', '.###.###', '.#######', '.#######', '........', '....#...', '....#...', '....#...'],
    'knife':    ['......#.', '.....##.', '....###.', '.#.###..', '..###...', '..##....', '.#..#...', '........'],
    'axe':      ['.#...#..', '.###.#.#', '.###.#.#', '.###.#..', '.#...#..', '.....#..', '.....#..', '.....#..'],
    'staff':    ['.##.....', '#..#....', '#..#....', '.#..#...', '....#...', '.....#..', '......#.', '.......#'],
    'claw':     ['........', '..#.#...', '......#.', '.#......', '.#....#.', '.#....#.', '.#....#.', '......#.'],
    'armour':   ['........', '##....##', '#.o##o.#', '.######.', '.######.', '..####..', '.##..##.', '.#.oo.#.'],
    'shield':   ['.#######', '.#.....#', '.#..#..#', '.#.###.#', '.#..#..#', '.#..#..#', '..#...#.', '...###..'],
    'helmet':   ['..#####.', '.......#', '..#####.', '.#######', '....####', '....####', '..#####.', '.....###'],
    'gloves':   ['........', '........', '..###...', '..####..', '..####..', '...####.', '.....#.#', '......#.'],
    'bracelet': ['...###..', '..#...#.', '.#.....#', '.#.....#', '.#.....#', '.##...##', '..#####.', '...#o#..'],
    'robe':     ['........', '###..###', '########', '.######.', '.######.', '.######.', '.######.', '........'],
}
OWNER_ICONS['rod'] = OWNER_ICONS['staff']            # (one staff for staves and rods)


def own_tile(rows):
    """an NES 2bpp tile from rows of '.', 'o', '#' (colours 2, 1, 3)"""
    col = {'.': 2, 'o': 1, '#': 3}
    p0 = bytearray(8); p1 = bytearray(8)
    for y, r in enumerate(rows):
        for x, ch in enumerate(r):
            c = col[ch]
            if c & 1: p0[y] |= 0x80 >> x
            if c & 2: p1[y] |= 0x80 >> x
    return bytes(p0 + p1)


def icon_tiles(ff3):
    """{code: NES tile} for the icons (blank tiles without the FF3 ROM)"""
    out = {}
    for code, t in ICONS.values():
        if t is None: continue
        out[code] = ff3[FF3_FONT + 16 * t:FF3_FONT + 16 * t + 16] if ff3 else bytes(8) + b'\xff' * 8
    out[ICONS['key'][0]] = own_tile(KEY)
    for name, rows in OWNER_ICONS.items():
        out[ICONS[name][0]] = own_tile(rows)
    return out


def armour_types(rom):
    fix = rom.prg[0xE * 0x4000:0xF * 0x4000]
    sig = bytes([0] * 16 + [1] * 9 + [2] * 7 + [3] * 8)
    i = fix.find(sig)
    assert i >= 0, 'armour type table not found'
    return fix[i:i + 40]


def icon_of(rom, k, name):
    if 1 <= k <= 21: return 'key'           # (the key items and the orbs)
    if 22 <= k <= 27: return 'item'
    if 28 <= k <= 67:
        g = rom.rd(BANK_EQUIP, WEAPONS + 8 * (k - 28) + 6)
        return WPN_GFX.get(g & 0xFC, 'sword')
    if 68 <= k <= 107:
        if 'Bracelet' in name or 'Ring' in name: return 'bracelet'
        if name in ('Clothes', 'White Robe', 'Black Robe'): return 'robe'
        return ARM_TYPE[armour_types(rom)[k - 68]]
    if 176 <= k <= 239: return 'white' if (k - 176) % 8 < 4 else 'black'
    return None


OVERRIDE = {}           # name code -> (icon, name): the post-game's items (postgame.names_patch)
PRICE = {}              # name code -> price
ARMOUR_EXTRA = {}       # armour id -> (4 stat bytes, permission word, type): the post-game's (postgame.names_patch)
WEAPON_EXTRA = {}       # weapon id -> (8 stat bytes, permission word)
EXTRA = {}              # name index 256 + k -> (icon, name): the post-game's consumables
N_W, N_A = 64, 72       # (the equipment tables' room: weapons, armour)


# The chest message (owner, 2026-12-07): "Inside the chest, there was a Potion!" / "was an Ether!" /
# "were Wooden Arrows!" / "was 500 Gil!" / "was Excalibur!": per name a phrase by what the name is.
# Names keep their own casing.
PHR = {'a': 'was a', 'an': 'was an', 'were': 'were', 'was': 'was'}
DLG_W = 18
# names that are plural (no article, "were")
PHR_PLURAL = {'Clothes', "Hermes' Shoes", 'Eye Drops'}
PHR_PLURAL_END = ('Gauntlets', 'Gloves')
# proper names (unique blades, a named owner's): "was", no article
PHR_PROPER = {'Excalibur', 'Masamune', 'Murasame', 'Kotetsu', 'Kikuichimonji', 'Asura', 'Ragnarok',
              'Lightbringer', 'Braveheart', 'Deathbringer', 'Ultima Weapon', "Sasuke's Katana",
              'Thor Hammer'}
# what is not counted one by one (armour, mail, powders, herbs): "was", no article
PHR_MASS = {'Waking Medicine', 'Nitro Powder', 'Adamantite', 'Water of Air', 'Echo Grass',
            "Spider's Silk", 'Gaia Gear', 'Black Garb'}
PHR_MASS_END = (' Armor', ' Mail')
# the chest message's copies, without the icon, of the names too long for their "!" (pg.s pg_nidx): name index
# 256 + $40 + n (unused: the post-game's consumables are 256 + 0-36, the gold amounts 256 + $6C-$AF)
PHR_ALT = {0x140: 103, 0x141: 105, 0x142: 106}     # Mythril / Giant's / Diamond Gauntlets


def phrase_of(k, name):
    if (108 <= k < 176 and k not in OVERRIDE) or 0x6C <= k - 256 < 0xB0 or not name:
        return 'was'                                  # gold amounts (108-175: the post-game's gear there)
    if name in PHR_PLURAL or name.endswith(PHR_PLURAL_END):
        return 'were'
    if name in PHR_PROPER or name in PHR_MASS or name.endswith(PHR_MASS_END):
        return 'was'
    return 'an' if name[0] in 'AEIOU' or name.startswith('X-') else 'a'


def plain_name(k):
    import ff1_items
    if k in PHR_ALT: k = PHR_ALT[k]
    if k < 256:
        return OVERRIDE[k][1] if k in OVERRIDE else ff1_items.T.get(k, '')
    if k in EXTRA: return EXTRA[k][1]
    return ff1_items.T.get(k - 256, '') if 0x6C <= k - 256 < 0xB0 else ''


def chest_lines(k, w):
    """the chest message's text after "Inside the chest," up to the name (name index k, w cells wide
    with its icon), its line breaks chosen for this name: as few lines as possible, the longest as
    short as possible; "a" / "an" kept with the name where it fits ("there was" / "a Potion!")"""
    words = ['there'] + PHR[phrase_of(k, plain_name(k))].split()
    unit = w + 1                                      # (the name and its "!")
    assert unit <= DLG_W, (k, plain_name(k))
    toks = [(t, len(t)) for t in words] + [('', unit)]
    if words[-1] in ('a', 'an') and len(words[-1]) + 1 + unit <= DLG_W:
        toks[-2:] = [(words[-1] + ' ', len(words[-1]) + 1 + unit)]
    best = None
    for mask in range(1 << (len(toks) - 1)):          # (a line break after token i where bit i)
        lines, cur = [], [toks[0]]
        for i, t in enumerate(toks[1:]):
            if mask >> i & 1: lines.append(cur); cur = [t]
            else: cur.append(t)
        lines.append(cur)
        lens = [sum(n for _, n in ln) + len(ln) - 1 for ln in lines]
        if max(lens) > DLG_W: continue
        key = (len(lines), max(lens), mask)
        if best is None or key < best[0]: best = (key, lines)
    out = '\n'.join(' '.join(t for t, _ in ln) for ln in best[1])
    return out if out.endswith((' ', '\n')) else out + ' '


def chest_phrases(width):
    """(the phrases' bytes at $6800, per name index (0-511) the low byte of its phrase)"""
    strs, lo, tbl = b'', {}, bytearray()
    alt = {v: k for k, v in PHR_ALT.items()}
    for k in range(512):
        w = width[alt.get(k, k)]                      # (a name the message shows without its icon: pg_nidx)
        t = chest_lines(k, w) if w else 'there was '
        if t not in lo:
            lo[t] = len(strs); strs += bytes(0x0A if ch == '\n' else ord(ch) for ch in t) + b'\0'
        tbl.append(lo[t])
    assert len(strs) <= 0x100, len(strs)
    return strs, bytes(tbl)


def text_codes(name):
    import text
    return [text.code_of(ch) for ch in name]


def name_codes(rom, k, icons=True):
    import ff1_items, text
    name = ff1_items.T.get(k, '')
    if k in OVERRIDE:
        ic, name = OVERRIDE[k]
        return (bytes([ICONS[ic][0]]) if icons else b'') + bytes(text.code_of(ch) for ch in name)
    out = bytearray()
    ic = icon_of(rom, k, name)
    if ic and icons: out.append(ICONS[ic][0])
    out += bytes(text.code_of(ch) for ch in name)
    return bytes(out)


def find14(rom, sig, off=0):
    b14 = rom.prg[14 * 0x4000:15 * 0x4000]
    i = b14.find(bytes(sig))
    assert i >= 0, 'not found: ' + bytes(sig).hex()
    return 0x8000 + i + off


def equip_tables(rom):
    """{weapon stats (40 x 8), armour stats (40 x 4), weapon / armour permissions (40 words
    each), armour types (40)}; the permission tables found by FF1's IsEquipLegal code"""
    import re
    b14 = rom.prg[14 * 0x4000:15 * 0x4000]
    perms = []
    for m in re.finditer(re.escape(bytes([0xA6, 0x10, 0xBD])), b14):
        i = m.start()
        if b14[i + 5:i + 7] == bytes([0x25, 0x14]): perms.append(b14[i + 3] | b14[i + 4] << 8)
    assert len(perms) == 2
    astat = bytearray(rom.rd(BANK_EQUIP, 0x8140, 160)); aperm = bytearray(rom.rd(14, perms[1], 80))
    atype = bytearray(armour_types(rom))
    wstat = bytearray(rom.rd(BANK_EQUIP, WEAPONS, 320)); wperm = bytearray(rom.rd(14, perms[0], 80))
    for aid in sorted(ARMOUR_EXTRA):                   # (the post-game's armour: ids past FF1's 40)
        st, pm, ty = ARMOUR_EXTRA[aid]
        while len(atype) < aid:
            astat += bytes(4); aperm += b'\xff\x0f'; atype.append(0)
        astat[4 * (aid - 1):4 * aid] = bytes(st); aperm[2 * (aid - 1):2 * aid] = pm.to_bytes(2, 'little')
        atype[aid - 1] = ty
    for wid in sorted(WEAPON_EXTRA):                   # (and weapons)
        st, pm = WEAPON_EXTRA[wid]
        while len(wperm) < 2 * wid:
            wstat += bytes(8); wperm += b'\xff\x0f'
        wstat[8 * (wid - 1):8 * wid] = bytes(st); wperm[2 * (wid - 1):2 * wid] = pm.to_bytes(2, 'little')
    return dict(wstat=bytes(wstat), astat=bytes(astat), wperm=bytes(wperm), aperm=bytes(aperm), atype=bytes(atype))


def shop_tables(rom):
    """FF1's shops: type per shop id (71, found by EnterShop's lookup in the fixed bank),
    each shop's 5 items (or the inn / clinic price) from lut_ShopData (found by
    LoadShopInventory), the classes' magic permissions (12 x 8, lut_MagicPermisPtr)"""
    import re
    b14 = rom.prg[14 * 0x4000:15 * 0x4000]; b15 = rom.prg[15 * 0x4000:16 * 0x4000]
    sd = None
    for m in re.finditer(re.escape(bytes([0x0A, 0xAA, 0xBD])), b14):
        i = m.start()
        if b14[i + 5:i + 7] == b'\x85\x10' and b14[i + 10:i + 14] == bytes([0x85, 0x11, 0xA0, 0x04]):
            sd = b14[i + 3] | b14[i + 4] << 8; sid = b14[i - 1]
    assert sd, 'shop data not found'
    i = b15.find(bytes([0xA6, sid, 0xBD]))
    assert i >= 0, 'shop types not found'
    t = b15[i + 3] | b15[i + 4] << 8
    types = b15[t - 0xC000:t - 0xC000 + 71]
    items = bytearray()
    for k in range(71):
        p = b14[sd - 0x8000 + 2 * k] | b14[sd - 0x8000 + 2 * k + 1] << 8
        items += b14[p - 0x8000:p - 0x8000 + 5]
    i = [m.start() for m in re.finditer(re.escape(bytes([0x38, 0xE9, 0xB0])), b14)
         if b14[m.start() - 5:m.start() - 3] == b'\x85\x11'][0]
    k = i
    while not (b14[k] == 0xBD and b14[k + 3:k + 5] == b'\x85\x10'): k -= 1
    mp = b14[k + 1] | b14[k + 2] << 8
    perms = bytearray()
    for c in range(12):
        p = b14[mp - 0x8000 + 2 * c] | b14[mp - 0x8000 + 2 * c + 1] << 8
        perms += b14[p - 0x8000:p - 0x8000 + 8]
    return bytes(types), bytes(items), bytes(perms)


def inv_icons(ff3):
    """the icons inverted (an equipped item): DMG and CGB tiles by font code (32 each)"""
    import text
    dmg = bytearray(512); cgb = bytearray(512)
    for code, t16 in icon_tiles(ff3).items():
        dmg[16 * code:16 * code + 16] = data.gb_tile(t16, (3, 2, 0, 3))
        cgb[16 * code:16 * code + 16] = data.gb_tile(t16, (0, 1, 3, 0))
    return bytes(dmg), bytes(cgb)


def names_bank(rom, ff3=None):
    """$4000 512 pointers (name indices: FF1's codes 0-255, then the post-game's consumables 256 + k and
    FF1's gold amounts 256 + code), the names (icon + letters, 0-terminated) after them; $6000 the
    equipment tables (src/menu.s N_*), $7600 / $7800 the inverted icons (DMG / CGB)"""
    import ff1_items
    blob = bytearray(b'\xff' * 0x4000)
    body = bytearray(); ptrs = bytearray()
    for k in range(512):
        ptrs += (0x4400 + len(body)).to_bytes(2, 'little')
        if k < 256: body += name_codes(rom, k) + b'\0'
        elif k in EXTRA:
            ic, name = EXTRA[k]
            body += bytes([ICONS[ic][0]]) + bytes(text_codes(name)) + b'\0'
        elif 0x6C <= k - 256 < 0xB0:                   # (FF1's gold amounts: their own names)
            body += bytes(text_codes(ff1_items.T.get(k - 256, ''))) + b'\0'
        elif k in PHR_ALT:                             # (the chest message's copy of a name too long for its
            body += name_codes(rom, PHR_ALT[k], icons=False) + b'\0'   #   "!" with its icon: without it)
        else: body += b'\0'
    blob[0:0x400] = ptrs
    blob[0x400:0x400 + len(body)] = body
    assert 0x400 + len(body) <= 0x2000, hex(len(body))
    width = [body[int.from_bytes(ptrs[2 * k:2 * k + 2], 'little') - 0x4400:].index(0) for k in range(512)]
    strs, tbl = chest_phrases(width)
    assert all(x == 0xFF for x in blob[0x2800:0x2900]) and all(x == 0xFF for x in blob[0x3E00:0x4000])
    blob[0x2800:0x2800 + len(strs)] = strs            # $6800 the chest message's phrases, $7E00 one per name
    blob[0x3E00:0x4000] = tbl                         #   index (its phrase's low byte: text.s .phr)
    e = equip_tables(rom)
    assert len(e['wstat']) <= 8 * N_W and len(e['astat']) <= 4 * N_A and len(e['atype']) <= N_A
    blob[0x2000:0x2000 + len(e['wstat'])] = e['wstat']        # $6000 weapons (8 bytes), $6200 armour (4),
    blob[0x2200:0x2200 + len(e['astat'])] = e['astat']        # $6400 / $6480 permissions, $6580 armour types
    blob[0x2400:0x2400 + len(e['wperm'])] = e['wperm']
    blob[0x2480:0x2480 + len(e['aperm'])] = e['aperm']
    blob[0x2580:0x2580 + len(e['atype'])] = e['atype']
    d, c = inv_icons(ff3)
    blob[0x3600:0x3800] = d
    blob[0x3800:0x3A00] = c
    t, it, pm = shop_tables(rom)
    blob[0x3A00:0x3A47] = t                       # $7A00 shop type per shop id
    blob[0x3B00:0x3B00 + len(it)] = it            # $7B00 5 items per shop
    blob[0x3D00:0x3D60] = pm                      # $7D00 magic permissions (8 per class)
    return blob
