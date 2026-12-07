"""Build the native FF1 Game Boy ROM (docs/ff1-native.md) from the English NES ROM the
existing pipeline makes. Game data is read from that ROM here, at build time; the bank layout
is described at the top of tools/gbn/src/main.s.
usage: python3 tools/gbn/build.py [--nes build/ff1_gb.nes] [--out "build/Final Fantasy.gb"] [--start MAP,X,Y]"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, '..', '..')
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(HERE, '..', 'gb'))
from asm_sm83 import asm, make_rom
import asm_sm83
asm_sm83.PROTECT_RAM[:] = [(0xD000, 0xD3FF)]          # FF1's save page (main.s unsram): only its own section
import data, minimap, sgb, text, talkconst, ui, names, battle, sound

COMMON, TS_BANK0, MAP_BANK0, OW_TS, OW_INFO, OW_ROWS, ROM_BANKS = 1, 8, 20, 16, 81, 84, 256


PLACED = {}


def place(banks, bank, addr, blob):
    b = banks.setdefault(bank, bytearray(b'\xff' * 0x4000))
    o = addr - 0x4000
    assert o + len(blob) <= 0x4000, 'bank %d overflow at %04X' % (bank, addr)
    for a0, a1 in PLACED.get(bank, []):              # (no two blobs over each other: the
        if a0 < addr + len(blob) and addr < a1:     #   overworld's font table sat on the
            OVERLAPS.append((bank, addr, len(blob), a0, a1))  # DMG vehicle tiles' last 16)
    PLACED.setdefault(bank, []).append((addr, addr + len(blob)))
    b[o:o + len(blob)] = blob


OVERLAPS = []


DIS = os.path.join(ROOT, 'build', 'ref', 'FF1Disassembly', 'Final Fantasy Disassembly')


def domains_source(rom):
    """FF1's encounter domains, all 128 (64 overworld, 64 standard maps: map + 64), 8 formations
    each (lut_Domains, bank $0B $8000), in bank 104 $4C00 (the battle data bank kept 64 only, so
    every dungeon read its formations from the encounter rates and glyphs after them)"""
    d = rom.rd(0x0B, 0x8000, 128 * 8)
    out = ['section bank 104, $4C00', 'B_DOMAINS:']
    for i in range(0, len(d), 16):
        out.append('            db ' + ', '.join('$%02X' % b for b in d[i:i + 16]))
    return '\n'.join(out) + '\n'


def weapon_slots(rom):
    """FF1's weapon and armour slot offsets (16 + 16), from the operands of FindEmptyWeaponSlot
    and FindEmptyArmorSlot in the fixed bank"""
    fix = rom.prg[-0x4000:]
    out = []; i = 0
    while len(out) < 2:
        i = fix.find(bytes([0xA0, 0x00, 0xBE]), i)
        assert i >= 0, 'weapon slot finder not found'
        a = fix[i + 3] | fix[i + 4] << 8
        if fix[i + 5:i + 8] == bytes([0xBD, 0x00, 0x61]):
            out.append(fix[a - 0xC000:a - 0xC000 + 16])
        i += 1
    return out[0] + out[1]


def talk_defs(rom):
    """TK_<routine>_<n> = the n-th operand of FF1's talk routine (save-RAM addresses mapped to
    the engine's copy at $D000)"""
    _, ops = talkconst.extract(rom, DIS)
    out = []
    for n, lst in ops.items():
        for k, (t, v, mn) in enumerate(lst):
            if t == 'a' and 0x6000 <= v < 0x6400: v = 0xD000 + v - 0x6000
            out.append('TK_%s_%d = $%04X' % (n, k, v))
    return '\n'.join(out) + '\n'


def item_defs(rom):
    """IT_<routine>_<n> = the n-th operand of FF1's item routine (as talk_defs)"""
    ops, _ = talkconst.item_routines(rom, DIS)
    out = []
    for n, lst in ops.items():
        for k, (t, v, mn) in enumerate(lst):
            if t == 'a' and 0x6000 <= v < 0x6400: v = 0xD000 + v - 0x6000
            out.append('IT_%s_%d = $%04X' % (n, k, v))
    return '\n'.join(out) + '\n'


def magic_defs(rom):
    """MG_<spell>_ID = its spell id, MG_<spell>_<n> = the n-th operand of FF1's routine"""
    ids, ops, nomp, cant = talkconst.magic_routines(rom)
    out = ['MG_NOMP = $%02X' % nomp, 'MG_CANT = $%02X' % cant]
    for n, i in ids.items():
        out.append('MG_%s_ID = $%02X' % (n, i))
        for k, (t, v, mn) in enumerate(ops[n]):
            if t == 'a' and 0x6000 <= v < 0x6400: v = 0xD000 + v - 0x6000
            out.append('MG_%s_%d = $%04X' % (n, k, v))
    return '\n'.join(out) + '\n'


TT_BANK = 88                                    # the title (src/title.s code at $4000, data at $6000)


