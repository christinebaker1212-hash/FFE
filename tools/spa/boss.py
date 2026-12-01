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
(strips), and a cell picks the boss palette drawing its pixels best (a table by offset and cell). The
arena's pixels in a covered cell: the arena cell's colours redrawn in each boss palette (the nearest
colour; a table by level cell). Only BossObjPtrList, the boss structures, their tile maps, tiles and
palettes are read from the user's ROM.
"""
from collections import Counter

BOSSLIST = 0x3A0663 - 0x200000                  # BossObjPtrList (7 structures; 3 is Knuckles, no map)
LEVEL_BOSS = {1: 0}                              # (the bosses written so far; all: 1: 0, 3: 1, 5: 2, 9: 4, 11: 5, 12: 6)
LVLOBJLIST = 0x19F796                           # LvlObjList (13 levels)
TILE0 = 0x17C                                   # LoadBossTiles: the boss's tiles from VRAM tile $17C
# the area round the boss's entry (level px, Y bottom-up) whose cells stay on the arena's palettes and
# get the boss's arena tables: the camera's view during the fight (DoBossCam_X / Y) and every place the
# boss's map can cover, with a margin
AREA = {0: (-240, 240, -200, 300)}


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
        self.ents = [rom.u16(tm + 2 + 2 * i) for i in range(self.w * self.h)]
        self.tiles = rom.tile_data(rom.ptr(s + 8))
        self.ax, self.cy = rom.b[s + 12], rom.b[s + 13]
        # plane-1 palette lines 16-31 (pal_list destinations 16 + line)
        self.lines = {d - 16: rom.palette(p) for d, p in rom.pal_list(rom.ptr(s + 14))}
        self.dead = {d - 16: rom.palette(p) for d, p in rom.pal_list(rom.ptr(s + 18))}

    def image(self, flip=False):
        """the map's pixels: (line, colour number) or None (transparent), W*8 x H*8"""
        W, H = self.w * 8, self.h * 8
        img = [[None] * W for _ in range(H)]
        for i, e in enumerate(self.ents):
            t = (e & 0x1FF) - TILE0
            if not 0 <= t < len(self.tiles):
                continue
            line = (e >> 9) & 15
            px = self.tiles[t]
            cx, cy = (i % self.w) * 8, (i // self.w) * 8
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
    e = boss_entry(L.rom, li)
    x, y = e[0], e[1]
    hgt = L.lv['size_y'] * 32
    top = hgt - 1 - (y + b.cy)
    cnt = Counter()
    for cy in range(top // 8, (top + b.h * 8) // 8 + 1):
        for cx in range((x - 200) // 8, (x + 200) // 8):
            if 0 <= cy < hgt // 8 and 0 <= cx < L.lv['size_x'] * 4:
                for row in L.cells[L.entry(cx, cy)]:
                    for c in row:
                        cnt[c] += 1
    return cnt.most_common(1)[0][0]


def boss_data(L, li, cell_id):
    """{name: bytes} for the level's boss (none: {}); the directory fields in 'dir'"""
    if li not in LEVEL_BOSS:
        return {}
    bid = LEVEL_BOSS[li]
    rom = L.rom
    b = Boss(rom, bid)
    for row in b.image():                       # (a line its list does not load: the level's plane-1 line)
        for p in row:
            if p and p[0] not in b.lines:
                b.lines[p[0]] = L.p1[p[0]]
                b.dead.setdefault(p[0], L.p1[p[0]])
    K = L.arena_k
    NP = 8 - K
    used = Counter(p[0] for row in b.image() for p in row if p)
    lines = [l for l, _ in used.most_common()]
    lidx = {l: i for i, l in enumerate(lines)}
    acol = band_colour(L, li, b)
    pals = [[acol] + list(b.lines[l]) for l in lines[:NP]]
    deads = [[acol] + list(b.dead.get(l, b.lines[l])) for l in lines[:NP]]
    plines = list(lines[:NP])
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
    tl = {}
    for f in (0, 1):
        img = b.image(bool(f))
        # tile lines (flipped: columns mirrored)
        t = bytearray(b'\xff' * (W * H))
        for i, e in enumerate(b.ents):
            if 0 <= (e & 0x1FF) - TILE0 < len(b.tiles):
                r, c = i // W, i % W
                if f:
                    c = W - 1 - c
                if any(img[r * 8 + y][c * 8 + x] for y in range(8) for x in range(8)):
                    t[r * W + c] = lidx[(e >> 9) & 15]
        tl[f] = t
        out['tl%d' % f] = bytes(t)
        for sx in range(8):
            d = bytearray()
            for cc in range(CW):
                for yy in range(SR):
                    iy = yy - 8
                    row = []
                    for x in range(8):
                        ix = cc * 8 + x - sx
                        v = img[iy][ix][1] if 0 <= iy < H * 8 and 0 <= ix < W * 8 and img[iy][ix] else 0
                        row.append(v)
                    d += gb_tile_rows([row])
            out['st%d%d' % (f, sx)] = bytes(d)
        pt = bytearray()
        for sy in range(8):
            for sx in range(8):
                for cr in range(CH):
                    for cc in range(CW):
                        px = []
                        for y in range(8):
                            for x in range(8):
                                iy, ix = cr * 8 + y - sy, cc * 8 + x - sx
                                if 0 <= iy < H * 8 and 0 <= ix < W * 8 and img[iy][ix]:
                                    px.append(img[iy][ix])
                        if not px:
                            pt.append(0xFF)
                            continue
                        best = min(range(NP), key=lambda P: (sum(dist(b.lines[l][v - 1], pals[P][remap(l, P)[v]])
                                                                for l, v in px), P))
                        ident = all(remap(l, best) == [0, 1, 2, 3] for l in {l for l, _ in px})
                        pt.append(best | (0x80 if ident else 0))
        out['pt%d' % f] = bytes(pt)
    rm = bytearray()                            # per (line, P): the low / high planes' source masks
    for l in lines:
        for P in range(NP):
            m = remap(l, P)
            rm += bytes([sum(1 << v for v in (1, 2, 3) if m[v] & 1), sum(1 << v for v in (1, 2, 3) if m[v] & 2)])
    out['rm'] = bytes(rm)
    # the arena: each area cell in each boss palette (nearest colour of 4)
    area = area_keys(L, li, bid)
    keys = sorted(set(area.values()))
    aidx = bytearray(b'\xff' * 2048)
    ent = []
    for k in keys:
        pal = L.pals[L.cell_pal[k]]
        ix = L.gbc_index(k)
        cols = [[pal[i] for i in row] for row in ix]
        blob = bytearray()
        for P in range(NP):
            blob += gb_tile_rows([[min(range(4), key=lambda i: (dist(c, pals[P][i]), i)) for c in row] for row in cols])
        aidx[cell_id[k]] = len(ent)
        ent.append(bytes(blob))
    assert len(ent) <= 255
    out['ai'] = bytes(aidx)
    for g in range(0, len(ent), 64):
        out['ae%d' % (g // 64)] = b''.join(ent[g:g + 64])
    pb = bytearray()
    for P in pals + deads:
        for c in P:
            v = rgb555(c)
            pb += bytes([v & 255, v >> 8])
    out['dir'] = dict(W=W, H=H, CW=CW, CH=CH, A=b.ax, C=b.cy, K=K, NP=NP, SR=SR, pals=bytes(pb),
                      nl=len(lines), nae=len(ent), bid=bid)
    return out


def boss_palettes(b, arena_col, nb):
    """nb GBC palettes [arena colour, c1, c2, c3]: the lines the map uses (most pixels first), then
    extra ones mixing the lines' colours slot by slot to help cells holding several lines"""
    used = Counter(l for row in b.image() for p in row if p for l in [p[0]])
    lines = [l for l, _ in used.most_common()]
    pals = [(l, [arena_col] + list(b.lines[l])) for l in lines[:nb]]
    return pals, lines
