"""The Duel Room's screens (link.c, duel.c, time_trial.c ActSel_Duel*) composed from the owner's ROM."""
import os, struct, sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import screens, sonic, trial, trialroom
from screens import Composer

A = lambda a: a - 0x200000

# the link screens (r13_Conn_*, r2C_Disc_*, ShowLnkDiscnScr)
LNK_TILES, LNK_PALS, LNK_MAP, LNK_FONTS = A(0x276C36), A(0x3DF9C4), A(0x276CC8), A(0x3DF9D6)
LNK_TEXTS = (('wait', A(0x3DFAA3), 0x90C8), ('ready', A(0x3DFACA), 0x90C8), ('lost', A(0x3DFAF2), 0x90C8), ('quit', A(0x3DFB74), 0x90C6))
# the duel menu (DuelRoom_Set: tiles, palettes, maps; the words' palettes unlit / lit)
ROOM_SET, ROOM_PALS, ROOM_SPR = A(0x3D4CDC), A(0x3D4CC6), ((0x339E, 0xA7), (0x3404, 0xA8))
# the results (r19_Res_*)
RES_TILES, RES_TILES2, RES_PALS, RES_MAP = A(0x276F30), A(0x24EF84), A(0x3E1624), A(0x2779EC)
RES_OUT, RES_TXT, RES_IDX, RES_SCR = A(0x3E1686), A(0x3E1692), A(0x3E16D5), A(0x3E16E1)
# the rings' opening (RngDuel_*)
RNG_TILES, RNG_PALS = A(0x2781F0), A(0x3E2438)
RUSH_MAP, RINGS_TXT = A(0x252146), A(0x3CCCF8)


def at(a):
    """a map address ($9000 on: plane 1, $9800 on: plane 2) -> cell x, y"""
    return (a >> 1) & 31, (a >> 6) & 31


def ptext(c, o, addr, line):
    """PrintText: the string at o from the cell of a map address (1: a new line, 0: the end)"""
    x0, y = at(addr)
    x, b = x0, c.rom.b
    while b[o]:
        if b[o] == 1:
            x, y = x0, y + 1
        else:
            trialroom.glyph(c, b[o], x, y, line)
            x += 1
        o += 1


def link_canvas(rom, k):
    c = Composer(rom)
    c.load_tiles(LNK_TILES)
    c.load_pals(LNK_PALS)
    c.plane(2, LNK_MAP, 1, 1, h=17, w=18)
    _, o, a = LNK_TEXTS[k]
    ptext(c, o, a, 16 + 3)
    return c


def pal_cells(c, o, cx0, cy0, h, cells, line):
    """a map block's cells again in another palette line (DoSomethingVDP)"""
    m = screens.tmap(c.rom, o)
    for cx, cy, w, hh in cells:
        for y in range(cy, cy + hh):
            for x in range(cx, cx + w):
                my, mx = y - cy0, x - cx0
                if not (0 <= my < min(h, len(m)) and 0 <= mx < len(m[0])):
                    continue
                e = m[my][mx]
                t, p = c.tiles.get(e & 0x1FF), c.lines[line]
                for yy in range(8):
                    for xx in range(8):
                        v = t[7 - yy if e & 0x4000 else yy][7 - xx if e & 0x8000 else xx]
                        c.p1[8 * y + yy][8 * x + xx] = p[v - 1] if v else None


RUSH_GREY = ((11, 0x93D6, 7), (10, 0x93C4, 6), (9, 0x934C, 7), (7, 0x92D6, 7), (6, 0x92C4, 6), (5, 0x9256, 7), (4, 0x9244, 6),
             (3, 0x91D6, 7), (2, 0x91C4, 6), (1, 0x9156, 7))
RING_GREY = ((7, 0x93CA, 10), (6, 0x934A, 10), (5, 0x92CA, 10), (4, 0x924A, 10), (1, 0x91CA, 10))


def sel_canvas(rom, head, rush, last):
    c = Composer(rom)
    c.load_tiles(trialroom.SEL_TILES)
    c.load_pals(trialroom.SEL_PALS)
    c.plane(1, head, 0, 0, h=3)
    if rush:
        y0 = 3 if last >= 12 else 4
        c.plane(1, RUSH_MAP, 0, y0, h=16)
        if last < 12:
            c.clear(1, 0, 17, 20, 1)
        pal_cells(c, RUSH_MAP, 0, y0, 16, [(*at(a), w, 1) for n, a, w in RUSH_GREY if last < n], 16 + 2)
    else:
        ptext(c, RINGS_TXT, 0x914A, 17)
    return c


