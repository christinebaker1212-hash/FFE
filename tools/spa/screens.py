"""Sonic Pocket Adventure -> Game Boy Color: the game's full-screen pictures (SEGA screen, title,
menus...) composed at build time from the owner's ROM.

The NGPC draws such a screen with two scroll planes (plane 1 in front of plane 2) and sprites; the
GBC has one background. A screen here is: the two planes merged cell by cell into one background
(as the levels: convert.py), static sprites (text, the copyright line) drawn into it, the cells
deduplicated (flips too) and sharing 8 BG palettes of 4 colours (convert.Level's packing); the
moving sprites (animated parts, the menu's cursor) stay sprites, cut into 8 x 16 cells with their
own OBJ palettes. The NGPC screen is 152 lines; the GBC's 144 show lines y0 .. y0 + 143.

Output of a screen (scr.s reads it): BG tiles, a 20 x 18 map and attributes, 8 BG palettes; OBJ
tiles, a frame table (per frame: cells (dy, dx, tile)), OBJ palettes.
"""
import struct
from collections import Counter

import sonic
from convert import Level, reduce4
from rom import Rom


def rgb555(c12):
    r, g, b = c12 & 15, (c12 >> 4) & 15, (c12 >> 8) & 15
    f = lambda v: v * 2 + (v >> 3)
    return f(r) | f(g) << 5 | f(b) << 10


def tmap(rom, o):
    """a tile map block: width, height (bytes 0, 1; 2 more), then the entries row by row"""
    w, h = rom.b[o], rom.b[o + 1]
    return [[rom.u16(o + 4 + 2 * (y * w + x)) for x in range(w)] for y in range(h)]


