"""Sonic Pocket Adventure -> Game Boy Color: build-time data for the player (Sonic).

Everything here is read from the owner's ROM when the build runs (tools/spa/rom.py); the ROM offsets
are those of Valley Bell's disassembly notes.

Sprites: on the NGPC a player frame is two sprite lists drawn over each other, part 1 in palette 0
(white, blue, black) and part 2 over it in palette 7 (skin, red, green): 8x8 tiles at any offset. The
GBC draws 8x16 sprites of 3 colours, 10 a line, so each frame is composed into one picture and cut
again into 8x16 cells on the grid that needs the fewest sprites per line; a cell whose colours fit one
of four OBJ palettes (the two parts' palettes and two mixed ones) is one sprite, any other is two (its
colours split between two palettes). Measured over all 133 frames: at most 7 sprites on a line.

Frame data (a directory bank SPR_BANK, then the tile banks):
  $4000 + 4 * id: tile bank (from SPR_BANK + 1), tile address (2), sprite count   (id 0-$84; 0 = none)
  $4300 + 2 * id: address of the frame's entries in this bank
  entries: dy (signed, from the object's position), dx (signed), OBJ palette (0-3); 3 bytes each
  tiles: 32 bytes a sprite (top tile, bottom tile), the frame's together (one DMA)

Animation scripts (PAniScr_*, the asXxx commands) are compiled into a small byte code (SCRIPT_*), and
the angled walking / running / rolling tables (Plr_AngledAni: 16 angles x 8 frames) are copied.
"""
import itertools
import struct
from collections import Counter

SPR_TILES = 0x00CB34          # Sprite Tile Data (NGPC tiles, 16 bytes)
PLR_SPRLIST = 0x1D35F4        # Player Sprite List: 8 bytes an id (Sonic part 1, part 2, Tails 1, 2)
PLR_PAL = 0x19C705            # PlrPal_AWater: palette ids (Sonic part 1, part 2, Tails ...)
ANGLED = 0x199386             # Plr_AngledAni: 6 pointers (rolling R/L, walking R/L, running R/L)
SINE = 0x091214               # SineVals: 320 signed words (sin, cos from +64)
ATAN = 0x0914B6               # the arc tangent table of sub_2915B7 (257 bytes)
COLLDEF = 0x1983AA            # CollisionData: 56 lines of 10 bytes
SPDASH = 0x1993BC
SUPBITS = 0x1E7FFA           # Boss6_SupBits: turning Super's palette pattern (2 bits a step, 3 the end)
SUPPALS = 0x1E8002           # SupRisePals: (palette for part 1, part 2) x 3: Sonic's, Super's two             # SpindashSpeed: 9 words
NFRAMES = 0x85

# the player's animation scripts the engine uses (ROM offsets of PAniScr_*)
SCRIPTS = {
    'waitstart': 0x198737, 'waiting': 0x1987F1, 'skid': 0x1988DD, 'bal2': 0x1989B3,
    'bal1': 0x1989EB, 'push': 0x198A1D, 'jump': 0x198B20, 'lookdn': 0x198B88,
    'spindash': 0x198BAA, 'lookup': 0x198BC6, 'dying': 0x198950, 'drown': 0x198956, 'bubble': 0x19895C,
    'hurt': 0x19893D, 'gafall': 0x198946, 'spring1': 0x198A68, 'spring2': 0x198A85, 'spring2l': 0x198AD1,
    'bosswalk': 0x198909, 'walkup': 0x198963, 'pipe': 0x1A0306, 'actclr': 0x198A3C, 'actneed': 0x198A58,
    'arwalk': 0x198C20, 'arrecoil': 0x198CB9, 'arlie': 0x198CBF, 'arstand': 0x198CC5,
    'arlook': 0x198CD1, 'arwalkk': 0x198CD7, 'arpunch': 0x198D1B,   # the Knuckles cutscene (Plr_AR*)
    'scpunch': 0x198A7F, 'scplane': 0x19876C,      # the scene before Sky Chase (Plr_SCPunched, Plr_SCFallToPln)
    'fan': 0x198BE8, 'grab': 0x198C0D,              # Aerobase's fans, its boxes (Plr_FanStart, Plr_GrabBox)
    'grab0': 0x198D4A, 'grab1': 0x198D50, 'grab2': 0x198D56, 'grab3': 0x198D5C, 'grab4': 0x198D62, 'grab5': 0x198D68,
                                                    # in Last Utopia's boss's hand (Plr_LUGrabbed)
    'corkr': 0x19A014, 'corkl': 0x19A0D5,        # PAniList_CorkR / L: 16 entries of 5 bytes
}

