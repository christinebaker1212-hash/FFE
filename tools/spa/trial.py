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


def panel(rom, canvases):
    """panels (Composers: plane 1 over the checkerboard) as one tile set: palettes 0-2 the panel's, 3 / 4 its edge's
    light outline, 5 its dark one, 6 / 7 the plain checkerboard's; the edges' and the checkerboard's tiles drawn for
    each of the 16 steps of a square, the shade along its diagonal in the palettes' reds (96 steps).
    -> dict: tiles (the moving ones first), nanim, maps (360 + 360 bytes each), pals, anim (16 sets), reds (96 x 9
    colours: palettes 3-5's last, 6 / 7's last three)"""
    ck = checker(rom)
    pals = [(0xFFF, 0xF90, 0xB00, 0xF50), (0xF50, 0xF90, 0xFD0, 0xFFF), (0xBBB, 0xF50, 0xB00, 0xFD0),
            (PLAIN, 0xF90, 0xFD0, 0), (PLAIN, 0xF90, 0xFD0, 0), (PLAIN, 0xF90, 0xF50, 0), (PLAIN, 0, 0, 0), (PLAIN, 0, 0, 0)]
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
                    p = min(range(3), key=lambda p: sum(n * min(d0(v, q) for q in pals[p]) for v, n in cols.items()))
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
                else:
                    p, r = 5 if cols[0xF50] > cols[0xFD0] else 3 + k // 12, 3
                fr = tuple(tuple(tuple((r if ck(s, 8 * cx + x, 8 * gy + y) else 0) if px[y][x] is None else
                                       min((1, 2), key=lambda i: d0(px[y][x], pals[p][i])) for x in range(8))
                                 for y in range(8)) for s in range(16))
                cl.append((0, aid.setdefault(fr, len(aid)), p))
        cells.append(cl)
    na = len(aid)
    maps = []
    for cl in cells:
        n = [i + na * k for k, i, _ in cl]
        assert max(n) < 256
        maps.append(bytes(v ^ 0x80 for v in n) + bytes(a | 8 for *_, a in cl))      # (VRAM bank 1: the sprites' take $8800)
    tb = lambda ts: b''.join(bytes([sum((v & 1) << (7 - x) for x, v in enumerate(r)),
                                    sum((v >> 1 & 1) << (7 - x) for x, v in enumerate(r))]) for t in ts for r in t)
    anim = [tb(f[s] for f in aid) for s in range(16)]
    # the reds: the squares' mean shade over a group's cells, from the first drawn row on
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
    reds = b''.join(struct.pack('<9H', *[q5(grp(a, b, p)) for a, b in (
        (0, 12), (12, 24), (12, 30), (0, 4), (4, 8), (8, 12), (12, 16), (16, 20), (20, 24))]) for p in range(96))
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
