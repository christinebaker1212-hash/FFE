"""The towns' moving water (owner, 2026-12-03: "re-use FF1's town water ... for all towns"): FF1's
(tools/gbn/build.py town_water / town_water2) on FF3's towns, all from the user's ROM at build time.

FF3's towns (tileset 4) draw their water with one open-water tile (the tile of the water metatile
whose four quarters are the same tile: $01) and edge tiles beside it (the shore's shadow $0D, its
corner $1D, the shore line over the water $5A / $5B, ...): every tile of tileset 4's water
metatiles (property byte 1 = $22) that nothing else in the tileset uses. The open water moves as
FF1's town water: two bands of 4 lines, each a pixel sideways per 16 frames, the bands 8 frames
apart; 64 steps, one per 4 frames. The water in shadow ($0D: one dark colour with water-coloured
dots) moves the same way (FF1's shadowed canal, town_water2); in a tile sharing a metatile with it
(the shadow's corner $1D) each row shows, up to its last shadow pixel, the shadow's moving picture,
after it the water's. In any other edge tile (the shore line $5A / $5B) each row keeps what lies
between its first and last non-water pixel and its water on either side shows the moving picture;
a row with no dry pixel moves whole. Water pixels are those with a colour value the open-water
tile uses (its palette is the water metatiles'). The moving pictures are each tile's own (where a
row's other part is needed, the open water's / the shadow's pixels fill it), so step 0 is every
tile as drawn: the water starts at step 0 after each load or menu (wsel.s wt_sel) without a jump.

A town's tiles come from its graphics subset (data.py bg_chr), so the pictures are made per subset
("variant"). Bank layout (TWAT_BANK0 + v // 2, k = v % 2): $4000 + $80 k the variant's 64 list
pointers; $4100 + $100 k each tile's water for the reflection (src/refl.s: 0 none, 1 all, n the mask
n - 2), $4300 + $10 k the water's BG palette, $4400 + $100 k the masks (8 row bytes, bit 7 the left
column); from $4600 the lists: records (VRAM bank 0 address $8000 + 16 t, bit 0 set: 16 bytes follow), a zero
word ends one (staged in WRAM by src/wsel.s tw_stage, sent in the V-Blank by src/reflv.s, at most 6 tiles). Map entries: byte 14 the
bank (0: no moving water), byte 15 the table's page offset (low byte of $4000 + $80 (v % 2))."""

WATER_P1 = 0x22
TOWN_TS = 4
PER_BANK = 2
LISTS = 0x4600              # (the lists after the tables)


def dec(t):
    return [[(t[2 * y] >> (7 - x) & 1) | (t[2 * y + 1] >> (7 - x) & 1) << 1 for x in range(8)]
            for y in range(8)]


def enc(px):
    out = bytearray()
    for row in px:
        out += bytes([sum((v & 1) << (7 - x) for x, v in enumerate(row)),
                      sum((v >> 1) << (7 - x) for x, v in enumerate(row))])
    return bytes(out)


