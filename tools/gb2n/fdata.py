"""FF2 native field data, made at build time from the user's ROM (maps.py reads the formats; meanings
from the everything8215/ff2 disassembly). Nothing here holds game data: everything comes from the ROM
given, at build time.

- Raw metamaps: each normal map's 32 x 32 metatiles as 0D/9D52 expands them, before the trigger
  numbering (cells $39-$3F stay: the engine numbers them at load, as 00/9D52 does, because opened
  chests depend on the save's treasure switches). 1 KB each, duplicates shared.
- Tile sets ("combos"): the maps grouped by tileset, fill tile and BG palettes. Each combo lists the
  (NES tile, palette) pairs its metatiles use; a pair is one Game Boy tile id (<= 128). On the Color the
  tile keeps FF2's colour indices and the palette goes in its attribute; on the plain Game Boy the tile
  is re-coded at load to four shades by the brightness of that palette's colours (one shade map per
  palette, worked out here). A combo holds: the metatile corner table (130 metatiles x 4 tile ids:
  0-127 FF2's metatiles, 128 / 129 the opened door's two halves, 0F/D01E), each pair's source tile and
  palette, the shade maps, the door pairs per palette.
- Group graphics: the 110 NES map tiles of each tileset / fill (0F/E528), GB format.
- The data bank: map properties (00/A000), native headers, tile properties (00/8B00), people tables
  (00/B500, 00/BE00, 00/8D00, 03/BE00), positions (00/B000-B4FF), palettes (00/8380, 00/83A0,
  00/8E00), sprite frames (03/B22F, 0F/E31F, 0F/E32F), the NES colours as RGB555, the brightness
  shade of each NES colour (sprites on the plain Game Boy).
"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import maps as M
import gfx

NMAPS = 256
NPAIR = 128
SH2IDX = [3, 1, 0, 2]       # the field's plain Game Boy BGP $36: index 0 dark grey, 1 light, 2 black, 3 white


def nes2gb(t):
    return bytes(b for r in range(8) for b in (t[r], t[8 + r]))


def rgb(c):
    v = M.nes_rgb()[c & 0x3F]
    return (v >> 16) & 255, (v >> 8) & 255, v & 255


def lum(c):
    r, g, b = rgb(c)
    if (c & 0x0F) >= 0x0D: return 0.0
    return 0.299 * r + 0.587 * g + 0.114 * b


def shade_levels(colours):
    """colour -> DMG shade (0 white .. 3 black) for a set of NES colours: distinct brightnesses in
    order, split into four groups at the largest gaps"""
    ls = sorted(set(round(lum(c)) for c in colours))
    if len(ls) <= 4:
        groups = [[v] for v in ls]
    else:
        gaps = sorted(range(1, len(ls)), key=lambda i: ls[i] - ls[i - 1], reverse=True)[:3]
        cut = sorted(gaps)
        groups, s = [], 0
        for c in cut + [len(ls)]:
            groups.append(ls[s:c]); s = c
    n = len(groups)
    rank = {}
    for gi, g in enumerate(groups):          # darkest group -> 3; spread over 3..0
        sh = 3 - round(gi * 3 / max(1, n - 1)) if n > 1 else 0
        for v in g: rank[v] = sh
    return {c: rank[round(lum(c))] for c in colours}


def world_levels(pal):
    """the world map's plain Game Boy shades (0 white .. 3 black), by the palettes' roles rather than
    brightness alone: brightness put the light grassland and the sea in one shade (light grey; on the
    Super Game Boy both blue), so coasts showed only by texture on an unlit DMG screen. Now the sea
    (palette 2) light grey with white waves, the land's colours dark grey (green on the Super Game
    Boy), greys light grey (mountains' rock), the brightest colours white"""
    sl = {pal[0]: 3}
    for p in range(4):
        for v in (1, 2, 3):
            c = pal[4 * p + v]
            if p == 2 and v > 1:
                o = pal[4 * p + 5 - v]
                sl[c] = 0 if lum(c) > lum(o) else 1
            elif (c & 0x0F) >= 0x0D:
                sl[c] = 3
            elif lum(c) >= 190:
                sl[c] = 0
            elif c & 0x0F == 0:
                sl[c] = 1
            else:
                sl[c] = 2
    return sl


def door_cells(rom, m, mm, tp):
    """cells whose metatile is a door (tile property $44: $10-$3F with bits $30 = $20 / $30)"""
    out = []
    for y in range(32):
        for x in range(32):
            c = mm[y][x]
            p = tp[2 * c]                     # (doors are metatile $3A and the locked $50-$5F)
            if 0x10 <= p < 0x40 and (p & 0x30) >= 0x20: out.append((x, y))
    return out


class Field:
    def __init__(self, rom):
        self.rom = rom
        b0 = rom.bank(0)
        self.b0 = b0
        self.metamaps = []                    # unique raw metamaps (1024 bytes)
        self.map_mm = []
        self.combos = []                      # (key, maps)
        self.map_combo = []
        self.groups = {}
        self.map_group = []
        mmidx, cidx = {}, {}
        for m in range(NMAPS):
            mm = M.metamap(rom, m)
            raw = bytes(c for r in mm for c in r)
            if raw not in mmidx:
                mmidx[raw] = len(self.metamaps); self.metamaps.append(raw)
            self.map_mm.append(mmidx[raw])
            gk = (M.tileset(rom, m), b0[0x3000 + m] & 0xE0)
            self.groups.setdefault(gk, len(self.groups))
            self.map_group.append(self.groups[gk])
            pal = tuple(M.palettes(rom, m)[:16])
            ck = (gk, pal)
            if ck not in cidx:
                cidx[ck] = len(self.combos); self.combos.append((ck, []))
            self.combos[cidx[ck]][1].append(m)
            self.map_combo.append(cidx[ck])

    def group_tiles(self, gk):
        """110 GB tiles of a group (a map of it as representative)"""
        m = self.map_group.index(self.groups[gk])
        c = M.bg_chr(self.rom, m)
        return b''.join(nes2gb(c[16 * t:16 * t + 16]) for t in range(0x6E))

    def attrs(self, m):
        """metatile palettes of map m (fill tile attribute for $16 / $38: 00/9F06)"""
        mt, bl, at, tp = M.tables(self.rom, m)
        a = [x & 3 for x in at]
        f = self.b0[0x03C2 + (self.b0[0x3000 + m] >> 5)] & 3
        a[0x16] = a[0x38] = f
        return mt, a, tp

    def combo_data(self, k):
        """corner table (130 x 4), pairs [(tile, pal)], shade maps (4 bytes), door ids (4 x 8)"""
        (gk, pal), maps_ = self.combos[k]
        m0 = maps_[0]
        mt, a, tp = self.attrs(m0)
        pairs, pid = [], {}

        def get(t, p):
            if (t, p) not in pid:
                pid[(t, p)] = len(pairs); pairs.append((t, p))
            return pid[(t, p)]
        used = set(range(0x40, 0x80)) | {0x38, 0x16}
        doorp = set()
        pup, pdn = {}, {}                     # (the palettes above doors and of doors: commonest)
        for m in maps_:
            mm = M.metamap(self.rom, m)
            used |= set(c for r in mm for c in r if c < 0x39)
            for x, y in door_cells(self.rom, m, mm, tp):
                d = a[mm[y][x]]
                up = mm[y - 1][x] if y > 0 else 0x38
                u = a[up if up < 0x39 or up >= 0x40 else 0x38]
                doorp |= {d, u}
                pdn[d] = pdn.get(d, 0) + 1
                pup[u] = pup.get(u, 0) + 1
        corners = bytearray(130 * 4)
        for c in sorted(used):
            for q in range(4):
                corners[c * 4 + q] = get(mt[c][q], a[c])
        doors = bytearray(32)
        for p in sorted(doorp):
            for q, t in enumerate((0x0A, 0x0B, 0x0C, 0x0D, 0x0E, 0x0F, 0x10, 0x11)):
                doors[8 * p + q] = get(t, p)
        pu = max(pup, key=pup.get) if pup else 0
        pd = max(pdn, key=pdn.get) if pdn else 0
        for q in range(4):                    # (128 / 129: the door's top with the wall's palette
            corners[128 * 4 + q] = doors[8 * pu + q]      #   above it, its open half with the door's)
            corners[129 * 4 + q] = doors[8 * pd + 4 + q]
        assert len(pairs) <= NPAIR, 'combo %d: %d tiles' % (k, len(pairs))
        sl = shade_levels([pal[0]] + [pal[4 * p + v] for p in range(4) for v in (1, 2, 3)])
        shades = bytearray(4)                 # (shade -> the colour index giving it through the
        for p in range(4):                    #   field's BGP $36: 0 white = 3, 1 = 1, 2 = 0, 3 black = 2,
            v = 0                             #   so the menus' window tiles read right with it)
            for i in range(4):
                c = pal[0] if i == 0 else pal[4 * p + i]
                v |= SH2IDX[sl[c]] << (2 * i)
            shades[p] = v
        return bytes(corners), pairs, bytes(shades), bytes(doors)

    def combo_blob(self, k):
        """corners (520) + shade maps (4) + doors (32) + count (1) + pairs (n x 2: tile, palette)"""
        corners, pairs, shades, doors = self.combo_data(k)
        out = bytearray(corners) + shades + doors + bytes([len(pairs)])
        for t, p in pairs: out += bytes([t, p])
        return bytes(out)


def nes_rgb555():
    out = bytearray()
    for c in range(64):
        out += gfx.w16(gfx.rgb5(rgb(c)))
    return bytes(out)


def spr_shades():
    """NES colour -> plain Game Boy shade for sprites (0 white .. 3 black): no dark grey, so a figure
    is a black outline round light colours and stands out from any ground on an unlit DMG screen
    (the maps' floors, forests and grass are mostly dark grey there); fld.s fp_obp darkens a light
    outline colour to dark grey"""
    out = bytearray()
    for c in range(64):
        l = lum(c)
        out.append(3 if l < 40 else 1 if l < 180 else 0)
    return bytes(out)


def sprite_gfx(rom):
    """02/9B00-02/BFFF (map characters, people, misc. sprites) in GB format"""
    b2 = rom.bank(2)
    d = b2[0x1B00:0x4000]
    return b''.join(nes2gb(d[i:i + 16]) for i in range(0, len(d), 16))


# the data bank's layout (FD_* constants for the engine)
FD = dict(FD_PROPS=0x4000, FD_HDR=0x5000, FD_TPROP=0x5800, FD_MNPC=0x5900, FD_SNPC=0x6200,
          FD_NPCG=0x6300, FD_NPCS=0x6400, FD_INITX=0x6500, FD_INITY=0x6600, FD_ENT=0x6700,
          FD_GPAL=0x6800, FD_CPAL=0x6820, FD_MPAL=0x6840, FD_RGB=0x6A00, FD_SSH=0x6A80,
          FD_ANIM=0x6AC0, FD_PFRM=0x6B20, FD_PFACE=0x6B60, FD_MISC=0x6B70, FD_COMBO=0x6C00,
          FD_GROUP=0x6E00, FD_MMAP=0x6F00, FD_RNG=0x7100, FD_RATE=0x7200, FD_GUEST=0x7300, FD_TREAS=0x7600, FD_PRICE=0x7700, FD_SHOP=0x7900,
          FD_NOWARP=0x7B00)


def data_bank(rom, f, combo_loc, group_loc, mm_loc):
    """the field's data bank (layout FD above). combo_loc[k] = (bank, addr), group_loc[g] = (bank,
    addr), mm_loc[i] = (bank, addr)"""
    b0, b3, fix = rom.bank(0), rom.bank(3), rom.bank(31)
    d = bytearray(b'\xff' * 0x4000)

    def put(a, blob):
        o = a - 0x4000
        assert o + len(blob) <= 0x4000
        d[o:o + len(blob)] = blob
    put(FD['FD_PROPS'], b0[0x2000:0x3000])
    hdr = bytearray()
    for m in range(NMAPS):
        h = bytearray(8)
        k, g, i = f.map_combo[m], f.map_group[m], f.map_mm[m]
        h[0], h[1], h[2] = k, g, i & 0xFF
        h[3] = i >> 8
        hdr += h
    put(FD['FD_HDR'], hdr)
    put(FD['FD_TPROP'], b0[0x0B00:0x0C00])
    put(FD['FD_MNPC'], b0[0x3500:0x3E00])
    put(FD['FD_SNPC'], b0[0x3E00:0x3EC0])
    put(FD['FD_NPCG'], b0[0x0D00:0x0E00])
    put(FD['FD_NPCS'], b3[0x3E00:0x3F00])
    put(FD['FD_INITX'], b0[0x3000:0x3100])
    put(FD['FD_INITY'], b0[0x3100:0x3200])
    put(FD['FD_ENT'], b0[0x3400:0x3500])
    put(FD['FD_GPAL'], b0[0x0380:0x03A0])
    put(FD['FD_CPAL'], b0[0x03A0:0x03B2])
    put(FD['FD_MPAL'], b0[0x0E00:0x0F80])
    put(FD['FD_RGB'], nes_rgb555())
    put(FD['FD_SSH'], spr_shades())
    put(FD['FD_ANIM'], b3[0x322F:0x327F])
    put(FD['FD_PFRM'], fix[0x232F:0x236F])
    put(FD['FD_PFACE'], fix[0x231F:0x232F])
    put(FD['FD_MISC'], fix[0x26C3:0x26D3])        # misc. sprite graphics pointers (0F/E6C3)
    put(FD['FD_COMBO'], b''.join(bytes([b, a >> 8]) for b, a in combo_loc))
    put(FD['FD_GROUP'], b''.join(bytes([b, a >> 8]) for b, a in group_loc))
    put(FD['FD_RNG'], fix[0x3900:0x3A00])
    put(FD['FD_GUEST'], b0[0x1100:0x1400])            # guest characters (00/9100, 6 x 128)
    put(FD['FD_TREAS'], b0[0x0C00:0x0D00])            # treasure contents (00/8C00)
    put(FD['FD_PRICE'], rom.bank(14)[0x0000:0x0200])  # item prices (0E/8000): gil chests' amounts
    b14 = rom.bank(14)
    sb = (b14[0x0380] | b14[0x0381] << 8) - 0x8000      # shop / ferry data (the table at 0E/8380)
    put(FD['FD_SHOP'], b14[sb:sb + 0x110])
    put(FD['FD_NOWARP'], b0[0x1400:0x1500])          # bit 7: no Warp / Teleport here (00/9400)
    put(FD['FD_RATE'], rom.bank(11)[0x0000:0x0100])   # random battle rate per map (0B/8000)
    put(FD['FD_MMAP'], b''.join(bytes([b, a >> 8]) for b, a in mm_loc))
    return bytes(d)


def place_all(rom, place, first_bank):
    """puts the field's data in banks from first_bank on; returns (data bank image, sprite bank,
    next free bank, stats)"""
    f = Field(rom)
    bank, addr = first_bank, 0x4000
    out = {}

    def alloc(blob, align=0x100):
        nonlocal bank, addr
        n = (len(blob) + align - 1) // align * align
        if addr + n > 0x8000:
            bank += 1; addr = 0x4000
        out.setdefault(bank, bytearray(b'\xff' * 0x4000))
        out[bank][addr - 0x4000:addr - 0x4000 + len(blob)] = blob
        loc = (bank, addr)
        addr += n
        return loc
    combo_loc = [alloc(f.combo_blob(k)) for k in range(len(f.combos))]
    gk = sorted(f.groups, key=lambda g: f.groups[g])
    group_loc = [alloc(f.group_tiles(g)) for g in gk]
    mm_loc = [alloc(raw) for raw in f.metamaps]
    spr = sprite_gfx(rom)
    if addr != 0x4000: bank += 1; addr = 0x4000
    spr_loc = alloc(spr)
    for b, img in out.items(): place(b, 0x4000, bytes(img))
    nxt = bank + 1
    db = data_bank(rom, f, combo_loc, group_loc, mm_loc)
    return db, spr_loc, nxt, dict(combos=len(f.combos), groups=len(f.groups), metamaps=len(f.metamaps))


def world_blob(rom):
    """the world map's tile sets, laid out as a combo (corners 520, 4, 32, count, pairs) with the GB
    tiles at + $500: (Color blob, plain Game Boy blob). The Color: a tile per (NES tile, palette); the
    plain Game Boy: a tile per pixel picture after shading (fewer)"""
    mt, at, tp = M.world_tables(rom)
    rows = M.world_rows(rom)
    used = sorted(set(c & 0x7F for r in rows for c in r) |       # (and the metatiles FF2 swaps in
                  {0x34, 0x69, 0x51, 0x52, 0x53, 0x54, 0x65, 0x66})  #   by the story: 0F/D9A3, evx.s)
    chr_ = rom.bank(2)[0:0x1000]
    pal = list(rom.bank(0)[0x0380:0x03A0])
    sl = world_levels(pal)
    out, water_banks = [], []
    for mode in ('cgb', 'dmg'):
        ids, tiles, pairs = {}, [], []
        corners = bytearray(520)
        for m in used:
            p = at[m] & 3
            for q, t in enumerate(mt[m]):
                d = chr_[16 * t:16 * t + 16]
                if mode == 'cgb':
                    key = (t, p); g = nes2gb(d)
                else:
                    sh = [SH2IDX[sl[pal[0] if i == 0 else pal[4 * p + i]]] for i in range(4)]
                    g = recode(nes2gb(d), sh); key = g
                if key not in ids:
                    ids[key] = len(tiles); tiles.append(g); pairs.append((t, p))
                corners[4 * m + q] = ids[key]
        assert len(tiles) <= 0xFF, 'world tiles: %d' % len(tiles)     # (ids $00-$FE: sprites use $00-$7F of $8000)
        wbank = world_water(mt, at, tp, rows, used, chr_, pal, sl, mode, corners, tiles)
        water_banks.append(wbank)
        blob = bytearray(corners) + bytes(36) + bytes([len(tiles) & 0xFF])
        for t, p in pairs: blob += bytes([t, p])
        blob += bytes(0x500 - len(blob))                  # (the GB tiles at + $500: wld_load)
        blob += b''.join(tiles)
        out.append(bytes(blob))
    return out[0], out[1], bytes(tp), water_banks


# the world map's moving water (owner, 2026-12-03: "re-use FF1's ocean animation logic"; tools/gbn
# build.py water_anim): the open sea's 16 x 16 picture moves as Final Fantasy Legend III's water, made
# finer: four bands of 4 lines, each a pixel sideways per 16 frames, in turn 4 frames apart (order 0, 2,
# 1, 3): 64 steps, one per 4 frames. Every world tile with sea or river water in it is a slot: its water
# pixels show the moving picture at its corner, its land as drawn (the shore's light foam, reached from
# the land through light pixels within 3 steps, stays). Rivers and lakes move downwards, a pixel per 16
# frames, two steps after the sea's band (r = ((s + 2) / 4) & 15). The world blob's tiles become step 0.
# Bank (one for the Color, one for the plain Game Boy): $4040 + 2 r the river's step r, $4080 + 2 s the
# sea's step s: lists of records (VRAM address, bit 0 set: 16 bytes, else 8; the bytes), a zero word
# ending each, from $4100 (each step's list: what changes from the step before)
W_ORDER = (0, 2, 1, 3)


def world_water(mt, at, tp, rows, used, chr_, pal, sl, mode, corners, tiles):
    freq = {}
    for r_ in rows:
        for v in r_: freq[v & 0x7F] = freq.get(v & 0x7F, 0) + 1

    def kind(m):
        if at[m] & 3 != 2: return None
        k = tp[2 * m] & 0x0F
        return 'sea' if k in (0x0B, 0x0F) else 'river' if k == 0x0D else None

    def dec(t):
        d = chr_[16 * t:16 * t + 16]
        return [[(d[r] >> (7 - c) & 1) | ((d[8 + r] >> (7 - c) & 1) << 1) for c in range(8)] for r in range(8)]

    def img16(m):
        q = [dec(t) for t in mt[m]]
        return [[q[(y >= 8) * 2 + (x >= 8)][y & 7][x & 7] for x in range(16)] for y in range(16)]

    def shift(img, j, vert):
        if vert:
            return [[img[(y - j) % 16][x] for x in range(16)] for y in range(16)]
        sh_b = [((j + 3 - W_ORDER[b]) // 4) % 16 for b in range(4)]
        return [[img[y][(x - sh_b[y // 4]) % 16] for x in range(16)] for y in range(16)]
    sea = max((m for m in used if kind(m) == 'sea' and freq.get(m)), key=lambda m: freq[m])
    riv = max((m for m in used if kind(m) == 'river' and freq.get(m)), key=lambda m: freq[m])
    WATER = (2, 3)                                      # (palette 2's two blues)
    def nbr(m):
        c = {}
        for y in range(256):
            for x in range(256):
                if rows[y][x] & 0x7F == m:
                    for dx, dy in ((1, 0), (-1, 0), (0, 1), (0, -1)):
                        k_ = kind(rows[(y + dy) & 255][(x + dx) & 255] & 0x7F)
                        if k_: c[k_] = c.get(k_, 0) + 1
        return max(c, key=c.get) if c else None
    def wpix(m): return sum(v in WATER for r_ in img16(m) for v in r_)
    uses = []                                           # (metatile, corner, mask, vertical, source)
    for m in used:
        if at[m] & 3 != 2 or not freq.get(m): continue
        k_ = kind(m) or (nbr(m) if wpix(m) >= 64 else None)   # (marshes: a few dots, under 64)
        if not k_: continue
        img = img16(m)
        foam, front = set(), [(x, y) for y in range(16) for x in range(16) if img[y][x] not in WATER]
        for d in range(3):
            nxt = []
            for x, y in front:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        a_, b_ = x + dx, y + dy
                        if 0 <= a_ < 16 and 0 <= b_ < 16 and img[b_][a_] == 2 and (a_, b_) not in foam:
                            foam.add((a_, b_)); nxt.append((a_, b_))
            front = nxt
        if k_ == 'river':                               # (a river filling every corner with one tile:
            src = m if kind(m) == 'river' and len(set(mt[m])) == 1 else riv   #   its own picture)
        else:
            src = sea
        for q in range(4):
            qy, qx = q >> 1, q & 1
            pure = all(img[qy * 8 + y][qx * 8 + x] in WATER for y in range(8) for x in range(8))
            mask = [[img[qy * 8 + y][qx * 8 + x] in WATER and (pure or (qx * 8 + x, qy * 8 + y) not in foam)
                     for x in range(8)] for y in range(8)]
            if any(any(r_) for r_ in mask): uses.append((m, q, mask, k_ == 'river', src))
    shm = [[SH2IDX[sl[pal[0] if i == 0 else pal[4 * p + i]]] for i in range(4)] for p in range(4)]
    def enc(px, p):
        out = bytearray()
        for y in range(8):
            lo = hi = 0
            for x in range(8):
                v = px[y][x] if mode == 'cgb' else shm[p][px[y][x]]
                lo |= (v & 1) << (7 - x); hi |= (v >> 1) << (7 - x)
            out += bytes([lo, hi])
        return bytes(out)
    slots, bad = {}, set()                              # GB tile -> (vertical, pictures)
    for m, q, mask, vert, src in uses:
        gid = corners[4 * m + q]
        px = dec(mt[m][q])
        simg = img16(src)
        pics = []
        for j in range(16 if vert else 64):
            sh = shift(simg, j, vert)
            qy, qx = q >> 1, q & 1
            pics.append(enc([[sh[qy * 8 + y][qx * 8 + x] if mask[y][x] else px[y][x] for x in range(8)]
                             for y in range(8)], 2))
        if gid in slots and slots[gid] != (vert, pics): bad.add(gid)
        slots[gid] = (vert, pics)
    for g in bad: del slots[g]                          # (a tile drawn two ways stays still)
    for g, (vert, pics) in slots.items(): tiles[g] = pics[0]
    def va(t): return (0x9000 + 16 * t) if t < 128 else (0x8800 + 16 * (t - 128))
    b = bytearray(b'\xff' * 0x4000)
    pos = [0x4100]
    def put_list(recs):
        a_ = pos[0]
        blob = b''.join(recs) + b'\x00\x00'
        b[a_ - 0x4000:a_ - 0x4000 + len(blob)] = blob
        pos[0] += len(blob)
        assert pos[0] <= 0x8000, 'world water: %d bytes' % pos[0]
        return a_
    for vert, n, base in ((True, 16, 0x40), (False, 64, 0x80)):
        for j in range(n):
            recs = []
            for g in sorted(slots):
                v_, pics = slots[g]
                if v_ != vert: continue
                old, new = pics[(j - 1) % n], pics[j]
                d0, d1 = old[:8] != new[:8], old[8:] != new[8:]
                if d0 and d1: recs.append((va(g) | 1).to_bytes(2, 'little') + new)
                elif d0: recs.append(va(g).to_bytes(2, 'little') + new[:8])
                elif d1: recs.append((va(g) + 8).to_bytes(2, 'little') + new[8:])
            a_ = put_list(recs)
            b[base + 2 * j:base + 2 * j + 2] = a_.to_bytes(2, 'little')
    print('world water (%s): %d slots (%d still), %d bytes, ids %02X-%02X' % (mode, len(slots), len(bad), pos[0] - 0x4000, min(slots), max(slots)))
    return bytes(b)


def recode(g, sh):
    """a GB tile with each colour index through sh"""
    out = bytearray()
    for r in range(8):
        lo, hi = g[2 * r], g[2 * r + 1]
        nl = nh = 0
        for c in range(8):
            v = sh[((lo >> (7 - c)) & 1) | (((hi >> (7 - c)) & 1) << 1)]
            nl |= (v & 1) << (7 - c); nh |= ((v >> 1) & 1) << (7 - c)
        out += bytes([nl, nh])
    return bytes(out)


def world_rows_blob(rom):
    """the 256 rows of 256 metatiles (64 KB: four banks, row y at bank y / 64, $4000 + 256 (y & 63))"""
    return b''.join(M.world_rows(rom))

# the towns' water (owner, 2026-12-03: "re-use FF1's town water ... for all towns"; tools/gbn build.py
# town_water / town_water2): tileset 0's open water, its shadowed water and the corner where the
# shadow's edge meets open water move as FF1's: two bands of 4 lines, each a pixel sideways per 16
# frames, the bands 8 frames apart; 64 steps of 4 frames, the odd ones moving a band. The corner: each
# row up to its last shadow pixel the shadow's picture, after it the water's. Copy lists per combo
# (a step's band rows of the three tiles: 32 bytes) at TW_LIST + 1 KB slot in each water bank, the
# slot of each map at TW_TAB + map ($FF: none). fld.s wa_run.
TW_TAB, TW_LIST = 0x7B00, 0x6000
RF_WF, RF_TAB, RF_REV = 0x7000, 0x7E00, 0x7F00    # (the reflection's bank: src/refl.s)
TW_SH = [3, 2, 1, 0]                     # (the plain Game Boy's shades of the three water tiles: fld.s tile_get)
WT_SHM = sum(SH2IDX[v] << (2 * i) for i, v in enumerate(TW_SH))
TW_SHIFT = lambda j, y: ((j + 3 - 2 * (y // 4)) // 4) % 8


def town_water(f):
    """(Color part, plain Game Boy part): {address: bytes} for the water banks"""
    ref = f.group_tiles((0, 0))
    def dec(t): return [[(t[2 * y] >> (7 - x) & 1) | (t[2 * y + 1] >> (7 - x) & 1) << 1 for x in range(8)]
                        for y in range(8)]
    def enc(px):
        return bytes(b for row in px for b in (sum((v & 1) << (7 - x) for x, v in enumerate(row)),
                                               sum((v >> 1) << (7 - x) for x, v in enumerate(row))))
    def frame(px, j): return [[px[y][(x - TW_SHIFT(j, y)) % 8] for x in range(8)] for y in range(8)]
    cpx, spx = dec(ref[16 * 0x31:16 * 0x31 + 16]), dec(ref[16 * 0x30:16 * 0x30 + 16])
    shc = max(range(4), key=lambda v: sum(r.count(v) for r in spx))       # (the shadow's colour)
    edge = [max([x for x in range(8) if cpx[y][x] == shc] or [-1]) for y in range(8)]
    tab = bytearray(b'\xff' * 256)
    parts = ({}, {}, {})                                 # (the water banks, the reflection's bank)
    wf = bytearray()
    nslot = 0
    for k, ((gk, pal), maps_) in enumerate(f.combos):
        corners, pairs, shades, doors = f.combo_data(k)
        pid = {tp: i for i, tp in enumerate(pairs)}
        gt = f.group_tiles(gk)
        ids = [pid.get((t, 2)) for t in (0x20, 0x30, 0x31)]
        assert all(i is None or gt[16 * t:16 * t + 16] == ref[16 * t:16 * t + 16]
                   for i, t in zip(ids, (0x20, 0x30, 0x31))), 'combo %d: other tiles as town water' % k
        if ids[0] is None: continue
        if ids[1] is None: ids[2] = None
        base = TW_LIST + 0x400 * nslot
        assert base + 0x400 <= TW_TAB, 'town water: %d slots' % (nslot + 1)
        for mi, mode in enumerate(('cgb', 'dmg')):
            sh = [SH2IDX[v] for v in TW_SH]
            def pic(t): return dec(gt[16 * t:16 * t + 16] if mode == 'cgb' else
                                   recode(gt[16 * t:16 * t + 16], sh))
            wp, sp = pic(0x20), pic(0x30) if ids[1] is not None else None
            blob = bytearray()
            for s in range(32):
                j = 2 * s + 1
                o = 0 if j % 4 == 1 else 8                     # (the band that moves: rows 0-3 / 4-7)
                fw = enc(frame(wp, j))
                recs = [(ids[0], fw)]
                if sp is not None:
                    fs = enc(frame(sp, j))
                    fsp, fwp = frame(sp, j), frame(wp, j)
                    fc = enc([[fsp[y][x] if x <= edge[y] else fwp[y][x] for x in range(8)] for y in range(8)])
                    recs += [(ids[1], fs)] + ([(ids[2], fc)] if ids[2] is not None else [])
                lst = b''.join((0x9000 + 16 * i + o).to_bytes(2, 'little') + p[o:o + 8] for i, p in recs) + b'\0\0'
                blob += lst + b'\xff' * (32 - len(lst))
            parts[mi][base] = bytes(blob)
        wids = set(i for i in ids if i is not None)     # (the reflection: each metatile's water
        for m_ in range(128):                            #   quarters, bit (x & 1) + 2 (y & 1))
            wf.append(sum(1 << q for q in range(4) if corners[4 * m_ + q] in wids))
        for m in maps_: tab[m] = nslot
        nslot += 1
    for p in parts[:2]: p[TW_TAB] = bytes(tab)
    assert len(wf) <= RF_TAB - RF_WF
    parts[2][RF_WF] = bytes(wf)
    parts[2][RF_TAB] = bytes(tab)
    parts[2][RF_REV] = bytes(int('{:08b}'.format(i)[::-1], 2) for i in range(256))
    print('town water: %d tile sets, maps %s' % (nslot, [m for m in range(256) if tab[m] != 0xFF]))
    return parts
