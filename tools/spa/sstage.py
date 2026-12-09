"""Sonic Pocket Adventure for Game Boy Color: the special stage's tube (special_stage.c SSTube, the tube
scripts and their command table SSTubeCmdTable), made at build time from the owner's ROM.

The NGPC draws the tube with both scroll planes: each step of a tube script (stc00_BGData) loads a
picture's tiles and maps for plane 1 (20 x 19 cells) and, when its map changes, plane 2 (20 x 16; it
keeps the mirroring it was loaded with), mirrored sideways when the script asks. The Game Boy shows one
composed picture instead: every picture the scripts can reach, in each palette state (stc03_ChangePal)
and for each set of stage palettes (SSPalOfs_Main: stages 0, 1, 6 / 2, 3 / 4, 5), composed here into
8 x 8 cells with per-line palettes (screens.Composer.build_hc: the colours of a palette change down the
screen; ss.s writes them in the H-Blanks from a table).

The scripts become a graph of 6-byte instructions (ss.s ss_tube): op, argument, two 16-bit words:
  0 FRAME   n1 = the picture (its number in the stage set's table), n2 = the next instruction (next step)
  1 DIRJUMP arg = the wanted turn: SSNextTubeDir == arg -> n1, else n2 (same step)
  4 CURDIR  arg -> SSCurTubeDir, then n2 (same step)
Jumps and palette changes are followed here (an instruction stands for a place in the script with its
palette state and the plane 2 picture shown: the picture depends on them).

A picture's record (16-aligned, within one bank): ntiles, the count of the palette table's bytes (2),
13 bytes free; the tiles (16 each, from $8800 in the shown VRAM bank); the map (20 x 18 tile numbers,
$80 = the first tile) and attributes (palette, flips; ss.s adds the VRAM bank); the palette table: line
0's palettes (64 bytes), then per line y that loads colours: y, the count of runs, per run the BCPS
index (auto-increment), the count of colours, the colours (RGB555); $FF ends it."""
import hashlib
import os
import struct

import screens
from rom import ROM_BASE

CMD_TAB = 0x3C943A                              # SSTubeCmdTable
TUBE_START = 0x3C9620                           # Tube_Straight1 (SpcStg_Spawn)
PAL_MAIN = 0x3C8DFC                             # SSPalOfs_Main: a palette list per stage
SS_W = 30                                       # an H-Blank's writes (ss.s ss_lyc: table-driven, slower than
                                                #   a screen's program; at most about 4 colours a line)
ROWS = list(range(4, 148))                      # the NGPC's 152 lines: the middle 144


def o(a):
    return a - ROM_BASE


class _Pic:
    """a composed tube picture for build_hc: plane 2 under plane 1 on the backdrop"""

    def __init__(self, rom, fl, t1, m1, p2, lines):
        self.backdrop = lines[48][0]
        self.px = [[self.backdrop] * 160 for _ in range(152)]
        fl2, t2, m2 = p2
        for (ta, ma, base, mir) in ((t2, m2, 32, fl2), (t1, m1, 16, fl)):
            tl = rom.tile_data(o(ta))
            w, h = rom.b[o(ma)], rom.b[o(ma) + 1]
            ents = [rom.u16(o(ma) + 4 + 2 * i) for i in range(w * h)]
            for cy in range(h):
                for cx in range(w):
                    e = ents[cy * w + (w - 1 - cx if mir else cx)]
                    if mir:
                        e ^= 0x8000
                    if (e & 0x1FF) >= len(tl):
                        continue
                    t, pal = tl[e & 0x1FF], lines[base + ((e >> 9) & 15)]
                    for y in range(8):
                        if cy * 8 + y >= 152:
                            break
                        row = t[7 - y if e & 0x4000 else y]
                        for x in range(8):
                            v = row[7 - x if e & 0x8000 else x]
                            if v:
                                self.px[cy * 8 + y][cx * 8 + x] = pal[v - 1]

    def pixel(self, x, y):
        return self.px[y][x]


def stage_lines(rom, table, stage, base=None):
    lines = dict(base or {})
    for d, pid in rom.pal_list(o(rom.u32(o(table) + 4 * stage))):
        lines[d] = rom.palette(pid)
    return lines


