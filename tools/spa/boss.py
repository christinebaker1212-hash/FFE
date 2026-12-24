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
LEVEL_BOSS = {1: 0, 3: 1, 5: 2, 11: 5}                            # (the bosses written so far; all: 1: 0, 3: 1, 5: 2, 9: 4, 11: 5, 12: 6)
LVLOBJLIST = 0x19F796                           # LvlObjList (13 levels)
TILE0 = 0x17C                                   # LoadBossTiles: the boss's tiles from VRAM tile $17C
# the area round the boss's entry (level px, Y bottom-up) whose cells stay on the arena's palettes and
# get the boss's arena tables: the camera's view during the fight (DoBossCam_X / Y) and every place the
# boss's map can cover, with a margin
ARENA_K = {11: 3}                       # (the arena's palettes; the others 4: 8 less these are the boss's)
DYN_ARENA = {0, 2}                               # (bosses over an arena of several colours: the boss palettes'
                                                # colour 0 follows the arena under the boss: bow.s bw_col0)
AREA = {0: (-240, 240, -200, 300), 2: (-160, 160, -296, 32), 5: (130, 500, 0, 200)}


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
    pcl = 255

    def image(self, flip=False, frame=0):
        return map_image(self.ents, self.w, self.h, self.tiles, TILE0, flip)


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


def plane_sky(tri):
    """a cell's pixel beside the plane: the row's colour 0 is the sky's blue or the clouds' white; when it is the blue,
    white needs a place among the palette's three (tri), else the cloud shows as a grey or yellow box"""
    return 0.2 * min(dist(0xFFF, c) for c in tri)


