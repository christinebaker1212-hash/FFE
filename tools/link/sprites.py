"""The three games' battle sprites, read from the user's Japanese ROMs (nothing kept in the repo).

    python3 tools/link/sprites.py [ROMDIR] [OUTDIR]     contact sheets of every set and pose

Where each game keeps them (the readers the native ports already use):
- FF1 (first half of FF I・II): class c's 32 tiles at bank 9 $9000 + $200 c; the pose table (8 x 4
  bytes: each row's first tile, two tiles a row) found through DrawCharacter's operand in bank 12 (tools/gbn/battle.py obj_bank); the four
  battle sprite palettes and the class -> palette list found by their bytes in the fixed bank
  (tools/gbn/ui.py gfx_bank).
- FF2 (second half): character id's 32 tiles at bank 9 $9E00 + $200 id; the pose table at
  0B/9288 (6 tiles a pose); the palette bit per id at 0B/925A (sprite palette $7E + bit, colours
  from 00/9700, 9780, 9800) (tools/gb2n/btldata.py, src/btl2.s).
- FF3: the battle characters at 16 KB bank $14, 42 tiles a job; poses from the frame table 32/972E;
  palette id 2E/9E4A by member for job 0, 2E/9E4E by job; colours 2E/8C00 + 3 ((id + $FC) & $FF)
  (tools/gb3n/build.py ul_masks, src/ui.s u_mpal).
Pose numbering and tile order inside a pose are checked by eye on the contact sheets.
"""
import hashlib, os, re, sys
from PIL import Image

SHA = {'ff12': '4b22c2c88fc71eacf270ea51ef218944bb4c536a',
       'ff3': 'c4443fc24625e3c2bb859525eb44b6b3a80e7c35'}
FILES = {'ff12': 'Final Fantasy I, II (Japan).nes', 'ff3': 'Final Fantasy III (Japan).nes'}

# the 2C02's colours (a common approximation; not game data)
NES = [0x666666, 0x002A88, 0x1412A7, 0x3B00A4, 0x5C007E, 0x6E0040, 0x6C0600, 0x561D00,
       0x333500, 0x0B4800, 0x005200, 0x004F08, 0x00404D, 0x000000, 0x000000, 0x000000,
       0xADADAD, 0x155FD9, 0x4240FF, 0x7527FE, 0xA01ACC, 0xB71E7B, 0xB53120, 0x994E00,
       0x6B6D00, 0x388700, 0x0C9300, 0x008F32, 0x007C8D, 0x000000, 0x000000, 0x000000,
       0xFFFEFF, 0x64B0FF, 0x9290FF, 0xC676FF, 0xF36AFF, 0xFE6ECC, 0xFE8170, 0xEA9E22,
       0xBCBE00, 0x88D800, 0x5CE430, 0x45E082, 0x48CDDE, 0x4F4F4F, 0x000000, 0x000000,
       0xFFFEFF, 0xC0DFFF, 0xD3D2FF, 0xE8C8FF, 0xFBC2FF, 0xFEC4EA, 0xFECCC5, 0xF7D8A5,
       0xE4E594, 0xCFEF96, 0xBDF4AB, 0xB3F3CC, 0xB5EBF2, 0xB8B8B8, 0x000000, 0x000000]


def rgb(c):
    v = NES[c & 0x3F]
    return (v >> 16, (v >> 8) & 0xFF, v & 0xFF)


def tile_px(t16):
    """NES 2bpp tile -> 8 rows of 8 colour indices"""
    return [[((t16[y] >> (7 - x)) & 1) | (((t16[8 + y] >> (7 - x)) & 1) << 1) for x in range(8)]
            for y in range(8)]


