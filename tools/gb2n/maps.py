"""FF2's field maps from the user's ROM (build time; formats from the everything8215/ff2 disassembly):
normal maps (00/A000 properties, 00/B200 tilemap ids -> banks 4 / 5 RLE tilemaps of 16 x 16 blocks of
32 x 32 pixels, 00/8700-8A80 block / metatile / attribute tables, 00/8B00 tile properties, bank 3
tile graphics put together as 0F/E528 does, 00/8E00 palettes) and the world map (01/8000 row
pointers, 00/8000-83FF tables, 02/8000 graphics). Nothing here holds game data: everything comes
from the ROM given.

usage: python3 tools/gb2n/maps.py NES MAP OUT.png     (MAP: a map id, or 'world')"""
import os, sys, re
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)

HDR, BANK = 16, 0x4000


class Rom:
    def __init__(self, path):
        self.d = open(path, 'rb').read()

    def bank(self, n):
        return self.d[HDR + n * BANK:HDR + (n + 1) * BANK]


def nes_rgb():
    t = open(os.path.join(HERE, '..', 'gb', 'build.py')).read()
    m = re.search(r'NES_RGB = \[(.*?)\]', t, re.S)
    return [int(v, 16) for v in re.findall(r'0x[0-9A-Fa-f]+', m.group(1))]


def rle(data, o, n):
    """0F/D39F: bytes < $80 as they are; $80 | v, count: a run; $FF ends"""
    out = bytearray()
    while len(out) < n:
        b = data[o]
        if b == 0xFF: break
        if b & 0x80:
            v, c = b & 0x7F, data[o + 1]
            out += bytes([v]) * (c if c else 256)
            o += 2
        else:
            out.append(b); o += 1
    return bytes(out[:n])


def props(rom, m):
    return rom.bank(0)[0x2000 + 16 * m:0x2010 + 16 * m]


def tileset(rom, m):
    return rom.bank(0)[0x3300 + m]


def tilemap(rom, m):
    """the 16 x 16 block grid (00/B200 -> bank 4 / 5 pointer table $8000)"""
    tid = rom.bank(0)[0x3200 + m]
    bk = rom.bank(4 + (tid >> 7))
    i = (tid & 0x7F) * 2
    p = bk[i] | bk[i + 1] << 8
    return rle(bk, p - 0x8000, 256)


def tables(rom, m):
    """metatile corners (128 x 4), block corners (128 x 4), metatile attributes (128), tile properties"""
    b0 = rom.bank(0)
    inter = tileset(rom, m) & 1
    mt = [[0] * 4 for _ in range(128)]
    bl = [[0] * 4 for _ in range(128)]
    at = [0] * 128
    base16 = 0x0500 if inter else 0x0400
    base32 = 0x0800 if inter else 0x0700
    baseat = 0x0A40 if inter else 0x0A00
    for x in range(64):
        for k in range(4):
            mt[x][k] = b0[base16 + 0x40 * k + x]
            mt[64 + x][k] = b0[0x0600 + 0x40 * k + x]
            bl[x][k] = b0[base32 + 0x40 * k + x]
            bl[64 + x][k] = b0[0x0900 + 0x40 * k + x]
        at[x] = b0[baseat + x]
        at[64 + x] = b0[0x0A80 + x]
    return mt, bl, at, bytes(b0[0x0B00:0x0C00])


