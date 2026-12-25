"""Sonic Pocket Adventure for Game Boy Color: the build.

    python3 tools/spa/build.py [--rom roms/spa.ngc] [--level N] [--out build/spa.gbc]

Reads the owner's ROM (SHA-1 checked), converts the level data (tools/spa/convert.py) and assembles
our own engine (tools/spa/src/*.s) with the SM83 assembler of tools/gb into a Game Boy Color ROM
(MBC5, CGB only). Nothing from the game is stored in the repository.

Level data layout (per level, from LVL_BANK0 on):
  header bank $4000: size_x, size_y (blocks of 32 px), cell count, merged-block count (words);
                     $4010 the 8 BG palettes (RGB555, 64 bytes); $4100 each cell's attribute byte
                     (palette 0-7); $4E00 grid row pointers (bank, address low, high) per row
  grid banks:        one word per block: the merged block (plane 1 block, plane 2 block) id;
                     rows never cross a bank
  merged blocks:     32 bytes each (16 cell ids, row-major), 512 a bank
  cells:             16 bytes each (GB planar tile), 1024 a bank
  collision:         32 bytes a merged block: the collision line of each cell on plane 1 (16), then
                     plane 2 (16); line = 2 x the tile's collision value (+1 mirrored), 512 a bank
  rings:             one bank: $4000 + 2 cell: the ring cell's number k ($FFFF: none); $5000 + 2 k:
                     the cell with the ring collected; $5200 + 64 k: its 4 animation frames (16 bytes)
  ($400A: the first collision bank; $400B the ring bank; $400C-$400D: the level's height in pixels; $400E-$400F the
  player's start X, $4050-$4051 its Y)

Fixed data: bank 1 $7000-$7FFF with the player's code (sine, arc tangent, Sonic's angled animation tables, scripts, OBJ
palettes; tools/spa/sonic.py), bank 3 the collision lines, banks 4-7 Sonic's sprite frames.
"""
import os
os.environ.setdefault('OPENBLAS_NUM_THREADS', '1')         # (a process each level: regions.py)
import collections
import os
import re
import struct
import sys
import zlib

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, 'tools', 'gb'))
from asm_sm83 import asm, make_rom          # noqa: E402
import asm_sm83                             # noqa: E402
from rom import Rom, DEFAULT_ROM, ROM_BASE  # noqa: E402
from convert import Level                   # noqa: E402
import convert                              # noqa: E402
import regions                              # noqa: E402
import sonic                                # noqa: E402
import supsheet                             # noqa: E402
import ssres                                # noqa: E402
import sound                                # noqa: E402
import screens                              # noqa: E402
import boss                                 # noqa: E402
import anitab                               # noqa: E402
import card                                 # noqa: E402
import results                              # noqa: E402
import sstage                               # noqa: E402
import crush                                # noqa: E402
import voice                                # noqa: E402
import trial                                # noqa: E402
import trialroom                            # noqa: E402
import movie                                 # noqa: E402
import puzzle                               # noqa: E402
import chaos                                # noqa: E402

LVL_BANK0 = 16
SS_BANK0 = 300                                   # the special stage's tube and scripts (sstage.py)
SS_BDB = 336                                     # the turns' tables (7 banks, ss.s bd_tl)
SSR_B = 343                                      # the special stage's results: tiles, palettes (ssres.py, ssr.s)
SSR_LEN = 0x1000                                 # (at most; the bank's rest: puzzle_data's)
SS_PJB = 344                                     # the objects' projection table (4 banks, ss.s pj_tl)
MOV_BANKS = [298, 299, 335]                      # the endings' first banks (movie.py), the rest after the bosses'
BOSS_BANK0 = 348                                 # the bosses' data (boss.py): banks 348-511; the screens' from 256
LINE_BANK = 3
SND_BANK = 9                                     # the sound driver; its sounds from bank 10 (sound.py)
SPR_BANK = 4
BOSSB = 15                                       # the bosses' code (boss.s); bow.s goes there too
CARDB = 14                                       # the title cards (card.s)
SS2B = 255                                       # the special stage's objects (ss2.s)
OBJ2B = 254                                      # Cosmic Casino's objects (objcc.s)
SAVEB = 251                                      # the save, Zone Select, the continue screen (save.s)
VOICEB = 252                                     # the SEGA screen's voice (voice.py, voice.s)
OBJ5B = 249                                       # Last Utopia's bad ending in the level (bend.s)
CHAOSB = 247                                    # Chaotic Space (chaos.py, chaos.s)
MOVB = 248                                       # the endings' and the docking's player (mov.s; movie.py)
TROOMB = 240                                     # the Trial Room (troom.s)
TRIAL_B = range(241, 247)                         # its cards at the acts' ends (results.py pack_trial, tend.s)
TROOM_BANK0 = 501                                # its boards' tiles, all their phases, and the rest (trialroom.py): to 511
OBJ4B = 250                                      # the later bosses: Silver Sonic (silver.s)
OBJ3B = 253                                      # water, Aquatic Relix's objects (ar.s)
BOW_LEN = 0x540                                  # (bow.s: WRAM 7 $D340-$D87F)
RING_TILES = 0x042442                             # RingTileData: 4 frames of 4 tiles
TAB = 0x6800                                     # bank 1 tables (with the player)
SCRIPTS_AT = 0x1000                              # (the player's scripts: up to 2 KB, TAB + $1000)
SUP_PALS = 0x4F00                                # bank 2: Super Sonic's palettes (bgc.s fd_vbl)
BGC_TAB = 0x5000                                 # bank 2: the levels' palette cycles (bgc.s)
DEMO_LEVELS, DEMO_PTRS = 0x23B052, 0x23C330         # Demo_LevelList, Demo_PtrList (the owner's ROM)
DEMO_TAB = 0x6F00                                # bank 2: the demos' levels and recorded keys (bgc.s dm_*)


def rgb555(c12):
    r, g, b = c12 & 15, (c12 >> 4) & 15, (c12 >> 8) & 15
    f = lambda v: v * 2 + (v >> 3)
    return f(r) | f(g) << 5 | f(b) << 10


def gb_tile(px, pal):
    """8x8 colours -> 16 bytes GB planar, colour index = position in the palette"""
    out = bytearray()
    for row in px:
        lo = hi = 0
        for x, c in enumerate(row):
            v = pal.index(c)
            lo |= (v & 1) << (7 - x)
            hi |= (v >> 1) << (7 - x)
        out += bytes([lo, hi])
    return bytes(out)


OBJPTRLIST = 0x19F580                              # ObjectPtrList (122 object structures, by id - 1)
LVLOBJLIST = 0x19F796                              # LvlObjList (13 levels)


def cached(name, rom, fn):
    """fn() cached in build/spa_cache by the ROM and the tools' sources"""
    import hashlib
    import pickle
    h = hashlib.sha1()
    for f in ('sonic.py', 'rom.py', 'screens.py', 'convert.py') + ('puzzle.py',) * name.startswith('puz') + ('trial.py',) * name.startswith('tr_') + ('trial.py', 'trialroom.py') * name.startswith('troom') + ('movie.py', 'ending.py') * name.startswith('mov') + ('chaos.py', 'results.py', 'boss.py') * (name == 'chaos'):
        h.update(open(os.path.join(HERE, f), 'rb').read())
    h.update(rom.b[:0x1000] + name.encode())
    cdir = os.path.join(ROOT, 'build', 'spa_cache')
    cf = os.path.join(cdir, '%s_%s.pkl' % (name, h.hexdigest()[:16]))
    if os.path.exists(cf):
        return pickle.load(open(cf, 'rb'))
    v = fn()
    os.makedirs(cdir, exist_ok=True)
    pickle.dump(v, open(cf, 'wb'))
    return v


def ngp_chunks(rom):
    """the 16 KB chunks of the original ROM copied whole: object structures, scripts, hit boxes
    ($190000-$1EFFFF), the level object lists, the palette collection; an original pointer
    P ($2xxxxx) is then in GBC bank CHUNKMAP[(P - $200000) >> 14] at $4000 + (P & $3FFF)"""
    cs = set(range(0x190000 >> 14, 0x1F0000 >> 14))
    cs.add(0x03C748 >> 14)
    cs.add((0x03C748 + 6 * 1024) >> 14)
    for i in range(13):
        o = rom.ptr(LVLOBJLIST + 4 * i)
        w, h = rom.b[o], rom.b[o + 1]
        end = o + 2 + 2 * w * h
        for k in range(w * h):                     # (the screens' lists after the pointers)
            off = rom.u16(o + 2 + 2 * k)
            if off:
                p = o + 2 + off
                end = max(end, p + 2 + 10 * rom.b[p + 1])
        for c in range(o >> 14, (end >> 14) + 1):
            cs.add(c)
        for k in range(w * h):                     # (data the entries point to: paths, ...)
            off = rom.u16(o + 2 + 2 * k)
            if off:
                p = o + 2 + off
                for j in range(rom.b[p + 1]):
                    e = p + 2 + 10 * j
                    v = rom.b[e + 6] | rom.b[e + 7] << 8 | rom.b[e + 8] << 16
                    if 0x200000 <= v < 0x400000 and rom.b[e] != 0x3D:   # (Obj3D's: its circle, no address)
                        cs.add((v - 0x200000) >> 14)
                        if v & 0x3FFF >= 0x3400:   # (what may run on into the next: a path is far shorter)
                            cs.add(((v - 0x200000) >> 14) + 1)
    cs.add(SYN_AT >> 14)                           # (a chunk of our own data where the original ROM is empty: syn_chunk)
    return sorted(cs)


CIDX_BANK = 236                                  # the sprites' numbers by offset (ospr.s coll_find): 4 banks
SYN_AT = 0x1F4000                                  # (the original's $3F4000: unused, all $FF)


def syn_chunk(rom):
    """data the original makes at run time that the port reads as original data (boxes by address): Obj68_Load's
    two hit boxes for spike counts n = 0 .. 31 (12 bytes each: the body box x -8n, y 0, w 16n, h 24; the attack box
    x 2 - 8n, y 23, w 16n - 4, h 3; byte arithmetic as WriteHitboxData's)"""
    assert set(rom.b[SYN_AT:SYN_AT + 0x4000]) == {0xFF}, 'the original ROM at $3F4000 is not empty'
    b = bytearray(rom.b[SYN_AT:SYN_AT + 0x4000])
    for n in range(32):
        c = 16 * n & 255
        a = c >> 1
        b[12 * n:12 * n + 12] = bytes([-a & 255, 0, c, 24, 0x80, 0x80, -(a - 2) & 255, 23, c - 4 & 255, 3, 0x80, 0x80])
    for n in range(16):                              # Obj78_Load's flame, n x 32 px long: at +$180, 6 bytes each
        c = 32 * n & 255
        b[0x180 + 6 * n:0x186 + 6 * n] = bytes([-(c >> 1) - 1 & 255, 0xEC, c, 0x28, 0x80, 0x80])
    assert bytes(rom.b[0x1D110C:0x1D1112]) == b'\x80\x80\xff\xff\x80\x80'     # Obj73's box starts as an end mark does
    b[0x208:0x212] = b'\x81\x80\xfe\xff\x80\x81\xff\xfe\x80\x80'           #   (it is read): two in its place
    for n in range(32):                              # Obj50_Load's spring (n x 24 px high) at +$220, Obj60_Load's lava
        b[0x220 + 6 * n:0x226 + 6 * n] = bytes([0, 0xF8, 8, 24 * n & 255, 0x80, 0x80])      # (n x 8 px long) at +$2E0
        c = 8 * n & 255
        b[0x2E0 + 6 * n:0x2E6 + 6 * n] = bytes([-(c >> 1) & 255, 0xFA, c, 8, 0x80, 0x80])
    for n in range(8):                               # Obj51_Load's crushers, n x 24 px: at +$3A0 (down), +$3D0 (up)
        b[0x3A0 + 6 * n:0x3A6 + 6 * n] = bytes([0xF4, 0, 24 * n & 255, 8, 0x80, 0x80])
        b[0x3D0 + 6 * n:0x3D6 + 6 * n] = bytes([0xF4, 0xF8, 24 * n & 255, 8, 0x80, 0x80])
    return b


class _Off:
    """a bank's bytes addressed by CPU address"""
    def __init__(self, buf, base):
        self.buf, self.base = buf, base

    def __setitem__(self, k, v):
        self.buf[k.start - self.base:k.stop - self.base] = v


def gb_idx(ix):
    """8x8 palette indices -> 16 bytes GB planar"""
    out = bytearray()
    for row in ix:
        lo = hi = 0
        for x, v in enumerate(row):
            lo |= (v & 1) << (7 - x)
            hi |= (v >> 1) << (7 - x)
        out += bytes([lo, hi])
    return bytes(out)


def obj_index(rom, index):
    """the level's objects for the loader (LoadObjects), GB-ready: $4000 screens across, down; $4002
    the screens' lists (64 a row, 2-byte offsets, 0 none); a list: count, its first slot, then per
    object X (2), Y (2), 1 when always active (its structure's +8 bit 1), the entry's address (3)"""
    b = bytearray(0x4000)
    o = rom.ptr(LVLOBJLIST + 4 * index)
    w, h = rom.b[o], rom.b[o + 1]
    assert w <= 64 and h <= 16
    b[0], b[1] = w, h
    pos = 2 + 2 * 64 * h
    done = {}
    for k in range(w * h):
        off = rom.u16(o + 2 + 2 * k)
        if not off:
            continue
        if off not in done:
            p = o + 2 + off
            n = rom.b[p + 1]
            done[off] = 0x4000 + pos
            b[pos], b[pos + 1] = n, rom.b[p]
            pos += 2
            for j in range(n):
                e = p + 2 + 10 * j
                st = rom.u32(OBJPTRLIST + 4 * (rom.b[e] - 1)) - 0x200000
                a = e + 0x200000
                b[pos:pos + 8] = rom.b[e + 2:e + 6] + bytes([(rom.b[st + 8] >> 1) & 1, a & 255, (a >> 8) & 255, a >> 16])
                pos += 8
        x, y = k % w, k // w
        q = 2 + 2 * (64 * y + x)
        b[q:q + 2] = bytes([done[off] & 255, done[off] >> 8])
    assert pos <= 0x4000
    return b[:pos]


