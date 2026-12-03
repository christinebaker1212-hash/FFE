"""FF3 native engine: build-time data for the menus' UI library (src/ui.s, bank CODE11).

Owner (2026-11-28): one small font in every menu, Nintendo-level polish. The small font is FF1's
battle font (tools/latin_font.py: the condensed letters where there is one, the regular ones for
the rest; 3-pixel digits), our own drawing, no game data. The window frames and the item icons come
from the user's ROM (FF3's font, 0D/B500) at build time.

Glyph table U_GLY: FF3 text codes $80-$CF (digits, letters, signs), 9 bytes each: the width in
pixels, then 8 rows (left-aligned bits). Code $FF (space): 3 pixels. Icons ($60-$7F) are cells of
their own (ui.s)."""
import os, sys
import text

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
import latin_font as L

DIG = {
    '0': ["###", "#.#", "#.#", "#.#", "#.#", "#.#", "###"], '1': [".#.", "##.", ".#.", ".#.", ".#.", ".#.", "###"],
    '2': ["###", "..#", "..#", "###", "#..", "#..", "###"], '3': ["###", "..#", "..#", ".##", "..#", "..#", "###"],
    '4': ["#.#", "#.#", "#.#", "###", "..#", "..#", "..#"], '5': ["###", "#..", "#..", "###", "..#", "..#", "###"],
    '6': ["###", "#..", "#..", "###", "#.#", "#.#", "###"], '7': ["###", "..#", "..#", ".#.", ".#.", ".#.", ".#."],
    '8': ["###", "#.#", "#.#", "###", "#.#", "#.#", "###"], '9': ["###", "#.#", "#.#", "###", "..#", "..#", "###"],
    '/': ["..#", "..#", ".#.", ".#.", ".#.", "#..", "#.."]}
FIRST, LAST = 0x80, 0xCF


def glyph_cols(ch):
    """pixel columns (8 rows each) of a character in the small font"""
    if ch in DIG:
        r = DIG[ch]
        return [[1 if y < 7 and r[y][x] == '#' else 0 for y in range(8)] for x in range(3)]
    if ch == '…':
        return [[0, 0, 0, 0, 0, 0, 1, 0]] * 1 + [[0] * 8] + [[0, 0, 0, 0, 0, 0, 1, 0]] + [[0] * 8] + \
               [[0, 0, 0, 0, 0, 0, 1, 0]]
    if ch in L.COND:
        return L._glyph_cols(ch, L.COND)
    if ch in L.G:
        return L._glyph_cols(ch, L.G)
    return []


def width(s):
    """the width in pixels of a string (FF3 codes) in the small font, as ui.s measures it"""
    w = 0
    for c in s:
        if c == 0xFF: w += 3
        elif 0x50 <= c < 0x80: w = (w + 7) // 8 * 8 + 8     # (icons $50-$7F, as ui.s u_text: the spell icons too)
        elif FIRST <= c <= LAST: w += len(glyph_cols(text.DEC.get(c, ''))) + 1
    return w


ARROW = 0xC9                    # (a code FF3's font leaves free: our arrow for the previews)
ARROW_G = ["....", "#...", ".#..", "..#.", ".#..", "#...", "...."]
# Config's gauges (owner, 2026-11-28: a beautiful Config): codes $D0-$D4, the menus' table only
# (ui.s takes glyphs up to $D7; the battle windows' copy stops at $CF)
PIP_ON, PIP_OFF, BAR_ON, BAR_OFF, LARROW = 0xD0, 0xD1, 0xD2, 0xD3, 0xD4
GAUGE = {PIP_ON: ["...", "###", "###", "###", "###", "###", "..."],
         PIP_OFF: ["...", "###", "#.#", "#.#", "#.#", "###", "..."],
         BAR_ON: [".", "#", "#", "#", "#", "#", "."],
         BAR_OFF: [".", ".", ".", ".", ".", "#", "."],
         LARROW: ["...", "..#", ".#.", "#..", ".#.", "..#", "..."]}
MENU_LAST = 0xD7


