"""Sonic Pocket Adventure (GBC port), build time: the panel screens over the moving checkerboard (the Trial Room's and
the data's initializing): their pictures from the owner's ROM (DataRst_*, YesNo_*, TimeTr_BGScroll)."""
import struct
from collections import Counter

import screens
import sonic
from screens import Composer, tmap, rgb555

CHK_MAP = 0x075290                          # TMap_275290: the checkerboard's reds along its diagonal
RST_TILES, RST_PALS = 0x074652, 0x1DD77C    # TDat_274652, DataRst_PalLst
RST_ASK, RST_DONE = 0x074BB4, 0x074FF4      # (English) the question's panel, the answer's
FONT = 0x03F5CA                             # the font's tiles, by character code


def text(c, s, cx, cy, line=16):
    """a text (PrintText) into plane 1 at a cell"""
    pal = c.lines[line]
    for i, ch in enumerate(s):
        t = c.rom.tile_px(c.rom.b[FONT + 16 * ord(ch):FONT + 16 * ord(ch) + 16])
        for y in range(8):
            for x in range(8):
                v = t[y][x]
                c.p1[8 * cy + y][8 * (cx + i) + x] = pal[v - 1] if v else pal[1]      # (LoadFontTiles' $FFF9)


def checker(rom):
    """[phase 0-95][y][x]: the checkerboard's shade (0 black, else the red's 12-bit colour) as the plane moves
    (SetCameraMove $A0, $A0 from (0, -96); back at 96)"""
    c = Composer(rom)
    c.load_tiles(RST_TILES)
    c.load_pals(RST_PALS)
    m = tmap(rom, CHK_MAP)
    t = {}
    for e in {e for r in m for e in r}:
        p = c.lines.get(32 + (e >> 9 & 15))
        px = c.tiles[e & 0x1FF]
        t[e] = [[p[px[7 - y if e & 0x4000 else y][7 - x if e & 0x8000 else x] - 1] if
                 px[7 - y if e & 0x4000 else y][7 - x if e & 0x8000 else x] else 0 for x in range(8)] for y in range(8)]
    full = [[t[m[y >> 3][x >> 3]][y & 7][x & 7] for x in range(256)] for y in range(256)]
    return lambda p, x, y: full[(y - 96 + p) & 255][(x + p) & 255]


def ask_canvas(rom, title='RESET DATA ?'):
    c = Composer(rom)
    c.load_tiles(RST_TILES)
    c.load_pals(RST_PALS)
    c.plane(1, RST_ASK, 1, 2)
    if title:
        text(c, title, 4, 5)
    return c


CUT = 7                                     # the tile row left out (152 lines on 144): plain on every such panel
RST_PICKS = ((0x075252, 9, 13), (0x075274, 14, 13))          # DataRst_Picks (English): YES, NO pressed
PLAIN = 0x000                               # (black)


def d0(a, b):
    return sum((((a >> s) & 15) - ((b >> s) & 15)) ** 2 for s in (0, 4, 8))


BLUE = dict(pals=[(0xFFF, 0xF90, 0xB00, 0xF50), (0xF50, 0xF90, 0xFD0, 0xFFF), (0xBBB, 0xF50, 0xB00, 0xFD0)],
            edge=(0xF90, 0xFD0, 0xF50))                        # (the panel's; its edge's: fill, light, dark)
ORANGE = dict(pals=[(0xFFF, 0x09F, 0x03B, 0x06E), (0x06E, 0x09F, 0x0CF, 0xFFF), (0xBBB, 0x06E, 0x03B, 0x0CF)],
              edge=(0x09F, 0x0CF, 0x06E))
TITLED = dict(pals=[(0xFFF, 0x09F, 0x03B, 0x06E), (0x0CF, 0x09F, 0x03B, 0xFFF), (PLAIN, 0xF00, 0x2CF, 0)],
              edge=(0x09F, 0x0CF, 0x06E), title=(0x5FF, 0x0BF, 0xF00))    # (a title over the checkerboard: palette 2)


PHASES = 8                                  # (the squares' picture is the same again after 8 steps)


