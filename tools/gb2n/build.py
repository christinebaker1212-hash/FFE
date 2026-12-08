"""Build the native FF2 Game Boy ROM (docs/ff2-native.md) from the English FF2 NES ROM the existing
pipeline makes (tools/gb2/build.py: build/ff2_en.nes). Game data is read from that ROM here, at build
time; nothing of the game is kept in this repository.

usage: python3 tools/gb2n/build.py [--nes build/ff2_en.nes] [--save PAGE.bin] [--out "build/Final Fantasy II.gb"]
  --save: a 768-byte FF2 save page ($6000-$62FF) to start the menus with (test builds)

Bank layout:
  bank 0       core (src/core.s): boot, interrupts, V-Blank, joypad, copies, bank calls
  bank 1       UI (src/ui.s, src/menu.s): screens, windows, text, numbers, cursor, menus
  bank 2       UI graphics: shared tiles (font, frame, hand: tile ids 128-255), digit glyphs,
               the 12 portraits (GB format), palettes
  bank 3       names: FF2's 256 names (items, spells, keywords) as tile-id strings, from the ROM
  bank 4       the test save page
VRAM: tile ids 128-255 ($8800-$8FFF) are shared by both screens; ids 0-127 are the screen's own
pool, at $8000 (LCDC bit 4 set) or $9000 (clear); maps $9800 / $9C00 (bit 3). A screen is built
in the hidden half and shown by one LCDC write (src/ui.s)."""
import os, sys, json, re
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE); sys.path.insert(0, os.path.join(ROOT, 'tools', 'gb')); sys.path.insert(0, os.path.join(ROOT, 'tools'))
from asm_sm83 import asm, make_rom
import asm_sm83
import latin_font as LF
import sound
import gfx
import fdata
import dtext
import talk
import btldata
import itemdesc
import sgb2
import best
import trans

HDR, NBANK = 16, 0x4000
CORE, UI, UIGFX, NAMES, TESTSAVE, PROPS, MUS, DESC, FDATA, TALK = 0, 1, 2, 3, 4, 5, 6, 7, 8, 9
NAME_GRAM = 0x5F00                  # (names bank: each item's was / were and article, grammar.py)
BTL, BTL2, BTL3, BTL4 = 10, 11, 12, 13                # the battle's code (src/btl*.s)
BTL5 = 64                                             # the battle's FF1-style touches (src/btl5.s)
OL = 65                                               # the portraits' outlines (src/ol.s)
TITLE = 14                                            # the game's start (src/title.s)
VEH = 15                                              # vehicles (src/veh.s)
FDATA_FIRST = 16                                      # the field's maps, tile sets, graphics
ROM_BANKS = 256                                       # 4 MB on MBC5, as FF1 (owner, 2026-12-03: room); 64+ unused yet
PIC_BANK = 100                                        # the Bestiary's pictures (9 banks)
TT_BANK = 60                                          # the title screen's art (tools/gbtitle)
RF_BANK = 63                                          # the towns' reflection (src/refl.s)
CFG_BANK = 66                                         # Config's pages (src/cfg.s)
WA_CGB, WA_DMG = 61, 62                               # the world map's water: copy lists, the routine at $7C00
asm_sm83.PROTECT_RAM[:] = [(0xD000, 0xD2FF)]          # FF2's save page: only its own section

# Tiles: a tile id is FF2's letter code. Ids $80-$FF ($8800-$8FFF, shared by both screen halves) are
# FF2's font page (English ROM, bank 9 $8320 + 16 code: letters, narrow status words $D0-$EE, frame
# $F7-$FE, space $FF). Ids $6E-$7A (weapon-type icons, '[' ']' '/') are copied into both halves'
# own areas at the same ids, the hand cursor (bank 9 $89C0) at $7C-$7F (sprites read $8000-$87FF:
# page 0's area). Ids $00-$6D: each screen's own tiles (portraits).
T_BLANK = 0xFF
T_FRAME = 0xF7                                        # TL, T, TR, L, R, BL, B, BR
T_HAND = 0x7C
T_OUT = 0xFF                                          # outside cells: palette 1 on the Color
T_SLASH = 0x7A
T_DIGIT0 = 0x80
T_ICON0 = 0x6E                                        # weapon-type icons $6E-$75 (skill order)
POOL_MAX = 0x6E


class Rom:
    def __init__(self, path):
        self.d = open(path, 'rb').read()

    def bank(self, n):
        return self.d[HDR + n * NBANK:HDR + (n + 1) * NBANK]


def nes2gb(t):
    """NES tile (16 bytes: plane 0, plane 1) -> GB tile (rows of low, high)"""
    out = bytearray()
    for r in range(8):
        out += bytes([t[r], t[8 + r]])
    return bytes(out)


def remap(t, m):
    """GB tile with colour indices mapped through m (list of 4)"""
    out = bytearray()
    for r in range(8):
        lo, hi = t[2 * r], t[2 * r + 1]
        nl = nh = 0
        for c in range(8):
            v = ((lo >> (7 - c)) & 1) | (((hi >> (7 - c)) & 1) << 1)
            v = m[v]
            nl |= (v & 1) << (7 - c); nh |= ((v >> 1) & 1) << (7 - c)
        out += bytes([nl, nh])
    return bytes(out)


def portraits(rom):
    """the 12 portraits (bank 9, pointers fix:E76A, 12 tiles each, 3 x 4) in GB format"""
    b9, fix = rom.bank(9), rom.bank(31)
    out = bytearray()
    for i in range(12):
        o = fix[0x276A + i] * 16
        for t in range(12):
            out += nes2gb(b9[o + 16 * t:o + 16 * t + 16])
    return bytes(out)


def encoder():
    """insert.py's English letter table (character -> FF2 code)"""
    import importlib.util
    spec = importlib.util.spec_from_file_location('ff2insert', os.path.join(ROOT, 'tools', 'ff2', 'insert.py'))
    ins = importlib.util.module_from_spec(spec); spec.loader.exec_module(ins)
    return dict(ins.ENC)