def glyphs(last=LAST):
    out = bytearray()
    for c in range(FIRST, last + 1):
        if c == ARROW:
            cols = [[1 if y < 7 and ARROW_G[y][x] == '#' else 0 for y in range(8)] for x in range(3)]
        elif c in GAUGE:
            g = GAUGE[c]
            cols = [[1 if y < 7 and g[y][x] == '#' else 0 for y in range(8)] for x in range(len(g[0]))]
        elif c > LAST:
            cols = []
        else:
            cols = glyph_cols(text.DEC.get(c, ''))
        assert len(cols) <= 8, (hex(c), len(cols))
        out.append(len(cols))
        for y in range(8):
            out.append(sum(cols[x][y] << (7 - x) for x in range(len(cols))))
    return bytes(out)


# the UI's palettes (CGB BG 0-7 while a menu covers the screen): colour 0 the letters' shadow
# (black), 1 the frame's dark line, 2 the window's fill, 3 the ink; one palette per ink colour
INKS = {'white': 0x30, 'label': 0x21, 'yellow': 0x38, 'green': 0x2A, 'grey': 0x10, 'red': 0x16,
        'icon': None, 'black': 0x0F}
PAL_ORDER = ('white', 'white', 'label', 'yellow', 'green', 'grey', 'red', 'black')   # (ui.s UP_*)
FILL, LINE, SHADOW = 0x02, 0x00, 0x0F


def bv_data(rgb555):
    """the battle windows' small font (btlvwf.s): the glyphs as U_GLY, the inks of BG 4-6 (yellow,
    label, green)"""
    out = 'BV_GLY:\n' + ''.join('    db %s\n' % ', '.join(str(v) for v in glyphs()[k:k + 18])
                                for k in range(0, len(glyphs()), 18))
    ink = b''.join(bytes([rgb555(INKS[k]) & 255, rgb555(INKS[k]) >> 8]) for k in ('yellow', 'label', 'green'))
    return out + 'BV_INK:\n    db %s\n' % ', '.join(str(v) for v in ink)


def palettes(rom, rgb555):
    """16 palettes x 4 colours as RGB555 (BG 0-7, OBJ 0-7): BG by PAL_ORDER; the icon palette is
    FF3's menu window palette (fix:E1BC, its icons' colours); OBJ 7 the hand"""
    out = bytearray()
    win = rom.b(0x7F, 0xE1BC, 4)
    for k in PAL_ORDER:
        cols = [SHADOW, LINE, FILL, INKS[k]]
        for c in cols:
            v = rgb555(c); out += bytes([v & 0xFF, v >> 8])
    for k in range(8):                                  # OBJ: members 0-3 (set by ui.s), 7 the hand
        cols = [0x0F, 0x0F, 0x10, 0x30]
        for c in cols:
            v = rgb555(c); out += bytes([v & 0xFF, v >> 8])
    return bytes(out)


def strtab(label, strings):
    """a table of words (pointers) then the strings, 0-terminated"""
    out = '%s:\n' % label + ''.join('    dw %s_%d\n' % (label, k) for k in range(len(strings)))
    for k, b in enumerate(strings):
        out += '%s_%d:\n    db %s\n' % (label, k, ', '.join(str(v) for v in bytes(b) + b'\0'))
    return out


def clean(s):
    import re
    s = re.sub(r'\{[^}]*\}|\[[^]]*\]', '', s)
    return ' '.join(s.split())


def titles(rom, group_world):
    import re
    """map title id -> its name (t8200 id), for every id the maps use; others empty"""
    ids = set()
    for g in range(3):
        for mid in range(256):
            ids.add(rom.map_props(mid, group_world(g))[2])
    out = []
    for t in range(256):
        nm = re.sub(r',? Part \d+$', '', clean(text.decode(text.raw_string(rom, 't8200', t))))
        lines, cur = [], []                             # (up to 4 lines of 48 pixels: the place
        for wd in nm.replace('Underground', 'Under- ground').split(' '):   #   window, mm.s; the one
                                                        #   word wider than it hyphenated)
            if cur and width(text.encode(' '.join(cur + [wd]))) > 48:
                lines.append(' '.join(cur)); cur = []
            cur.append(wd)
        lines.append(' '.join(cur))
        if t in ids:
            assert len(lines) <= 4 and all(width(text.encode(x)) <= 48 for x in lines), nm
        e = b'\x01'.join(text.encode(x) for x in lines)
        out.append(e if t in ids else b'')
    return out


