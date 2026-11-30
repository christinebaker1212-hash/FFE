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
"""
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
sys.path.insert(0, HERE)
sys.path.insert(0, os.path.join(ROOT, 'tools', 'gb'))
from asm_sm83 import asm, make_rom          # noqa: E402
from rom import Rom, DEFAULT_ROM            # noqa: E402
from convert import Level                   # noqa: E402

LVL_BANK0 = 16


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


def level_banks(rom, index, bank0):
    """{bank: 16 KB} for one level and the info line"""
    L = Level(rom, index).merge().pack_palettes()
    lv = L.lv
    sx, sy = lv['size_x'], lv['size_y']
    cell_keys = sorted(L.cells)
    cell_id = {k: i for i, k in enumerate(cell_keys)}
    pairs, grid = {}, []
    for by in range(sy):
        row = []
        for bx in range(sx):
            p = (L.b1[by][bx], L.b2[by][bx])
            if p not in pairs:
                pairs[p] = len(pairs)
            row.append(pairs[p])
        grid.append(row)
    assert len(cell_keys) <= 2048, 'cells'
    banks = {}
    hdr = bytearray(b'\xff' * 0x4000)
    hdr[0:8] = bytes([sx & 255, sx >> 8, sy & 255, sy >> 8, len(cell_keys) & 255, len(cell_keys) >> 8,
                      len(pairs) & 255, len(pairs) >> 8])
    pals = L.pals + [L.pals[0]] * (8 - len(L.pals))
    for p, pal in enumerate(pals):
        pal = (list(pal) + [pal[0]] * 4)[:4]
        pals[p] = pal
        for k, c in enumerate(pal):
            v = rgb555(c)
            hdr[0x10 + 8 * p + 2 * k:0x12 + 8 * p + 2 * k] = bytes([v & 255, v >> 8])
    for i, k in enumerate(cell_keys):
        hdr[0x100 + i] = L.cell_pal[k]
    b = bank0 + 1                                    # grid banks
    data, off = bytearray(), 0
    gbanks = {}
    for y, row in enumerate(grid):
        rb = b''.join(bytes([v & 255, v >> 8]) for v in row)
        if off + len(rb) > 0x4000:
            gbanks[b] = data
            b, data, off = b + 1, bytearray(), 0
        a = 0x4000 + off
        hdr[0xE00 + 3 * y:0xE03 + 3 * y] = bytes([b, a & 255, a >> 8])
        data += rb
        off += len(rb)
    gbanks[b] = data
    banks.update(gbanks)
    mb_bank = b + 1                                  # merged blocks, 512 a bank
    pl = sorted(pairs, key=pairs.get)
    for m0 in range(0, len(pl), 512):
        d = bytearray()
        for (k1, k2) in pl[m0:m0 + 512]:
            blk1, blk2 = L.block(k1), L.block(k2)
            for r in range(4):
                for c in range(4):
                    ci = cell_id[(blk1[r][c], blk2[r][c])]
                    d += bytes([ci & 255, ci >> 8])
        banks[mb_bank + m0 // 512] = d
    cell_bank = mb_bank + (len(pl) + 511) // 512     # cells, 1024 a bank
    for c0 in range(0, len(cell_keys), 1024):
        d = bytearray()
        for k in cell_keys[c0:c0 + 1024]:
            d += gb_tile(L.gbc_cell(k), pals[L.cell_pal[k]])
        banks[cell_bank + c0 // 1024] = d
    hdr[8] = mb_bank
    hdr[9] = cell_bank
    banks[bank0] = hdr
    last = max(banks)
    info = '%s: %dx%d blocks, %d cells, %d merged blocks, %s, banks %d-%d' % (
        lv['index'], sx, sy, len(cell_keys), len(pairs), L.stats(), bank0, last)
    return banks, info, last + 1


def main():
    a = sys.argv[1:]
    romp = a[a.index('--rom') + 1] if '--rom' in a else DEFAULT_ROM
    out = a[a.index('--out') + 1] if '--out' in a else os.path.join(ROOT, 'build', 'spa.gbc')
    level = int(a[a.index('--level') + 1]) if '--level' in a else 0
    rom = Rom(romp)
    lb, info, nxt = level_banks(rom, level, LVL_BANK0)
    print('level ' + info)
    src = (open(os.path.join(HERE, 'src', 'hw.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'main.s')).read() + '\n' +
           open(os.path.join(HERE, 'src', 'view.s')).read())
    font = bytearray()                               # the game's own 8x8 font (ASCII), as GB tiles
    for i in range(0x20, 0x80):
        px = rom.tile_px(rom.b[0x03F5CA + 16 * i:0x03F5CA + 16 * i + 16])
        lo_hi = bytearray()
        for row in px:
            lo = hi = 0
            for x, v in enumerate(row):
                lo |= (v & 1) << (7 - x)
                hi |= (v >> 1) << (7 - x)
            lo_hi += bytes([lo, hi])
        font += lo_hi
    lv = rom.level(level)                            # the camera's start: Sonic's start x, the
    sx = lv['start_x']                               #   ground below the sky there
    b1 = rom.block_ids(lv, 1)
    gy = 0
    for by in range(lv['size_y']):
        if b1[by][min(sx // 32, lv['size_x'] - 1)]:
            gy = by * 32
            break
    start_x, start_y = max(0, sx - 80), max(0, gy - 56)
    r = asm(src, syms={'LVL_BANK': LVL_BANK0, 'START_X': start_x, 'START_Y': start_y})
    banks = dict(r.banks)
    banks.setdefault(1, bytearray())
    fb = bytearray(banks.get(2, bytearray()))
    fb = fb + bytes(0x4000 - len(fb))
    fb[0x3000:0x3000 + len(font)] = font             # bank 2 $7000: font tiles $20-$7F
    banks[2] = fb
    for k, v in lb.items():
        banks[k] = bytearray(v)
    size = 2
    while size < nxt:
        size *= 2
    data = make_rom(banks, 'SONIC POCKET', 0x1B, size, 0x02, cgb=0xC0)
    os.makedirs(os.path.dirname(out), exist_ok=True)
    open(out, 'wb').write(data)
    open(os.path.splitext(out)[0] + '.sym', 'w').write(r.sym_file())
    print('wrote %s: %d KB' % (out, len(data) // 1024))


if __name__ == '__main__':
    main()