def shared_tiles(rom):
    """FF2's font page codes $80-$FF in GB format (2 KB) followed by the low block: codes $6E-$7B and
    the hand ($7C-$7F), 18 tiles"""
    b9 = rom.bank(9)
    t = {c: nes2gb(b9[0x0320 + 16 * c:0x0320 + 16 * c + 16]) for c in range(256)}
    for k in range(4): t[T_HAND + k] = nes2gb(b9[0x09C0 + 16 * k:0x09C0 + 16 * k + 16])
    return b''.join(t[c] for c in range(0x80, 0x100)) + b''.join(t[c] for c in range(0x6E, 0x80))


def ff2_codes(s, enc):
    """English text -> FF2 letter codes (insert.py's table)"""
    return bytes(enc.get(ch, 0xFF) for ch in s)


# FF2's status words drawn in its narrow tiles (Poison, Silence, Paralysis, Confusion, Forgot): the codes
# $D0-$EE are our narrow digits, so these are spelt in our letters (owner 2026-12-04: Poison showed
# as 01234); Paralysis and Confusion as short forms (about 29 pixels on the battle's party lines)
NARROW_WORDS = {0xF0: 'Poison', 0xF2: 'Silence', 0xF4: 'Numb', 0xF5: 'Dazed', 0xFA: 'Forgot'}


def sys_words(rom):
    """FF2's system text (bank 10 pointers $8400: messages 0-$4F, status words and handedness $F0-$FF)
    in its letter codes, at $6000 in the names bank: index (256 x 2), strings ending in 0 (codes kept:
    $01 newline, control codes $02-$1F with their operand, letters)"""
    b10 = rom.bank(10)
    idx, data = bytearray(), bytearray()
    base = 0x6000 + 512
    for i in range(256):
        p = b10[0x0400 + 2 * i] | b10[0x0400 + 2 * i + 1] << 8
        if not (0x8000 <= p < 0xC000) or not (i < 0x50 or i >= 0xF0):
            idx += bytes([low_ := (base + len(data)) & 0xFF, (base + len(data)) >> 8]); data += b'\0'
            continue
        o = p - 0x8000
        e = b10.index(0, o)
        a = base + len(data)
        idx += bytes([a & 0xFF, a >> 8])
        t = bytes(b10[o:e])
        if i in (0x28, 0x29) and 0x16 in t:       # (the save questions: the text; the native
            t = t[:t.index(0x16)].rstrip(b'\x01\xff')  #   screen draws the choices)
        if i == 0x2A:                             # ('Save complete!': the Game Boy needs no RESET
            bang = encoder()['!']                 #   button advice)
            if bang in t: t = t[:t.index(bang) + 1]
        if i in NARROW_WORDS:                     # (FF2's status words in its narrow tiles $D0-$EE,
            enc = encoder()                       #   our narrow digits here: spelt in our letters,
            t = bytes(enc[ch] for ch in NARROW_WORDS[i])  # short enough for the party lines)
        if i == 0x28:                             # (each of its lines on its own)
            t = b'\x01'.join(rewrap(l.strip(b'\xff'), 18) for l in t.split(b'\x01'))
        elif i < 0x50: t = rewrap(t, 18)
        data += t + b'\0'
    assert base + len(data) <= 0x8000, 'system text: %d bytes' % len(data)
    return bytes(idx + data)


def rewrap(t, width):
    """a plain FF2 message (letters, $FF spaces, $01 newlines) re-wrapped to `width` columns; text
    with other control codes is left as it is"""
    if any(c < 0x80 and c != 0x01 for c in t): return t
    words = [w for w in t.replace(b'\x01', b'\xff').split(b'\xff') if w]
    lines, cur = [], b''
    for w in words:
        if not cur: cur = w
        elif len(cur) + 1 + len(w) <= width: cur += b'\xff' + w
        else: lines.append(cur); cur = w
    if cur: lines.append(cur)
    return b'\x01'.join(lines)


def conditional(src, flags):
    """'if NAME' ... 'endif' blocks kept only when NAME is in flags (test builds)"""
    out, keep = [], [True]
    for l in src.split('\n'):
        t = l.strip().split(';')[0].split()
        if len(t) == 2 and t[0] == 'if':
            keep.append(keep[-1] and t[1] in flags); continue
        if len(t) == 1 and t[0] == 'endif':
            keep.pop(); continue
        if keep[-1]: out.append(l)
    return '\n'.join(out)


def macros(src):
    import re
    """'macro NAME' ... 'endm' blocks; a line 'NAME a, b' then expands with \\1, \\2 (and \\@ a
    unique number for local labels)"""
    defs, out, cur, n = {}, [], None, [0]
    for l in src.split('\n'):
        t = l.split(';')[0].strip()
        if cur is not None:
            if t == 'endm': cur = None
            else: defs[cur].append(l)
            continue
        if t.startswith('macro '):
            cur = t.split()[1]; defs[cur] = []; continue
        lab = ''
        mm = re.match(r'^(\.?[A-Za-z_][\w.]*:)\s*(.*)$', t)
        if mm and mm.group(2).split(None, 1)[:1] and mm.group(2).split(None, 1)[0] in defs:
            lab, t = mm.group(1), mm.group(2)
        parts = t.split(None, 1)
        if parts and parts[0] in defs:
            if lab: out.append(lab)
            args = [a.strip() for a in parts[1].split(',')] if len(parts) > 1 else []
            n[0] += 1
            for b in defs[parts[0]]:
                for k in range(len(args), 0, -1): b = b.replace('\\%d' % k, args[k - 1])
                out.append(b.replace('\\@', '%d' % n[0]))
            continue
        out.append(l)
    return '\n'.join(out)


def literals(src, enc):
    """@"text" in the sources -> FF2 letter codes (db operands)"""
    import re
    return re.sub(r'@"([^"]*)"', lambda m: ', '.join('$%02X' % b for b in ff2_codes(m.group(1), enc)), src)


def names_bank(rom, gram=bytes(256)):
    """FF2's 256 names from the English ROM (bank 10, pointers $8200) in FF2's letter codes (= tile
    ids): index at $4000 (2 bytes each, bank-3 addresses), strings ending in 0"""
    b10 = rom.bank(10)
    idx, data = bytearray(), bytearray()
    base = 0x4000 + 512
    for i in range(256):
        p = b10[0x0200 + 2 * i] | b10[0x0200 + 2 * i + 1] << 8
        o = p - 0x8000
        e = b10.index(0, o)
        a = base + len(data)
        idx += bytes([a & 0xFF, a >> 8])
        data += bytes(b10[o:e]) + b'\0'
    out = bytes(idx + data)                 # the chest messages' was / were and article (grammar.py)
    assert 0x4000 + len(out) <= NAME_GRAM, 'names over the grammar table'
    return out + bytes(NAME_GRAM - 0x4000 - len(out)) + gram