def tube_graph(rom):
    """the scripts' graph from Tube_Straight1: instructions (op, arg, n1, n2) and the pictures (fl, t1, m1,
    plane 2 (fl, t2, m2), palette table)"""
    nodes, ins, pics, todo = {}, [], {}, []

    def node(st):
        if st not in nodes:
            nodes[st] = len(ins)
            ins.append(None)
            todo.append(st)
        return nodes[st]
    node((TUBE_START, PAL_MAIN, None))
    while todo:
        st = todo.pop()
        a, ps, p2 = st
        while True:
            c = rom.b[o(a)]
            if c == 2:                              # Jump
                a = rom.u32(o(a) + 2) & 0xFFFFFF
            elif c == 3:                            # ChangePal (the table for the stage's palettes)
                ps = rom.u32(o(a) + 2) & 0xFFFFFF
                a += 6
            else:
                break
        if (a, ps, p2) != st:                       # (followed: this node is the one it leads to)
            n = node((a, ps, p2))
            ins[nodes[st]] = (2, 0, 0, n)
            continue
        if c == 0:                                  # BGData
            fl = rom.b[o(a) + 1] == 1
            t1, t2, m1, m2 = (rom.u32(o(a) + 2 + 4 * k) & 0xFFFFFF for k in range(4))
            if p2 is None or p2[2] != m2:           # (plane 2 loaded only when its map changes)
                p2 = (fl, t2, m2)
            pk = (fl, t1, m1, p2, ps)
            pics.setdefault(pk, len(pics))
            ins[nodes[st]] = (0, 0, pics[pk], node((a + 18, ps, p2)))
        elif c == 1:                                # DirJump
            d = rom.b[o(a) + 1]
            ins[nodes[st]] = (1, d, node((rom.u32(o(a) + 2) & 0xFFFFFF, ps, p2)), node((a + 6, ps, p2)))
        elif c == 4:                                # CurDir
            ins[nodes[st]] = (4, rom.b[o(a) + 1], 0, node((a + 2, ps, p2)))
        else:
            raise ValueError('tube script command %d at %X' % (c, a))
    # the followed nodes (op 2) removed: their users point at where they lead
    def res(n):
        while ins[n][0] == 2:
            n = ins[n][3]
        return n
    keep = [n for n in range(len(ins)) if ins[n][0] != 2]
    new = {n: i for i, n in enumerate(keep)}
    out = []
    for n in keep:
        op, arg, n1, n2 = ins[n]
        out.append((op, arg, new[res(n1)] if op == 1 else n1, new[res(n2)]))
    start = new[res(0)]
    return out, start, sorted(pics, key=pics.get)


def stage_sets(rom):
    """the stages' palette sets: stage -> set, and per set a stage that has it"""
    ptr = [rom.u32(o(PAL_MAIN) + 4 * s) for s in range(8)]
    sets = sorted(set(ptr), key=ptr.index)
    return [sets.index(p) for p in ptr], [ptr.index(p) for p in sets]


def _table(out):
    """build_hc's palettes line by line -> the palette table (line 0's, then the loads)"""
    st = out['state']
    t = bytearray()
    for s in range(8):
        for e in range(4):
            v = screens.rgb555(st[0][s][e] & 0xFFF)
            t += struct.pack('<H', v)
    for y in range(1, 144):
        ch = sorted((4 * s + e, st[y][s][e]) for s in range(8) for e in range(4) if st[y][s][e] != st[y - 1][s][e])
        if not ch:
            continue
        runs = []
        for ad, c in ch:
            if runs and runs[-1][0] + len(runs[-1][1]) == ad:
                runs[-1][1].append(c)
            else:
                runs.append((ad, [c]))
        t += bytes([y, len(runs)])
        for ad, cs in runs:
            t += bytes([0x80 | 2 * ad, len(cs)])
            for c in cs:
                t += struct.pack('<H', screens.rgb555(c & 0xFFF))
    t.append(0xFF)
    return bytes(t)


def pictures(rom):
    """the graph, and per set its pictures' records"""
    ins, start, pics = tube_graph(rom)
    of, rep = stage_sets(rom)
    recs = []
    for st in rep:
        main = stage_lines(rom, PAL_MAIN, st)
        memo, lst = {}, []
        for fl, t1, m1, p2, ps in pics:
            L = main if ps == PAL_MAIN else stage_lines(rom, ps, st, main)
            k = (fl, t1, m1, p2, tuple(sorted((d, tuple(v)) for d, v in L.items())))
            if k not in memo:
                out = screens.Composer.build_hc(_Pic(rom, fl, t1, m1, p2, L), rows=ROWS, W=SS_W)
                assert out['ntiles'] <= 256, 'a tube picture has %d tiles' % out['ntiles']
                mp = out['maps'][0]
                tab = _table(out)
                assert len(tab) <= 512, 'a tube picture\'s palette table: %d bytes' % len(tab)
                rec = bytes([out['ntiles']]) + struct.pack('<H', len(tab)) + bytes(13)
                rec += out['tiles'][:16 * out['ntiles']]   # (map, attributes for VRAM bank 0 / 1: rows of 32, ss.s's
                for part in (mp[:360], bytes(a & 0x67 for a in mp[360:720]), bytes(a & 0x67 | 8 for a in mp[360:720])):
                    rec += b''.join(part[20 * r:20 * r + 20] + bytes(12) for r in range(18))  # DMA from ROM)
                rec += tab
                memo[k] = rec
            lst.append(memo[k])
        recs.append(lst)
    return dict(ins=ins, start=start, of=of, recs=recs)


