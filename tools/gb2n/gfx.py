"""FF2 native menus' graphics, made at build time (the look of the approved mock-ups, tools/gb2n/
mockup.py): our Latin font as proportional glyph tables (regular and condensed, narrow digits),
keyed by FF2's letter codes; FF2's weapon / item icons as 2-bit glyphs; the shared tiles (FF2's
window frame from the ROM, blank, outside, bar tiles); FF2's hand cursor (sprite); FF2's portraits
with FF2's own portrait palettes (00/83B2, chosen per portrait by 0E/890B), their see-through colour
put on the window colour's slot so the window (and its gradient) shows behind the faces; the Color
palettes. Game graphics come from the user's ROM here, never from the repository."""
import os, sys, re
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..'))
import latin_font as LF
import importlib.util
_spec = importlib.util.spec_from_file_location('ff2mockup', os.path.join(HERE, 'mockup.py'))
_mock = importlib.util.module_from_spec(_spec); _spec.loader.exec_module(_mock)
NUM = _mock.NUM

# shared tile ids (VRAM $8800-$8FFF, the same for every screen); screen tiles are $00-$DF
T_BAR0 = 0xE0               # bar cells, 0-8 pixels filled ($E0-$E8)
T_OUTS = 0xE9               # outside the windows (colour 0)
T_FRAME = 0xF7              # TL, T, TR, L, R, BL, B, BR
T_BLANK = 0xFF              # window inside (colour 2)
ICON_LO, ICON_HI = 0x6E, 0x7B
ARROW = 0xC7                # our arrow (battle messages: attacker > target)
ARROW_ROWS = ['', '   #', '    #', '######', '    #', '   #', '', '']
PAGE_ARROW = 0xC8           # a page's arrow (Config: FF1's triangle after Controls / Window / Game)
PAGE_ROWS = ['#', '##', '###', '####', '###', '##', '#', '']
# narrow digits (3 pixels wide, 4 apart) and slash for the battle's party window: its name, HP current /
# maximum and MP in fixed columns (FF2's HP reaches 9999); a figure space (a digit's width, no ink) that
# pads a maximum to four digits so 'current/maximum' keeps its slash in place on every row
N_DIGIT0, N_SLASH, FIG_SP, N_FIGSP = 0xD0, 0xDA, 0xDB, 0xDC
N_DIGITS = [
    ['.#.', '#.#', '#.#', '#.#', '#.#', '#.#', '.#.'], ['.#.', '##.', '.#.', '.#.', '.#.', '.#.', '###'],
    ['##.', '..#', '..#', '.#.', '#..', '#..', '###'], ['##.', '..#', '..#', '.#.', '..#', '..#', '##.'],
    ['#.#', '#.#', '#.#', '###', '..#', '..#', '..#'], ['###', '#..', '##.', '..#', '..#', '..#', '##.'],
    ['.##', '#..', '#..', '##.', '#.#', '#.#', '.#.'], ['###', '..#', '..#', '.#.', '.#.', '.#.', '.#.'],
    ['.#.', '#.#', '#.#', '.#.', '#.#', '#.#', '.#.'], ['.#.', '#.#', '#.#', '.##', '..#', '..#', '##.']]
N_SLASH_ROWS = ['..#', '..#', '.#.', '.#.', '.#.', '#..', '#..']

# colours (mock-up values)
OUT = (0, 8, 32)
DIM = (120, 136, 184)
WHITE = (232, 232, 232)
YEL = (248, 208, 72)
PINK = (232, 136, 200)
GREEN = (120, 232, 120)
CYAN = (88, 216, 248)
PALE = (248, 248, 160)
TRACK = (0, 16, 48)
WIN = (8, 16, 144)          # FF2's window blue (Config's default)


def nes_rgb():
    t = open(os.path.join(HERE, '..', 'gb', 'build.py')).read()
    m = re.search(r'NES_RGB = \[(.*?)\]', t, re.S)
    return [int(v, 16) for v in re.findall(r'0x[0-9A-Fa-f]+', m.group(1))]


def rgb5(c):
    r, g, b = c
    return (r >> 3) | (g >> 3) << 5 | (b >> 3) << 10


def w16(v):
    return bytes([v & 0xFF, v >> 8])


def nes2gb(t):
    out = bytearray()
    for r in range(8):
        out += bytes([t[r], t[8 + r]])
    return bytes(out)


