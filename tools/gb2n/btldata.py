"""FF2 native battle data, made at build time from the user's ROM (meanings from the
everything8215/ff2 disassembly; nothing of the game kept here). The battle engine (src/btl*.s) reads
FF2's own tables from copies of its banks 11 and 12 (BD11 / BD12: battle properties, monster
properties, attacks, magic, boss tile maps, character poses); this module adds what the Game Boy needs
in its own form:
- the eight monster graphics sets (07/8000, 08/8000, $0E00 each) as Game Boy tiles (two banks, the
  same order: set s at (s & 3) * $0E00 in bank s >> 2), so a battle copies the tiles its monsters
  use at load (one Game Boy tile per (tile, palette), at most 127: checked here for every battle);
- the extras bank (BX): the battle palettes' colours (00/9700, 9780, 9800), the NES colours as
  RGB555 and as plain Game Boy shades, per battle the plain Game Boy's shade map of its two monster
  palettes (BGP $36, the field's), the characters' battle graphics (09/9C00-BFFF) as Game Boy tiles;
- the battle's words (BT bank) from the English script: battle messages, monster names, monster
  attack names (script/ff2/battle_msgs, monsters, battle_magic), in FF2's letter codes, each table an
  index of 2-byte addresses then the strings (0-terminated)."""
import os, sys, json
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
import fdata as F

FIRST = [0x20, 0x30, 0x40, 0x58, 0x70, 0x94, 0xB8, 0xDC, 0xB8]

# BX bank layout
BX = dict(BX_PAL1=0x4000, BX_PAL2=0x4080, BX_PAL3=0x4100, BX_RGB=0x4180, BX_SSH=0x4200,
          BX_SHADE=0x4240, BX_CANON=0x4640, BX_CHR0=0x4E00, BX_CHR=0x5000, BX_PROB=0x7300, BX_NG=0x7340, BX_POBJ=0x7500, BX_BUB=0x7510, BX_POP=0x7700)
# BT bank layout
BT = dict(BT_MSG=0x4000, BT_MON=0x4100, BT_ATK=0x4200, BT_STR=0x4300, BV_VEH=0x6000, BV_FERRY=0x6B00,
          BT_MONW=0x6D00, BT_MONN=0x6E00, BT_MONS=0x7F00, BT_WID=0x5F00,
          BT_EMPTY=0x5EFF, BT_NWIDE=0x5EDF)


def battle(rom, bid):
    b11, b0 = rom.bank(11), rom.bank(0)
    p = b11[0x0620 + 8 * bid:0x0628 + 8 * bid]
    gset = p[0] & 7
    cls = [p[1] >> 4, p[1] & 15, p[2] >> 4, p[2] & 15]
    pal = [(p[0] >> (7 - k)) & 1 for k in range(4)]
    cols = []
    for i in (p[3], p[4]):
        cols.append([0x0F, b0[0x1700 + i], b0[0x1780 + i], b0[0x1800 + i]])
    return dict(p=p, gset=gset, cls=cls, pal=pal, cols=cols)


def class_tiles(rom, c):
    """NES tile ids of size class c in row-major order, and (w, h)"""
    b11 = rom.bank(11)
    if c < 9:
        w, h = b11[0x0DBE + c], b11[0x0DCE + c]
        return [FIRST[c] + k for k in range(w * h)], (w, h)
    w = 18 if c == 15 else 12                 # (the last boss is 18 wide: its map runs on)
    m = b11[0x0DDE + (c - 9) * 0x90:0x0DDE + (c - 9) * 0x90 + 12 * w]
    return list(m), (w, 12)


def canon(rom):
    """per graphics set, each tile (0-$DF from $20) -> the first tile with the same pixels ($00: blank)"""
    out = bytearray()
    for gs in range(8):
        bank, base = rom.bank(7 + (gs >> 2)), (gs & 3) * 0x0E00
        seen = {bytes(16): 0}
        for t in range(0xE0):
            d = bytes(bank[base + 16 * t:base + 16 * t + 16])
            seen.setdefault(d, 0x20 + t)
            out.append(seen[d])
    return bytes(out)