def cached_pictures(rom, root):
    h = hashlib.sha1()
    for f in ('sstage.py', 'screens.py', 'rom.py'):
        h.update(open(os.path.join(os.path.dirname(__file__), f), 'rb').read())
    h.update(rom.b[:0x1000])
    import pickle
    cdir = os.path.join(root, 'build', 'spa_cache')
    cf = os.path.join(cdir, 'sstage_%s.pkl' % h.hexdigest()[:16])
    if os.path.exists(cf):
        return pickle.load(open(cf, 'rb'))
    v = pictures(rom)
    os.makedirs(cdir, exist_ok=True)
    pickle.dump(v, open(cf, 'wb'))
    return v


SPS = 0x3CAF5E                                  # SpcStagePtrs: each stage's script
SS_ARGS = {0: 1, 1: 1, 2: 1, 3: 3, 4: 1, 5: 3, 6: 1, 7: 3, 8: 3, 9: 1, 10: 0, 11: 3, 12: 0}
SCR_AT = 0x4800                                 # (the scripts' copy in the directory bank)


def stage_scripts(rom):
    """the stages' scripts (DoSpcStgScript; the command table SSCmdTable: 0 Wait n, 1 TubeDir d, 2 Ring a, 3
    RingWait a w16, 4 Bomb a, 5 BombWait, 6 Flower a, 7 FlowerWait, 8 GoTo p24, 9 Checkpoint n, 10 Finish, 11
    GoSub p24, 12 Return; $FF n: the rings needed): their bytes as one copy, the 24-bit pointers made the copy's
    addresses (low, high, 0); and each stage's start in it"""
    starts = [rom.u32(o(SPS) + 4 * s) & 0xFFFFFF for s in range(8)]
    seen, fields, lo, hi = set(), [], 1 << 30, 0
    for p in starts:
        todo = [p]
        while todo:
            a = todo.pop()
            while a not in seen:
                seen.add(a)
                lo = min(lo, a)
                c = rom.b[o(a)]
                if c == 0xFF:
                    hi, a = max(hi, a + 2), a + 2
                    continue
                n = SS_ARGS[c]
                hi = max(hi, a + 1 + n)
                if c in (8, 11):
                    fields.append(a + 1)
                    todo.append(rom.u32(o(a) + 1) & 0xFFFFFF)
                if c in (8, 10, 12):
                    break
                a += 1 + n
    b = bytearray(rom.b[o(lo):o(hi)])
    assert SCR_AT + len(b) <= 0x7000, 'the stage scripts: %d bytes' % len(b)
    for f in fields:
        t = SCR_AT + (rom.u32(o(f)) & 0xFFFFFF) - lo
        b[f - lo:f - lo + 3] = bytes([t & 255, t >> 8, 0])
    return bytes(b), [SCR_AT + p - lo for p in starts]


def pack(d, bank0, rom):
    """the banks from bank0: bank0 = the directory (the graph's instructions at $4000, the stage scripts at
    SCR_AT, then at $7000 the stage -> set table (8), the start instruction (2), at $7010 each stage's script
    start (8 x 2); at $7100 per set the pictures' (bank - 256, address)
    (3 bytes each, a set's 3 x 256 bytes from $7100 + $300 set)); the records after it"""
    ins = d['ins']
    assert len(ins) * 6 <= SCR_AT - 0x4000, 'the tube graph: %d instructions' % len(ins)
    dirb = bytearray(0x4000)
    for i, (op, arg, n1, n2) in enumerate(ins):
        dirb[6 * i:6 * i + 6] = struct.pack('<BBHH', op, arg, n1 if op == 1 else n1, 0x4000 + 6 * n2)
        if op == 1:
            dirb[6 * i + 2:6 * i + 4] = struct.pack('<H', 0x4000 + 6 * n1)
    dirb[0x3000:0x3008] = bytes(d['of'])
    dirb[0x3008:0x300A] = struct.pack('<H', 0x4000 + 6 * d['start'])
    scr, st = stage_scripts(rom)
    dirb[SCR_AT - 0x4000:SCR_AT - 0x4000 + len(scr)] = scr
    dirb[0x3010:0x3020] = b''.join(struct.pack('<H', a) for a in st)
    banks = {bank0: dirb}
    bk, pos, placed = bank0 + 1, 0, {}
    for si, lst in enumerate(d['recs']):
        assert len(lst) <= 256
        for pi, rec in enumerate(lst):
            if rec not in placed:
                if pos + len(rec) > 0x4000:
                    bk, pos = bk + 1, 0
                banks.setdefault(bk, bytearray(0x4000))[pos:pos + len(rec)] = rec
                placed[rec] = (bk, 0x4000 + pos)
                pos = (pos + len(rec) + 15) & ~15
            b, a = placed[rec]
            dirb[0x3100 + 0x300 * si + 3 * pi:0x3100 + 0x300 * si + 3 * pi + 3] = bytes([b - 256, a & 255, a >> 8])
    return banks
