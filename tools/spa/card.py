"""Sonic Pocket Adventure (GBC port): the zone title card, worked out at build time from the owner's ROM.

The NGPC draws the card on scroll plane 1 (in front) while plane 2 shows the level's back plane at the player's
start (Game_TitleCard: Game_StartCam, DrawLvlPlane2; ShowTitleCard / TitleCard_*): the zone's name (16 x 3
tiles, TCard_TileList) and ZONE (5 x 2, TCard_ZoneTData / TMap) slide in with the front camera, hold while the
level fades in from white, and slide out. The Game Boy Color has one background, so the card's letters are drawn
into the background's tiles here, for each place the name is shown at:

- the level's picture at the card is its plane-2 cells alone (the level's plane 1 is drawn at Game_StartPlay):
  every cell on the screen with plane-1 pixels gets its plane-2 variant (0, e2) among the level's cells
  (convert.py Level.merge extra=), and a grid per start place says which (view.s: the card's rows drawn with it);
- the cell rows the letters cross (screen lines 56-95) are the card's band rows. A spare palette P (the one
  fewest of those cells use) is rewritten in H-Blank along them: per band of lines (above the name, the name's
  three colour bands, ZONE, below) two colours of the level and the letters' colour and black (above and below:
  four of the level's). Every band-row cell with letters or with palette P is drawn here in P's band colours:
  the letters exact, the level's pixels the nearest of their band's two colours;
- the slide's places (the camera shows a step late: 11 pictures, NAME_X) each get those cells' tiles, which go
  to a pool of VRAM slots (bank 1 tiles $80-$FF) in the V-Blank that shows the map that uses them;
- the level's palettes and the bands fade in from white as FadeInLevelPal / FadePalLine do (PalBlendLUT, 15
  steps): 16 states of the 8 palettes per level and of the bands per start place.

Data (card banks, numbered from the level header's $4054): bank 0 $4000 the places (count, then per place its
star post number ($FF the start), bank, address), $4100 Sonic's palettes' fade states, $4300 the background's
(16 x 64 bytes for each different set of 8 palettes: the places' own, regions.py); a place:
see place_rec."""
from collections import Counter
from itertools import combinations

ROM_BASE = 0x200000
TCARD_TILES = 0x3CFAF1                  # TCard_TileList: per level the name's tile map (3), its tiles (3)
ZONE_TILES, ZONE_MAP = 0x24C394, 0x25476A
TCARD_PALS = 0x3CFAB0                   # TCard_PalLst: plane-1 lines 13-15 <- palettes $4A-$4C
TCARD_KIND = 0x3CFAE0                   # TCardAct_Kind: per level 0 ACT 1, 1 ACT 2, 2 no act sprite
NAME_X = [140, 120, 100, 80, 60, 40, 32, 54, 76, 98, 120]   # the name's x in the pictures shown (TitleCard_Cam)
ZONE_DX, NAME_Y, ZONE_Y = 80, 56, 80
POOL0 = 0x180                           # the pool's first slot (VRAM bank 1, tile $80)
STAR_POST = 0x0E


def rgb555(c12):
    r, g, b = c12 & 15, (c12 >> 4) & 15, (c12 >> 8) & 15
    f = lambda v: v * 2 + (v >> 3)
    return f(r) | f(g) << 5 | f(b) << 10


def dist0(a, b):
    ra, ga, ba = a & 15, (a >> 4) & 15, (a >> 8) & 15
    rb, gb, bb = b & 15, (b >> 4) & 15, (b >> 8) & 15
    return (ra - rb) ** 2 * 3 + (ga - gb) ** 2 * 4 + (ba - bb) ** 2 * 2


def blend(rom, a, b, state, lut):
    """BlendColour: colour a toward b at fade progress state (PalBlendLUT)"""
    c = 0
    for sh in (0, 4, 8):
        ea, eb = (a >> sh) & 15, (b >> sh) & 15
        d = rom.b[lut + 16 * (eb - ea + 15) + (state >> 4)]
        c |= ((ea + (d - 256 if d > 127 else d)) & 15) << sh
    return c


def fade(rom, c, t, lut):
    """colour c at fade state t: 0 white, 1-14 FadePalLine's blends, 15 c"""
    if t == 0:
        return 0xFFF
    if t >= 15:
        return c
    return blend(rom, 0xFFF, c, 16 * t, lut)