ROOM_LIT = (((0xAB, 0x21), (0xAC, 0x22), (0xAE, 0x24)), ((0xAD, 0x23), (0xAF, 0x24)))    # (r03_Duel_Blink: the choice's)
ROOM_ANIM = (0x21, 0x22, 0x23, 0x24)


def room_canvas(rom, lit=None, anim=()):
    c = Composer(rom, anim=anim)
    c.load_tiles(A(0x2474EE))
    c.load_pals(ROOM_PALS)
    for pid, ln in ROOM_LIT[lit] if lit is not None else ():
        c.set_pal(ln, pid)
    c.plane(1, A(0x25387E), 0, 0, h=19, w=20)
    c.plane(2, A(0x253582), 0, 0, h=19, w=20)
    return c


def res_canvas(rom, out, idx):
    c = Composer(rom)
    c.load_tiles(RES_TILES)
    c.load_tiles(RES_TILES2, 0xFA)
    c.load_pals(RES_PALS)
    c.plane(2, RES_MAP, 0, 0, h=32, w=32)
    c.plane(1, A(rom.u32(RES_OUT + 4 * out)), *at(0x9084), h=5, w=17)
    c.plane(1, A(rom.u32(RES_TXT + 4 * idx)), *at(0x91C0), h=3, w=20)
    return c


def rng_canvas(rom):
    c = Composer(rom)
    c.load_tiles(RNG_TILES)
    c.load_pals(RNG_PALS)
    c.plane(2, A(0x278E0E), 0, 0, h=20, w=20)
    c.plane(1, A(0x278D72), *at(0x918E), h=7, w=6)
    c.plane(1, A(0x279132), *at(0x9210), h=3, w=2)
    c.plane(1, A(0x279132), *at(0x9214), h=3, w=2)
    c.plane(1, A(0x278DCA), *at(0x910E), h=2, w=6)
    c.plane(1, A(0x278DE6), *at(0x934C), h=2, w=9)
    return c


# ---- the screens for scr.s, Sonic on them as sprites
WAIT, HOP, DOWN = (0x1E0062, 0x1E00BA), (0x1E017A, 0x1E0296), (0x8E10, 0x8E52, 0x8E6C)
LAYERS = ((0x360, 0x361), (0x362, 0x363))