def chest_grammar(rom, enc, widths):
    """grammar.py's form per item (bits 0-1) and bit 2: the name on a line of its own (the chest message's
    second line, "there was a Potion!", holds only what fits beside "there "; dtext CHEST_TEXT)"""
    import grammar
    gram = bytearray(grammar.table(json.load(open(os.path.join(ROOT, 'script', 'ff2', 'names.json')))))
    nb = names_bank(rom)
    def wid(cs): return sum(widths.get(c, 6) for c in cs)
    room = dtext.DLG_W - wid(ff2_codes('there ', enc))
    for i in range(256):
        a = nb[2 * i] | nb[2 * i + 1] << 8
        name = nb[a - 0x4000:nb.index(0, a - 0x4000)]
        if wid(ff2_codes(grammar.WORDS[gram[i]], enc)) + wid(name) + wid(ff2_codes('!', enc)) > room:
            gram[i] |= 4
    return bytes(gram)


def palettes():
    """Color palettes for FF2's colour indices (0 outside / black, 1 grey, 2 window inside, 3 white):
    BG 0 window, 1 outside (all black), 2 portraits; OBJ 0 the hand"""
    def rgb(r, g, b): return (r >> 3) | (g >> 3) << 5 | (b >> 3) << 10
    win = [rgb(0, 0, 0), rgb(84, 84, 84), rgb(8, 16, 144), rgb(236, 238, 236)]
    out_ = [rgb(0, 0, 0)] * 4
    port = [rgb(0, 0, 0), rgb(84, 84, 84), rgb(8, 16, 144), rgb(236, 238, 236)]
    hand = [rgb(0, 0, 0), rgb(0, 0, 0), rgb(160, 160, 160), rgb(248, 248, 248)]
    out = bytearray()
    for p in (win, out_, port, win, win, win, win, win):
        for c in p: out += bytes([c & 0xFF, c >> 8])
    for p in (hand, port, hand, hand, hand, hand, hand, hand):
        for c in p: out += bytes([c & 0xFF, c >> 8])
    return bytes(out)


def place(banks, bank, addr, blob):
    b = banks.setdefault(bank, bytearray(b'\xff' * NBANK))
    o = addr - (0x4000 if bank else 0)
    assert o + len(blob) <= NBANK, 'bank %d overflow at %04X' % (bank, addr)
    if len(b) < o:                      # (a code bank shorter than the place: padded, not appended)
        b.extend(b'\xff' * (o - len(b)))
    assert len(b) <= o or not any(x != 0xFF for x in b[o:o + len(blob)]), 'bank %d: data over code at %04X (code to %04X)' % (bank, addr, len(b) + (0x4000 if bank else 0))
    b[o:o + len(blob)] = blob