def p24(rom, o):
    return (rom.u16(o) | rom.u8(o + 2) << 16) - ROM_BASE


def tmap_px(rom, m, tiles, base, w=None):
    """a tile map block (width, height, 2 bytes, then words) drawn with tiles from base: rows of (palette
    line, colour index) / None; w: only the first w columns"""
    bw, bh = rom.u8(m), rom.u8(m + 1)
    cols = bw if w is None else w
    px = [[None] * (bw * 8) for _ in range(bh * 8)]
    for y in range(bh):
        for x in range(cols):
            v = rom.u16(m + 4 + 2 * (y * bw + x))
            tn = (v & 0x1FF) - base
            if not 0 <= tn < len(tiles):
                continue
            t = tiles[tn]
            for yy in range(8):
                for xx in range(8):
                    sx = 7 - xx if v & 0x8000 else xx
                    sy = 7 - yy if v & 0x4000 else yy
                    c = t[sy][sx]
                    if c:
                        px[y * 8 + yy][x * 8 + xx] = ((v >> 9) & 15, c)
    return px


def star_posts(rom, lvlobjlist, index):
    """the level's star posts (Obj0E): (number, X, Y + 13, camera side)"""
    o = rom.ptr(lvlobjlist + 4 * index)
    out = {}
    if o < 0:
        return []
    w, h = rom.b[o], rom.b[o + 1]
    seen = set()
    for k in range(w * h):
        off = rom.u16(o + 2 + 2 * k)
        if not off or off in seen:
            continue
        seen.add(off)
        p = o + 2 + off
        for j in range(rom.b[p + 1]):
            e = p + 2 + 10 * j
            if rom.b[e] == STAR_POST:
                out[rom.b[e + 6]] = (rom.b[e + 6], rom.u16(e + 2), rom.u16(e + 4) + 13, rom.b[e + 7])
    return [out[k] for k in sorted(out)]


TEST_POS = None                                 # (build.py --pos: level index, X, Y)
SC_LEVEL, SC_CAM = 8, 21                        # Sky Chase: the NGPC's camera moves a pixel a step from Game_InitObjs
                                                # (the player made), 21 steps before Game_StartPlay, behind the card; the
                                                # port's card is drawn into the background at a still camera, so the
                                                # level starts 21 px on (the camera where the original's is at the play)


def start_x(index):
    """the level's start X (lampPostPosX $70; Sky Chase's moved by SC_CAM)"""
    return 0x70 + (SC_CAM if index == SC_LEVEL else 0)


