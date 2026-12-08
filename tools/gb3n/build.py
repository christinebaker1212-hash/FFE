"""Build the native FF3 Game Boy Color ROM (tools/gb3n): the user's English NES ROM (made by the
FF3 pipeline: tools/ff3_mmc5/build.py + tools/ff3/insert.py -> build/ff3_en.nes) is the only input.

usage: build.py [EN.nes] [--map ID] [--group G] [--x X --y Y] [--out ROM]
  group 0-2: map sets (worlds 0, 1, 2+); 3 + w: world map w (then --x / --y: the party)"""
import os, sys, re
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(ROOT, 'tools', 'gb'))
from data import Rom, nes2gb, shadow_font
from asm_sm83 import asm, make_rom
import build as gb1                     # tools/gb/build.py: NES_RGB (the 2C02 colours)


def rgb555(c):
    v = gb1.NES_RGB[c & 0x3F]
    r, g, b = v >> 16, (v >> 8) & 255, v & 255
    return (r >> 3) | (g >> 3) << 5 | (b >> 3) << 10


TS_BANK = 8                             # the 8 tilesets: $4000 + $700 ts (TL TR BL BR ATTR P1 P2)
MT_BANK = 9                             # map entries: 64 bytes, (group * 256 + id) -> bank 9 + group
LAY_BANK0 = 12                          # layouts: 16 a bank
CHR_BANK0 = LAY_BANK0 + 16              # BG tile sets (GB format): 4 a bank
SPR_BANK = CHR_BANK0 + 16               # walking characters: $4000 + $100 job; frames $7F00
WLD_BANK = SPR_BANK + 1                 # world maps: tilesets $4000 + $700 k (k = w >> 1), entries
                                        #   $7000 + 64 w, entrance destinations $7400 + 64 w
WCHR_BANK = WLD_BANK + 1                # world BG tiles: $4000 + $1000 k
NPCT_BANK = WCHR_BANK + 1               # npc tables: $4000 graphics ids (worlds 0-1), $4100 (2+),
                                        #   $4200 / $4300 speeds, $4400 frames, $4500 random
                                        #   table, $4600 new-game switches
NPCL_BANK = 64                          # npc lists: $4000 + 64 index (12 records + 0)
NPCG_BANK0 = 65                         # npc graphics (GB format): $4000 + $100 (g & 63), 2 banks
EVT_BANK = 67                           # FF3 banks 2C / 2D (npc / trigger / event scripts) as they are
GAME_BANK = 74                          # tables: $4000 / $4100 treasure contents (world 0 / others),
                                        #   $4200 item prices (2 bytes), $4400 item names (16 each),
                                        #   $5400 the new-game save block (1 KB)
TT_BANK = 75                            # per map: treasures + triggers (32 bytes), a bank a group
JOB_BANK = 79                           # FF3 bank $39 at $4000 (job stats, level tables, MP growth),
                                        #   $6000 the level-table pointers (3D/AD59) as GB addresses
MENU_BANK = 78                          # field menus (menu.py)
TXT_BANK = 68                           # dialogue (text.py): index + strings, banks 68-
WMAP_BANK0 = 48                         # world tilemaps (256 x 256): 4 banks each, 64 rows a bank
WMAPS = (0, 0, 1, 2, 3)                 # world -> tilemap (worlds 0 and 1 share one)


def group_world(g):
    return (0, 1, 2)[g]


# the damage numerals (owner, 2026-11-28: outlined, readable over any monster): FF1's bold 6 x 6
# glyphs (tools/gbn/battle.py, our own drawing, no game data) with a 1-pixel ring, as 8 x 8 sprite
# tiles: ink colour 3 (white), ring colour 1 (black in OBJ palette 3, btlgfx.s pal_init)
DN_GLYPHS = [
    ['.####.', '##..##', '##..##', '##..##', '##..##', '.####.'],    # 0
    ['..##..', '.###..', '..##..', '..##..', '..##..', '.####.'],    # 1
    ['.####.', '##..##', '...##.', '..##..', '.##...', '######'],    # 2
    ['#####.', '....##', '..###.', '....##', '....##', '#####.'],    # 3
    ['..###.', '.####.', '##.##.', '######', '...##.', '...##.'],    # 4
    ['######', '##....', '#####.', '....##', '##..##', '.####.'],    # 5
    ['.####.', '##....', '#####.', '##..##', '##..##', '.####.'],    # 6
    ['######', '....##', '...##.', '..##..', '..##..', '..##..'],    # 7
    ['.####.', '##..##', '.####.', '##..##', '##..##', '.####.'],    # 8
    ['.####.', '##..##', '##..##', '.#####', '....##', '.####.'],    # 9
    ['#....#', '##..##', '######', '##..##', '##..##', '##..##'],    # M
    ['.####.', '..##..', '..##..', '..##..', '..##..', '.####.'],    # I
    ['.#####', '##....', '.####.', '....##', '....##', '#####.'],    # S
]


def dn_tiles():
    out = bytearray()
    for g in DN_GLYPHS:
        ink = [[0] * 8 for _ in range(8)]
        for y, row in enumerate(g):
            for x, c in enumerate(row):
                if c == '#': ink[y + 1][x + 1] = 1
        for y in range(8):
            lo = hi = 0
            for x in range(8):
                o = not ink[y][x] and any(0 <= y + dy < 8 and 0 <= x + dx < 8 and ink[y + dy][x + dx]
                                          for dy in (-1, 0, 1) for dx in (-1, 0, 1))
                lo = lo << 1 | (1 if ink[y][x] or o else 0)          # ink 3, ring 1
                hi = hi << 1 | (1 if ink[y][x] else 0)
            out += bytes([lo, hi])
    return bytes(out)


def bd_col0(e):
    """colour 0 of every BG palette is the backdrop ($3F00) on the NES: the PPU never shows the
    bytes at $3F04 / $3F08 / $3F0C. A CGB palette has its own colour 0, so those slots get the
    backdrop (else see-through pixels of palettes 1-3 showed the stray byte: green blocks on maps,
    a green band around the dialogue box)"""
    for k in (4, 8, 12):
        e[16 + k] = e[16]