def check_tiles(rom):
    """the most (tile, palette) pairs any battle variant needs (types whose count can be > 0; boss
    tiles take their 16 x 16 block's palette, 0B/9216)"""
    b11, cn = rom.bank(11), canon(rom)
    worst = 0
    for bid in range(128):
        b = battle(rom, bid)
        for v in (0, 1):
            c = b['p'][6 + v]
            cnt = b11[0x0BA0 + 4 * c:0x0BA4 + 4 * c]
            pairs = set()
            for k in range(4):
                if not (cnt[k] >> 4): continue
                cl = b['cls'][k]
                tl, _ = class_tiles(rom, cl)
                for i, t in enumerate(tl):
                    t = cn[b['gset'] * 0xE0 + t - 0x20] if t >= 0x20 else 0
                    if not t: continue
                    pal = b['pal'][k]
                    if cl >= 9:
                        bw = 9 if cl == 15 else 6
                        r, col = divmod(i, 18 if cl == 15 else 12)
                        blk = (r >> 1) * bw + (col >> 1)
                        a = b11[0x1216 + 9 * (cl - 9) + (blk >> 2)]
                        pal = (a >> (6 - 2 * (blk & 3))) & 1
                    pairs.add((t, pal))
            worst = max(worst, len(pairs))
    assert worst <= 126, 'a battle needs %d monster tiles' % worst
    return worst


def gfx_sets(rom):
    """the eight monster graphics sets as Game Boy tiles: two 16 KB banks"""
    out = []
    for nb in (7, 8):
        b = rom.bank(nb)
        g = bytearray(b'\xff' * 0x4000)
        for s in range(4):
            for t in range(0xE0):
                o = s * 0x0E00 + 16 * t
                g[o:o + 16] = F.nes2gb(b[o:o + 16])
        out.append(bytes(g))
    return out


POP_GLYPHS = {   # (our own 5 x 6 letters for the popping numbers: 0-9, M, I, S)
    '0': ['.###.', '#...#', '#...#', '#...#', '#...#', '.###.'], '1': ['..#..', '.##..', '..#..', '..#..', '..#..', '.###.'],
    '2': ['.###.', '#...#', '...#.', '..#..', '.#...', '#####'], '3': ['####.', '....#', '..##.', '....#', '....#', '####.'],
    '4': ['...#.', '..##.', '.#.#.', '#####', '...#.', '...#.'], '5': ['#####', '#....', '####.', '....#', '#...#', '.###.'],
    '6': ['.###.', '#....', '####.', '#...#', '#...#', '.###.'], '7': ['#####', '....#', '...#.', '..#..', '.#...', '.#...'],
    '8': ['.###.', '#...#', '.###.', '#...#', '#...#', '.###.'], '9': ['.###.', '#...#', '#...#', '.####', '....#', '.###.'],
    'M': ['#...#', '##.##', '#.#.#', '#...#', '#...#', '#...#'], 'I': ['.###.', '..#..', '..#..', '..#..', '..#..', '.###.'],
    'S': ['.####', '#....', '.###.', '....#', '....#', '####.']}


LABEL_GLYPHS = {     # (the labels' letters, proportional: CRITICAL! and HIT(S), FF1's gold labels)
    'C': ['.###', '#...', '#...', '#...', '#...', '.###'], 'R': ['###.', '#..#', '###.', '#.#.', '#..#', '#..#'],
    'I': ['###', '.#.', '.#.', '.#.', '.#.', '###'], 'T': ['#####', '..#..', '..#..', '..#..', '..#..', '..#..'],
    'A': ['.##.', '#..#', '#..#', '####', '#..#', '#..#'], 'L': ['#...', '#...', '#...', '#...', '#...', '####'],
    '!': ['#', '#', '#', '#', '.', '#'], 'H': ['#..#', '#..#', '####', '#..#', '#..#', '#..#'],
    'S': ['.###', '#...', '.##.', '...#', '...#', '###.']}
LABELS = (('CRITICAL!', 6), ('HITS', 3), ('HIT', 3))


def label_tiles():
    """the labels' sprite tiles, each word pre-composed in its tiles (CRITICAL! 6, HITS 3, HIT 3): ink colour 2
    (the Color: gold; the plain Game Boy: white), a 1-pixel outline in colour 1, 1 pixel between letters"""
    out = b''
    for word, nt in LABELS:
        w = 8 * nt
        px = [[0] * w for _ in range(8)]
        ink, x = set(), 1
        for ch in word:
            g = LABEL_GLYPHS[ch]
            for r, row in enumerate(g):
                for c, v in enumerate(row):
                    if v == '#': ink.add((x + c, 1 + r))
            x += len(g[0]) + 1
        assert x <= w, word
        for (a, b) in ink:
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if 0 <= a + dx < w and 0 <= b + dy < 8: px[b + dy][a + dx] = 1
        for (a, b) in ink: px[b][a] = 2
        for k in range(nt):
            for row in px:
                seg = row[8 * k:8 * k + 8]
                out += bytes([sum(1 << (7 - i) for i in range(8) if seg[i] & 1),
                              sum(1 << (7 - i) for i in range(8) if seg[i] & 2)])
    return out