def reds_tab(ck, groups):
    """the squares' mean shade over the diagonals a-b (x + y in cells, from the first drawn row on), 10 groups: at each
    of the 96 steps"""
    lev = [0] * 192                                 # (by x + y, the plane at step 0)
    n = [0] * 192
    for y in range(144):
        for x in range(160):
            v = ck(0, x, y)
            if v:
                lev[(x + y) % 192] += v & 15
                n[(x + y) % 192] += 1
    have = [i for i in range(192) if n[i]]
    lv = [lev[i] / n[i] if n[i] else lev[j] / n[j] for i in range(192)
          for j in [min(have, key=lambda j: min((i - j) % 192, (j - i) % 192))]]
    grp = lambda a, b, p: sum(lv[(8 * k + o + 2 * p) % 192] for k in range(a, b) for o in range(0, 16, 2)) / (8 * (b - a))
    q5 = lambda v: min(31, int(v * 31 / 15 + .5))
    assert len(groups) == 10
    return b''.join(struct.pack('<10H', *[q5(grp(a, b, p)) for a, b in groups]) for p in range(96))


def tile_bytes(ts):
    return b''.join(bytes([sum((v & 1) << (7 - x) for x, v in enumerate(r)),
                           sum((v >> 1 & 1) << (7 - x) for x, v in enumerate(r))]) for t in ts for r in t)


def panel(rom, canvases, look=BLUE, CUT=CUT):
    """panels (Composers: plane 1 over the checkerboard) as one tile set: palettes 0-2 the panel's, 3 / 4 its edge's
    light outline, 5 its dark one, 6 / 7 the plain checkerboard's; the edges' and the checkerboard's tiles drawn for
    each of the 8 steps of a square, the shade along its diagonal in the palettes' reds (96 steps).
    -> dict: tiles (the moving ones first), nanim, maps (360 + 360 bytes each), pals, anim (8 sets), reds (96 x 9
    colours: palettes 3-5's last, 6 / 7's last three)"""
    ck = checker(rom)
    fill, light, dark = look['edge']
    title = look.get('title', ())
    flat = [p for p in (0, 1, 2) if not (title and p == 2)]
    pals = look['pals'] + [(PLAIN, fill, light, 0), (PLAIN, fill, light, 0), (PLAIN, fill, dark, 0),
                           (PLAIN, 0, 0, 0), (PLAIN, 0, 0, 0)]
    tid, aid, cells, lost = {}, {}, [], 0
    for c in canvases:
        cl = []
        for gy in range(18):
            cy = gy + (gy >= CUT)
            for cx in range(20):
                px = [c.p1[8 * cy + y][8 * cx:8 * cx + 8] for y in range(8)]
                cols = Counter(v for r in px for v in r)
                k = (cx + gy) % 24
                if None not in cols:
                    p = min(flat, key=lambda p: sum(n * min(d0(v, q) for q in pals[p]) for v, n in cols.items()))
                    lost += sum(n for v, n in cols.items() if v not in pals[p])
                    t = tuple(tuple(min(range(4), key=lambda i: d0(v, pals[p][i])) for v in r) for r in px)
                    f = next((f for f, q in ((0, t), (0x20, tuple(r[::-1] for r in t)), (0x40, t[::-1])) if q in tid), None)
                    if f is None:
                        f, tid[t] = 0, len(tid)
                    q = {0: t, 0x20: tuple(r[::-1] for r in t), 0x40: t[::-1]}[f]
                    cl.append((1, tid[q], p | f))
                    continue
                if cols[None] == 64:                # (a palette of three reds: each four squares of the diagonal's 24)
                    p, r = 6 + k // 12, 1 + k % 12 // 4
                elif any(cols[v] for v in title):
                    p, r = 2, 3
                else:
                    p, r = 5 if cols[dark] > cols[light] else 3 + k // 12, 3
                fr = tuple(tuple(tuple((r if ck(s, 8 * cx + x, 8 * gy + y) else 0) if px[y][x] is None else
                                       min((1, 2), key=lambda i: d0(px[y][x], pals[p][i])) for x in range(8))
                                 for y in range(8)) for s in range(PHASES))
                cl.append((0, aid.setdefault(fr, len(aid)), p))
        cells.append(cl)
    na = len(aid)
    maps = []
    for cl in cells:
        n = [i + na * k for k, i, _ in cl]
        assert max(n) < 256
        maps.append(bytes(v ^ 0x80 for v in n) + bytes(a | 8 for *_, a in cl))      # (VRAM bank 1: the sprites' take $8800)
    tb = tile_bytes
    anim = [tb(f[s] for f in aid) for s in range(PHASES)]
    reds = reds_tab(ck, ((0, 12), (12, 24), (12, 30), (0, 4), (4, 8), (8, 12), (12, 16), (16, 20), (20, 24), (5, 20)))
    pb = b''.join(struct.pack('<H', rgb555(v)) for p in pals for v in p)
    return dict(tiles=anim[0] + tb(tid), nanim=na, ntiles=na + len(tid), maps=maps, pals=pb, anim=anim, reds=reds, lost=lost)