# composite colour codes: 1-3 part 1 (palette colours 1-3), 4-6 part 2
OBJ_PALS = [(1, 2, 3), (4, 5, 6), (1, 5, 3), (2, 3, 4)]   # (the third as palette $20, white red black: build.py pal_canon)


def s8(v):
    return v - 256 if v > 127 else v


def sprite_list(rom, o):
    """a Sprite Collection entry -> [(tile, x, y)]"""
    n = rom.u16(o)
    o += 2
    out = []
    while len(out) < n:
        t = rom.u16(o)
        if t == 0xFFFF:
            c, t0 = rom.u16(o + 2), rom.u16(o + 4)
            x, y = s8(rom.b[o + 6]), s8(rom.b[o + 7])
            out += [(t0 + k, x, y + 8 * k) for k in range(c)]
            o += 8
        else:
            out.append((t, s8(rom.b[o + 2]), s8(rom.b[o + 3])))
            o += 4
    return out


def frame_pixels(rom, fid):
    """{(x, y): colour code 1-6} of player frame fid (part 2 over part 1)"""
    e = PLR_SPRLIST + 8 * fid
    a, b = rom.u16(e), rom.u16(e + 2)
    px = {}
    for o, base in ((a, 1), (b, 4)):
        if not o:
            continue
        for t, x, y in sprite_list(rom, o):
            tp = rom.tile_px(rom.b[SPR_TILES + 16 * t:SPR_TILES + 16 * t + 16])
            for yy in range(8):
                for xx in range(8):
                    if tp[yy][xx]:
                        px[(x + xx, y + yy)] = base + tp[yy][xx] - 1
    return px