def pop_tiles():
    """the popping numbers' sprite tiles (13: 0-9, M, I, S): the letter in colour 3 at x 1-5, y 1-6, a
    1-pixel outline around it in colour 1 (Game Boy 2bpp)"""
    out = b''
    for ch in '0123456789MIS':
        g = POP_GLYPHS[ch]
        px = [[0] * 8 for _ in range(8)]
        ink = {(1 + c, 1 + r) for r, row in enumerate(g) for c, v in enumerate(row) if v == '#'}
        for (x, y) in ink:
            for dx in (-1, 0, 1):
                for dy in (-1, 0, 1):
                    if 0 <= x + dx < 8 and 0 <= y + dy < 8: px[y + dy][x + dx] = 1
        for (x, y) in ink: px[y][x] = 3
        for row in px:
            lo = sum(1 << (7 - x) for x in range(8) if row[x] & 1)
            hi = sum(1 << (7 - x) for x in range(8) if row[x] & 2)
            out += bytes([lo, hi])
    return out


def party_obj(rom):
    """the plain Game Boy's members' sprites (palettes $7E, $7F): OBP1, the re-coding of palette 0
    members to it and of stone members (2 bits per index), both by brightness rank inside each palette (darkest colour dark
    grey before: now light grey / white only, see ranks)"""
    b0 = rom.bank(0)
    def ranks(p):
        # (no dark grey: a small figure in dark grey on the black battlefield vanishes on an unlit
        # DMG screen; light grey and white, split at the largest brightness gap)
        cs = [b0[0x1700 + p], b0[0x1780 + p], b0[0x1800 + p]]
        ls = sorted(set(round(F.lum(c & 0x3F)) for c in cs), reverse=True)
        if len(ls) == 3:
            sh = [0, 0 if ls[0] - ls[1] < ls[1] - ls[2] else 1, 1]
        else:
            sh = {1: [1], 2: [0, 1]}[len(ls)]
        return [sh[ls.index(round(F.lum(c & 0x3F)))] for c in cs]
    r1, r0, rs = ranks(0x7F), ranks(0x7E), ranks(0x7D)
    obp = r1[0] << 2 | r1[1] << 4 | r1[2] << 6
    def remap(r):
        m = 0
        for i in (3, 2, 1):
            j = min((abs(r1[k] - r[i - 1]), k + 1) for k in range(3))[1]
            m = m << 2 | j
        return m << 2
    # stone (FF2's grey palette $7D for its kneeling statue): the same ranks with no white, so a
    # statue reads flat grey beside the others
    return bytes([obp, remap(r0), remap([max(1, x) for x in rs])])


def bx_bank(rom):
    b0, b9 = rom.bank(0), rom.bank(9)
    g = bytearray(b'\xff' * 0x4000)
    def put(a, d): g[a - 0x4000:a - 0x4000 + len(d)] = d
    put(BX['BX_PAL1'], b0[0x1700:0x1780])
    put(BX['BX_PAL2'], b0[0x1780:0x1800])
    put(BX['BX_PAL3'], b0[0x1800:0x1880])
    put(BX['BX_RGB'], F.nes_rgb555())
    put(BX['BX_SSH'], F.spr_shades())
    sh = bytearray()
    for bid in range(128):
        b = battle(rom, bid)
        sl = F.shade_levels(b['cols'][0] + b['cols'][1])
        for k in range(2):
            sh += bytes(F.SH2IDX[sl[c]] for c in b['cols'][k])
    put(BX['BX_SHADE'], sh)
    put(BX['BX_CANON'], canon(rom))
    put(BX['BX_PROB'], rom.bank(15)[0x05C8:0x0608])            # 0F/C5C8: the battle chances
    put(BX['BX_NG'], b0[0x0AC0:0x0B00] + b0[0x0F80:0x1100])     # new game: 00/8AC0-8AFF, 00/8F80-90FF
    put(BX['BX_POBJ'], party_obj(rom))
    put(BX['BX_POP'], pop_tiles() + label_tiles())
    b9 = rom.bank(9)                        # 09/9BC0: the status bubbles (7 x 4 tiles: two frames of two;
    put(BX['BX_BUB'], b''.join(F.nes2gb(b9[o:o + 16]) for o in range(0x1BC0, 0x1BC0 + 7 * 64, 16)))   # 0B/AF56 via fix:FBBA)
    put(BX['BX_CHR0'], b''.join(F.nes2gb(b9[o:o + 16]) for o in range(0x1C00, 0x1E00, 16)))
    put(BX['BX_CHR'], b''.join(F.nes2gb(b9[o:o + 16]) for o in range(0x1E00, 0x4000, 16)))
    return bytes(g)