def pack(rom):
    """all maps: {bank: bytes}"""
    banks = {}
    ts = bytearray(b'\xFF' * 0x4000)
    for t in range(8):
        d = rom.tileset(t)
        for k, key in enumerate(('tl', 'tr', 'bl', 'br', 'attr', 'p1', 'p2')):
            ts[0x700 * t + 0x100 * k:0x700 * t + 0x100 * k + 0x100] = d[key]
    banks[TS_BANK] = ts
    lay_ix, chr_ix = {}, {}
    ent = {g: bytearray(b'\x00' * 0x4000) for g in range(3)}
    for g in range(3):
        w = group_world(g)
        for mid in range(256):
            tid = rom.u8(0, (0x8B00 if w >= 2 else 0x8A00) + mid)
            sid = rom.u8(0, (0x8D00 if w >= 2 else 0x8C00) + mid)
            lk, ck = (w >= 2, tid), (w >= 2, sid)
            if lk not in lay_ix:
                n = len(lay_ix); lay_ix[lk] = n
                b = LAY_BANK0 + n // 16
                banks.setdefault(b, bytearray(b'\xFF' * 0x4000))
                banks[b][0x400 * (n % 16):0x400 * (n % 16) + 0x400] = rom.layout(mid, w)
            if ck not in chr_ix:
                n = len(chr_ix); chr_ix[ck] = n
                b = CHR_BANK0 + n // 4
                banks.setdefault(b, bytearray(b'\xFF' * 0x4000))
                c, _ = rom.bg_chr(mid, w)
                banks[b][0x1000 * (n % 4):0x1000 * (n % 4) + 0x1000] = shadow_font(shadow_font(b''.join(
                    nes2gb(c[16 * k:16 * k + 16]) for k in range(256))), 0x76, 0x7A)    # (the box's letter
                                                    #   shadow; FF3's E H M P X tiles too: "HP", "MP", "EXP")
            mp = rom.map_props(mid, w)
            li, ci = lay_ix[lk], chr_ix[ck]
            e = bytearray(64)
            e[0], e[1] = LAY_BANK0 + li // 16, 0x40 + 4 * (li % 16)     # layout: bank, page
            e[2], e[3] = CHR_BANK0 + ci // 4, 0x40 + 0x10 * (ci % 4)    # tiles: bank, page
            e[4] = mp[0] >> 5                                          # tileset
            e[5], e[6], e[7] = mp[0] & 0x1F, mp[1] & 0x1F, mp[3]       # start x, y, fill
            e[8], e[9] = mp[2], mp[10]                                 # title, song
            e[10] = mp[1]                                              # flags (gil, water)
            e[11] = mp[11]                                             # exit
            e[12] = TS_BANK                                            # tileset bank
            e[13] = mp[4]                                              # npc list
            e[48:64] = rom.b(0x10, ((mp[13] | 0x20) << 8) | mp[12], 16)  # entrances (dest maps)
            e[16:48] = rom.map_palettes(mid, w)                        # NES colours
            bd_col0(e)
            ent[g][64 * mid:64 * mid + 64] = e
    import twater                                                      # the towns' moving water:
    tw_b, tw_e, tw_info = twater.build(rom, nes2gb, group_world, TWAT_BANK0)   #   entry bytes 14 / 15
    for (g, mid), (b, page) in tw_e.items():
        ent[g][64 * mid + 14], ent[g][64 * mid + 15] = b, page
    assert not set(tw_b) & set(banks)
    banks.update(tw_b)
    print('town water:', tw_info)
    for g in range(3): banks[MT_BANK + g] = ent[g]
    sp = bytearray(b'\xFF' * 0x4000)
    for job in range(0x20):
        c = rom.char_chr(job)
        sp[0x100 * job:0x100 * job + 0x100] = b''.join(nes2gb(c[16 * k:16 * k + 16]) for k in range(16))
    sp[0x3F00:0x3F10] = rom.b(0x7E, 0xDC1A, 16)
    fr = rom.b(0x7E, 0xDC2A, 0x40)
    cv = lambda a: (a & 3) | 8 | ((a & 0x40) >> 1) | ((a & 0x80) >> 1) | ((a & 0x20) << 2)
    sp[0x3F10:0x3F50] = bytes(v if k % 2 == 0 else cv(v) for k, v in enumerate(fr))
    vt = rom.prg[0x0B * 0x2000 + 0x0800:0x0B * 0x2000 + 0x0E00]   # $6000: 0B/8800 vehicles (96 tiles)
    sp[0x2000:0x2600] = b''.join(nes2gb(vt[16 * k:16 * k + 16]) for k in range(96))
    vf = rom.b(0x7E, 0xDCAA, 0x40)                             # $7F50: 3E/DCAA vehicle frames
    sp[0x3F50:0x3F90] = bytes(v if k % 2 == 0 else cv(v) for k, v in enumerate(vf))
    sh = rom.b(0x7E, 0xDCEA, 8)                                # $7F90: 3E/DCEA the airship's shadow
    sp[0x3F90:0x3F98] = bytes(v if k % 2 == 0 else cv(v) for k, v in enumerate(sh))
    tf = rom.prg[0x0B * 0x2000 + 0x1100:0x0B * 0x2000 + 0x1500]   # $7300: 0B/B100 the Enterprise turning
    sp[0x3300:0x3700] = b''.join(nes2gb(tf[16 * k:16 * k + 16]) for k in range(64))   #   (16 x 4 tiles)
    ts = rom.prg[0x0B * 0x2000 + 0x0C00:0x0B * 0x2000 + 0x0C40]   # $7700: 0B/AC00 the ship's 4 tiles
    sp[0x3700:0x3740] = b''.join(nes2gb(ts[16 * k:16 * k + 16]) for k in range(4))
    sl = rom.b(0x3D, 0xBEE9, 32)                               # $7740: 3D/BEE9 the splash (y, tile,
    sp[0x3740:0x3760] = bytes(cv(v) if k % 4 == 2 else v for k, v in enumerate(sl))   #   attr, x)
    sp[0x3FA0:0x3FA8] = rom.b(0x7E, 0xD8CA, 8)                 # $7FA0: y by vehicle
    sp[0x3FA8:0x3FB0] = rom.b(0x7E, 0xC6CD, 8)                 # $7FA8: passability masks
    sp[0x3FB0:0x3FB8] = rom.b(0x7E, 0xC851, 8)                 # $7FB0: landing masks
    sp[0x3FB8:0x3FC0] = rom.b(0x7E, 0xCD76, 8)                 # $7FB8: speeds
    it = rom.prg[0x0B * 0x2000 + 0x1A80:0x0B * 0x2000 + 0x1E80]   # $6600: 0B/9A80 the Invincible (64 tiles)
    sp[0x2600:0x2A00] = b''.join(nes2gb(it[16 * k:16 * k + 16]) for k in range(64))
    gz = rom.prg[0x0D * 0x2000:0x0D * 0x2000 + 0x100]           # $6A00: 0D/8000 Guzco (16 tiles)
    sp[0x2A00:0x2B00] = b''.join(nes2gb(gz[16 * k:16 * k + 16]) for k in range(16))
    sp[0x2B00:0x2B20] = rom.b(0, 0x96F8, 32)                   # $6B00: 00/96F8 guest colours
    il = rom.b(0x3C, 0x83E0, 0x260)                            # $7000: 3C/83E0 its sprite lists
    sp[0x3000:0x3260] = bytes(il)
    banks[SPR_BANK] = sp
    wb, wc = bytearray(b'\xFF' * 0x4000), bytearray(b'\xFF' * 0x4000)
    for k in range(3):
        d = rom.world_tileset(2 * k)
        for i, key in enumerate(('tl', 'tr', 'bl', 'br', 'attr', 'p1', 'p2')):
            wb[0x700 * k + 0x100 * i:0x700 * k + 0x100 * i + 0x100] = d[key]
        c = rom.world_chr(2 * k)
        wc[0x1000 * k:0x1000 * k + 0x1000] = b''.join(nes2gb(c[16 * i:16 * i + 16]) for i in range(256))
    for w in range(5):
        e = bytearray(64)
        e[0], e[2], e[3], e[4] = WMAP_BANK0 + 4 * WMAPS[w], WCHR_BANK, 0x40 + 0x10 * (w >> 1), w >> 1
        e[12] = WLD_BANK
        e[16:48] = rom.world_palettes(w)
        bd_col0(e)
        wb[0x3000 + 64 * w:0x3040 + 64 * w] = e
        wb[0x3400 + 64 * w:0x3440 + 64 * w] = rom.world_entrances(w)
    wb[0x3800:0x3840] = rom.b(0, 0x8880, 64)                   # $7800: 00/8880 / 88C0 the map exits'
    wb[0x3840:0x3880] = rom.b(0, 0x88C0, 64)                   #   world positions (fix:E2DF)
    banks[WLD_BANK], banks[WCHR_BANK] = wb, wc
    import water
    wbk, winfo = water.banks(rom, nes2gb, WATER_BANK)
    print('water: ' + winfo)
    for k, v in wbk.items(): banks[k] = bytearray(v)
    t = rom.npc_tables()
    nt = bytearray(b'\xFF' * 0x4000)
    cv = lambda a: (a & 3) | 8 | ((a & 0x40) >> 1) | ((a & 0x80) >> 1) | ((a & 0x20) << 2)
    nt[0x0000:0x0100], nt[0x0100:0x0200] = t['g0'], t['g2']
    nt[0x0200:0x0300], nt[0x0300:0x0400] = t['s0'], t['s1']
    nt[0x0400:0x0500] = bytes(v if k % 2 == 0 else cv(v) for k, v in enumerate(t['anim']))
    nt[0x0500:0x0600], nt[0x0600:0x0640] = t['rng'], t['sw']
    banks[NPCT_BANK] = nt
    nl = bytearray(0x4000)
    for i in range(256):
        for k, r in enumerate(rom.npc_list(i)): nl[64 * i + 4 * k:64 * i + 4 * k + 4] = r
    banks[NPCL_BANK] = nl
    for b in range(2):
        banks[NPCG_BANK0 + b] = bytearray(b''.join(
            b''.join(nes2gb(c[16 * k:16 * k + 16]) for k in range(16))
            for c in (rom.npc_chr(64 * b + g) for g in range(64))))
    for k, w in enumerate((0, 2, 3, 4)):
        t = rom.world_tilemap(w)
        for i in range(4): banks[WMAP_BANK0 + 4 * k + i] = bytearray(t[0x4000 * i:0x4000 * i + 0x4000])
    return banks, len(lay_ix), len(chr_ix)