def _cells(px, ox, oy):
    d = {}
    for (x, y), c in px.items():
        d.setdefault(((x - ox) // 8, (y - oy) // 16), set()).add(c)
    return d


def _split(s):
    """the OBJ palettes drawing colour set s: one, or two"""
    for i, p in enumerate(OBJ_PALS):
        if s <= set(p):
            return [i]
    for i, j in itertools.combinations(range(len(OBJ_PALS)), 2):
        if s <= set(OBJ_PALS[i]) | set(OBJ_PALS[j]):
            return [i, j]
    raise ValueError(s)


def frame_sprites(px):
    """[(dy, dx, palette, 16 rows of 8 colour indices 0-3)] for one frame"""
    if not px:
        return []
    best = None
    for ox in range(8):
        for oy in range(16):
            d = _cells(px, ox, oy)
            lines, n = Counter(), 0
            for (cx, cy), s in d.items():
                k = len(_split(s))
                n += k
                lines[cy] += k
            v = (max(lines.values()), n, oy, ox)
            if best is None or v < best[0]:
                best = (v, ox, oy, d)
    _, ox, oy, d = best
    out = []
    for (cx, cy), s in sorted(d.items(), key=lambda t: (t[0][1], t[0][0])):
        pals = _split(s)
        x0, y0 = cx * 8 + ox, cy * 16 + oy
        for k, p in enumerate(pals):
            rows = []
            for y in range(16):
                row = []
                for x in range(8):
                    c = px.get((x0 + x, y0 + y), 0)
                    if c and c in OBJ_PALS[p] and (k == 0 or c not in OBJ_PALS[pals[0]]):
                        row.append(OBJ_PALS[p].index(c) + 1)
                    else:
                        row.append(0)
                rows.append(row)
            out.append((y0, x0, p, rows))
    return out


def gb_rows(rows):
    out = bytearray()
    for row in rows:
        lo = hi = 0
        for x, v in enumerate(row):
            lo |= (v & 1) << (7 - x)
            hi |= (v >> 1) << (7 - x)
        out += bytes([lo, hi])
    return out


def sprite_banks(rom, sup=None, extra=None):
    """[16 KB banks]: the directory / entries bank (see the module notes), then the tile banks
    (the directory's tile bank number counts from the first of them); the largest frame's sprite count;
    and Super Sonic's tile banks (sup: {frame: pixels}, supsheet.match; frames without one keep Sonic's
    picture). Directory $4000 + 4 id (Super's: $4400 + 4 id, its tile bank number the Super bank's index:
    build.py makes it the bank's), the entries' pointers $4800 + 2 id ($4A00: Super's), entries from $4C00."""
    dirb = bytearray(0x4000)
    ent_at = 0xC00
    most = 0
    out = []
    nfr = max([NFRAMES] + [f + 1 for k in (extra or {}) for f in extra[k]])
    for kind in (0, 1):                      # (both sets as long: an extra frame of one set is empty in the other)
        tiles = [bytearray()]
        ex = (extra or {}).get(kind, {})
        for fid in range(nfr):
            px = frame_pixels(rom, fid) if fid < NFRAMES else {}
            if kind and sup and fid in sup:
                px = sup[fid]
            if fid in ex:                    # (supsheet.extras: frames past the ROM's, $85 on)
                px = ex[fid]
            sp = frame_sprites(px)
            most = max(most, len(sp))
            if len(tiles[-1]) + 32 * len(sp) > 0x4000:
                tiles.append(bytearray())
            a = 0x4000 + len(tiles[-1])
            d = 0x400 * kind + 4 * fid
            dirb[d:d + 4] = bytes([len(tiles) - 1, a & 255, a >> 8, len(sp)])
            e = 0x4000 + ent_at
            d = 0x800 + 0x200 * kind + 2 * fid
            dirb[d:d + 2] = bytes([e & 255, e >> 8])
            for dy, dx, p, rows in sp:
                dirb[ent_at:ent_at + 3] = bytes([dy & 255, dx & 255, p])
                ent_at += 3
                tiles[-1] += gb_rows(rows)
        out.append(tiles)
    assert ent_at <= 0x4000 and fid * 4 < 0x400 and fid * 2 < 0x200
    assert most <= 16, 'a frame of %d sprites: VRAM bank 1 tiles 0-31 (ospr.s)' % most
    return [dirb] + out[0], most, out[1]


def obj_palettes(rom, ids=None):
    """the 4 OBJ palettes (12-bit colours, 3 each) from Sonic's two NGPC palettes (or the two ids given)"""
    if ids is None:
        ids = rom.u16(PLR_PAL), rom.u16(PLR_PAL + 2)
    p1, p2 = rom.palette(ids[0]), rom.palette(ids[1])
    col = {1: p1[0], 2: p1[1], 3: p1[2], 4: p2[0], 5: p2[1], 6: p2[2]}
    return [[col[c] for c in p] for p in OBJ_PALS]


# ---- animation scripts -> byte code:
#   01 lo hi   sprite (player sprite id | flags << 8, flags bits 6-7 mirror)
#   02 n       wait n frames (0: for ever)
#   03 o v     byte v to player RAM + o
#   04 o lo hi word to player RAM + o
#   05 lo hi   continue at script offset (from the script area's start)
#   00         end
def compile_scripts(rom):
    code = bytearray()
    at = {}                                  # ROM offset of a command -> code offset
    fix = []
    starts = {}
    todo = list(SCRIPTS.items())
    for name, o in todo:
        starts[name] = o
    pend = [o for _, o in todo]
    done = set()
    while pend:
        o = pend.pop(0)
        if o in done:
            continue
        while True:
            if o in at:                     # ran into compiled code: jump there
                code += b'\x05\0\0'
                fix.append((len(code) - 2, o))
                break
            at[o] = len(code)
            done.add(o)
            op = rom.b[o]
            if op == 0x00:
                code += b'\x00'
                break
            if op == 0x0C:
                code += bytes([1]) + struct.pack('<H', rom.u16(o + 2) | (rom.b[o + 1] & 0xC0) << 8)
                o += 4
            elif op == 0x03:
                code += bytes([2, rom.b[o + 1]])
                if rom.b[o + 1] == 0:
                    break
                o += 2
            elif op == 0x05:
                code += bytes([3, rom.b[o + 1], rom.b[o + 2]])
                o += 3
            elif op == 0x06:
                code += bytes([4, rom.b[o + 1], rom.b[o + 2], rom.b[o + 3]])
                o += 4
            elif op == 0x0A:                # cond jump: [PL + o] op value
                t = (rom.u32(o + 4) & 0xFFFFFF) - 0x200000
                code += bytes([6, rom.b[o + 1], rom.b[o + 2], rom.b[o + 3]]) + b'\0\0'
                fix.append((len(code) - 2, t))
                pend.append(t)
                o += 7
            elif op == 0x02:
                t = (rom.u32(o + 1) & 0xFFFFFF) - 0x200000
                code += b'\x05\0\0'
                fix.append((len(code) - 2, t))
                pend.append(t)
                break
            else:
                raise ValueError('animation script command %02X at %06X' % (op, o))
    for p, t in fix:
        code[p:p + 2] = struct.pack('<H', at[t])
    return code, {n: at[o] for n, o in starts.items()}


def angled_tables(rom):
    """Plr_AngledAni: 6 tables of 16 angles x 8 frames (words), in order"""
    out = bytearray()
    for k in range(6):
        o = rom.u32(ANGLED + 4 * k) - 0x200000
        out += rom.b[o:o + 256]
    return out


def sine_table(rom):
    return rom.b[SINE:SINE + 640]


def atan_table(rom):
    return rom.b[ATAN:ATAN + 257]


def coll_lines(rom):
    """the 16 KB line bank: line n at $4000 + 256 n: angle (horizontal checks), angle (vertical),
    64 bytes for the horizontal scans (BGCollChk1/2), 64 for the vertical ones (BGCollChk3/4)"""
    bank = bytearray(0x4000)
    for n in range(56):
        o = COLLDEF + 10 * n
        a = rom.u32(o + 2) - 0x200000
        b = rom.u32(o + 6) - 0x200000
        bank[256 * n:256 * n + 2] = rom.b[o:o + 2]
        bank[256 * n + 2:256 * n + 66] = rom.b[a:a + 64]
        bank[256 * n + 66:256 * n + 130] = rom.b[b:b + 64]
    return bank


# ---- the sprite collection (every sprite of the game, for the objects): each sprite composed from
# its tiles (one palette: colours 1-3) and cut into 8x16 cells on the grid needing the fewest.
# Banks (from COLL_BANK): bank 0 = the directory: $4000 + 2 n: the sprites' collection offsets,
# sorted (n < NCOLL; for a binary search); $5000 + 4 n: bank (from COLL_BANK + 1), address (2),
# cell count; each sprite's data: its cells' dy, dx (signed), then their tiles (32 bytes each).
SPR_COLL = 0x000296
SPR_COLL_END = 0x00CB34


def collection_offsets(rom):
    o, out = SPR_COLL, []
    while o < SPR_COLL_END:
        out.append(o)
        cnt = rom.u16(o)
        p, k = o + 2, 0
        while k < cnt:
            if rom.u16(p) == 0xFFFF:
                k += rom.u16(p + 2)
                p += 8
            else:
                k += 1
                p += 4
        o = p
    return out


def sprite_px(rom, o):
    """{(x, y): colour index} of the collection sprite at o"""
    px = {}
    for t, x, y in sprite_list(rom, o):
        tp = rom.tile_px(rom.b[SPR_TILES + 16 * t:SPR_TILES + 16 * t + 16])
        for yy in range(8):
            for xx in range(8):
                if tp[yy][xx]:
                    px[(x + xx, y + yy)] = tp[yy][xx]
    return px


# sprites cut row by row (cut_cells free): TIME OVER (Spr_02CD_465C: 11 cells on the grid, 10 so, which a line shows)
FREE_CUT = {0x465C}


def sprite_cells(rom, o):
    """[(dy, dx, 16 rows of 8 indices)] of the collection sprite at o"""
    return cut_cells(sprite_px(rom, o), o in FREE_CUT)


def cut_cells(px, free_cut=False):
    """the pixels {(x, y): index} cut into 8 x 16 cells: on one grid (the fewest cells, then the fewest on a line);
    with free_cut, when that gives fewer cells and no more on a line, each 16-line row's cells placed on its own
    pixels (from its leftmost column, the next cell at the next column not covered: a word's gap need not cost a
    cell). (Not for every sprite: a different cut moves the frame cache's loads, and a heavy step can lag.)"""
    if not px:
        return []
    best = None
    for ox in range(8):
        for oy in range(16):
            d = {}
            for (x, y) in px:
                d.setdefault(((x - ox) // 8, (y - oy) // 16), 0)
            lines = Counter(cy for (cx, cy) in d)
            v = (len(d), max(lines.values()), oy, ox)
            if best is None or v < best[0]:
                best = (v, ox, oy, d)
    _, ox, oy, d = best
    places = [(cy * 16 + oy, cx * 8 + ox) for (cx, cy) in sorted(d, key=lambda t: (t[1], t[0]))]
    free = None
    for fy in range(16):
        rows = {}
        for (x, y) in px:
            rows.setdefault((y - fy) // 16, set()).add(x)
        cells = []
        for cy in sorted(rows):
            xs, i = sorted(rows[cy]), 0
            while i < len(xs):
                cells.append((cy * 16 + fy, xs[i]))
                x0 = xs[i]
                while i < len(xs) and xs[i] < x0 + 8:
                    i += 1
        v = (len(cells), max(Counter(y for y, _ in cells).values()), fy)
        if free is None or v < free[0]:
            free = (v, cells)
    if free_cut and free[0][0] < len(places) and free[0][1] <= best[0][1]:
        places = free[1]
    out = []
    for y0, x0 in places:
        rows = [[px.get((x0 + x, y0 + y), 0) for x in range(8)] for y in range(16)]
        out.append((y0, x0, rows))
    return out


# sprites made here, after the collection's own (keys after its last offset, so ospr.s coll_find finds them):
# GAME OVER (Spr_02CC_4602, game.c Game_InitOvrTxt) is 11 cells on one line, one more than the Color shows, so it is
# drawn as its two words, which objs.s sp_ovf then takes in turn (bgc.s dth_spr)
GAME_OVER = 0x4602


def synth_sprites(rom):
    """[(key, cells)]: GAME and OVER of GAME OVER (split at the widest gap between its pixel columns)"""
    import boss
    last = collection_offsets(rom)[-1]
    px = sprite_px(rom, GAME_OVER)
    xs = sorted({x for x, _ in px})
    gap = max(range(1, len(xs)), key=lambda i: xs[i] - xs[i - 1])
    split = xs[gap]
    return [(last + 2, cut_cells({k: v for k, v in px.items() if k[0] < split}, True)),
            (last + 4, cut_cells({k: v for k, v in px.items() if k[0] >= split}, True))] + [
                (last + 6 + 2 * i, cut_cells(px)) for i, (_, _, px) in enumerate(boss6_masked(rom))] + [
                    (k, cut_cells(px)) for k, px in zip(hud_keys(rom), hud_px(rom))] + [
                        (k, cut_cells(px)) for k, px in zip(b2_keys(rom), boss.b2_sprites(rom))]


def b2_keys(rom):
    return [hud_keys(rom)[-1] + 2 * (i + 1) for i in range(5)]


# the trials' HUD (objs.s hud_*): the time's two ':' as one sprite (the HUD's ten places: no eleventh), white and red;
# OK! (Spr_002C_03D6) in three pieces for the ring digits' places
HUD_COLON, HUD_COLR, HUD_OK, HUD_RING = 0x02D2, 0x03D0, 0x03D6, 0x28FC


def hud_keys(rom):
    k = collection_offsets(rom)[-1] + 6 + 2 * len(boss6_masked(rom))
    return [k + 2 * i for i in range(9)]


def hud_px(rom):
    out = []
    for s in (HUD_COLON, HUD_COLR):
        px = sprite_px(rom, s)
        out.append({(x + d, y): v for (x, y), v in px.items() for d in (0, 24)})
    ok = sprite_px(rom, HUD_OK)
    out += [{(x - 8 - 8 * k, y): v for (x, y), v in ok.items() if (x - 1) // 8 == k} for k in range(3)]
    # the ring icon's 4 frames in the colours of Sonic's fourth palette (3 its gold, 2 black): the HUD without a palette
    # of its own (objs.s hud_run)
    return out + [{p: (0, 3, 3, 2)[v] for p, v in sprite_px(rom, HUD_RING + 6 * f).items()} for f in range(4)]


# Last Utopia's boss (boss.py Utopia): the sprites that go with it lie behind its tile map on the NGPC (their priority
# is below scroll plane 1's), but the Color can only put a sprite behind all of a cell's colours 1-3, the sky's too.
# They keep their place on it, so their pixels under the map are left out here (utopia.s k6_mask): its face and
# laugh, the pieces seen as it turns (picture 1-6), the Chaos Emerald on its dish (its place by the picture:
# Boss6_EmrOfs; r: turned the other way than the map)
B6_FACE = (0xA228, 0xA23A, 0xA6EC, 0xA426, 0xA6FE, 0xA59A, 0xA71E, 0xA5D2, 0xA734, 0xA5F0, 0xA73A, 0xA60E,
           0xA710, 0xA5B8, 0xA750, 0xA62C, 0xA76A, 0xA64E)
B6_TURN = {1: (0xA3FA, 0xA3CE), 2: (0xA3E8, 0xA3B0), 3: (0xA228, 0xA23A), 4: (0xA444, 0xA40C),
           6: (0xA444, 0xA40C)}
B6_EMR, B6_EMROFS = 0x77B4, 0x1A54C6


def boss6_masked(rom):
    """[(picture x 2 + r, the sprite, its pixels left)]"""
    import boss
    b = boss.Boss(rom, 6)
    W, out = b.w * 8, []

    def cut(spr, pic, ex=0, ey=0, flip=False):
        im = b.image(flip, frame=pic)
        ax = W - b.ax if flip else b.ax
        px = sprite_px(rom, spr)
        left = {(x, y): v for (x, y), v in px.items()
                if not (0 <= ex + x + ax < W and 0 <= b.cy - ey + y < b.h * 8 and im[b.cy - ey + y][ex + x + ax])}
        if len(left) < len(px):
            out.append((2 * pic + flip, spr, left))
    for pic, l in [(0, B6_FACE)] + sorted(B6_TURN.items()):
        for spr in l:
            cut(spr, pic)
    for pic in range(7):
        ex, ey = rom.b[B6_EMROFS + 2 * pic], rom.b[B6_EMROFS + 2 * pic + 1]
        ex -= 256 * (ex > 127)
        cut(B6_EMR, pic, ex, ey)
        cut(B6_EMR, pic, -ex, ey, True)
    return out


def boss6_masks(rom):
    """utopia.s k6_mask's lists: for picture x 2 + r (14) its list's place from the table's start (a word); a list:
    its length, then the sprite and the one to show instead"""
    last = collection_offsets(rom)[-1]
    ls = {k: [] for k in range(14)}
    for i, (k, spr, _) in enumerate(boss6_masked(rom)):
        ls[k].append(struct.pack('<HH', spr, last + 6 + 2 * i))
    out = bytearray(28)
    for k in ls:
        out[2 * k:2 * k + 2] = struct.pack('<H', len(out))
        out += bytes([len(ls[k])]) + b''.join(ls[k])
    return bytes(out)


# the special stage's message letters and clear signs (SSMsg_AddLtrs' tables, AniScr_3D455F / 3D4563): drawn in
# palette $90 (white, black, black); here their colour 2 is made 3, so that they share the checkpoint sign's
# palette $7D (white, orange, black: colour 2 only in its flag) in one Color palette (ss2.s ssm_*)
SS_MSG_TABS = (0x3D3D9C, 0x3D3DDC, 0x3D3E37) + tuple(0x3D3E92 + 10 * k for k in range(10)) + (0x3D3F1E, 0x3D3F28)
SS_CLR_SCRIPTS = (0x3D455F, 0x3D4563)


def ss_msg_script(rom, a):
    """the sprite of a message letter's script (one 01 command that stays)"""
    o = a - 0x200000
    assert rom.b[o] == 1 and rom.b[o + 1] == 0, hex(a)
    return rom.u16(o + 2)


def ss_msg_tables(rom):
    """[[(kind, angle, y, x, sprite)]] of the message tables in SS_MSG_TABS' order"""
    out = []
    for a in SS_MSG_TABS:
        o, t = a - 0x200000, []
        while rom.b[o] != 0xFF:
            kind, ang = rom.b[o], rom.b[o + 1]
            y, x = struct.unpack_from('<hh', rom.b, o + 2)
            t.append((kind, ang, y, x, ss_msg_script(rom, rom.u32(o + 6) & 0xFFFFFF)))
            o += 9
        out.append(t)
    return out


def ss_msg_sprites(rom):
    return {e[4] for t in ss_msg_tables(rom) for e in t} | {ss_msg_script(rom, a) for a in SS_CLR_SCRIPTS}


def collection_banks(rom):
    recol = ss_msg_sprites(rom)
    syn = synth_sprites(rom)
    offs = collection_offsets(rom) + [k for k, _ in syn]
    dirb = bytearray(0x4000)
    assert len(offs) <= 0x800
    data = [bytearray()]
    for n, o in enumerate(offs):
        dirb[2 * n:2 * n + 2] = struct.pack('<H', o)
        cells = dict(syn)[o] if o in dict(syn) else sprite_cells(rom, o)
        if o in recol:
            cells = [(dy, dx, [[3 if v == 2 else v for v in r] for r in rows]) for dy, dx, rows in cells]
        blob = bytearray()
        for dy, dx, rows in cells:
            blob += bytes([dy & 255, dx & 255])
        pad = (-(len(data[-1]) + len(blob))) % 16        # (tiles 16-byte aligned for the DMA)
        size = len(blob) + pad + 32 * len(cells)
        if len(data[-1]) + size > 0x4000:
            data.append(bytearray())
            pad = (-len(blob)) % 16
        a = 0x4000 + len(data[-1])
        dirb[0x1000 + 4 * n:0x1004 + 4 * n] = bytes([len(data) - 1, a & 255, a >> 8, len(cells)])
        data[-1] += blob + bytes(pad)
        for dy, dx, rows in cells:
            data[-1] += gb_rows(rows)
    return [dirb] + data, len(offs)
