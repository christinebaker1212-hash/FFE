"""The world maps' moving water (owner, 2026-11-28: "use our animation logic from FF1, because that
logic animates coastlines properly too"): FF1's (tools/gbn/build.py water_anim) on FF3's world data,
all from the user's ROM at build time.

The open sea's 16 x 16 picture (the common metatile drawn with FF3's own sea tiles $22-$25) moves as
Final Fantasy Legend III's water, made finer: four bands of 4 lines, each a pixel sideways per 16
frames, in turn 4 frames apart (order 0, 2, 1, 3): 64 steps, one per 4 frames. The rivers' pictures
(the commonest all-water common metatile with other tiles, and FF3's own vertically animated tiles
$26 / $27) move downwards, a pixel per 16 frames (16 steps, two steps after the sea's band). Every
common world tile (< $70: never replaced by the menus' font) with water pixels is a slot: its water
pixels show the moving picture (the coast's, the river bank's), its land as drawn; the shore's foam
(light water reached from the land within 3 pixels) stays as drawn. A tile of a source picture
moves as itself wherever it is used (a river tile at a bank's corner); a tile used two ways is left
still. Worlds 0-3 share the common tiles and the water's palette (BG 2: colours 2, 3), so one set
of lists serves them; world 4 (under the sea) has no open water.

Bank layout (WATER_BANK): $4000 the slots' count, $4010 + 2 s the full list of step s (every slot at
the sea's step s and the rivers' step r(s) = ((s + 2) / 4) & 15), $4100 + 2 s the sea's step s (from
s - 1), $4180 + 2 r the rivers' step r (from r - 1); lists of records (VRAM bank 0 address, bit 0
set: 16 bytes, else 8; the bytes), a zero word ends one. The full lists may run into the next bank
(WATER_BANK + 1, + 2: the bank offset of the full list of step s at $4090 + s)."""

ORDER = (0, 2, 1, 3)
WORLDS = (0, 1, 2, 3)


def dec(t):
    """a GB tile (16 bytes) -> 8 x 8 values"""
    return [[(t[2 * y] >> (7 - x) & 1) | (t[2 * y + 1] >> (7 - x) & 1) << 1 for x in range(8)]
            for y in range(8)]


def enc(px):
    out = bytearray()
    for y in range(8):
        lo = hi = 0
        for x in range(8):
            v = px[y][x]
            lo |= (v & 1) << (7 - x)
            hi |= (v >> 1) << (7 - x)
        out += bytes([lo, hi])
    return bytes(out)


def img16(tl):
    q = [dec(t) for t in tl]
    return [[q[(y >= 8) * 2 + (x >= 8)][y & 7][x & 7] for x in range(16)] for y in range(16)]