class Composer:
    """one screen: the planes' pixels (12-bit colours, None = transparent) on a 160 x 152 canvas.
    Palette lines listed in anim (a highlight, a blend: their colours change at run time) tag their
    pixels (colour | (line + 1) << 12): the packing keeps them apart from every other line's, so a
    palette state (build: states) can recolour them alone"""

    def __init__(self, rom, backdrop=0, anim=()):
        self.rom = rom
        self.tiles = {}                             # VRAM tile number -> 8x8 indices
        self.lines = {}                             # palette line (0-63) -> 3 colours
        self.p1 = [[None] * 160 for _ in range(152)]
        self.p2 = [[None] * 160 for _ in range(152)]
        self.anim = set(anim)
        self.backdrop = self._tag(backdrop, 48)

    def _tag(self, c, line):
        return c | (line + 1) << 12 if line in self.anim else c

    def load_tiles(self, o, base=0):
        for i, t in enumerate(self.rom.tile_data(o)):
            self.tiles[base + i] = t

    def load_pals(self, o):
        for d, pid in self.rom.pal_list(o):
            if d == 48:
                self.backdrop = self._tag(self.rom.palette(pid)[0], 48)
            self.lines[d] = self.rom.palette(pid)

    def set_pal(self, line, pid):
        self.lines[line] = self.rom.palette(pid)

    def plane(self, n, o, cx0=0, cy0=0, dy=0, dx=0):
        """tile map block o into plane n (1 / 2) from cell (cx0, cy0), dy / dx pixels down / right"""
        m = tmap(self.rom, o)
        dst, base = (self.p1, 16) if n == 1 else (self.p2, 32)
        for cy, row in enumerate(m):
            for cx, e in enumerate(row):
                X, Y = (cx0 + cx) * 8 + dx, (cy0 + cy) * 8 + dy
                t = self.tiles.get(e & 0x1FF)
                if t is None or X >= 160 or Y >= 152:
                    continue
                line = base + ((e >> 9) & 15)
                pal = self.lines.get(line)
                for y in range(8):
                    for x in range(8):
                        sy = 7 - y if e & 0x4000 else y
                        sx = 7 - x if e & 0x8000 else x
                        v = t[sy][sx]
                        if v and pal and 0 <= Y + y < 152 and 0 <= X + x < 160:
                            dst[Y + y][X + x] = self._tag(pal[v - 1], line)

    def sprite(self, o, x, y, pid, plane=1, line=None):
        """a sprite frame (collection offset o) at (x, y) drawn into a plane, palette pid (its line,
        for a palette state, when given)"""
        pal = self.rom.palette(pid)
        dst = self.p1 if plane == 1 else self.p2
        for t, dx, dy in sonic.sprite_list(self.rom, o):
            tp = self.rom.tile_px(self.rom.b[sonic.SPR_TILES + 16 * t:sonic.SPR_TILES + 16 * t + 16])
            for yy in range(8):
                for xx in range(8):
                    v = tp[yy][xx]
                    X, Y = x + dx + xx, y + dy + yy
                    if v and 0 <= X < 160 and 0 <= Y < 152:
                        dst[Y][X] = self._tag(pal[v - 1], line) if line is not None else pal[v - 1]

    def pixel(self, x, y):
        v = self.p1[y][x]
        if v is None:
            v = self.p2[y][x]
        return self.backdrop if v is None else v

    def copy(self):
        c = Composer.__new__(Composer)
        c.__dict__.update(self.__dict__)
        c.p1 = [r[:] for r in self.p1]
        c.p2 = [r[:] for r in self.p2]
        c.lines = dict(self.lines)
        return c

    @staticmethod
    def fit_rows(canvases, h=152):
        """the 144 of h lines kept: the h - 144 lines most like the line above them (in every canvas)
        left out, so nothing is cut (152 NGPC lines on the 144 of the GBC)"""
        if h <= 144:
            return list(range(h))
        sc = []
        for y in range(1, h):
            d = sum(1 for cv in canvases for x in range(160) if cv.pixel(x, y) != cv.pixel(x, y - 1))
            sc.append((d, y))
        drop = {y for _, y in sorted(sc)[:h - 144]}
        return [y for y in range(h) if y not in drop]

    def build(self, y0=0, variants=(), states=(), rows=None):
        """the GBC background of lines y0 .. y0 + 143 (or of the 144 NGPC lines in rows) and of the
        other canvases, variants: one tile set and palette set for all; a map / attributes for each.
        states: palette states ({line: 3 colours}; the first, {}, the composed one): 64 bytes of
        BG palettes each, the animated lines' colours replaced"""
        rows = rows or list(range(y0, y0 + 144))
        bg = _Bg()
        allkeys = []
        for cv in (self,) + tuple(variants):
            keys = []
            for cy in range(18):
                for cx in range(20):
                    px = tuple(tuple(cv.pixel(cx * 8 + x, rows[cy * 8 + y]) for x in range(8))
                               for y in range(8))
                    keys.append(px)
                    bg.uses[px] += 1
            allkeys.append(keys)
        for key in bg.uses:
            px = [list(r) for r in key]
            cnt = Counter(c for r in px for c in r)
            if len(cnt) > 4:
                px, _ = reduce4(px, cnt)
            bg.cells[key] = px
            bg.colsets[key] = frozenset(c for r in px for c in r)
        Level.pack_palettes(bg)
        # tiles, deduplicated with flips (a cell is its palette's indices)
        tiles, tid = [], {}
        maps = []
        for keys in allkeys:
            mp, at = bytearray(), bytearray()
            self._map(bg, keys, tiles, tid, mp, at)
            maps.append(bytes(mp) + bytes(at))
        tb = bytearray()
        for t in tiles:
            for row in t:
                lo = hi = 0
                for x, v in enumerate(row):
                    lo |= (v & 1) << (7 - x)
                    hi |= (v >> 1 & 1) << (7 - x)
                tb += bytes([lo, hi])
        base = {ln: list(cs) for ln, cs in self.lines.items()}
        base[48] = [self.backdrop & 0xFFF] * 3
        out_states = []
        for st in (({},) + tuple(states)):
            pals = bytearray()
            for i in range(8):
                pal = bg.pals[i] if i < len(bg.pals) else [0]
                pal = (list(pal) + [pal[-1]] * 4)[:4]
                for c in pal:
                    ln = (c >> 12) - 1
                    c12 = c & 0xFFF
                    if ln in st:
                        k = base[ln].index(c12) if c12 in base[ln] else 0
                        c12 = st[ln][k]
                    pals += struct.pack('<H', rgb555(c12))
            out_states.append(bytes(pals))
        return dict(tiles=bytes(tb), ntiles=len(tiles), maps=maps, pals=out_states[0],
                    states=out_states, rows=rows)

    @staticmethod
    def _map(bg, keys, tiles, tid, mp, at):
        for key in keys:
            p = bg.cell_pal[key]
            ix = tuple(tuple(r) for r in Level.gbc_index(bg, key))
            found = None
            for fl, f in ((0, ix), (0x20, tuple(r[::-1] for r in ix)), (0x40, ix[::-1]),
                          (0x60, tuple(r[::-1] for r in ix[::-1]))):
                if f in tid:
                    found = (tid[f], fl)
                    break
            if found is None:
                tid[ix] = len(tiles)
                tiles.append(ix)
                found = (tid[ix], 0)
            n, fl = found
            assert n < 512, 'a screen has more than 512 tiles'
            mp.append(n & 255 ^ 0x80)               # (tiles from $8800: 128-255 then 0-127; see scr.s)
            at.append(p | (8 if n >= 256 else 0) | fl)


