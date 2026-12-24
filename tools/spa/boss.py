"""Sonic Pocket Adventure for Game Boy Color: the bosses drawn into the background (build time).

The NGPC draws each boss (but Aquatic Relix's Knuckles) as a tile map on scroll plane 1, locked to the
boss (spa.asm LoadBossTiles / sub_3A07DB / LoadBossCamera -> SetCameraLock); the arena is plane 2.
The GBC has one background, so the boss's map is composited into it: the cells it covers get tiles of
their own (VRAM slots kept for it), made at run time from the boss's pixels at its sub-cell offset
over the arena's cell under it (src/bow.s).

Colours: during the fight the arena's cells use BG palettes 0 .. K - 1 only (the level's palettes are
packed so: convert.Level.arena), the boss's palettes K .. 7: each is [an arena colour, the NGPC
line's colours 1-3], so a boss pixel's NGPC colour number (1-3) is its GBC colour number in any boss
palette: the boss's pixels are kept as the NGPC's 2-bit numbers, shifted by the sub-cell offset
(strips), and a cell picks the boss palette drawing its pixels best (a table by offset and cell); the strips are made for every boss
palette (a pixel of another line's tile as the nearest of the palette's colours), so the game only
copies. The arena's pixels in a covered cell: the arena cell's colours redrawn in each boss palette
(the nearest colour; the area's cells as a grid of numbers, $FE: all the boss palettes' colour 0, nothing to draw). Only BossObjPtrList, the boss structures, their tile maps, tiles and
palettes are read from the user's ROM.
"""
import os
from collections import Counter

BOSSLIST = 0x3A0663 - 0x200000                  # BossObjPtrList (7 structures; 3 is Knuckles, no map)
LEVEL_BOSS = {1: 0, 3: 1, 5: 2, 11: 5, 12: 6}   # (3: Knuckles and 4: Silver Sonic have no map)
LVLOBJLIST = 0x19F796                           # LvlObjList (13 levels)
TILE0 = 0x17C                                   # LoadBossTiles: the boss's tiles from VRAM tile $17C
# the area round the boss's entry (level px, Y bottom-up) whose cells stay on the arena's palettes and
# get the boss's arena tables: the camera's view during the fight (DoBossCam_X / Y) and every place the
# boss's map can cover, with a margin
ARENA_K = {11: 3, 12: 3}                       # (the arena's palettes; the others 4: 8 less these are the boss's)
DYN_ARENA = {0, 2}                               # (bosses over an arena of several colours: the boss palettes'
                                                # colour 0 follows the arena under the boss: bow.s bw_col0)
AREA = {0: (-240, 240, -200, 300), 2: (-160, 160, -296, 32), 5: (130, 500, 0, 200), 6: (-128, 128, -40, 160)}
MARGIN = {6: 20}                                # (cells beyond the view's sides and below it: the boss leaves it there)
FREE = {6: ((0xC00, .1),)}                      # (the arena's colours beside colour 0 seen in a boss's edge cells: pal_search)
PICK = {6: .4}                                  # (and their weight when a cell takes its palette)
ALT = {6: (0x000, 0xAAA, 0xFFF)}                # (the colours of palette 0; palette 1 is the same with colour 0 FREE's: a
                                                # cell of palette 0 over an arena cell nearer it takes 1, bow.s bw_alt)


REV8 = bytes(int('{:08b}'.format(v)[::-1], 2) for v in range(256))


def rgb555(c12):
    r, g, b = c12 & 15, (c12 >> 4) & 15, (c12 >> 8) & 15
    f = lambda v: v * 2 + (v >> 3)
    return f(r) | f(g) << 5 | f(b) << 10


def dist(a, b):
    from convert import dist as d
    return d(a, b)


def boss_entry(rom, li):
    """the level's boss object (id $12): X, Y, boss number"""
    o = rom.ptr(LVLOBJLIST + 4 * li)
    w, h = rom.b[o], rom.b[o + 1]
    for k in range(w * h):
        off = rom.u16(o + 2 + 2 * k)
        if not off:
            continue
        p = o + 2 + off
        for j in range(rom.b[p + 1]):
            e = p + 2 + 10 * j
            if rom.b[e] == 0x12:
                return rom.u16(e + 2), rom.u16(e + 4), rom.b[e + 6]
    return None


