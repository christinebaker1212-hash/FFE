"""Sonic Pocket Adventure (GBC port): the special stage's results screen (SSRes_*), worked out at build time from the
owner's ROM.

The NGPC draws it on scroll plane 1 over a white backdrop (SpcStg_ResPals: line 48 palette $27), its rows slid in by
scroll bands (SetScrlBands: a timer interrupt sets plane 1's X for each band of lines; SlideBands_In moves each
band's X to 0 after its delay). Plane 1 is 32 cells wide as the Color's BG map, so the port writes the same map
entries at the same steps and sets SCX for each band in line interrupts (src/ssr.s): the slide, its wrap-around
included, comes out as on the NGPC.

- tiles: TDat_250462 (CopyTileBlk at tile 0: the pictures) and the font letters SSRes_Fonts loads (LoadFontTiles:
  codes $11F-$131, $140-$141, '+', the digits, A-Z; a font code's tile at FONT + 16 x code, as results.py);
- the pictures: SONIC GOT A (TMap_256D4E), CHAOS EMERALD! (TMap_256DA0), SPECIAL STAGE (TMap_256DFE), copied by
  CopyTileMap (a column offset into the block, a column count, 3 rows);
- the label rows SSRes_Text1-3 (PrintText: control 05 two-byte characters, 07 the tile flags' high byte), CONTINUE
  +1 (aContinue1), the digits (PrintBCDNum: 8 places, leading zeros as spaces), the emerald (DrawLargeNumber:
  font letters $130, $131 over $140, $141, palette 16 - n for emerald n);
- the palettes: SSRes_PalLst (plane-1 lines 5-15) and the black fade's 16 levels (FadeOutToBlack: each level takes
  1 from R, G and B).

The Color's 8 BG palettes take the NGPC's lines 5-12 (bars, numbers, the title's two greens, the labels, emeralds
0-2); emeralds 3-5 (lines 13-15) are sprites (OBJ palettes 0-2) moved with their band: six emeralds as sprites
would be 12 on a line."""
import struct

ROM_BASE = 0x200000
TDAT = 0x250462 - ROM_BASE              # TDat_250462: the pictures' tiles
FONTS = 0x3D42D2 - ROM_BASE             # SSRes_Fonts: the font codes LoadFontTiles loads
FONT = 0x03F5CA                         # the font's tiles (code n at FONT + 16 n: results.py)
PALS = 0x3D42B6 - ROM_BASE              # SSRes_PalLst
PICS = (0x256D4E - ROM_BASE, 0x256DA0 - ROM_BASE, 0x256DFE - ROM_BASE)     # TMap_256D4E, _256DA0, _256DFE
TEXTS = (0x3D4304 - ROM_BASE, 0x3D4324 - ROM_BASE, 0x3D4344 - ROM_BASE)    # SSRes_Text1-3
TEXT_AT = (0x92C2, 0x9302, 0x9382)      # (SSRes_Slide: their places)
CONT = 0x3D4364 - ROM_BASE              # aContinue1, at $9408 with flags $0C
BANDS = (0x3D4397 - ROM_BASE, 0x3D437E - ROM_BASE)      # SSRes_BandsIn (not cleared), SSRes_BandsOut (cleared)
BACK = 0x27                             # the backdrop's palette (SpcStg_ResPals: line 48)
SLOT = {5: 0, 6: 1, 7: 2, 8: 3, 9: 4, 10: 5, 11: 6, 12: 7}      # NGPC plane-1 palette -> Color BG palette
OBJ_SLOT = {13: 0, 14: 1, 15: 2}        # (emeralds 3-5: sprites)
SCY = 4                                 # (the NGPC's 152 lines: 4 to 147 shown; nothing is drawn outside them)


def rgb555(c12):
    r, g, b = c12 & 15, (c12 >> 4) & 15, (c12 >> 8) & 15
    f = lambda v: v * 2 + (v >> 3)
    return f(r) | f(g) << 5 | f(b) << 10


def gbc_tile(px):
    out = bytearray()
    for row in px:
        lo = hi = 0
        for x, v in enumerate(row):
            lo |= (v & 1) << (7 - x)
            hi |= (v >> 1 & 1) << (7 - x)
        out += bytes([lo, hi])
    return bytes(out)


def font_codes(rom):
    """the codes LoadFontTiles loads from SSRes_Fonts (FFF1: the digits from '0', FFF2: A-Z, FFF0: the end)"""
    o, out = FONTS, []
    while True:
        v = rom.u16(o)
        o += 2
        if v == 0xFFF0:
            return out
        if v == 0xFFF1:
            out += list(range(0x30, 0x3A))
        elif v == 0xFFF2:
            out += list(range(0x41, 0x5B))
        else:
            assert v < 0x220, hex(v)
            out.append(v)


def text_cells(rom, o, flags):
    """PrintText's cells: [(font code or None for a space, tile flags' high byte)] from o (one-byte characters
    to start with; 04 one-byte, 05 two-byte, 07 the flags; 00 (or 00 00) the end)"""
    out, two = [], False
    while True:
        c = rom.u8(o)
        o += 1
        if two:
            c |= rom.u8(o) << 8
            o += 1
        if c == 0:
            return out
        if c < 0x10:
            if c == 4:
                two = False
            elif c == 5:
                two = True
            elif c == 7:
                flags = rom.u8(o)
                o += 1
            else:
                raise ValueError('text control %d' % c)
            continue
        out.append((c, flags))