def metamap(rom, m):
    """32 x 32 metatile ids (0D/9D52's expansion of the block grid)"""
    mt, bl, at, tp = tables(rom, m)
    g = tilemap(rom, m)
    out = [[0] * 32 for _ in range(32)]
    for k, b in enumerate(g):
        bx, by = (k % 16) * 2, (k // 16) * 2
        out[by][bx], out[by][bx + 1], out[by + 1][bx], out[by + 1][bx + 1] = bl[b]
    return out


def bg_chr(rom, m):
    """the map's 256 background tiles (16 bytes each, NES format) as 0F/E528 loads them"""
    b0, b3, b9, fix = rom.bank(0), rom.bank(3), rom.bank(9), rom.bank(31)
    t = tileset(rom, m)
    chr_ = bytearray(0x1000)
    fill = 0x1EC0 + (b0[0x3000 + m] & 0xE0)
    chr_[0x0000:0x0020] = b3[fill:fill + 0x20]
    com = 0x0240 if t & 1 else 0x0000
    chr_[0x0020:0x0260] = b3[com:com + 0x240]
    sm = fix[0x25F8 + ((t >> 1) & 0x0F)] * 16 + 0x0480
    chr_[0x0260:0x0320] = b3[sm:sm + 0xC0]
    lg = fix[0x2602 + (t >> 5)] * 16 + 0x0C00
    chr_[0x0320:0x06E0] = b3[lg:lg + 0x3C0]
    chr_[0x06E0:0x0700] = b9[0x0A00:0x0A20]
    chr_[0x0700:0x1000] = b9[0x0A20:0x0A20 + 0x900]
    return bytes(chr_)


def palettes(rom, m):
    """BG palettes 0-3 as NES colour indices (00/9CC3: the generic map palette, then the map's)"""
    b0 = rom.bank(0)
    pal = list(b0[0x0380:0x03A0])
    p = props(rom, m)
    for y, x in ((1, 1), (2, 5), (3, 9)):
        c = p[y]
        pal[x], pal[x + 1], pal[x + 2] = b0[0x0E00 + c], b0[0x0E80 + c], b0[0x0F00 + c]
    pal[0x0D], pal[0x0E], pal[0x0F] = 0x00, 0x02, 0x30
    return pal


def render(rom, m, path):
    from PIL import Image
    nr = nes_rgb()
    mt, bl, at, tp = tables(rom, m)
    mm = metamap(rom, m)
    chr_ = bg_chr(rom, m)
    pal = palettes(rom, m)
    im = Image.new('RGB', (512, 512))
    px = im.load()
    for my in range(32):
        for mx in range(32):
            mid = mm[my][mx]
            pa = at[mid] & 3
            for k in range(4):
                t = mt[mid][k]
                d = chr_[16 * t:16 * t + 16]
                ox, oy = mx * 16 + (k & 1) * 8, my * 16 + (k >> 1) * 8
                for r in range(8):
                    for c in range(8):
                        v = ((d[r] >> (7 - c)) & 1) | (((d[8 + r] >> (7 - c)) & 1) << 1)
                        ci = pal[4 * pa + v] if v else pal[0]
                        rgb = nr[ci & 0x3F]
                        px[ox + c, oy + r] = ((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255)
    im.save(path)


def world_rows(rom):
    """the world map's 256 rows of 256 metatiles (01/8000 row pointers, RLE)"""
    b1 = rom.bank(1)
    rows = []
    for y in range(256):
        p = b1[2 * y] | b1[2 * y + 1] << 8
        rows.append(rle(b1, p - 0x8000, 256))
    return rows


def world_tables(rom):
    """00/9CA5: tile properties ($8000), metatile corners ($8100-$82FF), attributes ($8300)"""
    b0 = rom.bank(0)
    mt = [[b0[0x0100 + 0x80 * k + x] for k in range(4)] for x in range(128)]
    at = list(b0[0x0300:0x0380])
    return mt, at, bytes(b0[0x0000:0x0100])


def render_world(rom, path, x0=0, y0=0, n=256):
    from PIL import Image
    nr = nes_rgb()
    mt, at, tp = world_tables(rom)
    rows = world_rows(rom)
    chr_ = rom.bank(2)[0:0x1000]
    pal = list(rom.bank(0)[0x0380:0x03A0])
    im = Image.new('RGB', (16 * n, 16 * n))
    px = im.load()
    for my in range(n):
        for mx in range(n):
            mid = rows[(y0 + my) & 255][(x0 + mx) & 255] & 0x7F
            pa = at[mid] & 3
            for k in range(4):
                t = mt[mid][k]
                d = chr_[16 * t:16 * t + 16]
                ox, oy = mx * 16 + (k & 1) * 8, my * 16 + (k >> 1) * 8
                for r in range(8):
                    for c in range(8):
                        v = ((d[r] >> (7 - c)) & 1) | (((d[8 + r] >> (7 - c)) & 1) << 1)
                        ci = pal[4 * pa + v] if v else pal[0]
                        rgb = nr[ci & 0x3F]
                        px[ox + c, oy + r] = ((rgb >> 16) & 255, (rgb >> 8) & 255, rgb & 255)
    im.save(path)


if __name__ == '__main__':
    rom = Rom(sys.argv[1])
    if sys.argv[2] == 'world':
        render_world(rom, sys.argv[3], *[int(v) for v in sys.argv[4:7]])
    else:
        render(rom, int(sys.argv[2], 0), sys.argv[3])