class _Bg:
    """what convert.Level's palette packing reads"""

    def __init__(self):
        self.uses = Counter()
        self.cells = {}
        self.colsets = {}

    def _near(self, c, pal):
        return Level._near(self, c, pal)


def obj_frames(rom, offsets, base_tile=0):
    """sprite frames (collection offsets) cut into 8 x 16 cells: (tiles, {offset: [(dy, dx, tile)]})"""
    tb, frames = bytearray(), {}
    for o in offsets:
        cells = []
        for dy, dx, rows in sonic.sprite_cells(rom, o):
            t = base_tile + len(tb) // 16
            tb += sonic.gb_rows(rows)
            cells.append((dy, dx, t))
        frames[o] = cells
    return bytes(tb), frames


def obj_pal(rom, pid):
    c = rom.palette(pid)
    return b''.join(struct.pack('<H', rgb555(v)) for v in [c[0]] + c)


# ---- the screens of the game (ROM offsets: Valley Bell's disassembly, ArtTiles.asm / spa.asm)
SEGA_TILES, SEGA_MAP = 0x04D648, 0x054B06                       # SegaScr_Tiles, _ScrMap
SEGA_PAL0, SEGA_PAL, SEGA_BACK = 0x30, 0x7C, 3                  # PalLst_SegaScr; the fade's target
PAL_BLEND = 0x03DF48                                            # PalBlendLUT
TITLE_TILES, TITLE_PALS = 0x08BD98, 0x1E369E                    # TitleScr_Tiles, TitleScr_PalLst
TITLE_MAP1, TITLE_MAP2, TITLE_COPY = 0x08F5C8, 0x08F2CC, 0x08F8C4  # TitleScr_TMap1 / 2, TMap_28F8C4
SPR_START, SPR_CONT, SPR_ROOM, SPR_PRESS = 0x9248, 0x925E, 0x9280, 0x920E   # Spr_0533 .. 0535, 0532
SPR_CURSOR = 0x2F5E                                             # Spr_0200_2F5E
TITLE_SONIC_A = [0x92A6, 0x92D4, 0x9302, 0x9330]                # Spr_0536 .. 0539 (palette $25C)
TITLE_SONIC_B = [0x935E, 0x93B8, 0x9412, 0x946C]                # Spr_053A .. 053D (palette $25B)
MENU_X, MENU_Y = 0x28, (0x7B, 0x85, 0x8F)                       # loc_3E39CD; word_3E36C0
ROOM_TILES, ROOM_PALS = 0x044368, 0x1CCB4E                      # stru_3CCB62: TDat_244368, word_3CCB4E
ROOM_MAP1, ROOM_MAP2 = 0x051E4A, 0x051B4E                       # TMap_251E4A, TMap_251B4E
# Room Select's items (off_3CCB7C: highlight / normal palette, the room, up / right / down / left)
ROOM_ITEMS = [(32, 0x70, 0x02, (3, 4, 1, None)), (33, 0x71, 0x13, (0, 4, 2, None)),
              (34, 0x72, 0x1D, (1, 4, 3, None)), (35, 0x73, 0x1B, (2, 4, 0, None)),
              (18, 0x6F, 0xFF, (None, None, None, 0))]


def blend(rom, src, dst, state):
    """BlendPalette: colours src -> dst at fade state (0-255): each channel + PalBlendLUT"""
    out = []
    for a, b in zip(src, dst):
        c = 0
        for sh in (0, 4, 8):
            ea, eb = (a >> sh) & 15, (b >> sh) & 15
            d = rom.b[PAL_BLEND + 16 * (eb - ea + 15) + (state >> 4)]
            c |= ((ea + (d - 256 if d > 127 else d)) & 15) << sh
        out.append(c)
    return out