def trig_src(rom):
    """trigger tiles $60-$7F (3A L3A_91C8): type (3A/921F) and the metatile base (3A/923F)"""
    tt, to = rom.b(0x3A, 0x921F, 32), rom.b(0x3A, 0x923F, 32)
    return 'section bank 0, $3E80\nTRIG_T:\n    db %s\nTRIG_O:\n    db %s\n' % (
        ', '.join(str(v) for v in tt), ', '.join(str(v) for v in to))


def item_names(rom):
    """NAME_BANK: every item / spell name in full ($4000 + 32 id: icon, letters, 0; ui.s u_iname) and the
    dialogue's copy ($6000 + 32 id: tname.s, from column 1 before "!": GB_W letters less one; a longer one
    breaks ($01) at its last blank that leaves the first line short enough, and byte 31 = 1: on a page's
    last line it starts the next page)"""
    import text
    b = bytearray(0x4000)
    for i in range(256):
        nm = text.item_name(rom, i)
        assert len(nm) <= 22, (hex(i), nm)                     # (u_iname copies 23 bytes: the 0 within)
        b[32 * i:32 * i + len(nm)] = nm
        d = bytearray(nm)
        ls = [k for k, c in enumerate(d) if c >= 0x80 and not (k == 0 and c == 0xFF)]
        if len(ls) > text.GB_W - 1:                           # (letters past the line, its "!" too)
            lead = ls[0]
            cut = max(k for k, c in enumerate(d) if c == 0xFF and k > lead and k - lead <= text.GB_W)
            d[cut] = 0x01
            assert len(d) - cut - 1 <= text.GB_W - 1
            b[0x2000 + 32 * i + 31] = 1                       # (two lines: tname.s)
        b[0x2000 + 32 * i:0x2000 + 32 * i + len(d)] = d
    import chestgr                                            # (byte 30: the chest messages' "was a" /
    for i, c in enumerate(chestgr.classes(rom)):              #   "was an" / "were" / "was", text.s $23)
        b[0x2000 + 32 * i + 30] = c
    return b


def snd_tab():
    """NES pulse / triangle period t -> GB 11-bit frequency (2 bytes, little endian): the same
    pitch (pulse: 1789773 / 16 (t + 1) = 131072 / (2048 - x); triangle: / 32 and 65536: the same x)"""
    out = bytearray()
    for t in range(2048):
        x = round(2048 - 131072 * 16 * (t + 1) / 1789773)
        x = max(0, min(2047, x))
        out += bytes([x & 0xFF, x >> 8])
    return bytes(out)


def snd_noise():
    """NES noise period index (0-15, +16 short mode) -> the GB NR43 nearest in frequency"""
    per = [4, 8, 16, 32, 64, 96, 128, 160, 202, 254, 380, 508, 762, 1016, 2034, 4068]
    import math
    cands = []
    for sft in range(14):
        for r in range(8):
            f = 524288 / (0.5 if r == 0 else r) / (2 ** (sft + 1))
            cands.append((f, (sft << 4) | r))
    out = bytearray(32)
    for k, p in enumerate(per):
        f = 1789773 / p
        best = min(cands, key=lambda c: abs(math.log(c[0] / f)))[1]
        out[k] = best; out[16 + k] = best | 8
    return bytes(out)


def nes_rgb_src():
    """NES colour -> RGB555 (bank 0)"""
    v = [rgb555(c) for c in range(64)]
    return 'section bank 0, $3F00\nNES_RGB:\n' + ''.join(
        '    dw %s\n' % ', '.join(str(x) for x in v[k:k + 8]) for k in range(0, 64, 8))


RELEASE = False
MODULES = ('npc', 'text', 'event', 'menucore', 'select', 'snd', 'enc', 'btlbase', 'veh', 'guest')   # bank 0
SND_BANK0 = 81                          # sound: FF3 bank $36 at $4000 + a song bank ($37, $38, $39,
                                        #   $09) at $6000: banks 81-84
CODE1_MODULES = ('menu', 'selmenu', 'item', 'magic', 'equip', 'job', 'save', 'title', 'shop', 'tname')  # bank CODE1
ITEMN_BANK0 = 85                        # condensed item names (shop.py): banks 85-87
BDATA_BANK = 88                         # battle data (encounter tables, formations, monsters)
CODE2 = 89                              # battle code: the game logic
CODE2_MODULES = ('btl', 'btlcore', 'btleq', 'btlai', 'btlmain', 'btlact', 'btlfight')
CODE3 = 110                             # battle code: the presentation (graphics, windows, input)
CODE3_MODULES = ('btlgfx', 'btlui', 'btlmsg', 'btlloop', 'btlitem', 'btlmagm', 'btlvwf')
CODE4 = 111                             # battle code: magic, victory, the other actions
BDATA3_BANK = 112                       # 2A/8000 boss tilemaps, 2F/9068 boss graphics pointers
CODE4_MODULES = ('btlmagic', 'btlwin', 'btlact2', 'btlwipe')
CODE5 = 113                             # the cutscenes (cut.s at $4000, NES bank 1F at $6000)
CUTD = 114                              # their graphics and text pages (cut.py)
CUTD2 = 115                             # the end credits' strings, weapon tiles (cut.py)
CODE6 = 116                             # the special animations (anim.s), 3A/9800 at $5800, 3B at $6000
CODE7 = 118                             # battle animations (btlanim.s), 32/9400 at $5400, 33 at $6000
CODE8 = 119                             # magic animations (btlfx.s), 33 at $6000, bit-reversed bytes $5F00
MAGG = 120                              # NES banks $2A-$2B (FF3's magic graphics) as GB tiles
FXD = 121                               # magic animation data (btlfx.s, btlsum.s)
CODE9 = 122                             # the summons (btlsum.s), 32 at $6000
TRANS_BANK = 123                        # the encounter transition's tables (trans.py, FF1's)
CODE10 = 124                            # Extras: the Sound Test, the Bestiary (extras.s)
CODE11 = 125                            # the menus' UI library and the rebuilt menus (ui.s, mm.s)
CODE12 = 126                            # the menus' long strings (place names, FF3's messages: ui.py)
CODE13 = 127                            # more rebuilt screens on a copy of the UI (build.py ui13)
PRX_BANK = 103                          # the pre-drawn menu lines' index (prerender.py); data 104-109, 1-7
PR_BANKS = (104, 105, 106, 107, 108, 109, 1, 2, 3, 4, 5, 6, 7)
CODE14 = 102                            # the menus' picture outlines (ul.s)
CODE13_MODULES = ('shp', 'nme', 'bst', 'wsel')
CODE11_MODULES = ('ui', 'mm', 'eqm', 'itm', 'mgm', 'sight', 'sts', 'jbm', 'svm')
CODE15 = 128                            # Config and the newer screens / MP helpers on a third copy of the UI
CODE15_MODULES = ('cfg', 'mpx', 'gst', 'kn', 'ttl', 'idsc', 'arena')
MPD_BANK = 129                          # the MP modes' data: Modern costs / weights, Adjusted's DS tables
STR_BANK0 = 130                         # the Bestiary's Strategy pages (strategy.py): banks 130-
ITD_BANK0 = 150                         # the item descriptions (itemdesc.py, src/idsc.s): banks 150-
NAME_BANK = 159                         # the item / spell names in full (the GAME_BANK table stops at 15
                                        #   letters): $4000 + 32 id the menus', $6000 + 32 id the dialogue's
                                        #   (a name too long for a line after its first word(s): $01 there)