class Boss:
    def __init__(self, rom, bid):
        self.rom, self.bid = rom, bid
        s = rom.u32(BOSSLIST + 4 * bid) - 0x200000
        self.st = s
        tm = rom.ptr(s + 4)
        self.w, self.h = rom.b[tm], rom.b[tm + 1]
        self.ents = [rom.u16(tm + 4 + 2 * i) for i in range(self.w * self.h)]
        self.tiles = rom.tile_data(rom.ptr(s + 8))
        self.ax, self.cy = rom.b[s + 12], rom.b[s + 13]
        # plane-1 palette lines 16-31 (pal_list destinations 16 + line)
        self.lines = {d - 16: rom.palette(p) for d, p in rom.pal_list(rom.ptr(s + 14))}
        self.dead = {d - 16: rom.palette(p) for d, p in rom.pal_list(rom.ptr(s + 18))}

    frames = 1                                  # (a boss's map has one picture, and its mirror image)

    def __new__(cls, rom, bid):
        return object.__new__(Utopia if bid == 6 else Boss)

    def image(self, flip=False, frame=0):
        im = map_image(self.ents, self.w, self.h, self.tiles, TILE0, flip)
        if self.bid == 2:
            im = [[None if b2_part(x, y) else p for x, p in enumerate(row)] for y, row in enumerate(im)]
        return im


# Cosmic Casino's: its spike's point and its two springs, a few pixels to a cell over the arena's yellow and blue, are
# drawn as sprites (sonic.py synth_sprites; boss.s b2_parts): (x, y) in its picture -> 1 the point, 2 the springs
def b2_part(x, y):
    return 1 if y >= 32 and 7 <= x < 33 else 2 if y >= 28 and (x < 7 or x >= 33) else 0


def b2_sprites(rom):
    """the parts' pixels {(x, y): number in Sonic's palettes}, from the object's place: the point white, the point pink
    (white and red in turn: palette 2, white / red / black), the springs black, blue, light blue (palette 0, white /
    blue / black)"""
    b = Boss(rom, 2)
    im = map_image(b.ents, b.w, b.h, b.tiles, TILE0)
    px = [{(x - b.ax, y - b.cy): p for y, row in enumerate(im) for x, p in enumerate(row) if p and b2_part(x, y) == k}
          for k in (1, 2)]
    out = [{q: {1: 1, 2: 1, 3: 3}[p[1]] for q, p in px[0].items()},
           {q: {1: 1, 2: 1 + (q[0] + q[1] & 1), 3: 3}[p[1]] for q, p in px[0].items()}]
    return out + [{q: 3 if p[1] == 3 else 1 if p[1] == 2 else v(q) for q, p in px[1].items()}
                  for v in (lambda q: 3, lambda q: 2, lambda q: 2 - (q[0] + q[1] & 1))]


class Utopia(Boss):
    """Last Utopia's: seven maps with their own tiles, 0 its normal one, 1-6 as it turns (boss_last_utopia.c
    Boss6_LoadTiles: the tables of the maps and of the tiles; at one height only: pic_sy, the Y offset in the cells)"""
    npic, pic_sy = 7, 3
    MAPS, TILES = 0x3A54D6 - 0x200000, 0x3A54F2 - 0x200000

    def image(self, flip=False, frame=0):
        if not hasattr(self, 'im'):
            self.im = {}
        if (flip, frame) not in self.im:
            r = self.rom
            m = r.ptr(self.MAPS + 4 * frame)
            assert (r.b[m], r.b[m + 1]) == (self.w, self.h)
            self.im[flip, frame] = map_image([r.u16(m + 4 + 2 * i) for i in range(self.w * self.h)], self.w, self.h,
                                             r.tile_data(r.ptr(self.TILES + 4 * frame)), TILE0, flip)
        return self.im[flip, frame]


