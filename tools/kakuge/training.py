#!/usr/bin/env python3
"""Turbo option and Training mode: loader, patches and compiled code.

training.c is compiled for the PlayStation's MIPS I processor with

    python3 tools/kakuge/training.py compile      (needs gcc-mipsel-linux-gnu)

which writes training.bin (the code and data as they sit in RAM at BASE) and
training.json (the addresses of the hooks). Both are kept in the repository, so
build.py does not need a compiler.

RAM 0x800BCD30-0x800BEFFF lies between the game's last variable and its first
loading buffer and is never used. The code cannot be stored there in the EXE
(the file ends at 0x8006A800), so it is stored in pieces in space that is free
inside the EXE and a small loader, run before anything else, puts it together.
"""
import json
import os
import struct
import subprocess
import sys

import asm_moves
import asm_render

HERE = os.path.dirname(os.path.abspath(__file__))
BASE = 0x800BCD40
LIMIT = 0x800BF000
ENTRY = 0x80056A60
# free in the file: the library's interrupt stack (all zero, cleared again by
# the loader) and the variables that start-up code clears after the loader ran
STACK = (0x80063F94, 0x80064F80)
BSS = (0x8006A0F0, 0x8006A800)

GAME = dict(
    g_pads=0x8001698C, g_history=0x80016D8C, g_object=0x8002464C, g_collide=0x80028180,
    g_drawall=0x8002439C, g_sprite=0x80057A90, g_box=0x80056E00, g_sound=0x80017AD0,
    g_rand=0x8004B3A0, g_setaction=0x80029368, g_text=asm_render.ORIG, g_loadimage=0x8005BB08,
    g_applysound=0x80046464)
VARS = dict(
    FRAME=0x8006A118,
    HIST_I=0x8006A100,
    OBJ_I=0x8006A198,
    OBJ_P=0x8006A180,
    PRESSED=0x8006A110,
    REPEAT=0x8006A1A0,
    PAD1=0x8006A18C,
    PAD2=0x8006A190,
    PRESS1=0x8006A15C,
    PRESS2=0x8006A160,
    REP1=0x8006A1AC,
    REP2=0x8006A1B4,
    PAUSED=0x80069DB8,
    PHASE=0x80069D8C,
    LIVE=0x80069DBC,
    FREEZE=0x80069D94,
    DEMO=0x80069DAC,
    TIMER=0x80069D98,
    KIND=0x80069D90,
    MENU_SEL=0x80069E78,
    MODE=0x8006A11C,
    CPU2=0x8006A864,
    DRAWBUF=0x8006A0FC,
    CAM_X=0x8006A124,
    CAM_Y=0x8006A128,
)
GP = 0x80069D80                         # the game's global pointer
DATA = (0x800635DC, 0x80063A14)         # table freed by asm_entry: the variables


# tails of the routines asm_moves.py replaced: used in place
TAIL = asm_moves.TAIL
TAILS = dict(icons=asm_moves.SPRITES[1] - TAIL, rodata=asm_moves.SETUP[1] - TAIL,
             text1=asm_moves.HANDLER[1] - TAIL, text2=asm_moves.DISPLAY[1] - TAIL)