class Poses:
    """Sonic's poses as OBJ cells: records (count, then y, x, tile, palette), their tiles in $8000 (8 x 16)"""
    def __init__(self, rom):
        self.rom, self.recs, self.seen, self.tiles, self.tid, self.cv = rom, [], {}, [], {}, []

    def pose(self, parts, x, y):
        """parts: (sprite, x, y, palette): the later ones under -> the pose's number"""
        k = tuple(parts)
        if k not in self.seen:
            c = Composer(self.rom)
            for f, xx, yy, pid in sorted(parts, key=lambda v: -v[3]):
                c.sprite(f, x + xx, y + yy, pid)
            self.seen[k] = len(self.cv)
            self.cv.append(c)
        return self.seen[k]

    def script(self, defs, x, y, n):
        """n steps of the two layers' scripts -> [pose, steps] ..."""
        out = []
        for _, (fr, _) in zip(range(n), trial.steps(self.rom, *defs)):
            p = self.pose([(f, xx, yy, d[q]) for o, d in zip(fr, LAYERS) for f, xx, yy, q in o], x, y)
            if out and out[-1][0] == p:
                out[-1][1] += 1
            else:
                out.append([p, 1])
        return out

    def loop(self, defs, x, y):
        fr = [f for _, (f, _) in zip(range(400), trial.steps(self.rom, *defs))]
        n = next((n for n in range(1, 200) if fr[n:] == fr[:-n]), None)
        if n is None:                               # (a start, then its loop)
            i, n = next((i, n) for i in range(1, 200) for n in range(1, 120) if fr[i + n:] == fr[i:-n])
            return self.script(defs, x, y, i), self.script(defs, x, y, i + n)
        return [], self.script(defs, x, y, n)

    def cells(self, rows):
        """the records, once the lines shown (rows) are known"""
        at = {y: i for i, y in enumerate(rows)}
        pals = [tuple(self.rom.palette(p)) for d in LAYERS for p in d]
        done = {}                                   # (the same picture at another height: the same tiles)
        for c in self.cv:
            P = {(x, at[y]): c.p1[y][x] for y in at for x in range(160) if c.p1[y][x] is not None}
            y0 = min(y for _, y in P)
            P = {(x, y - y0): v for (x, y), v in P.items()}
            k = tuple(sorted(P.items()))
            if k not in done:                       # (few on a line, then few new tiles)
                new = lambda r: len({tuple(map(tuple, v[3])) for v in r[0]} - set(self.tid))
                done[k] = min((screens.cover_cells(P, ox, oy, pals) for ox in range(-8, 0) for oy in range(-16, 0)),
                              key=lambda r: (max(r[1][0], 10), new(r), r[1][2] * 2 + r[1][1]))
            cells = done[k][0]
            b = bytearray([len(cells)])
            for y, x, p, r in cells:
                t = tuple(map(tuple, r))
                if t not in self.tid:
                    self.tid[t] = len(self.tiles)
                    self.tiles.append(t)
                b += bytes([y + y0 + 16 & 255, x + 8 & 255, 2 * self.tid[t] & 255, p | self.tid[t] >> 7 << 3])
            self.recs.append(bytes(b))
        assert len(self.tiles) <= 192 and all(r[0] <= 40 for r in self.recs), len(self.tiles)
        return self.recs

    def obj(self):
        p = [self.rom.palette(p) for d in LAYERS for p in d]
        t = b''.join(sonic.gb_rows(t) for t in self.tiles)
        x = t[4096:]                                # (from 128 on: VRAM bank 1's $8000)
        return dict(tiles=t[:4096], more=x.ljust(-(-len(x) // 256) * 256, b'\0'),
                    pals=b''.join(struct.pack('<H', screens.rgb555(v)) for q in p for v in (q[0], *q)).ljust(64, b'\0'))


def runs(s):
    return b''.join(bytes(v) for v in s) + b'\xff'


def bank1(d):
    """the background's tiles in VRAM bank 1 (the sprites' take bank 0's)"""
    d['maps'] = [bytes(m[:360]) + bytes(a | 8 for a in m[360:]) for m in d['maps']]
    assert d['ntiles'] <= 256, d['ntiles']
    d['bank1'] = True
    return d


def link_screen(rom):
    """the link's screen, its four texts; Sonic waiting, hopping, down"""
    P = Poses(rom)
    _, wait = P.loop(WAIT, 0x4C, 0x80)
    hop = P.script(HOP, 0x4C, 0x80, 0x30)
    down = P.pose([(DOWN[0], 0, 0, 0x360), (DOWN[1], 0, 0, 0x361), (DOWN[2], 0, 0, 0x362)], 0x4C, 0x80)
    cv = [link_canvas(rom, k) for k in range(4)]
    rows = Composer.fit_rows(cv + P.cv)
    d = bank1(cv[0].build(variants=tuple(cv[1:]), rows=rows))
    d['recs'] = P.cells(rows)
    d['seqs'] = [runs(wait), runs(hop), runs([(down, 255)])]
    return d, P.obj()


ROOM_ITEMS = [(0, (None, 1, None, None)), (1, (None, None, None, 0))]     # (left SONIC RUSH, right GET THE RINGS)


def room_screen(rom):
    lit = [{ln: rom.palette(p) for p, ln in st} for st in ROOM_LIT]
    c = room_canvas(rom, anim=set(ROOM_ANIM))
    for o, p in ROOM_SPR:
        c.sprite(o, 0x50, 0x4C, p)
    return screens.menu_screen(c, lit)


def all_screens(rom):
    out = {}
    out['lnk'], out['lnk_obj'] = link_screen(rom)
    out['dum'] = room_screen(rom)
    return out


def code_data(rom, sd):
    """the records and steps for duel.s; 'more' tiles by name for the data banks"""
    out, syms = [], {}
    d = sd['lnk']
    for i, r in enumerate(d['recs']):
        syms['DU_LR%d' % i] = r
        out.append('du_lr%d: incbin_bytes DU_LR%d' % (i, i))
    out.append('du_lrt: dw ' + ', '.join('du_lr%d' % i for i in range(len(d['recs']))))
    for i, (n, s) in enumerate(zip(('wait', 'hop', 'down'), d['seqs'])):
        syms['DU_LS%d' % i] = s
        out.append('du_s%s: incbin_bytes DU_LS%d' % (n, i))
    syms['DUM_TAB'] = bytes(b for code, dirs in ROOM_ITEMS for b in [code] + [0xFF if v is None else v for v in dirs])
    ac = [rom.b[A(0x3CCD7B) + i] for i in range(6)]      # (ActSel_RngActs; ActSel_RingsY by act)
    syms['TRM_DA'], syms['TRM_DY'] = bytes(ac), bytes(rom.b[A(0x3CCD6B) + 2 * i] for i in ac)
    syms['DU_RNGT'] = b''.join(struct.pack('<H', rom.level(i)['rings']) for i in range(13))       # (dplay.s: the levels' rings)
    syms['DU_GOLT'] = bytes(rom.b[A(0x39E196):A(0x39E196) + 7])                                 # (Duel_RingList)
    out += ['DU_RINGS: incbin_bytes DU_RNGT', 'DU_GOALS: incbin_bytes DU_GOLT']
    return '\n'.join(out) + '\n', syms