# Sonic beside the question (AniScr_3DDB71 / 3DDBAD: 6, 3, 6, 3 steps) and with the answer (_3DDC01 / _3DDC4B)
SON_ASK = [((0x789E, 0x8A24, 0x7906, None), 6), ((0x8A54, 0x8AB0, 0x8AFC, 0x8B38), 3),
           ((0x8A82, 0x8AD6, 0x8B1A, 0x8B42), 6), ((0x8A54, 0x8AB0, 0x8AFC, 0x8B38), 3)]
SON_DONE = [((0x789E, 0x8A24, 0x7906, None), 15), ((0x8486, 0x84E0, 0x8506, None), 4),
            ((0x8590, 0x856A, 0x8538, None), 6), ((0x85FA, 0x866C, 0x8692, None), 6), ((0x8590, 0x856A, 0x8538, None), 180)]
SON_PALS = (0x360, 0x361, 0x362, 0x363)
SON_X, SON_Y = 0x33, 0x84
HAND, HAND_PAL, HAND_Y, HAND_X = 0x3462, 0x2C7, 0x74, (0x5E, 0x82)     # (YesNo_*, DataRst_CurX)


def cells_of(rom, c, recs, tiles, tid, mir=None):
    """the picture in c (sprites drawn into plane 1; mir: its x mirrored at 2 mir - 1) as OBJ cells -> one more record"""
    pals = [tuple(rom.palette(p)) for p in SON_PALS]
    P = {((x if mir is None else 2 * mir - 1 - x), y - 8): c.p1[y][x]
         for y in range(152) for x in range(160) if c.p1[y][x] is not None}
    cells, st = min((screens.cover_cells(P, ox, oy, pals) for ox in range(-8, 0) for oy in range(-16, 0)),
                    key=lambda r: (r[1][0], r[1][2] * 2 + r[1][1]))
    b = bytearray([len(cells)])
    for y, x, p, rows in cells:
        t = tuple(map(tuple, rows))
        if t not in tid:
            tid[t] = len(tiles)
            tiles.append(t)
        b += bytes([y + 16 & 255, x + 8 & 255, 2 * (tid[t] & 127), p + 1 | (tid[t] >> 7) << 3])     # (from 128 on: VRAM bank 1)
    recs.append(bytes(b))
    return st[0]


def steps(rom, *scripts):
    """animation scripts side by side, a step at a time -> ((frame, x, y, palette slot) ..., x speed)"""
    st = [[s, 0] for s in scripts]
    cur, spd = [()] * len(scripts), 0
    b = rom.b
    while True:
        for i, z in enumerate(st):
            if z[1] == 0:
                q, out = z[0], []
                while b[q] != 3:
                    if b[q] == 2:
                        q = (b[q + 1] | b[q + 2] << 8 | b[q + 3] << 16) - 0x200000 & 0x1FFFFF
                    elif b[q] == 6:
                        spd = b[q + 2] | b[q + 3] << 8
                        q += 4
                    elif b[q] in (4, 0x0E):
                        n = 6 if b[q] == 4 else 4
                        xy = tuple(v - 256 if v > 127 else v for v in b[q + 4:q + 6]) if n == 6 else (0, 0)
                        out.append((b[q + 2] | b[q + 3] << 8, *xy, b[q + 1]))
                        q += n
                    else:
                        raise ValueError(hex(q))
                cur[i], z[0], z[1] = tuple(out), q + 2, b[q + 1]
            z[1] -= 1
        yield tuple(cur), spd