def title_source():
    """the title screen (docs/gb-title-screen.md): the Final Fantasy I-II cartridge's art laid out by
    tools/gbtitle for FINAL FANTASY I in the menus' letters, as data in bank TT_BANK from $6000 (tiles, the
    SquareSoft map, the title map, the greyed Continue row, the lone Extras row, the Bestiary Complete row,
    FINAL's sprite tiles, the slide's tables, the colours) and its constants"""
    sys.path.insert(0, os.path.join(ROOT, 'tools', 'gbtitle'))
    import title as T, latin_font
    def glyph(ch):
        if ch == ' ': return [0] * 8, 8
        t = latin_font.tile(ch, fg=3, bg=2)
        return [t[r] & t[8 + r] for r in range(8)], 8
    Y_EXT, Y_BEST = 112, 0
    d = T.compose('I', glyph, extras=(('ext', 'Extras', Y_EXT, False), ('best', 'Bestiary Complete', Y_BEST, True)))
    n = len(d['tiles']) // 16
    assert n <= 224, 'title tiles: %d' % n
    blob, cons = bytearray(), {}
    def add(name, data_):
        cons[name] = 0x6000 + len(blob)
        blob.extend(data_)
    add('TT_TILES', d['tiles'])
    add('TT_LOGO', d['logo_map'])
    add('TT_MAP', d['title_map'])
    add('TT_CGREY', d['cont_grey'])
    add('TT_EXT', d['extra']['ext'])
    add('TT_BEST', d['extra']['best'])
    add('TT_SPR', d['spr_tiles'])
    N = 64                                                 # the slide: 64 frames, eased out
    fx, fy = d['spr_xy']
    ease = [(1 - k / (N - 1)) ** 2 for k in range(N)]       # (the part still to travel)
    add('TT_SLX', bytes(fx + round((168 - fx) * e) for e in ease))
    add('TT_SLD', bytes(round((d['fantasy_x'] + d['fantasy_w']) * e) for e in ease))
    add('TT_PAL', b''.join(((r >> 3) | (g >> 3) << 5 | (b >> 3) << 10).to_bytes(2, 'little') for r, g, b in d['colours']))
    assert len(blob) <= 0x2000, 'title data: %d bytes' % len(blob)
    (nx, ny), (cx, cy) = d['menu_xy']
    r = d['rows']
    cons.update(TT_BANK=TT_BANK, TT_N=N, TT_SPY=fy, TT_NT1=min(n, 128), TT_NT2=n - min(n, 128),
                TT_FR0=r['final'][0], TT_FR1=r['final'][1], TT_FN0=r['fantasy'][0], TT_FN1=r['fantasy'][1],
                TT_UL=r['underline'][0], TT_CP=r['copyright'][0], TT_MN0=r['menu'][0], TT_MN1=r['menu'][1],
                TT_CROW=cy // 8, TT_NX=nx, TT_NY=ny, TT_CX=cx, TT_CY=cy, TT_EROW=Y_EXT // 8, TT_EY=Y_EXT,
                TT_BROW=Y_BEST // 8, TT_WY=r['fantasy'][0] * 8, TT_FANX=d['fantasy_x'])
    out = ['%s = $%04X' % kv if isinstance(kv[1], int) and kv[1] > 255 else '%s = %d' % kv for kv in sorted(cons.items())]
    out.append('section bank %d, $6000' % TT_BANK)
    for i in range(0, len(blob), 16):
        out.append('            db ' + ', '.join('$%02X' % b for b in blob[i:i + 16]))
    return '\n'.join(out) + '\n'


def pg_defs(rom):
    import postgame
    if postgame.GBA_PATH:
        src = postgame.pg_source(rom)
    else:                                        # (no Dawn of Souls ROM: no shrine; the tables empty)
        src = 'section bank 116, $5000\n' + ''.join('%s: ds %d\n' % (l, n) for l, n in (
            ('pg_bdep', 16), ('pg_bdmap', 16), ('pg_bform', 16), ('pg_b2', 16), ('pg_bfl', 16), ('pg_fy', 16),
            ('pg_npool', 4), ('pg_ent', 4), ('pg_door', 8), ('pg_orb', 4), ('pg_pool', 8), ('pg_tl', 8),
            ('pg_fixed', 16), ('pg_evt', 2)))
    import bestiary
    return ('PG_ON = %d\nBSD_BANK = %d\nBSD_BANK2 = %d\n' % (1 if postgame.GBA_PATH else 0, bestiary.BSD_BANK, bestiary.BSD_BANK2) +
            'PGM_MAP0 = %d\nPGM_END = %d\nPG_STPAL = %d\n' % (postgame.PG_MAP0, postgame.PG_END,
                                                            postgame.statue(rom)[2]) +
            src + postgame.text_source() + postgame.items_source() + pg_people(rom) + bs_dos(rom) + __import__('cert').source())


BS_DOS_IMG, BS_DOS_ROWS = {}, []                    # (the Dawn of Souls page's rows: bestiary.py's details)


def bs_dos(rom):
    """the Bestiary's Dawn of Souls page (extras.s): per monster (pgbattle.dos_index) the battle set that has it
    first: its data, domain, graphics, silhouette and Super Game Boy banks, its id there, the fiend picture's
    first cell, the shrine (BS_DN 0 without the GBA ROM: no page)"""
    import postgame, pgbattle
    out = ['section bank 107, $6820', 'bs_dtab:']          # (8 bytes a monster, up to 92: free to $6AFF)
    if not postgame.GBA_PATH:
        return '\n'.join(['BS_DN = 0'] + out + ['            ds 8']) + '\n'
    t = [None] * pgbattle.DOS_N
    where = {}
    import shrines
    for s, part, bk, r in postgame.battles(rom):
        db, cb, sb, sgb = bk
        for e, rec in enumerate(r['recs']):
            if rec < 128: continue
            k = pgbattle.dos_index(rec)
            n = shrines.SHRINES[s]['name']
            if n not in where.setdefault(k, []): where[k].append(n)
            if t[k] is None:
                BS_DOS_IMG[k] = (r['banks'][db], e)
                fy = 0x23
                if e >= len(r['recs']) - len(r['boss_names']):
                    b = e - (len(r['recs']) - len(r['boss_names']))
                    fy = 0x03 if r['hanging'][b] else 0x23
                t[k] = [db, cb, sb, sgb, e, fy, s, k]
    have = [k for k in range(pgbattle.DOS_N) if t[k] is not None]   # (only those met in some battle set:
    BS_DOS_ROWS[:] = [BS_DOS_IMG[k] + (where[k],) for k in have]
    for k in have:                                                    #   Poison Naga is in none)
        out.append('            db ' + ', '.join('$%02X' % v for v in t[k]))
    return '\n'.join(['BS_DN = %d' % len(have)] + out) + '\n'


def pg_people(rom):
    """the shrines' people (pgevents.py): bank 116's records and scripts, their words in the post-game's text bank"""
    import postgame, pgevents
    if not postgame.GBA_PATH: return ''
    pgevents.build(rom)
    return pgevents.source(rom, postgame.floors(rom), postgame.PGT_BANK)


def snd_tables(rom):
    ft, tsm, vm = sound.tables(rom)
    db = lambda b: ''.join('            db ' + ', '.join('$%02X' % x for x in b[i:i + 16]) + '\n'
                           for i in range(0, len(b), 16))
    sfx, nz = sound.sfx_data(rom)
    import postgame                                 # (the post-game's tilesets: their FF1 look's music)
    pgm = ''
    if postgame.GBA_PATH:
        for ts, ff1 in sorted(postgame.ts_banks(rom)[1].items()):
            assert 0x20 <= ts, ts
            pgm += 'section bank 7, $%04X\n' % (0x6F00 + ts) + db([tsm[ff1]])
    return (pgm + 'section bank 7, $6F00\n' + db(tsm) + 'section bank 7, $6F10\n' + db(vm) +
            'section bank 7, $7000\n' + db(ft) + 'section bank 7, $%04X\n' % sound.SFX_ADDR +
            db(sfx) + 'section bank 7, $6E40\n' + db(nz))


def mmp_source():
    """the Modern MP table (tools/gbn/modern_mp.py: Dawn of Souls data kept there) at MMP_TAB"""
    import modern_mp
    t = modern_mp.tables()
    return 'section bank %d, $7F00\n' % modern_mp.MMP_BANK + ''.join(
        '            db ' + ', '.join(str(v) for v in t[k:k + 16]) + '\n' for k in range(0, len(t), 16))


def cc_source():
    """the Color's LCD colour correction (Options: LCD, owner 2026-11-24): per mode a 32-entry
    curve applied to each channel before the saturation step (src/cc.s): GBC Corrected deepens
    the mid-tones (the GBC panel washes them out), GBA Corrected lifts them (the GBA's darker
    screen)"""
    out = ['section bank 0, $2F80', 'cc_lut:']
    for gam in (1.25, 0.70):
        v = [min(31, round(31 * (c / 31) ** gam)) for c in range(32)]
        out.append('            db ' + ', '.join(str(x) for x in v))
    return '\n'.join(out) + '\n'


def ap_source():
    """the airship's view (src/air.s; owner, 2026-11-26: the whole world slanted, one even tilt,
    no curve towards a horizon): per level k (0-32, smoothed with the ship's height) the SCY
    offsets of the screen lines. The ground is foreshortened by the same ratio S on every line
    around the ship's line (64, 1:1): line y shows the ground (64 - y) S pixels from the ship's,
    so its SCY moves by (64 - y)(S - 1). S = 1.4 fits the flying ring (rows py - 7 .. + 8: 90
    pixels ahead at the top, 112 behind at the bottom, the ring's edge row redrawn a step ahead).
    An offset changes on only some lines (about 2 in 5 at full height): each level's list is
    line 0's offset, then (line - 1, offset) for every line whose offset changes, then $FF (the
    STAT interrupt comes at those lines only). Bank AP_BANK: level k's list at $4000 + 256 k"""
    YC, S, H = 64, 1.4, 144
    out = []
    for k in range(33):
        t = k / 32; t = t * t * (3 - 2 * t)
        off = [int(round(t * (S - 1) * (YC - y))) & 0xFF for y in range(H)]
        lst = [off[0]]
        for y in range(1, H):
            if off[y] != off[y - 1]:
                lst += [y - 1, off[y]]
        lst.append(0xFF)
        assert len(lst) <= 128, 'airship view: list too long'
        out.append('section bank %d, $%04X' % (AP_BANK, 0x4000 + 256 * k))
        out.append('            db ' + ', '.join(str(v) for v in lst))
    out[0] = out[0] + '\nAP_TAB:'
    return '\n'.join(out) + '\n'


AP_BANK = 114


def ui_strings():
    """the screens' strings as str_<name> labels in code bank 2"""
    out = ['section bank 2, $6C00']
    for n, b in sorted(ui.strings().items()):
        out.append(data.db('str_' + n, b + b'\0'))
    out.append('zz_end_7000:')
    return '\n'.join(out) + '\n'


def town_refl_base(p):
    """the first 8 sprite tiles no object, font or map tile of map pack p uses (0: none)"""
    if p['objs']['tall']:                            # (a tall map: party 0-39, 24-tile blocks)
        b = 40 + 24 * len(p['objs']['blocks'])
        b = (b + 7) & ~7
        return b if b + 8 <= 128 else 0
    bl = set(p['objs']['blocks']); nb = p['n_dmg']; ft = set(p['font_tbl']) - {0}
    lo = [b for b in range(16, 128, 16) if b not in bl]
    hi = [b for b in range(128, 256, 8) if all(b + k >= nb and b + k not in ft and
          not any(b0 <= b + k < b0 + 16 for b0 in bl) for k in range(8))]
    return lo[0] if lo else hi[0] if hi else 0


def data_banks(rom, ff3=None, init=None):
    banks = {}
    import postgame
    if postgame.GBA_PATH:
        postgame.overworld_patch()                   # (the shrines' doors: before the overworld)
    postgame.names_patch(rom)                        # (its items' names, prices, gear)
    data.FONT_CODES = text.field_codes()
    data.TALL = data.tall_maps(rom)
    c = data.common_pack(rom)
    place(banks, COMMON, 0x4000, c['spr_tiles'])
    place(banks, COMMON, 0x4100, c['mapman'])
    place(banks, COMMON, 0x4200, c['tele'])
    place(banks, COMMON, 0x4340, c['rooms'])                  # teleports into rooms (C_ROOMS)
    place(banks, COMMON, 0x4400, c['objtbl'])                 # object 2x2 tables (64)
    place(banks, COMMON, 0x4500, c['init_unsram'])            # new game: save page 0
    place(banks, COMMON, 0x4600, c['init_flags'])             #   and the game flags
    if init:                                                   # test builds: a whole save page
        pg = bytearray(c['init_unsram'] + bytes(256) + c['init_flags'] + bytes(256))
        for a_, v in init: pg[a_] = v
        place(banks, COMMON, 0x5E00, bytes(pg))
    place(banks, COMMON, 0x4700, text.win_palette())
    fd, fc = text.font_banks(rom, ff3)
    place(banks, COMMON, 0x4800, fd)
    place(banks, COMMON, 0x5000, fc)
    place(banks, COMMON, 0x5800, rom.rd(14, talkconst.TALK_DATA, 4 * talkconst.N_OBJ))  # talk data
    kind, _ = talkconst.extract(rom, DIS)
    import cert                                               # (Cornelia's greeter: the Collector's Ring,
    kind = bytearray(kind)                                    #   talk kind 0, loc.s t_ring / extras.s rg_talk;
    assert kind[cert.RING_OBJ] == 22, 'the greeter is not an ordinary talker'   # else FF1's words; kind 0
    assert [o for o in range(1, len(kind)) if kind[o] == 0] == [], 'talk kind 0 in use'   #   was object 0's only)
    kind[cert.RING_OBJ] = 0
    place(banks, COMMON, 0x5C00, bytes(kind))                  # talk routine kind per object id
    place(banks, COMMON, 0x5D00, weapon_slots(rom))           # weapon slots (16), armour (16)
    nb = names.names_bank(rom, ff3)
    nb[0x3000:0x3200] = rom.rd(0x0D, 0xBC00, 0x200)            # item prices (FF1 lut_ItemPrices)
    nb[0x2600:0x2800] = rom.rd(0x0D, 0xBC00, 0x200)            # $6600: FF1's gold amounts (N_GOLD: their codes
                                                               #   name the post-game's gear in N_PRICE)
    for code, pr in names.PRICE.items():                       # (the post-game's items)
        nb[0x3000 + 2 * code:0x3002 + 2 * code] = pr.to_bytes(2, 'little')
    if postgame.GBA_PATH:                                      # (the shrines' shops: pgevents.py; the new
        import pgevents                                        #   consumables' prices at N_PRICE + $380)
        ty, it = pgevents.shop_data()
        n0 = pgevents.FF1_SHOPS
        assert all(x == 0xFF for x in nb[0x3A00 + n0:0x3A00 + n0 + len(ty)]) and 0x3B00 + 5 * n0 + len(it) <= 0x3D00
        nb[0x3A00 + n0:0x3A00 + n0 + len(ty)] = ty
        nb[0x3B00 + 5 * n0:0x3B00 + 5 * n0 + len(it)] = it
        cp = pgevents.cons_prices()
        assert all(x == 0xFF for x in nb[0x3380:0x3380 + len(cp)]) and len(cp) <= 0x80
        nb[0x3380:0x3380 + len(cp)] = cp
    nb[0x3200:0x3300] = rom.rd(0x00, 0xB100, 0x100)            # chest contents (lut_Treasure)
    banks[names.NAMES_BANK] = nb
    banks[ui.MTEXT_BANK] = bytearray(ui.mtext_bank(rom))
    banks[battle.BTL_DATA] = bytearray(battle.data_bank(rom))
    banks[sound.MUS_DATA] = bytearray(rom.prg[13 * 0x4000:14 * 0x4000])   # FF1's music data
    for b, blob in battle.chr_banks(rom).items(): banks[b] = bytearray(blob)
    for b, blob in battle.sil_banks(rom).items(): banks[b] = bytearray(blob)
    place(banks, battle.HITL_BANK, 0x4000, battle.hit_tiles())
    place(banks, battle.TRANS_BANK, 0x4000, battle.trans_tables())
    banks[battle.BOBJ_BANK] = bytearray(battle.obj_bank(rom))
    banks[minimap.MINI_BANK] = bytearray(minimap.bank(rom))
    banks[sgb.SGB_BANK] = bytearray(sgb.bank(rom))
    assert ui.PG_BANK not in banks                             # (code: src/pgen.s)
    import spelldesc                                           # (the magic shops' descriptions)
    assert spelldesc.SDESC_BANK not in banks
    banks[spelldesc.SDESC_BANK] = bytearray(spelldesc.bank())
    import itemdesc, ff1_items                                 # (SELECT on an item: src/idesc.s)
    nmo = {k: ff1_items.T[k] for k in list(range(1, 18)) + list(range(22, 108)) if ff1_items.T.get(k)}
    nmo.update({k: v[1] for k, v in names.OVERRIDE.items()})
    nmo.update({k: v[1] for k, v in names.EXTRA.items()})
    for b, blob in zip((itemdesc.IDESC_BANK, itemdesc.IDESC_BANK2), itemdesc.banks(nmo)):
        assert b not in banks, 'bank %d taken' % b
        banks[b] = bytearray(blob)
    place(banks, COMMON, 0x5D40, b''.join(data.rgb555(c).to_bytes(2, 'little') for c in range(64)))
    banks[3] = bytearray(ui.gfx_bank(rom))                     # UI_GFX
    for b, blob in text.dialogue_banks(90).items():
        banks[b] = bytearray(blob)
    for ts in range(8):
        t = data.tileset_pack(rom, ts)
        place(banks, TS_BANK0 + ts, 0x4000, t['prop'])
        place(banks, TS_BANK0 + ts, 0x4100, t['tsa'])          # UL, UR / DL, DR pages
        place(banks, TS_BANK0 + ts, 0x4300, t['mt_pal'])
        place(banks, TS_BANK0 + ts, 0x4400, t['cgb_tiles'])
    o = data.ow_pack(rom)
    place(banks, OW_TS, 0x4000, o['prop'])
    place(banks, OW_TS, 0x4100, o['tsa'])
    place(banks, OW_TS, 0x4300, o['mt_pal'])
    place(banks, OW_TS, 0x4400, o['cgb_tiles'])
    place(banks, OW_INFO, 0x5000, o['cgb_bg'] + o['cgb_bg'])
    place(banks, OW_INFO, 0x5040, o['cgb_obj'])
    wa, wad, wa_info = water_anim(o)                            # (the animated sea and rivers)
    place(banks, WANIM_BANK, 0x4000, wa)
    place(banks, WANIM_DMG, 0x4000, wad)
    print('water animation:', wa_info)
    place(banks, WTOWN_BANK, 0x4000, town_water(rom))           # (the towns' water tile)
    place(banks, WSHR_BANK, 0x4000, shrine_water(rom))          # (the Undersea Shrine's water)
    wt2_blob, wt2_src = town_water2(rom)                         # (its canal in shadow)
    place(banks, WT2_BANK, 0x4000, wt2_blob)
    place(banks, OW_INFO, 0x7400, o['veh_cgb'])                # vehicle sprites (FF1 OW objects)
    assert 0x5800 + len(o['dmg_tiles']) <= 0x6A00
    place(banks, OW_INFO, 0x6A00, o['veh_dmg'])                # (not $7A00: the font table's $7F00)
    fix = rom.prg[-0x4000:]                                     # FF1's vehicle sprite tables
    place(banks, OW_INFO, 0x5070, fix[0xE3F9 - 0xC000:0xE3F9 - 0xC000 + 9])   # lut_VehicleSprY
    place(banks, OW_INFO, 0x5080, fix[0xE4A6 - 0xC000:0xE4A6 - 0xC000 + 9])   # facing offsets
    vt = fix[0xE4F6 - 0xC000:0xE4F6 - 0xC000 + 64]           # lut_VehicleSprTbl (FF1's order
    vt = b''.join(vt[8 * f:8 * f + 2] + vt[8 * f + 4:8 * f + 6] + vt[8 * f + 2:8 * f + 4] +
                  vt[8 * f + 6:8 * f + 8] for f in range(8))  #   UL, DL, UR, DR -> UL, UR, DL, DR)
    place(banks, OW_INFO, 0x50A0, vt)
    place(banks, OW_INFO, 0x5060, bytes([8]))
    place(banks, OW_INFO, 0x7200, o['party_dmg'])
    place(banks, OW_INFO, 0x7380, o['party_perm'])
    place(banks, OW_INFO, 0x73A0, o['sgb'])
    place(banks, OW_INFO, 0x73C0, o['nes_bg'])                   # (the palette cycling)
    mt, mc = data.mapman_all(rom)                               # the leader's map sprite
    place(banks, minimap.MINI_BANK, 0x6400, mt)
    place(banks, minimap.MINI_BANK, 0x7000, mc)
    pt, ps, pr = minimap.puzzle(rom)                            # the 15-puzzle
    place(banks, minimap.MINI_BANK, 0x7400, pt)
    place(banks, minimap.MINI_BANK, 0x7800, ps + pr)
    te, tg = minimap.the_end(rom)                               # "The End"
    place(banks, minimap.MINI_BANK, 0x7C00, te)
    place(banks, minimap.MINI_BANK, 0x7820, tg)
    place(banks, OW_INFO, 0x7300, b'\0' * 64)                  # no objects
    place(banks, OW_INFO, 0x5100, o['mt_dmg'] + o['mt_dmg'])
    place(banks, OW_INFO, 0x5800, o['dmg_tiles'])
    place(banks, OW_INFO, 0x7F00, o['font_tbl'])                 # (code $20: the black tile)
    place(banks, COMMON, 0x43C0, bytes([o['start'], o['start_y']]))
    for row in range(256):
        place(banks, OW_ROWS + row // 64, 0x4000 + (row % 64) * 256, o['rows'][row])
    for m in range(data.N_MAPS):
        p = data.map_pack(rom, m)
        b = MAP_BANK0 + m
        place(banks, b, 0x4000, p['map'])
        place(banks, b, 0x5000, p['cgb_bg_out'])
        place(banks, b, 0x5020, p['cgb_bg_in'])
        place(banks, b, 0x5040, p['cgb_obj'])
        place(banks, b, 0x5060, bytes([p['ts']]))
        place(banks, b, 0x7200, p['party_dmg'])
        place(banks, b, 0x7380, p['party_perm'])
        place(banks, b, 0x73A0, p['sgb'])
        place(banks, b, 0x73C0, p['nes_bg'])
        ob = p['objs']
        place(banks, b, 0x7300, ob['slots'].ljust(64, b'\0'))      # 15 x (id, x+flags, y, tile)
        place(banks, b, 0x7340, ob['blocks'].ljust(16, b'\0'))     # tile bases of the blocks
        place(banks, b, 0x7350, bytes([len(ob['blocks']), 1 if ob['tall'] else 0]))  # (+1: tall)
        place(banks, b, 0x6800, ob['dmg'])                         # DMG object tiles (pre-shaded)
        place(banks, b, 0x7400, ob['cgb'])                          # CGB object tiles (raw)
        place(banks, b, 0x7F00, p['font_tbl'])                     # DMG font code -> tile
        place(banks, b, 0x5100, p['mt_dmg_out'])
        place(banks, b, 0x5300, p['mt_dmg_in'])
        place(banks, b, 0x5800, p['dmg_tiles'])
    if postgame.GBA_PATH:
        pg_banks(rom, banks)
    assert not OVERLAPS, ["bank %d $%04X+%d over $%04X-$%04X" % ov for ov in OVERLAPS]
    return banks


PG_INFO = {}


def pg_banks(rom, banks):
    """the post-game (postgame.py, shrines.py): its floors as map banks (map m in bank m + 64; $5061 the start
    x, y; $5063 on the M_PG* bytes of src/pg.s), the looks' tilesets, the shrines' battle sets"""
    import postgame, shrines
    fl = postgame.floors(rom)
    bt = postgame.battles(rom)
    tsb, _ = postgame.ts_banks(rom)              # the looks' tilesets: a bank each after the maps
    nb = max(tsb.values()) + 1
    S = shrines.SHRINES
    mus = {}
    for e in fl:
        m, f, ov, s = e['map'], e['f'], e['ov'], e['shrine']
        b = m + 64
        tb = tsb[e['tkey']]
        ov['ts'] = (tb - TS_BANK0) & 0xFF
        if tb not in mus:
            t = ov['t']
            place(banks, tb, 0x4000, t['prop'])
            place(banks, tb, 0x4100, t['tsa'])
            place(banks, tb, 0x4300, t['mt_pal'])
            place(banks, tb, 0x4400, t['cgb_tiles'])
            mus[tb] = e['tkey'][0] if isinstance(e['tkey'], tuple) else 2
        p = data.map_pack(rom, m, ov=ov)
        place(banks, b, 0x4000, p['map'])
        place(banks, b, 0x5000, p['cgb_bg_out'])
        place(banks, b, 0x5020, p['cgb_bg_in'])
        place(banks, b, 0x5040, p['cgb_obj'])
        place(banks, b, 0x5060, bytes([p['ts']]))
        place(banks, b, 0x5061, bytes(f['start']))
        sh = S[s]
        areas = sorted({a for _, _, _, a in sh['floors'] if a})
        role = {'floor': 0, 'castle': 0, 'entrance': 1, 'boss': 2}[e['role']]
        bfi = sh['boss_maps'].index(e['rec']) if e['role'] == 'boss' else 0
        sets = [next(bk for (s_, p_, bk, _) in bt if s_ == s and p_ == part) for part in range(len(sh['sets']))]
        if len(sets) == 1: sets.append(sets[0])
        first1 = min(sh['sets'][1][0]) if len(sh['sets']) > 1 else 255
        blen = 10 if sh['key'] in ('LS', 'WW') else 255
        place(banks, b, 0x5063, bytes([areas.index(e['area']) if e['area'] else 0, s, role, bfi]) +
              bytes(sh['door']) + bytes(sets[0]) + bytes(sets[1]) + bytes([first1, blen]))
        ch = []                                  # its chests: x, y, kind (0 / 1 the lists, 2 + n fixed n)
        nA = 0
        for x, y, kind in f['chests']:
            if e['role'] == 'boss':
                fx = postgame.fixed_index(s, e['rec'])
                if fx is None: continue
                ch.append((x, y, 2 + fx)); continue
            k = 1 if e['role'] == 'castle' and nA >= sh['chests'] else 0
            nA += k == 0
            ch.append((x, y, k))
        assert len(ch) <= 13, (m, len(ch))
        place(banks, b, 0x5080, bytes([len(ch)]) + bytes(v for c in ch for v in c))
        place(banks, b, 0x7200, p['party_dmg'])
        place(banks, b, 0x7380, p['party_perm'])
        place(banks, b, 0x73A0, p['sgb'])
        place(banks, b, 0x73C0, p['nes_bg'])
        ob = p['objs']
        place(banks, b, 0x7300, ob['slots'].ljust(64, b'\0'))
        place(banks, b, 0x7340, ob['blocks'].ljust(16, b'\0'))
        place(banks, b, 0x7350, bytes([len(ob['blocks']), 1 if ob['tall'] else 0]))
        place(banks, b, 0x6800, ob['dmg'])
        place(banks, b, 0x7400, ob['cgb'])
        place(banks, b, 0x7F00, p['font_tbl'])
        place(banks, b, 0x5100, p['mt_dmg_out'])
        place(banks, b, 0x5300, p['mt_dmg_in'])
        place(banks, b, 0x5800, p['dmg_tiles'])
        banks[battle.BTL_DATA][0x0A00 + m + 1] = pgbattle_rate(e)  # (B_RATES: map + 1)
        PG_INFO[m] = f
    for s, sh in enumerate(S):                        # the statues before the sealed doors (each shrine's
        k = postgame.fiend_graphic(rom, sh['orb'])    #   Fiend): after the vehicles' tiles (pg.s pg_veh)
        st_cgb, st_dmg, st_pal = postgame.statue(rom, k)
        place(banks, postgame.STATUE_BANK, 0x4000 + 0x100 * s, st_cgb)
        place(banks, postgame.STATUE_BANK, 0x4400 + 0x100 * s, st_dmg)
    PG_INFO['st_pal'] = st_pal
    for s_, part, bk, r in bt:                        # the battles: their own banks (pgbattle.py)
        for b, blob in r['banks'].items():
            assert b not in banks, 'post-game battle bank %d taken' % b
            banks[b] = bytearray(blob)
    PG_INFO['battle'] = bt
    print('post-game: %d floors, maps %d-%d, banks to %d; battle sets: %d' % (len(fl), fl[0]['map'], fl[-1]['map'],
                                                                             nb - 1, len(bt)))


def pgbattle_rate(e):
    import pgbattle
    return pgbattle.ENC_RATE if e['area'] and e['role'] in ('floor', 'castle') else 0


WANIM_BANK = 106                                 # (src/wanim.s; the DMG's frames in WANIM_DMG)
WANIM_DMG = 108
WTOWN_BANK = 109
TOWN_WATER = 0x0F                                # (tileset 0's water tile: metatiles 39-41, 59)


def town_water(rom):
    """the towns' water (owner, 2026-11-25): tileset 0's one water tile, moving as the sea
    (src/wanim.s wt_cp): two bands of 4 lines, each a pixel sideways per 16 frames, the bands
    8 frames apart; 64 steps (one per 4 frames). $4400 per entry (towns = maps 0-7, 8 = the
    Color) the tile's VRAM address, $4800 + $400 entry its 64 pictures (the DMG's pre-shaded).
    """
    def shifts(t16):
        px = [[(t16[2 * y] >> (7 - x) & 1) | (t16[2 * y + 1] >> (7 - x) & 1) << 1 for x in range(8)]
              for y in range(8)]
        out = bytearray()
        for j in range(64):
            for y in range(8):
                sh = ((j + 3 - 2 * (y // 4)) // 4) % 8
                row = [px[y][(x - sh) % 8] for x in range(8)]
                out += bytes([sum((v & 1) << (7 - x) for x, v in enumerate(row)),
                              sum((v >> 1) << (7 - x) for x, v in enumerate(row))])
        return bytes(out)
    def vram(d): return (0x9000 + 16 * d) if d < 128 else (0x8000 + 16 * d)
    t = data.tileset_pack(rom, 0)
    blob = bytearray(0x3000)
    # the world map's waterfall (owner's audit, 2026-11-25, W2): the one metatile whose two tiles
    # (left / right column, each repeated top and bottom) only it uses, falling a pixel each water
    # step (8 steps): $6C00 the tiles' VRAM (Color, Color, DMG, DMG), $6C10 the Color's 8 x 2
    # pictures, $6D10 the DMG's (src/wanim.s wf_tick)
    o = data.ow_pack(rom)
    wf = [mt for mt in range(128) if o['prop'][2 * mt] & 5 == 5 and o['tsa'][mt] == o['tsa'][256 + mt]
          and o['tsa'][128 + mt] == o['tsa'][384 + mt] and o['tsa'][mt] != o['tsa'][128 + mt]
          and all(o['tsa'][128 * k + m2] not in (o['tsa'][mt], o['tsa'][128 + mt])
                  for k in range(4) for m2 in range(128) if m2 != mt)]
    assert len(wf) == 1, 'waterfall: %r' % wf
    mt = wf[0]
    def fall(t16):
        out = bytearray()
        for st in range(8):
            for y in range(8):
                yy = (y - st) % 8
                out += t16[2 * yy:2 * yy + 2]
        return out
    cid = [o['tsa'][mt], o['tsa'][128 + mt]]
    did = [o['mt_dmg'][mt], o['mt_dmg'][128 + mt]]
    hdr = b''.join(vram(x).to_bytes(2, 'little') for x in cid + did)
    blob[0x2C00:0x2C08] = hdr
    for k in range(2):
        fc = fall(o['cgb_tiles'][16 * cid[k]:16 * cid[k] + 16])
        fd = fall(o['dmg_tiles'][16 * did[k]:16 * did[k] + 16])
        for st in range(8):
            blob[0x2C10 + 32 * st + 16 * k:0x2C20 + 32 * st + 16 * k] = fc[16 * st:16 * st + 16]
            blob[0x2D10 + 32 * st + 16 * k:0x2D20 + 32 * st + 16 * k] = fd[16 * st:16 * st + 16]
    blob[0x410:0x412] = vram(TOWN_WATER).to_bytes(2, 'little')
    blob[0x2800:0x2C00] = shifts(t['cgb_tiles'][16 * TOWN_WATER:16 * TOWN_WATER + 16])
    for m in range(8):
        assert rom.rd(data.BANK_SMINFO, data.TILESETS + m) == 0
        p = data.map_pack(rom, m)
        d = p['mt_dmg_out'][39]
        assert all(p['mt_dmg_out'][128 * k + 39] == d for k in range(4))
        blob[0x400 + 2 * m:0x402 + 2 * m] = vram(d).to_bytes(2, 'little')
        blob[0x800 + 0x400 * m:0xC00 + 0x400 * m] = shifts(p['dmg_tiles'][16 * d:16 * d + 16])
    return bytes(blob)
WSHR_BANK = 115
SHRINE_MAPS = range(42, 47)                     # the Undersea Shrine's five floors
def shrine_water(rom):
    """the Undersea Shrine's water (owner, 2026-11-27: "none of the water animates like the world map
    does"): the floors' blue bubble field is one metatile whose four tiles only it uses (found at build
    time: the commonest metatile of maps 42-46); its 16 x 16 picture moves as the world map's sea
    (water_anim: four bands of 4 lines, each a pixel sideways per 16 frames, in turn 4 frames apart),
    64 steps on the towns' water step (src/wanim.s ws_cp). Bank WSHR_BANK: $4000 + 16 i (i = map - 42,
    5 = the Color): the pictures' page, 0, the four tiles' VRAM (UL, UR, LL, LR); the pictures from
    $4100, $1000 a set (the Color's, then each DMG shading once), 64 bytes a step."""
    from collections import Counter
    ts = rom.rd(data.BANK_SMINFO, data.TILESETS + SHRINE_MAPS[0])
    assert all(rom.rd(data.BANK_SMINFO, data.TILESETS + m) == ts for m in SHRINE_MAPS)
    t = data.tileset_pack(rom, ts)
    cnt = Counter()
    for m in SHRINE_MAPS: cnt.update(data.std_map(rom, m))
    mt = cnt.most_common(1)[0][0]
    cid = [t['tsa'][128 * k + mt] for k in range(4)]
    assert all(t['tsa'][128 * k + m2] not in cid for k in range(4) for m2 in range(128) if m2 != mt), \
        'shrine water: its tiles are shared'
    def dec(t16): return [[(t16[2 * y] >> (7 - x) & 1) | (t16[2 * y + 1] >> (7 - x) & 1) << 1 for x in range(8)] for y in range(8)]
    def enc(px):
        out = bytearray()
        for y in range(8):
            out += bytes([sum((px[y][x] & 1) << (7 - x) for x in range(8)), sum((px[y][x] >> 1) << (7 - x) for x in range(8))])
        return bytes(out)
    ORDER = (0, 2, 1, 3)                         # (as water_anim's sea)
    def frames(tiles4):
        q = [dec(x) for x in tiles4]
        img = [[q[(y >= 8) * 2 + (x >= 8)][y & 7][x & 7] for x in range(16)] for y in range(16)]
        out = bytearray()
        for j in range(64):
            sh = [((j + 3 - ORDER[b]) // 4) % 16 for b in range(4)]
            im = [[img[y][(x - sh[y // 4]) % 16] for x in range(16)] for y in range(16)]
            for k in range(4):
                out += enc([[im[(k >> 1) * 8 + y][(k & 1) * 8 + x] for x in range(8)] for y in range(8)])
        return bytes(out)
    def vram(d): return (0x9000 + 16 * d) if d < 128 else (0x8000 + 16 * d)
    blob = bytearray(0x3100)
    sets = [frames([t['cgb_tiles'][16 * c:16 * c + 16] for c in cid])]
    def hdr(i, page, ids):
        blob[16 * i:16 * i + 2] = bytes([page, 0])
        blob[16 * i + 2:16 * i + 10] = b''.join(vram(d).to_bytes(2, 'little') for d in ids)
    hdr(5, 0x41, cid)
    for i, m in enumerate(SHRINE_MAPS):
        p = data.map_pack(rom, m)
        did = [p['mt_dmg_out'][128 * k + mt] for k in range(4)]
        f = frames([p['dmg_tiles'][16 * d:16 * d + 16] for d in did])
        if f not in sets: sets.append(f)
        hdr(i, 0x41 + 0x10 * sets.index(f), did)
    assert len(sets) <= 3, 'shrine water: %d picture sets' % len(sets)
    for k, f in enumerate(sets): blob[0x100 + 0x1000 * k:0x100 + 0x1000 * k + len(f)] = f
    return bytes(blob)
WT2_BANK = 112
def town_water2(rom):
    """the towns' canal water in shadow (owner, 2026-11-25: "add water movement to the darkened tiles
    of the water"): tileset 0's shadowed water tile (metatiles 40 / 41, upper left) moves as the
    water does, and the corner where the shadow's edge meets open water (41, lower left) moves on
    both sides of its edge, the edge itself still (each row: up to its last shadow pixel the
    shadow's picture, after it the water's). Returns (bank WT2_BANK blob from $4000, the header's
    source: WT2_HDR, 8 bytes an entry (towns = maps 0-7 on the plain Game Boy, 8 = the Color):
    shadow tile VRAM, its pictures' high byte, 0, corner tile VRAM, its pictures' high byte, 0;
    VRAM 0: none). src/wanim.s wt_cp2."""
    def dec(t16): return [[(t16[2 * y] >> (7 - x) & 1) | (t16[2 * y + 1] >> (7 - x) & 1) << 1 for x in range(8)]
                          for y in range(8)]
    def enc(px):
        out = bytearray()
        for row in px:
            out += bytes([sum((v & 1) << (7 - x) for x, v in enumerate(row)),
                          sum((v >> 1) << (7 - x) for x, v in enumerate(row))])
        return bytes(out)
    def frames(t16):                                  # as town_water: two bands of 4 lines
        px = dec(t16)
        return [[[px[y][(x - ((j + 3 - 2 * (y // 4)) // 4) % 8) % 8] for x in range(8)] for y in range(8)]
                for j in range(64)]
    def vram(d): return (0x9000 + 16 * d) if d < 128 else (0x8000 + 16 * d)
    t = data.tileset_pack(rom, 0)
    tsa = t['tsa']
    sh_c, co_c = tsa[40], tsa[256 + 41]                # (UL of 40, DL of 41)
    assert tsa[41] == sh_c and tsa[128 + 40] == TOWN_WATER and tsa[256 + 40] == sh_c
    uses = lambda tid, tab: sorted((k, m) for k in range(4) for m in range(128) if tab[128 * k + m] == tid)
    assert uses(sh_c, tsa) == [(0, 40), (0, 41), (2, 40)] and uses(co_c, tsa) == [(2, 41)], 'shared tiles'
    cpx = dec(t['cgb_tiles'][16 * co_c:16 * co_c + 16])
    edge = [max([x for x in range(8) if cpx[y][x] == 3] or [-1]) for y in range(8)]
    def corner(fs, fw):
        return b''.join(enc([[fs[j][y][x] if x <= edge[y] else fw[j][y][x] for x in range(8)] for y in range(8)])
                        for j in range(64))
    blob = bytearray(); hdr = bytearray()
    def add(pics):
        nonlocal blob
        hi = 0x40 + len(blob) // 256
        blob += pics
        assert len(blob) <= 0x3F00
        return hi
    entries = {}
    tl = t['cgb_tiles']
    fs = frames(tl[16 * sh_c:16 * sh_c + 16]); fw = frames(tl[16 * TOWN_WATER:16 * TOWN_WATER + 16])
    entries[8] = (vram(sh_c), add(b''.join(enc(f) for f in fs)), vram(co_c), add(corner(fs, fw)))
    for m in range(8):
        p = data.map_pack(rom, m)
        md = p['mt_dmg_out']
        if md[40] == 0 or md[256 + 41] == 0 or md[39] == 0:
            entries[m] = (0, 0, 0, 0); continue
        ds, dc, dw = md[40], md[256 + 41], md[39]
        for tab in (p['mt_dmg_out'], p['mt_dmg_in']):
            assert sorted(set(uses(dc, tab))) == [(2, 41)], 'DMG corner shared on map %d' % m
        dt = p['dmg_tiles']
        fs = frames(dt[16 * ds:16 * ds + 16]); fw = frames(dt[16 * dw:16 * dw + 16])
        same = all(fs[j] == fs[0] for j in range(64))      # (a one-shade shadow: nothing moves)
        sv = (0, 0) if same else (vram(ds), add(b''.join(enc(f) for f in fs)))
        if not same:
            for tab in (p['mt_dmg_out'], p['mt_dmg_in']):
                assert sorted(set(uses(ds, tab))) == [(0, 40), (0, 41), (2, 40)], 'DMG shadow shared'
        entries[m] = sv + (vram(dc), add(corner(fs, fw)))
    for e in range(9):
        a, b, c, d = entries[e]
        hdr += bytes([a & 255, a >> 8, b, 0, c & 255, c >> 8, d, 0])
    src = 'section bank 99, $4A80\nWT2_HDR:\n' + '            db %s\n' % ', '.join('$%02X' % v for v in hdr)
    return bytes(blob), src


def tall_source(rom):
    """the tall maps' tables (src/tall.s, bank 113): FF1's frame tables re-laid as pairs"""
    c = data.common_pack(rom)
    pairs, ot16, ot8 = data.tall_pairs(c['objtbl'])
    pp, pt16, pt8 = data.tall_pairs(c['mapman'])
    assert pp == pairs
    pt16 = bytes(v + 16 if i % 2 == 0 else v for i, v in enumerate(pt16))      # (party pairs at 16)
    db = lambda name, b: name + ':\n' + ''.join('            db %s\n' % ', '.join('$%02X' % v for v in b[i:i + 16])
                                              for i in range(0, len(b), 16))
    rev = bytes(int('{:08b}'.format(i)[::-1], 2) for i in range(256))
    return ('section bank 113, $7000\n' + db('TL_PT8', c['mapman']) + 'section bank 113, $7100\n' +
            db('TL_PT16', pt16) + 'section bank 113, $7200\n' + db('TL_OT8', ot8) +
            'section bank 113, $7300\n' + db('TL_OT16', ot16) + 'section bank 113, $7400\n' +
            db('TL_PAIRS', bytes(v for p in pairs for v in p)) + 'section bank 113, $7F00\n' + db('TL_REV', rev))


def refl_source(rom):
    """the reflection's water (owner, 2026-11-25: the reflection should slip into the shore):
    per overworld metatile one byte, a bit per 8 x 8 quarter drawn with open water (bit 0 UL,
    1 UR, 2 DL, 3 DR): a quarter whose tile is one of the open sea's or the river's tiles (the
    commonest sea and river metatiles of the map, as water_anim). Coasts drawn half in water
    count by their quarters, whatever their walking property says. src/refl.s refl_clip."""
    o = data.ow_pack(rom)
    prop, tsa = o['prop'], o['tsa']
    freq = {}
    for r_ in o['rows']:
        for v in r_: freq[v & 0x7F] = freq.get(v & 0x7F, 0) + 1
    def kind(mt):
        d = prop[2 * mt]
        if not d & 1 or (d & 6) == 6: return None
        return 'sea' if not d & 4 else 'river'
    water = set()
    for want in ('sea', 'river'):
        cand = [mt for mt in range(128) if kind(mt) == want]
        if cand:
            mt = max(cand, key=lambda m: freq.get(m, 0))
            water |= {tsa[128 * k + mt] for k in range(4)}
    tab = [sum(1 << k for k in range(4) if tsa[128 * k + mt] in water) for mt in range(128)]
    # per pixel (owner, 2026-11-25: the reflection on the coasts too, cut to their water): for
    # each metatile, quarter and pixel row a byte, bit 7 the left pixel, set where the pixel
    # shows a colour of the open sea's / river's pictures; only metatiles drawn next to water
    # somewhere on the map (a blue roof inland stays dry). REFL_MASK + 32 mt + 8 quarter + row
    tiles, pal, mt_pal = o['cgb_tiles'], o['cgb_bg'], o['mt_pal']
    def px(mt, k, y, x):
        t = tiles[16 * tsa[128 * k + mt]:16 * tsa[128 * k + mt] + 16]
        v = (t[2 * y] >> (7 - x) & 1) | (t[2 * y + 1] >> (7 - x) & 1) << 1
        c = 2 * (4 * mt_pal[mt] + v)
        return pal[c] | pal[c + 1] << 8
    wcol = {px(mt, k, y, x) for mt in range(128) if tab[mt] == 15
            for k in range(4) for y in range(8) for x in range(8)}
    wet = {mt for mt in range(128) if tab[mt] == 15}
    near = set(wet)
    rows = o['rows']
    for y in range(256):
        for x in range(256):
            if rows[y][x] & 0x7F in wet:
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    near.add(rows[(y + dy) & 255][(x + dx) & 255] & 0x7F)
    # (2026-11-26: the marsh's blue dashes, under 64 water pixels a tile, cast no reflection: cut
    # there every frame, the plain Game Boy ran late; the coasts' tiles, 95+ pixels, keep their
    # masks so the reflection slips into the shore pixel by pixel)
    near = {mt for mt in near if sum(px(mt, k, y, x) in wcol for k in range(4) for y in range(8)
                                     for x in range(8)) >= 64}
    mask = bytearray(4096)
    for mt in range(128):
        if mt not in near: continue
        for k in range(4):
            for y in range(8):
                mask[32 * mt + 8 * k + y] = sum(0x80 >> x for x in range(8) if px(mt, k, y, x) in wcol)
    # the plain Game Boy's own: its pre-shaded tiles (a coast's water edge can be shaded as
    # land there), the shades of the open water's pictures (REFL_MASK + $1000)
    dt, mtd = o['dmg_tiles'], o['mt_dmg']
    def pxd(mt, k, y, x):
        t = dt[16 * mtd[128 * k + mt]:16 * mtd[128 * k + mt] + 16]
        return (t[2 * y] >> (7 - x) & 1) | (t[2 * y + 1] >> (7 - x) & 1) << 1
    wsh = {pxd(mt, k, y, x) for mt in wet for k in range(4) for y in range(8) for x in range(8)}
    mask += bytes(4096)
    for mt in range(128):
        if mt not in near: continue
        for k in range(4):
            for y in range(8):
                mask[4096 + 32 * mt + 8 * k + y] = sum(0x80 >> x for x in range(8) if pxd(mt, k, y, x) in wsh)
    # the plain Game Boy's party on the overworld, every class pre-shaded as party_spr shades
    # it there (its tiles ranked by o['party_perm'], palette by the tile's bit 1): the
    # reflection's masked tiles read them as they are (REFL_PDMG + 256 class + 16 tile)
    perm = o['party_perm']; pdmg = bytearray()
    for c in range(12):
        for t in range(16):
            pb = perm[2 * c + (t >> 1 & 1)]
            raw = rom.rd(data.BANK_MAPCHR, data.MAPMAN_CHR + 0x100 * c + 16 * t, 16)
            pdmg += data.gb_tile(raw, (0, pb & 3, pb >> 2 & 3, pb >> 4 & 3))
    # each quarter whole: $FF all water, $00 none, $01 mixed (Color at REFL_UNI, DMG + $200)
    uni = bytearray()
    for base in (0, 4096):
        for mt in range(128):
            for k in range(4):
                rows8 = mask[base + 32 * mt + 8 * k:base + 32 * mt + 8 * k + 8]
                uni.append(0xFF if all(v == 0xFF for v in rows8) else 0 if not any(rows8) else 1)
    # the towns (tileset 0, maps 0-7; owner, 2026-11-25: "enable reflections in towns"): their water
    # is whole tiles (the water tile, the canal in shadow and its corner), so a quarter flag per
    # metatile ($FF water) is the mask (rows from RF_ROWSFF / RF_ROWS00); and per map the first 8
    # sprite tiles no object, font or map tile uses for the masked tiles (0: none)
    tt = data.tileset_pack(rom, 0)
    ttsa = tt['tsa']
    twet = {TOWN_WATER, ttsa[40], ttsa[256 + 41]}
    twat = bytes(0xFF if ttsa[128 * k + mt] in twet else 0 for mt in range(128) for k in range(4))
    tbase = bytearray()
    for m in range(8):
        tbase.append(town_refl_base(data.map_pack(rom, m)))
    tbase += bytes([0x70, 0])                       # (8: the overworld; 9: no reflection)
    p0 = data.map_pack(rom, 0)
    c = 2 * (4 * tt['mt_pal'][39] + 2)
    twc = p0['cgb_bg_out'][c:c + 2]
    town = ('section bank 111, $4800\nRF_TWAT:\n' +
            ''.join('            db %s\n' % ', '.join('$%02X' % v for v in twat[i:i + 16]) for i in range(0, 512, 16)) +
            'RF_ROWSFF:  db ' + ', '.join(['$FF'] * 8) + '\nRF_ROWS00:  db ' + ', '.join(['0'] * 8) + '\n' +
            'section bank 99, $469A\nRF_TWC:     db $%02X, $%02X\nRF_TBT:     db %s\n' %
            (twc[0], twc[1], ', '.join('$%02X' % v for v in tbase)))
    return (town + 'section bank 111, $7000\nREFL_UNI:\n' +
            ''.join('            db %s\n' % ', '.join('$%02X' % v for v in uni[i:i + 16]) for i in range(0, len(uni), 16)) +
            'section bank 111, $7400\nREFL_PDMG:\n' +
            ''.join('            db %s\n' % ', '.join('$%02X' % v for v in pdmg[i:i + 16]) for i in range(0, len(pdmg), 16)) +
            'section bank 111, $5000\nREFL_MASK:\n' +
            ''.join('            db %s\n' % ', '.join('$%02X' % v for v in mask[i:i + 16]) for i in range(0, len(mask), 16)))


def water_anim(o):
    """the animated water (owner's list, 2026-11-24; owner, 2026-11-26: the coasts' water moving with
    the sea, the land still; all water in step). The commonest open sea metatile's 16 x 16 picture
    moves as Final Fantasy Legend III's water, made finer: four bands of 4 lines, each a pixel
    sideways per 16 frames, in turn 4 frames apart (order 0, 2, 1, 3): 64 steps, one per 4 frames.
    Every overworld tile with water in it (the water colours of that picture; not the marsh's
    dashes) is a slot: its water pixels show the moving picture at its corner, its land as drawn.
    River tiles move the same way downwards, all columns together (a tile fills every corner of the
    open river), a pixel per 16 frames, two steps after the sea's band (river step r = ((s + 2) / 4)
    & 15), so their copies fall in other frames than the sea's.
    Each bank (the Color's, the DMG's pre-shaded): $4008 the sea's main colour (RGB555: the
    reflection's water); copy lists of records (VRAM address, its bit 0 set for 16 bytes else 8;
    the bytes), ended by a zero word, packed from $4100: the sea's step s (from step s - 1) at the
    word $4080 + 2 s, the river's step r at $4040 + 2 r, every slot whole at step 0 (a map's
    load) at $4010."""
    prop, tsa, tbl = o['prop'], o['tsa'], o['mt_dmg']
    ct, dt, pal, mtp = o['cgb_tiles'], o['dmg_tiles'], o['cgb_bg'], o['mt_pal']
    freq = {}
    for r_ in o['rows']:
        for v in r_: freq[v & 0x7F] = freq.get(v & 0x7F, 0) + 1
    def kind(mt):
        d = prop[2 * mt]
        if not d & 1 or (d & 6) == 6: return None
        return 'sea' if not d & 4 else 'river'
    def dec(t):
        return [[(t[2 * y] >> (7 - x) & 1) | (t[2 * y + 1] >> (7 - x) & 1) << 1 for x in range(8)] for y in range(8)]
    def enc(px):
        out = bytearray()
        for y in range(8):
            lo = hi = 0
            for x in range(8):
                v = px[y][x]; lo |= (v & 1) << (7 - x); hi |= (v >> 1) << (7 - x)
            out += bytes([lo, hi])
        return bytes(out)
    def colr(mt, v): p_ = mtp[mt]; return int.from_bytes(pal[8 * p_ + 2 * v:8 * p_ + 2 * v + 2], 'little')
    def cidx(mt, c):
        for v in range(4):
            if colr(mt, v) == c: return v
        return None
    ORDER = (0, 2, 1, 3)
    def img16(tl):
        q = [dec(t) for t in tl]
        return [[q[(y >= 8) * 2 + (x >= 8)][y & 7][x & 7] for x in range(16)] for y in range(16)]
    def shift(img, j, vert):
        if vert:
            return [[img[(y - j) % 16][x] for x in range(16)] for y in range(16)]
        sh_b = [((j + 3 - ORDER[b]) // 4) % 16 for b in range(4)]
        return [[img[y][(x - sh_b[y // 4]) % 16] for x in range(16)] for y in range(16)]
    used = [m for m in range(128) if freq.get(m, 0)]
    sea = max((m for m in used if kind(m) == 'sea'), key=lambda m: freq[m])
    riv = max((m for m in used if kind(m) == 'river'), key=lambda m: freq[m])
    wcol = {colr(sea, v) for k in range(4) for row in dec(ct[16 * tsa[128 * k + sea]:16 * tsa[128 * k + sea] + 16]) for v in row}
    def nbr(m):
        c = {}
        for y in range(256):
            for x in range(256):
                if o['rows'][y][x] & 0x7F == m:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        k_ = kind(o['rows'][(y + dy) & 255][(x + dx) & 255] & 0x7F)
                        if k_: c[k_] = c.get(k_, 0) + 1
        return max(c, key=c.get) if c else None
    marsh = {m for m in used if not kind(m) and
             0 < sum(colr(m, v) in wcol for k in range(4) for row in dec(ct[16 * tsa[128 * k + m]:16 * tsa[128 * k + m] + 16]) for v in row) < 64}
    # (the marsh: a few blue dashes, under 64 water pixels a metatile; the coasts have 95+)
    def water_of(m):
        k_ = kind(m) or nbr(m)
        return k_
    # (metatile, corner) uses with water: the water mask from the Color's colours
    # the shore's foam (owner, 2026-11-26: only the water moves): light water pixels reached from
    # the land through light pixels within 3 steps stay as drawn, the waves move under them
    lum = lambda c: (c & 31) + (c >> 5 & 31) + (c >> 10 & 31)
    light = max(wcol, key=lum)
    uses = []
    for m in used:
        if m in marsh: continue
        mimg = img16([ct[16 * tsa[128 * k + m]:16 * tsa[128 * k + m] + 16] for k in range(4)])
        mc = [[colr(m, mimg[y][x]) for x in range(16)] for y in range(16)]
        foam = set(); front = [(x, y) for y in range(16) for x in range(16) if mc[y][x] not in wcol]
        for d in range(3):
            nxt = []
            for x, y in front:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        a_, b_ = x + dx, y + dy
                        if 0 <= a_ < 16 and 0 <= b_ < 16 and mc[b_][a_] == light and (a_, b_) not in foam:
                            foam.add((a_, b_)); nxt.append((a_, b_))
            front = nxt
        for k in range(4):
            qy, qx = k >> 1, k & 1
            pure = all(mc[qy * 8 + y][qx * 8 + x] in wcol for y in range(8) for x in range(8))
            mask = [[mc[qy * 8 + y][qx * 8 + x] in wcol and (pure or (qx * 8 + x, qy * 8 + y) not in foam)
                     for x in range(8)] for y in range(8)]       # (a tile all water: no foam in it)
            if any(any(r_) for r_ in mask): uses.append((m, k, mask))
    srcimg = {}
    def src_of(m, dmg):
        w = water_of(m)
        if w == 'river':
            # (a river metatile filling every corner with one tile: its own picture moves; else the
            # open river's)
            mm = m if kind(m) == 'river' and len({tsa[128 * k + m] for k in range(4)}) <= 2 and \
                all(tsa[128 * k + m] == tsa[128 * (k ^ 2) + m] for k in range(4)) else riv
        else:
            mm = sea
        key = (mm, dmg)
        if key not in srcimg:
            ids = [(tbl if dmg else tsa)[128 * k + mm] for k in range(4)]
            srcimg[key] = img16([(dt if dmg else ct)[16 * t:16 * t + 16] for t in ids])
        return w == 'river', mm, srcimg[key]
    def slots(dmg):
        out = {}                                        # tile -> (vertical, 64 or 16 pictures)
        for m, k, mask in uses:
            t = (tbl if dmg else tsa)[128 * k + m]
            vert, mm, img = src_of(m, dmg)
            px = dec((dt if dmg else ct)[16 * t:16 * t + 16])
            pics = []
            for j in range(16 if vert else 64):
                sh = shift(img, j, vert)
                qy, qx = k >> 1, k & 1
                p_ = [[0] * 8 for _ in range(8)]
                for y in range(8):
                    for x in range(8):
                        if not mask[y][x]: p_[y][x] = px[y][x]; continue
                        v = sh[qy * 8 + y][qx * 8 + x]
                        if not dmg:
                            v = cidx(m, colr(mm, v))
                            assert v is not None, (m, k)
                        p_[y][x] = v
                pics.append(enc(p_))
            if t in out:
                assert out[t] == (vert, pics), 'water tile %d used two ways' % t
            out[t] = (vert, pics)
        return out
    def va(t): return (0x9000 + 16 * t) if t < 128 else (0x8000 + 16 * t)
    def bank(dmg):
        sl = slots(dmg)
        b = bytearray(b'\xff' * 0x4000)
        b[8:10] = water.to_bytes(2, 'little')
        def rec(t, half, data):                         # half: 0 rows 0-3, 1 rows 4-7, 2 whole
            a_ = va(t) + (8 if half == 1 else 0) + (1 if half == 2 else 0)
            return a_.to_bytes(2, 'little') + data
        pos = [0x4100]
        def lst(recs):
            blob = b''.join(recs) + bytes(2)
            at = pos[0]
            assert at + len(blob) <= 0x8000, 'water lists overflow'
            b[at - 0x4000:at - 0x4000 + len(blob)] = blob
            pos[0] += len(blob)
            return at
        for vert, n, index in ((False, 64, 0x4080), (True, 16, 0x4040)):
            for j in range(n):
                recs = []
                for t, (v_, pics) in sorted(sl.items()):
                    if v_ != vert: continue
                    a_, p_ = pics[j], pics[j - 1]
                    top, bot = a_[:8] != p_[:8], a_[8:] != p_[8:]
                    if top and bot: recs.append(rec(t, 2, a_))
                    elif top: recs.append(rec(t, 0, a_[:8]))
                    elif bot: recs.append(rec(t, 1, a_[8:]))
                at = lst(recs)
                b[index - 0x4000 + 2 * j:index - 0x4000 + 2 * j + 2] = at.to_bytes(2, 'little')
        at = lst([rec(t, 2, pics[0]) for t, (v_, pics) in sorted(sl.items())])
        b[0x10:0x12] = at.to_bytes(2, 'little')
        return bytes(b), len(sl)
    cnt = [0] * 4
    for t in [tsa[128 * k + sea] for k in range(4)]:
        for row in dec(ct[16 * t:16 * t + 16]):
            for v in row: cnt[v] += 1
    k_ = cnt.index(max(cnt)); p_ = mtp[sea]
    water = int.from_bytes(pal[8 * p_ + 2 * k_:8 * p_ + 2 * k_ + 2], 'little')
    bc, nc = bank(False)
    bd, nd = bank(True)
    return bc, bd, 'sea %d, river %d, %d Color tiles, %d DMG tiles, marsh %s' % (sea, riv, nc, nd, sorted(marsh))


def main():
    a = sys.argv[1:]
    nes = a[a.index('--nes') + 1] if '--nes' in a else os.path.join(ROOT, 'build', 'ff1_gb.nes')
    out = a[a.index('--out') + 1] if '--out' in a else os.path.join(ROOT, 'build', 'Final Fantasy.gb')
    st = a[a.index('--start') + 1].split(',') if '--start' in a else ['$FE', '0', '0']
    st = (list(st) + ['0'])[:4]                  # MAP,X,Y[,ROOM]
    rom = data.Rom(nes)
    data.FONT_CODES = text.field_codes()            # (before the sources: refl_source's town
                                                    #   table reads the maps' fonts; without it
                                                    #   Onrac had no tiles: owner's list, 2026-11-26)
    data.TALL = data.tall_maps(rom)                  # (tall maps: 8 x 16 people; data.map_objects)
    ff3 = names.ff3_rom(a[a.index('--ff3') + 1] if '--ff3' in a else None)
    import gba, postgame                         # (the post-game: the user's Dawn of Souls ROM, optional)
    gpath = a[a.index('--gba') + 1] if '--gba' in a else gba.DEFAULT
    postgame.GBA_PATH = gpath if os.path.exists(gpath) else None
    print('post-game: %s' % ('from ' + gpath if postgame.GBA_PATH else 'off (no Dawn of Souls ROM)'))
    init = None                                  # --init ADDR=VAL,.. (save page offsets $000-$3FF)
    if '--init' in a:
        init = []
        for kv in a[a.index('--init') + 1].split(','):
            k, v = kv.split('=')
            if '*' in k:                         # ADDR*N=VAL: N bytes
                k, n = k.split('*')
            else: n = 1
            for j in range(int(n)): init.append((int(k, 16) + j, int(v, 16)))
    src = ('START_MAP = %s\nSTART_X = %s\nSTART_Y = %s\nSTART_ROOM = %s\n' % tuple(st) +
           'SND_MASK = $%02X\n' % int(os.environ.get('GBN_SND_MASK', 'FF'), 16) +
           'VOL_FORCE = %d\n' % {'0': 0, '1': 2, '2': 1, '3': 3}[os.environ.get('GBN_VOLMODE', '0')] +
           'TEST_INIT = %d\n' % (1 if init else 0) + 'FONT_D0 = $%02X\n' % text.code_of('0') + sound.mus_defs(rom) + sound.sfx_defs() +
           'STORY_FIRST = %d\nSTORY_END = %d\nSTORY_CRED = %d\n' % (ui.story_pages(rom)[1], len(ui.story_pages(rom)[0]), ui.CREDIT_PAGES) +
           'ENC_OW = %s\n' % (a[a.index('--enc') + 1] if '--enc' in a else '10') +
           'START_BATTLE = %s\n' % (a[a.index('--battle') + 1] if '--battle' in a else '$FF') +
           'START_DLG = %s\n' % (a[a.index('--dlg') + 1] if '--dlg' in a else '$FF') +
           'START_SHOP = %s\n' % (a[a.index('--shop') + 1] if '--shop' in a else '$FF') + talk_defs(rom) + item_defs(rom) + magic_defs(rom) +
           open(os.path.join(HERE, '..', 'gb', 'rt', 'hw.s')).read() +
           open(os.path.join(HERE, 'src', 'main.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'objects.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'text.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'talk.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'screens.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'title.s')).read() + '\n' + title_source() +
           open(os.path.join(HERE, 'src', 'menu.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'shop.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'ul.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'pal.s')).read() + '\n' + refl_source(rom) + '\n' + town_water2(rom)[1] + '\n' +
           open(os.path.join(HERE, 'src', 'tall.s')).read() + '\n' + tall_source(rom) + '\n' +
           open(os.path.join(HERE, 'src', 'btl.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'btl2.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'btl3.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'btl4.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'btl5.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'btl6.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'loc.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'field2.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'sgb.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'mmp.s')).read() + '\n' + mmp_source() +
           open(os.path.join(HERE, 'src', 'cc.s')).read() + '\n' + cc_source() +
           open(os.path.join(HERE, 'src', 'air.s')).read() + '\n' + ap_source() +
           open(os.path.join(HERE, 'src', 'fx.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'refl.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'wanim.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'sgbx.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'extras.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'packs.s')).read() + '\n' +
           ('IDESC_BANK = %d\n' % __import__('itemdesc').IDESC_BANK) +
           open(os.path.join(HERE, 'src', 'idesc.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'pgen.s')).read() + '\n' + ui.pg_source() +
           pg_defs(rom) + open(os.path.join(HERE, 'src', 'pg.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'snd.s')).read() + '\nsection bank 7, $4400\n' + sound.engine_source() + '\n' +
           snd_tables(rom) +
           'section bank 104, $6000\n' +              # (the small font's glyphs: bank BTL6)
           battle.vwf_source() + ui.status_words() + ui_strings() + ui.loc_source() +
           ('STR_BANK0 = %d\n' % __import__('strategy').STR_BANK0) + __import__('strategy').glyph_source(rom, ff3) +
           domains_source(rom))
    import re                                    # (constants from every module first: the
    defs = [l for l in src.split('\n') if re.match(r'^[A-Za-z_]\w*\s+=', l)]   #   assembler
    rest = [l for l in src.split('\n') if not re.match(r'^[A-Za-z_]\w*\s+=', l)] #   needs them
    src = '\n'.join(defs + rest)                                                  #   defined first)
    r = asm(src)
    if os.environ.get('GBN_GAPS'):              # free runs (16+ bytes) of a code bank: GBN_GAPS=6
        gb = int(os.environ['GBN_GAPS']); run = []
        for off in range(0x4000 + 1):
            if off < 0x4000 and not r.claimed.get((gb, off)): run.append(off)
            else:
                if len(run) >= int(os.environ.get('GBN_GAPMIN', 16)): print('bank %d free: $%04X-$%04X (%d)' % (gb, run[0] + (0x4000 if gb else 0), run[-1] + (0x4000 if gb else 0), len(run)))
                run = []
    for lbl in ('qbuf', 'oam_buf', 'objs', 'game_flags', 'font_tbl', 'win_buf'):
        assert r.labels[lbl] % 0x100 == 0, '%s at %04X not aligned' % (lbl, r.labels[lbl])
    banks = dict(r.banks)
    for b, blob in data_banks(rom, ff3, init).items():
        assert b not in banks, 'bank %d used by code and data' % b
        banks[b] = blob
    import bestiary                              # (the Bestiary's detail pages)
    for part in bestiary.bank(rom, BS_DOS_ROWS):
        for b, blob in part.items():
            assert b not in banks, 'bank %d taken' % b
            banks[b] = bytearray(blob)
    import strategy                              # (the Bestiary's Strategy pages: strategy_en.py)
    for b, blob in strategy.banks(rom, ff3, battle.data_bank(rom)).items():
        assert b not in banks, 'bank %d taken' % b
        banks[b] = blob
    import spelldesc                             # (the magic shops' descriptions: no other data there)
    assert bytes(banks[spelldesc.SDESC_BANK][:128]) == spelldesc.bank()[:128], 'spell descriptions overwritten'
    import itemdesc
    assert banks[itemdesc.IDESC_BANK][3:6] != b'\xff\xff\xff' and \
        all(x == 0xFF for x in banks[itemdesc.IDESC_BANK2][-64:]), 'item descriptions overwritten'
    img = make_rom(banks, 'FINAL FANTASY', cart_type=0x1B, rom_banks=ROM_BANKS, ram_size_code=0x03,
                   sgb=True, cgb=0x80)
    open(out, 'wb').write(img)
    open(out[:-3] + '.sym', 'w').write(r.sym_file())
    open(out[:-3] + '.lab', 'w').write(''.join('%04x %s\n' % (a, n) for n, a in sorted(r.labels.items(), key=lambda x: x[1])
                                               if isinstance(a, int) and 0xC000 <= a < 0x10000))
    print('wrote %s (%d KB), bank 0 used %d bytes' % (out, len(img) // 1024, len(r.banks[0])))
    if os.environ.get('GBN_SPACE'):              # room left: per bank, bytes no code or data claims
        used = {}
        for (b, off) in r.claimed:
            used.setdefault(b, set()).add(off)
        for b, spans in PLACED.items():
            for a0, a1 in spans:
                used.setdefault(b, set()).update(range(a0 - 0x4000, a1 - 0x4000))
        tot = 0                                  # (counted: runs of 64+ filler bytes ($FF in
        for b in range(ROM_BANKS):               #   the image) no code or placed data claims;
            u = used.get(b, ())                  #   some banks are filled without place())
            free = run = 0
            for off in range(0x4001):
                if off < 0x4000 and off not in u and img[b * 0x4000 + off] == 0xFF:
                    run += 1
                    continue
                if run >= 64:
                    free += run
                run = 0
            tot += free
            print('space bank %3d: %5d free' % (b, free))
        print('space total: %d KB free of %d KB' % (tot // 1024, ROM_BANKS * 16))


if __name__ == '__main__':
    main()