def wall_cells(rom, index):
    """the cells of the level's breakable walls (Obj1C: entry +6 blocks of 32 x 32 from its X, Y,
    stepping by +7: 0 right, 1 up, 2 left, 3 down)"""
    lv = rom.level(index)
    hgt = lv['size_y'] * 32
    o = rom.ptr(LVLOBJLIST + 4 * index)
    out = set()
    if o < 0:
        return out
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
            if rom.b[e] != 0x1C:
                continue
            x, y = rom.u16(e + 2), rom.u16(e + 4)
            n = rom.b[e + 6] or 1
            dx, dy = ((32, 0), (0, 32), (-32, 0), (0, -32))[rom.b[e + 7] & 3]
            for i in range(n):
                for px in range(x - 16, x + 16, 8):
                    for py in range(y - 16, y + 16, 8):
                        out.add((px // 8, (hgt - 1 - py) // 8))
                x, y = x + dx, y + dy
    return out


CAP_CELLS = (0x1DD383, 0x1DD393)                   # Obj10_Cells1 / 2 (level 1 the second)
CAP_TILES = (0x04FF68, 0x05003A)                   # its 13 tiles (CopyTileBlk to tile $140)
CAP_PALS = 0x1DD3CF                                # Obj10_PalLst: plane-2 lines 14, 15
CAP_SPAL = (0x163, 0x15F)                          # its sprite palettes (Obj10_Main: slots 0, 1)
CAP_PIECES = (0x1DD44B, 0x1DD451, 0x1DD45B)        # the burst's pieces' scripts (Obj10_Burst)


def _spr_entries(rom, o):
    """an animation script's sprite-with-flags commands ($0E ff sprite) from o (asCopy4 $07 skipped)
    -> [(sprite, palette slot)] up to the first other command"""
    out = []
    while True:
        if rom.b[o] == 0x07:
            o += 6
        elif rom.b[o] == 0x0E:
            out.append((rom.u16(o + 2), rom.b[o + 1] & 1))
            o += 4
        else:
            return out


def bad_end(rom, L):
    """Last Utopia's bad ending (boss.py END_*): plane 2's changed cells as blocks of their own, with the tiles and the
    palette they are drawn with -> {(block x, y): number}"""
    m = boss.END_M2
    w, h = rom.b[m], rom.b[m + 1]
    base = len(L.tiles)
    L.tiles = list(L.tiles) + rom.tile_data(boss.END_T2)
    assert len(L.tiles) <= 0x200
    used = {e >> 9 & 15 for row in L.b2 for v in row for r in L.block(v) for e in r}
    pals = {d - 32: pid for d, pid in rom.pal_list(boss.END_PALS) if d >= 32}
    L.p2 = list(L.p2) + [[0, 0, 0]] * (16 - len(L.p2))
    for ln, pid in pals.items():
        assert ln not in used, 'the bad ending\'s palette line'
        L.p2[ln] = rom.palette(pid)
    out = {}
    for y in range(h):
        for x in range(w):
            cx, cy = boss.END_CX + x, boss.END_CY + y
            e = rom.u16(m + 4 + 2 * (y * w + x))
            assert e >> 9 & 15 in pals
            at = (cx >> 2, cy >> 2)
            if at not in out:
                out[at] = 0x30000 + len(out)
                L._blk[out[at]] = [list(r) for r in L.block(L.b2[at[1]][at[0]])]
            L._blk[out[at]][cy & 3][cx & 3] = (e & 0xFE00) | (e & 0x1FF) - boss.END_V2 + base
    return out


def capsules(rom, L, index):
    """the end-of-act capsule (Obj10): its body is the level's plane-2 cells round it, which Obj10_Main
    gives palette 14 / 15 (Obj10_Cells: dx, dy, columns, rows, the attribute byte $1C / $1E) and whose
    tiles $140-$14C it replaces (CopyTileBlk); done here once for good: those cells get new blocks
    with the capsule's tiles (after the level's) and palettes (plane 2's lines 14, 15)"""
    o = rom.ptr(LVLOBJLIST + 4 * index)
    w, h = rom.b[o], rom.b[o + 1]
    caps, seen = [], set()
    for k in range(w * h):
        off = rom.u16(o + 2 + 2 * k)
        if not off or off in seen:
            continue
        seen.add(off)
        p = o + 2 + off
        for j in range(rom.b[p + 1]):
            e = p + 2 + 10 * j
            if rom.b[e] == 0x10:
                caps.append((rom.u16(e + 2) + 3, rom.u16(e + 4)))
    if not caps:
        return set()
    two = 1 if index == 1 else 0
    base = L.cap_base = len(L.tiles)
    L.tiles = list(L.tiles) + rom.tile_data(CAP_TILES[two])
    assert len(L.tiles) <= 0x200
    # (lines 14, 15 are loaded with the capsule at the act's end; the level may draw with its own till then (Secret Plant
    #  2's pink water): the capsule's are lines 30, 31 here, bit 13 of an entry the line's fifth)
    L.p2 = list(L.p2) + [[0, 0, 0]] * (32 - len(L.p2))
    for line, pid in rom.pal_list(CAP_PALS):
        L.p2[line - 32 + 16] = rom.palette(pid)
    hgt = L.lv['size_y'] * 32
    syn = {}
    for X, Y in caps:
        t = CAP_CELLS[two]
        while rom.b[t] != 0xFF:
            dx, dy, cols, rows, attr = rom.b[t:t + 5]
            t += 5
            cx0, cy0 = (X + dx - 0x13) // 8, (hgt - 1 - (Y - dy + 0x2F)) // 8
            for cy in range(cy0, cy0 + rows):
                for cx in range(cx0, cx0 + cols):
                    bx, by = cx >> 2, cy >> 2
                    if (bx, by) not in syn:
                        blk = [list(r) for r in L.block(L.b2[by][bx])]
                        bid = 0x10000 + len(syn)
                        L._blk[bid] = blk
                        L.b2[by][bx] = bid
                        syn[(bx, by)] = blk
                    blk = syn[(bx, by)]
                    e2 = blk[cy & 3][cx & 3]
                    tl = e2 & 0x1FF
                    if 0x140 <= tl < 0x140 + len(L.tiles) - base:
                        L.coll_alias[base + tl - 0x140] = tl
                        tl = base + tl - 0x140
                    blk[cy & 3][cx & 3] = (e2 & 0xC000) | 0x2000 | tl | (attr & 0x1E) << 8
    # its closed look's dome panels (the sprites that fly off at the burst as pieces): drawn into the
    # background here (the GBC's 10 sprites a line would drop some), cells removable (L.walls) so that
    # the burst takes them away (src/boss.s cap_burst: wall_rm); the switch and the base stay sprites.
    # (the first sprite of a script lies on top: the panels lie under them)
    st = rom.ptr(OBJPTRLIST + 4 * (0x10 - 1))
    closed = _spr_entries(rom, (rom.u32(st + 3) & 0xFFFFFF) - 0x200000)
    panels = {spr for o in CAP_PIECES for spr, _ in _spr_entries(rom, o)}
    pals = [rom.palette(p) for p in CAP_SPAL]
    L.ovl = getattr(L, 'ovl', [None])
    syn1, cells = {}, set()
    for X, Y in caps:
        px = {}
        for spr, slot in reversed(closed):
            if spr not in panels:
                continue
            for t, x, y in sonic.sprite_list(rom, spr):
                tp = rom.tile_px(rom.b[sonic.SPR_TILES + 16 * t:sonic.SPR_TILES + 16 * t + 16])
                for yy in range(8):
                    for xx in range(8):
                        if tp[yy][xx]:
                            px[(X + x + xx, hgt - 1 - Y + y + yy)] = pals[slot][tp[yy][xx] - 1]
        for c in sorted({(x >> 3, y >> 3) for x, y in px}):
            cx, cy = c
            grid = [[px.get((8 * cx + x, 8 * cy + y)) for x in range(8)] for y in range(8)]
            bx, by = cx >> 2, cy >> 2
            if (bx, by) not in syn1:
                blk = [list(r) for r in L.block(L.b1[by][bx])]
                bid = 0x20000 + len(syn1)
                L._blk[bid] = blk
                L.b1[by][bx] = bid
                syn1[(bx, by)] = blk
            blk = syn1[(bx, by)]
            assert blk[cy & 3][cx & 3] & 0x1FF == 0, 'capsule panels over plane 1'
            L.ovl.append(grid)
            blk[cy & 3][cx & 3] = (len(L.ovl) - 1) << 16
            cells.add(c)
    return cells


def ga2_floor(rom, L, index):
    """Gigantic Angel 2's floor over the shaft (Obj7A and its twelve blocks, sprites on the NGPC: 13 a line): drawn into
    plane 1 here, removable, for its opening (src/utopia.s k6g_flr). -> its cells"""
    if index != 11:
        return set()
    hgt = rom.level(index)['size_y'] * 32
    (t, x, y), = sonic.sprite_list(rom, 0x60CC)
    pal = rom.palette(0xC2)
    tp = rom.tile_px(rom.b[sonic.SPR_TILES + 16 * t:sonic.SPR_TILES + 16 * t + 16])
    grid = [[pal[v - 1] if v else None for v in r] for r in tp]
    L.ovl = getattr(L, 'ovl', [None])
    L.ovl.append(grid)
    cells = set()
    for i in range(13):
        px, py = 0x188 + 8 * i + x, hgt - 1 - 0x4B8 + y
        assert px & 7 == 0 and py & 7 == 0
        cx, cy = px >> 3, py >> 3
        bx, by = cx >> 2, cy >> 2
        if L.b1[by][bx] < 0x20000:
            bid = 0x20000 + len([k for k in L._blk if k >= 0x20000])
            L._blk[bid] = [list(r) for r in L.block(L.b1[by][bx])]
            L.b1[by][bx] = bid
        blk = L._blk[L.b1[by][bx]]
        assert blk[cy & 3][cx & 3] & 0x1FF == 0, 'the floor over plane 1'
        blk[cy & 3][cx & 3] = (len(L.ovl) - 1) << 16
        cells.add((cx, cy))
    return cells


BOW_LABELS = {}                                     # (bow.s's labels at their WRAM 7 addresses: written into the .sym)


def bow_code(flags, syms):
    """src/bow.s for WRAM 7 $D300: assembled at $5300 and at $5400 (bank 1 as a stand-in); the bytes that
    differ by one are the high bytes of its own addresses, moved by $80 to $D3xx"""
    text = ''.join(inline_fields(condp(open(os.path.join(HERE, 'src', f)).read(), flags)) + '\n'
                   for f in ('hw.s', 'defs.s'))
    body = cond(open(os.path.join(HERE, 'src', 'bow.s')).read(), flags)
    ra = asm(text + body, syms=dict(syms))
    rb = asm(text + body.replace('section bank 1, $5340', 'section bank 1, $5440'), syms=dict(syms))
    a, b = bytes(ra.banks[1][0x1340:]), bytes(rb.banks[1][0x1440:])
    n = ra.labels['bw_end'] - 0x5340
    BOW_LABELS.update({k: v - 0x5340 + 0xD340 for k, v in ra.labels.items() if 0x5340 <= v <= 0x5340 + n and k not in syms})
    a, b = bytearray(a[:n]), b[:n]
    for i in range(n):
        if a[i] != b[i]:
            assert (b[i] - a[i]) & 255 == 1, 'bow.s relocation at %d' % i
            a[i] = (a[i] + 0x80) & 255
    return bytes(a)


TRIAL_CARDS = {}                                    # {level: its Trial Room card (results.py pack_trial), at $4000}
N50_CARDS = {}


def card_ends():
    """banks of code with room at their end for the Trial Room's cards: from where"""
    return {OBJ5B: 0xF00, VOICEB: 0x1D00}


def trial_cards(lb, hdr_banks, first):
    """the Trial Room's cards into banks TRIAL_B and the ends of card_ends()'s (each at a multiple of 256; its addresses
    moved there); in the level's header(s) $4059 the page, the bank"""
    room = {k: 64 for k in TRIAL_B}                 # (pages; they fit only just: searched)
    room.update({k: 64 - (v >> 8) for k, v in card_ends().items()})
    todo = sorted(((-(-len(d) // 256), i) for i, d in TRIAL_CARDS.items()), reverse=True)

    def place(n):
        if n == len(todo):
            return {}
        tried = set()
        for k in sorted(room, key=lambda k: room[k]):
            if room[k] >= todo[n][0] and room[k] not in tried:
                tried.add(room[k])
                at = 64 - room[k]
                room[k] -= todo[n][0]
                r = place(n + 1)
                if r is not None:
                    return dict(r, **{str(todo[n][1]): (k, at << 8)})
                room[k] += todo[n][0]
    pl = place(0)
    assert pl, 'the Trial Room\'s cards: no room for %s pages' % [n for n, _ in todo]
    for i, d in sorted(TRIAL_CARDS.items()):
        k, at = pl[str(i)]
        d = bytearray(d)
        for n in range(d[0]):                       # (the pictures' tiles, their numbers, their cells)
            o = 0x200 + 10 * n
            assert d[o] == 0
            for p in (1, 4, 6):
                d[o + p + 1] += at >> 8
        lb.setdefault(k, bytearray(0x4000))[at:at + len(d)] = d
        hb = hdr_banks[i - first]
        for h in {hb} | ({lb[hb][0x58]} if i == boss.END_LEVEL else set()):
            v = bytearray(lb[h])
            v[0x59], v[0x5A] = 0x40 + (at >> 8), k
            lb[h] = v


def n50_cards(banks, hdr_banks, first):
    """NOT ENOUGH RINGS (results.py pack_n50) into the free ends of the low data banks (the last thing done: only banks
    whose data is known to end there: shorter than a bank); in the level's header(s) $405B the page, the bank"""
    room = {k: -(-len(d) // 256) for k, d in banks.items() if LVL_BANK0 <= k < 240 and len(d) < 0x3C00}
    for i, d in sorted(N50_CARDS.items(), key=lambda t: -len(t[1])):
        d = bytearray(d)
        n = -(-len(d) // 256)
        k = min((k for k in room if room[k] + n <= 64), key=lambda k: (64 - room[k], k), default=None)
        assert k is not None, 'NOT ENOUGH RINGS: no room for %d pages' % n
        at = room[k]
        room[k] += n
        for m in range(d[0]):
            o = 0x200 + 10 * m
            for p in (1, 4, 6):
                d[o + p + 1] += at
        banks[k] = bytearray(banks[k]).ljust(at << 8, b'\0') + d
        hb = hdr_banks[i - first]
        for h in {hb} | ({banks[hb][0x58]} if i == boss.END_LEVEL else set()):
            v = bytearray(banks[h])
            v[0x5B], v[0x5C] = 0x40 + at, k
            banks[h] = v


def level_banks(rom, index, bank0, hb):
    """{bank: 16 KB} for one level and the info line (cached in build/spa_cache by the ROM and the
    converter's sources; the bank numbers are relative inside the cache); the boss's data goes to
    the banks from hb on (256 and up: bow.s maps them with the bank's bit 8 set)"""
    import hashlib
    import pickle
    h = hashlib.sha1()
    for f in ('convert.py', 'rom.py', 'sonic.py', 'boss.py', 'card.py', 'results.py', 'regions.py'):
        t = open(os.path.join(HERE, f), encoding='utf-8').read()
        if f == 'sonic.py':                         # (not the scripts' list: nothing of the levels)
            t = t.split('SCRIPTS = {')[0] + t.split('\n}\n', 1)[1]
        h.update(t.encode())
    t = open(os.path.abspath(__file__), encoding='utf-8').read()     # (this file: the levels' part only, up to cond)
    a, c = t.index('def ngp_chunks('), t.index('def gb_idx(')
    h.update((t[:a] + t[c:t.index('\ndef cond(')]).encode())
    h.update(rom.b[:0x1000] + bytes([index]))
    h.update(repr(card.TEST_POS).encode())        # (a test build's --pos: the card's start)
    cdir = os.path.join(ROOT, 'build', 'spa_cache')
    cf = os.path.join(cdir, '%02d_%s.pkl' % (index, h.hexdigest()[:16]))
    if os.path.exists(cf):
        rel, info, n, start, loc = pickle.load(open(cf, 'rb'))
        if 'slots' in loc:                          # (Cosmic Casino's slot machines: their symbols' cells)
            SLOT_IDS[index] = loc['slots']
    else:
        rel, info, n, start = _level_banks(rom, index, 0)
        loc = {'slots': SLOT_IDS[index]} if index in SLOT_IDS else {}
        os.makedirs(cdir, exist_ok=True)
        pickle.dump((rel, info, n, start, loc), open(cf, 'wb'))
    banks = {}
    rel = dict(rel)
    TRIAL_CARDS[index] = rel.pop(2000)
    N50_CARDS[index] = rel.pop(2001)
    REG[index] = rel.pop(2002)
    nb = sum(1 for k in rel if k >= 1000)
    hk = [0] + ([rel[0][0x58]] if rel[0][0x58] != 0xFF else [])     # (the header; Last Utopia: the bad ending's too)
    for h0 in (rel[k] for k in hk):
        if h0[0xF00] != 1 or h0[0xFC3] != 1:         # an arena of several colours: D_GC's table of the 'ae P_z'
            continue
        gk = 1000 + h0[0xFC0]                        #   places (NP x 8, bank and address; in the grid's blob: not
        o = h0[0xFC1] + (h0[0xFC2] << 8) - 0x4000    #   among the directory's records) to the banks from hb on
        g = bytearray(rel[gk])
        for i in range(8 * h0[0xF08]):
            g[o + 3 * i] = (g[o + 3 * i] + hb - 256) & 255
        rel = dict(rel)
        rel[gk] = g
    for k, v in rel.items():
        v = bytearray(v)
        if k in hk:                                  # (the header's bank numbers)
            for o in (8, 9, 10, 11, 0x52) + ((0x58,) if len(hk) > 1 and k == 0 else ()):
                v[o] += bank0
            if v[0xF00] == 1:                        # (the boss directory's banks: the low byte)
                for o in range(0xF90, 0xFDB, 3):
                    if v[o + 1] or v[o + 2]:
                        v[o] += hb - 256
                v[0xFE2] += hb - 256                 # (D_TQB)
            for y in range(v[2]):
                v[0xE00 + 3 * y] += bank0
            v[0x54] += hb - 256                      # (the title card's banks: card.py)
            if v[0x55] != 0xFF:                      # (the act results': results.py)
                v[0x55] += hb - 256
        banks[k - 1000 + hb if k >= 1000 else k + bank0] = v
    info = re.sub(r'banks 0-(\d+)', lambda m: 'banks %d-%d' % (bank0, bank0 + int(m.group(1))), info)
    if nb:
        info += ', the boss and the title card in banks %d-%d' % (hb, hb + nb - 1)
    return banks, info, n + bank0, start, hb + nb


# places the player looks at long, whose cells are weighted in the palette packing (convert.py Level.merge
# keep_areas: X0, X1, Y0, Y1 bottom-up, weight): Knuckles' arena (Aquatic Relix 2: its back wall, plane 2's
# three purples, lost to the level's other colours otherwise; a short strip of water surface over bricks pays)
KEEP_AREAS = {7: [(6320, 6530, 640, 880, 3)]}


# palettes by region (regions.py, src/regpal.s): Sky Chase has its own way, Last Utopia no need
NO_REGIONS = {8, 12}
RGN_BANK, RGN_AT, RGN_D = 1023, 0x6A80, 0x5900       # (assembled as bank 1023; in the header banks its code, a level's data)
REG_FIT = {1: (980, 3000), 7: (1024, 3000), 9: (1980, 1005)}       # (level: its most cells and merged blocks)
REG = {}                                            # level -> its data (regions.py Regions.table)


# Cosmic Casino's slot machines (Obj4E, entry +6 set; slot.s): each of the three windows of 3 x 3 cells shows a symbol
# of 9 tiles, which the original copies over the windows' own tiles ($170, $180, $190; at the level's start those of the
# symbols 0, 1, 2), with the symbol's palette line. Here a cell for each tile of each symbol: 0, 1, 2 the windows' own
# cells, 3, 4, 5 cells more; the windows' cells are numbered 228-254 in the ring bank's table and ring.s ring_sub puts the
# cell of what turns there now in their place. SLOT_IDS: the first cell of each symbol's nine (they follow each other)
SLOT_TILES, SLOT_PALS, SLOT_N, SLOT_W = 0x1D032A, 0x1D06D2, 228, 24
SLOT_IDS = {}


def slot_keys(rom, L, index):
    """the six symbols' cells (plane 1 / plane 2 entries); the tiles of 3-5 go after the level's"""
    if index not in (4, 5):
        return []
    e1 = {k1 for cy in range(L.lv['size_y'] * 4) for cx in range(L.lv['size_x'] * 4)
          for k1, k2 in [L.entry(cx, cy)] if 0x170 <= k2 & 0x1FF <= 0x198}
    assert len(e1) == 1, 'the slot machines\' plane 1'
    e1 = e1.pop()
    px = [rom.tile_px(rom.b[SLOT_TILES + 16 * i:SLOT_TILES + 16 * i + 16]) for i in range(54)]
    base = len(L.tiles)
    L.tiles = list(L.tiles) + px[27:]
    out = []
    for q in range(6):
        t0 = 0x170 + 16 * q if q < 3 else base + 9 * (q - 3)
        assert [L.tiles[t0 + i] for i in range(9)] == px[9 * q:9 * q + 9]
        out.append([(e1, rom.u16(SLOT_PALS + 2 * q) & 0x1E00 | t0 + i) for i in range(9)])
    return out


def _sc_merge(L):
    """Sky Chase: arena palettes 1 (the grey girders) and 2 (the Aerobase bridge at the end) on palette 1, swapped
    by the camera's X between them (bgc.s bgc_scsw); the arena on palettes 0-1, the plane's six lines on 2-7"""
    assert L.arena_k == 3 and len(L.pals) >= 3
    xs = {p: [] for p in (1, 2)}
    for cy in range(L.lv['size_y'] * 4):
        for cx in range(L.lv['size_x'] * 4):
            p = L.cell_pal[L.entry(cx, cy)]
            if p in xs:
                xs[p].append(cx)
    a1, b2 = (max(xs[1]) + 1) * 8, min(xs[2]) * 8         # (girders end, bridge starts; the screen 160 wide)
    assert a1 + 160 <= b2, (a1, b2)
    L.swap_x = (a1 + b2 - 160) // 2                     # (the camera's X from which it is the bridge's)
    assert not set(L.rings) & {k for k, p in L.cell_pal.items() if p == 2}
    L.pal_merge(2, 1)
    L.arena_k = 2


def _level_banks(rom, index, bank0):
    L = Level(rom, index)
    L.coll_alias = {}
    L.keep_areas = KEEP_AREAS.get(index, [])
    slots = slot_keys(rom, L, index)                 # (before the capsule's tiles)
    L.keep_cells = {k: SLOT_W for q in slots for k in q}
    if slots:                                        # (the machines' bars, Sonic behind them)
        L.PR_W = {0x9AE: 40, 0x9AF: 40}
    cap = capsules(rom, L, index) | ga2_floor(rom, L, index)
    tcard = card.Card(rom, L, index, LVLOBJLIST, screens.PAL_BLEND)
    endb2 = bad_end(rom, L) if index == boss.END_LEVEL else None      # (Last Utopia's bad ending: plane 2 changed)
    L.merge(wall_cells(rom, index) | cap, extra=list(tcard.variants()) + [k for q in slots for k in q] + [
        (e1, e2) for (bx, by), v in sorted((endb2 or {}).items())
        for r1, r2 in zip(L.block(L.b1[by][bx]), L.block(v)) for e1, e2 in zip(r1, r2)])
    LE = None
    if endb2:
        import copy
        LE = copy.copy(L)
        LE.b2 = [list(r) for r in L.b2]
        for (bx, by), v in endb2.items():
            LE.b2[by][bx] = v
    if index in boss.LEVEL_BOSS:                     # (a boss's arena: its first palettes only, boss.py)
        L.arena = set(boss.area_keys(L, index, boss.LEVEL_BOSS[index]).values())
        L.arena_k = boss.ARENA_K.get(index, 4)
        if LE:
            x0, y0, x1, y1 = boss.END_AREA
            L.arena |= {LE.entry(cx, cy) for cy in range(y0, y1) for cx in range(x0, x1)}
        L.ARENA_W = 2
    if index == boss.PLANE_LEVEL:                    # (Tails's plane: the sky on palettes 0-2, the plane 3-7;
        L.arena = {L.entry(cx, cy) for cx in range(L.lv['size_x'] * 4)  # the title card's own cells free)
                   for cy in range(L.lv['size_y'] * 4)}
        L.arena_k = 3
    L.pack_palettes()
    rg = None
    if index not in NO_REGIONS:
        ec = results.end_camera(rom, L, LVLOBJLIST, index)
        cams = list(tcard.cams) + ([ec] if ec else [])
        W, H = L.lv['size_x'] * 4, L.lv['size_y'] * 4
        under = {(c, r) for x, y in cams for r in range(max(0, y >> 3), min(H, (y >> 3) + 20))
                 for c in range(max(0, x >> 3), min(W, (x >> 3) + 22))}
        keep = {k for q in slots for k in q}
        ends = [ec] if ec else []                    # (the title cards' places have palettes of their own: card.py)
        dc = set(boss.area_keys(L, index, boss.LEVEL_BOSS[index])) if index in boss.LEVEL_BOSS else set()
        dc |= {(cx, cy) for cy in range(H) for cx in range(W) if L.entry(cx, cy) in keep}
        rg = regions.Regions(L, ends, dc, under, keep, tcard.cams[:1]).fit(*REG_FIT.get(index, (1980, 3000))).apply()
    L.priority()
    if rg:
        rg.finish()
    if index == boss.PLANE_LEVEL:                    # (the sky's two small palettes, the girders' and the Aerobase
        _sc_merge(L)    #   bridge's, on one swapped by the camera: the plane 2-7)
    lv = L.lv
    sx, sy = lv['size_x'], lv['size_y']
    # the cells, those that look the same once (different tiles or palette lines of the NGPC's, one picture here); the
    # rings', the walls' and the slot machines' each its own (the ring bank's table goes by the cell)
    own = set(L.rings) | set(L.walls) | {k for q in slots for k in q}
    cell_keys, cell_id, look = [], {}, {}
    for k in sorted(L.cells):
        v = (L.cell_pal[k], L.prio[k], gb_idx(L.gbc_index(k)))
        if k in own or v not in look:
            cell_id[k] = len(cell_keys)
            if k not in own:
                look[v] = cell_id[k]
            cell_keys.append(k)
        else:
            cell_id[k] = look[v]
    ct = [lv_u16 for lv_u16 in (L.rom.u16(lv['coll'] + 2 * t) for t in range(L.n))]

    def cline(e):
        e &= (1 << regions.VAR) - 1                  # (a region's variant)
        if e >> 16:                                  # (the capsule's panels: plane 1 empty)
            e = 0
        t = e & 0x1FF
        t = L.coll_alias.get(t, t)
        v = ct[t] if t < len(ct) else 0
        return 2 * v + (e >> 15 & 1)
    pairs, grid, blk_look = {}, [], {}

    def pair_no(p):
        """the merged block of a pair of the planes' blocks (the same cells and the same collision: one block)"""
        if p not in pairs:
            b1, b2 = L.block(p[0]), L.block(p[1])
            v = (tuple(cell_id[b1[r][c], b2[r][c]] for r in range(4) for c in range(4)),
                 bytes(cline(b[r][c]) for b in (b1, b2) for r in range(4) for c in range(4)))
            pairs[p] = blk_look.setdefault(v, len(blk_look))
        return pairs[p]
    for by in range(sy):
        grid.append([pair_no((L.b1[by][bx], L.b2[by][bx])) for bx in range(sx)])
    erows = {}                                       # (the bad ending's rows of blocks)
    for bx, by in sorted(endb2 or {}):
        row = erows.setdefault(by, list(grid[by]))
        row[bx] = pair_no((L.b1[by][bx], LE.b2[by][bx]))
    assert len(cell_keys) <= 2048, 'cells'
    banks = {}
    hdr = bytearray(b'\xff' * 0x4000)
    hdr[0:8] = bytes([sx & 255, sx >> 8, sy & 255, sy >> 8, len(cell_keys) & 255, len(cell_keys) >> 8,
                      len(blk_look) & 255, len(blk_look) >> 8])
    pals = L.pals + [L.pals[0]] * (8 - len(L.pals))
    for p, pal in enumerate(pals):
        pal = (list(pal) + [pal[0]] * 4)[:4]
        pals[p] = pal
        for k, c in enumerate(pal):
            v = rgb555(c)
            hdr[0x10 + 8 * p + 2 * k:0x12 + 8 * p + 2 * k] = bytes([v & 255, v >> 8])
    # the palette cycles (convert.py Level.cyc / cyc_tags; bgc.s): at $900 the count, then for each cycle its
    # states, its entries, the states (steps, palette number) and, palette by palette, the entries (BCPS
    # value, colour low, high)
    cy = bytearray()
    ncy = 0
    for kc, st in enumerate(L.cyc_states):
        aff = [(p, k, L.cyc_tags[(c >> 12) - 1][1]) for p, pal in enumerate(pals) for k, c in enumerate(pal)
               if c >> 12 and L.cyc_tags[(c >> 12) - 1][0] == kc]
        if not aff:
            continue
        ncy += 1
        assert len(aff) <= 64 and len(st) < 256 and all(0 < n < 256 for n, _ in st)
        cy += bytes([len(st), len(aff)]) + b''.join(bytes(x) for x in st)
        for j in range(1 + max(q for _, q in st)):
            for p, k, traj in aff:
                v = rgb555(traj[j])
                cy += bytes([0x80 | 8 * p + 2 * k, v & 255, v >> 8])
    if getattr(L, 'pal_alt', None):                 # (Sky Chase's swapped palette: a cycle of two states, the
        dp, alt, _ = L.pal_alt                       #   camera choosing the state: bgc.s bgc_scsw; the last)
        assert ncy == 0, 'Sky Chase: bgc_scsw takes the swap for cycle 0'
        ncy += 1
        cy += bytes([2, 4, L.swap_x & 255, 0, L.swap_x >> 8, 1])   # (the states' steps: the camera X, unused)
        for pal in (pals[dp], (list(alt) + [alt[0]] * 4)[:4]):
            for k in range(4):
                v = rgb555(pal[k])
                cy += bytes([0x80 | 8 * dp + 2 * k, v & 255, v >> 8])
    if rg:                                           # (regpal.s has them)
        ncy, cy = 0, b''
    assert len(cy) < 0x4F0
    hdr[0x900] = ncy
    hdr[0x901:0x901 + len(cy)] = cy
    if slots:
        SLOT_IDS[index] = [cell_id[q[0]] for q in slots]
        assert all(cell_id[k] == cell_id[q[0]] + i for q in slots for i, k in enumerate(q)) and len(L.walls) <= SLOT_N - 184
        assert len(cell_keys) <= 1980                # (slot.s keeps its table at CELL_SLOT's end)
    rw = set(L.rings) | set(L.walls) | {k for q in slots[:3] for k in q}     # (bit 4: a ring's or a wall's cell, view.s line_put)
    for i, k in enumerate(cell_keys):
        hdr[0x100 + i] = L.cell_pal[k] | (0x80 if L.prio[k] else 0) | (0x10 if k in rw else 0)
    mb_bank = bank0 + 1                              # merged blocks, 512 a bank
    pl = list(blk_look)
    for m0 in range(0, len(pl), 512):
        banks[mb_bank + m0 // 512] = bytearray(b for ids, _ in pl[m0:m0 + 512] for ci in ids for b in (ci & 255, ci >> 8))
    cell_bank = mb_bank + (len(pl) + 511) // 512     # cells, 1024 a bank
    for c0 in range(0, len(cell_keys), 1024):
        d = bytearray()
        for k in cell_keys[c0:c0 + 1024]:
            d += gb_idx(L.gbc_index(k))
        banks[cell_bank + c0 // 1024] = d
    coll_bank = cell_bank + (len(cell_keys) + 1023) // 1024   # collision, 512 merged blocks a bank
    for m0 in range(0, len(pl), 512):
        banks[coll_bank + m0 // 512] = bytearray(b''.join(co for _, co in pl[m0:m0 + 512]))
    # where the level has any collision (coll.s c_mark: no scan elsewhere): a bit a block, set when it or one round it
    # has some (the scans go 16 px), 32 bytes a row of blocks from the bottom up, $FF past the level ($5000)
    hdr[4] = 1 if index == boss.PLANE_LEVEL else 0
    assert sx <= 256 and sy <= 96
    solid = {i for i, (_, co) in enumerate(pl) if any(v > 1 for v in co)}
    near = {(x + a, y + b) for y, row in enumerate(grid) for x, v in enumerate(row) if v in solid
            for a in (-1, 0, 1) for b in (-1, 0, 1)}
    for y in range(sy):
        for x in range(sx):
            if (x, y) not in near:
                hdr[0x1000 + 32 * (sy - 1 - y) + (x >> 3)] &= ~(1 << (x & 7)) & 255
    ring_bank = coll_bank + (len(pl) + 511) // 512   # rings (see the module notes)
    rb = bytearray(b'\xff' * 0x4000)
    frames = rom.b[RING_TILES:RING_TILES + 256]
    assert len(L.rings) <= 184 and len(L.walls) <= 72
    for k, key in enumerate(L.walls):            # (removable walls: numbers 184.., no frames)
        c = cell_id[key]
        rb[2 * c:2 * c + 2] = bytes([184 + k, 0])
        v = cell_id[(0, key[1])]
        rb[0x1000 + 2 * (184 + k):0x1002 + 2 * (184 + k)] = bytes([v & 255, v >> 8])
    for k, key in enumerate(k for q in slots[:3] for k in q):    # (the slot machines' windows)
        c = cell_id[key]
        rb[2 * c:2 * c + 2] = bytes([SLOT_N + k, 0])
    for k, key in enumerate(L.rings):
        c = cell_id[key]
        rb[2 * c:2 * c + 2] = bytes([k, 0])
        v = cell_id[(0, key[1])]
        rb[0x1000 + 2 * k:0x1002 + 2 * k] = bytes([v & 255, v >> 8])
        for f, ix in enumerate(L.ring_frames(key, frames)):
            o = 0x1200 + 64 * k + 16 * f
            rb[o:o + 16] = gb_idx(ix)
    banks[ring_bank] = rb
    banks[ring_bank + 1] = obj_index(rom, index)
    # the grid: a row of words a level row of blocks, each at the first place left in the level's banks (a bank more
    # for those left over); its bank and address at $4E00 + 3 y
    tail = {k: len(banks[k]) for k in range(mb_bank, ring_bank)}
    banks[ring_bank] = rb[:0x1200 + 64 * len(L.rings)]
    tail[ring_bank] = len(banks[ring_bank])
    tail[ring_bank + 1] = len(banks[ring_bank + 1])

    def put_row(row):
        rb = b''.join(bytes([v & 255, v >> 8]) for v in row)
        k = next((k for k in sorted(tail) if tail[k] + len(rb) <= 0x4000), None)
        if k is None:
            k = max(tail) + 1
            tail[k], banks[k] = 0, bytearray()
        a = 0x4000 + tail[k]
        banks[k] = bytearray(banks[k]).ljust(tail[k], b'\xff') + rb
        tail[k] += len(rb)
        return bytes([k, a & 255, a >> 8])
    for y, row in enumerate(grid):
        hdr[0xE00 + 3 * y:0xE03 + 3 * y] = put_row(row)
    hdr[0x52] = ring_bank + 1
    hdr[0x53] = len(L.rings)                     # (the ring cells: ring.s ring_anim)
    hdr[8] = mb_bank
    hdr[9] = cell_bank
    hdr[10] = coll_bank
    hdr[11] = ring_bank
    hgt = 32 * sy
    hdr[12:14] = bytes([hgt & 255, hgt >> 8])
    # the player's start (spa.asm loc_39E221: lampPostPosX = $70, lampPostPosY = the level table's
    # word at +8 (called "start X" in the notes) + 13; Y counts bottom-up)
    sxp = card.start_x(index)                       # (Sky Chase's moved: card.py SC_CAM)
    start_y = lv['start_y'] + 13
    L.start = (sxp, start_y)
    hdr[14:16] = bytes([sxp & 255, sxp >> 8])
    hdr[0x50:0x52] = bytes([start_y & 255, start_y >> 8])
    assert lv['water'] == 0 or lv['water'] & 255      # (plr.s in_wtr looks at the low byte alone)
    hdr[0x56:0x58] = bytes([lv['water'] & 255, lv['water'] >> 8])
    banks[bank0] = hdr
    low = max(banks)
    # a boss's data: directory at $4F00 (boss.py, bow.s); its blobs in banks of their own (keys 1000 + j: they go to
    # ROM banks 256 and up, level_banks)
    free = {}

    def boss_dir(hdr, bd):
        def put(name, align=1, rel=()):
            blob = bd[name]
            fit = [k for k in sorted(free) if 0x4000 - (-(-free[k] // align) * align) >= len(blob)]
            if not fit:
                k = 1000 + len(free)
                free[k] = 0
                banks[k] = bytearray()
            else:
                k = fit[0]
            free[k] = -(-free[k] // align) * align
            banks[k] = bytearray(banks[k]) + bytes(free[k] - len(banks[k])) + blob
            a = 0x4000 + free[k]
            for o in rel:                            # (the blob's own addresses)
                v = (banks[k][free[k] + o] | banks[k][free[k] + o + 1] << 8) + a
                banks[k][free[k] + o:free[k] + o + 2] = bytes([v & 255, v >> 8])
            free[k] += len(blob)
            return bytes([k - 1000, a & 255, a >> 8])
        d = bd['dir']
        hdr[0xF00:0x1000] = bytes(0x100)
        hdr[0xF00:0xF10] = bytes([1, d['W'], d['H'], d['CW'], d['CH'], d['A'], d['C'], d['K'], d['NP'], bd.get('picq', 0),
                                  d['psz'] >> 4, d['bid'], d['nmax'], d['frames'], d['nsq'], 1 if d['share'] else 0])
        n = d['NP'] * 8
        hdr[0xF10:0xF10 + n] = d['pals'][:n]
        hdr[0xF50:0xF50 + n] = d['pals'][n:]
        assert d['NP'] <= 6
        for f in d['flips']:                         # (bank, address) records: the level_banks relocation
            for sx in range(8):
                o = 0xF90 + 3 * (8 * f + sx)
                if f and d['share']:                 # (the mirror image's lists: 16 on in the block of (8 - sx) & 7)
                    p = 0xF90 + 3 * (-sx & 7)
                    v = (hdr[p + 1] | hdr[p + 2] << 8) + 16
                    hdr[o:o + 3] = bytes([hdr[p], v & 255, v >> 8])
                else:
                    hdr[o:o + 3] = put('st%d%d' % (f, sx), 1, bd['rel%d%d' % (f, sx)])
        for j, blob in enumerate(bd['tq']):          # the step's tiles in ROM (boss.py 'tq', bow.s bw_tup): banks of
            k = 1000 + len(free)                     #   their own, one after the other (D_TQB, D_TQQ)
            free[k] = 0x4000
            banks[k] = bytearray(blob)
            if j == 0:
                hdr[0xFE2] = k - 1000
        hdr[0xFE3] = bd['tqq']
        for j, blob in enumerate(bd.get('pics', [])):    # (more pictures: D_PQB, D_PQQ)
            k = 1000 + len(free)
            free[k] = 0x4000
            banks[k] = bytearray(blob)
            if j == 0:
                hdr[0xFC0] = k - 1000                #   (D_PQB: moved with the records, level_banks)
        if 'gc' in bd:                               # an arena of several colours (boss.py): D_AE P = the error
            ap = {}                                  #   table 'er P'; D_GC = the table of the 'ae P_z' after the
            for j in range(d['NP']):                 #   grid and the classes' colours; D_GCF on; D_NUM
                hdr[0xFC9 + 3 * j:0xFCC + 3 * j] = put('er%d' % j)
                for z in range(bd['nc']):
                    ap[j, z] = put('ae%d_%d' % (j, z), 16)
            aed = b''.join(ap[j, z if z < bd['nc'] else 0] for j in range(d['NP']) for z in range(8))
            bd['gr'] = bd['gr'] + aed
            hdr[0xFC6:0xFC9] = g = put('gr')
            a = g[1] + (g[2] << 8) + bd['gc']
            hdr[0xFC0:0xFC3] = bytes([g[0], a & 255, a >> 8])
            hdr[0xFC3] = 1
            hdr[0xFEF] = bd['nt']
        else:
            hdr[0xFC6:0xFC9] = g = put('gr')
            for j in range(d['NP']):
                hdr[0xFC9 + 3 * j:0xFCC + 3 * j] = put('ae%d' % j, 16)
            hdr[0xFEF] = d['altn']                           # (D_NUM, D_ALTF)
            if d['altn'] < 0xFF:
                assert d['NP'] == 5
                hdr[0xF3F] = d['altf']
            hdr[0xFC1:0xFC3] = bytes([16 * d['nae'] & 255, 16 * d['nae'] >> 8])      # (D_MIR: the mirrored ones after)
        hdr[0xFDB:0xFDB + d['NP']] = d['own']         # (D_OWN: each boss palette's NGPC slot)
        hdr[0xFE8:0xFEF] = bytes([d['gx0'] & 255, d['gx0'] >> 8, d['gy0'] & 255, d['gy0'] >> 8, d['GW'] & 255,
                                  d['GH'], d['GW'] >> 8])

    bd = boss.boss_data(L, index, cell_id)
    if bd:
        boss_dir(hdr, bd)
    if LE:                                           # (the bad ending's header: its rows of blocks, its map's directory)
        hd2 = bytearray(hdr)
        for by, row in erows.items():
            hd2[0xE00 + 3 * by:0xE03 + 3 * by] = put_row(row)
        b2 = LE.b2
        LE = copy.copy(L)                            # (as packed)
        LE.b2 = b2
        boss_dir(hd2, boss.boss_data(LE, index, cell_id, end=True))
        hd2[0x3000:0x4000] = bytes(0x1000)           # (no crush places)
        low = max(k for k in banks if k < 1000) + 1
        hdr[0x58] = low
        banks[low] = hd2
    banks[bank0] = hdr
    nk = 1000 + sum(1 for k in banks if k >= 1000)   # the title card's banks (card.py), after the boss's
    for j, v in card.pack(tcard, cell_id, sonic.obj_palettes(rom)).items():
        banks[nk + j] = v
    hdr[0x54] = nk - 1000
    rk = 1000 + sum(1 for k in banks if k >= 1000)   # the act results' banks (results.py), after the card's
    rb = results.pack(rom, L, index, LVLOBJLIST)
    for j, v in rb.items():
        banks[rk + j] = v
    hdr[0x55] = rk - 1000 if rb else 0xFF
    tr = results.pack_trial(rom, L, index, LVLOBJLIST)      # (the Trial Room's card: placed by main, trial_cards)
    assert list(tr) == [0]
    banks[2000] = tr[0]
    n5 = results.pack_n50(rom, L, index, LVLOBJLIST)        # (NOT ENOUGH RINGS: n50_cards)
    assert list(n5) == [0]
    banks[2001] = n5[0]
    banks[2002] = rg.table() if rg else None                # (the palettes by region: reg_banks)
    if hdr[0x58] != 0xFF:
        banks[hdr[0x58]][0x54:0x56] = hdr[0x54:0x56]
    banks[bank0] = hdr
    last = low
    info = '%s: %dx%d blocks, %d cells, %d merged blocks, %s, banks %d-%d' % (
        lv['index'], sx, sy, len(cell_keys), len(blk_look), L.stats(), bank0, last)
    return banks, info, last + 1, L.start


def reg_banks(code, blob, lb, hdr_banks, first):
    """regpal.s (its code) and the level's palettes by region (regions.py data) into each level's header bank"""
    code = bytes(code[RGN_AT - 0x4000:]).rstrip(b'\xff')
    assert RGN_AT + len(code) <= 0x6D0A, 'regpal.s to $%04X' % (RGN_AT + len(code))      # (where Chaotic Space has room)
    top = 0
    for i, hb in enumerate(hdr_banks, first):
        v = regions.data(REG[i], rgb555, RGN_D) if REG.get(i) else bytes(3)
        c = code
        if i == chaos.LEVEL:                        # (its header has other things at RGN_D: rgn_blob xor a / ret)
            v, c = b'', code[:blob - RGN_AT] + b'\xAF\xC9' + code[blob - RGN_AT + 2:]
        e = RGN_D - 0x4000 + len(v)
        for h in {hb} | ({lb[hb][0x58]} if i == boss.END_LEVEL else set()):
            d = bytearray(lb[h]).ljust(0x4000, b'\xff')
            for a, t in ((RGN_AT - 0x4000, c), (RGN_D - 0x4000, v)):
                assert a + len(t) <= (0x3000 if t is c else RGN_AT - 0x4000) and set(d[a:a + len(t)]) <= {0, 255}, \
                    'regpal.s: level %d, $%04X-$%04X' % (i, 0x4000 + a, 0x4000 + a + len(t))
                d[a:a + len(t)] = t
            lb[h] = d
        top = max(top, e)
    print('the palettes by region: header banks to $%04X' % (0x4000 + top))


# the object programs' field accessors (oapi.s og8 / os8 / og16 / os16 / ozf after "ld a, offset")
# written out in place: the same registers and flags, without the call and return
FIELD_OPS = {
    'ozf': [],
    'og8': ['ld a, [hl]'],
    'os8': ['ld [hl], e'],
    'og16': ['ld a, [hl+]', 'ld h, [hl]', 'ld l, a'],
    'os16': ['ld [hl], e', 'inc hl', 'ld [hl], d'],
}
_LDA = re.compile(r'^(\s*(?:[\w.]+:)?\s*)ld a, (\$[0-9A-Fa-f]+|\d+)\s*(;.*)?$')
_CALL = re.compile(r'^\s*call (og8|os8|og16|os16|ozf)\s*(;.*)?$')
def cond(text, flags):
    """conditional assembly: lines between '#if NAME' and '#else' / '#endif' kept when flags[NAME]
    (test builds' code left out of the release)"""
    out, stack = [], []
    for line in text.split('\n'):
        t = line.strip()
        if t.startswith('#if '):
            stack.append(bool(flags.get(t[4:].strip())))
            out.append('')
        elif t == '#else':
            stack[-1] = not stack[-1]
            out.append('')
        elif t == '#endif':
            stack.pop()
            out.append('')
        else:
            out.append(line if all(stack) else '')
    assert not stack, 'an #if without #endif'
    return '\n'.join(out)


def condp(t, f):
    """cond, and the stage marks (prof_mk) only in the builds that read them"""
    t = cond(t, f)
    if f['T_PROF']:                                  # (at $0000)
        return re.sub(r'(?m)^([ \t]+)call prof_mk\b', r'\1rst $00', t)
    return t if f['T_SAMP'] else re.sub(r'(?m)^[ \t]+call prof_(mk|go|end)\b', '            ; ', t)


def inline_fields(text):
    lines = text.split('\n')
    out = []
    i = 0
    while i < len(lines):
        m = _LDA.match(lines[i])
        c = _CALL.match(lines[i + 1]) if m and i + 1 < len(lines) else None
        if m and c:
            v = m.group(2)
            n = int(v[1:], 16) if v.startswith('$') else int(v)
            if n < 0x80:
                ind = ' ' * 12
                pre = m.group(1)
                out.append(pre + 'ldh a, [oz]' + ('   ' + m.group(3) if m.group(3) else ''))
                out += [ind + 'or ' + v, ind + 'ld l, a', ind + 'ldh a, [oz + 1]', ind + 'ld h, a']
                out += [ind + o for o in FIELD_OPS[c.group(1)]]
                i += 2
                continue
        out.append(lines[i])
        i += 1
    return '\n'.join(out)

class Fit:
    """data into banks first .. last, each piece at the first place it fits (16-aligned); past them, into another's
    (`more`: Fits already done) free ends"""

    def __init__(self, first, last, what, more=None):
        self.first, self.last, self.what, self.used, self.more = first, last, what, [], more

    def place(self, size):
        assert size <= 0x4000, self.what
        for i, u in enumerate(self.used):
            u = (u + 15) & ~15
            if u + size <= 0x4000:
                break
        else:
            i, u = len(self.used), 0
            if self.first + i > self.last:
                for f in self.more or ():
                    try:
                        return f.place(size)
                    except AssertionError:
                        f.used = f.used[:f.last - f.first + 1]
            self.used.append(0)
            assert self.first + i <= self.last, self.what
        self.used[i] = u + size
        return self.first + i, 0x4000 + u

    @property
    def end(self):
        return self.first + len(self.used) - 1


def puzzle_data(pd, vs, tr, syms, bank, last, more, du):
    """the Puzzle Room's (puzzle.py) as source: its data in whole banks from `bank`; the tables for its code's bank,
    the viewer's screens' for scr.s's"""
    out, code, tabs = [], [], []
    fit = Fit(bank, last, 'puzzle data banks', more)
    def alloc(data, label):
        b, at = fit.place(len(data))
        out.append('section bank %d, $%04X' % (b, at))
        syms['PZD_' + label.upper()] = data
        out.append('%s: incbin_bytes %s' % (label, 'PZD_' + label.upper()))
        return b - 256
    pb = [alloc(d.ljust(0x4000, b'\xff') if i == 0 else d, 'pzd_part%d' % i) for i, d in enumerate(pd['chunks'])]
    assert pb[1] == pb[0] + 1
    syms['PZ_PB'] = pb[0]
    code.append('pzl_pgt:')
    for i, d in enumerate(pd['pages']):
        code.append('            db %d' % alloc(d, 'pzd_page%d' % i))
        code.append('            dw pzd_page%d' % i)
    for lb, d in (('pzl_set0', pd['sets'][0]), ('pzl_set1', pd['sets'][1]), ('pzl_objt', pd['obj'])):
        code.append('%s: db %d' % (lb, alloc(d, 'pzd_' + lb[4:])))
        code.append('            dw pzd_%s' % lb[4:])
        code.append('            db %d' % (len(d) // 16))
        assert len(d) < 4096
    hl = []
    for i, d in enumerate(pd['held']):
        hl.append('            db %d' % alloc(d, 'pzd_held%d' % i))
        hl.append('            dw pzd_held%d' % i)
    code += ['pzl_hlt:'] + hl
    sit = []
    for i, d in enumerate(vs):
        n = d['ntiles']
        t0 = min(n, 256) * 16
        tb = alloc(d['tiles'] + d['states'][0], 'pzv_t%d' % i)
        mb = alloc(b''.join(d['maps'][:1]), 'pzv_m%d' % i)
        hb = alloc(d['hc'], 'pzv_h%d' % i)
        sb = alloc(d['sites'] or b'\0', 'pzv_s%d' % i)
        assert len(d['states']) == 1 and len(d['sites']) // 2 <= 224
        tabs.append('SCRT_PZV%d: dw pzv_t%d, %d, %d, pzv_m%d, pzv_t%d + %d, 0, 0, 0' % (
            i, i, t0, len(d['tiles']) - t0, i, i, len(d['tiles'])))
        tabs.append('            db %d, 1' % tb)
        tabs.append('            dw pzv_h%d, %d' % (i, len(d['hc'])))
        tabs.append('            db %d, %d, 0, 0, 0, 0, 0' % (hb, mb))
        sit.append('            db %d, %d' % (sb, len(d['sites']) // 2))
        sit.append('            dw pzv_s%d' % i)
    code.append('pzv_tab: dw ' + ', '.join('SCRT_PZV%d' % i for i in range(len(vs))))
    code += ['pzv_sit:'] + sit
    for k in ('hues', 'slots', 'hpal', 'cpal', 'hand', 'frame', 'blend', 'fade'):
        syms['PZT_' + k.upper()] = pd[k]
    syms['PZT_CUR0'], syms['PZT_CUR1'] = pd['cur']
    # the data's initializing (trial.py): its screen in one bank, the moving tiles, the sprites' cells in the code's
    def panel(d, n, dn, rec, shown, ox=0):
        """a panel screen (trial.py), its pictures `shown` (trk_ name, hand's places): their tables in the screens' code,
        their records (trial.s) in this code"""
        assert len(d['maps'][0]) == 720 and len(d['reds']) == 96 * 20
        nt, np, no, ns = [len(d[k]) for k in ('tiles', 'pals', 'obj', 'opal')]
        b = alloc(d['tiles'] + d['pals'] + d['obj'] + d['opal'] + b''.join(d['maps'][:len(shown)]), '%s_t' % n)
        ab, db_ = alloc(b''.join(d['anim']), '%s_a' % n), alloc(d['reds'], '%s_d' % n)
        rb = alloc(d['rows'], '%s_r' % n) if 'rows' in d else 0
        for i, (trk, hand) in enumerate(shown):
            tabs.append('SCRT_%s: dw %s_t, 0, %d, %s_t + %d, %s_t + %d, %s_t + %d, %d, %s_t + %d' % (
                trk.upper(), n, nt, n, nt + np + no + ns + 720 * i, n, nt, n, nt + np, no, n, nt + np + no))
            tabs.append('            db %d, 1' % b)
            tabs.append('            dw 0, 0')
            tabs.append('            db 0, %d, 0, 0, 0, 0, 0' % b)   # (no per-line colours to fade)
            code.append('%s:' % trk)
            code.append('            dw SCRT_%s' % trk.upper())
            code.append('            db %d, %d' % (ab, d['nanim']))
            code.append('            dw %s_a' % n)
            code.append('            db %d' % rb)
            code.append('            dw %s' % ('%s_r' % n if rb else 0))
            code.append('            db %d' % db_)
            code.append('            dw %s_d' % n)
            code.append('            db %d' % dn)
            code.append('            dw tr_rat, %s_x, %s' % (n, hand))
            code.append('            db %d' % ox)
        code.append('%s_x: dw ' % n + ', '.join('%s + %d' % (rec, sum(map(len, d['recs'][:i]))) for i in range(len(d['recs']))))
    panel(tr[0], 'trr', 9, 'tr_recs', [('trk_rst', 'tr_hrst')])
    panel(tr[1], 'trm', 9, 'men_recs', [('trk_men', 'tr_hmen'), ('trk_dme', 'tr_hmen')], 0x4C)     # (a trial's, a duel's)
    panel(tr[2], 'trc', 10, 'cut_recs', [('trk_cut', 'tr_hcut')])
    syms.update(TRT_ASK=tr[0]['ask'], TRT_DONE=tr[0]['done'], TRT_MWAIT=tr[1]['ask'], TRT_MRUN=tr[1]['done'],
                TRT_RECS=b''.join(tr[0]['recs']), TRT_MRECS=b''.join(tr[1]['recs']), TRT_CRECS=b''.join(tr[2]['recs']),
                TRC_ROW=trial.CUT_ROW, MEN_R0=min(tr[1]['done'][:-1:2]))
    # a duel's results (duel.py results): the screens' tables and records (duel.s, copied to RAM), Sonic's
    dcode = ['du_rst:']
    dr, i = alloc(du['reds'], 'dur_d'), 0
    for o, (g, (rec, obj)) in enumerate(zip(du['scr'], du['son'])):
        sb, wb = alloc(rec, 'dur_s%d' % o), alloc(g['word'], 'dur_w%d' % o)
        n, no, np = 'dur_t%d' % o, len(obj), len(du['pals'])
        b = alloc(obj + du['opal'] + du['pals'] + b''.join(d['tiles'] + d['maps'] for d in g['scr']), n)
        for d in g['scr']:
            assert len(d['maps']) == 720 and len(du['opal']) == np == 64
            nt, at = len(d['tiles']), no + 128 + (len(d['tiles']) + 720) * (i & 3)
            ob = alloc(d['own'], 'dur_o%d' % i)
            dcode.append('            dw %s + %d, 0, %d, %s + %d, %s + %d, %s, %d, %s + %d' % (n, at, nt, n, at + nt, n, no + 64, n, no, n, no))
            dcode += ['            db %d, 1' % b, '            dw 0, 0', '            db 0, %d' % b, '            db 0, 0, 0, 0, 0']
            dcode += ['            dw DU_RT', '            db 0, %d' % d['na'], '            dw 0',
                      '            db 0', '            dw 0', '            db %d' % dr, '            dw dur_d', '            db 8',
                      '            dw tr_rt8, %d, 0' % (duel.RES_RAM + 2), '            db 0',
                      '            db %d' % sb, '            dw dur_s%d' % o, '            db %d' % wb, '            dw dur_w%d, %d' % (o, len(g['word'])),
                      '            db %d' % ob, '            dw dur_o%d, %d' % (i, len(d['own']))]
            i += 1
    syms['DU_RIX'] = bytes(v for r in du['ix'] for v in r)
    dcode.append('du_rix: incbin_bytes DU_RIX')
    run = tr[1]['run']
    assert max(map(len, run)) <= 33 * 32 and all(len(x) <= 1024 for i, x in enumerate(run) if i & 1)
    syms['MEN_TB'] = alloc(b''.join(run), 'men_t')
    code.append('men_rt:')
    for i, x in enumerate(run):
        code.append('            dw men_t + %d' % sum(map(len, run[:i])))
        code.append('            db %d' % (len(x) // 32))
    syms.update(PZD_INFO=puzzle.INFO, PZD_SITES=puzzle.SITES, PZD_PROG=puzzle.PROG, PZD_HELDT=puzzle.HELD_T,
                PZ_LBANK=fit.end)
    return '\n'.join(out) + '\n', '\n'.join(code) + '\n', '\n'.join(tabs) + '\n', '\n'.join(dcode) + '\n'


def troom_data(td, syms, bank, last, more):
    """the Trial Room's (trialroom.py) as source: the blocks' phases in whole banks from `bank`, the rest after them;
    the tables for its code's bank (troom.s)"""
    out, tabs = [], []
    nb = (len(td['mov']) + 0x3FFF) // 0x4000
    for i in range(nb):
        syms['TRM_MOV%d' % i] = td['mov'][0x4000 * i:0x4000 * (i + 1)]
        out += ['section bank %d, $4000' % (bank + i), 'trm_mov%d: incbin_bytes TRM_MOV%d' % (i, i)]
    fit = Fit(bank + nb, last, 'the Trial Room\'s banks', more)
    def alloc(parts):
        b, at = fit.place(sum(len(d) for _, d in parts))
        out.append('section bank %d, $%04X' % (b, at))
        for lb, d in parts:
            syms['TRMD_' + lb.upper()] = d
            out.append('trm_%s: incbin_bytes TRMD_%s' % (lb, lb.upper()))
        return b - 256
    ks = ('sel', 'lst', 'top', 'dtl')
    syms['TRMB_M'], syms['TRMB_D'] = bank - 256, alloc(
        [('ot', td['obj']), ('reds', td['reds']), ('pals', b''.join(td['pals'][k][0] + td['pals'][k][1] for k in ks)),
         ('opal', td['opal'])] + [('ink_' + k, td['ink'][k][1]) for k in ks])
    syms['TRMB_C'] = alloc([('cells', td['cells'])])
    syms['TRM_OTN'] = len(td['obj'])
    syms['TRM_STILL'], syms['TRM_FONT'], syms['TRM_FONTB'] = td['still'], td['font'], td['fontb']
    for k in ('ci', 'cb', 'fr', 'mv', 'goal', 'topd', 'dtld', 'dtlt'):
        syms['TRM_' + k.upper()] = td[k]
    syms['TRM_TNO'], syms['TRM_TCUR'] = td['tno'], td['tcur']
    tabs.append('trm_bt:')                           # (each board: the title's lines, shades << 4 | its rows, its colours)
    for k, (ng, hr) in zip(ks, ((3, 3), (3, 5), (3, 4), (2, 3))):
        nl = td['ink'][k][0]
        assert nl == 8 * hr - (4 if k == 'dtl' else 0), (k, nl)
        tabs.append('            db %d, %d' % (nl, ng << 4 | hr))
        tabs.append('            dw trm_ink_%s' % k)
    grp = lambda ng: bytes((g // (24 // ng)) << 1 | ((g >> 2 & 1) if ng == 3 else 0) for g in ((i % 24) for i in range(40)))
    syms['TRM_GRP'] = grp(3) + grp(2)
    tabs.append('trm_grp:    incbin_bytes TRM_GRP')
    tabs.append('trm_pic:')                          # (each picture: its bands; its cells, first palettes, tiles; their number)
    for i, (tb, mp, at, r0, bn) in enumerate(td['pics']):
        b1 = alloc([('pb%d' % i, bn)])
        b2 = alloc([('pt%d' % i, tb), ('pc%d' % i, mp + at + r0)])
        tabs += ['            db %d' % b1, '            dw trm_pb%d' % i, '            db %d' % b2, '            dw trm_pc%d' % i,
                 '            db %d' % (len(tb) // 16)]
    print('the Trial Room\'s banks %d-%d' % (bank, fit.end))
    mv = Fit(bank + nb - 1, bank + nb - 1, 'the last phases\' bank')
    mv.used = [len(td['mov']) - 0x4000 * (nb - 1)]
    return '\n'.join(out) + '\n', '\n'.join(tabs) + '\n', fit, mv


def bank_end(k, used):
    """(a bank's free end, for Fit's `more`)"""
    f = Fit(k, k, 'the end of bank %d' % k)
    f.used = [used]
    return f


def under(banks, k, d):
    """d at the start of bank k, over what the source put at its end"""
    old = bytes(banks.get(k, b''))
    assert not set(old[:len(d)]) - {0, 0xFF}, 'bank %d: data over its start' % k
    banks[k] = bytearray(bytes(d) + old[len(d):])


def screen_data(sd, syms, bank, last):
    """the screens' data (screens.py) as source: each screen's data in banks from `bank` (up to
    `last`), its table (18 bytes, scr.s scr_load) in the code bank; and their symbols"""
    out, tabs = [], []
    fit = Fit(bank, last, 'screen data banks')
    def alloc(data, sym, label):
        """data at the first place it fits (a part whole in one bank); its bank"""
        b, at = fit.place(len(data))
        out.append('section bank %d, $%04X' % (b, at))
        syms[sym] = data
        out.append('%s: incbin_bytes %s' % (label, sym))
        return b
    for name in ('sega', 'title', 'tanim', 'room', 'opt', 'puz', 'trl', 'rnk', 'cont', 'snt', 'clr', 'nam', 'lnk', 'dum') + tuple('zs%d' % i for i in range(len(screens.ZS_PAGES))):
        d = sd[name]
        ob = sd.get(name + '_obj')
        rv = d.get('rowvars', [])
        maps = b''.join(d['maps'])
        parts = [('t', d['tiles']), ('m', maps), ('p', b''.join(d['states']))] + (
            [('ot', ob['tiles']), ('op', ob['pals'])] if ob else []) + [
            ('r%d' % i, data) for i, (r, mult, data) in enumerate(rv)]
        if name == 'snt':                            # (the row variants in a bank of their own: opt.s)
            data = b''.join(x[2] for x in rv)
            syms['SNT_RB'] = alloc(data, 'SCR_SNT_R', 'scr_snt_r') - 256
            at_ = 0
            for i, x in enumerate(rv):
                out.append('scr_snt_r%d = scr_snt_r + %d' % (i, at_))
                at_ += len(x[2])
            parts = [x for x in parts if x[0][0] != 'r']
        size = sum(len(x) for _, x in parts)
        if size > 0x4000:                            # (the maps in a bank of their own: scr.s sv_mbk)
            parts = [x for x in parts if x[0] != 'm']
            size -= len(maps)
        assert size <= 0x4000, name
        dbank, at = fit.place(size)                  # (the tiles 16-aligned: the DMA)
        out.append('section bank %d, $%04X' % (dbank, at))
        for part, data in parts:
            k = 'SCR_%s_%s' % (name.upper(), part.upper())
            syms[k] = data
            out.append('scr_%s_%s: incbin_bytes %s' % (name, part, k))
        mbank = dbank if any(x[0] == 'm' for x in parts) else alloc(maps, 'SCR_%s_M' % name.upper(),
                                                                     'scr_%s_m' % name)
        t0 = 0 if d.get('bank1') else min(d['ntiles'], 256) * 16
        tabs.append('SCRT_%s: dw scr_%s_t, %d, %d, scr_%s_m, scr_%s_p, %s, %d, %s' % (
            name.upper(), name, t0, len(d['tiles']) - t0, name, name,
            'scr_%s_ot' % name if ob else 0, len(ob['tiles']) if ob else 0,
            'scr_%s_op' % name if ob else 0))
        tabs.append('            db %d, %d' % (dbank - 256, len(d['states'])))
        hc = d.get('hc')                             # (a per-line palette program: scr.s hc_load)
        if hc:
            hb = alloc(hc, 'SCR_%s_H' % name.upper(), 'scr_%s_h' % name)
            tabs.append('            dw scr_%s_h, %d' % (name, len(hc)))
            tabs.append('            db %d' % (hb - 256))
        else:
            tabs.append('            dw 0, 0')
            tabs.append('            db 0')
        tabs.append('            db %d' % (mbank - 256))
        if d.get('hma'):                             # (its colours' places for its fades: scr.s scr_hm)
            ab = alloc(d['hma'], 'SCR_%s_HA' % name.upper(), 'scr_%s_ha' % name)
            tabs += ['            db %d' % (ab - 256), '            dw scr_%s_ha, %d' % (name, len(d['hma']))]
        else:
            tabs += ['            db 0', '            dw 0, 0']
        if ob and ob.get('more'):                    # (sprites' tiles for VRAM bank 1: duel.s)
            syms['SCRB_%s_OX' % name.upper()] = alloc(ob['more'], 'SCR_%s_OX' % name.upper(), 'scr_%s_ox' % name) - 256
            syms['SCRN_%s_OX' % name.upper()] = len(ob['more']) // 256
        if d.get('hm'):                              # (a menu's colours: menu.s)
            syms['SCRB_%s_HM' % name.upper()] = alloc(d['hm'], 'SCR_%s_HM' % name.upper(), 'scr_%s_hm' % name) - 256
            syms['SCRN_%s_HM' % name.upper()] = len(d['hm'])
        hcr = b''                                    # (a fade: each state's records: address, values)
        if d.get('hcp'):
            nh, np_ = struct.unpack_from('<BH', d['hcp'])
            ad = struct.unpack_from('<%dH' % (nh + np_), d['hcp'], 3)
            # each state (scr.s ta_fade): the start's colours (count; low byte of the address in HC_ST's
            # page, the two bytes), then the pieces' by H-Blank b (patched once line b is reached, behind
            # the beam: b, the page, count; low byte, the two bytes (the second 2 on)); $FF
            sts = []
            for v in d['hcv']:
                st = bytearray([nh])
                for i in range(nh):
                    assert ad[i] >> 8 == 0xCF
                    st += bytes([ad[i] & 255, v[2 * i], v[2 * i + 1]])
                grp = None
                for i in range(nh, nh + np_):
                    k = (d['hcl'][i - nh], ad[i] >> 8)
                    if k != grp:
                        grp = k
                        st += bytes([k[0], k[1], 0])
                        cnt = len(st) - 1
                    st[cnt] += 1
                    st += bytes([ad[i] & 255, v[2 * i], v[2 * i + 1]])
                st.append(0xFF)
                sts.append(bytes(st))
            assert len(set(map(len, sts))) == 1 and len(sts[0]) <= 0x380, len(sts[0])
            hcr = b''.join(sts)
            syms.update({'SCRL_%s' % name.upper(): len(sts[0]), 'SCRS_%s' % name.upper(): len(d['hcv'])})
        for k, data in (('hcs', d.get('hcs')), ('hcr', hcr)):           # (the scroll stream, the fade: scr.s)
            if data:
                syms['SCRB_%s_%s' % (name.upper(), k.upper())] = alloc(
                    data, 'SCR_%s_%s' % (name.upper(), k.upper()), 'scr_%s_%s' % (name, k)) - 256
                syms['SCRN_%s_%s' % (name.upper(), k.upper())] = len(data)
        if rv:                                       # (row variants: scr.s scr_grp)
            tabs.append('SCRR_%s:' % name.upper())
            for i, (r, mult, data) in enumerate(rv):
                gm = (mult + [(0, 0)] * 3)[:3]
                tabs.append('            db %d, %d, %s' % (r, len(mult), ', '.join('%d, %d' % x for x in gm)))
                tabs.append('            dw scr_%s_r%d' % (name, i))
            tabs.append('            db $FF')

    def diff_rows(m, vs, base=0):
        return [r for r in range(18) if any(m[v][r * 20 + c] != m[base][r * 20 + c] or
                m[v][360 + r * 20 + c] != m[base][360 + r * 20 + c] for v in vs for c in range(20))]
    m = sd['title']['maps']                          # the title's animation, its texts: the rows that change
    ar = diff_rows(m, range(1, 4))
    tr = diff_rows(m, range(4, 8))
    assert ar[-1] < tr[0], 'the title: animation and text rows overlap'
    syms.update(ANIM_R0=ar[0], ANIM_NR=ar[-1] - ar[0] + 1, TXT_R0=tr[0], TXT_NR=tr[-1] - tr[0] + 1)
    er = diff_rows(m, range(8, 11))                  # (the animation's end on the title: Sonic's last frames)
    syms.update(END_R0=er[0], END_NR=er[-1] - er[0] + 1)
    t = sd['tanim']                                  # the animation: each step's picture, its rows that change
    m, seq, prev = t['maps'], t['seq'], 0
    tseq = bytearray()
    for v in seq:
        r = diff_rows(m, [v], prev) or [0]
        tseq += bytes([v, r[0], r[-1] - r[0] + 1])
        prev = v
    syms['TA_SEQ'] = bytes(tseq)
    syms.update(TA_BLKT=t['blank'][0], TA_BLKA=t['blank'][1], TA_SCROLL=screens.TA_SCROLL)
    o = sd['tanim_obj']                              # its sparkles: 6 frames of up to 2 cells (dy, dx, tile)
    spk = bytearray()
    for cells in o['frames']:
        assert len(cells) <= 2
        spk += bytes([len(cells)] + [v & 255 for c in cells for v in c] + [0] * (6 - 3 * len(cells)))
    syms['TA_SPK'] = bytes(spk)
    syms['TA_SPX'] = bytes(v for xy in o['at'] for v in xy)
    (dy, dx, t), = sd['title_obj']['frames'][screens.SPR_CURSOR]
    syms.update(CUR_DY=dy, CUR_DX=dx, CUR_T=t)
    for i, y in enumerate(sd['title_obj']['ys']):
        syms['MENU_Y%d' % i] = y
    zs = [sd['zs%d' % i] for i in range(len(screens.ZS_PAGES))]          # Zone Select: the act lines' rows, the cursor
    zr = [r for z in zs for r in diff_rows(z['maps'], range(1, len(z['maps'])))
          if r > 2]                                  # (the header's rows: the variants without the arrows only)
    syms.update(ZS_R0=min(zr), ZS_NR=max(zr) - min(zr) + 1, ZS_Y0=zs[0]['cy'][0], ZS_Y1=zs[0]['cy'][1])
    assert all(z['cy'] == zs[0]['cy'] for z in zs)
    cc = sd['zs0_obj']['frames'][screens.ZS_CUR]
    syms.update(ZS_NC=len(cc), ZS_CC=bytes(v & 255 for c in cc for v in c))
    c = sd['cont']                                   # the continue screen: Sonic's sprites, his steps
    fb, at = fit.place(sum(map(len, c['frames'])))
    out.append('section bank %d, $%04X' % (fb, at))
    ft = []
    for i, f in enumerate(c['frames']):
        syms['SCR_CONT_F%d' % i] = f
        out.append('scr_cont_f%d: incbin_bytes SCR_CONT_F%d' % (i, i))
        ft.append('scr_cont_f%d' % i)
        assert len(f) % 16 == 0
    tabs.append('cs_ft: dw ' + ', '.join(ft))
    syms['CS_FB'] = fb - 256
    syms.update(CS_WA=bytes(c['wait']), CS_WO=bytes(c['worry']), CS_OUTP=c['out'], CS_GONE=c['out'] + 1,
                CS_RT=bytes(v for x in c['run'] for v in x) + b'\xff')
    syms['SCR_LBANK'] = fit.end
    n = sd['snt']                                    # the sound test, ALL CLEAR (opt.s)
    syms.update(SNT_HAND=n['hand'], SNT_CURX=n['curx'], SNT_SONGS=n['songs'], CLR_AT=sd['clr']['at'],
                CLR_ST=sd['clr']['start'], CLR_EX=sd['clr']['extra'])
    n = sd['nam']                                    # the trials' name entry (nent.s)
    syms.update(NE_ALPHA=n['alpha'], NE_YS=n['ys'], NE_X0=n['x0'], NE_LT=n['lt'], NE_HAND=n['hand'], NE_KX=n['kx'])
    syms['OPT_NV'] = bytes(sd['opt']['nvals'])
    syms['ROOM_TAB'] = bytes(b for *_, code, dirs in sd['room_items']
                             for b in [code] + [0xFF if v is None else v for v in dirs])
    syms['PUZ_TAB'] = bytes(b for *_, code, dirs in sd['puz_items']
                            for b in [code] + [0xFF if v is None else v for v in dirs])
    for k in ('trl', 'rnk'):
        syms[k.upper() + '_TAB'] = bytes(b for *_, code, dirs in getattr(screens, k.upper() + '_ITEMS')
                                         for b in [code] + [0xFF if v is None else v for v in dirs])
    f = lambda n: n * 2 + (n >> 3)                    # (additive: the NGPC's GlobalFadeLine)
    syms['S_FADETAB'] = bytes(f(max(0, (v >> 1) + lv - 15)) for lv in range(16) for v in range(32))
    return '\n'.join(out) + '\n', '\n'.join(tabs) + '\n'


import duel                                 # noqa: E402  (here: the levels' cache looks at what is above)


def duel_screens(rom):
    """duel.py's screens, made again when its part of the tools changes"""
    k = zlib.crc32(b''.join(open(os.path.join(HERE, f), 'rb').read() for f in ('duel.py', 'trial.py', 'trialroom.py')))
    return cached('duel_%08x' % k, rom, lambda: duel.all_screens(rom))


def demo_tab(rom):
    """The demos (LoadDemoPlay, DemoKeys_Init): Demo_LevelList's two levels, then each demo's recorded keys from
    Demo_PtrList (pairs: steps, NGPC keys), $60 bytes each (DemoKeys_Init's record size)."""
    lv = rom.b[DEMO_LEVELS - ROM_BASE:DEMO_LEVELS - ROM_BASE + 2]
    out = bytearray(lv)
    for k in range(2):
        a = rom.u32(DEMO_PTRS - ROM_BASE + 4 * k) - ROM_BASE
        out += rom.b[a:a + 0x60]
    return bytes(out)


def ss_ring_sprites(rom):
    """the special stage ring's script (AniScr_3CA1F2): three tests of +46 (1-3) to the phases' frames, the frame
    choice by +45 (5 sprites), a wait of 1 and a jump back: its sprites, 4 phases x 5 sizes (collection offsets)"""
    b, p = rom.b, 0x1CA1F2
    tg = {}
    for k in range(3):
        assert b[p] == 0x0A and b[p + 1] == 0x46 and b[p + 2] == b[0x1CA1F2 + 2] and b[p + 3] == k + 1, 'AniScr_3CA1F2'
        tg[k + 1] = (b[p + 4] | b[p + 5] << 8 | b[p + 6] << 16) - 0x200000
        p += 7
    tg[0] = p
    out = b''
    for ph in range(4):
        t = tg[ph]
        assert b[t:t + 3] == b'\x08\x45\x05', 'AniScr_3CA1F2'
        for i in range(5):
            e = t + 3 + 4 * i
            assert b[e] == 0x0E and b[e + 1] == 0, 'AniScr_3CA1F2'
            out += b[e + 2:e + 4]
        assert b[t + 23:t + 25] == b'\x03\x01' and b[t + 25] == 0x02, 'AniScr_3CA1F2'
    return out


def ss_bend_tables(sv, bt):
    """the turns (ss2.s bend1, bend3, bend4; bend2 is bend1 mirrored: x -> -x, x' -> -x'), as their code computes
    them, for a depth d < 256 and the bent coordinate v (x for 1 / 2, y for 3 / 4) in -128..127: the new
    coordinate (8 bits; $80: out of range) and the new depth (8 bits; $FF: out of range). A row of 512 bytes
    (at (v & 255) x 2) for each turn's angle, all the depth stands for: bend 1's rows 0-79 (the angle + 10, from
    bt), bend 3's 80-143, bend 4's 144-207 ((-d & 255) >> 2); 32 rows a bank (ss.s bd_tl)"""
    def mvr(v, r):                               # s2mvr: v x r >> 8, toward minus infinity
        return v * r >> 8
    def dep(r2, page, hl):                       # bd_dep: |r2|'s quotient from a 512-entry page pair (bit 8 only)
        a = abs(r2) & 0xFFFF
        q = bt[256 * page + 256 * ((a >> 8) & 1) + (a & 255)]
        return hl - q if r2 >= 0 else hl + q
    out = bytearray()
    for kind, rows in ((1, 80), (3, 64), (4, 64)):
        for row in range(rows):
            t = bytearray(512)
            d = next((d for d in range(256) if ((bt[d] + 10 & 255) if kind == 1 else ((-d) & 255) >> 2) == row), None)
            if d is not None:
                th = bt[d] if kind == 1 else row
                s, c = sv[th], sv[th + 64]
                for v in range(-128, 128):
                    if kind == 1:
                        r1, r2, page, hl = 300 - v, 180 - v, 1, 255 - 30
                        nv = 300 - mvr(c, r1)
                    elif kind == 3:
                        r1, r2, page, hl = 250 - v, 200 - v, 3, 255 - 10
                        nv = 250 - mvr(c, r1)
                    else:
                        r1, r2, page, hl = 275 + v, 200 + v, 5, 255 - 10
                        nv = mvr(c, r1) - 275
                    nd = dep(mvr(s, r2), page, hl)
                    o = (v & 255) * 2
                    t[o] = nv & 255 if -127 <= nv <= 127 else 0x80
                    t[o + 1] = nd if 0 <= nd <= 254 else 0xFF
            out += t
    assert all((x + 10 & 255) < 80 for x in bt[:256])
    return bytes(out)


def pause_data(rom):
    """the level's pause box (pause.c LoadPause_Box, pause.s): the box's palette (the levels' plane-2 palette 0:
    colours 1-3 white, grey, black; colour 0 grey too) and 7 tiles: the small font's space, then the six cells
    PAUSE crosses on the screen (the box's row of 21 font cells scrolled 4 pixels left, PAUSE from cell 8)"""
    pal = rom.palette(rom.level_pal_ids(rom.level(0), 2)[0])
    out = b''.join(struct.pack('<H', rgb555(c)) for c in [pal[1]] + pal)
    font = rom.tiles(0x240F4A - 0x200000, 6)                      # SmallFnt_Space: the space, then the letters
    text = []
    o = 0x23BC97 - 0x200000                                       # Text_Pause
    while rom.b[o]:
        text.append(rom.b[o])
        o += 1
    cells = [0] * 21
    cells[8:8 + len(text)] = text
    strip = [[font[cells[x // 8]][y][x % 8] for x in range(168)] for y in range(8)]
    for c in [None] + list(range(7, 13)):
        px = font[0] if c is None else [row[8 * c + 4:8 * c + 12] for row in strip]
        for row in px:
            lo = sum((v & 1) << (7 - x) for x, v in enumerate(row))
            hi = sum((v >> 1) << (7 - x) for x, v in enumerate(row))
            out += bytes([lo, hi])
    assert len(out) == 8 + 7 * 16
    return out


def pause_duel(rom):
    """the trials' pause box (LoadPause_Duel): 5 rows; its tiles (the small font's space, the cursor, then its texts'
    letters), then its map: a tile's number for each of the 20 x 5 cells (TRY AGAIN on the 2nd row, RETIRE on the
    4th, both from cell 6; the cursor's place cell 4)"""
    font = rom.tiles(0x240ECA - 0x200000, 11)                     # SmallFnt_Cursr: the cursor, the letters, 8 the space
    used, cells = [8, 0], [0] * 100
    for row, a in ((1, 0x23BC86), (3, 0x23BC90)):
        o, x = a - 0x200000, 6
        while rom.b[o]:
            if rom.b[o] not in used:
                used.append(rom.b[o])
            cells[20 * row + x] = used.index(rom.b[o])
            o, x = o + 1, x + 1
    out = b''
    for c in used:
        for row in font[c]:
            out += bytes([sum((v & 1) << (7 - x) for x, v in enumerate(row)),
                          sum((v >> 1) << (7 - x) for x, v in enumerate(row))])
    assert len(used) == 10
    return out + bytes(cells)


def cc_tabs(rom):
    """Cosmic Casino's objects' tables (objcc.s), from the owner's ROM"""
    r = lambda a, n: bytes(rom.b[a - 0x200000:a - 0x200000 + n])
    o32 = bytes(rom.u32(0x1DE46D + 4 * i) - 0x3DE47D for i in range(4))   # off_3DE46D's lists' offsets
    assert max(o32) < 14
    o33 = b''
    for i in range(7):                                                    # stru_3DE644: limit, list offset
        e = 0x3DE644 + 8 * 0 + 4 * i
        d = rom.u32(e - 0x200000 + 1) & 0xFFFFFF
        assert 0x3DE660 <= d < 0x3DE68A
        o33 += bytes([rom.b[e - 0x200000], d - 0x3DE660])
    return {'CC_O32': o32 + r(0x3DE47D, 14) + r(0x3DE48B, 8),
            'CC_O33': r(0x3DE62C, 24) + o33 + r(0x3DE660, 42) + r(0x3DE68A, 16)}


def ss_msg_data(rom):
    """the special stage's messages (ss2.s ssm_*): 15 tables' offsets (2 bytes each; SSMsgStart, Goal3, Goal2,
    Tens0-9, Hundred1-2), then the tables: kind, angle, Y, X (2), sprite (2) a letter, $FF; then the clear signs'
    sprites (CLEAR, the emerald's line: AniScr_3D455F / 3D4563) and the checkpoint sign's: the passed / failed
    lines (DoSSCheckpoint's Spr_022D_34E0 / Spr_022E_34F6), the flag's sprite, flags, X, Y passed then failed
    (AniScr_3D448E / 3D4496: 04 ff ssss xx yy, then a wait for ever)"""
    tabs = sonic.ss_msg_tables(rom)
    body, offs = b'', []
    for t in tabs:
        offs.append(2 * len(tabs) + len(body))
        for kind, ang, y, x, spr in t:
            assert 0 <= y < 256 and kind & 0x7C == 0
            body += struct.pack('<BBBhH', kind, ang, y, x, spr)
        body += b'\xff'
    out = b''.join(struct.pack('<H', o) for o in offs) + body
    tail = len(out)
    out += b''.join(struct.pack('<H', sonic.ss_msg_script(rom, a)) for a in sonic.SS_CLR_SCRIPTS)
    out += struct.pack('<HH', 0x34E0, 0x34F6)
    for a in (0x3D448E, 0x3D4496):
        o = a - ROM_BASE
        assert rom.b[o] == 4 and rom.b[o + 6:o + 8] == b'\x03\x00', hex(a)
        ff = rom.b[o + 1] & 0xC0                                  # (obj2.s an_sfp: the object's flags $18 xor
        dx = rom.b[o + 4] - (rom.b[o + 4] & 128) * 2              #   ff, an offset negated when mirrored)
        dy = rom.b[o + 5] - (rom.b[o + 5] & 128) * 2
        out += struct.pack('<HBbb', rom.u16(o + 2), 0x18 ^ ff, -dx if ff & 0x80 else dx, -dy if ff & 0x40 else dy)
    return out, tail


def ss_bomb_sprites(rom):
    """the special stage bomb's script (AniScr_3CA27B): the frame choice by +45 (5 sprites, flags 0), a wait for
    ever (each step the frame picked again by the size): its 5 sprites"""
    b, t = rom.b, 0x1CA27B
    assert b[t:t + 3] == b'\x08\x45\x05', 'AniScr_3CA27B'
    out = b''
    for i in range(5):
        e = t + 3 + 4 * i
        assert b[e] == 0x0E and b[e + 1] == 0, 'AniScr_3CA27B'
        out += b[e + 2:e + 4]
    assert b[t + 23:t + 25] == b'\x03\x00', 'AniScr_3CA27B'
    return out


def ram_check(src):
    """No two RAM areas of the fixed work RAM ($C000-$CFFF) or HRAM may overlap: the sources' RAM
    sections and the buffers that are only addresses (defs.s and others)."""
    fixed = {'OAMBUF': 160, 'HUDB': 80, 'HUDQ': 80, 'CK8': 128, 'PL': 0x50, 'AN_CMD': 8, 'IDBUF': 64,
             'HBL': 192, 'HBC': 128, 'MAPT': 0x800, 'stat_vec': 12, 'hc_sv': 1, 'vbl_vec': 3, 'rs_mc': 1,
             'sv_py': 2, 'vh_t': 2, 'sv_v0': 1, 'hc_sf': 1, 'hud_tr': 1, 'hud_tp': 1, 'fd_lv': 1, 'fd_t': 1, 'fd_f': 1,
             'sup_jf': 1, 'rw_k': 1}
    at = {n: int(re.search(r'^%s\s*=\s*\$([0-9A-Fa-f]{4})' % n, src, re.M).group(1), 16) for n in fixed}
    areas = [(at[n], at[n] + z, n) for n, z in fixed.items()] + [(0xC780, 0xC800, 'the stack')]
    areas += [(a, b, 'the section at line %d' % ln) for a, b, ln in set(asm_sm83.RAM_SECTIONS)
              if b > a and (0xC000 <= a < 0xD000 or a >= 0xFF80)]
    # (the special stage's variables live in MAPT: no level map then; checked among themselves)
    m0 = at['MAPT']
    inner = sorted(x for x in areas if x[2] != 'MAPT' and m0 <= x[0] and x[1] <= m0 + 0x800)
    areas = [x for x in areas if x not in inner]
    bad = ['$%04X-$%04X (%s) and $%04X-$%04X (%s)' % (a0, b0 - 1, n0, a1, b1 - 1, n1)
           for (a0, b0, n0), (a1, b1, n1) in zip(inner, inner[1:]) if a1 < b0]
    if bad:
        raise SystemExit('RAM overlap in MAPT: ' + '; '.join(bad))
    areas.sort()
    if os.environ.get('SPA_RAMMAP'):                # (the map and its gaps, for placing a new area)
        for (a0, b0, n0), (a1, b1, n1) in zip(areas, areas[1:] + [(0xD000, 0, '')]):
            print('$%04X-$%04X %s%s' % (a0, b0 - 1, n0, '   (free: %d)' % (a1 - b0) if a1 > b0 and a0 < 0xD000 else ''))
    bad = ['$%04X-$%04X (%s) and $%04X-$%04X (%s)' % (a0, b0 - 1, n0, a1, b1 - 1, n1)
           for (a0, b0, n0), (a1, b1, n1) in zip(areas, areas[1:]) if a1 < b0]
    if bad:
        raise SystemExit('RAM overlap: ' + '; '.join(bad))


def pal_canon(rom):
    """bank 2 $7800 (bgc.s pal_canon): a word per object palette id (1024): one whose colours are one of Sonic's GBC OBJ
    palettes 0-3 (obj2.s pal_add uses his) that palette | $F000; any other the lowest id with the same colours, so
    palettes alike take one of the four shared GBC palettes (the original's objects use many ids of equal colours)"""
    sp = [list(p) for p in sonic.obj_palettes(rom)]
    out, first = bytearray(), {}
    for pid in range(1024):
        if 0x03C748 + 6 * pid + 6 > len(rom.b):         # (PALCOLL)
            v = pid
        else:
            p = list(rom.palette(pid))
            v = 0xF000 | sp.index(p) if p in sp else first.setdefault(tuple(p), pid)
        out += bytes([v & 255, v >> 8])
    return bytes(out)


def bank_check(src):
    """Code in a ROM bank of its own must not call a fixed-bank routine that returns with another bank mapped (the
    original's data, a block, the sprite collection): the return would land in that bank. Such calls go through
    wrappers that map the caller's bank again (st_read_r, ngp_get_w_r, ngp_byte, fc_get_r, spr_q_r)."""
    leaves = {'ngp_map', 'ngp_rd', 'st_read', 'ngp_get_w', 'blk_ptr', 'blk_ptrc', 'coll_find', 'fc_get', 'fc_new',
              'spr_q'}
    banked, bad = False, []
    for ln, l in enumerate(src.split('\n'), 1):
        m = re.match(r'\s*section\s+(\w+)\s*(\w*)', l)
        if m:
            banked = m.group(1) == 'bank' and m.group(2) != '0'
            continue
        m = re.match(r'(?:\S+:)?\s*(?:call|jp|jr)\s+(?:n?[zc]\s*,\s*)?(\w+)\s*(?:;|$)', l)
        if banked and m and m.group(1) in leaves and '(from RAM)' not in l:     # (code copied to RAM maps banks freely)
            bad.append('line %d: %s' % (ln, l.strip()))
    if bad:
        raise SystemExit('banked code calls a routine that leaves another bank mapped:\n  ' + '\n  '.join(bad))


def xbank_check(src, r):
    """A call or jump from one switched ROM bank to a label of another lands in whatever code lies there (a ring's
    o_land ran a bumper): such calls go through far_call. Code copied to RAM maps the target's bank itself."""
    ram = {'bw_vbl', 'bw_tup', 'bo_rngs', 'bo_pre', 'bo_rwb', 'bo_flip', 'bw_skip'}        # (bow.s, card.s cram: BOSSB mapped)
    cur, bad = None, []
    for ln, l in enumerate(src.split('\n'), 1):
        l = l.split(';')[0]
        if re.match(r'\s*section\s', l):
            cur = None
            continue
        m = re.match(r'([A-Za-z_]\w*):', l)
        if m:
            cur = r.label_bank.get(m.group(1), cur)
        m = re.search(r'\b(?:call|jp|jr)\s+(?:n?[zc]\s*,\s*)?([A-Za-z_]\w*)\s*$', l)
        if m and cur:
            t = m.group(1)
            if r.label_bank.get(t) not in (None, 0, cur) and t not in ram:
                bad.append('line %d: %s (bank %d to %d)' % (ln, l.strip(), cur, r.label_bank[t]))
    if bad:
        raise SystemExit('calls into another ROM bank:\n  ' + '\n  '.join(bad))


def _warm(a):
    """one level into the cache (level_banks), in a process of its own"""
    b, i, pos = a
    rom = Rom.__new__(Rom)
    rom.b = b
    card.TEST_POS = pos
    level_banks(rom, i, 0, 256)


def main():
    a = sys.argv[1:]
    romp = a[a.index('--rom') + 1] if '--rom' in a else DEFAULT_ROM
    out = a[a.index('--out') + 1] if '--out' in a else os.path.join(ROOT, 'build', 'spa.gbc')
    first = int(a[a.index('--level') + 1]) if '--level' in a else 0
    only = '--one' in a
    rom = Rom(romp)
    if '--monitem' in a:                            # (tests: every monitor holds item N)
        b = bytearray(rom.b)
        for i in range(13):
            o = rom.ptr(LVLOBJLIST + 4 * i)
            for k in range(rom.b[o] * rom.b[o + 1]):
                off = rom.u16(o + 2 + 2 * k)
                if off:
                    p = o + 2 + off
                    for j in range(rom.b[p + 1]):
                        if b[p + 2 + 10 * j] == 0x0C:
                            b[p + 2 + 10 * j + 6] = int(a[a.index('--monitem') + 1])
        rom.b = bytes(b)
    if '--pos' in a:                                # (tests: the title card's camera at the start too)
        card.TEST_POS = (first,) + tuple(int(v) for v in a[a.index('--pos') + 1].split(','))
    lb, hdr_banks, nxt, hb = {}, [], LVL_BANK0, BOSS_BANK0
    if not only:                                    # (levels not in the cache converted at once, a process each)
        from concurrent.futures import ProcessPoolExecutor
        with ProcessPoolExecutor(min(4, os.cpu_count() or 1), max_tasks_per_child=1,
                                 mp_context=__import__('multiprocessing').get_context('spawn')) as ex:
            list(ex.map(_warm, [(rom.b, i, card.TEST_POS) for i in (7, 6, 8, 4, 5, 10, 11, 1, 3, 12, 9, 0, 2)]))
    for i in (range(first, min(first + 1, 13)) if only else range(13)):
        b, info, nxt2, _, hb = level_banks(rom, i, nxt, hb)
        print('level ' + info)
        lb.update(b)
        hdr_banks.append(nxt)
        nxt = nxt2
    trial_cards(lb, hdr_banks, first)
    cards5 = {k: lb.pop(k) for k in card_ends() if k in lb}
    convert.TRAJ.clear()                            # (the last level's cycle tags: not for the screens)
    from concurrent.futures import ProcessPoolExecutor
    lines = bytes(sonic.coll_lines(rom))
    with ProcessPoolExecutor(3) as ex:              # header banks $7000: where the terrain alone crushes (crush.py)
        jobs = []
        for hbk in hdr_banks:
            h = bytes(lb[hbk])
            sx, sy, coll = h[0] | h[1] << 8, h[2] | h[3] << 8, h[10]
            assert sx <= 256 and sy <= 96 and set(h[0x3000:0x3000 + 32 * sy]) <= {255}
            jobs.append(ex.submit(crush.bits, {k: bytes(lb[k]) for k in range(hbk, 256) if k in lb}.get, hbk, coll, sx, sy,
                                  lines, os.path.join(ROOT, 'build', 'spa_cache')))
        for hbk, j in zip(hdr_banks, jobs):
            v, n = j.result()
            d = bytearray(lb[hbk])
            d[0x3000:0x4000] = v + bytes(0x1000 - len(v))
            lb[hbk] = d
            print('  crush places: %d blocks (bank %d)' % (n, hbk))
    csyms = {}
    if not only or first == chaos.LEVEL:            # Chaotic Space: its header bank; its title card's and the mech's
        h, cards, tb, low, csyms = cached('chaos', rom, lambda: chaos.build(rom, screens.PAL_BLEND, sonic.obj_palettes(rom)))
        h = bytearray(h)                            #   tiles' banks
        h[0x52], h[0x54], h[0x58] = CARDB, hb - 256, 0xFF
        assert list(cards) == [0]
        lb[nxt] = h
        lb[hb] = bytes(cards[0])
        for k, d in enumerate(tb):
            lb[hb + 1 + k] = bytes(d)
        csyms['CS_TB'] = hb + 1 - 256
        hdr_banks.append(nxt)
        nxt, hb = nxt + 1, hb + 1 + len(tb)
        csyms['CS_LB'] = nxt                        # (its end's tiles)
        for k, d in enumerate(low):
            lb[nxt + k] = bytes(d)
        nxt += len(low)
        if only:                                    # (the act results' numbers: the full game has other levels')
            lb[hb] = results.bare(rom, chaos.LEVEL)
            h[0x55] = hb - 256
            hb += 1
        else:
            h[0x55] = lb[hdr_banks[0]][0x55]
            assert h[0x55] != 0xFF
    else:
        csyms = chaos.build(rom, screens.PAL_BLEND, sonic.obj_palettes(rom))[-1] | {'CS_TB': 0, 'CS_LB': 0}
    bgc = bytearray(2 * 14)                         # bank 2 BGC_TAB: the levels' palette cycles (bgc.s): a word
    for n, hbk in enumerate(hdr_banks):             #   a level (0: none) -> the count, the cycles' addresses, the
        h = lb[hbk]                                 #   cycles as in the level's header
        if not h[0x900]:
            continue
        at = BGC_TAB + len(bgc)
        bgc[2 * n:2 * n + 2] = bytes([at & 255, at >> 8])
        o, ads, blob = 0x901, [], bytearray()
        for _ in range(h[0x900]):
            ln = 2 + 2 * h[o] + (1 + max(h[o + 3:o + 3 + 2 * h[o]:2])) * h[o + 1] * 3
            ads.append(at + 1 + 2 * h[0x900] + len(blob))
            blob += h[o:o + ln]
            o += ln
        bgc += bytes([h[0x900]]) + b''.join(bytes([v & 255, v >> 8]) for v in ads) + blob
    assert len(bgc) <= 0x2000
    if '--pos' in a:                                # (tests: start the first level at X,Y)
        x, y = (int(v) for v in a[a.index('--pos') + 1].split(','))
        d = bytearray(lb[hdr_banks[0]])
        d[14:16] = bytes([x & 255, x >> 8])
        d[0x50:0x52] = bytes([y & 255, y >> 8])
        lb[hdr_banks[0]] = d
    flags = {'T_PROF': '--prof' in a or '--profobj' in a, 'T_PROFO': '--profobj' in a, 'T_SAMP': '--samp' in a or '--samp6' in a, 'T_SAMP6': '--samp6' in a,
             'T_SNDPROF': '--sndprof' in a, 'T_REFCHK': '--refchk' in a, 'T_SNAP': '--snap' in a, 'T_BOSS1': '--boss1' in a, 'T_TRAP': '--trap' in a, 'T_SSPROF': '--ssprof' in a,
             'T_PJCHK': '--pjchk' in a}
    flags['T_LINK'] = not any(flags[k] for k in ('T_PROF', 'T_PROFO', 'T_SAMP', 'T_SAMP6', 'T_SNAP', 'T_TRAP'))   # (the link's
                                                     #   interrupt stands where those builds' own code does)
    src = ''.join('RC_Y%d = %d\n' % (l, {**results.CAP_CAMS, **results.BOSS_CAMS}[l][1]) for l in (1, 3, 5, 7, 9, 11, 12)) + ''.join(inline_fields(condp(open(os.path.join(HERE, 'src', f)).read(), flags)) + '\n'
                  for f in ('hw.s', 'defs.s', 'main.s', 'game.s', 'view.s', 'coll.s', 'plr.s', 'spr.s', 'ring.s', 'bgc.s', 'obj.s', 'obj2.s', 'ospr.s', 'oapi.s', 'objs.s', 'snd.s', 'scr.s', 'boss.s', 'card.s', 'res.s', 'ss.s', 'ss2.s', 'ssr.s', 'pause.s', 'objcc.s', 'knux.s', 'tails.s', 'ar.s', 'ga.s', 'voice.s', 'save.s', 'cont.s', 'puz.s', 'trial.s', 'troom.s', 'nent.s', 'opt.s', 'fcb.s', 'silver.s', 'angel.s', 'utopia.s', 'bend.s', 'mov.s', 'chaos.s', 'csend.s', 'tend.s', 'menu.s', 'slot.s', 'regpal.s', 'link.s', 'duel.s', 'dplay.s'))
    font = bytearray()                               # the game's own 8x8 font (ASCII), as GB tiles
    for i in range(0x20, 0x80):
        px = rom.tile_px(rom.b[0x03F5CA + 16 * i:0x03F5CA + 16 * i + 16])
        font += sonic.gb_rows(px)
    scripts, sstart = sonic.compile_scripts(rom)
    sbanks, most, supbanks = sonic.sprite_banks(rom, supsheet.match(rom), supsheet.extras(rom))
    cbanks, ncoll = cached('coll', rom, lambda: sonic.collection_banks(rom))
    coll_bank = nxt                                  # the sprite collection after the levels
    nxt += len(cbanks)
    cidx = bytearray(0x10000)                        # offset -> sprite number + 1 (ospr.s coll_find)
    for n in range(ncoll):
        o = cbanks[0][2 * n] | cbanks[0][2 * n + 1] << 8
        cidx[o:o + 2] = struct.pack('<H', n + 1)
    chunks = ngp_chunks(rom)                         # original data, by 16 KB chunk
    chunkmap = bytearray(128)
    for k, c in enumerate(chunks):
        chunkmap[c] = nxt + k
    ngp_bank = nxt
    nxt += len(chunks)
    lol = [rom.u32(LVLOBJLIST + 4 * min(i, 12)) for i in ([first] if only else range(14))]     # (13: none, card.s)
    syn = sonic.synth_sprites(rom)
    hk = sonic.hud_keys(rom)
    syms = {'SPR_COL2': hk[0], 'SPR_COL2R': hk[1], 'SPR_OK': hk[2], 'SPR_HUDR': hk[5], 'SPR_B2P': sonic.b2_keys(rom)[0], 'SPR_GAME': syn[0][0], 'SPR_OVER': syn[1][0], 'LINE_BANK': LINE_BANK, 'SPR_BANK': SPR_BANK, 'COLL_BANK': coll_bank, 'NCOLL': ncoll, 'COLL_END': 0x10000 if ncoll == 0 else max(cbanks[0][2 * n] | cbanks[0][2 * n + 1] << 8 for n in range(ncoll)) + 0x100,
            'CHUNKMAP': bytes(chunkmap), 'OBJPTRLIST': 0x200000 + OBJPTRLIST,
            'LVLOBJS': b''.join(struct.pack('<I', v + 2) for v in lol), 'PALCOLL': 0x200000 + 0x03C748,
            'RGN_BANK': RGN_BANK, 'RGN_AT': RGN_AT, 'RGN_D': RGN_D,
            'NGPCODE': b'\xff\xff', 'NGP_N': 0, 'BGC_TAB': BGC_TAB, 'DEMO_TAB': DEMO_TAB, 'START_LEVEL': 0 if only else first, 'LVL_BASE': first if only else 0, 'T_LOADALL': 1 if '--loadall' in a else 0, 'SC_CAM': card.SC_CAM, 'T_PROF': 1 if '--prof' in a or '--profobj' in a else 0, 'T_PROFO': 1 if '--profobj' in a else 0, 'T_SAMP': 1 if '--samp' in a or '--samp6' in a else 0, 'T_SNDPROF': 1 if '--sndprof' in a else 0, 'T_REFCHK': 1 if '--refchk' in a else 0, 'T_SNAP': 1 if '--snap' in a else 0,
            'SL_IDS': b''.join(struct.pack('<6H', *SLOT_IDS.get(i, [0] * 6)) for i in (4, 5)), 'SLOT_N': SLOT_N,
            'SL_STRIP': rom.b[0x1D06A2:0x1D06C2], 'SL_PRIZE': rom.b[0x1D068A:0x1D06A2],      # (the reels' strip, SlotTriples, SlotPairs)
            'N_LEVELS': len(hdr_banks), 'TAB': TAB, 'T_LEVELS': TAB + 0xD00,
            'T_SINE': TAB, 'T_ATAN': TAB + 0x280, 'T_ANGLED': TAB + 0x400,
            'T_SCRIPT': TAB + SCRIPTS_AT, 'T_OBJPAL': TAB + 0xC00, 'T_SUPB': TAB + 0xC20, 'SUP_PALS': SUP_PALS,
            'HUD_YEL': rgb555(rom.palette(8)[1])}                  # (the HUD's yellow)
    sc = rom.b[0x3A1FFB - 0x200000:0x3A1FFB - 0x200000 + 22]   # AniScr_3A1FFB (boss 1's platform: boss.s b1_pdraw)
    assert sc[0:2] == b'\x07\x2e' and sc[6:8] == b'\x07\x32' and sc[12:14] == b'\x0e\x00' and sc[16:18] == b'\x0e\x01' \
        and sc[20] == 3 and sc[21] == 0, 'boss 1 platform script: not as expected'
    syms['K6_MASKS'] = cached('b6mask', rom, lambda: sonic.boss6_masks(rom))
    syms['B1_PLTBOX'] = int.from_bytes(sc[2:6], 'little')
    syms['B1_PLTATK'] = int.from_bytes(sc[8:12], 'little')
    syms['B1_PLTS0'] = sc[14] | sc[15] << 8
    syms['B1_PLTS1'] = sc[18] | sc[19] << 8
    syms['ACT_PAL'] = b''.join(struct.pack('<H', rgb555(c)) for c in rom.palette(0x4D))
    syms['SON_PAL3'] = b''.join(struct.pack('<H', rgb555(c)) for c in sonic.obj_palettes(rom)[3])
    syms['SON_PALS'] = b''.join(struct.pack('<H', rgb555(c)) for p in sonic.obj_palettes(rom) for c in [p[0]] + p)
    for n, o in sstart.items():
        syms['ANI_' + n.upper()] = TAB + SCRIPTS_AT + o
    ssyms, sbanks_snd = sound.driver_banks(rom, SND_BANK + 1)
    syms.update(ssyms)
    syms['SND_BANK'] = SND_BANK
    scr_bank = max(sbanks_snd) + 1                   # the screens: code, then their data
    assert scr_bank + 1 < LVL_BANK0
    dsc = duel_screens(rom)                          # (the Duel Room's, duel.py)
    ducode, dusyms = duel.code_data(rom, dsc)
    syms.update(dusyms)
    sdata, stabs = screen_data(dict(cached('screens', rom, lambda: screens.all_screens(rom)), **dsc), syms,
                               256, 511)                 # (the screens' data: banks 256+, scr.s)
    assert syms['SCR_LBANK'] < BOSS_BANK0 and hb <= 512, 'the high banks: screens to %d, bosses to %d' % (syms['SCR_LBANK'], hb)
    cok = {cbanks[0][2 * n] | cbanks[0][2 * n + 1] << 8 for n in range(ncoll)}
    atab = anitab.table(rom, lambda s: s in cok)     # the scripts' steps, made here (anitab.py; obj2.s do_anim):
    ani_bank = syms['SCR_LBANK'] + 1                 #   banks 256 and up (the low ones are full), after the screens'
    ani_dir, ani_banks = anitab.pack(atab, ani_bank)
    assert ani_bank >= 256 and ani_bank + 1 + len(ani_banks) <= BOSS_BANK0, 'no room for the scripts\' table: %d' % ani_bank
    syms['ANI_BANK'] = ani_bank & 255
    syms['CIDX_BANK'] = CIDX_BANK
    print('low banks to %d; screens to %d, the scripts\' table %d-%d (%d places), bosses %d-%d' % (
        nxt - 1, syms['SCR_LBANK'], ani_bank, ani_bank + len(ani_banks), len(atab), BOSS_BANK0, hb - 1))
    assert nxt <= CIDX_BANK, 'the low banks: %d' % nxt
    part = [(k, len(lb[k])) for k in range(BOSS_BANK0, hb) if len(lb[k]) < 0x3F00]     # (the ends of the bosses' banks too)
    mtail, msyms = cached('mov%d_%08x' % (hb, zlib.crc32(repr(part).encode())), rom,
                          lambda: movie.build(rom, MOV_BANKS + list(range(hb, TROOM_BANK0)), part))    # the endings (mov.s)
    mbanks = {k: (bytes(lb[k]) if n else b'') + d for k, (n, d) in mtail.items()}
    syms.update(msyms)
    nxt = max(nxt, syms['SCR_LBANK'] + 1, hb)
    pzb = ani_bank + 1 + len(ani_banks) + len(supbanks)     # the Puzzle Room's (puzzle.py), after the scripts' and Super Sonic's
    sfit = Fit(SSR_B, SSR_B, 'the special stage\'s results\' bank')
    sfit.used = [SSR_LEN]
    mfit = Fit(max(mbanks), TROOM_BANK0 - 1, 'the endings\' last banks')    # (and the empty ones up to the Trial Room's)
    mfit.used = [len(mbanks[max(mbanks)])]
    adir = len(ani_dir.rstrip(b'\0')) + 15 & ~15     # (the scripts' directory: its bank's free end)
    afit = Fit(ani_bank, ani_bank, 'the scripts\' directory\'s bank')
    afit.used = [adir]
    ssb = sstage.pack(sstage.cached_pictures(rom, ROOT), SS_BANK0, rom)   # the special stage (ss.s)
    ssb[max(ssb)] = bytes(ssb[max(ssb)]).rstrip(b'\0') + bytes(16)
    ends = [bank_end(max(ssb), len(ssb[max(ssb)])), bank_end(SS_BDB + 6, 208 * 512 & 0x3FFF or 0x4000)]
    ends += [bank_end(k, 0) for k in MOV_BANKS if k not in mbanks]
    rdata, rtabs, rfit, mvfit = troom_data(cached('troom_%08x' % zlib.crc32(open(os.path.join(HERE, 'duel.py'), 'rb').read()), rom, lambda: trialroom.board_data(rom)), syms, TROOM_BANK0, 511,
                                   [afit, sfit, mfit])
    pdata, pcode, ptabs, drcode = puzzle_data(cached('puz', rom, lambda: puzzle.build(rom)),
                                      cached('puzview', rom, lambda: puzzle.view_screens(rom)),
                                      cached('tr_all', rom, lambda: [trial.reset_screens(rom), trial.act_menu(rom), trial.shortcut(rom)]), syms, pzb, MOV_BANKS[0] - 1, [rfit, afit, sfit, mfit, mvfit] + ends, dsc['res'])
    syms['TROOMB'] = TROOMB
    src += rdata + 'section bank TROOMB, ne_end\n' + rtabs
    src += sdata + pdata + 'section bank SAVEB, opt_end\n' + pcode + 'section bank SCR_BANK, cont_end\n' + stabs + ptabs
    src += 'section bank LINKB, dp_end\n' + ducode + drcode
    syms['LINKB'] = CIDX_BANK + 3
    syms['LINK_AT'] = 0x4000 + (len(bytes(cidx[0xC000:]).rstrip(b'\0')) + 16 & ~15)
    syms['SCR_BANK'] = scr_bank
    syms['BOSSB'] = BOSSB
    syms['CARDB'] = CARDB
    syms['SS_DIR'] = SS_BANK0 & 255
    syms['SS_PJB'] = SS_PJB & 255
    syms['SS_BDB'] = SS_BDB & 255
    syms['SS2B'] = SS2B
    syms['OBJ2B'] = OBJ2B
    syms['OBJ3B'] = OBJ3B
    syms['OBJ4B'] = OBJ4B
    syms['OBJ5B'] = OBJ5B
    syms['MOVB'] = MOVB
    syms.update(results.trial_text(rom))
    syms['CHAOSB'] = CHAOSB
    syms.update(csyms)
    syms['VOICEB'] = VOICEB
    syms['SAVEB'] = SAVEB
    syms['FONT8'] = bytes(font)
    syms['VO_DATA'], syms['VO_N'] = voice.blocks(rom)
    syms.update(cc_tabs(rom))
    syms['AR_DNUM'] = rom.b[0x19DBAF:0x19DBAF + 12]                  # DrownNumSprOfs (ar.s)
    syms['AR_SWING'] = rom.b[0x1DA01D:0x1DA01D + 29]                 # Obj3E_Swing: the swinging platform's angles
    syms['AR_ARCH'] = rom.b[0x1DAAFE:0x1DAAFE + 98:2]                # Obj2E_ArchY: heights by distance (low bytes)
    syms['AR_PILLAR'] = b''.join(rom.b[0x1DF97D + 3 * i:][:2] for i in range(9))    # Obj3F_PieceSprs
    syms['AR_CRUMB'] = rom.b[0x1E0776:0x1E0776 + 6]                  # Obj49_Delays, _Sprites, _Falls
    syms['AR_CRUMBS'] = b''.join(rom.b[0x1E077D + 3 * i:][:2] for i in range(6))
    syms['AR_CRUMBF'] = rom.b[0x1E078F:0x1E078F + 47]
    syms['GA_PIST'] = rom.b[0x1E0945:0x1E0945 + 3]                   # Obj4F_OfsY, Obj53_Ways, Obj55_Slide (ga.s)
    syms['GA_WAYS'] = rom.b[0x1E0BC2:0x1E0BC2 + 8]
    syms['GA_SLIDE'] = rom.b[0x1DA1BA:0x1DA1BA + 7]
    syms['GA_CORK'] = b''.join(rom.b[0x1D0E3A + 4 * i:][:2] for i in range(8))      # Corkscr_FrmLst: its sprites
    syms['S4_MVT'] = rom.b[0x1A2841:0x1A2841 + 12]                   # Boss4_Moves1, PanelBreakSpd, DebrisShapes (silver.s)
    syms['S4_BRT'] = rom.b[0x1E3676:0x1E3676 + 10]
    syms['SU_BITS'], syms['SU_PALS'] = rom.b[0x1E7FFA:0x1E8002], rom.b[0x1E8002:0x1E800E]   # (Boss6_SupBits, SupRisePals)
    syms['S4_DBT'] = rom.b[0x1E3680:0x1E3680 + 8]
    syms['AB_79F'] = rom.b[0x1E40EC:0x1E40EC + 24]                  # Obj79_Frames
    syms['SS_QSQ'] = bytes((n * n // 4) & 255 for n in range(512)) + bytes((n * n // 4) >> 8 for n in range(512))
    syms['SS_SINE'] = sonic.sine_table(rom)
    sv = [int.from_bytes(syms['SS_SINE'][2 * i:2 * i + 2], 'little', signed=True) for i in range(320)]
    xy = b''
    for r in (0x68, 0x62, 0x7A):                                       # (ss2.s ss_proj: the objects' radii)
        for v in ([sv[a + 64] * r >> 8 for a in range(256)], [sv[a] * r >> 8 for a in range(256)]):
            xy += bytes(n & 255 for n in v) + bytes((n >> 8) & 255 for n in v)
    syms['SS_XY'] = xy
    bt = bytes((((-d) & 255) * 0x4A >> 8) - 10 & 255 for d in range(256))     # (ss2.s bd_a1: the turn's angle)
    for e, n in ((170, 284), (200, 304), (190, 304)):                # (bd_dep: |r2| x E / N, |r2| < 512)
        bt += bytes(min(i * e // n, 255) for i in range(512))
    syms['SS_BEND'] = bt
    bend_tabs = ss_bend_tables(sv, bt)
    syms['SS_ACOS'] = rom.b[0x1CA861:0x1CA861 + 257]              # SqrVals (sub_3CA962)
    syms['SS_PALS'] = b''.join(b'\0\0' + b''.join(struct.pack('<H', rgb555(c)) for c in rom.palette(i))
                               for i in (0, 1, 0x9D, 0x9C, 0x9E, 0x7D, 8, 0x15C, 7, 0xEF))
    # (slot 5: the messages' $7D, the flower's blink $EF written into slot 4: ss2.s; one flower in each script)
    syms['SS_EPAL'] = b''.join(b'\0\0' + b''.join(struct.pack('<H', rgb555(c)) for c in rom.palette(rom.u16(0x1C9DE5 + 2 * k)))
                               for k in range(8))                 # SSEmeraldPals, by stage
    syms['SS_MSG'], syms['SS_MSGO'] = ss_msg_data(rom)
    srd, srt, srn, srp = ssres.build(rom)                         # the results (ssr.s; tiles and palettes in SSR_B)
    for k, v in srd.items():
        syms['SSR_' + k.upper()] = v
    syms['SSR_B'] = SSR_B & 255
    syms['PZ_DAT'] = pause_data(rom)
    syms['PZ_DATD'] = pause_duel(rom)
    syms['SSR_NT'] = srn
    syms['SS_OSZ'] = rom.b[0x1C9FEA:0x1C9FEA + 24]                 # SSObjSizes (depth limit, size)
    syms['SS_RING'] = ss_ring_sprites(rom)
    syms['SS_BOMB'] = ss_bomb_sprites(rom)
    syms['SS_HIDE'] = rom.b[0x1CAED8:0x1CAED8 + 32]                # SSHideSide, SSHideDown
    syms['SS_RANG'] = rom.b[0x1CACFB:0x1CACFB + 8]                 # SSRingAngles
    def spr16(o):                                                 # a sprite pointer -> its collection offset
        v = rom.u32(o)
        assert 0x200000 <= v < 0x210000, hex(v)
        return v - 0x200000
    osh = b''                                                     # Plr_ShadowPtrs: 16 angles x (flags, 5 sizes)
    for i in range(16):
        v = rom.u32(0x1CA2FC + 4 * i)
        q = v & 0xFFFFFF
        if q == 0:
            osh += bytes(11)
        else:
            osh += bytes([v >> 24]) + b''.join(struct.pack('<H', spr16(q - 0x200000 + 4 * k)) for k in range(5))
    syms['SS_OSH'] = osh
    syms['SS_DIGS'] = b''.join(struct.pack('<H', spr16(0x1C9DBD + 4 * k)) for k in range(10))   # BigRingNumOfs
    assert rom.b[0x1C9DA4] == 0x43, 'SSRingCnt_Main'                # (LD XHL, Spr_022C: the ring beside the count)
    syms['SS_RICON'] = struct.pack('<H', spr16(0x1C9DA5))
    assert scr_bank < CARDB, 'the screens\' code reaches the card\'s bank'
    syms['BOW_LEN'] = BOW_LEN
    del asm_sm83.RAM_SECTIONS[:]
    r = asm(src + '\nsection wram, $C000\n', syms=syms)      # (the last RAM section closed for the check)
    ram_check(src)
    bank_check(src)
    xbank_check(src, r)
    L = r.labels                                    # (the special stage's RAM copies: ss2.s ssc, ss.s ss_rd4 in $C500-$C5FF)
    assert 0xC500 + L['ssc_end'] - L['ssc'] <= 0xC5B0 and 0xC5B0 + L['ss_rd4_end'] - L['ss_rd4'] <= 0xC600, 'SS RAM copies'
    assert 0xCC00 + L['ssram_end'] - L['ssram'] <= L['SSV'], 'the special stage\'s interrupt routines (ss.s ssram, ' \
        'copied to $CC00) reach its variables at $%04X' % L['SSV']
    assert L['hc_stub_end'] - L['hc_stub'] <= 0x7E, 'scr.s hc_stub reaches sv_code / tc_on at SCRW + $FE'
    assert L['cs_rnx0'] - L['cs_ram'] == 28 and L['cs_ram_end'] - L['cs_ram'] <= 64, 'chaos.s cs_ram, CS_RNX %d %d' % (L['cs_rnx0'] - L['cs_ram'], L['cs_ram_end'] - L['cs_ram'])
    assert 0xD3A0 + L['ce_ram_end'] - L['ce_ram'] <= 0xD460, 'csend.s ce_ram'
    assert L['sr_v1'] <= 0xCC80 and 0xCD00 + L['sr_isr_end'] - L['sr_isr'] <= L['SSV'], 'ssr.s RAM'   # (SRP, SR_ISR)
    code = sorted((int(n[4:], 16), a, r.label_bank[n]) for n, a in r.labels.items()
                  if re.match(r'^ngp_[0-9A-F]{6}$', n))
    if code:                                        # our routines by original address (code_find)
        syms['NGPCODE'] = b''.join(struct.pack('<I', o)[:3] + struct.pack('<HB', a, b)
                                   for o, a, b in code) + b'\xff\xff'
        syms['NGP_N'] = len(code)
        assert len(code) < 256
        r = asm(src, syms=syms, promote=r.promote)
        moved = [n for o, a, b in code for n in ['ngp_%06X' % o] if r.labels[n] != a]
        assert not moved, 'routines moved once the program table had its length (it must be the last thing ' \
                          'in its bank): ' + ' '.join(moved[:8])
    banks = dict(r.banks)
    for a0, a1 in (('ssram', 'ssram_end'),):       # code copied to RAM: no absolute jump into its ROM copy (a jr
        lo, hi = r.labels[a0], r.labels[a1]          #   the assembler made a jp)
        cb = banks[r.label_bank[a0]]
        bad = ['$%04X' % a for a in range(lo, hi - 2) if cb[a - 0x4000] in (0xC3, 0xC2, 0xCA, 0xD2, 0xDA, 0xCD, 0xC4, 0xCC, 0xD4, 0xDC)
               and lo <= (cb[a - 0x3FFF] | cb[a - 0x3FFE] << 8) < hi]
        assert not bad, '%s: an absolute jump into the ROM copy at %s' % (a0, ' '.join(bad))
    bow = bow_code(flags, dict(syms, **r.labels))   # the boss compositor, relocated to WRAM 7 $D300
    assert len(bow) <= BOW_LEN, 'bow.s: %d bytes' % len(bow)
    print('bow.s: %d bytes of %d' % (len(bow), BOW_LEN))
    a = r.labels['bow_rom'] - 0x4000
    bb = bytearray(banks[BOSSB])
    bb[a:a + len(bow)] = bow
    a = r.labels['bow_pt'] - 0x4000                  # (boss.s bo_init: without an arena of several colours)
    for k in ('apl', 'aph', 'lsa', 'lsb'):
        x = BOW_LABELS['bw_build.' + k] + 1
        bb[a:a + 2] = bytes([x & 255, x >> 8])
        a += 3
    banks[BOSSB] = bb
    b1 = bytearray(banks[1]) + bytes(0x4000 - len(banks[1]))
    assert set(b1[TAB - 0x4000:0x3D00]) == {255}, 'bank 1 code runs into the tables at $%04X' % TAB
    b0 = _Off(b1, 0x4000)
    b0[TAB:TAB + 640] = sonic.sine_table(rom)
    b0[TAB + 0x280:TAB + 0x280 + 257] = sonic.atan_table(rom)
    b0[TAB + 0x400:TAB + 0xA00] = sonic.angled_tables(rom)
    assert len(scripts) <= 0x500                     # (plr.s smul after them, $7D00)
    b0[TAB + SCRIPTS_AT:TAB + SCRIPTS_AT + len(scripts)] = scripts
    pal = bytearray()
    for p in sonic.obj_palettes(rom):
        for c in [p[0]] + p:
            v = rgb555(c)
            pal += bytes([v & 255, v >> 8])
    b0[TAB + 0xC00:TAB + 0xC00 + len(pal)] = pal
    b0[TAB + 0xC40:TAB + 0xC52] = rom.b[sonic.SPDASH:sonic.SPDASH + 18]
    b0[TAB + 0xC20:TAB + 0xC28] = rom.b[sonic.SUPBITS:sonic.SUPBITS + 8]     # Boss6_SupBits (plr.s p_sup)
    b0[TAB + 0xD00:TAB + 0xD00 + len(hdr_banks)] = bytes(hdr_banks)
    banks[1] = b1
    fb = bytearray(banks.get(2, bytearray()))
    fb = fb + bytes(0x4000 - len(fb))
    fb[0x3000:0x3000 + len(font)] = font             # bank 2 $7000: font tiles $20-$7F
    assert 0x3000 + len(font) <= 0x3800
    fb[0x3800:0x4000] = pal_canon(rom)               # bank 2 $7800: the palette ids' colours (bgc.s pal_canon)
    sp = bytearray()                                 # bank 2 SUP_PALS: Sonic's OBJ palettes 0-3 from SupRisePals'
    sets = []                                        #   three pairs (Sonic's, Super's two: bgc.s fd_vbl), then Super's
    for k in range(3):                               #   a quarter and a half of the way to the second (its yellow
        ids = (rom.u16(sonic.SUPPALS + 4 * k), rom.u16(sonic.SUPPALS + 4 * k + 2))    # paler: plr.s sup_glow)
        sets.append(sonic.obj_palettes(rom, ids))
    mix = lambda a, b, w: sum(((a >> s) & 15) + (((b >> s) & 15) - ((a >> s) & 15)) * w // 4 << s for s in (0, 4, 8))
    for w in (1, 2):
        sets.append([[mix(a, b, w) for a, b in zip(p1, p2)] for p1, p2 in zip(sets[1], sets[2])])
    uw = (0xFB, 0xFC, 0xFD)                          # then PlrPal_UWater, SpDshPal_AWater, SpDshPal_UWater (plr.s
    sets += [sonic.obj_palettes(rom, ids) for ids in ((uw[0], uw[1]), (0, 1), (uw[0], uw[2]))]     # plr_pal)
    for ps in sets:
        for p in ps:
            for c in [p[0]] + p:
                v = rgb555(c)
                sp += bytes([v & 255, v >> 8])
    assert SUP_PALS + len(sp) <= BGC_TAB
    assert not any(fb[SUP_PALS - 0x4000:SUP_PALS - 0x4000 + len(sp)]), 'bank 2: code over SUP_PALS'
    fb[SUP_PALS - 0x4000:SUP_PALS - 0x4000 + len(sp)] = sp
    assert not any(fb[BGC_TAB - 0x4000:BGC_TAB - 0x4000 + len(bgc)]), 'bank 2: code over BGC_TAB'
    fb[BGC_TAB - 0x4000:BGC_TAB - 0x4000 + len(bgc)] = bgc
    reg_banks(banks.pop(RGN_BANK), r.labels['rgn_blob'], lb, hdr_banks, first)
    dm = demo_tab(rom)                               # bank 2 DEMO_TAB: the demos (bgc.s dm_*)
    assert BGC_TAB + len(bgc) <= DEMO_TAB and not any(fb[DEMO_TAB - 0x4000:DEMO_TAB - 0x4000 + len(dm)])
    fb[DEMO_TAB - 0x4000:DEMO_TAB - 0x4000 + len(dm)] = dm
    banks[2] = fb
    banks[LINE_BANK] = sonic.coll_lines(rom)
    assert SPR_BANK + len(sbanks) <= LVL_BANK0
    for k, d in enumerate(sbanks):
        banks[SPR_BANK + k] = d
    assert SPR_BANK + len(sbanks) <= SND_BANK
    for k, d in sbanks_snd.items():
        banks[k] = d
    for k, v in lb.items():
        banks[k] = bytearray(v)
    for k, v in cards5.items():
        d, a = bytes(banks[k]), card_ends()[k]
        assert not any(d[a:]), 'bank %d: code over the Trial Room\'s cards' % k
        banks[k] = bytearray(d[:a].ljust(a, b'\0') + v[a:0x4000])
    for k, d in enumerate(cbanks):
        banks[coll_bank + k] = bytearray(d)
    for k, c in enumerate(chunks):
        banks[ngp_bank + k] = syn_chunk(rom) if c == SYN_AT >> 14 else bytearray(rom.b[c << 14:(c + 1) << 14])
    sup0 = ani_bank + 1 + len(ani_banks)             # Super Sonic's frames' tiles (spr.s: banks 256 +)
    assert sup0 >= 256 and sup0 + len(supbanks) <= SS_BANK0, 'Super Sonic\'s frames: banks %d-' % sup0
    for k, d in enumerate(supbanks):
        banks[sup0 + k] = d
    for k in range(4):                               # (ospr.s coll_find)
        d = bytes(cidx[0x4000 * k:0x4000 * (k + 1)]).rstrip(b'\0')
        old = bytes(banks.get(CIDX_BANK + k, b''))   # (the last one's free end: link.s, duel.s)
        assert set(old[:len(d)]) <= {0, 255}, 'bank %d: code over the sprites\' numbers' % (CIDX_BANK + k)
        banks[CIDX_BANK + k] = bytearray(bytes(d) + old[len(d):])
    for fid in range(supsheet.NEXTRA):               # (the directory's bank numbers: + SPR_BANK + 1 in spr.s)
        d = banks[SPR_BANK]
        d[0x400 + 4 * fid] = (sup0 + d[0x400 + 4 * fid] - SPR_BANK - 1) & 255
    assert not set(banks.get(ani_bank, b'')[:adir]) - {0, 0xFF}, 'data over the scripts\' directory'
    banks[ani_bank] = bytearray(ani_dir[:adir]) + banks.get(ani_bank, b'')[adir:]
    for k, d in enumerate(ani_banks):
        banks[ani_bank + 1 + k] = bytearray(d)
    assert ani_bank + 1 + len(ani_banks) <= SS_BANK0 and max(ssb) < BOSS_BANK0, 'the special stage\'s banks'
    for k, d in ssb.items():
        under(banks, k, d)
    for k, d in mbanks.items():
        n = mtail[k][0]
        assert not n or bytes(banks[k][:n]) == d[:n], 'bank %d: not what movie.build saw' % k
        assert not (set(banks[k][n:len(d)]) if k in banks else set()) - {0, 0xFF}, 'bank %d: the endings over other data' % k
        banks[k] = d + bytes(banks.get(k, b'')[len(d):])
    assert max(ssb) < SS_PJB, 'the special stage\'s banks run into the projection table'
    for k in range(4):                          # (ss2.s ss_proj0, ss.s pj_tl: n x 50 / (300 - d), at most 255, as
        banks[SS_PJB + k] = bytearray(          #   s2m50 / s2sd give it, for d, n < 256: d >> 6 the bank)
            min(n * 50 // (300 - d), 255) for d in range(64 * k, 64 * k + 64) for n in range(256))
    assert max(ssb) < SS_BDB, 'the special stage\'s banks run into the turns\' tables'
    assert SS_BDB + 7 <= SSR_B < SS_PJB and len(srt) + len(srp) <= SSR_LEN
    banks[SSR_B] = bytearray((srt + srp).ljust(SSR_LEN, b'\0')) + banks.get(SSR_B, b'')[SSR_LEN:]
    for j in range(7):
        under(banks, SS_BDB + j, bend_tabs[0x4000 * j:0x4000 * (j + 1)])
    print('the special stage: banks %d-%d, the turns\' tables %d-%d, the projection table %d-%d' % (
        SS_BANK0, max(ssb), SS_BDB, SS_BDB + 6, SS_PJB, SS_PJB + 3))
    print('Sonic: %d sprite frame banks, at most %d sprites a frame; scripts %d bytes' %
          (len(sbanks) - 1, most, len(scripts)))
    n50_cards(banks, hdr_banks, first)
    size = 2
    while size < nxt:
        size *= 2
    data = make_rom(banks, 'SONIC POCKET', 0x1B, size, 0x02, cgb=0xC0)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    open(out, 'wb').write(data)
    n = r.labels['rsram_end'] - r.labels['rsram']                 # the act results' RAM code (res.s RS_RAM: up to
    assert n <= 0x300, 'res.s rsram: %d bytes, over 768' % n      #   $DB00, RS_SLL)
    n = r.labels['rspq_end'] - r.labels['rspq']                   # (res.s RS_PQ: $DCA0 up to RS_RUN)
    assert n <= 0x60, 'res.s rspq: %d bytes, over 96' % n
    open(os.path.splitext(out)[0] + '.sym', 'w').write(r.sym_file() + ''.join(
        '07:%04x %s\n' % (v, k) for k, v in sorted(BOW_LABELS.items(), key=lambda t: t[1])))
    open(os.path.splitext(out)[0] + '.ram', 'w').write(''.join(     # (the RAM labels: tests, gap checks)
        '%04x %s\n' % (a, n) for a, n in sorted((a, n) for n, a in r.labels.items() if n not in r.label_bank)))
    print('wrote %s: %d KB' % (out, len(data) // 1024))


if __name__ == '__main__':
    main()
