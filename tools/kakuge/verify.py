#!/usr/bin/env python3
"""Check a built Kakuge Yarou image and render its text the way the game will.

    python3 tools/kakuge/verify.py BUILT.bin BIOS.bin OUT.png

1. Every script string: all code and data references in the new EXE resolve
   to an address that holds exactly the expected bytes.
2. The patched renderer, message box and story box run in a CPU emulator
   (unicorn) with the BIOS mapped for the kanji font; every string is drawn
   and the results are put on a contact sheet (OUT.png).
"""
import os
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asm_render  # noqa: E402
import asm_entry  # noqa: E402
import asm_moves  # noqa: E402
import build  # noqa: E402
import disc  # noqa: E402
import mips  # noqa: E402

B = 0x80010000


# Krom2RawAdd's table for the non-kanji block: (first code, offset into font)
KROM_8140 = [
    (0x8140, 0x0000), (0x8180, 0x0762), (0x81ad, 0x0cc6), (0x81b8, 0x0ca8),
    (0x81c0, 0x0f00), (0x81c8, 0x0d98), (0x81cf, 0x10c2), (0x81da, 0x0e6a),
    (0x81e9, 0x13ce), (0x81f0, 0x102c), (0x81f8, 0x1590), (0x81fc, 0x111c),
    (0x81fd, 0x1626), (0x824f, 0x113a), (0x8259, 0x20ee), (0x8260, 0x1266),
    (0x827a, 0x24cc), (0x8281, 0x1572), (0x829b, 0x28aa), (0x829f, 0x187e),
    (0x82f2, 0x32dc), (0x8340, 0x2238), (0x837f, 0x4362), (0x8380, 0x299a),
    (0x8397, 0x4632), (0x839f, 0x2c4c), (0x83b7, 0x49f2), (0x83bf, 0x2f1c),
    (0x83d7, 0x4db2), (0x8440, 0x31ec), (0x8461, 0x5dde), (0x8470, 0x35ca),
    (0x847f, 0x6162), (0x8480, 0x378c), (0x8492, 0x639c), (0x849f, 0x39a8),
]


class Emu:
    def __init__(self, exe, bios):
        from unicorn import Uc, UC_ARCH_MIPS, UC_MODE_MIPS32, UC_MODE_LITTLE_ENDIAN, UC_HOOK_CODE
        from unicorn import mips_const as M
        self.M = M
        mu = Uc(UC_ARCH_MIPS, UC_MODE_MIPS32 + UC_MODE_LITTLE_ENDIAN)
        mu.mem_map(0, 0x200000)
        mu.mem_map(0x1FC00000, 0x80000)
        mu.mem_write(0x1FC00000, bios[:0x80000])
        mu.mem_write(B & 0x1FFFFFFF, bytes(exe[0x800:]))
        self.mu = mu
        self.ret = 0x801F0000
        self.loads = []
        self.lines = []

        def hook(uc, addr, size, ud):
            if addr == 0x8005BB08:      # LoadImage(rect, buf): capture
                r = struct.unpack('<4h', uc.mem_read(uc.reg_read(M.UC_MIPS_REG_A0) & 0x1FFFFFFF, 8))
                buf = bytes(uc.mem_read(uc.reg_read(M.UC_MIPS_REG_A1) & 0x1FFFFFFF, 0x880))
                self.loads.append((r, buf))
                uc.reg_write(M.UC_MIPS_REG_PC, uc.reg_read(M.UC_MIPS_REG_RA))
        mu.hook_add(UC_HOOK_CODE, hook, begin=0x8005BB08, end=0x8005BB08)

        def krom(uc, addr, size, ud):   # Krom2RawAdd (BIOS B0h:51h) for 8140h-84BEh
            c = uc.reg_read(M.UC_MIPS_REG_A0) & 0xffff
            v = 0xFFFFFFFF
            if 0x8140 <= c <= 0x84BE:
                base, off = [t for t in KROM_8140 if t[0] <= c][-1]
                v = 0xBFC66000 + (c - base) * 0x1E + off
            uc.reg_write(M.UC_MIPS_REG_V0, v)
            uc.reg_write(M.UC_MIPS_REG_PC, uc.reg_read(M.UC_MIPS_REG_RA))
        mu.hook_add(UC_HOOK_CODE, krom, begin=0x8005C0B0, end=0x8005C0B0)

    def _rd(self, a, n):
        return bytes(self.mu.mem_read(a & 0x1FFFFFFF, n))

    def call(self, pc, *args):
        M = self.M
        mu = self.mu
        mu.mem_write(self.ret & 0x1FFFFFFF, b'\0' * 8)
        mu.reg_write(M.UC_MIPS_REG_SP, 0x801FF000)
        mu.reg_write(M.UC_MIPS_REG_GP, 0x80069D80)
        mu.reg_write(M.UC_MIPS_REG_RA, self.ret)
        for r, v in zip((M.UC_MIPS_REG_A0, M.UC_MIPS_REG_A1, M.UC_MIPS_REG_A2, M.UC_MIPS_REG_A3), args):
            mu.reg_write(r, v)
        self.loads = []
        # unicorn maps kseg0 to physical for us only through the low mapping
        mu.emu_start(pc, self.ret, count=20_000_000)
        return mu.reg_read(M.UC_MIPS_REG_V0)

    def put(self, a, data):
        self.mu.mem_write(a & 0x1FFFFFFF, data)