FXG = dict(FXG_MAG=0x6000, FXG_WPN=0x7200, FXG_HIT=0x7480, FXG_SPR=0x74E0, FXG_CUR=0x75A0, FXG_EMP=0x75D0)


def fx_gfx(rom):
    """the attack animations' graphics as Game Boy tiles (0B/B071's, all in bank 09: fix:FBBA): per
    magic animation the 12 tiles its pointer gives (0B/B662), the weapon graphics 09/9800-9A7F (8
    tiles from type x 4: 0B/ABA9), the hits' 6 tiles (09/9320: 0B/B199), the 12 tiles the battle
    keeps at FF2's sprite $60 (09/9B00: fix:FBC3); placed at FXG_MAG ... - $6000"""
    b11, b = rom.bank(11), rom.bank(9)
    def tiles(a, n): return b''.join(F.nes2gb(b[a - 0x8000 + 16 * k:a - 0x8000 + 16 * k + 16]) for k in range(n))
    g = bytearray()
    for i in range(24):
        a = b11[0x3662 + 2 * i] | b11[0x3663 + 2 * i] << 8
        g += tiles(a, 12)
    g += b'\xff' * (FXG['FXG_WPN'] - 0x6000 - len(g))
    g += tiles(0x9800, 40)
    g += tiles(0x9320, 6)
    g += tiles(0x9B00, 12)
    # the monsters' death (0B/A970): the curtain strips' tiles (FF2's sprites $58-$5D: 09/9A80-9ADF)
    # as row masks (their pixels, either plane); the Emperor's seven passes (0B/AB18: 09/9AD0 back
    # to 9A80, then the byte before FF2's copy of them: none kept), each as the AND of the passes
    # so far, plane 0 rows then plane 1 rows
    assert len(g) == FXG['FXG_CUR'] - 0x6000
    for k in range(6):
        a = 0x1A80 + 16 * k
        g += bytes(b[a + r] | b[a + 8 + r] for r in range(8))
    g += b'\xff' * (FXG['FXG_EMP'] - 0x6000 - len(g))
    cm = [0xFF] * 16
    for p_ in range(7):
        m = list(b[0x1AD0 - 16 * p_:0x1AE0 - 16 * p_]) if p_ < 6 else [0] * 16
        cm = [x & y for x, y in zip(cm, m)]
        g += bytes(cm)
    assert len(g) <= 0x2000
    return bytes(g)