def all_screens(rom):
    """{name: data}: the BG of each screen (maps: its variants; states: palette sets) and OBJ parts"""
    out = {}
    # SEGA (LoadSegaScreen: plane 2; line 32 palette $30 then blended to $7C, 16 a step: FadeToTitle)
    c = Composer(rom, backdrop=rom.palette(SEGA_BACK)[0], anim={32})
    c.load_tiles(SEGA_TILES)
    c.set_pal(32, SEGA_PAL)
    c.plane(2, SEGA_MAP)
    src, dst = rom.palette(SEGA_PAL0), rom.palette(SEGA_PAL)
    states = [{32: src}] + [{32: blend(rom, src, dst, 16 * k)} for k in range(1, 15)]
    out['sega'] = c.build(states=states, rows=Composer.fit_rows([c]))
    # the title (SwitchToTitle; backdrop line 48); variants: 0-3 Sonic's finger (AniScr_3E3B2A /
    # 3E3B66: Spr_0536-0539 over Spr_053A-053D at (80, 76), baked in: as sprites they would need 11
    # on a line); 4 the copyright line (TMap_28F8C4, rows 17-18); 5 it and PRESS "A" BUTTON (blinking
    # every 10 steps, loc_3E37C0); 6 the menu: START, GO TO ROOM; 7 with a save: START, CONTINUE,
    # GO TO ROOM (loc_3E39CD); the screen's 152 lines on 144: Composer.fit_rows
    c = Composer(rom, backdrop=rom.palette(591)[0])
    c.load_tiles(TITLE_TILES)
    c.load_pals(TITLE_PALS)
    c.plane(2, TITLE_MAP2)
    c.plane(1, TITLE_MAP1)
    var = []
    for k in range(4):
        v = c.copy()
        v.sprite(TITLE_SONIC_B[k], 80, 76, 0x25B)
        v.sprite(TITLE_SONIC_A[k], 80, 76, 0x25C)
        var.append(v)
    blank = var[0].copy()                   # (the texts' variants: on finger frame 0, so their
    blank.plane(1, TITLE_COPY, 0, 17)       #   rows alone differ)
    press = blank.copy()
    press.sprite(SPR_PRESS, 0x20, 0x88, 0x25F)
    menu = var[0].copy()
    menu.sprite(SPR_START, MENU_X, MENU_Y[1], 0x25F)
    menu.sprite(SPR_ROOM, MENU_X, MENU_Y[2], 0x25F)
    menus = var[0].copy()
    menus.sprite(SPR_START, MENU_X, MENU_Y[0], 0x25F)
    menus.sprite(SPR_CONT, MENU_X, MENU_Y[1], 0x25F)
    menus.sprite(SPR_ROOM, MENU_X, MENU_Y[2], 0x25F)
    cvs = var + [blank, press, menu, menus]
    rows = Composer.fit_rows(cvs)
    out['title'] = var[0].build(variants=tuple(cvs[1:]), rows=rows)
    tb, fr = obj_frames(rom, [SPR_CURSOR])
    out['title_obj'] = dict(tiles=tb, frames=fr, pals=obj_pal(rom, 0x78),
                            ys=[gby(rows, y) for y in MENU_Y])
    # Room Select (loc_3CCBF4: its palette list, planes; Spr_01DE at (96, 152), palette $6E; the
    # items' highlights: palette states 1-5)
    c = Composer(rom, anim={ln for ln, *_ in ROOM_ITEMS})
    c.load_tiles(ROOM_TILES)
    c.load_pals(ROOM_PALS)
    c.plane(2, ROOM_MAP2)
    c.plane(1, ROOM_MAP1)
    c.sprite(0x2E1E, 0x60, 0x98, 0x6E)
    states = [{ln: rom.palette(hp)} for ln, hp, *_ in ROOM_ITEMS]
    out['room'] = c.build(states=states, rows=Composer.fit_rows([c]))
    out['room_items'] = ROOM_ITEMS
    return out


def gby(rows, y):
    """the GBC line showing NGPC line y (the nearest kept one)"""
    return min(range(len(rows)), key=lambda i: abs(rows[i] - y))