GB_WORDS = {'U_STRAT': 'A: Data', 'U_LV': 'LV', 'U_HP': 'HP', 'U_GIL': 'Gil', 'U_CAP': 'Capacity', 'U_CONFIG': 'Config',
            'U_WORLD': 'World Map', 'U_OPT': 'Optimize', 'U_REMOVE': 'Remove', 'U_COST': 'Cost',
            'U_TSPD': 'Text Speed', 'U_VOL': 'Volume', 'U_CTRL': 'Controls', 'U_WIN': 'Window',
            'U_DEF0': 'Return to Default', 'U_BDASH': 'B Dash', 'U_CURS': 'Cursor', 'U_RED': 'Red',
            'U_GRN': 'Green', 'U_BLU': 'Blue', 'U_GRAD': 'Gradient', 'U_ON': 'On', 'U_OFFW': 'Off',
            'U_REMEM': 'Remember', 'U_RESET': 'Reset', 'U_DASH': '------', 'U_GAMEP': 'Game',
            'U_MPMD': 'MP', 'U_GSTY': 'Game Style', 'U_MPCL': 'Classic', 'U_MPAD': 'Adjusted', 'U_MPMO': 'Modern', 'U_TIME': 'Time',
            'U_KEXP': 'EXP', 'U_KGIL': 'Gil', 'U_KCP': 'Capacity', 'U_NOENC': 'No Encounters',
            'U_KN0': 'Normal', 'U_KN1': '2X', 'U_KN2': '4X', 'U_KN3': '8X', 'U_KN4': '12X', 'U_KN5': '24X',
            'U_KN6': '48X', 'U_KN7': '64X', 'U_KN8': '128X'}


def sight_data(rom, rgb555):
    """the Sight spell's minimap (sight.s, FF3 3A/88A3): colours by metatile (3A/8080; 3A/8100 for
    metatiles 64-127 on world sets 1 / 2), the map's palette (3A/8050; 3A/8060 + 4 on set 2), the
    sprites' colours (3A/8986: $0F, $37, $00, $10, $20), their tiles 1 / 2 (3A/8180)"""
    from data import nes2gb
    col, pal = bytearray(), bytearray()
    for k in range(3):
        t = bytearray(rom.b(0x3A, 0x8080, 128))
        if k:
            t[64:128] = rom.b(0x3A, 0x8100 + (0x40 if k == 2 else 0), 64)
        col += t
        p = rom.b(0x3A, 0x8050, 4) if k == 0 else rom.b(0x3A, 0x8060 + ((k << 1) & 4), 4)
        for c in p:
            v = rgb555(c); pal += bytes([v & 0xFF, v >> 8])
    w = lambda c: bytes([rgb555(c) & 0xFF, rgb555(c) >> 8])
    fl = w(0x0F) + w(0x37) + w(0x00) + w(0x0F) + w(0x0F) + w(0x37) + w(0x00) + w(0x10) + w(0x20) + w(0x0F)
    spr = rom.b(0x3A, 0x8180 + 16, 32)
    spr = nes2gb(spr[:16]) + nes2gb(spr[16:])
    def db(label, data):
        return '%s:\n' % label + ''.join('    db %s\n' % ', '.join(str(v) for v in data[k:k + 16])
                                         for k in range(0, len(data), 16))
    return db('SG_COL', col) + db('SG_PAL', pal), db('SG_FL', fl), spr