def glyphs(rom, enc):
    """two tables of 256 x 9 bytes (regular, condensed): 8 pixel rows (bit 7 = left) and the width;
    width $88: an icon (2-bit, in the icon table); narrow digits and / : % in both tables"""
    dec = {v: k for k, v in enc.items()}
    out = bytearray()
    for font in (LF.G, LF.COND):
        for c in range(256):
            rows, w = [0] * 8, 0
            ch = dec.get(c)
            if ICON_LO <= c <= ICON_HI:
                w = 0x88
            elif c == ARROW:
                for r, row in enumerate(ARROW_ROWS):
                    rows[r] = sum(0x80 >> x for x, v in enumerate(row) if v == '#')
                w = 6
            elif c == PAGE_ARROW:
                for r, row in enumerate(PAGE_ROWS):
                    rows[r] = sum(0x80 >> x for x, v in enumerate(row) if v == '#')
                w = 4
            elif N_DIGIT0 <= c <= N_SLASH:
                g = N_SLASH_ROWS if c == N_SLASH else N_DIGITS[c - N_DIGIT0]
                for r, row in enumerate(g):
                    rows[r] = sum(0x80 >> x for x, v in enumerate(row) if v == '#')
                w = 3
            elif c == FIG_SP:
                w = 4
            elif c == N_FIGSP:
                w = 3
            elif ch == ' ':
                w = 3
            elif ch:
                g = NUM.get(ch) if ch in '0123456789/:%' else (font.get(ch) or LF.G.get(ch))
                if g:
                    dy = 1 if ch in LF.DESC and ch not in NUM else 0
                    for r, row in enumerate(g):
                        bits = 0
                        for x, v in enumerate(row):
                            if v == '#':
                                bits |= 0x80 >> x
                                w = max(w, x + 1)
                        if r + dy < 8: rows[r + dy] = bits
                    if ch in '0123456789':
                        w = 4                       # (all digits one width: numbers keep their columns)
            out += bytes(rows) + bytes([w])
        for c, (rows, w) in wide_names(font).items():   # (a guest's name longer than the name field)
            o = (len(out) // (256 * 9)) * 256 * 9 - 256 * 9 + 9 * c
            out[o:o + 9] = bytes(rows) + bytes([w])
    return bytes(out)


def _letter(font, ch):
    g = font.get(ch) or LF.G.get(ch)
    rows, w = [0] * 8, 0
    dy = 1 if ch in LF.DESC else 0
    for r, row in enumerate(g):
        for x, v in enumerate(row):
            if v == '#':
                if r + dy < 8: rows[r + dy] |= 0x80 >> x
                w = max(w, x + 1)
    return rows, w


def wide_names(font):
    """insert.py WIDE_NAMES: a guest name of 7+ letters stored as 6 codes of its own (the English NES
    build draws it on 6 tiles there): here those codes are 6 glyphs that spell it, narrow neighbours
    sharing one (each glyph at most 8 pixels; the renderer's 1-pixel gap kept inside a shared one)"""
    import importlib.util
    spec = importlib.util.spec_from_file_location('ff2insert', os.path.join(HERE, '..', 'ff2', 'insert.py'))
    ins = importlib.util.module_from_spec(spec); spec.loader.exec_module(ins)
    out = {}
    for name, base in ins.WIDE_NAMES.items():
        forms = [[_letter(font, ch), _letter(LF.COND, ch)] for ch in name]
        gl = [f[0] for f in forms]
        while len(gl) > 6:                      # (the pair that fits with the fewest condensed forms)
            best = None
            for k in range(len(gl) - 1):
                for n, (fa, fb) in enumerate(((0, 0), (0, 1), (1, 0), (1, 1))):
                    (ra, wa), (rb, wb) = forms[k][fa], forms[k + 1][fb]
                    if wa + 1 + wb <= 8 and (best is None or (n > 0, wa + wb) < best[0]):
                        best = ((n > 0, wa + wb), k, ([a | (b >> (wa + 1)) for a, b in zip(ra, rb)], wa + 1 + wb))
            assert best, name
            k, g = best[1], best[2]
            gl[k:k + 2] = [g]; forms[k:k + 2] = [[g, g]]
        while len(gl) < 6:
            gl.append(([0] * 8, 0))
        for i, g in enumerate(gl):
            out[base + i] = g
    return out


def icons(rom):
    """FF2's icon tiles (codes $6E-$7B) in GB format, colour indices as drawn on the NES window"""
    b9 = rom.bank(9)
    return b''.join(nes2gb(b9[0x0320 + 16 * c:0x0330 + 16 * c]) for c in range(ICON_LO, ICON_HI + 1))


def tile_rows(pix):
    """8 x 8 colour indices -> GB tile"""
    out = bytearray()
    for row in pix:
        lo = hi = 0
        for x, v in enumerate(row):
            if v & 1: lo |= 0x80 >> x
            if v & 2: hi |= 0x80 >> x
        out += bytes([lo, hi])
    return bytes(out)


def shared(rom):
    """the shared block, ids $E0-$FF (32 tiles): bars, outside, FF2's frame (ROM), blank"""
    b9 = rom.bank(9)
    t = {}
    for f in range(9):                                 # bar: track rows 2 and 5, fill rows 3-4
        pix = [[2] * 8 for _ in range(8)]
        for x in range(8):
            pix[2][x] = pix[5][x] = 0
            pix[3][x] = pix[4][x] = 1 if x < f else 0
        t[T_BAR0 + f] = tile_rows(pix)
    t[T_OUTS] = tile_rows([[0] * 8 for _ in range(8)])
    for k in range(8):
        t[T_FRAME + k] = nes2gb(b9[0x0320 + 16 * (0xF7 + k):0x0330 + 16 * (0xF7 + k)])
    t[T_BLANK] = tile_rows([[2] * 8 for _ in range(8)])
    blank = tile_rows([[2] * 8 for _ in range(8)])
    return b''.join(t.get(i, blank) for i in range(0xE0, 0x100))


# the Gold windows (the Bestiary's reward; owner 2026-12-05: the frame changes, the window colour and
# the letters stay): FF1's ornate frame (tools/gbn/cert.py, drawn for the ports: no game data), a double
# line on the band with a stud in each corner, in FF2's frame indices (0 outside, 1 band, 2 inside,
# 3 line); in T_FRAME order (TL, T, TR, L, R, BL, B, BR). The plain Game Boy shades them as FF2's frame;
# the Color draws frame cells with the window's accent palette (colour 3 gold, 0 the dark outside):
# band gold, line dark, inside the window's colour (its gradient)
GOLD_TL = ['00000000', '03111111', '01333333', '01311111', '01313333', '01313111', '01313122', '01313122']
GOLD_T = ['00000000', '11111111', '33333333', '11111111', '33333333', '11111111', '22222222', '22222222']
GOLD_L = ['01313122'] * 8


def gold_frames(cgb):
    hf = lambda t: [r[::-1] for r in t]
    vf = lambda t: t[::-1]
    m = (0, 3, 2, 0) if cgb else (0, 1, 2, 3)
    ts = [GOLD_TL, GOLD_T, hf(GOLD_TL), GOLD_L, hf(GOLD_L), vf(GOLD_TL), vf(GOLD_T), vf(hf(GOLD_TL))]
    return b''.join(tile_rows([[m[int(c)] for c in r] for r in t]) for t in ts)


def hand(rom):
    """FF2's hand cursor (09/89C0, 4 tiles: TL TR BL BR), sprite tiles 0-3"""
    b9 = rom.bank(9)
    return b''.join(nes2gb(b9[0x09C0 + 16 * k:0x09D0 + 16 * k]) for k in range(4))


def portrait_pals(rom):
    """FF2's 4 portrait palettes (00/83B2: colour 0 see-through, 1-3) -> for each: the GB colour
    slot of NES colours 0-3 (0 -> slot 2, the window's; 1-3 darkest to slot 0, middle 1, brightest
    3, so the plain Game Boy's shades read right) and the 4 GB colours (slot 2 = the window)"""
    nr = nes_rgb()
    b0 = rom.bank(0)
    out = []
    for p in range(4):
        cols = [b0[0x3B2 + 4 * p + k] & 0x3F for k in range(4)]
        rgb = [((nr[c] >> 16) & 255, (nr[c] >> 8) & 255, nr[c] & 255) for c in cols]
        lum = lambda c: 0.3 * c[0] + 0.59 * c[1] + 0.11 * c[2]
        order = sorted((1, 2, 3), key=lambda v: lum(rgb[v]))
        slot = {0: 2, order[0]: 0, order[1]: 1, order[2]: 3}
        gbc = [None] * 4
        for v in (1, 2, 3): gbc[slot[v]] = rgb[v]
        gbc[2] = WIN
        out.append((slot, gbc))
    return out


def portraits(rom):
    """the 12 portraits (bank 9, fix:E76A, 3 x 4 tiles) with their palette's colour slots; and each
    portrait's palette (0E/890B)"""
    b9, fix, b14 = rom.bank(9), rom.bank(31), rom.bank(14)
    pals = portrait_pals(rom)
    ids = list(b14[0x090B:0x0917])
    out = bytearray()
    for i in range(12):
        slot = pals[ids[i]][0]
        o = fix[0x276A + i] * 16
        for t in range(12):
            nt = b9[o + 16 * t:o + 16 * t + 16]
            pix = [[slot[((nt[r] >> (7 - x)) & 1) | (((nt[8 + r] >> (7 - x)) & 1) << 1)] for x in range(8)]
                   for r in range(8)]
            out += tile_rows(pix)
    return bytes(out), bytes(ids)


# Color palette slots: 0 group A base, 2 group A accent, 6 group B base, 7 group B accent; portraits
# 3, 4, 5, 1 (FF2's portrait palettes 0, 1, 2, 3)
PORT_SLOT = [3, 4, 5, 1]


def palettes(rom):
    """BG 0-7 and OBJ 0-7 (RGB555): base [outside, label grey, window, white], accent [track, green,
    window, gold] (screens change the accent's colours), portraits; OBJ 0 the hand (FF2's palette 3
    of the menu sprites: 00/83BE)"""
    base = [OUT, DIM, WIN, WHITE]
    acc = [TRACK, GREEN, WIN, YEL]
    pp = portrait_pals(rom)
    bg = [base, pp[3][1], acc, pp[0][1], pp[1][1], pp[2][1], base, acc]
    nr = nes_rgb()
    b0 = rom.bank(0)
    hc = [b0[0x3BE + k] & 0x3F for k in range(4)]
    hrgb = [((nr[c] >> 16) & 255, (nr[c] >> 8) & 255, nr[c] & 255) for c in hc]
    obj = [[(0, 0, 0), hrgb[1], hrgb[2], hrgb[3]]] * 7 + [[(0, 0, 0)] * 4]   # OBJ 7: the outlines' black
    out = bytearray()
    for p in bg + obj:
        for c in p: out += w16(rgb5(c))
    return bytes(out)


ACC_SETS = {                # a window group's accent colours: (bar track, bar / marks, headings)
    'gold': (TRACK, GREEN, YEL),        # 0: the default
    'pink': (OUT, WHITE, PINK),         # 1: the main menu's party (ailments in pink; colour 1 white,
                                        #   colour 0 the letter shadow: white and pink in one cell)
    'cyan': (TRACK, CYAN, YEL),         # 2: skill and spell bars
}
ACC_ORDER = ('gold', 'pink', 'cyan')


def acc_sets():
    out = bytearray()
    for k in ACC_ORDER:
        a, b, c = ACC_SETS[k]
        out += w16(rgb5(a)) + w16(rgb5(b)) + w16(rgb5(c))
    return bytes(out)


def ol_tiles(rom):
    """the portraits' outlines (src/ol.s; FF1's rule, gbn ul.s): per portrait the see-through pixels
    touching the figure above, below, left or right, and every see-through pixel not reached from the
    box's edges (the gaps inside the figure), as colour 1; six 8 x 16 sprites (sprite s = 2 column +
    half: tiles 2 s, 2 s + 1), 12 portraits x 192 bytes"""
    b9, fix = rom.bank(9), rom.bank(31)
    out = bytearray()
    for i in range(12):
        o = fix[0x276A + i] * 16
        px = [[0] * 24 for _ in range(32)]
        for t in range(12):
            nt = b9[o + 16 * t:o + 16 * t + 16]
            for r in range(8):
                for x in range(8):
                    px[(t // 3) * 8 + r][(t % 3) * 8 + x] = ((nt[r] >> (7 - x)) & 1) | (((nt[8 + r] >> (7 - x)) & 1) << 1)
        ext, st = set(), [(x, y) for x in range(24) for y in (0, 31)] + [(x, y) for y in range(32) for x in (0, 23)]
        while st:
            x, y = st.pop()
            if (x, y) in ext or not (0 <= x < 24 and 0 <= y < 32) or px[y][x]:
                continue
            ext.add((x, y))
            st += [(x + 1, y), (x - 1, y), (x, y + 1), (x, y - 1)]
        opq = lambda x, y: 0 <= x < 24 and 0 <= y < 32 and px[y][x] != 0
        m = [[0] * 24 for _ in range(32)]
        for y in range(32):
            for x in range(24):
                if px[y][x]:
                    continue
                if (x, y) not in ext or any(opq(x + dx, y + dy) for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1))):
                    m[y][x] = 1
        for s in range(6):
            c, h = s // 2, s % 2
            for tt in range(2):
                for r in range(8):
                    y = 16 * h + 8 * tt + r
                    b = 0
                    for x in range(8):
                        b |= m[y][8 * c + x] << (7 - x)
                    out += bytes([b, 0])
    return bytes(out)


def hand16(rom):
    """FF2's hand in 8 x 16 order (TL, BL, TR, BR) for the outlines' sprite mode (src/ol.s)"""
    h = hand(rom)
    return h[0:16] + h[32:48] + h[16:32] + h[48:64]