TWAT_BANK0 = 161                        # the towns' moving water (twater.py, src/water.s): 161-
TTL_BANK = 160                          # the title screen (title.py title_bank, src/ttl.s; tools/gbtitle's art)
WATER_BANK = 99                         # the world maps' moving water (water.py, src/water.s): 99-101
W0B_BANK = 117                          # NES bank 0B (world map sprites) as 512 GB tiles
MGFX_BANK0 = 90                         # monster graphics (NES banks $20-$27, $0C-$0D) as GB tiles: 90-94
CHGFX_BANK = 95                         # battle characters (NES banks $28 / $29) as GB tiles
BDATA2_BANK = 96                        # FF3 bank $30 (monsters, stat sets, scripts, items) at $4000
BTXT_BANK = 97                          # battle strings ($0400-$07FF): index + strings, banks 97-
CODE1 = 80


def blue_noise8(seed):
    """an 8 x 8 order (ranks 0-63) with no two near ranks close: each next pixel the one farthest
    (wrapping) from those taken, ties by a fixed pseudo-random order"""
    import random
    rnd = random.Random(seed)
    tie = list(range(64)); rnd.shuffle(tie)
    taken, rank = [], [0] * 64
    for r in range(64):
        best, bd = None, -1
        for p in tie:
            if p in taken: continue
            x, y = p % 8, p // 8
            d = min((min(abs(x - q % 8), 8 - abs(x - q % 8)) ** 2 + min(abs(y - q // 8), 8 - abs(y - q // 8)) ** 2
                     for q in taken), default=99)
            if d > bd: best, bd = p, d
        taken.append(best); rank[best] = r
    return rank


def wipe_tables():
    """btlwipe.s: for W = 32 / 16 / 8, from the left / right: masks [D - 1][p][row] (D = 1 to 13 + W,
    p = 4 orders): pixel i of row j kept while g + j + n >= D (g = i from the left, 7 - i from the
    right; n = rank * W / 64 of order p)"""
    orders = [blue_noise8(s) for s in (3, 11, 29, 47)]
    out = []
    for w in (32, 16, 8):
        for side, lab in ((0, 'L'), (1, 'R')):
            b = bytearray()
            for d in range(1, 14 + w):
                for o in orders:
                    for j in range(8):
                        m = 0
                        for i in range(8):
                            g = 7 - i if side else i
                            if g + j + o[8 * j + i] * w // 64 >= d:
                                m |= 0x80 >> i
                        b.append(m)
            out.append('MW_T%d%s:' % (w, lab))
            out += [' db ' + ', '.join('$%02X' % v for v in b[k:k + 16]) for k in range(0, len(b), 16)]
    return '\n'.join(out) + '\n'


def arena_table(rom):
    """arena.s AR_TAB (BDATA_BANK $7A00): per monster $00-$E6 the battle the Arena fights it in - FF3's
    own battles only (2E/8000: set, count byte; 2E/8400 + 6 set: monsters in bytes 2-5): a boss battle
    (count bit 6) with the monster alone, else a battle with it alone, else the first that has it; the
    battle id's low byte, then its high bit (the boss half, btl.s btl_init: $7CEE). Battle $179 (the
    Cloud's scripted first fight: no defeat, 2F/B261) left out - $190 holds the same set. $FF $FF: in
    no battle"""
    bt, ms = rom.b(0x2E, 0x8000, 0x400), rom.b(0x2E, 0x8400, 0x600)
    best = {}
    for i in range(512):
        if i == 0x179:
            continue
        s, c = bt[2 * i], bt[2 * i + 1]
        mons = [m for m in ms[6 * s + 2:6 * s + 6] if m != 0xFF]
        for m in set(mons):
            alone = all(x == m for x in mons)
            key = (0 if (c & 0x40 and alone) else 1 if alone else 2, i)
            if m not in best or key < best[m]:
                best[m] = key
    out = bytearray()
    for m in range(0xE7):
        out += bytes((best[m][1] & 0xFF, best[m][1] >> 8)) if m in best else b'\xFF\xFF'
    return bytes(out)


def arena_strings(full):
    """the Extras' Arena / Boss Rush words (FF1's, tools/gbn/src/extras.s): the two labels for bst.s's
    list (CODE13: XM_*), all of them for arena.s (CODE15: U_*)"""
    import text
    words = [('XM_ARN', 'Arena'), ('XM_BRS', 'Boss Rush')] if not full else [('U_ARN', 'Arena'), ('U_BRS', 'Boss Rush')]
    if full:
        words += [('U_ARWON', 'Victory!'), ('U_ARLOST', 'The party fell.'), ('U_ARRAN', 'Escaped.'),
                  ('U_BRDONE', 'Boss Rush cleared!'), ('U_BRTM', 'Time'), ('U_BRBT', 'Best'),
                  ('U_BRNEW', 'A new record!')]
    return '\n'.join('%s: db %s' % (k, ', '.join('$%02X' % v for v in text.encode(w) + b'\0')) for k, w in words)


def ui13(rom, rd, split, rams, bank=None, mods=None, suf='__13'):
    """bank CODE13: the screens of CODE13_MODULES on their own copy of the menus' UI library (ui.s's
    code and its data, every ROM label renamed with __13; its RAM, equates and CODE12's strings
    shared), so they call it within their bank"""
    import ui
    full = ui.code_data(rom, rgb555, group_world, CODE11, CODE12)
    head, _, rest = full.partition('section bank %d, $7FB0' % CODE11)
    aligned = rest.split('section bank')[0]
    code, _ = split(rd('ui'))
    code = '\n'.join(l for l in code.split('\n') if not re.match(r'^\s*[A-Za-z_]\w*\s*=', l))
    names = set(re.findall(r'^([A-Za-z_]\w*):', code + '\n' + head + '\n' + aligned, re.M))
    pat = re.compile(r'(?<![\w.])([A-Za-z_]\w*)\b')
    ren = lambda t: pat.sub(lambda m: m.group(1) + suf if m.group(1) in names else m.group(1), t)
    bank = CODE13 if bank is None else bank
    mods = CODE13_MODULES if mods is None else mods
    out = ['section bank %d, $4000' % bank, ren(code).replace('CODE11', 'CODE%d' % (13 if bank == CODE13 else 15)), ren(head)]
    for m in mods:
        c, r = split(rd(m))
        out.append(ren(c))
        rams.append(r)
    if bank == CODE13:
        import shop, title
        out.append(shop.ui_data(rom))
        out.append(title.ne_data(rom))
    out.append(arena_strings(bank == CODE15))
    out.append('section bank %d, $7FB0' % bank)
    out.append(ren(aligned))
    return '\n'.join(out)


def ul_masks(rom):
    """ul.s: each job picture's outline rows, made here from its tiles (as ul.s made them per send:
    the 2 x 3 tiles' opaque pixels S, rows -1 .. 24 in 24 bits from x -1; the outline =
    (S[r-1] | S[r+1] | S << 1 | S >> 1) & ~S): UL_MSK + 78 job, 26 rows x 3 bytes"""
    src = rom.prg[0x14 * 0x4000:0x15 * 0x4000]
    gfx = b''.join(nes2gb(src[16 * t:16 * t + 16]) for t in range(1024))
    out = bytearray()
    for job in range(1024 // 42 + 8):                   # (24 + i: the guests' pictures, FF3 3F/E034:
        til = gfx[job * 0x2A0:job * 0x2A0 + 96] if job < 24 else gfx[0x3C00 + 0x60 * (job - 24):][:96]
                                                        #   $3C00 + $60 i; ui.s u_gst, ul.s)
        S = [0] * 26
        for c in range(24):
            o = (c // 8) * 32 + (c & 7) * 2
            L = til[o] | til[o + 1]
            R = til[o + 16] | til[o + 17]
            S[c + 1] = ((L << 8) | R) << 7               # (bits 22 .. 7 of 24: x 0 .. 15 after x -1)
        for r in range(26):
            m = (S[r] >> 1) | ((S[r] << 1) & 0xFFFFFF)
            if r > 0:
                m |= S[r - 1]
            if r < 25:
                m |= S[r + 1]
            m &= ~S[r] & 0xFFFFFF
            out += bytes([(m >> 16) & 0xFF, (m >> 8) & 0xFF, m & 0xFF])
    return 'UL_MSK:\n' + ''.join('    db %s\n' % ', '.join(str(v) for v in out[i:i + 26])
                                for i in range(0, len(out), 26))


def engine_src(rom=None):
    """main.s's code, then each module's code (its `section bank 0` lines dropped: the code
    continues in bank 0), then all RAM sections"""
    def rd(n):                          # (--release: the test hooks' blocks left out)
        t = open(os.path.join(HERE, 'src', n + '.s')).read()
        if RELEASE:
            t = re.sub(r'; \[TEST\].*?; \[/TEST\]\n', '', t, flags=re.S)
        return t
    def split(t):
        i = t.find('\nsection wram')
        return (t, '') if i < 0 else (t[:i], t[i:])
    main_code, main_ram = split(rd('main'))
    codes, rams = [], []
    for m in MODULES:
        c, r = split(rd(m))
        codes.append('\n'.join(l for l in c.split('\n') if not l.startswith('section bank 0,')))
        rams.append(r)
    codes.append('section bank %d, $4000' % CODE1)
    for m in CODE1_MODULES:
        c, r = split(rd(m))
        codes.append('\n'.join(l for l in c.split('\n') if not l.startswith('section bank 0,')))
        rams.append(r)
    if rom is not None:
        import menu, title, shop
        codes.append(menu.code_data(rom, rgb555))
        codes.append(title.code_data(rom))
        codes.append(shop.code_data(rom))
    # the battle banks: calls between them go through bank-0 stubs (A passed and returned)
    lab = lambda t: set(re.findall(r'^([A-Za-z_]\w*):', t, re.M))
    bb = [(CODE2, CODE2_MODULES), (CODE3, CODE3_MODULES), (CODE4, CODE4_MODULES), (CODE7, ('btlanim',)), (CODE8, ('btlfx',)), (CODE9, ('btlsum', 'refl', 'vanim'))]
    srcs = [[split(rd(m)) for m in mods] for _, mods in bb]
    labs = [set().union(*(lab(c) for c, _ in ss)) for ss in srcs]
    owner = {}
    for (bank, _), ls in zip(bb, labs):
        for n in ls: owner[n] = bank
    used = {}
    def xcalls(t, bank):
        def f(mo):
            o = owner.get(mo.group(3))
            if o is not None and o != bank:
                used[mo.group(3)] = o
                return mo.group(1) + (mo.group(2) or '') + ' ' + mo.group(3) + '__f'
            return mo.group(0)
        t = re.sub(r'\b(call|jp)(\s+(?:nz|z|nc|c)\s*,)?\s+([A-Za-z_]\w*)\b', f, t)
        def g(mo):                      # (jump tables: the routines' stubs)
            names = [n.strip() for n in mo.group(1).split(',')]
            out = []
            for n in names:
                o = owner.get(n)
                if o is not None and o != bank:
                    used[n] = o; n = n + '__f'
                out.append(n)
            return 'dw ' + ', '.join(out)
        t = re.sub(r'\bdw\s+([A-Za-z_][\w, ]*)', g, t)
        for mo in re.finditer(r'\bld\s+hl,\s+([A-Za-z_]\w*)\b', t):
            o = owner.get(mo.group(1))
            if o is not None and o != bank: raise SystemExit('cross-bank reference to %s' % mo.group(1))
        return t
    cs = [[xcalls(c, bank) for c, _ in ss] for (bank, _), ss in zip(bb, srcs)]
    codes.insert(len(MODULES), ''.join(
        '%s__f: rst $30\n db %d\n dw %s\n' % (n, b, n) for n, b in sorted(used.items())) +   # (main.s rst_far)
        'bank0_end:\n')                 # (bank 0's code ends here: free up to $3E40, water.s; the assembler refuses overlaps)
    for (bank, _), c1, ss in zip(bb, cs, srcs):
        codes.append('section bank %d, $4000' % bank)
        for c, (_, r) in zip(c1, ss):
            codes.append('\n'.join(l for l in c.split('\n') if not l.startswith('section bank 0,')))
            rams.append(r)
        if bank == CODE4:                          # (btlwipe.s: the crumbling masks)
            codes.append(wipe_tables())
        if bank == CODE3 and rom is not None:      # (btlvwf.s: the small font's glyphs, the inks)
            import ui
            codes.append(ui.bv_data(rgb555))
    codes.append('section bank %d, $4000' % CODE5)
    for m in ('cut', 'fx'):
        c, r = split(rd(m))
        codes.append(c)
        rams.append(r)
    codes.append('section bank %d, $4000' % CODE6)
    for m in ('anim', 'wipe'):
        c, r = split(rd(m))
        codes.append(c)
        rams.append(r)
    codes.append('section bank %d, $4000' % CODE11)
    for m in CODE11_MODULES:
        c, r = split(rd(m))
        codes.append(c)
        rams.append(r)
    if rom is not None:
        import ui
        codes.append(ui.code_data(rom, rgb555, group_world, CODE11, CODE12))
    if rom is not None and CODE13_MODULES:            # CODE13: more screens on a renamed copy of the UI
        codes.append(ui13(rom, rd, split, rams))
    if rom is not None and CODE15_MODULES:            # CODE15: Config and the newer screens, a third copy
        codes.append(ui13(rom, rd, split, rams, CODE15, CODE15_MODULES, '__15'))
    codes.append('section bank %d, $4000' % CODE14)
    for m in ('ul', 'uts'):                       # (uts.s: the menus' text lines, glyphs pre-shifted)
        c, r = split(rd(m))
        codes.append(c)
        rams.append(r)
    if rom is not None:
        import ui
        codes.append(ul_masks(rom))
        codes.append(ui.ps_data(CODE14))
    codes.append('section bank %d, $4000' % CODE10)
    c, r = split(rd('extras'))
    codes.append(c)
    rams.append(r)
    c, r = split(rd('uflush'))                    # (the menus' one-step sends: ui.s u_flush)
    codes.append(c)
    rams.append(r)
    if rom is not None:
        import ui
        codes.append(ui.guest_cols(rom))
    c, r = split(rd('cfgs'))                      # (Config's settings in cart RAM)
    codes.append(c)
    rams.append(r)
    c, r = split(rd('vehx'))                      # (the vehicles' A button: veh.s)
    codes.append(c)
    rams.append(r)
    c, r = split(rd('reflv'))                     # (the reflection's V-Blank part: refl.s)
    codes.append(c)
    rams.append(r)
    if rom is not None:
        import soundtest
        codes.append(soundtest.code_data(rom))
        codes.append(title.presets())
        codes.append(title.pro_data(rom))
        codes.append(ui.cfg_help_data())          # (Config's help texts: cfg.s cf_help)
    codes.append('section bank %d, $5180\nwp_attr:\n    ds 576, $07' % CODE6)  # (wipe.s: the window's
                                        # attributes, palette 7; DMA source: 16-aligned, ends $53C0)
    zp = ''.join('Z_%02X = $%04X\n' % (n, 0xFFB0 + n - 0x18) for n in range(0x18, 0x60))
    shadow = lambda t: t.replace('ld [MBC5_BANKL], a', 'ld [rom_bank], a\n            ld [MBC5_BANKL], a')
    return (open(os.path.join(HERE, 'src', 'hw.s')).read() + '\n' + zp + shadow(main_code) + '\n' +
            shadow('\n'.join(codes)) + '\n' + main_ram + '\n' + '\n'.join(rams))


def gb_text_syms(rom):
    import menu
    return {k: v for k, v in menu.status_pack(rom)[1].items() if k.startswith('st_c')}


def main():
    args = sys.argv[1:]
    global RELEASE
    if '--release' in args:
        args.remove('--release'); RELEASE = True
    opt = {'--map': '', '--group': '0', '--x': '255', '--y': '255', '--dlg': '', '--song': '',
           '--out': os.path.join(ROOT, 'build', 'ff3n.gbc')}
    pos = []
    while args:
        a = args.pop(0)
        if a in opt: opt[a] = args.pop(0)
        else: pos.append(a)
    rom = Rom(pos[0] if pos else os.path.join(ROOT, 'build', 'ff3_en.nes'))
    import prerender
    prerender.install()                 # (the UI's strings recorded as they are made: drawn at build time)
    banks, nl, nc = pack(rom)
    import text
    banks.update(text.pack(rom, TXT_BANK))
    banks[EVT_BANK] = bytearray(rom.b(0x2C, 0x8000, 0x4000))
    g = bytearray(0x4000)
    g[0x0000:0x0100], g[0x0100:0x0200] = rom.b(1, 0x9C00, 256), rom.b(1, 0x9D00, 256)
    g[0x0200:0x0400] = rom.b(0x10, 0x9E00, 512)
    for i in range(256):
        nm = text.item_name(rom, i)[:15]
        g[0x0400 + 16 * i:0x0400 + 16 * i + len(nm)] = nm
    banks[NAME_BANK] = item_names(rom)
    g[0x1400:0x1800] = rom.new_game_state()                    # $5400: the new-game save block
    g[0x1800:0x1880] = rom.b(0, 0x9690, 128)                   # $5800: walking character colours
    g[0x2000:0x2800] = rom.prg[0x30 * 0x2000 + 0x1400:0x30 * 0x2000 + 0x1C00]   # $6000: 30/9400
    g[0x2800:0x3800] = snd_tab()                               # $6800: NES period -> GB frequency
    g[0x3800:0x3820] = snd_noise()                             # $7800: NES noise -> NR43
    g[0x3840:0x3860] = rom.b(0x3B, 0xA027, 32)                 # $7840: world map songs (3B/A006)
    g[0x3880:0x38A0] = rom.b(0x3B, 0xA047, 32)                 # $7880: and their sound effects
    bd = bytearray(0x4000)                                     # BDATA_BANK: encounter tables
    bd[0x0000:0x0010] = rom.b(0x2E, 0x9D40, 16)
    bd[0x0010:0x0020] = rom.b(0x2E, 0x9CF0, 16)
    bd[0x0020:0x0060] = rom.b(0x2E, 0x9D00, 64)
    bd[0x0060:0x00A0] = rom.b(0x3D, 0xBD78, 64)
    bd[0x0100:0x0200] = rom.b(0x2E, 0x92F0, 256)
    bd[0x0200:0x0300] = rom.b(0x2E, 0x93F0, 256)
    bd[0x0300:0x0400] = rom.b(0x39, 0xBE00, 256)
    bd[0x0400:0x0500] = rom.b(0x39, 0xBF00, 256)
    bd[0x0800:0x1000] = rom.b(0x2E, 0x94F0, 0x800)
    bd[0x1000:0x1400] = rom.b(0x2E, 0x8000, 0x400)             # $5000: battles (set, count id)
    bd[0x1400:0x1A00] = rom.b(0x2E, 0x8400, 0x600)             # $5400: monster sets (6 bytes)
    bd[0x1A00:0x1B00] = rom.b(0x2E, 0x8A00, 0x100)             # $5A00: monster counts (4 bytes)
    bd[0x1B00:0x1C00] = rom.b(0x2E, 0x8B00, 0x100)             # $5B00: monster graphics properties
    bd[0x1C00:0x1F00] = rom.b(0x2E, 0x8C00, 0x300)             # $5C00: battle palettes (3 colours)
    bd[0x1F00:0x2000] = rom.b(0x2E, 0x8F00, 0x100)             # $5F00: boss flags, attribute data
    bd[0x2000:0x220C] = rom.b(0x2F, 0xA4A4, 0x20C)             # $6000: 2F/A4A4.. placement tables
    bd[0x220C:0x2210] = rom.b(0x2F, 0xA2D0, 4)                 # $620C: 2F/A2D0 first tiles
    bd[0x2220:0x2234] = rom.b(0x2F, 0xB516, 20)                # $6220: 2F/B516 row x, start x / y
    bd[0x2800:0x2F00] = rom.b(0x32, 0x9100, 0x700)             # $6800: 32/9100- sprite frames
    bd[0x2240:0x2298] = rom.b(0x34, 0x9B21, 88)                # $6240: 34/9B21 commands by job
    bd[0x22A0:0x2336] = rom.b(0x34, 0x950D, 0x96)              # $62A0: 34/950D action scripts, types
    bd[0x2340:0x2360] = rom.b(0x34, 0x8739, 0x20)              # $6340: 34/8739 monster rows by tilemap
    bd[0x2360:0x23B0] = rom.b(0x32, 0x9EAD, 0x50)              # $6360: 32/9EAD target grid by tilemap
    bd[0x23B0:0x23BE] = rom.b(0x31, 0xBB0E, 14)                # $63B0: 31/BB0E spell reflectability
    bd[0x23C0:0x23CC] = rom.b(0x35, 0xA5FD, 12)                # $63C0: 35/A5FD spells with a message
    bd[0x3100:0x3500] = rom.b(0x10, 0x9B80, 0x400)             # $7100: 10/9B80 drops, 9C80 exp ids, 9D80 exp
    bd[0x3500:0x3600] = rom.b(1, 0xA24E, 256)                  # $7500: 01/A24E terrain attacks by map
    bd[0x3600:0x3601] = rom.b(0x35, 0xAB06, 1)                 # $7600: 35/AB06 terrain targeting
    bd[0x3610:0x3632] = rom.b(1, 0xA35E, 34)                   # $7610: 01/A35E item multipliers
    bd[0x3700:0x3908] = rom.b(0x2E, 0x8FC0, 0x208)             # $7700: 2E/8FC0 boss attribute data
    bd[0x23D0:0x2400] = rom.b(0x2E, 0x91A0, 48)                # $63D0: 2E/91A0 item spells
    bd[0x2F00:0x2F20] = rom.b(0x34, 0x83F8, 0x20)              # $6F00: 34/83F8 attack animation ids
    bd[0x3000:0x3000 + 16 * len(DN_GLYPHS)] = dn_tiles()       # $7000: numeral sprites (0-9, M I S)
    bd[0x3A00:0x3A00 + 2 * 0xE7] = arena_table(rom)            # $7A00: the Arena's battle per monster
    for k, a in enumerate((0x9100, 0x9200, 0x9300)):           # $6400: general use palettes
        bd[0x2400 + 0x100 * k:0x2500 + 0x100 * k] = rom.b(0, a, 0x100)
    banks[BDATA_BANK] = bd
    for k, pair in enumerate((0x10, 0x11, 0x12, 0x13, 0x06)):   # monster graphics as GB tiles
        src = rom.prg[pair * 0x4000:pair * 0x4000 + 0x4000]
        banks[MGFX_BANK0 + k] = bytearray(b''.join(nes2gb(src[16 * t:16 * t + 16]) for t in range(1024)))
    banks[BDATA2_BANK] = bytearray(rom.b(0x30, 0x8000, 0x2000) + bytes(0x2000))
    banks[BDATA3_BANK] = bytearray(rom.b(0x2A, 0x8000, 0x2000) + rom.b(0x2E, 0x9068, 64) + bytes(0x2000 - 64))
    bt = text.pack_battle(rom, BTXT_BANK)
    assert max(bt) < 100, max(bt)
    banks.update(bt)
    src = rom.prg[0x14 * 0x4000:0x15 * 0x4000]                 # characters (NES banks $28 / $29)
    banks[CHGFX_BANK] = bytearray(b''.join(nes2gb(src[16 * t:16 * t + 16]) for t in range(1024)))
    import shop
    nb, nflags = shop.name_tiles(rom)
    g[0x3900:0x3A00] = nflags                                  # $7900: condensed item names
    for k, d in nb.items(): banks[ITEMN_BANK0 + k] = d
    banks[GAME_BANK] = g
    import modern_mp3, ds_mp                                  # MPD_BANK: the MP modes' data (mpx.s)
    dec = lambda bs: ''.join(chr(c - 0x8A + 65) if 0x8A <= c < 0xA4 else chr(c - 0xA4 + 97) if 0xA4 <= c < 0xBE
                             else ' ' if c == 0xFF else '' for c in bs).strip()
    modern_mp3.check([dec(g[0x400 + 16 * i:0x410 + 16 * i]) for i in range(0xC8, 0x100)])
    md = bytearray(0x4000)
    mb = modern_mp3.blob()
    md[0:len(mb)] = mb
    di, dt = ds_mp.blob()
    md[0x40:0x60] = di
    md[0x60:0x60 + len(dt)] = dt
    import spelldesc3, ui as ui_                              # (the magic shops' spell descriptions:
    sd = spelldesc3.blob(rom, ui_.width)                      #   shp.s sp_desc; FF1's polish [47])
    assert 0x60 + len(dt) <= spelldesc3.SDESC_OFF - 0x4000
    md[spelldesc3.SDESC_OFF - 0x4000:spelldesc3.SDESC_OFF - 0x4000 + len(sd)] = sd
    banks[MPD_BANK] = md
    import strategy                                           # the Bestiary's Strategy pages (bst.s st_page)
    sb_, _ = strategy.build(rom, ui_.width, STR_BANK0)
    assert max(sb_) < ITD_BANK0, max(sb_)
    banks.update(sb_)
    import itemdesc                                           # the item descriptions (Select: idsc.s id_page)
    ib_, _ = itemdesc.build(rom, ui_.width, ITD_BANK0)
    assert max(ib_) < NAME_BANK, max(ib_)
    assert max(ib_) < 160, max(ib_)
    banks.update(ib_)
    sb_ = {**sb_, **ib_}
    import title as title_                                    # the title screen (ttl.s)
    tb_, tt_syms, _ = title_.title_bank(rgb555)
    assert TTL_BANK not in banks and TTL_BANK not in sb_
    banks[TTL_BANK] = tb_
    for grp in range(3):
        w = group_world(grp)
        tt = bytearray(0x4000)
        for mid in range(256):
            mp = rom.map_props(mid, w)
            tt[32 * mid:32 * mid + 16] = rom.map_treasures(mp[14])
            tt[32 * mid + 16:32 * mid + 32] = rom.map_triggers(mp[15])
        banks[TT_BANK + grp] = tt
    import menu
    banks[MENU_BANK] = menu.pack(rom, rgb555)
    jb = bytearray(0x4000)
    jb[0:0x2000] = rom.prg[0x39 * 0x2000:0x3A * 0x2000]
    lp = rom.b(0x3D, 0xAD59, 44)
    for k in range(22):
        v = (lp[2 * k] | lp[2 * k + 1] << 8) - 0x4000
        jb[0x2000 + 2 * k] = v & 0xFF; jb[0x2001 + 2 * k] = v >> 8
    banks[JOB_BANK] = jb
    for k, sb in enumerate((0x37, 0x38, 0x39, 0x09)):          # sound banks
        banks[SND_BANK0 + k] = bytearray(rom.prg[0x36 * 0x2000:0x37 * 0x2000] + rom.prg[sb * 0x2000:(sb + 1) * 0x2000])
    import cut
    cut_hi, banks[CUTD], cut_syms = cut.pack(rom, CUTD)
    banks[CUTD2] = cut.pack2(rom)
    w0b = rom.prg[0x0B * 0x2000:0x0C * 0x2000]
    import trans
    banks[TRANS_BANK] = bytearray(trans.trans_tables())
    banks[W0B_BANK] = bytearray(b''.join(nes2gb(w0b[16 * t:16 * t + 16]) for t in range(512)) + bytes(0x2000))
    src = (engine_src(rom) + '\n' + nes_rgb_src() + '\n' + trig_src(rom) + '\n' +
           open(os.path.join(HERE, 'src', 'water.s')).read())
    pr_src, pr_patch = prerender.build(PRX_BANK, PR_BANKS)
    src += '\n' + pr_src
    title_on = opt['--map'] == '' and opt['--group'] == '0'
    r = asm(src, syms={'START_MAP': int(opt['--map'] or '0', 0), 'START_GRP': int(opt['--group'], 0),
                       'TITLE': 1 if title_on else 0,
                       'START_X': int(opt['--x'], 0), 'START_Y': int(opt['--y'], 0),
                       'TS_BANK': TS_BANK, 'MT_BANK': MT_BANK, 'SPR_BANK': SPR_BANK,
                       'WLD_BANK': WLD_BANK, 'NPCT_BANK': NPCT_BANK, 'NPCL_BANK': NPCL_BANK,
                       'NPCG_BANK0': NPCG_BANK0, 'TXT_BANK': TXT_BANK, **gb_text_syms(rom), 'EVT_BANK': EVT_BANK,
                       'GAME_BANK': GAME_BANK, 'TT_BANK': TT_BANK, 'MENU_BANK': MENU_BANK,
                       'JOB_BANK': JOB_BANK, 'CODE1': CODE1, 'SND_BANK0': SND_BANK0, 'ITEMN_BANK0': ITEMN_BANK0, 'BDATA_BANK': BDATA_BANK, 'CODE2': CODE2, 'MGFX_BANK0': MGFX_BANK0, 'CHGFX_BANK': CHGFX_BANK, 'BDATA2_BANK': BDATA2_BANK, 'BTXT_BANK': BTXT_BANK, 'CODE3': CODE3, 'CODE4': CODE4, 'BDATA3_BANK': BDATA3_BANK,
                       'CODE5': CODE5, 'CUTD': CUTD, 'CUTD2': CUTD2, 'CODE6': CODE6, 'W0B_BANK': W0B_BANK, 'CODE7': CODE7, 'CODE8': CODE8, 'CODE9': CODE9, 'TRANS_BANK': TRANS_BANK, 'CODE10': CODE10, 'CODE11': CODE11, 'CODE12': CODE12, 'CODE13': CODE13, 'CODE14': CODE14, 'CODE15': CODE15, 'MPD_BANK': MPD_BANK, 'STR_BANK0': STR_BANK0, 'ITD_BANK0': ITD_BANK0, 'NAME_BANK': NAME_BANK, 'TTL_BANK': TTL_BANK, **tt_syms, 'PRX_BANK': PRX_BANK, 'MAGG': MAGG, 'FXD': FXD, 'WATER_BANK': WATER_BANK, **cut_syms,
                       'TEST_SONG': int(opt['--song'], 0) if opt['--song'] else 255,
                       'SND_MASK': int(os.environ.get('GB_SND_MASK', 'FF'), 16),     # (test builds: NR51)
                       'DLG_TEST': int(opt['--dlg'].split(':')[1], 0) if opt['--dlg'] else 0,
                       'DLG_TEST_T': int(opt['--dlg'].split(':')[0], 0) if opt['--dlg'] else 0})
    assert not any(b in r.banks for b in sb_), 'the Strategy pages over code'
    assert TTL_BANK not in r.banks, 'the title bank over code'
    for b, d in banks.items(): r.banks[b] = bytearray(d)
    prerender.splice(r.banks, pr_patch)
    cb = r.banks.setdefault(CODE5, bytearray(0x4000))
    cb.extend(bytes(0x4000 - len(cb)))
    assert not any(cb[0x2000:]), 'cutscene code past $6000'
    cb[0x2000:0x4000] = cut_hi
    ab = r.banks.setdefault(CODE6, bytearray(0x4000))
    ab.extend(bytes(0x4000 - len(ab)))
    assert not any(ab[0x13C0:]), 'animation code past $53C0'
    ab[0x13C0:0x1400] = rom.b(0x7E, 0xDCAA, 0x40)              # $53C0: 3E/DCAA vehicle frames
    ab[0x1400:0x1800] = rom.b(0x3C, 0x8400, 0x400)             # $5400: 3C/8400-87FF sprite lists
    ab[0x1800:0x2000] = rom.b(0x3A, 0x9800, 0x800)             # $5800: 3A/9800-9FFF
    ab[0x2000:0x4000] = rom.b(0x3B, 0xA000, 0x2000)            # $6000: 3B
    c7 = r.banks.setdefault(CODE7, bytearray(0x4000))
    c7.extend(bytes(0x4000 - len(c7)))
    assert not any(c7[0x1400:]), 'battle animation code past $5400'
    c7[0x1400:0x2000] = rom.b(0x32, 0x9400, 0xC00)             # $5400: 32/9400-9FFF
    c7[0x2000:0x4000] = rom.b(0x33, 0xA000, 0x2000)            # $6000: 33
    c8 = r.banks.setdefault(CODE8, bytearray(0x4000))
    c8.extend(bytes(0x4000 - len(c8)))
    assert not any(c8[0x1F00:]), 'magic animation code past $5F00'
    c8[0x1F00:0x2000] = bytes(int('{:08b}'.format(i)[::-1], 2) for i in range(256))
    c8[0x2000:0x4000] = rom.b(0x33, 0xA000, 0x2000)            # $6000: 33
    mg = rom.b(0x2A, 0x8000, 0x2000) + rom.b(0x2B, 0xA000, 0x2000)
    r.banks[MAGG] = bytearray(b''.join(nes2gb(mg[16 * t:16 * t + 16]) for t in range(1024)))
    fx = bytearray(0x4000)
    fx[0x0000:0x0B00] = rom.b(0x00, 0x9700, 0x900) + rom.b(0x01, 0xA000, 0x200)
    fx[0x0B00:0x1100] = rom.b(0x06, 0x8C00, 0x600)
    fx[0x1100:0x1600] = rom.b(0x2E, 0x9100, 0x500)
    fx[0x1600:0x1660] = rom.b(0x34, 0x83A0, 0x60)
    fx[0x1660:0x16C0] = rom.b(0x2E, 0x8040, 0x60)
    fx[0x16C0:0x1710] = rom.b(0x32, 0x91C0, 0x50)
    fx[0x1710:0x1750] = rom.b(0x32, 0x9450, 0x40)
    fx[0x1800:0x19C0] = rom.b(0x2A, 0x9440, 0x1C0)
    fx[0x19C0:0x19D8] = rom.b(0x2F, 0xAFC0, 0x18)
    r.banks[FXD] = fx
    c9 = r.banks.setdefault(CODE9, bytearray(0x4000))
    c9.extend(bytes(0x4000 - len(c9)))
    assert not any(c9[0x2000:]), 'summon code past $6000'
    c9[0x2000:0x4000] = rom.b(0x32, 0x8000, 0x2000)            # $6000: 32
    size = 2
    while size < max(r.banks) + 1: size *= 2
    rom_bytes = make_rom(r.banks, 'FINAL FANTASY 3', cart_type=0x1B, rom_banks=size, ram_size_code=0x02, cgb=0xC0)
    open(opt['--out'], 'wb').write(rom_bytes)
    uni = ''.join('%02x:4000 uniform_data_%d\n' % (b, b) for b in range(len(rom_bytes) // 0x4000)
                  if len(set(rom_bytes[b * 0x4000:(b + 1) * 0x4000])) == 1 and rom_bytes[b * 0x4000] != 0xFF
                  and b in r.banks)                # (data banks of one value, e.g. open sea: lotcheck.py)
    open(os.path.splitext(opt['--out'])[0] + '.sym', 'w').write(r.sym_file() + uni + ''.join('ff:%04x %s\n' % (a, n) for n, a in sorted(r.labels.items()) if n not in r.label_bank and isinstance(a, int)))
    print('wrote %s: %d KB, %d layouts, %d tile sets; start map %s group %s'
          % (opt['--out'], len(rom_bytes) // 1024, nl, nc, opt['--map'], opt['--group']))


if __name__ == '__main__':
    main()