def plane_pals(b, n):
    """the plane's n palettes (3 colours each, colour 0 the sky's): its own six lines have white in three only, so most
    cells on its edge could show the blue or the white, not both. The n triples of its colours that draw its cells at
    every offset, with the sky beside them, closest (a local search)"""
    from itertools import combinations
    cols = sorted({c for l in {p[0] for f in range(b.frames) for row in b.image(frame=f) for p in row if p}
                   for c in b.lines[l]})
    use = Counter()                             # (a cell's colours, its free pixels) -> how often
    for f in range(b.frames):
        im = b.image(frame=f)
        for sy in range(8):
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
    err = {t: [w * (sum(k * min(dist(c, q) for q in t) for c, k in px) + nf * plane_sky(t))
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


def boss_data(L, li, cell_id):
    """{name: bytes} for the level's boss (none: {}); the directory fields in 'dir'"""
    rom = L.rom
    if li == PLANE_LEVEL:
        bid = 7                                 # (the plane: after the 7 bosses)
        b = Plane(rom)
    elif li in LEVEL_BOSS:
        bid = LEVEL_BOSS[li]
        b = Boss(rom, bid)
    else:
        return {}
    NF, PCL = b.frames, b.pcl
    for row in [r for f in range(NF) for r in b.image(frame=f)]:                       # (a line its list does not load: the level's plane-1 line)
        for p in row:
            if p and p[0] not in b.lines:
                b.lines[p[0]] = [c & 0xFFF for c in L.p1[p[0]]]     # (without convert.py's cycle tags)
                b.dead.setdefault(p[0], b.lines[p[0]])
    K = L.arena_k
    NP = 8 - K
    used = Counter(p[0] for f in range(NF) for row in b.image(frame=f) for p in row if p)
    lines = [l for l, _ in used.most_common()]
    lidx = {l: i for i, l in enumerate(lines)}
    acol = band_colour(L, li, b)
    pals = [[acol] + list(b.lines[l]) for l in lines[:NP]]
    deads = [[acol] + list(b.dead.get(l, b.lines[l])) for l in lines[:NP]]
    plines = list(lines[:NP])
    if li == PLANE_LEVEL:                       # (palettes for its cells over the clouds: plane_pals)
        pals = [[acol] + list(p) for p in plane_pals(b, NP)]
        deads = [list(p) for p in pals]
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
    area = area_keys(L, li, bid)
    keys = sorted(set(area.values()))
    num = {}
    ent = [bytearray() for _ in range(NP)]
    dyn = bid in DYN_ARENA or li == PLANE_LEVEL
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
            ent[P] += gb_tile_rows([[min(range(4), key=lambda i: (dist(c, pals[P][i]), i)) for c in row] for row in cols])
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
            out['ae%d' % P] = bytes(ent[P])
        plain = {k for k, n in num.items() if not any(any(ent[P][16 * n:16 * n + 16]) for P in range(NP))}
    gx0, gx1 = min(c[0] for c in area), max(c[0] for c in area)
    gy0, gy1 = min(c[1] for c in area), max(c[1] for c in area)
    GW, GH = gx1 - gx0 + 1, gy1 - gy0 + 1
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
    # for each flip and sub-cell X offset a block (in one bank): 8 pointers (by the Y offset) to the
    # lists of the cells holding boss pixels, the lists, then the strips: for each boss palette, the
    # map's pixels as that palette's colour numbers by cell column (CW) and pixel row (SR: 8 rows of
    # margin above and below).
    # A list's record: cell row (the end: $FF), cell column, the cell's attribute (boss palette K + P,
    # VRAM bank 1, counted), the address of its 8 rows in its palette's strip, 3 P (bit 7: all of the
    # cell is the boss: no arena under it), and when not all boss the cell's place in the grid
    # (row * GW + column). The addresses are relative to the block (out['rel...']: where they are).
    # (a map with frames, the plane: one block per X offset, the cell lists for all its frames, the strips of
    # the columns before PCL once, then those from PCL on for each frame: the compositor adds the frame's
    # offset PS to a record's strip address when its column is PCL or more)
    NCP = max(0, CW - PCL) if NF > 1 else 0     # (the frames' own columns)
    NCB = CW - NCP
    SSZ = NCB * SR * 2
    PS = NP * NCP * SR * 2
    flips = (0, 1) if NF == 1 else (0,)
    NFR = NF if NCP else 1                      # (the step's tiles in ROM, 'tq': by frame or by flip)
    seqs = {}
    rmps = [{l: remap(l, P) for l in lines} for P in range(NP)]
    for f in flips:
        imgs = [b.image(bool(f), frame=k) for k in range(NF)]
        for sx in range(8):
            recs = []
            for sy in range(8):
                d = bytearray()
                n = 0
                tq = [bytearray() for _ in range(NFR)]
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
                        n += 1
                        allpx = [q for px in pxs for q in px]
                        nf = sum(64 - len(px) for px in pxs) if li == PLANE_LEVEL else 0
                        P = min(range(NP), key=lambda P: (sum(dist(b.lines[l][v - 1], pals[P][remap(l, P)[v]])
                                                             for l, v in allpx) + nf * plane_sky(pals[P][1:]), P))
                        if cc < NCB:
                            st = P * SSZ + cc * SR * 2 + (8 * cr + 8 - sy) * 2
                        else:
                            st = NP * SSZ + (P * NCP + cc - NCB) * SR * 2 + (8 * cr + 8 - sy) * 2
                        full = all(len(px) == 64 for px in pxs)
                        for k in range(NFR):            # (its tile as made when the arena under it is
                            img = imgs[k if cc >= NCB else 0]   # its palette's colour 0)
                            rows = []
                            for y in range(8):
                                row = []
                                for x in range(8):
                                    iy, ix = cr * 8 + y - sy, cc * 8 + x - sx
                                    q = img[iy][ix] if 0 <= iy < H * 8 and 0 <= ix < W * 8 else None
                                    row.append(rmps[P][q[0]][q[1]] if q else 0)
                                rows.append(row)
                            tq[k] += gb_tile_rows(rows)
                        d += bytes([cr, cc, (K + P) | 0x18, st & 255, st >> 8, 3 * P | P << 4 | (0x80 if full else 0)])
                        if not full:
                            g = cr * GW + cc            # (< $4000; bits 14-15: the boss's pixels in the cell)
                            g |= min(3, (max(len(px) for px in pxs) - 1) // 8) << 14
                            d += bytes([g & 255, g >> 8])
                d.append(0xFF)
                nmax = max(nmax, n)
                recs.append(bytes(d))
                for k in range(NFR):
                    seqs[((k if NFR > 1 else f) * 8 + sx) * 8 + sy] = bytes(tq[k])
            blob = bytearray(16)
            rel = []
            for sy in range(8):
                blob[2 * sy:2 * sy + 2] = bytes([len(blob) & 255, len(blob) >> 8])
                rel.append(2 * sy)
                blob += recs[sy]
            sbase = len(blob)
            for sy in range(8):                     # (the strips' addresses: + the strips' place)
                o = blob[2 * sy] | blob[2 * sy + 1] << 8
                while blob[o] != 0xFF:
                    v = (blob[o + 3] | blob[o + 4] << 8) + sbase
                    blob[o + 3:o + 5] = bytes([v & 255, v >> 8])
                    rel.append(o + 3)
                    o += 6 if blob[o + 5] & 0x80 else 8

            def strip(img, P, cc):
                rmp = {l: remap(l, P) for l in lines}
                out = bytearray()
                for yy in range(SR):
                    iy = yy - 8
                    row = []
                    for x in range(8):
                        ix = cc * 8 + x - sx
                        p = img[iy][ix] if 0 <= iy < H * 8 and 0 <= ix < W * 8 else None
                        row.append(rmp[p[0]][p[1]] if p else 0)
                    out += gb_tile_rows([row])
                return out
            for P in range(NP):
                for cc in range(NCB):
                    blob += strip(imgs[0], P, cc)
            for k in range(NF if NCP else 0):
                for P in range(NP):
                    for cc in range(NCB, CW):
                        blob += strip(imgs[k], P, cc)
            assert len(blob) <= 0x4000, 'boss strips: more than a bank (%d)' % len(blob)
            out['st%d%d' % (f, sx)] = bytes(blob)
            out['rel%d%d' % (f, sx)] = rel
    assert nmax <= 58, 'boss map: more cells than the buffers hold'
    # the step's tiles in ROM (bow.s, boss.s bw_tup: one general DMA): sequence J = (frame or flip x 8 + sx) x 8
    # + sy, NMAX tiles each (the list's order), Q of them a bank
    SEQ = nmax * 16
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
    assert not dyn or (nmax <= 45 and CH <= 7 and NP <= 6), 'an arena of several colours: BW_BUF / BW_RS, BW_RC'
    pb = bytearray()
    for P in pals + deads:
        for c in P:
            v = rgb555(c)
            pb += bytes([v & 255, v >> 8])
    out['dir'] = dict(W=W, H=H, CW=CW, CH=CH, A=b.ax, C=b.cy, K=K, NP=NP, SR=SR, pals=bytes(pb),
                      nl=len(lines), nae=len(num), bid=bid, nmax=nmax, gx0=gx0, gy0=gy0, GW=GW, GH=GH,
                      own=bytes(16 + l for l in plines), flips=flips, pcl=NCB if NCP else 255, ps=PS)
    return out


def boss_palettes(b, arena_col, nb):
    """nb GBC palettes [arena colour, c1, c2, c3]: the lines the map uses (most pixels first), then
    extra ones mixing the lines' colours slot by slot to help cells holding several lines"""
    used = Counter(l for row in b.image() for p in row if p for l in [p[0]])
    lines = [l for l, _ in used.most_common()]
    pals = [(l, [arena_col] + list(b.lines[l])) for l in lines[:nb]]
    return pals, lines