class Roms:
    """both Japanese ROMs, checked by SHA-1; None when they are not in ROMDIR"""
    def __init__(self, romdir='roms'):
        self.ok = False
        p12, p3 = (os.path.join(romdir, FILES[k]) for k in ('ff12', 'ff3'))
        if not (os.path.exists(p12) and os.path.exists(p3)):
            return
        d12, d3 = open(p12, 'rb').read(), open(p3, 'rb').read()
        for k, d in (('ff12', d12), ('ff3', d3)):
            if hashlib.sha1(d).hexdigest() != SHA[k]:
                raise SystemExit('%s: SHA-1 does not match README.md' % FILES[k])
        prg = d12[16:16 + d12[4] * 0x4000]
        self.ff1, self.ff2 = prg[:0x40000], prg[0x40000:0x80000]
        self.ff3 = d3[16:16 + d3[4] * 0x4000]
        self.ok = True
        self._ff1_tables()

    # FF1 / FF2: 16 KB banks, CPU $8000-$BFFF; the fixed bank is bank 15
    @staticmethod
    def rd16(prg, bank, addr, n):
        o = bank * 0x4000 + (addr & 0x3FFF)
        return prg[o:o + n]

    # FF3: 8 KB banks
    def rd3(self, bank, addr, n):
        o = bank * 0x2000 + (addr & 0x1FFF)
        return self.ff3[o:o + n]

    def _ff1_tables(self):
        fix = self.ff1[15 * 0x4000:]
        pi = fix.find(bytes([0x0F, 0x28, 0x18, 0x21, 0x0F, 0x16, 0x30, 0x36]))
        ci = fix.find(bytes([0x01, 0x00, 0x00, 0x01, 0x01, 0x00, 0x01, 0x01, 0x00, 0x01, 0x01, 0x00]))
        assert pi >= 0 and ci >= 0, 'FF1 battle sprite palettes not found'
        self.ff1_pals = [list(fix[pi + 4 * p:pi + 4 * p + 4]) for p in range(4)]
        self.ff1_clspal = list(fix[ci:ci + 12])
        b12 = self.ff1[12 * 0x4000:13 * 0x4000]
        m = [m for m in re.finditer(rb'\xB9..\x18\x7D(..)\x8D', b12, re.S) if m.group(1)[1] >= 0x80]
        assert len(m) == 1, 'FF1 pose table not found'
        a = int.from_bytes(m[0].group(1), 'little') - 0x8000
        # 8 poses x 4 bytes: the first tile of each of the three rows (two tiles a row), then 0
        self.ff1_poses = [[t + k for t in b12[a + 4 * p:a + 4 * p + 3] for k in (0, 1)] for p in range(8)]

    # ---- sets: (tiles as 16-byte strings, palette as 4 RGB, pose list of 6 tile numbers) ----
    def ff1_set(self, cls):
        tiles = self.rd16(self.ff1, 9, 0x9000 + 0x200 * cls, 0x200)
        pal = [rgb(c) for c in self.ff1_pals[self.ff1_clspal[cls]]]
        return [tiles[16 * t:16 * t + 16] for t in range(32)], pal, self.ff1_poses

    def ff2_set(self, cid):
        tiles = self.rd16(self.ff2, 9, 0x9E00 + 0x200 * cid, 0x200)
        bits = self.rd16(self.ff2, 11, 0x925A, 2)
        bit = (bits[cid >> 3] >> (cid & 7)) & 1
        p = 0x7E + bit
        b0 = lambda a: self.rd16(self.ff2, 0, a, 0x80)
        pal = [rgb(0x0F)] + [rgb(b0(a)[p]) for a in (0x9700, 0x9780, 0x9800)]
        poses = [list(self.rd16(self.ff2, 11, 0x9288 + 6 * k, 6)) for k in range(8)]
        return [tiles[16 * t:16 * t + 16] for t in range(32)], pal, poses

    def ff3_set(self, job, member=0):
        base = 0x14 * 0x4000 + job * 42 * 16
        tiles = [self.ff3[base + 16 * t:base + 16 * t + 16] for t in range(42)]
        pid = self.rd3(0x2E, 0x9E4A + member, 1)[0] if job == 0 else self.rd3(0x2E, 0x9E4E + job, 1)[0]
        cols = self.rd3(0x2E, 0x8C00 + 3 * ((pid + 0xFC) & 0xFF), 3)
        pal = [rgb(0x0F)] + [rgb(c) for c in cols]
        # the frame table 32/972E (6 tiles a frame, src/btlgfx.s): below $80 a tile of the job's set,
        # $B9 and up the swing / arms-up tiles the game loads from the set's tiles 14 and up
        fr = self.rd3(0x32, 0x972E, 6 * 9)
        rel = lambda t: t - 0xB9 + 14 if t >= 0xB9 else t
        poses = [[rel(t) for t in fr[6 * f:6 * f + 6]] for f in (2, 1, 5, 6, 4, 8, 3)]
        # 0 stand, 1 step, 2 wind-up, 3 swing, 4 arms up, 5 facing front, 6 kneel
        return tiles, pal, poses

    def picture(self, game, ident, pose=0, member=0, order='rows', flip=False):
        """16 x 24 RGBA image of one pose; order 'rows' = UL UR ML MR LL LR, 'cols' = UL ML LL UR MR LR"""
        tiles, pal, poses = {1: lambda: self.ff1_set(ident), 2: lambda: self.ff2_set(ident),
                             3: lambda: self.ff3_set(ident, member)}[game]()
        ids = poses[pose % len(poses)]
        img = Image.new('RGBA', (16, 24), (0, 0, 0, 0))
        for k, t in enumerate(ids):
            cx, cy = (k % 2, k // 2) if order == 'rows' else (k // 3, k % 3)
            src = tiles[t % len(tiles)] if game != 2 else tiles[t % 32]
            for y, row in enumerate(tile_px(src)):
                for x, v in enumerate(row):
                    if v:
                        img.putpixel((cx * 8 + x, cy * 8 + y), pal[v] + (255,))
        return img.transpose(Image.FLIP_LEFT_RIGHT) if flip else img


def sheet_raw(tiles, pal, cols=8):
    """every tile of a set in a grid (to read the pose layout by eye)"""
    n = len(tiles); rows = (n + cols - 1) // cols
    img = Image.new('RGB', (cols * 9, rows * 9), (40, 40, 60))
    for i, t in enumerate(tiles):
        for y, row in enumerate(tile_px(t)):
            for x, v in enumerate(row):
                img.putpixel(((i % cols) * 9 + x, (i // cols) * 9 + y), pal[v] if v else (40, 40, 60))
    return img


def main():
    romdir = sys.argv[1] if len(sys.argv) > 1 else 'roms'
    out = sys.argv[2] if len(sys.argv) > 2 else 'build/link-sprites'
    R = Roms(romdir)
    if not R.ok:
        raise SystemExit('ROMs not found in %s/ (%s, %s)' % (romdir, FILES['ff12'], FILES['ff3']))
    os.makedirs(out, exist_ok=True)
    for game, n, fn in ((1, 12, R.ff1_set), (2, 16, R.ff2_set), (3, 24, R.ff3_set)):
        raws, posed = [], []
        for i in range(n):
            tiles, pal, poses = fn(i)
            raws.append(sheet_raw(tiles, pal))
            for order in ('rows', 'cols'):
                row = Image.new('RGBA', (len(poses) * 20, 26), (40, 40, 60, 255))
                for p in range(len(poses)):
                    im = R.picture(game, i, p, order=order)
                    row.paste(im, (p * 20 + 2, 1), im)
                posed.append(row)
        W = max(im.width for im in raws)
        S = Image.new('RGB', (W, sum(im.height + 4 for im in raws)), (0, 0, 0))
        y = 0
        for im in raws:
            S.paste(im, (0, y)); y += im.height + 4
        S.resize((S.width * 3, S.height * 3), Image.NEAREST).save(os.path.join(out, 'ff%d_tiles.png' % game))
        W = max(im.width for im in posed)
        S = Image.new('RGBA', (W, 28 * len(posed)), (0, 0, 0, 255))
        for k, im in enumerate(posed):
            S.paste(im, (0, 28 * k))
        S.resize((S.width * 3, S.height * 3), Image.NEAREST).save(os.path.join(out, 'ff%d_poses.png' % game))
    print('contact sheets ->', out)


if __name__ == '__main__':
    main()