def divider_tiles(rom):
    """the file screen's dividers (owner, 2026-11-28: the files kept apart): a window's bottom edge
    over the next one's top edge, made from FF3's frame tiles $F7-$FE (0D/B500, the user's ROM):
    across (the bottom edge B, the top edge T) and its end at the left frame (BL over TL; the right
    end is the same tile x-flipped). Rows: B 3, 4, 5, 7 then T 0-3 (lines, the black between)"""
    from data import nes2gb
    base = 0x0D * 0x2000 + 0x1700
    def rows(code):
        g = nes2gb(rom.prg[base + 16 * (code - 0x70):base + 16 * (code - 0x70) + 16])
        return [(g[2 * r], g[2 * r + 1]) for r in range(8)]
    def comp(bottom, top):
        b, t = rows(bottom), rows(top)
        return bytes(x for r in [b[3], b[4], b[5], b[7], t[0], t[1], t[2], t[3]] for x in r)
    return comp(0xFD, 0xF8) + comp(0xFC, 0xF7)


# Config's help line for each setting (cfg.s ids 0-11), shown under the list for the row at the hand
CFG_HELP = [
    "The pace of battle messages. The more bars, the faster they pass.",
    "How quickly letters appear in message boxes.",
    "The volume of the music and sound effects.",
    "Dashing with B, and where the battle cursor starts.",
    "The colour of the windows, and their gradient.",
    "Puts every setting back the way it was at first.",
    "On: hold B to dash on maps and in towns.",
    "Remember: each member's battle cursor starts on the command chosen last.",
    "How much red is in the windows' colour.",
    "How much green is in the windows' colour.",
    "How much blue is in the windows' colour.",
    "On: windows shade from light at the top to dark at the bottom.",
    "How this game's magic works.",
    "Classic: each spell level has its own charges.",
    "Adjusted: each spell level holds more charges as members level up.",
    "Modern: one pool of MP for each member; every spell has its own cost.",
    "The experience each battle gives, multiplied.",
    "The Gil each battle gives, multiplied.",
    "The Capacity each battle gives, multiplied (255 at most).",
    "On: no random battles. Battles in the story still take place.",
]


def cfg_help_data():
    """Config's help texts (bank CODE10: build.py)"""
    return strtab('U_CFH', [cfg_help(h) for h in CFG_HELP])


def cfg_help(t):
    """a help text wrapped to the help window's 144 pixels, lines split by $01 (3 at most)"""
    lines, cur = [], []
    for wd in t.split():
        if cur and width(text.encode(' '.join(cur + [wd]))) > 144:
            lines.append(' '.join(cur)); cur = []
        cur.append(wd)
    lines.append(' '.join(cur))
    assert len(lines) <= 3, t
    return b'\x01'.join(text.encode(x) for x in lines)