# the act menu's Sonic: waiting at ($4C, $8E), then running off at ($4C, $8C) (ActMenuSonic1 / 2, ActMenuSpr*)
MEN_CUT, MEN_CUR, MEN_CPAL = 10, 0x2F5E, 0x78
MEN_WAIT, MEN_RUN = ((0x1E00EE, (0x360, 0x361)), (0x1E0146, (0x362, 0x363))), ((0x1DB64E, (0x360, 0x362)), (0x1DB6CC, (0x361, 0x363)))


def menu_sonic(rom):
    """-> records (the cursor, the poses at x = 0), tiles, the wait's steps (pose, steps ...), the run's (pose, x of
    each), the run's poses' tiles (each its own)"""
    recs, tiles, tid, seen, rt = [], [], {}, {}, []
    cur = bytearray()
    for dy, dx, rows in sonic.sprite_cells(rom, MEN_CUR):
        cur += bytes([dy + 16 & 255, dx + 8 & 255, 2 * len(tiles), 0])
        tiles.append(tuple(map(tuple, rows)))
    recs.append(bytes([len(cur) // 4]) + bytes(cur))

    def pose(fr, defs, x, y):
        k = (fr, y)
        if k not in seen:
            c = Composer(rom)
            for f, xx, yy, pid in sorted(((f, xx, yy, d[1][n]) for o, d in zip(fr, defs) for f, xx, yy, n in o),
                                         key=lambda v: -v[3]):
                c.sprite(f, x + xx, y + yy, pid)
            seen[k] = len(recs)
            if defs is MEN_RUN:
                rt.append([])
                cells_of(rom, c, recs, rt[-1], {})
            else:
                cells_of(rom, c, recs, tiles, tid)
            r = bytearray(recs[-1])             # (at x = 0)
            for i in range(r[0]):
                r[2 + 4 * i] = r[2 + 4 * i] - x & 255
            recs[-1] = bytes(r)
        return seen[k]

    wait, run = [], bytearray()
    g = steps(rom, *(d[0] for d in MEN_WAIT))
    fr = [next(g)[0] for _ in range(120)]
    n = next(n for n in range(1, 100) if fr[n:] == fr[:-n])
    for f in fr[:n]:
        p = pose(f, MEN_WAIT, 0x4C, 0x8E)
        if wait and wait[-1][0] == p:
            wait[-1][1] += 1
        else:
            wait.append([p, 1])
    x = 0x4C00
    for f, v in steps(rom, *(d[0] for d in MEN_RUN)):
        x += v
        if x >> 8 >= 0xC8:
            break
        run += bytes([pose(f, MEN_RUN, 0x4C, 0x8C), x >> 8])
    assert len(tiles) <= 128
    return recs, tiles, b''.join(map(bytes, wait)) + b'\xff', bytes(run) + b'\xff', rt


def act_menu(rom):
    """the menu after an act (r12_ActMenu_*); its second picture: a duel's (r18_Menu_*)"""
    import trialroom
    d = panel(rom, [trialroom.menu_canvas(rom), trialroom.menu_canvas(rom, True)], ORANGE, MEN_CUT)
    d['recs'], ot, d['ask'], d['done'], rt = menu_sonic(rom)
    d['run'] = [b''.join(sonic.gb_rows(t) for t in ts) for ts in rt]
    d['obj'] = b''.join(sonic.gb_rows(t) for t in ot)
    d['opal'] = b''.join(screens.obj_pal(rom, p) for p in (MEN_CPAL,) + SON_PALS).ljust(64, b'\0')
    return d


# the act's shortcut (TrlShct_*, English): the title, "GO TO ZONE1-2 ?", YES, NO
CUT_PALS, CUT_CUT = 0x1DD744, 5
CUT_ROW = 9 - 1                                 # (the line with the act, on the Game Boy's 18 rows)
CUT_PICKS = ((0x0551B4, 5, 11), (0x0551D6, 11, 11))


def cut_canvas(rom, act):
    c = Composer(rom)
    for d, pid in rom.pal_list(CUT_PALS):
        c.lines[d] = rom.palette(pid)
    c.load_tiles(0x04DF6C, 0x100)
    c.load_tiles(0x04E550, 0x136)
    c.plane(1, 0x054EB6, 3, 2)
    c.plane(1, 0x055090, 1, 7, w=18, h=8)
    if act == 12:
        c.plane(1, 0x054EF2, 9, 9, w=7, h=1)
    else:
        for n, x in ((act // 2 + 1, 13), ((act & 1) + 1, 15)):
            digit(c, n, x, 9)
    return c


def digit(c, n, cx, cy):
    """TrlShct_Digit: the row's cell n"""
    c.plane(1, 0x054F16, cx, cy, cells=(n, n + 1))


def shortcut(rom):
    cs = [cut_canvas(rom, a) for a in range(13)]
    for m, x, y in CUT_PICKS:
        c = cs[0].copy()
        c.plane(1, m, x, y)
        cs.append(c)
    d = panel(rom, cs, TITLED, CUT_CUT)
    row = lambda i, r: d['maps'][i][20 * r:20 * r + 20] + d['maps'][i][360 + 20 * r:380 + 20 * r]
    d['rows'] = b''.join(row(i, CUT_ROW) for i in range(13)) + b''.join(row(i, r) for i in (13, 14) for r in range(10, 13))
    hand, tiles = bytearray(), []
    for dy, dx, rows in sonic.sprite_cells(rom, HAND):
        hand += bytes([dy + 16 & 255, dx + 8 & 255, 2 * len(tiles), 0])
        tiles.append(tuple(map(tuple, rows)))
    d['recs'] = [bytes([len(hand) // 4]) + bytes(hand)]
    d['obj'] = b''.join(sonic.gb_rows(t) for t in tiles)
    d['opal'] = screens.obj_pal(rom, HAND_PAL).ljust(64, b'\0')
    return d


def son_frames(rom):
    """his frames as OBJ cells -> [(pose bytes: cells, then y, x, tile, palette of each)], tiles, the steps' poses"""
    pals = [tuple(rom.palette(p)) for p in SON_PALS]
    poses = []
    for f, _ in SON_ASK + SON_DONE:
        if f not in poses:
            poses.append(f)
    tiles, tid, recs, worst = [], {}, [], 0
    hand = bytearray()                          # (the hand first: tiles from 0, OBJ palette 0; Sonic's 1-4)
    for dy, dx, rows in sonic.sprite_cells(rom, HAND):
        hand += bytes([dy + 16 & 255, dx + 8 & 255, 2 * len(tiles), 0])
        tiles.append(tuple(map(tuple, rows)))
    recs.append(bytes([len(hand) // 4]) + bytes(hand))
    for f in poses:
        c = Composer(rom)
        for o, p in reversed(list(zip(f, SON_PALS))):
            if o is not None:
                c.sprite(o, SON_X, SON_Y, p)
        P = {(2 * SON_X - 1 - x, y - 8): c.p1[y][x] for y in range(152) for x in range(160) if c.p1[y][x] is not None}
        cells, st = min((screens.cover_cells(P, ox, oy, pals) for ox in range(-8, 0) for oy in range(-16, 0)),
                        key=lambda r: (r[1][0], r[1][2] * 2 + r[1][1]))
        worst = max(worst, st[0])
        b = bytearray([len(cells)])
        for y, x, p, rows in cells:
            t = tuple(map(tuple, rows))
            if t not in tid:
                tid[t] = len(tiles)
                tiles.append(t)
            b += bytes([y + 16, x + 8, 2 * tid[t], p + 1])
        recs.append(bytes(b))
    seq = lambda s: b''.join(bytes([poses.index(f) + 1, n]) for f, n in s)
    return recs, tiles, seq(SON_ASK) + b'\xff', seq(SON_DONE) + b'\xff', worst


def reset_screens(rom):
    """the data's initializing (DataRst_*): the question, YES pressed, NO pressed, the answer"""
    q = ask_canvas(rom)
    cs = [q]
    for m, x, y in RST_PICKS:
        c = q.copy()
        c.plane(1, m, x, y)
        cs.append(c)
    c = ask_canvas(rom, None)
    c.plane(1, RST_DONE, 1, 2)
    cs.append(c)
    d = panel(rom, cs)
    recs, ot, d['ask'], d['done'], _ = son_frames(rom)
    d['obj'] = b''.join(sonic.gb_rows(t) for t in ot)
    d['opal'] = b''.join(screens.obj_pal(rom, p) for p in (HAND_PAL,) + SON_PALS).ljust(64, b'\0')
    d['recs'] = recs
    d['rows'] = b''.join(m[20 * r:20 * r + 20] + m[360 + 20 * r:380 + 20 * r] for m in d['maps'] for r in range(18))
    return d