def shift_of(j, y):
    """FF1's town water: the band of row y's offset at step j (0-63)"""
    return ((j + 3 - 2 * (y // 4)) // 4) % 8


def water_tiles(ts, used):
    """tileset 4's water in maps using the metatiles `used`: (the open-water tile, the edge tiles
    - those no other used metatile has)"""
    Q = ('tl', 'tr', 'bl', 'br')
    wm = [m for m in range(256) if ts['p1'][m] == WATER_P1]
    open_ = {ts['tl'][m] for m in wm if len({ts[q][m] for q in Q}) == 1}
    assert len(open_) == 1, 'twater: open water tiles %r' % open_
    t0 = open_.pop()
    wu = [m for m in wm if m in used]
    other = {ts[q][m] for m in used if m not in wm for q in Q}
    edges = sorted({ts[q][m] for m in wu for q in Q} - {t0} - other)
    pals = {ts['attr'][m] & 3 for m in wm}
    assert len(pals) == 1, 'twater: water palettes %r' % pals
    shares = {}
    for m in wu:
        q = {ts[k][m] for k in Q}
        for t in q:
            shares.setdefault(t, set()).update(q - {t})
    return t0, edges, shares


def pictures(gb, t0, edges, shares):
    """{tile: 64 GB tiles} for one variant (gb: its 256 GB tiles; shares: tile -> the tiles sharing a
    water metatile with it)"""
    src = dec(gb[16 * t0:16 * t0 + 16])
    wv = {v for r in src for v in r}
    mov = lambda img, j: [[img[y][(x - shift_of(j, y)) % 8] for x in range(8)] for y in range(8)]
    out = {t0: [enc(mov(src, j)) for j in range(64)]}
    shade = {}                                     # water in shadow: one dry colour (3/4 of it at
    for t in edges:                                #   least), the rest water colours - FF1's
        px = dec(gb[16 * t:16 * t + 16])           #   shadowed canal, moving as the water
        n = {}
        for r in px:
            for v in r:
                n[v] = n.get(v, 0) + 1
        dom = max(n, key=n.get)
        if dom not in wv and n[dom] >= 48 and all(v == dom or v in wv for v in n):
            shade[t] = (px, dom)
            out[t] = [enc(mov(px, j)) for j in range(64)]
    for t in edges:
        if t in shade:
            continue
        px = dec(gb[16 * t:16 * t + 16])
        sh = next((shade[u] for u in sorted(shares.get(t, ())) if u in shade), None)
        if sh is not None:                         # FF1's corner: each row up to its last shadow
            simg, s = sh                           #   pixel the shadow's picture, after it the water's
            last = [max((x for x in range(8) if r[x] == s), default=-1) for r in px]
            so = [[px[y][x] if x <= last[y] else simg[y][x] for x in range(8)] for y in range(8)]
            wo = [[px[y][x] if x > last[y] else src[y][x] for x in range(8)] for y in range(8)]
            out[t] = [enc([[ms[y][x] if x <= last[y] else mw[y][x] for x in range(8)] for y in range(8)])
                      for ms, mw in ((mov(so, j), mov(wo, j)) for j in range(64))]
            continue
        keep = []                                  # an edge: each row keeps what lies between its
        for r in px:                               #   first and last dry pixel
            dry = [x for x in range(8) if r[x] not in wv]
            keep.append(range(dry[0], dry[-1] + 1) if dry else range(0))
        if all(len(k) == 8 for k in keep):
            continue
        wo = [[px[y][x] if px[y][x] in wv else src[y][x] for x in range(8)] for y in range(8)]
        out[t] = [enc([[px[y][x] if x in keep[y] else m[y][x] for x in range(8)] for y in range(8)])
                  for m in (mov(wo, j) for j in range(64))]
    return out


def masks(gb, t0, edges):
    """{tile: 8 row bytes (bit 7 = column 0) of its water pixels} for the reflection (src/refl.s): the
    open water, the water in shadow and a tile of only those colours (the shadow's corner) whole; an
    edge tile's pixels outside each row's dry span"""
    src = dec(gb[16 * t0:16 * t0 + 16])
    wv = {v for r in src for v in r}
    out = {t0: bytes([255] * 8)}
    pxs = {t: dec(gb[16 * t:16 * t + 16]) for t in edges}
    shc = set()
    for t, px in pxs.items():
        n = {}
        for r in px:
            for v in r:
                n[v] = n.get(v, 0) + 1
        dom = max(n, key=n.get)
        if dom not in wv and n[dom] >= 48 and all(v == dom or v in wv for v in n):
            shc.add(dom)                           # (water in shadow: its dark colour)
    for t, px in pxs.items():
        if all(v in wv or v in shc for r in px for v in r):
            out[t] = bytes([255] * 8)
            continue
        rows = []
        for r in px:
            dry = [x for x in range(8) if r[x] not in wv and r[x] not in shc]
            rows.append(sum(128 >> x for x in range(8) if not dry or not dry[0] <= x <= dry[-1]))
        out[t] = bytes(rows)
    return out


def build(rom, nes2gb, group_world, bank0):
    """({bank: 16 KB}, {(group, map): (bank, page offset)}, info)"""
    ts = rom.tileset(TOWN_TS)
    wmt = {m for m in range(256) if ts['p1'][m] == WATER_P1}
    used, gbs, maps = {}, {}, {}
    for g in range(3):
        w = group_world(g)
        for mid in range(256):
            mp = rom.map_props(mid, w)
            if mp[0] >> 5 != TOWN_TS:
                continue
            sid = (w >= 2, rom.u8(0, (0x8D00 if w >= 2 else 0x8C00) + mid))
            lay = set(rom.layout(mid, w))
            used.setdefault(sid, set()).update(lay)        # (every town map with these tiles)
            if not lay & wmt:
                continue
            if sid not in gbs:
                c, _ = rom.bg_chr(mid, w)
                gbs[sid] = b''.join(nes2gb(c[16 * k:16 * k + 16]) for k in range(256))
            maps[(g, mid)] = sid
    order = sorted(gbs)
    var, msk = {}, {}
    for sid in order:
        t0, edges, shares = water_tiles(ts, used[sid])
        var[sid] = pictures(gbs[sid], t0, edges, shares)
        msk[sid] = masks(gbs[sid], t0, edges)
    wpal = {ts['attr'][m] & 3 for m in wmt}.pop()
    banks, where = {}, {}
    for v, sid in enumerate(order):
        b = bank0 + v // PER_BANK
        blob = banks.setdefault(b, bytearray(LISTS - 0x4000))
        tab = 0x80 * (v % PER_BANK)
        k = v % PER_BANK
        cls = bytearray(256)                       # the reflection's tables (refl.s)
        ml = []
        for t, m in sorted(msk[sid].items()):
            if m == bytes([255] * 8):
                cls[t] = 1
            else:
                if m not in ml:
                    ml.append(m)
                cls[t] = 2 + ml.index(m)
        assert len(ml) <= 32, 'twater: masks'
        blob[0x100 + 0x100 * k:0x200 + 0x100 * k] = cls
        blob[0x300 + 0x10 * k] = wpal
        for i, m in enumerate(ml):
            blob[0x400 + 0x100 * k + 8 * i:0x408 + 0x100 * k + 8 * i] = m
        pics = var[sid]
        assert len(pics) <= 6, 'twater: tiles per step (refl.s TW_MAX)'
        for j in range(64):
            at = 0x4000 + len(blob)
            blob[tab + 2 * j:tab + 2 * j + 2] = at.to_bytes(2, 'little')
            for t in sorted(pics):
                blob += (0x8000 + 16 * t + 1).to_bytes(2, 'little') + pics[t][j]
            blob += bytes(2)
        assert len(blob) <= 0x4000, 'twater: bank overflow'
        where[sid] = (b, tab)
    for b in banks:
        banks[b] = bytes(banks[b]) + bytes(0x4000 - len(banks[b]))
    ent = {k: where[s] for k, s in maps.items()}
    info = '%d variant(s), %d map(s); tiles moved per variant: %s' % (
        len(order), len(ent), ', '.join(' '.join('$%02X' % t for t in sorted(var[s])) for s in order))
    return banks, ent, info