def code_data(rom, rgb555, group_world, bank, bank12):
    import re
    import menu
    def db(label, data):
        return '%s:\n' % label + ''.join('    db %s\n' % ', '.join(str(v) for v in data[k:k + 16])
                                         for k in range(0, len(data), 16))
    names, _ = menu.job_names(rom)
    cmds = [bytes(c for c in w if c != 0xFF or True) for w in menu.commands(rom)[:7]]
    cmds = [w.rstrip(b'\xFF') for w in cmds] + [text.encode(GB_WORDS['U_CONFIG']),
                                                  text.encode(menu.GB_TEXT['s_sus'])]
    cmds[3] = text.encode('Status')                     # (FF3 draws it in tiles $E1-$E4)
    src = db('U_GLY', glyphs(MENU_LAST)) + db('U_PALS', palettes(rom, rgb555))
    src += db('U_PFREE', rom.b(0x2E, 0x9E4A, 4)) + db('U_PJOB', rom.b(0x2E, 0x9E4E, 22))
    src += strtab('U_JOBN', [text.encode(n) for n in names])
    src += strtab('U_CMD', cmds)
    far = strtab('U_TITLE', titles(rom, group_world))   # (CODE12: ui.s u_fstr copies one out)
    for k, v in GB_WORDS.items():
        src += db(k, text.encode(v) + b'\0')
    w = menu.rom_words(rom)                             # (FF3's: the slots, Remove Equipment)
    def hand(t):                                        # (FF3's "Right Hand" / "Left Hand" as "R.Hand" /
        a, b = t.split()                                #   "L.Hand": the full item names, 90 px at most,
        return a[0] + '.' + b                           #   from cell 7 beside them, eqm.s eq_items)
    slots = [hand(w['s_rh']), hand(w['s_lh']), w['s_head'], w['s_body'], w['s_arms']]
    assert max(width(text.encode(x)) for x in slots) <= 8 * 7 - 24 - 3
    src += strtab('U_SLOTN', [text.encode(x) for x in slots])
    src += db('U_REM', text.encode(w['s_rem']) + b'\0')
    src += db('U_ATK', text.encode(w['s_atk'].rstrip('…').strip()) + b'\0')
    src += db('U_ARROW', bytes([ARROW, 0]))
    v = rgb555(FILL)                                    # (Config: the default window colour, FF3's)
    src += db('CF_WIN', bytes([v & 31, (v >> 5) & 31, (v >> 10) & 31]))
    def wrap(i):                                        # (FF3's message, re-wrapped to the window's
        raw = text.decode(text.raw_string(rom, 't8200', i)).replace('[77][79]', 'HP')
        keep = [clean(x) for x in raw.split('\n') if clean(x)]
        if all(width(text.encode(x)) <= 144 for x in keep):  #   144 pixels; FF3's own lines when
            return b'\x01'.join(text.encode(x) for x in keep)   #   they fit)
        t = clean(raw)
        lines, cur = [], []
        for wd in t.split(' '):
            if cur and width(text.encode(' '.join(cur + [wd]))) > 144:
                lines.append(' '.join(cur)); cur = []
            cur.append(wd)
        lines.append(' '.join(cur))
        return b'\x01'.join(text.encode(x) for x in lines)
    msgs = [wrap(i) for i in range(0x5A, 0x7A)]         # (FF3's prompts / messages $5A-$79)
    msgs.append(text.encode('Not enough MP.'))          # ($7A: Modern MP, mpx.s / magic.s mg_mpok)
    msgs.append(text.encode("It wouldn't have any effect."))   # ($7B: FF1's, healing with nothing to heal)
    far += strtab('U_MSG', msgs)
    far += strtab('U_MJOB', [wrap(0x3A)])               # (the Job screen: $013A)
    src += db('U_ITEMW', text.encode(clean(text.decode(text.raw_string(rom, 't8200', 0x35)))) + b'\0')
    src += db('U_DEF', text.encode(w['s_def'].rstrip('…').strip()) + b'\0')
    sd, sfl, spr = sight_data(rom, rgb555)
    src += sfl
    far += sd
    lab = menu.status_labels(rom)                      # (the Status screen: FF3's words, t8200 $47)
    stw = ['Proficiency', 'Strength', 'Agility', 'Stamina', 'Intelligence', 'Spirit', 'To next level',
           'Attack', 'Hit rate', 'Defense', 'Evasion rate', 'Magic defense']
    for x in stw: assert x in lab, x
    stw += ['Magic evasion', 'EXP', 'MP']
    src += strtab("U_STW", [text.encode(x) for x in stw])
    sv = text.decode(text.raw_string(rom, 't8200', 0x4C))  # (the file screen: FF3's $4B-$4D, Yes / No)
    m = re.match(r'(.*?)\{15:[0-9A-F]+\}(\w+)\{15:[0-9A-F]+\}(\w+)', sv, re.S)
    assert m, sv
    src += db('U_SV0', text.encode(clean(text.decode(text.raw_string(rom, 't8200', 0x4B)))) + b'\0')
    src += db('U_SV1', text.encode(clean(m.group(1))) + b'\0')
    src += db('U_YES', text.encode(m.group(2)) + b'\0') + db('U_NO', text.encode(m.group(3)) + b'\0')
    src += db('U_SV2', text.encode(clean(text.decode(text.raw_string(rom, 't8200', 0x4D)))) + b'\0')
    gt = menu.GB_TEXT
    src += db('U_OFF', text.encode(gt['s_off']) + b'\x01' + text.encode(gt['s_off2']) + b'\0')
    src += db('U_SUSQ', text.encode(gt['s_sq1']) + b'\x01' + text.encode(gt['s_sq2']) + b'\x01' +
              text.encode(gt['s_sq3']) + b'\0')
    src += db('U_SUS', text.encode(gt['s_cs1']) + b'\x01' + text.encode(gt['s_cs2']) + b'\0')
    src += db('U_SPD', text.encode(gt['s_spd']) + b'\0')
    ng = re.sub(r'\{[^}]*\}', '', text.decode(text.raw_string(rom, 't8200', 0x22))).strip()
    src += db('U_NEWG', text.encode(ng) + b'\0')
    src += db('U_EMPTY', text.encode('Empty') + b'\0')    # (the file screen: a file not saved yet)
    src += db('U_DMG', text.encode('Damaged') + b'\0')    # (a file whose check fails: Lot Check)
    for k, v in (('U_USE', 's_use'), ('U_SWAP', 's_swap'), ('U_MITEM', 's_item')):
        src += db(k, text.encode(w[v]) + b'\0')          # (the Magic screen: FF3's Use / Swap / Item)
    import soundtest, bestiary                         # (Extras: soundtest.py's words and names)
    st = soundtest.STRINGS
    for k, v in (('U_EXT', 'ex_t_ex'), ('U_STT', 'ex_t_st'), ('U_BST', 'ex_t_bs'), ('U_SONG', 'ex_song'),
                 ('U_NOWP', 'ex_now'), ('U_STH0', 'ex_h0'), ('U_STH1', 'ex_h1'), ('U_STH2', 'ex_h2')):
        src += db(k, text.encode(st[v]) + b'\0')
    # (the Sound Test's titles: bank CODE10, soundtest.py song_data)
    far += bestiary.code_data(rom, rgb555)
    # (tiles copied by DMA: 16-byte aligned, at the bank's end)
    src += 'section bank %d, $7FB0\n' % bank + db('U_DTILE', divider_tiles(rom)) + db('U_ZTILE', bytes(16)) + db('SG_SPR', spr)
    src += 'section bank %d, $4000\n' % bank12 + far
    return src