def main():
    a = sys.argv[1:]
    nes = a[a.index('--nes') + 1] if '--nes' in a else os.path.join(ROOT, 'build', 'ff2_en.nes')
    out = a[a.index('--out') + 1] if '--out' in a else os.path.join(ROOT, 'build', 'Final Fantasy II.gb')
    save = open(a[a.index('--save') + 1], 'rb').read() if '--save' in a else bytes(0x300)
    assert len(save) == 0x300, 'a save page is 768 bytes'
    rom = Rom(nes)
    consts = dict(T_BLANK=gfx.T_BLANK, T_FRAME=gfx.T_FRAME, T_OUTS=gfx.T_OUTS, T_BAR0=gfx.T_BAR0, ICON_LO=gfx.ICON_LO,
                  T_SLASH=T_SLASH, T_DIGIT0=T_DIGIT0, T_ICON0=T_ICON0,
                  UI_BANK=UI, UIGFX_BANK=UIGFX, NAMES_BANK=NAMES, NAME_GRAM=NAME_GRAM, TESTSAVE_BANK=TESTSAVE, MUS_BANK=MUS)
    sound.check(rom)
    consts.update(sound.consts(rom))
    fbanks = {}
    fdb, spr_loc, fnext, fst = fdata.place_all(rom, lambda b, a_, blob: fbanks.__setitem__(b, blob), FDATA_FIRST)
    assert fnext <= ROM_BANKS, 'field data: %d banks' % fnext
    consts.update(fdata.FD)
    consts.update(FD_BANK=FDATA, SPR_BANK=spr_loc[0], SPR_ADDR=spr_loc[1])
    enc0 = encoder()                                           # dialogue text (dtext.py) after the field's data
    g = gfx.glyphs(rom, enc0)
    widths = {c: (8 if g[9 * c + 8] & 0x80 else g[9 * c + 8]) + 1 for c in range(256)}
    cwidths = {c: (8 if g[2304 + 9 * c + 8] & 0x80 else g[2304 + 9 * c + 8]) + 1 for c in range(256)}
    texts = dtext.build(rom, enc0, widths)
    tb = [fnext, 0x4000]
    def talloc(blob):
        if tb[1] + len(blob) > 0x8000: tb[0] += 1; tb[1] = 0x4000
        fbanks.setdefault(tb[0], bytearray(b'\xff' * 0x4000))
        o = tb[1] - 0x4000
        fbanks[tb[0]][o:o + len(blob)] = blob
        loc = (tb[0], tb[1]); tb[1] += len(blob)
        return loc
    tidx = dtext.place({k: texts[k] for k in ('sys', 'b', 'a', 'ev')}, talloc)
    fnext = tb[0] + 1
    wrow = fnext                                               # the world map: rows (4 banks), tile sets
    wrows = fdata.world_rows_blob(rom)
    for k in range(4): fbanks[wrow + k] = bytearray(wrows[k * 0x4000:(k + 1) * 0x4000])
    wbank = wrow + 4
    wc, wd, wprops, wwat = fdata.world_blob(rom)
    wimg = bytearray(b'\xff' * 0x4000)
    assert len(wc) <= 0x1600 and len(wd) <= 0x1600, (len(wc), len(wd))
    wimg[0x0000:len(wc)] = wc
    wimg[0x1600:0x1600 + len(wd)] = wd
    wimg[0x2C00:0x2D00] = wprops
    fbanks[wbank] = wimg
    fnext = wbank + 1
    consts.update(WROW_BANK=wrow, W_BANK=wbank, W_CGB=0x40, W_DMG=0x56, W_PROPS=0x6C00)
    consts.update(WA_CGB=WA_CGB, WA_DMG=WA_DMG, TW_TAB=fdata.TW_TAB, TW_LIST=fdata.TW_LIST, WT_SHM=fdata.WT_SHM,
                  RF_BANK=RF_BANK, RF_WF=fdata.RF_WF, RF_TAB=fdata.RF_TAB, RF_REV=fdata.RF_REV)              # (its moving water: fdata.world_water)
    evbank = fnext                                             # FF2's event scripts (bank 13 as it is)
    fbanks[evbank] = bytearray(rom.bank(13))
    fnext = evbank + 1
    consts.update(EV_BANK=evbank)
    btldata.check_tiles(rom)                                   # the battle: FF2's banks 11 / 12, the
    bd11, bd12 = fnext, fnext + 1                              #   monster graphics sets, extras, words
    fbanks[bd11] = bytearray(rom.bank(11))
    fbanks[bd12] = bytearray(rom.bank(12))
    bgfx = fnext + 2
    for k, g in enumerate(btldata.gfx_sets(rom)): fbanks[bgfx + k] = bytearray(g)
    bx, bt, bd5 = fnext + 4, fnext + 5, fnext + 6
    fbanks[bx] = bytearray(btldata.bx_bank(rom))
    fbanks[bt] = bytearray(btldata.bt_bank(encoder(), rom))
    fbanks[bd5] = bytearray(rom.bank(5))                       # (FF2's victory tables, bank 05)
    sgbb = fnext + 7                                           # the Super Game Boy (sgb2.py)
    fbanks[sgbb] = bytearray(sgb2.bank(rom))
    bestb = fnext + 8                                          # the Bestiary / Arena (best.py, src/best.s)
    fbanks[bestb] = bytearray(best.bank(rom, encoder()))
    evxb = fnext + 9                                           # events beyond scripts (src/evx.s)
    fxb = fnext + 10                                           # the attack animations (src/fx.s)
    shopb = fnext + 11                                         # shops, the inn, the ferries (src/shop.s)
    fnext += 12
    cfgb = CFG_BANK                                            # Config's pages (src/cfg.s)
    import strategy                                            # the Bestiary's data / Strategy pages
    strb = fnext
    for b, blob in strategy.bank_data(rom, encoder(), strb, ROM_BANKS - strb).items():
        fbanks[b] = bytearray(blob)
        fnext = max(fnext, b + 1)
    consts.update(STR_BANK=strb)
    picb = PIC_BANK                                            # the Bestiary's pictures (best.pictures)
    for k, blob in enumerate(best.pictures(rom, best.arena_ids(rom))):
        fbanks[picb + k] = bytearray(blob)
    consts.update(BPIC_BANK=picb)
    consts.update(SGB_BANK=sgbb, BEST_BANK=bestb, EVX_BANK=evxb, FX_BANK=fxb, SHOP_BANK=shopb, CFG_BANK=cfgb)
    gift = [e['id'] for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', 'names.json'))) if e['en'] == 'Ribbon']
    consts.update(GIFT_ITEM=gift[0] if gift else 0)             # (the Bestiary's gift: FF2's Ribbon)
    consts.update(GIFT_MSG=dtext.GIFT_MSG, GREET_NPC=0x66)     # (Altair's townsperson by the entrance, always there: best.s rb_talk)
    consts.update(btldata.FXG)
    consts.update(trans.consts(), TR_BANK=PROPS)                # the encounter transition (trans.py, src/trans.s)
    consts.update(BD5=bd5, BD11=bd11, BD12=bd12, BGFX_BANK=bgfx, BX_BANK=bx, BT_BANK=bt, ARROW=gfx.ARROW, PAGE_ARROW=gfx.PAGE_ARROW,
                  BTL_BANK=BTL, BTL2_BANK=BTL2, BTL3_BANK=BTL3, BTL4_BANK=BTL4, BTL5_BANK=BTL5, OL_BANK=OL, TITLE_BANK=TITLE, VEH_BANK=VEH)
    consts.update(btldata.BX)
    consts.update(btldata.BT)
    tt_blob, tt_consts = title_art(rom, fbanks)                # the title screen (tools/gbtitle)
    consts.update(tt_consts)
    assert fnext <= TT_BANK, 'text: %d banks' % fnext
    TK_DATA, TK_TAB, TK_TIDX, TK_SCR = 0x4000, 0x5800, 0x5A00, 0x6600
    tk_tab, tk_scr, tk_unknown = talk.build(rom, TK_SCR - 512)
    assert len(tk_scr) <= 0x7000 - TK_SCR, 'talk scripts: %d bytes' % len(tk_scr)
    tk_idx = b''.join(bytes([b, a & 0xFF, a >> 8]) for key in ('sys', 'b', 'a', 'ev') for b, a in tidx[key])
    consts.update(DESC_BANK=DESC, TALK_BANK=TALK, TK_DATA=TK_DATA, TK_TAB=TK_TAB, TK_TIDX=TK_TIDX,
                  TK_NOPS=max(v for v in talk.OPS.values() if v != 0xFF) + 1)

    import kwmem, maps as MP                    # the Words screen's keyword memory: names, places
    km_blob, km_n, km_town = kwmem.blob(rom, encoder(), kwmem.map_links(rom, lambda m: kwmem.tprop_of(rom, MP, m)))
    KM_BASE = 0x7400
    consts.update(KM_BASE=KM_BASE, KM_NAMES=KM_BASE + 352, KM_PLACES=KM_BASE + 352 + 32 * km_n, KM_TOWN=km_town)
    import re                                   # (every op the scripts use has an entry in talk.s's table)
    tsrc = open(os.path.join(HERE, 'src', 'talk.s')).read()
    tops = re.search(r'^tk_ops:(.*?)\n\n', tsrc, re.S | re.M).group(1)
    assert len(re.findall(r'tk_\w+', tops)) == consts['TK_NOPS'], 'talk.s tk_ops does not cover talk.OPS'
    ftest = [0, 0, 0]
    if '--field' in a:                                         # (test builds: the field on map M at X, Y)
        ftest = [int(v, 0) for v in a[a.index('--field') + 1].split(',')]
    consts.update(MSG_T=int(a[a.index('--msgtest') + 1], 0) if '--msgtest' in a else 0,
                  MSG_F=int(a[a.index('--msgfrom') + 1], 0) if '--msgfrom' in a else 0)
    consts.update(F_MAP=ftest[0], F_X=ftest[1], F_Y=ftest[2],
                  F_EV=int(a[a.index('--event') + 1], 0) if '--event' in a else 0,
                  F_BTL=int(a[a.index('--battle') + 1], 0) if '--battle' in a else 0,
                  F_SHOP=int(a[a.index('--shop') + 1], 0) if '--shop' in a else 0)
    src = ''.join('%s = $%X\n' % kv for kv in consts.items())
    src += open(os.path.join(ROOT, 'tools', 'gb', 'rt', 'hw.s')).read() + '\n'
    src += open(os.path.join(HERE, 'src', 'core.s')).read() + '\n'
    src += open(os.path.join(HERE, 'src', 'snd.s')).read() + '\n'
    src += open(os.path.join(HERE, 'src', 'vwf.s')).read() + '\n'
    src += open(os.path.join(HERE, 'src', 'fld.s')).read() + '\n'
    src += open(os.path.join(HERE, 'src', 'talk.s')).read() + '\n'
    src += bank1_source(['ui.s', 'menu.s', 'status.s', 'magic.s', 'items.s', 'rules.s', 'equip.s', 'order.s', 'words.s', 'config.s', 'grad.s', 'save.s', 'extras.s', 'dlg.s'])
    for f in ('btl0.s', 'btl.s', 'shop.s', 'btl2.s', 'btl3.s', 'btl4.s', 'btl5.s', 'title.s', 'veh.s', 'sgb.s', 'best.s', 'evx.s', 'fx.s', 'refl.s', 'trans.s', 'ol.s', 'cfg.s'):
        src += open(os.path.join(HERE, 'src', f)).read() + '\n'
    src += title_source(widths, rom)
    fx = rom.bank(15)                                          # vehicles' frames (0F/E31F, E36F, E3AF)
    src += 'section bank %d, $7800\n' % VEH
    src += 'veh_face: db %s\n' % ', '.join('$%02X' % b for b in fx[0x231F:0x232F])
    src += 'veh_frm: db %s\n' % ', '.join('$%02X' % b for b in fx[0x236F:0x23AF])
    src += 'veh_shf: db %s\n' % ', '.join('$%02X' % b for b in fx[0x23AF:0x23B7])
    dl, rows, row = fx[0x2279:0x22BA], [], []                     # the Dreadnought (0F/E279: 4 rows of 4)
    for k in range(0, 64, 4):
        if dl[k] and row: rows.append(row); row = []
        row.append(dl[k + 1])
    rows.append(row)
    assert len(rows) == 4 and all(len(r) == 4 for r in rows), rows
    q = []
    for qy, qx in ((0, 0), (0, 1), (1, 0), (1, 1)):              # quadrants; spr4's order TL BL TR BR
        for r, c in ((0, 0), (1, 0), (0, 1), (1, 1)):
            t = rows[2 * qy + r][2 * qx + c]
            assert 0x88 <= t <= 0x9F, hex(t)
            q += [t - 0x88, fx[0x2279 + 2]]
    src += 'veh_dread_f: db %s\n' % ', '.join('$%02X' % b for b in q)
    flags = {'EQTEST'} if '--eqtest' in a else set()
    if '--field' in a: flags.add('F_TEST')
    if '--event' in a: flags.add('EVTEST')
    if '--trap38' in a: flags.add('TRAP38')
    if '--mendtest' in a: flags.add('MENDTEST')
    if '--shop' in a: flags.add('SHOPTEST')
    if '--msgtest' in a:                                       # (test builds: every message of table T
        flags.add('MSGTEST')                                   #   shown in turn, from id --msgfrom)
    if '--battle' in a: flags.add('BTLTEST')
    if '--menus' in a: flags.add('MENUTEST')
    if '--world' in a: flags.add('WTEST')
    if '--ending' in a: flags.add('ENDTEST')
    if '--sndtest' in a:                                       # (test builds: song S, N driver ticks)
        k = a.index('--sndtest')
        flags.add('SNDTEST')
        st = bytes([int(a[k + 1]), int(a[k + 2]) & 0xFF, int(a[k + 2]) >> 8])
        save = save + b'\0' * (0x300 - len(save))
    r = asm(literals(macros(conditional(src, flags)), encoder()))
    banks = {k: bytearray(v) for k, v in r.banks.items()}
    enc = encoder()                                            # the menus' look (gfx.py)
    port, pids = gfx.portraits(rom)
    place(banks, UIGFX, 0x4000, gfx.glyphs(rom, enc))
    place(banks, UIGFX, 0x5200, gfx.icons(rom))
    place(banks, UIGFX, 0x5300, gfx.shared(rom))
    place(banks, UIGFX, 0x5500, gfx.hand(rom))
    place(banks, UIGFX, 0x5540, gfx.acc_sets())
    place(banks, UIGFX, 0x5560, gfx.gold_frames(True))          # the Gold windows' frame (Color, plain GB)
    place(banks, UIGFX, 0x6110, gfx.gold_frames(False))
    place(banks, UIGFX, 0x5600, gfx.palettes(rom))
    place(banks, UIGFX, 0x5700, rom.bank(31)[0x3900:0x3A00])   # FF2's random number table (fix $F900)
    place(banks, UIGFX, 0x5800, port)
    crc = [0] * 256                                            # CRC-16 (poly $1021) tables: the
    for i in range(256):                                       #   renderer's check of a tile's picture
        c = i << 8
        for _ in range(8): c = ((c << 1) ^ 0x1021) & 0xFFFF if c & 0x8000 else (c << 1) & 0xFFFF
        crc[i] = c
    place(banks, UIGFX, 0x7E00, bytes(c >> 8 for c in crc) + bytes(c & 0xFF for c in crc))
    place(banks, UIGFX, 0x7600, bytes(((b >> k) | (b << (8 - k))) & 0xFF for k in range(8) for b in range(256)))
    place(banks, UIGFX, 0x6100, pids)
    place(banks, OL, 0x6000, gfx.ol_tiles(rom))                # the portraits' outlines (src/ol.s)
    place(banks, OL, 0x6900, gfx.hand16(rom))
    place(banks, NAMES, 0x4000, names_bank(rom, chest_grammar(rom, enc0, widths)))
    place(banks, NAMES, 0x6000, sys_words(rom))
    place(banks, TESTSAVE, 0x4000, save)
    if '--sndtest' in a: place(banks, TESTSAVE, 0x4300, st)
    place(banks, PROPS, 0x4000, rom.bank(12)[0:0x400])        # FF2's armour / weapon tables (0C/8000, 0C/80F6)
    place(banks, PROPS, trans.TAB, trans.tables())             # the encounter transition's scroll tables
    place(banks, MUS, 0x4000, sound.mus_bank(rom))            # FF2's songs and driver tables, the period table
    place(banks, FDATA, 0x4000, fdb)                          # the field's data bank (fdata.py)
    place(banks, fxb, 0x6000, btldata.fx_gfx(rom))            # the attack animations' graphics
    for b, blob in fbanks.items(): place(banks, b, 0x4000, bytes(blob))
    place(banks, TT_BANK, 0x4000, tt_blob)
    place(banks, WA_CGB, 0x4000, wwat[0][:0x3C00])            # (the water's lists; its routine at $7C00,
    place(banks, WA_DMG, 0x4000, wwat[1][:0x3C00])            #   assembled in WA_CGB, copied)
    for wb, part in zip((WA_CGB, WA_DMG, RF_BANK), fdata.town_water(fdata.Field(rom))):   # (the towns'
        for a_, blob in part.items(): place(banks, wb, a_, blob)                           #   water, reflection)
    banks[WA_DMG][0x3C00:0x4000] = banks[WA_CGB][0x3C00:0x4000]
    place(banks, TALK, TK_DATA, talk.script_data(rom))         # people's script data (0E/8200, 8300)
    place(banks, TALK, TK_TAB, tk_tab)                        # their scripts (talk.py)
    place(banks, TALK, TK_SCR, tk_scr)
    place(banks, TALK, TK_TIDX, tk_idx)                       # the messages' places (dtext.py)
    place(banks, TALK, KM_BASE, km_blob)                      # who said a word, where (kwmem.py)
    place(banks, DESC, 0x4000, itemdesc.blob(enc0, cwidths))    # the items' descriptions (SELECT; condensed)
    img = make_rom(banks, 'FINAL FANTASY 2', cart_type=0x1B, rom_banks=ROM_BANKS, ram_size_code=0x03, sgb=True, cgb=0x80)
    open(out, 'wb').write(img)
    open(out[:-3] + '.sym', 'w').write(r.sym_file())
    open(out[:-3] + '.lab', 'w').write(''.join('%04x %s\n' % (v, n) for n, v in sorted(r.labels.items(), key=lambda x: x[1])
                                               if isinstance(v, int) and 0xC000 <= v < 0x10000))
    if tk_unknown: print('people routines not written yet: %d' % len(tk_unknown))
    empty = [b for b in range(ROM_BANKS) if img[b * 0x4000:(b + 1) * 0x4000].count(0xFF) == 0x4000]
    if os.environ.get('GB2N_SPACE'):                           # room left: runs of 64+ filler bytes per bank
        tot = 0                                                #   (approximate: $FF data counts as free)
        for b in range(ROM_BANKS):
            free = sum(len(m) for m in re.findall(rb'\xff{64,}', img[b * 0x4000:(b + 1) * 0x4000]))
            tot += free
            if b not in empty: print('space bank %3d: %5d free' % (b, free))
        print('space total: %d KB free of %d KB' % (tot // 1024, ROM_BANKS * 16))
    print('ROM %d banks: %d empty, the last used %d' % (ROM_BANKS, len(empty), max(b for b in range(ROM_BANKS) if b not in empty)))
    print('wrote %s (%d KB), bank 0 %d bytes, bank 1 %d bytes; field: %s, banks %d-%d' % (out, len(img) // 1024, len(r.banks[0]), len(r.banks.get(1, b'')), fst, FDATA_FIRST, fnext - 1))


def bank1_source(files):
    """bank 1: the modules' code one after another from $4000 (their 'section bank 1' lines dropped),
    their RAM sections kept apart; then the menus' words"""
    code, ram = [], []
    for f in files:
        mode = 'code'
        for l in open(os.path.join(HERE, 'src', f)).read().split('\n'):
            t = l.strip().lower()
            if t.startswith('section wram') or t.startswith('section hram'):
                mode = 'ram'; ram.append(l); continue
            if t.startswith('section bank'):
                mode = 'code'; continue
            (ram if mode == 'ram' else code).append(l)
    return '\n'.join(ram) + '\nsection bank 1, $4000\n' + '\n'.join(code) + '\n' + strings_source(False) + '\n'


def title_art(rom, fbanks):
    """the title screen (docs/gb-title-screen.md): the Final Fantasy I-II cartridge's art laid out by
    tools/gbtitle for FINAL FANTASY II in the menus' letters; bank TT_BANK from $4000: tiles, the
    SquareSoft map, the title map, the greyed Continue row, the FINAL sprites' tiles, the slide's
    tables (FINAL's x, FANTASY II's scroll, per frame), the 4 colours (RGB555)"""
    sys.path.insert(0, os.path.join(ROOT, 'tools', 'gbtitle'))
    import title as T
    assert TT_BANK not in fbanks, 'the title bank is taken'
    enc = encoder()
    g = gfx.glyphs(rom, enc)
    def glyph(ch):
        c = enc[ch]
        if ch == ' ': return [0] * 8, 4
        w = g[9 * c + 8]
        return list(g[9 * c:9 * c + 8]), (8 if w & 0x80 else w) + 1
    d = T.compose('II', glyph)
    n = len(d['tiles']) // 16
    blob = bytearray(d['tiles'])
    cons = dict(TT_NT=n, TT_TILES=0x4000)
    def add(name, data):
        cons[name] = 0x4000 + len(blob)
        blob.extend(data)
    add('TT_LOGO', d['logo_map'])
    add('TT_MAP', d['title_map'])
    add('TT_CGREY', d['cont_grey'])
    add('TT_XM', d['extras_rows'])                         # the menu rows with "Extras" alone
    add('TT_SPR', d['spr_tiles'])
    N = 64                                                 # the slide: 64 frames, eased out
    fx, fy = d['spr_xy']
    ease = [(1 - k / (N - 1)) ** 2 for k in range(N)]       # (the part still to travel)
    add('TT_SLX', bytes(fx + round((168 - fx) * e) for e in ease))
    add('TT_SLD', bytes(round((d['fantasy_x'] + 116) * e) for e in ease))
    add('TT_PAL', b''.join(gfx.w16(gfx.rgb5(c)) for c in d['colours']))
    (nx, ny), (cx, cy) = d['menu_xy']
    r = d['rows']
    cons.update(TT_BANK=TT_BANK, TT_N=N, TT_SPY=fy, TT_NT1=min(n, 128), TT_NT2=n - min(n, 128),
                TT_FR0=r['final'][0], TT_FR1=r['final'][1], TT_FN0=r['fantasy'][0], TT_FN1=r['fantasy'][1],
                TT_UL=r['underline'][0], TT_CP=r['copyright'][0], TT_MN0=r['menu'][0], TT_MN1=r['menu'][1],
                TT_CROW=cy // 8, TT_NX=nx, TT_NY=ny, TT_CX=cx, TT_CY=cy, TT_WY=r['fantasy'][0] * 8,
                TT_FANX=d['fantasy_x'], TT_XX=d['extras_xy'][0], TT_XY=d['extras_xy'][1])
    return bytes(blob), cons

def intro_source(rom, g, widths, paras, codes):
    """the start as FF2 shows it (0F/F476 splash, 0E/B890 prophecy), its data from the user's ROM:
    t_crt: the splash's letters (bank 9 $B000 + 16 code, FF2's own font) as GB tiles from tile 2 (FF2's
    letter pixel 1 -> colour 3, the rest 2); t_crx: its lines (0F/F692: $FE a line down, $FF the end),
    each split at "BY" when wider than 20 cells, centred: row, column, count, tile numbers (0 a space),
    $FF ends; t_prl: the prophecy (the English script's text $49), a paragraph a page wrapped to 152
    pixels in the menus' letters and drawn here: per page the line count, then per line its row,
    first column, cell count and 8 bytes a cell (1 bit a pixel, bit 7 left), $00 ends"""
    b9, fix = rom.bank(9), rom.bank(15)
    o, lines, cur, gap = 0x3692, [], [], []
    while fix[o] != 0xFF:
        c = fix[o]; o += 1
        if c == 0xFE:
            if cur or not lines: lines.append(cur); gap.append(0); cur = []
            gap[-1] += 1
        else: cur.append(c)
    if cur: lines.append(cur); gap.append(1)
    def strip(l):
        while l and l[0] == 0: l = l[1:]
        while l and l[-1] == 0: l = l[:-1]
        return l
    used, rows, row = [], [], 1
    for l, n in zip(lines, gap):
        l = strip(l)
        parts = [l]
        if len(l) > 20:
            by = [i for i in range(len(l) - 2) if l[i:i + 3] == [2, 25, 0]]      # 'B', 'Y', space
            k = by[0] + 2 if by else max(i for i in range(21) if l[i] == 0)
            parts = [strip(l[:k]), strip(l[k:])]
        for part in parts:
            assert len(part) <= 20, 'the splash line is too wide'
            rows.append((row, (20 - len(part)) // 2, part)); row += 2
            used += [c for c in part if c and c not in used]
        row += 1 if n > 1 else 0                            # (FF2's two rows a line, more after a gap)
    assert row <= 19, 'the splash is too tall'
    tid = {c: 2 + k for k, c in enumerate(used)}
    out = 't_crt: db %d\n' % len(used)
    for c in used:
        t = b9[0x3000 + 16 * c:0x3010 + 16 * c]
        gb = bytearray()
        for r in range(8):
            p0, p1 = t[r], t[8 + r]
            ink = p0 & ~p1 & 0xFF                                   # (FF2's pixel 1)
            gb += bytes([ink, 0xFF])                                # 3 on 2
        out += '    db %s\n' % ', '.join('$%02X' % b for b in gb)
    out += 't_crx:\n'
    for r, x, part in rows:
        out += '    db %d, %d, %d, %s\n' % (r, x, len(part), ', '.join(str(tid.get(c, 0)) for c in part))
    out += '    db $FF\n'
    def wid(cs): return sum(widths.get(c, 6) for c in cs) - 1
    out += 't_prl:\n'
    for para in paras:
        words, pl, cur = para.replace('\n', ' ').split(), [], []
        for w in words:
            t = ' '.join(cur + [w])
            if cur and wid(codes(t)) > 152: pl.append(' '.join(cur)); cur = [w]
            else: cur.append(w)
        if cur: pl.append(' '.join(cur))
        assert len(pl) <= 16, 'a prologue page is too long'
        top = (18 - len(pl)) // 2
        out += '    db %d\n' % len(pl)
        for k, l in enumerate(pl):
            cs = codes(l)
            w = wid(cs)
            x0 = (160 - w) // 2
            bits = [0] * 168
            x = x0
            for c in cs:
                gw = g[9 * c + 8]
                if not (gw & 0x80):
                    for r in range(8):
                        for bx in range(8):
                            if g[9 * c + r] & (0x80 >> bx): bits[r * 0 + x + bx] |= 1 << r
                x += widths.get(c, 6)
            c0, c1 = x0 // 8, (x0 + w - 1) // 8
            cells = bytearray()
            for cx in range(c0, c1 + 1):
                for r in range(8):
                    v = 0
                    for bx in range(8):
                        if bits[cx * 8 + bx] & (1 << r): v |= 0x80 >> bx
                    cells.append(v)
            out += '    db %d, %d, %d, %s\n' % (top + k, c0, c1 - c0 + 1, ', '.join('$%02X' % b for b in cells))
    out += '    db 0\n'
    nes = fdata_rgb()
    out += 't_pal: dw %s\n' % ', '.join('$%04X' % nes[c] for c in (0x00, 0x10, 0x02, 0x30))
    return out


def fdata_rgb():
    b = fdata.nes_rgb555()
    return [b[2 * c] | b[2 * c + 1] << 8 for c in range(64)]


def title_source(widths, rom):
    """the start's texts (title.s), from the English script: the prologue (system text $49) a
    paragraph a page, wrapped to 144 pixels in the menus' letters and centred (page: first row, then
    lines: x, letters, 0; $FF ends a page, $FE the prologue); the name grid's letters (system text
    $46, 80); New Game (system text $4B's first words)"""
    import re as _re
    enc = encoder()
    sysj = {e['id']: e['en'] for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', 'system.json')))}
    def codes(t): return [enc.get(ch, 0xFF) for ch in t]
    def wid(cs): return sum(widths.get(c, 6) for c in cs)
    out = 'section bank %d, $6000\n' % TITLE
    out += intro_source(rom, gfx.glyphs(rom, enc), widths, sysj[0x49].split('\n\n'), codes)
    endj = {e['id']: e['en'] for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', 'ending.json')))}
    def centred(t):
        cs = codes(t)
        return '    db %d, %s, 0\n' % (8 + (144 - wid(cs)) // 2, ', '.join('$%02X' % c for c in cs))
    def wrap(line):
        words, lines, cur = line.split(' '), [], []
        for w in words:
            t = ' '.join(cur + [w])
            if cur and wid(codes(t)) > 144: lines.append(' '.join(cur)); cur = [w]
            else: cur.append(w)
        return lines + [' '.join(cur)] if cur else lines
    paras = [p for p in endj[0].strip().split('\n\n')]       # the epilogue: paragraphs 1-2, then 3
    out += 't_epi:\n'                                       #   (the script's lines kept, wrapped)
    for page in (paras[:2], paras[2:]):
        lines = []
        for k, para in enumerate(page):
            if k: lines.append(' ')
            for l in para.split('\n'): lines += wrap(l.strip())
        out += '    db %d\n' % max(1, (18 - len(lines)) // 2)
        out += ''.join(centred(l) for l in lines) + '    db $FF\n'
    out += '    db $FE\n'
    b14 = rom.bank(14)                              # the staff credits (0E/BE00, the ROM's
    def credit(o):                                          #   letters: A = 1, $18 space)
        s = ''
        while b14[o]:
            c = b14[o]; o += 1
            s += '\n' if c == 0xFF else ' ' if c in (0, 0x18) else '.' if c == 0x1C else '(' if c == 0x1D \
                else ')' if c == 0x1F else chr(64 + c) if 1 <= c <= 26 else '?'
        assert '?' not in s, s
        return s
    def title(w):                                           # (each part after a full stop too)
        return w if w.startswith('(') else '.'.join(p[:1] + p[1:].lower() for p in w.split('.'))
    out += 't_cred:\n'
    for k in range(18):
        p = b14[0x3E00 + 2 * k] | b14[0x3E01 + 2 * k] << 8
        head, name = (credit(p - 0x8000).split('\n') + [''])[:2]
        head = ' '.join(title(w) for w in head.split())
        name = ' '.join(title(w) for w in name.split())
        out += centred(head or ' ') + centred(name or ' ')
    the_end = ''.join(' ' if c == 0 else chr(64 + c) for c in b14[0x3A64:0x3A6B])
    out += 't_thend:\n' + centred(' '.join(title(w) for w in the_end.split()))
    grid = _re.findall(r'\{17:..\}(.)', sysj[0x46])
    assert len(grid) == 80, len(grid)
    caps = [c for c in grid if c.isupper() or c.isdigit()] + [c for c in ".,'-" if c in grid]
    small = [c for c in grid if c not in caps]                    # (two pages of 40: capitals, digits,
    assert len(caps) == 40 and len(small) == 40, (len(caps), len(small))   #   . , ' - ; the rest)
    grid = caps + small
    out += 't_grid: db %s\n' % ', '.join('$%02X' % enc.get(ch, 0xFF) for ch in grid)
    ng = sysj[0x4B].strip().split('  ')[0]
    out += 't_ngw: db %s, 0\n' % ', '.join('$%02X' % c for c in codes(ng))
    return out


def strings_source(section=True):
    """the menus' own words in FF2's letter codes (bank 1)"""
    enc = encoder()
    words = {'s_hp': 'HP', 's_mp': 'MP', 's_time': 'Time', 's_gil': 'Gil'}
    out = 'section bank 1, $7A00\n' if section else ''
    for k, v in words.items():
        out += '%s: db %s, 0\n' % (k, ', '.join('$%02X' % b for b in ff2_codes(v, enc)))
    sysj = {e['id']: e['en'] for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', 'system.json')))}
    import re as _re
    def choices(i, places=False):           # FF2's choice words from its system text (the script)
        lines = [_re.sub(r'\{1[4-7]:..\}', '\n', l) for l in sysj[i].split('\n')]
        ws = [w.strip() for l in lines for w in l.split('\n') if w.strip()]
        if places:                          # ('Where are / you headed?' then place  fare)
            ws = [_re.sub(r'\s+\d+$', '', w).strip() for w in ws if _re.search(r'\d+$', w)]
        return ', 1, '.join(', '.join('$%02X' % b for b in ff2_codes(w, enc)) for w in ws) + ', 0'
    out += 'tk_words: db %s\n' % choices(0x1A)          # Ask / Learn / Items
    out += 'sh_words: db %s\n' % choices(0x17)          # Buy / Sell / Pass
    out += 'yn_words: db %s\n' % choices(0x18)          # Yes / No
    out += 'fa_words: db %s\n' % choices(0x15, True)    # the airship's four places
    out += 'mm_words:\n'                     # the field menu's commands, one after another
    for v in ('Items', 'Magic', 'Equip', 'Status', 'Words', 'Order', 'Config', 'Save'):   # (Extras: from the title only)
        out += '    db %s, 0\n' % ', '.join('$%02X' % b for b in ff2_codes(v, enc))
    return out


if __name__ == '__main__':
    main()