def bt_bank(enc, rom=None):
    import re
    def codes(s):
        out = bytearray()
        i = 0
        while i < len(s):
            m = re.match(r'\[([0-9A-F]{2})\]', s[i:])
            if m: out.append(int(m.group(1), 16)); i += 4; continue
            ch = s[i]; i += 1
            if ch == '\n': out.append(0x01)
            else: out.append(enc.get(ch, 0xFF))
        return bytes(out)
    g = bytearray(b'\xff' * 0x4000)
    p = BT['BT_STR']
    for key, f, n in (('BT_MSG', 'battle_msgs', 128), ('BT_MON', 'monsters', 128), ('BT_ATK', 'battle_magic', 128)):
        d = {e['id']: e['en'] for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', f + '.json')))}
        if key == 'BT_MSG':                 # Dispel's two parts are one line (bit 7 joins them, as
            t = d[0x5A]                     #   FF2's いなづま + バリアがきえた!!): "Lightning barrier
            if t.startswith('The '):        #   vanished!!"; its $55 is Death's barrier ("Death
                t = ' ' + t[4].lower() + t[5:]   #   blocked" reads twice blocked)
            d[0x5A] = t
            d[0x55] = d[0x43]
        base = BT[key]
        for i in range(n):
            s = codes(d.get(i, '').rstrip(' ')) + b'\x00'
            g[base - 0x4000 + 2 * i:base - 0x4000 + 2 * i + 2] = bytes([p & 0xFF, p >> 8])
            g[p - 0x4000:p - 0x4000 + len(s)] = s
            p += len(s)
    assert p <= BT['BT_NWIDE'], 'battle words: %d bytes' % (p - 0x4000)
    g[BT['BT_EMPTY'] - 0x4000] = 0          # (an empty string: what an id past a table's end reads)
    if rom is not None:                     # the names window's forms (cols 0-7: 48 pixels of the
        import gfx                          #   condensed letters): a name too wide on two lines,
        gl = gfx.glyphs(rom, enc)           #   split at a space or hyphenated, each line fitting
        def wid(t): return sum(((8 if gl[0x900 + 9 * c + 8] & 0x80 else gl[0x900 + 9 * c + 8]) + 1)
                               for c in [enc.get(ch, 0xFF) for ch in t])
        for c in range(256):                # the condensed letters' advances (a joined message
            w = gl[0x900 + 9 * c + 8]       #   measured, bs_fit), then the code of '!'
            g[BT['BT_WID'] - 0x4000 + c] = (8 if w & 0x80 else w) + 1
        g[BT['BT_WID'] - 0x4000 + 256] = enc['!']
        allnames = json.load(open(os.path.join(ROOT, 'script', 'ff2', 'names.json')))
        def rwid(t):                        # (the regular letters; an icon [nn] 9)
            ic = 9 if re.match(r'\[..\]', t) else 0
            t = re.sub(r'\[..\]', '', t)
            return ic + sum(((8 if gl[9 * c + 8] & 0x80 else gl[9 * c + 8]) + 1)
                            for c in [enc.get(ch, 0xFF) for ch in t]) - 1
        bits = bytearray(32)                # the Gear window's names (x 62-151): too wide in the
        for e in allnames:                  #   regular letters: condensed (bit per code)
            if 0 <= e['id'] < 256 and rwid(e['en']) > 89:
                bits[e['id'] >> 3] |= 1 << (e['id'] & 7)
        g[BT['BT_NWIDE'] - 0x4000:BT['BT_NWIDE'] - 0x4000 + 32] = bits
        names = {e['id']: e['en'].rstrip(' ') for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', 'monsters.json')))}
        q = 0x6E80
        NW = 41                             # (a line's room beside the count: cells 1-5, x 8-47, the
                                            #   count in cell 6 of its own; wid counts the last gap)
        for i in range(128):
            n = names.get(i, '')
            form = [n]
            if wid(n) > NW:
                cands = []
                for k in range(1, len(n)):
                    if n[k] == ' ': a, b = n[:k], n[k + 1:]
                    elif n[k - 1] != ' ' and n[k] != '-' and n[k - 1] != '-': a, b = n[:k] + '-', n[k:]
                    else: continue
                    if wid(a) <= NW and wid(b) <= NW:          # (a space first; else a break before
                        v = 'aeiouyAEIOUY'                       #   a consonant then a vowel)
                        good = n[k] == ' ' or (n[k] not in v and k + 1 < len(n) and n[k + 1] in v and k >= 2)
                        cands.append((0 if n[k] == ' ' else 1 if good else 2, abs(wid(a) - wid(b)), a, b))
                assert cands, n
                form = list(min(cands)[2:])
            blob = codes('\n'.join(form)) + b'\x00'
            g[BT['BT_MONW'] - 0x4000 + 2 * i:BT['BT_MONW'] - 0x4000 + 2 * i + 2] = bytes([q & 0xFF, q >> 8])
            g[BT['BT_MONN'] - 0x4000 + i] = len(form)
            g[q - 0x4000:q - 0x4000 + len(blob)] = blob
            q += len(blob)
        for i in range(128):                # one line each (more than four rows): the name cut with
            n = names.get(i, '')            #   '.' to fit beside the count (FF1's "Tyrannosa. 1")
            s = n
            if wid(n) > NW:
                s = n
                while s and wid(s.rstrip(' ') + '.') > NW: s = s[:-1]
                s = s.rstrip(' ') + '.'
            blob = codes(s) + b'\x00'
            g[BT['BT_MONS'] - 0x4000 + 2 * i:BT['BT_MONS'] - 0x4000 + 2 * i + 2] = bytes([q & 0xFF, q >> 8])
            g[q - 0x4000:q - 0x4000 + len(blob)] = blob
            q += len(blob)
        assert q <= BT['BT_MONS'], 'monster names: %X' % q
    if rom is not None:                     # the world sprites (02/9000-9AFF), the ferry (00/9580)
        b2, b0 = rom.bank(2), rom.bank(0)
        v = b''.join(F.nes2gb(b2[o:o + 16]) for o in range(0x1000, 0x1B00, 16))
        fy = b''.join(F.nes2gb(b0[o:o + 16]) for o in range(0x1580, 0x1780, 16))
        g[BT['BV_VEH'] - 0x4000:BT['BV_VEH'] - 0x4000 + len(v)] = v
        g[BT['BV_FERRY'] - 0x4000:BT['BV_FERRY'] - 0x4000 + len(fy)] = fy
    return bytes(g)


if __name__ == '__main__':
    rom = F.M.Rom(sys.argv[1])
    print('most monster tiles in a battle:', check_tiles(rom))