def guest_cols(rom):
    """the main menu's guest picture colours (uflush.s ug_req, bank CODE10): FF3 3C/8119, palette id
    $82D8[$19 + guest - 1] - 0-2, else 3 - of the menu's sprite palettes (fix:E1CC); all members toads
    3C/8224: palette 2. 16 x 3 NES colours, then the toads' 3"""
    spr = rom.b(0x7F, 0xE1CC, 16)
    gp = b''.join(spr[4 * min(i, 3) + 1:4 * min(i, 3) + 4] for i in rom.b(0x3C, 0x82D8 + 0x19, 16))
    db = lambda label, data: '%s:\n    db %s\n' % (label, ', '.join(str(v) for v in data))
    return db('U_GCOL', gp) + db('U_GTOAD', spr[9:12])


def ps_data(bank):
    """the menus' glyphs pre-shifted for ui.s / uts.s (bank CODE14 at $5000): glyph g (code $80 + g,
    up to MENU_LAST), pen offset s (0-7): 16 bytes at UT_PS + 128 g + 16 s, the 8 rows' left byte
    then the 8 rows' right byte (the glyph's bits moved s pixels right across the two cells)"""
    g = glyphs(MENU_LAST)
    out = bytearray()
    for k in range(MENU_LAST - FIRST + 1):
        rows = g[9 * k + 1:9 * k + 9]
        for sh in range(8):
            v = [r << (8 - sh) for r in rows]
            out += bytes((x >> 8) & 0xFF for x in v) + bytes(x & 0xFF for x in v)
    return 'section bank %d, $5000\nUT_PS:\n' % bank + ''.join(
        '    db %s\n' % ', '.join(str(b) for b in out[i:i + 32]) for i in range(0, len(out), 32))