class Card:
    def __init__(self, rom, L, index, lvlobjlist, lut):
        self.rom, self.L, self.index, self.lut = rom, L, index, lut
        lv = L.lv
        self.hgt = lv['size_y'] * 32
        start = (0xFF, start_x(index), lv['start_y'] + 13, 0)
        if TEST_POS and TEST_POS[0] == index:   # (test builds' --pos: the first level starts there)
            start = (0xFF, TEST_POS[1], TEST_POS[2], 0)
        self.places = [start] + star_posts(rom, lvlobjlist, index)
        self.cams = [self.cam(p) for p in self.places]

    def cam(self, p):
        """Game_StartCam: the camera (top-down, as the port's) for a start place"""
        _, x, y, side = p
        cx = x - (0x70 if side else 0x30)
        cy = self.hgt - 152 - (y - (0x1D if self.index == 12 else 0x4B))
        return cx, cy

    def entry(self, cx, cy):
        L = self.L
        lv = L.lv
        if not (0 <= cx < lv['size_x'] * 4 and 0 <= cy < lv['size_y'] * 4):
            return None
        return L.entry(cx, cy)

    def variants(self):
        """the plane-2 variants the cards' screens need (before Level.merge)"""
        out = set()
        for cx, cy in self.cams:
            for r in range(19):
                for c in range(21):
                    k = self.entry((cx >> 3) + c, (cy >> 3) + r)
                    if k and (k[0] & 0x1FF or k[0] >> 16):
                        out.add((0, k[1]))
        return out

    def letters(self):
        """per picture shown: {(x, y): colour (12-bit)} of the card's opaque pixels on the screen"""
        rom = self.rom
        tl = TCARD_TILES - ROM_BASE + 6 * self.index
        m, t = p24(rom, tl), p24(rom, tl + 3)
        tiles = rom.tile_data(t)
        ztiles = rom.tile_data(ZONE_TILES - ROM_BASE)
        lines = dict(rom.pal_list(TCARD_PALS - ROM_BASE))
        pal = {ln - 16: rom.palette(pid) for ln, pid in lines.items()}
        out = []
        for k, nx in enumerate(NAME_X):
            full = k >= 3                   # (the rest of the name and ZONE drawn at unk_38 $E4: shown with x 80)
            name = tmap_px(rom, m, tiles, 0x186, None if full else 12)
            zone = tmap_px(rom, ZONE_MAP - ROM_BASE, ztiles, 0x1B5, None if full else 2)
            px = {}
            for img, x0, y0 in ((name, nx, NAME_Y), (zone, nx + ZONE_DX, ZONE_Y)):
                for y, row in enumerate(img):
                    for x, v in enumerate(row):
                        sx = (x0 + x) & 255
                        if v is None or sx >= 160:
                            continue
                        px[(sx, y0 + y)] = pal[v[0]][v[1] - 1]
            out.append(px)
        return out

    def build(self, cell_id):
        """the card data: {'dir': bank 0's bytes, 'places': [record], 'tiles': [[state tiles]]}"""
        L = self.L
        let = self.letters()
        # the bands: lines with one letter colour beside black, grouped
        lc = {}
        for px in let:
            for (x, y), c in px.items():
                if c:
                    lc.setdefault(y, set()).add(c)
        for y, s in lc.items():
            assert len(s) == 1, 'title card line %d: colours %s' % (y, s)
        self.records = []
        for (num, _, _, side), (cx, cy) in zip(self.places, self.cams):
            self.records.append(self.place(num, cx, cy, let, lc, cell_id, side))
        return self.records

    def place(self, num, cx, cy, let, lc, cell_id, side=0):
        L, rom = self.L, self.rom
        # Sonic on the screen while the card shows (he stands at Game_StartCam's offsets): the NGPC draws him
        # behind plane 1, so the letters' cells over him get the background's priority (their other pixels
        # colour 0, which a sprite covers: he shows between the letters as there)
        px0 = 0x70 if side else 0x30
        feet = 152 - (0x1D if self.index == 12 else 0x4B) + 13
        sbox = (px0 - 12, feet - 36, px0 + 12, feet + 2)
        fx, fy = cx & 7, cy & 7
        c0, r0 = cx >> 3, cy >> 3

        def key(r, c):
            k = self.entry(c0 + c, r0 + r)
            if k is None:
                return None
            if k[0] & 0x1FF or k[0] >> 16:
                k = (0, k[1])
            return k
        grid = []
        for r in range(19):
            for c in range(21):
                k = self.entry(c0 + c, r0 + r)
                v = 0xFFFF
                if k and (k[0] & 0x1FF or k[0] >> 16):
                    v = cell_id[(0, k[1])]
                grid.append(v)
        ra, rb = (NAME_Y + fy) // 8, (ZONE_Y + 15 + fy) // 8
        rows = range(ra, rb + 1)
        top, bot = ra * 8 - fy, (rb + 1) * 8 - fy       # the band rows' lines on the screen
        use = Counter()
        for r in rows:
            for c in range(21):
                k = key(r, c)
                if k is not None:
                    use[L.cell_pal[k]] += 1
        P = min(range(8), key=lambda p: (use[p], p))
        pcells = {(r, c) for r in rows for c in range(21) if key(r, c) is not None and L.cell_pal[key(r, c)] == P}
        # the bands: (first line, letter colour or None, kind: T above the letters, L, U below)
        bands2 = []
        for y in range(top, bot):
            col = next(iter(lc[y])) if y in lc else None
            kind = 'L' if NAME_Y <= y < ZONE_Y + 16 else ('T' if y < NAME_Y else 'U')
            if bands2 and bands2[-1][2] == kind and (kind != 'L' or col is None or bands2[-1][1] in (None, col)):
                if bands2[-1][1] is None and col is not None:
                    bands2[-1] = (bands2[-1][0], col, kind)
                continue
            bands2.append((y, col, kind))
        bands = bands2
        bline = []                                      # line -> band number
        for y in range(top, bot):
            bline.append(max(i for i, b in enumerate(bands) if b[0] <= y))

        def cell_px(r, c):
            k = key(r, c)
            if k is None:
                return [[0] * 8 for _ in range(8)]
            return [[v & 0xFFF for v in row] for row in L.gbc_cell(k)]
        # the cells each picture draws, and the level's colours under them by band
        states = []
        hist = [Counter() for _ in bands]
        for px in let:
            cells = set(pcells)
            for (x, y) in px:
                cells.add(((y + fy) // 8, (x + fx) // 8))
            cells = sorted(cl for cl in cells if cl[0] in rows and 0 <= cl[1] < 21 and key(*cl) is not None)
            states.append(cells)
            for (r, c) in cells:
                g = cell_px(r, c)
                for yy in range(8):
                    sy = r * 8 - fy + yy
                    for xx in range(8):
                        sx = c * 8 - fx + xx
                        if (sx, sy) in px or not top <= sy < bot:
                            continue
                        hist[bline[sy - top]][g[yy][xx]] += 1
        cols = []
        for b, h in zip(bands, hist):
            n = 2 if b[2] == 'L' else 4
            cand = [c for c, _ in h.most_common(10)] or [0]
            while len(cand) < n:
                cand.append(cand[-1])
            best = min(combinations(cand, n), key=lambda s: sum(w * min(dist0(c, x) for x in s)
                                                                 for c, w in h.items()))
            cols.append(list(best) + ([b[1] if b[1] is not None else 0, 0] if n == 2 else []))
        tiles = []
        flagged = []
        for px, cells in zip(let, states):
            blk = bytearray()
            fl = []
            for (r, c) in cells:
                g = cell_px(r, c)
                x0, y0 = c * 8 - fx, r * 8 - fy
                over = (x0 < sbox[2] and x0 + 8 > sbox[0] and y0 < sbox[3] and y0 + 8 > sbox[1] and
                        any((x0 + xx, y0 + yy) in px for yy in range(8) for xx in range(8)))
                fl.append(over)
                ix = []
                for yy in range(8):
                    sy = r * 8 - fy + yy
                    row = []
                    for xx in range(8):
                        sx = c * 8 - fx + xx
                        if not top <= sy < bot:
                            row.append(0)
                            continue
                        b = bline[sy - top]
                        if (sx, sy) in px:
                            row.append(2 if px[(sx, sy)] else 3)
                        elif over:
                            row.append(0)
                        else:
                            lv = cols[b][:2] if bands[b][2] == 'L' else cols[b]
                            row.append(min(range(len(lv)), key=lambda i: (dist0(g[yy][xx], lv[i]), i)))
                    ix.append(row)
                for row in ix:
                    lo = hi = 0
                    for x, v in enumerate(row):
                        lo |= (v & 1) << (7 - x)
                        hi |= (v >> 1) << (7 - x)
                    blk += bytes([lo, hi])
            tiles.append(bytes(blk))
            flagged.append(fl)
        pool = max(len(s) for s in states)
        assert pool <= 128, 'title card pool %d' % pool
        # the band colour states: per fade state, per band, 4 colours (the letters' not faded); the last
        # event puts P back
        pals = self.pals_at(cx, cy)
        pP = [(list(pals[P]) + [pals[P][0]] * 4)[:4]]
        bc = bytearray()
        for t in range(16):
            for b, cl in zip(bands, cols):
                for i, c in enumerate(cl):
                    fixed = b[2] == 'L' and i >= 2
                    v = rgb555(c if fixed else fade(rom, c & 0xFFF, t, self.lut))
                    bc += bytes([v & 255, v >> 8])
            for c in pP[0]:
                v = rgb555(fade(rom, c & 0xFFF, t, self.lut))
                bc += bytes([v & 255, v >> 8])
        ev = [b[0] for b in bands] + [bot]
        return dict(num=num, cx=cx, cy=cy, P=P, ev=ev, pool=pool, grid=grid, bc=bytes(bc),
                    states=[[(r | (0x80 if f else 0), c) for (r, c), f in zip(s, fs)] for s, fs in zip(states, flagged)],
                    tiles=tiles, r0=r0, c0=c0,
                    bands=bands, cols=cols)

    def fade_obj(self, obj_pals):
        """Sonic's 4 sprite palettes' 16 fade states (32 bytes each; colour 0 = colour 1, as build.py)"""
        out = bytearray()
        for t in range(16):
            for p in obj_pals:
                for c in [p[0]] + list(p):
                    v = rgb555(fade(self.rom, c & 0xFFF, t, self.lut))
                    out += bytes([v & 255, v >> 8])
        return bytes(out)

    def pals_at(self, cx, cy):
        """the 8 palettes the level shows at a camera (regions.py; the level's own without regions)"""
        L = self.L
        if getattr(L, 'pals_at', None):
            return L.pals_at(cx, cy)
        return L.pals + [L.pals[0]] * (8 - len(L.pals))

    def fade_pals(self, pals):
        """8 palettes' 16 fade states (64 bytes each)"""
        out = bytearray()
        for t in range(16):
            for pal in pals:
                pal = (list(pal) + [pal[0]] * 4)[:4]
                for c in pal:
                    v = rgb555(fade(self.rom, c & 0xFFF, t, self.lut))
                    out += bytes([v & 255, v >> 8])
        return bytes(out)


def pack(card, cell_id, obj_pals):
    """the card's banks {relative bank: bytes}: bank 0 the directory and the fade states, then the places'
    records and their tiles (a picture's tiles never cross a bank: one DMA). Bank 0: $4000 the places'
    count, $4001 the act sprite's kind (TCardAct_Kind), $4002 the places (number, bank, address), $4100
    Sonic's sprite palettes' fade states (16 x 32), $4300 the background palettes' (16 x 64 for each set of them)"""
    recs = card.build(cell_id)
    fades = []                                  # (each different set of palettes once)
    for rec in recs:
        f = card.fade_pals(card.pals_at(rec['cx'], rec['cy']))
        if f not in fades:
            fades.append(f)
        rec['fade'] = fades.index(f)
    banks = {0: bytearray(0x300 + 0x400 * len(fades))}
    d = banks[0]
    d[0] = len(recs)
    d[1] = card.rom.b[TCARD_KIND - ROM_BASE + card.index]
    d[0x100:0x300] = card.fade_obj(obj_pals)
    d[0x300:] = b''.join(fades)
    used = {0: len(d)}

    def put(blob, align=1):
        for k in sorted(used):
            o = -(-used[k] // align) * align
            if o + len(blob) <= 0x4000:
                break
        else:
            k = max(used) + 1
            used[k] = 0
            banks[k] = bytearray()
            o = 0
        banks[k].extend(bytes(o - len(banks[k])) + blob)     # (in place: d is bank 0)
        used[k] = o + len(blob)
        return k, 0x4000 + o
    for i, rec in enumerate(recs):
        tref = [put(t, 16) for t in rec['tiles']]
        # the record: +0 camera x (2), y (2), +4 P, +5 events, +6 pool, +7 its palettes' fade states' number, +8 the events' lines (8),
        # +16 per picture: tiles bank, address (2), count, cells address (2); +82 the variant grid (19 x 21
        # words), +880 the band colours (16 states x events x 8), then the cells (row | $80 when the background is in front of the sprites, column bytes)
        nev = len(rec['ev'])
        assert nev <= 8 and len(rec['states']) == 11
        r = bytearray(880)
        r[0:4] = bytes([rec['cx'] & 255, (rec['cx'] >> 8) & 255, rec['cy'] & 255, (rec['cy'] >> 8) & 255])
        r[4:8] = bytes([rec['P'], nev, rec['pool'], rec['fade']])
        for j, y in enumerate(rec['ev']):
            r[8 + j] = y
        for j, v in enumerate(rec['grid']):
            r[82 + 2 * j:84 + 2 * j] = bytes([v & 255, v >> 8])
        r += rec['bc']
        cells_at = []
        for s in rec['states']:
            cells_at.append(len(r))
            for (rr, cc) in s:
                r += bytes([rr, cc])
        k, a = put(bytes(r))
        for j, (s, (tb, ta)) in enumerate(zip(rec['states'], tref)):
            ca = a + cells_at[j]
            banks[k][a - 0x4000 + 16 + 6 * j:a - 0x4000 + 22 + 6 * j] = bytes(
                [tb, ta & 255, ta >> 8, len(s), ca & 255, ca >> 8])
        d[2 + 4 * i:6 + 4 * i] = bytes([rec['num'], k, a & 255, a >> 8])
    return {k: bytes(v) for k, v in banks.items()}