def to_img(buf, w=256):
    from PIL import Image
    im = Image.new('RGB', (w, 16), (40, 40, 90))
    px = im.load()
    for y in range(16):
        for x in range(w):
            b = buf[y * 128 + x // 2]
            n = (b >> 4) if x & 1 else (b & 15)
            if n == 1:
                px[x, y] = (255, 255, 255)
            elif n:           # anything else is a fault (the game shows it as a blob)
                px[x, y] = (255, 0, 255)
            elif n == 2:
                px[x, y] = (0, 0, 0)
    return im


REWRITTEN = [asm_moves.SETUP, asm_moves.HANDLER, asm_moves.DISPLAY, asm_moves.SPRITES] + asm_entry.REPLACED


def main(built, bios, out):
    img = open(built, 'rb').read()
    D = disc.Disc(img)
    exe = D.read_file('SLPS_025.95')
    S = build.load_strings()
    # reference check needs the original analysis (where the refs are)
    orig = build.Exe(exe)  # placeholder for word access on the new EXE
    W = mips.words(exe[0x800:])
    errors = 0
    code = {}
    for i, t, _ in mips.find_code_refs(W, 0x80010000, 0x80018000) + mips.find_code_refs(W, 0x80060000, 0x8006A100):
        code.setdefault(B + i * 4, t)
    # rebuild expected bytes/placement the same way the builder did
    src = os.environ.get('KAKUGE_ORIG')
    if not src:
        sys.exit('set KAKUGE_ORIG to the original image (for reference positions)')
    Do = disc.Disc(open(src, 'rb').read())
    eo = build.Exe(Do.read_file('SLPS_025.95'))
    probs = []
    build.prepare(eo, S, probs)
    for s in S:
        for pc in s.code:
            if any(a <= pc < b for a, b in REWRITTEN):
                continue        # code replaced by asm_moves / asm_entry
            if pc in build.EXTRA_CODE_REFS.get(s.addr, []):
                t = (0x80010000 + struct.unpack_from('<h', exe, pc - B + 0x800)[0]) & 0xffffffff
            else:
                t = code.get(pc)
            got = orig.get(t, len(s.bytes) + 1) if t else None
            if got != s.bytes + b'\0':
                print('BAD code ref', s.group, s.id, hex(pc), hex(t or 0), got)
                errors += 1
        for wa in s.data:
            t = orig.w32(wa)
            if orig.get(t, len(s.bytes) + 1) != s.bytes + b'\0':
                print('BAD data ref', s.group, s.id, hex(wa), hex(t))
                errors += 1
    print('reference check:', 'OK' if not errors else '%d errors' % errors)

    # render everything
    from PIL import Image, ImageDraw
    emu = Emu(exe, open(bios, 'rb').read())
    tiles = []
    STR = 0x80180000
    for s in S:
        if s.mode[0] == 'box':
            # through the real 3-line routine
            emu.put(STR, s.bytes.replace(b'%s', b'Creator Name 15') + b'\0')
            emu.call(build.MSG, STR)
            ims = [to_img(buf) for _, buf in emu.loads]
        else:
            t = s.bytes
            t = t.replace(b'%10s', b'%s')
            t = t.replace(b'%s', b'Jab').replace(b'%d', b'99')
            emu.put(STR, t + b'\0')
            emu.call(asm_render.ORIG, STR, 0x380, 0, 0x20)
            ims = [to_img(buf) for _, buf in emu.loads]
        for _, buf in emu.loads:
            if any((b & 15) > 2 or (b >> 4) > 2 for b in buf):
                print('BAD pixels (colour > 2)', s.group, s.id)
                errors += 1
        tiles.append(('%s %d' % (s.group, s.id), s.mode, ims))
    rows = sum(max(1, len(t[2])) for t in tiles)
    cols = 3
    per = (rows + cols - 1) // cols + 4
    sheet = Image.new('RGB', (cols * 400, per * 17), (20, 20, 20))
    dr = ImageDraw.Draw(sheet)
    x = y = 0
    for name, mode, ims in tiles:
        if y + len(ims) > per:
            x += 1
            y = 0
        dr.text((x * 400 + 2, y * 17 + 3), name, fill=(200, 200, 120))
        for k, im in enumerate(ims):
            sheet.paste(im, (x * 400 + 120, (y + k) * 17))
            if mode[0] != 'box':
                lim = mode[1]
                dr.line((x * 400 + 120 + lim, (y + k) * 17, x * 400 + 120 + lim, (y + k) * 17 + 15), fill=(255, 0, 0))
        y += max(1, len(ims))
    sheet.save(out)
    print('wrote', out)
    return errors


if __name__ == '__main__':
    if len(sys.argv) < 4:
        sys.exit(__doc__)
    sys.exit(1 if main(*sys.argv[1:4]) else 0)