def bands(rom, o):
    """(the first band's GBC line, [delay, speed, X, lines] x 6) (SetScrlBands; the timer's first interrupt at the end
    of NGPC line first - 1: results.py band_of)"""
    first = rom.u8(o)
    out = []
    o += 1
    while True:
        d, s, x, n = rom.b[o:o + 4]
        out.append([d, s, x, n])
        o += 4
        if n == 0xFF:
            break
    assert len(out) == 6
    return first - 1 - SCY, out


def in_range(x, lo, n):
    """SSRes_InRange: lo <= x < lo + n"""
    return x >= lo and x - lo < n


def band_data(rom, o, cleared):
    """the bands' first X (6), the line interrupts' LYC (the line before each band's first: 6), the slide's step count
    and each step's X (6) and draws (bit 0: the title whole (Pic3 / Pic1), 1: Pic2 whole, 2-4: the ring bonus, the
    clear bonus, the score: SSRes_Slide's ranges after SlideBands_In)"""
    line, bs = bands(rom, o)
    out = bytes(b[2] for b in bs)
    lyc, y = [], line
    for b in bs:
        assert 1 <= y <= 143, y
        lyc.append(y - 1)
        y += b[3]
    out += bytes(lyc)
    bs = [list(b) for b in bs]
    steps = []
    while True:
        moved = False
        for b in bs:                        # (SlideBands_In)
            if b[0]:
                b[0] -= 1
                moved = True
            elif b[2]:
                s = b[1]
                x = (b[2] + s) & 255
                if s >= 128:
                    if x >= s:
                        x = 0
                elif x < s:
                    x = 0
                b[2] = x
                moved = True
        x = [b[2] for b in bs]
        f = 0
        if not cleared:
            f |= 1 if in_range(x[0], 0x50, 0x0F) else 0
        else:
            f |= 1 if in_range(x[0], 0x50, 0x0E) else 0
            f |= 2 if in_range(x[1], 0xB0, 0x0F) else 0
        for i, bit in ((3, 4), (4, 8), (5, 16)):
            f |= bit if in_range(x[i], 0xB7, 0x0F) else 0
        steps.append(bytes(x) + bytes([f]))
        if not moved:
            break
    assert len(steps) < 256
    return out + bytes([len(steps)]) + b''.join(steps)


def build(rom):
    """-> (data for the code's bank: dict name -> bytes, in order; the tiles and the fade's palettes for a bank of
    their own)"""
    tiles = [gbc_tile([[0] * 8] * 8)]                       # (0: the empty cell)
    tdat = rom.tile_data(TDAT)
    ngp = {}                                                # NGPC tile -> Color tile
    for i, t in enumerate(tdat):
        ngp[i] = len(tiles)
        tiles.append(gbc_tile(t))
    font = {}
    for c in font_codes(rom):
        font[c] = len(tiles)
        tiles.append(gbc_tile(rom.tile_px(rom.b[FONT + 16 * c:FONT + 16 * c + 16])))
    emr_spr = len(tiles) + (len(tiles) & 1)                 # (the emerald as two 8 x 16 sprites: even tiles)
    tiles += [tiles[0]] * (emr_spr - len(tiles))
    tiles += [tiles[font[0x130]], tiles[font[0x140]], tiles[font[0x131]], tiles[font[0x141]]]
    assert len(tiles) <= 256, len(tiles)

    def attr(flags):                                        # (the tile flags' high byte: palette, flips)
        p = (flags >> 1) & 15
        return SLOT[p] | (0x20 if flags & 0x80 else 0) | (0x40 if flags & 0x40 else 0)

    d = {}
    for k, o in enumerate(PICS):
        w, h = rom.u8(o), rom.u8(o + 1)
        b = bytearray([w, h])
        for i in range(w * h):
            e = rom.u16(o + 4 + 2 * i)
            b += bytes([ngp[e & 0x1FF], attr(e >> 8)])
        d['pic%d' % (k + 1)] = bytes(b)
    lab = bytearray()
    for o, at in zip(TEXTS, TEXT_AT):
        cells = text_cells(rom, o, 0x12)
        lab += struct.pack('<HB', 0x9800 + (at - 0x9000) // 2, len(cells))     # (the Color's map address)
        for c, f in cells:
            lab += bytes([font[c], attr(f)])
    d['labels'] = bytes(lab)
    cont = text_cells(rom, CONT, 0x0C)
    assert len(cont) == 12
    d['cont'] = b''.join(bytes([font[c] if c != 0x20 else 0, attr(f) if c != 0x20 else 0]) for c, f in cont)
    d['digits'] = bytes(font[0x30 + i] for i in range(10)) + bytes([attr(0x0C)])
    d['emr'] = bytes([font[0x130], font[0x131], font[0x140], font[0x141], emr_spr])
    for k, o in enumerate(BANDS):
        d['bands%d' % k] = band_data(rom, o, k)
    # palettes: 8 BG (colour 0 the backdrop), 3 OBJ; the fade's 16 levels (15 the colours, 0 black)
    lines = {ln - 16: rom.palette(pid) for ln, pid in rom.pal_list(PALS)}
    back = rom.palette(BACK)[0]
    sets = []
    for lvl in range(16):
        dk = 15 - lvl
        f = lambda c: rgb555(max(0, (c & 15) - dk) | max(0, ((c >> 4) & 15) - dk) << 4 | max(0, ((c >> 8) & 15) - dk) << 8)
        b = bytearray()
        for p in sorted(SLOT, key=SLOT.get):
            for c in [back] + list(lines[p]):
                b += struct.pack('<H', f(c))
        for p in sorted(OBJ_SLOT, key=OBJ_SLOT.get):
            for c in [0] + list(lines[p]):
                b += struct.pack('<H', f(c))
        sets.append(bytes(b))
    return d, b''.join(tiles), len(tiles), b''.join(sets)