def shift(img, j, vert):
    if vert:
        return [[img[(y - j) % 16][x] for x in range(16)] for y in range(16)]
    sh_b = [((j + 3 - ORDER[b]) // 4) % 16 for b in range(4)]
    return [[img[y][(x - sh_b[y // 4]) % 16] for x in range(16)] for y in range(16)]


def slots(rom, nes2gb):
    """tile -> (vertical, pictures: 64 or 16 GB tiles); info"""
    Q = ('tl', 'tr', 'bl', 'br')
    chrs, sets, maps, pals = {}, {}, {}, {}
    for w in WORLDS:
        sets[w] = rom.world_tileset(w)
        c = rom.world_chr(w)
        chrs[w] = b''.join(nes2gb(c[16 * i:16 * i + 16]) for i in range(256))
        maps[w] = rom.world_tilemap(w)
        pals[w] = rom.world_palettes(w)
    ct = chrs[0]                                   # (the common tiles: the same in every world)
    for w in WORLDS:
        assert chrs[w][:16 * 0x80] == ct[:16 * 0x80]
    tiles = lambda w, m: [sets[w][q][m] for q in Q]
    col = lambda w, m, v: pals[w][4 * (sets[w]['attr'][m] & 3) + v]
    pic = lambda w, m: [dec(ct[16 * t:16 * t + 16]) if t < 0x80 else None for t in tiles(w, m)]
    freq = {}
    for w in WORLDS:
        for v in maps[w]:
            freq[(w, v)] = freq.get((w, v), 0) + 1
    # the sources: the sea (tiles $22-$25), FF3's vertical tiles ($26 / $27), the river (the
    # commonest other all-water common metatile)
    sea = next(m for m in range(64) if tiles(0, m) == [0x22, 0x23, 0x24, 0x25])
    fall = next((m for m in range(64) if set(tiles(0, m)) == {0x26, 0x27}), None)
    wv = {v for t in pic(0, sea) for r in t for v in r}
    wcol = {w: {col(w, sea, v) for v in wv} for w in WORLDS}
    def nwater(w, m):
        p = pic(w, m)
        return sum(col(w, m, v) in wcol[w] for t in p if t for r in t for v in r)
    riv = max((m for m in range(64) if m not in (sea, fall) and all(t < 0x80 for t in tiles(0, m))
               and nwater(0, m) == 256 and not set(tiles(0, m)) & set(tiles(0, sea))),
              key=lambda m: sum(freq.get((w, m), 0) for w in WORLDS))
    srcs = {sea: False, riv: True}
    if fall is not None:
        srcs[fall] = True
    home = {}                                      # a source tile -> (its source, its corner)
    for s in srcs:
        for k, t in enumerate(tiles(0, s)):
            home.setdefault(t, (s, k))
    def kind_of(w, m):
        ts_ = set(tiles(w, m))
        for s in (riv, fall, sea):
            if s is not None and ts_ & set(tiles(0, s)):
                return s
        return None
    def nbr(w, m):                                 # (a coast with no source tile: its neighbours')
        c = {}
        t = maps[w]
        for i, v in enumerate(t):
            if v == m:
                y, x = i >> 8, i & 255
                for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                    k_ = kind_of(w, t[((y + dy) & 255) * 256 + ((x + dx) & 255)])
                    if k_ is not None:
                        c[k_] = c.get(k_, 0) + 1
        return max(c, key=c.get) if c else sea
    lum = lambda c: c & 0x30                       # (NES: the row is the brightness)
    out, bad, uses = {}, set(), 0
    for w in WORLDS:
        light = max(wcol[w], key=lum)
        for m in range(128):
            if not freq.get((w, m)) or any(t >= 0x70 for t in tiles(w, m)):
                continue
            n = nwater(w, m)
            if n < 64:                             # (marsh-like dashes: still)
                continue
            mimg = img16([ct[16 * t:16 * t + 16] for t in tiles(w, m)])
            mc = [[col(w, m, mimg[y][x]) for x in range(16)] for y in range(16)]
            foam = set()
            front = [(x, y) for y in range(16) for x in range(16) if mc[y][x] not in wcol[w]]
            for d in range(3):
                nxt = []
                for x, y in front:
                    for dx in (-1, 0, 1):
                        for dy in (-1, 0, 1):
                            a_, b_ = x + dx, y + dy
                            if 0 <= a_ < 16 and 0 <= b_ < 16 and mc[b_][a_] == light and (a_, b_) not in foam:
                                foam.add((a_, b_))
                                nxt.append((a_, b_))
                front = nxt
            src = kind_of(w, m)
            if src is None:
                src = nbr(w, m)
            for k, t in enumerate(tiles(w, m)):
                qy, qx = k >> 1, k & 1
                pure = all(mc[qy * 8 + y][qx * 8 + x] in wcol[w] for y in range(8) for x in range(8))
                mask = [[mc[qy * 8 + y][qx * 8 + x] in wcol[w] and (pure or (qx * 8 + x, qy * 8 + y) not in foam)
                         for x in range(8)] for y in range(8)]
                if not any(any(r) for r in mask):
                    continue
                s_, kk = home.get(t, (src, k))
                vert = srcs[s_]
                simg = img16([ct[16 * u:16 * u + 16] for u in tiles(0, s_)])
                px = dec(ct[16 * t:16 * t + 16])
                pics = []
                for j in range(16 if vert else 64):
                    sh = shift(simg, j, vert)
                    qy2, qx2 = kk >> 1, kk & 1
                    p_ = [[sh[qy2 * 8 + y][qx2 * 8 + x] if mask[y][x] else px[y][x] for x in range(8)]
                          for y in range(8)]
                    pics.append(enc(p_))
                uses += 1
                if t in out and out[t] != (vert, pics):
                    bad.add(t)
                out[t] = (vert, pics)
    for t in bad:
        del out[t]
    info = 'sea %d, river %d, fall %s, %d slots, still (used two ways): %s' % (
        sea, riv, fall, len(out), sorted('$%02X' % t for t in bad))
    return out, info


def banks(rom, nes2gb, bank0):
    """{bank: 16 KB} and the info line"""
    sl, info = slots(rom, nes2gb)
    b = [bytearray(b'\xff' * 0x4000) for _ in range(3)]
    b[0][0] = len(sl)
    def rec(t, half, data):                        # half: 0 rows 0-3, 1 rows 4-7, 2 whole
        a_ = 0x8000 + 16 * t + (8 if half == 1 else 0) + (1 if half == 2 else 0)
        return a_.to_bytes(2, 'little') + data
    pos = [0, 0x4200]
    def lst(recs):
        blob = b''.join(recs) + bytes(2)
        if pos[1] + len(blob) > 0x8000:
            pos[0] += 1
            pos[1] = 0x4200
            assert pos[0] < 3, 'water lists overflow'
        at = pos[1]
        b[pos[0]][at - 0x4000:at - 0x4000 + len(blob)] = blob
        pos[1] += len(blob)
        return pos[0], at
    for vert, n, index in ((False, 64, 0x4100), (True, 16, 0x4180)):
        for j in range(n):
            recs = []
            for t, (v_, pics) in sorted(sl.items()):
                if v_ != vert:
                    continue
                a_, p_ = pics[j], pics[j - 1]
                top, bot = a_[:8] != p_[:8], a_[8:] != p_[8:]
                if top and bot:
                    recs.append(rec(t, 2, a_))
                elif top:
                    recs.append(rec(t, 0, a_[:8]))
                elif bot:
                    recs.append(rec(t, 1, a_[8:]))
            bk, at = lst(recs)
            assert bk == 0, 'the step lists must stay in the first bank'
            b[0][index - 0x4000 + 2 * j:index - 0x4000 + 2 * j + 2] = at.to_bytes(2, 'little')
    for s in range(64):
        r = ((s + 2) // 4) & 15
        bk, at = lst([rec(t, 2, pics[r if v_ else s]) for t, (v_, pics) in sorted(sl.items())])
        b[0][0x10 + 2 * s:0x12 + 2 * s] = at.to_bytes(2, 'little')
        b[0][0x90 + s] = bk
    used = pos[0] + 1
    return {bank0 + i: bytes(b[i]) for i in range(used)}, info + ', %d bank(s)' % used