def map_image(ents, w, h, tiles, tile0, flip=False):
    """a map's pixels: (line, colour number) or None (transparent), W*8 x H*8"""
    W, H = w * 8, h * 8
    img = [[None] * W for _ in range(H)]
    for i, e in enumerate(ents):
        if e is None:
            continue
        t = (e & 0x1FF) - tile0
        if not 0 <= t < len(tiles):
            continue
        line = (e >> 9) & 15
        px = tiles[t]
        cx, cy = (i % w) * 8, (i // w) * 8
        for y in range(8):
            for x in range(8):
                sy = 7 - y if e & 0x4000 else y
                sx = 7 - x if e & 0x8000 else x
                v = px[sy][sx]
                if v:
                    img[cy + y][cx + x] = (line, v)
    if flip:
        img = [row[::-1] for row in img]
    return img


# Sky Chase's Tornado, Tails's plane (zone_sky_chase.c TlsPln_*): the NGPC draws it as a tile map on scroll
# plane 1 locked to the plane object (TlsPln_Show: SetCameraLock with A = $30, C = 2, as LoadBossCamera does
# with a boss's), so it is drawn into the background as a boss's map is. LoadTailsPlane: its tiles from VRAM
# tile $190, its 8 x 6 map at plane 1's $9000; ShowPlnPropeller: each step one of four 1 x 5 maps
# (Propl_TMapList by GlobalTimer & 3; the first two are the same) at $9050, the column after the body's from
# its second row. Its palettes: TlsPlane_PalLst (plane-1 lines 10-15). The compositor's picture has the
# propeller's frames: the cell columns from the body's width on (`pcl`) have strips of their own per frame.
PLANE_LEVEL = 8
TP_MAP = 0x251AB2 - 0x200000                    # TailsPln_TMap
TP_DATA = 0x2440A6 - 0x200000                   # TailsPln_TData
TP_PROP = 0x3DDCA4 - 0x200000                   # Propl_TMapList
TP_PALS = 0x3DDCB4 - 0x200000                   # TlsPlane_PalLst
TP_TILE0 = 0x190
TP_A, TP_C = 0x30, 2


class Plane:
    def __init__(self, rom):
        self.rom = rom
        tm = TP_MAP
        bw, bh = rom.b[tm], rom.b[tm + 1]
        self.w, self.h, self.pcl = bw + 1, bh, bw
        self.body = [rom.u16(tm + 4 + 2 * i) for i in range(bw * bh)]
        props = []
        for i in range(4):
            p = rom.ptr(TP_PROP + 4 * i)
            assert (rom.b[p], rom.b[p + 1]) == (1, bh - 1), 'the propeller\'s map'
            props.append(tuple(rom.u16(p + 4 + 2 * k) for k in range(bh - 1)))
        self.props = []                         # the different frames; fidx: by GlobalTimer & 3
        self.fidx = []
        for pr in props:
            if pr not in self.props:
                self.props.append(pr)
            self.fidx.append(self.props.index(pr))
        assert self.fidx == [0, 0, 1, 2], self.fidx     # (tails.s: frame = (timer & 3) - 1, at least 0)
        self.frames = len(self.props)
        self.tiles = rom.tile_data(TP_DATA)
        self.ax, self.cy = TP_A, TP_C
        self.lines = {d - 16: rom.palette(p) for d, p in rom.pal_list(TP_PALS)}
        self.dead = dict(self.lines)

    def image(self, flip=False, frame=0):
        ents = []
        for y in range(self.h):
            for x in range(self.w):
                if x < self.pcl:
                    ents.append(self.body[y * self.pcl + x])
                else:
                    ents.append(self.props[frame][y - 1] if y else None)
        return map_image(ents, self.w, self.h, self.tiles, TP_TILE0, flip)


# Last Utopia's bad ending (boss_last_utopia.c Boss6_AfterRslt, Boss6_BadEndMap .. BadDrift): the platform's end with
# Sonic on it is a map of its own on scroll plane 1 (locked to the screen), and scroll plane 2, the earth without
# the platform (12 x 5 cells drawn anew), moves behind. Drawn as a boss's map: a second header bank for the level
# (build.py) has the changed rows of blocks and this map's directory. Only what the GBC's screen shows of the map:
# its columns 2-11 (the camera is 16 px into it) and its first three rows.
END_LEVEL = 12
END_PALS, END_T1, END_T2 = 0x3A4952 - 0x200000, 0x271BD4 - 0x200000, 0x271A32 - 0x200000
END_M1, END_M2 = 0x272592 - 0x200000, 0x272516 - 0x200000
END_V1, END_V2 = 0x19A, 0x17C                   # (CopyTileBlk's places)
END_CX, END_CY = 108, 23                        # (the maps' cells in the level: GetPlnTileAddr $360, $100)
END_AREA = (108, 8, 136, 42)                    # (the cells the camera's way shows, the map's behind it)
END_BLUES = ((0xC00, .25), (0xF50, .1), (0xFB0, .05))      # (the earth's colours beside the cells' colour 0)


class Platform:
    npic = frames = 1
    oneway = True                               # (no mirror image)

    def __init__(self, rom):
        self.w, self.h = 10, 3
        self.tiles = rom.tile_data(END_T1)
        mw = rom.b[END_M1]
        self.ents = [rom.u16(END_M1 + 4 + 2 * (y * mw + x)) for y in range(3) for x in range(2, 12)]
        self.ax = self.cy = 0
        self.lines = {d - 16: rom.palette(p) for d, p in rom.pal_list(END_PALS) if 16 <= d < 32}
        self.dead = dict(self.lines)

    def image(self, flip=False, frame=0):
        return map_image(self.ents, self.w, self.h, self.tiles, END_V1, flip)


def plane_sky(tri):
    """a cell's pixel beside the plane: the row's colour 0 is the sky's blue or the clouds' white; when it is the blue,
    white needs a place among the palette's three (tri), else the cloud shows as a grey or yellow box"""
    return 0.2 * min(dist(0xFFF, c) for c in tri)


def plane_pals(b, n):
    return pal_search(b, n, plane_sky)


def pal_search(b, n, sky, more=()):
    """the plane's (and Last Utopia's boss's: also the colours `more`) n palettes (3 colours each, colour 0 the sky's): its own six lines have white in three only, so most
    cells on its edge could show the blue or the white, not both. The n triples of its colours that draw its cells at
    every offset, with the sky beside them, closest (a local search)"""
    from itertools import combinations
    npic = getattr(b, 'npic', b.frames)
    cols = sorted({c for l in {p[0] for f in range(npic) for row in b.image(frame=f) for p in row if p}
                   for c in b.lines[l]} | set(more))
    use = Counter()                             # (a cell's colours, its free pixels) -> how often
    for f in range(npic):
        im = b.image(frame=f)
        for sy in range(8) if f < b.frames else (b.pic_sy,) * 2:
            for sx in range(8):
                for cr in range(b.h + 1):
                    for cc in range(b.w + 1):
                        n1 = Counter()
                        for y in range(max(0, cr * 8 - sy), min(b.h * 8, cr * 8 + 8 - sy)):
                            for x in range(max(0, cc * 8 - sx), min(b.w * 8, cc * 8 + 8 - sx)):
                                if im[y][x]:
                                    n1[b.lines[im[y][x][0]][im[y][x][1] - 1]] += 1
                        if n1:
                            use[(tuple(sorted(n1.items())), 64 - sum(n1.values()))] += 1
    tris = list(combinations(cols, 3))
    err = {t: [w * (sum(k * min(dist(c, q) for q in t) for c, k in px) + nf * sky(t))
               for (px, nf), w in use.items()] for t in tris}

    def total(s):
        return sum(map(min, zip(*(err[t] for t in s))))
    best = None
    for st in range(4):
        s = tris[st * 3:st * 3 + n]
        e = total(s)
        go = True
        while go:
            go = False
            for i in range(n):
                for t in tris:
                    if t not in s:
                        e2 = total(s[:i] + [t] + s[i + 1:])
                        if e2 < e:
                            s, e, go = s[:i] + [t] + s[i + 1:], e2, True
        if best is None or e < best[0]:
            best = (e, s)
    if os.environ.get('SPA_RSTAT'):
        print('plane', best[0], [' '.join('%03X' % c for c in t) for t in best[1]])
    return best[1]


def gb_tile_rows(rows):
    """8 rows of 8 indices (0-3) -> 16 bytes (GB: low plane, high plane a row)"""
    out = bytearray()
    for row in rows:
        lo = hi = 0
        for x, v in enumerate(row):
            lo |= (v & 1) << (7 - x)
            hi |= (v >> 1 & 1) << (7 - x)
        out += bytes([lo, hi])
    return out


def area_keys(L, li, bid):
    """the level cells (keys) of the boss's area, and their (cx, cy)"""
    if li == PLANE_LEVEL:                       # (the plane: all of the level's width; the rows its map can
        hgt = L.lv['size_y'] * 32               #   cover: TlsPln_* keep its Y in 0 .. $F0, the dip 20 below
        out = {}                                #   $58; as low as 40 with a margin)
        top, bot = hgt - 1 - (240 + TP_C), hgt - 1 - (40 + TP_C) + 6 * 8
        for cy in range(max(0, top // 8), min(hgt // 8, bot // 8 + 1)):
            for cx in range(L.lv['size_x'] * 4):
                out[(cx, cy)] = L.entry(cx, cy)
        return out
    e = boss_entry(L.rom, li)
    x, y = e[0], e[1]
    dx0, dx1, dy0, dy1 = AREA.get(bid, (-240, 240, -200, 300))
    hgt = L.lv['size_y'] * 32
    wid = L.lv['size_x'] * 32
    out = {}
    for cy in range(max(0, (hgt - 1 - (y + dy1)) // 8), min(hgt // 8, (hgt - 1 - (y + dy0)) // 8 + 1)):
        for cx in range(max(0, (x + dx0) // 8), min(wid // 8, (x + dx1) // 8 + 1)):
            out[(cx, cy)] = L.entry(cx, cy)
    return out


def band_colour(L, li, b):
    """the arena colour most often under the boss's map at its resting height"""
    if li == PLANE_LEVEL:
        return Counter(c & 0xFFF for k in area_keys(L, li, 7).values() for row in L.cells[k] for c in row
                       ).most_common(1)[0][0]
    e = boss_entry(L.rom, li)
    x, y = e[0], e[1]
    hgt = L.lv['size_y'] * 32
    top = hgt - 1 - (y + b.cy)
    cnt = Counter()
    dx = AREA.get(LEVEL_BOSS[li], (-200, 200))[:2]          # (Gigantic Angel's arena: far right of its trigger)
    dx = dx if dx[0] > 0 else (-200, 200)
    for cy in range(top // 8, (top + b.h * 8) // 8 + 1):
        for cx in range((x + dx[0]) // 8, (x + dx[1]) // 8):
            if 0 <= cy < hgt // 8 and 0 <= cx < L.lv['size_x'] * 4:
                for row in L.cells[L.entry(cx, cy)]:
                    for c in row:
                        cnt[c] += 1
    return cnt.most_common(1)[0][0]


def boss_data(L, li, cell_id, end=False):
    """{name: bytes} for the level's boss (none: {}); the directory fields in 'dir'. end: Last Utopia's bad ending
    (L: the level with its changed blocks)"""
    rom = L.rom
    if end:
        bid = 8
        b = Platform(rom)
    elif li == PLANE_LEVEL:
        bid = 7                                 # (the plane: after the 7 bosses)
        b = Plane(rom)
    elif li in LEVEL_BOSS:
        bid = LEVEL_BOSS[li]
        b = Boss(rom, bid)
    else:
        return {}
    NF = b.frames
    cell_cost = free_cost = plane_sky if li == PLANE_LEVEL else None
    if bid in FREE:                             # (the arena's other colours at the map's edge)
        free_cost = lambda t: sum(w * min(dist(c, q) for q in t) for c, w in FREE[bid])
        cell_cost = lambda t: 0 if t == ALT[bid] else sum(PICK[bid] * min(dist(c, q) for q in t) for c, w in FREE[bid])
    allp = range(getattr(b, 'npic', NF))
    for row in [r for f in allp for r in b.image(frame=f)]:                       # (a line its list does not load: the level's plane-1 line)
        for p in row:
            if p and p[0] not in b.lines:
                b.lines[p[0]] = [c & 0xFFF for c in L.p1[p[0]]]     # (without convert.py's cycle tags)
                b.dead.setdefault(p[0], b.lines[p[0]])
    K = L.arena_k
    NP = 8 - K
    used = Counter(p[0] for f in allp for row in b.image(frame=f) for p in row if p)
    lines = [l for l, _ in used.most_common()]
    lidx = {l: i for i, l in enumerate(lines)}
    acol = 0xDDC if end else band_colour(L, li, b)
    pals = [[acol] + list(b.lines[l]) for l in lines[:NP]]
    deads = [[acol] + list(b.dead.get(l, b.lines[l])) for l in lines[:NP]]
    plines = list(lines[:NP])
    if li == PLANE_LEVEL:                       # (palettes for its cells over the clouds: plane_pals)
        pals = [[acol] + list(p) for p in plane_pals(b, NP)]
        deads = [list(p) for p in pals]
    if end:
        sky_cost = lambda t: sum(w * min(dist(c, q) for q in t) for c, w in END_BLUES)
        cell_cost = sky_cost
        pals = [[acol] + list(p) for p in pal_search(b, NP, sky_cost, tuple(c for c, _ in END_BLUES))]
        deads = [list(p) for p in pals]
        plines = [-1] * NP
    if bid in FREE:
        alt = FREE[bid][0][0]
        free_cost = lambda t: 0 if t == ALT[bid] else sum(w * min(dist(c, q) for q in t) for c, w in FREE[bid])
        pals = [[acol] + list(p) for p in pal_search(b, NP - 1, free_cost)]
        pals.sort(key=lambda p: tuple(p[1:]) != ALT[bid])
        assert tuple(pals[0][1:]) == ALT[bid], 'the palette with another colour 0'
        pals.insert(1, [alt] + pals[0][1:])
        hit = {}                                # (hit: each colour as its lines' lists change it)
        for l in lines:
            for c, d in zip(b.lines[l], b.dead.get(l, b.lines[l])):
                assert hit.setdefault(c, d) == d, 'the hit palettes'
        deads = [[p[0]] + [hit.get(c, c) for c in p[1:]] for p in pals]
        plines = [-1] * NP                      # (none is one of its lines)
    while len(pals) < NP:                       # (spare palettes: copies of the most used line)
        pals.append(list(pals[0]))
        deads.append(list(deads[0]))
        plines.append(lines[0])
    assert len(lines) <= NP or True
    W, H = b.w, b.h
    CW, CH = W + 1, H + 1
    SR = H * 8 + 16

    def remap(l, P):                            # NGPC colour number 1-3 of line l -> P's 1-3
        if plines[P] == l and pals[P][1:] == list(b.lines[l]):
            return [0, 1, 2, 3]
        return [0] + [min((1, 2, 3), key=lambda i: dist(b.lines[l][v - 1], pals[P][i])) for v in (1, 2, 3)]
    out = {}
    nmax = 0
    # the arena: each area cell in each boss palette (nearest colour of 4), and the area's grid of them
    area = {(cx, cy): L.entry(cx, cy) for cy in range(END_AREA[1], END_AREA[3]) for cx in range(END_AREA[0], END_AREA[2])
            } if end else area_keys(L, li, bid)
    look, rep = {}, {}                          # (cells that look the same: one)
    for k in sorted(set(area.values())):
        pal = L.pal_of(k)
        rep[k] = look.setdefault(tuple(pal[i] & 0xFFF for row in L.gbc_index(k) for i in row), k)
    area = {c: rep[k] for c, k in area.items()}
    keys = sorted(set(area.values()))
    altn = altf = 0xFF
    if bid in FREE:                             # (the cells nearer palette 1's colour 0 last, all of it the very last)
        def alt_key(k):
            pal, ix = L.pal_of(k), L.gbc_index(k)
            cs = [pal[i] & 0xFFF for row in ix for i in row]
            e = [sum(min(dist(c, q) for q in pals[P] if q or not c) for c in cs) for P in (0, 1)]
            return (e[1] < e[0]) + (set(cs) == {alt})
        keys.sort(key=lambda k: (alt_key(k), k))
        ks = [alt_key(k) for k in keys]
        altn = ks.index(1)
        altf = ks.index(2) if 2 in ks else 0xFF
        assert ks.count(2) <= 1
    num = {}
    ent = [bytearray() for _ in range(NP)]
    dyn = end or bid in DYN_ARENA or li == PLANE_LEVEL
    major, gcnt = {}, Counter()
    area_n = Counter(area.values())
    cells = {}
    for k in keys:
        pal = L.pal_of(k)
        ix = L.gbc_index(k)
        cols = [[pal[i] & 0xFFF for i in row] for row in ix]
        cells[k] = cols
        num[k] = len(num)
        if dyn:                                 # (its main colour: the classes, the arena's 8 main colours)
            m = Counter(c for row in cols for c in row).most_common(1)[0][0]
            major[k] = m
            gcnt[m] += area_n[k]
            continue
        for P in range(NP):
            js = [i for i in range(4) if bid not in FREE or pals[P][i]]     # (the sky's blue never as the black)
            ent[P] += gb_tile_rows([[min(js if c else range(4), key=lambda i: (dist(c, pals[P][i]), i)) for c in row]
                                    for row in cols])
    assert len(num) <= 0xF0, len(num)
    gcols = [c for c, _ in gcnt.most_common()]
    cls = {}
    for c in gcols:                             # (8 classes: the most cells' main colours, the rest as the nearest)
        cls[c] = gcols.index(c) if gcols.index(c) < 8 else min(range(8), key=lambda i: dist(c, gcols[i]))
    gcols = gcols[:8]
    if dyn:
        # an arena of several colours: each boss palette's colour 0 is set row by row (bow.s bw_row: the class
        # with the fewest wrong pixels in the row's cells under that palette, from the error tables; boss.s
        # bo_rwb, view.s rw_ev: written before each row). For each palette P and class z the arena's cells (then
        # one plain cell of each class) with the class's colour as 0 and the other colours as the nearest of
        # it and P's colours 1-3 ('ae P_z'); 'er P': for each cell 8 bytes, the wrong pixels with each class
        plain = {k for k in keys if all(c == major[k] for row in cells[k] for c in row)}
        tiles = [cells[k] for k in keys] + [[[c] * 8 for _ in range(8)] for c in gcols]
        NC = len(gcols)

        def sky(c, pc):                   # an arena pixel's number; the plane: the sky's colours as the row's
            js = [i for i in range(4) if li != PLANE_LEVEL or i == 0 or pc[i] == 0xFFF]     # colour or white only
            return min(js, key=lambda i: (dist(c, pc[i]), i))
        for P in range(NP):
            er = bytearray()
            for t in tiles:
                for z in range(8):
                    if z >= NC:
                        er.append(255)
                        continue
                    zc = gcols[z]
                    pc = [zc] + list(pals[P][1:])
                    n = sum(pc[sky(c, pc)] != c for row in t for c in row)
                    if li == PLANE_LEVEL and zc == 0xFFF and 0xFFF in pc[1:]:    # (white as the row's: only when
                        n += 2                              #   the palette has none: the blue comes along soon)
                    er.append(-(-n * (255 // CW) // 64))    # (scaled: a row's sum of CW cells never reaches 255,
                                                            #   bw_cnt's saturating sums tied at 255 took class 0)
            out['er%d' % P] = bytes(er)
            for z in range(NC):
                zc = gcols[z]
                pc = [zc] + list(pals[P][1:])
                ae = bytearray()
                for t in tiles:
                    ae += gb_tile_rows([[0 if c == zc else sky(c, pc) for c in row] for row in t])
                out['ae%d_%d' % (P, z)] = bytes(ae)
        out['nc'] = NC
        out['nt'] = len(num)
    else:
        for P in range(NP):
            out['ae%d' % P] = bytes(ent[P]) + (bytes(REV8[v] for v in ent[P]) if NF == 1 else b'')      # (then mirrored)
        plain = {k for k, n in num.items() if not any(any(ent[P][16 * n:16 * n + 16]) for P in range(NP))}
    gx0, gx1 = min(c[0] for c in area), max(c[0] for c in area)
    gy0, gy1 = min(c[1] for c in area), max(c[1] for c in area)
    GW, GH = gx1 - gx0 + 1, gy1 - gy0 + 1
    m = MARGIN.get(bid, 0)
    gx0, GW, GH = gx0 - m, GW + 2 * m, GH + min(m, 9)
    assert gx0 >= 0
    assert GW <= 4095 and GH <= 255 and GW * GH <= 0x4000 - 64 - (16 + 144 if dyn else 0)
    # the grid: arena cell numbers; $FE (an arena of several colours: $F0 + its class) a cell all of its main
    # colour, $FF outside
    plainb = (lambda k: 0xF0 + cls[major[k]]) if dyn else (lambda k: 0xFE)
    out['gr'] = bytes((plainb(area[(x, y)]) if area[(x, y)] in plain else num[area[(x, y)]]) if (x, y) in area else 0xFF
                      for y in range(gy0, gy0 + GH) for x in range(gx0, gx0 + GW))
    if dyn:                                     # after the grid: the classes' colours (RGB555, 8); build.py adds the
        tb = bytearray(16)                      #   table of the 'ae P_z' places (D_GC: after the colours)
        for n, c in enumerate(gcols):
            v = rgb555(c)
            tb[2 * n:2 * n + 2] = bytes([v & 255, v >> 8])
        out['gc'] = len(out['gr']) + 16
        out['gr'] = out['gr'] + bytes(tb)
    # the step's tiles as made when the arena under them is their palette's colour 0 ('tq'): for each picture, sub-cell
    # X and Y offset the cells holding boss pixels, one after the other; and for each picture and X offset a block of
    # their lists: 8 pointers (by the Y offset), then the lists. A list's record: cell row (the end: $FF), cell column,
    # the cell's attribute (boss palette K + P, VRAM bank 1, counted), 3 P | P << 4 (bit 7: all of the cell is the
    # boss: no arena under it), and when not all boss the cell's place in the grid (row * GW + column). The pointers
    # are relative to the block (out['rel...']: where they are).
    # The mirror image: the same tiles turned by the attribute (its X offset sx: those of (8 - sx) & 7, the columns
    # from the other side), its own lists after the others in the same block, the arena's cells mirrored to match
    # (after the others in each 'ae'). Not over an arena of several colours (pictures of its own there).
    # A map with frames (the plane): the lists for all its frames, the tiles for each.
    flips = (0, 1) if NF == 1 and not end else (0,)
    share = NF == 1 and not dyn
    seqs = {}
    rmps = [{l: remap(l, P) for l in lines} for P in range(NP)]

    def cells_at(imgs, sx, sy):
        """the cells of the pictures imgs at an offset: (row, column, P, all boss, most boss pixels, its tiles)"""
        recs = []
        for cr in range(CH):
            for cc in range(CW):
                pxs = []
                for img in imgs:
                    px = []
                    for y in range(8):
                        for x in range(8):
                            iy, ix = cr * 8 + y - sy, cc * 8 + x - sx
                            if 0 <= iy < H * 8 and 0 <= ix < W * 8 and img[iy][ix]:
                                px.append(img[iy][ix])
                    pxs.append(px)
                if not any(pxs):
                    continue
                allpx = [q for px in pxs for q in px]
                nf = sum(64 - len(px) for px in pxs) if cell_cost else 0
                P = min([P for P in range(NP) if P != 1 or bid not in FREE], key=lambda P: (sum(dist(b.lines[l][v - 1], pals[P][remap(l, P)[v]])
                                                     for l, v in allpx) + nf * cell_cost(pals[P][1:]) if nf else
                                                  sum(dist(b.lines[l][v - 1], pals[P][remap(l, P)[v]]) for l, v in allpx), P))
                full = all(len(px) == 64 for px in pxs)
                tl = []
                for img in imgs:
                    rows = []
                    for y in range(8):
                        row = []
                        for x in range(8):
                            iy, ix = cr * 8 + y - sy, cc * 8 + x - sx
                            q = img[iy][ix] if 0 <= iy < H * 8 and 0 <= ix < W * 8 else None
                            row.append(rmps[P][q[0]][q[1]] if q else 0)
                        rows.append(row)
                    tl.append(gb_tile_rows(rows))
                recs.append((cr, cc, P, full, max(len(px) for px in pxs), tl))
        if share:                               # (those with the arena under them first, 56 at most: BW_BUF)
            part = [r for r in recs if not r[3]]
            if len(part) > 56:
                drop = sorted(part, key=lambda r: r[4])[:len(part) - 56]
                part = [r for r in part if r not in drop]
            recs = part + [r for r in recs if r[3]]
        return recs

    def cell_list(recs, sx, mirror):
        """the list for the cells; mirror: for the mirror image (shown at the X offset (8 - sx) & 7)"""
        d = bytearray()
        for cr, cc, P, full, most, _ in recs:
            if mirror:
                cc = (W if sx == 0 else CW) - 1 - cc
            d += bytes([cr, cc, (K + P) | 0x18 | (0x20 if mirror else 0), 3 * P | P << 4 | (0x80 if full else 0)])
            if not full:
                g = cr * GW + cc                # (< $4000; bits 14-15: the boss's pixels in the cell)
                g |= min(3, (most - 1) // 8) << 14
                d += bytes([g & 255, g >> 8])
        d.append(0xFF)
        return bytes(d)
    sbase = 0
    for f in ((0,) if share else flips):
        imgs = [b.image(bool(f), frame=k) for k in range(NF)]
        for sx in range(8):
            blob, rel = bytearray(32 if share else 16), []
            at = [cells_at(imgs, sx, sy) for sy in range(8)]
            nmax = max([nmax] + [len(r) for r in at])
            for m in ((0, 1) if share else (0,)):
                for sy in range(8):
                    o = 16 * m + 2 * sy
                    blob[o:o + 2] = bytes([len(blob) & 255, len(blob) >> 8])
                    rel.append(o)
                    blob += cell_list(at[sy], sx, m)
            for sy in range(8):
                for k in range(NF):
                    seqs[((k if NF > 1 else f) * 8 + sx) * 8 + sy] = b''.join(r[5][k] for r in at[sy])
            assert len(blob) <= 0x4000, 'boss lists: more than a bank (%d)' % len(blob)
            out['st%d%d' % (f, sx)] = bytes(blob)
            out['rel%d%d' % (f, sx)] = rel
    # the step's tiles in ROM (bow.s, boss.s bw_tup: general DMA): sequence J = (frame or flip x 8 + sx) x 8
    # + sy, NSQ tiles each (the list's order), Q of them a bank
    nsq = nmax
    SEQ = nsq * 16
    Q = 0x4000 // SEQ
    nj = max(seqs) + 1
    tqb = []
    for j in range(nj):
        if j % Q == 0:
            tqb.append(bytearray())
        t = seqs.get(j, b'')
        tqb[-1] += t + bytes(SEQ - len(t))
    out['tq'] = [bytes(x) for x in tqb]
    out['tqq'] = Q
    # more pictures (Last Utopia's boss turning), each at one Y offset: a part of a bank each by X offset (picture - 1)
    # x 8 + sx, PSZ bytes: the list's address and the mirror image's, the tiles from 16 on, the lists
    npic, psz, pics = getattr(b, 'npic', 1), 0, []
    if npic > 1:
        at = [cells_at([b.image(frame=k)], sx, b.pic_sy) for k in range(1, npic) for sx in range(8)]
        n1 = max(len(r) for r in at)
        nmax = max(nmax, n1)
        ls = [(cell_list(r, i % 8, 0), cell_list(r, i % 8, 1)) for i, r in enumerate(at)]
        psz = (16 + 16 * n1 + max(len(a) + len(c) for a, c in ls) + 15) & ~15
        q = 0x4000 // psz
        for i, r in enumerate(at):
            if i % q == 0:
                pics.append(bytearray())
            o = 0x4000 + len(pics[-1]) + 16 + 16 * n1
            o2 = o + len(ls[i][0])
            d = bytes([o & 255, o >> 8, o2 & 255, o2 >> 8]) + bytes(12)
            d += (b''.join(x[5][0] for x in r)).ljust(16 * n1, b'\0') + ls[i][0] + ls[i][1]
            pics[-1] += d.ljust(psz, b'\0')
        out['pics'], out['picq'] = [bytes(x) for x in pics], q
    assert nmax <= (79 if share else 58), 'boss map: more cells than the buffers hold (%d)' % nmax
    assert not dyn or (nmax <= 45 and CH <= 7 and NP <= 6), 'an arena of several colours: BW_BUF / BW_RS, BW_RC'
    pb = bytearray()
    for P in pals + deads:
        for c in P:
            v = rgb555(c)
            pb += bytes([v & 255, v >> 8])
    out['dir'] = dict(W=W, H=H, CW=CW, CH=CH, A=b.ax, C=b.cy, K=K, NP=NP, SR=SR, pals=bytes(pb),
                      nl=len(lines), nae=len(num), altn=altn, altf=altf, bid=bid, nmax=nmax, gx0=gx0, gy0=gy0, GW=GW, GH=GH,
                      own=bytes(16 + l & 255 for l in plines), flips=flips, frames=NF, share=share, nsq=nsq, psz=psz)
    return out


def boss_palettes(b, arena_col, nb):
    """nb GBC palettes [arena colour, c1, c2, c3]: the lines the map uses (most pixels first), then
    extra ones mixing the lines' colours slot by slot to help cells holding several lines"""
    used = Counter(l for row in b.image() for p in row if p for l in [p[0]])
    lines = [l for l, _ in used.most_common()]
    pals = [(l, [arena_col] + list(b.lines[l])) for l in lines[:nb]]
    return pals, lines