# --------------------------------------------------------------------------
def icons():
    """13 icons of 11x11 in one 144x11 4-bpp strip (8 directions from up
    clockwise, neutral, and the buttons 1, 2, 3, SP) and their palette."""
    import math
    W = 144
    px = [[0] * W for _ in range(11)]
    arrow = {(x, y) for y in range(5) for x in range(5 - y, 6 + y)}
    arrow = {(x, y + 1) for x, y in arrow if 1 <= x <= 9} | {(x, y) for x in (4, 5, 6) for y in range(6, 10)}
    diag = {(x, y) for y in range(1, 8) for x in range(3 + y - 1, 10)} & \
           {(x, y) for x in range(11) for y in range(11)}
    diag |= {(x, y) for x in range(1, 9) for y in range(2, 10) if abs((x - 1) - (9 - y)) <= 1}
    shapes = [None] * 9

    def rot(s):             # quarter turn clockwise
        return {(10 - y, x) for x, y in s}
    a, d = arrow, diag
    for q in range(4):
        shapes[2 * q], shapes[2 * q + 1] = a, d
        a, d = rot(a), rot(d)
    shapes[8] = {(x, y) for x in range(3, 8) for y in range(3, 8) if abs(x - 5) + abs(y - 5) < 4}
    for k, s in enumerate(shapes):
        for x, y in s:
            for i in (-1, 0, 1):
                for j in (-1, 0, 1):
                    if 0 <= x + i < 11 and 0 <= y + j < 11 and (x + i, y + j) not in s:
                        px[y + j][k * 11 + x + i] = 1
        for x, y in s:
            px[y][k * 11 + x] = 3 if k == 8 else 2
    digit = {'1': ['.#.', '##.', '.#.', '.#.', '.#.', '.#.', '###'],
             '2': ['##.', '..#', '..#', '.#.', '#..', '#..', '###'],
             '3': ['##.', '..#', '..#', '.#.', '..#', '..#', '##.'],
             'S': ['.##', '#..', '#..', '.#.', '..#', '..#', '##.']}
    for k, (ch, col) in enumerate(zip('123S', (4, 5, 6, 7))):
        x0 = 99 + k * 11
        for y in range(11):
            for x in range(11):
                r = math.hypot(x - 5, y - 5)
                if r < 5.6:
                    px[y][x0 + x] = 1 if r > 4.6 else col
        for y, row in enumerate(digit[ch]):
            for x, c in enumerate(row):
                if c == '#':
                    px[2 + y][x0 + 4 + x] = 2
    out = bytearray()
    for row in px:
        for x in range(0, W, 2):
            out.append(row[x] | row[x + 1] << 4)

    def rgb(r, g, b):
        return r >> 3 | (g >> 3) << 5 | (b >> 3) << 10
    pal = [0, rgb(16, 16, 24), rgb(248, 248, 248), rgb(136, 136, 144), rgb(40, 96, 216),
           rgb(216, 144, 16), rgb(208, 40, 48), rgb(24, 144, 72)]
    return bytes(out), struct.pack('<16H', *(pal + [0] * 8))


def compile_c():
    import tempfile
    t = tempfile.mkdtemp()
    ic, cl = icons()
    open(t + '/icons.bin', 'wb').write(ic)
    open(t + '/clut.bin', 'wb').write(cl)
    open(t + '/data.s', 'w').write(
        '.section .icons,"a"\n.align 2\n.globl icons\nicons: .incbin "%s/icons.bin"\n'
        '.align 2\n.globl icon_clut\nicon_clut: .incbin "%s/clut.bin"\n' % (t, t))
    open(t + '/l.ld', 'w').write(
        ''.join('%s = 0x%x;\n' % kv for kv in {**GAME, **VARS, '_gp': GP}.items())
        + 'SECTIONS { . = 0x%x; .text : { *(.text .text.*) _etext = .; *(.data*) }\n' % BASE
        + ''.join('. = 0x%x; .%s : { *(.%s*) }\n' % (a, k, k) for k, a in TAILS.items())
        + '. = 0x%x; .sdata : { *(.sdata*) *(.srodata*) }\n' % DATA[0]
        + '_bss = .; .bss : { *(.sbss*) *(.scommon) *(.bss*) *(COMMON) } _bss_end = .;\n'
        '/DISCARD/ : { *(.reginfo) *(.MIPS*) *(.note*) *(.comment) *(.pdr) *(.gnu*) *(.eh_frame*) } }\n')
    cc = 'mipsel-linux-gnu-gcc'
    fl = ['-march=r3000', '-mtune=r3000', '-mabi=32', '-msoft-float', '-mno-abicalls', '-fno-pic', '-G8', '-Os',
          '-ffreestanding', '-fno-builtin', '-fno-toplevel-reorder', '-fno-stack-protector', '-Wall', '-Wno-main',
          '-fno-strict-aliasing', '-mno-check-zero-division', '-nostdinc', '-fno-asynchronous-unwind-tables']
    subprocess.check_call([cc] + fl + ['-c', HERE + '/training.c', '-o', t + '/t.o'])
    subprocess.check_call([cc] + fl + ['-c', t + '/data.s', '-o', t + '/d.o'])
    # the font widths live wherever build.py puts the font: resolved by build()
    subprocess.check_call(['mipsel-linux-gnu-ld', '-EL', '-T', t + '/l.ld', '--defsym=g_font=0x80030000',
                           '-q', '-o', t + '/t.elf', t + '/t.o', t + '/d.o'])
    subprocess.check_call(['mipsel-linux-gnu-objcopy', '-O', 'binary', '-j', '.text', t + '/t.elf', t + '/t.bin'])
    small = {}
    for k, a in dict(TAILS, sdata=DATA[0]).items():
        subprocess.check_call(['mipsel-linux-gnu-objcopy', '-O', 'binary', '-j', '.' + k, t + '/t.elf', t + '/s.bin'])
        small[k] = [a, open(t + '/s.bin', 'rb').read().hex()]
        print(k, len(small[k][1]) // 2)
        assert k == 'sdata' or len(small[k][1]) // 2 <= TAIL, k
    sym = {}
    for line in subprocess.check_output(['mipsel-linux-gnu-nm', t + '/t.elf'], text=True).splitlines():
        a, _, name = line.split()[-3:]
        sym[name] = int(a, 16) & 0xffffffff
    font = []
    for line in subprocess.check_output(['mipsel-linux-gnu-readelf', '-rW', t + '/t.elf'], text=True).splitlines():
        w = line.split()
        if len(w) >= 5 and w[4] == 'g_font':
            font.append([int(w[0], 16), w[2]])
    code = open(t + '/t.bin', 'rb').read()
    open(HERE + '/training.bin', 'wb').write(code)
    keep = [k for k in sym if k.startswith('hook_') or k in
            ('sel14', 'gauge_y', '_etext', 'menu_table', 'option_table', 'option_list', '_bss_end', 'training', 'set',
             'rec', 'rec_n', 'meter', 'n', 'combo', 'damage')]
    json.dump(dict(symbols={k: sym[k] for k in sorted(keep)}, font=font,
                   small=small),
              open(HERE + '/training.json', 'w'), indent=1)
    print('code and data %d of %d bytes, variables %d of %d' % (
        len(code), LIMIT - BASE, sym['_bss_end'] - DATA[0], DATA[1] - DATA[0]))
    assert len(code) <= LIMIT - BASE and sym['_bss_end'] <= DATA[1], 'too big'


# --------------------------------------------------------------------------
def build(font, spans):
    """[(address, bytes)] for the EXE. font: address of the glyph widths;
    spans: other free (start, end) regions."""
    code = bytearray(open(HERE + '/training.bin', 'rb').read())
    j = json.load(open(HERE + '/training.json'))
    sym = j['symbols']
    for a, kind in j['font']:
        o = (a & 0xffffffff) - BASE
        assert 0 <= o < len(code)
        w, = struct.unpack_from('<I', code, o)
        v = {'R_MIPS_HI16': (font + 0x8000) >> 16, 'R_MIPS_LO16': font & 0xffff}[kind]
        assert w & 0xffff in (0x8003, 0), hex(w)
        struct.pack_into('<I', code, o, w & 0xffff0000 | v)
    code += bytes(-len(code) % 4)
    out = [(a, bytes.fromhex(h)) for a, h in j['small'].values()]
    spans = [((a + 3) & ~3, b & ~3) for a, b in list(spans)]
    # the loader goes into the first span with room
    size = 4 * 64
    k = next(i for i, (a, b) in enumerate(spans) if b - a >= size)
    stub = spans[k][0]
    spans[k] = (stub + size, spans[k][1])
    pieces = []
    pos = 0
    for a, b in [STACK, BSS] + spans:
        n = min(b - a, len(code) - pos)
        if n >= 32 or n > 0 and pos + n == len(code):
            out.append((a, bytes(code[pos:pos + n])))
            pieces.append((a, n))
            pos += n
    assert pos == len(code), 'no room to store %d bytes' % (len(code) - pos)
    src = """
.set noreorder
.set noat
    move $s0, $ra
    lui $t2, %d
    addiu $t2, $t2, %d
    lui $t0, %d
    addiu $t0, $t0, %d
next:
    lw $a0, 0($t0)
    lw $a1, 4($t0)
    addiu $t0, $t0, 8
    beq $a0, $zero, copied
    nop
copy:
    lw $v0, 0($a0)
    sw $zero, 0($a0)
    sw $v0, 0($t2)
    addiu $a0, $a0, 4
    addiu $a1, $a1, -4
    bne $a1, $zero, copy
    addiu $t2, $t2, 4
    b next
    nop
copied:
    addiu $t2, $zero, 0xa0
    jalr $t2
    addiu $t1, $zero, 0x44
    move $ra, $s0
    lui $v0, 0x8007
    j %d
    addiu $v0, $v0, -0x5f10
    nop
    nop
""" % ((BASE + 0x8000) >> 16, _lo(BASE), (stub + 160 + 0x8000) >> 16, _lo(stub + 160), ENTRY + 8)
    c = asm_render.assemble(src, stub)
    assert len(c) <= 160
    tab = b''.join(struct.pack('<2I', *p) for p in pieces) + bytes(8)
    assert len(tab) <= size - 160
    out.append((stub, c + bytes(160 - len(c)) + tab))
    for a, bs in [(BASE, bytes(code)), out[3], out[4]]:
        if a != BASE and a not in (TAILS['text1'], TAILS['text2']):
            continue
        bad = asm_render.load_hazards(bs[:sym['_etext'] - BASE] if a == BASE else bs, a)
        assert not bad, [(hex(x), hex(y), r) for x, y, r in bad][:5]

    def patch(a, text):
        out.append((a, asm_render.assemble('.set noreorder\n.set noat\n' + text, a)))

    def la(a, reg, name, off=0):
        v = sym[name] + off
        patch(a, 'lui %s, %d\naddiu %s, %s, %d' % (reg, (v + 0x8000) >> 16, reg, reg, _lo(v)))
    patch(ENTRY, 'j %d\nnop' % stub)
    for a, name in ((0x800170D4, 'hook_pads'), (0x800171E4, 'hook_input'), (0x800172B0, 'hook_tick'),
                    (0x80017344, 'hook_draw'), (0x800425BC, 'hook_optline'), (0x80046CD8, 'hook_defaults')):
        out.append((a, struct.pack('<I', 0x0C000000 | (sym[name] & 0x0FFFFFFF) >> 2)))
    # main menu: seven rows of 14 px, bright at v 0, dim at v 100
    patch(0x80036A74, 'addiu $v0, $zero, 6')
    patch(0x80036AB0, 'slti $v0, $v0, 7')
    patch(0x80036B28, 'jal %d\nnop\nmove $v1, $v0\naddiu $v0, $zero, 1\nnop' % sym['hook_menu'])
    patch(0x80036BEC, 'sltiu $v0, $v1, 7')
    la(0x80036BF4, '$v0', 'menu_table')
    v = sym['sel14']
    patch(0x80036D90, 'lui $v1, %d\nlw $v1, %d($v1)' % ((v + 0x8000) >> 16, _lo(v)))
    patch(0x80036DB0, 'nop')
    patch(0x800372B0, 'addiu $v0, $zero, 0x64')
    patch(0x800372E8, 'addiu $v0, $zero, 0x64')
    for a in (0x8003675C, 0x80036780, 0x800367A4):
        patch(a, 'addiu $a3, $zero, 0x77')      # menu one line up, copyright one down
    patch(0x800367C8, 'addiu $a3, $zero, 0xd7')
    # super gauges at gauge_y instead of 0xDA (bars, their frames, stock digits)
    y = 'lh %%s, %d($gp)' % (sym['gauge_y'] - GP)
    patch(0x8001A100, y % '$v1' + '\nmflo $v0')
    patch(0x8001A110, 'addiu $v1, $v1, 4')
    patch(0x8001A320, y % '$v0' + '\nmflo $v1')
    patch(0x8001A330, 'addiu $v0, $v0, 4')
    patch(0x8001A5B4, y % '$s0')
    patch(0x8001A640, y % '$v1' + '\naddiu $v0, $zero, 0x18\naddiu $v1, $v1, -10\n'
          'sb $v0, 0x67($sp)\nsh $v1, 0x5e($sp)')
    # Options page: Turbo between Rounds to Win and Controller
    patch(0x8003F744, 'slti $v0, $v0, 7')
    patch(0x8003F880, 'sltiu $v0, $v1, 7')
    la(0x8003F888, '$v0', 'option_table')
    patch(0x8003F780, 'addiu $v0, $zero, 8')
    patch(0x8003F788, 'slti $v0, $v1, 9')
    patch(0x8003F790, 'addiu $v0, $zero, 7')
    patch(0x8003F7A4, 'addiu $v0, $zero, 9')
    la(0x80042590, '$v0', 'option_list')
    patch(0x80040E40, 'addiu $a2, $zero, 0x70')
    patch(0x80040E58, 'addiu $a2, $zero, 0x80')
    patch(0x80040E70, 'addiu $a2, $zero, 0x60')
    print('training: %d bytes in %d pieces' % (len(code), len(pieces)))
    return out


def _lo(a):
    v = a & 0xffff
    return v - 0x10000 if v & 0x8000 else v


if __name__ == '__main__':
    if sys.argv[1:] == ['compile']:
        compile_c()
    else:
        sys.exit(__doc__)
