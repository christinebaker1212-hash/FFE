"""English text engine patches for the Digimon World (JP) executable SLPS_017.97.

See docs/dw-engine-notes.md. All addresses are RAM addresses.
"""
import struct, os, sys
sys.path.insert(0, os.path.dirname(__file__))
from asm import assemble
import font

EXE_BASE = 0x80090800          # t_addr; file offset = addr - EXE_BASE + 0x800

def off(a):
    return a - EXE_BASE + 0x800

# ---- reclaimed region (Japanese kana/kanji glyphs 62..991 are no longer used) ----
KEEP_GLYPHS = 62               # symbols, full-width digits and A-Z, 't'
CODETAB = 0x80128e90           # SJIS code table (u16 LE), 992 entries
GLYPHS = 0x80129650            # 22 bytes each, inverted 1bpp, 12 px wide
FREE_START = 0x80129ba0
FREE_END = 0x8012eb90

CODE = 0x80129ba0              # code block (jump table first)
FONT = 0x8012a900
# battle box "<name> dropped <item>!" middle piece; the JP piece (EXE 0x8013e388, read by
# BTL through gp) has no room, so patch_btl points BTL at this copy below FONT
BTL_DROP = FONT - 0x20
BTL_DROP_TEXT = b'\x01\x31 dropped\x0d\x01\x37\x00'
GFX_DATA = BTL_DROP - 0x40     # small tables for redrawn graphics (gfx.py), below BTL_DROP
STATE = 0x8012b200             # +0 cy, +2 ccol, +4 rows[11], +28 ring idx, +32 saved ptr
ZEROROWS = 0x8012b240
SCRATCH = STATE + 40           # 22 bytes: centred full-width glyph rows
TIGHT = 62                     # STATE offset: drawstr tight spacing flag (u8)
LOWER = 0x86a1                 # private codes for full-width a-z (0x8281.. are the button icons)
NAMELEN = 8                    # name entry cells (Japanese: 6)
RING = 0x8012b260
NSLOT = 64              # LoadImage reads the slot later: one slot per glyph of a line (<= 62)
SLOTSZ = 88
RING_END = RING + NSLOT * SLOTSZ
# item_phrase data: article kind per item (128 bytes), prefix strings (3 modes x 6 kinds,
# 12 bytes each), then the 48-byte output buffer
ART = (RING_END + 15) & ~15
ART_PFX = ART + 128
ART_BUF = ART_PFX + 18 * 12
ART_END = (ART_BUF + 48 + 15) & ~15
ART_KINDS = ('a', 'an', 'some', 'pl', 'the', 'none')
ART_PREFIX = (('a ', 'an ', 'some ', 'some ', 'the ', ''),                 # mode 0: in a sentence
              ('A ', 'An ', 'Some ', 'Some ', 'The ', ''),                 # mode 1: starts a sentence
              ("It's a ", "It's an ", "It's some ", "They're ", "It's the ", "It's "))  # mode 2
# evolution path table, moved here and extended from ids 1..62 to 1..65 (patch_evo)
EVO_PATH = ART_END
EVO_PATH_OLD = 0x80138e5c      # 11 bytes per Digimon, index id - 1: from[5], to[6]
EVO_PATH_N = 65
# Grade R (cup 5) tournament code, called from STD_REL (patch_royal_exe / patch_royal_std)
ROYAL_CODE = (EVO_PATH + 11 * EVO_PATH_N + 15) & ~15
STR_POOL = ROYAL_CODE + 0x200   # relocated EXE strings go here up to FREE_END

LOADIMAGE = 0x8009486c
TEXTCOLOR = -0x7950            # gp offset (u8: colour nibble)

# entry points (jump table)
ENTRIES = ['pglyph', 'drawstr', 'glyph_le', 'line_hook', 'fmt_default', 'fmt_measure',
           'fmt_ret', 'numw', 'strwidth', 'fmt_endmsg', 'bt_char', 'name_s2a', 'name_a2s', 'pxlen',
           'item_phrase', 'pxtab']
def entry(name):
    return CODE + 8 * ENTRIES.index(name)

SRC = r'''
# ---------------- jump table ----------------
    j pglyph
    nop
    j drawstr
    nop
    j glyph_le
    nop
    j line_hook
    nop
    j fmt_default
    nop
    j fmt_measure
    nop
    j fmt_ret
    nop
    j numw
    nop
    j strwidth
    nop
    j fmt_endmsg
    nop
    j bt_char
    nop
    j name_s2a
    nop
    j name_a2s
    nop
    j pxlen
    nop
    j item_phrase
    nop
    j pxtab
    nop

# ------------------------------------------------------------------
# pglyph(a0 = code, a1 = x, a2 = y) -> v0 = advance in pixels
#   code < 0x80: ASCII from FONT (adv byte, width byte, 11 x u16 rows, 1 = ink)
#   else SJIS code (big-endian, e.g. 0x8140) looked up in CODETAB, 12 px, inverted rows
# Draws at any pixel x of the 4bpp text page (VRAM x 0x2c0 + x/4, y 0x100 + y).
# The 4-pixel column shared with the previous glyph is merged from STATE carry.
# ------------------------------------------------------------------
pglyph:
    addiu $sp, $sp, -64
    sw $ra, 60($sp)
    sw $s0, 56($sp)
    sw $s1, 52($sp)
    sw $s2, 48($sp)
    sw $s3, 44($sp)
    sw $s4, 40($sp)
    sw $s5, 36($sp)
    move $s4, $a1
    move $s5, $a2
    move $s1, $zero
    sltiu $t0, $a0, 0x80
    beqz $t0, pg_sjis
    nop
    lui $t0, %hi({STATE})
    lbu $s1, %lo({STATE} + {TIGHT})($t0)
    sltiu $t0, $a0, 0x20
    bnez $t0, pg_zero
    xori $t0, $a0, 0x20
    bnez $t0, pg_nsp
    nop
    move $s1, $zero                 # tight mode keeps the full space
pg_nsp:
    addiu $t0, $a0, -0x20
    sll $t1, $t0, 3
    sll $t0, $t0, 4
    addu $t0, $t0, $t1
    lui $t1, %hi({FONT})
    addiu $t1, $t1, %lo({FONT})
    addu $t0, $t0, $t1
    lbu $s0, 0($t0)
    addiu $s2, $t0, 2
    b pg_draw
    move $s3, $zero
pg_zero:
    move $s1, $zero
    b pg_done
    move $s0, $zero
pg_sjis:
    # full-width Latin letters, digits and a few symbols: draw the proportional
    # ASCII glyph centred in a 12 px cell (name entry grid and fixed-slot labels)
    xori $t0, $a0, 0x8200
    addiu $t0, $t0, -0x4f
    sltiu $t1, $t0, 10
    bnez $t1, pg_fw
    addiu $t2, $t0, 0x30
    addiu $t0, $t0, -0x11
    sltiu $t1, $t0, 26
    bnez $t1, pg_fw
    addiu $t2, $t0, 0x41
    xori $t0, $a0, {LOWER_HI}
    addiu $t0, $t0, -{LOWER_LO}
    sltiu $t1, $t0, 26
    bnez $t1, pg_fw
    addiu $t2, $t0, 0x61
    lui $t1, %hi({FWSYMS})
    addiu $t1, $t1, %lo({FWSYMS})
pg_fwsym:
    lhu $t0, 0($t1)
    lbu $t2, 2($t1)
    beqz $t0, pg_fwno
    addiu $t1, $t1, 4
    bne $t0, $a0, pg_fwsym
    nop
pg_fw:
    addiu $t0, $t2, -0x20
    sll $t1, $t0, 3
    sll $t0, $t0, 4
    addu $t0, $t0, $t1
    lui $t1, %hi({FONT})
    addiu $t1, $t1, %lo({FONT})
    addu $t0, $t0, $t1
    lbu $t3, 0($t0)
    addiu $t4, $zero, 12
    subu $t3, $t4, $t3
    bgez $t3, pg_fwpos
    srl $t3, $t3, 1
    move $t3, $zero
pg_fwpos:
    lui $s2, %hi({SCRATCH})
    addiu $s2, $s2, %lo({SCRATCH})
    move $t4, $zero
pg_fwrow:
    addu $t5, $t0, $t4
    lhu $t6, 2($t5)
    addu $t5, $s2, $t4
    srlv $t6, $t6, $t3
    sh $t6, 0($t5)
    addiu $t4, $t4, 2
    sltiu $t5, $t4, 22
    bnez $t5, pg_fwrow
    nop
    addiu $s0, $zero, 12
    b pg_draw
    move $s3, $zero
pg_fwno:
    ori $t0, $zero, 0x8140
    bne $a0, $t0, pg_look
    nop
pg_blank:
    lui $s2, %hi({ZEROROWS})
    addiu $s2, $s2, %lo({ZEROROWS})
    addiu $s0, $zero, 12
    b pg_draw
    move $s3, $zero
pg_look:
    lui $t1, %hi({CODETAB})
    addiu $t1, $t1, %lo({CODETAB})
    move $t2, $zero
    addiu $t3, $zero, {KEEP_GLYPHS}
pg_lp:
    lhu $t4, 0($t1)
    addiu $t1, $t1, 2
    beq $t4, $a0, pg_found
    nop
    addiu $t2, $t2, 1
    bne $t2, $t3, pg_lp
    nop
    b pg_blank
    nop
pg_found:
    sll $t5, $t2, 4
    sll $t6, $t2, 2
    addu $t5, $t5, $t6
    sll $t6, $t2, 1
    addu $t5, $t5, $t6
    lui $t6, %hi({GLYPHS})
    addiu $t6, $t6, %lo({GLYPHS})
    addu $s2, $t5, $t6
    addiu $s0, $zero, 12
    addiu $s3, $zero, 1
pg_draw:
    beqz $s0, pg_done
    nop
    addu $t0, $s4, $s0
    sltiu $t1, $t0, 257
    beqz $t1, pg_done
    nop
    sltiu $t1, $s5, 245
    beqz $t1, pg_done
    nop
    srl $t0, $s4, 2
    addu $t1, $s4, $s0
    addiu $t1, $t1, -1
    srl $t1, $t1, 2
    subu $t7, $t1, $t0
    addiu $t7, $t7, 1
    andi $t8, $s4, 3
    lui $t9, %hi({STATE})
    addiu $t9, $t9, %lo({STATE})
    lhu $t2, 0($t9)
    lhu $t3, 2($t9)
    move $v1, $zero
    bne $t2, $s5, pg_nocarry
    nop
    bne $t3, $t0, pg_nocarry
    nop
    addiu $v1, $zero, 1
pg_nocarry:
    lw $t2, 28($t9)
    nop
    addiu $t3, $t2, 1
    sltiu $t4, $t3, {NSLOT}
    bnez $t4, pg_slotok
    nop
    move $t3, $zero
pg_slotok:
    sw $t3, 28($t9)
    addiu $t4, $zero, {SLOTSZ}
    mult $t2, $t4
    mflo $t2
    lui $t4, %hi({RING})
    addiu $t4, $t4, %lo({RING})
    addu $a3, $t2, $t4
    sw $a3, 24($sp)
    addiu $t2, $t0, 0x2c0
    sh $t2, 8($sp)
    addiu $t2, $s5, 0x100
    sh $t2, 10($sp)
    sh $t7, 12($sp)
    addiu $t2, $zero, 11
    sh $t2, 14($sp)
    sh $t1, 28($sp)
    lbu $t6, {TEXTCOLOR}($gp)
    nop
    andi $t6, $t6, 0xf
    move $a2, $zero
pg_row:
    lhu $t2, 0($s2)
    addiu $s2, $s2, 2
    beqz $s3, pg_noinv
    nop
    nor $t2, $t2, $zero
    andi $t2, $t2, 0xfff0
pg_noinv:
    sw $zero, 16($sp)
    sw $zero, 20($sp)
    beqz $v1, pg_px0
    nop
    sll $t5, $a2, 1
    addu $t5, $t5, $t9
    lhu $t5, 4($t5)
    nop
    sh $t5, 16($sp)
pg_px0:
    move $t5, $zero
pg_px:
    sllv $t0, $t2, $t5
    andi $t0, $t0, 0x8000
    beqz $t0, pg_pxnext
    addu $t0, $t8, $t5
    srl $t1, $t0, 2
    sll $t1, $t1, 1
    addu $t1, $t1, $sp
    andi $t0, $t0, 3
    sll $t0, $t0, 2
    sllv $t0, $t6, $t0
    lhu $t3, 16($t1)
    nop
    or $t3, $t3, $t0
    sh $t3, 16($t1)
pg_pxnext:
    addiu $t5, $t5, 1
    bne $t5, $s0, pg_px
    nop
    # store n columns
    move $t5, $zero
    addiu $t1, $sp, 16
pg_st:
    lhu $t3, 0($t1)
    addiu $t1, $t1, 2
    sh $t3, 0($a3)
    addiu $t5, $t5, 1
    bne $t5, $t7, pg_st
    addiu $a3, $a3, 2
    # new carry row = last column
    sll $t5, $a2, 1
    addu $t5, $t5, $t9
    sh $t3, 4($t5)
    addiu $a2, $a2, 1
    addiu $t0, $zero, 11
    bne $a2, $t0, pg_row
    nop
    sh $s5, 0($t9)
    lhu $t1, 28($sp)
    nop
    sh $t1, 2($t9)
    addiu $a0, $sp, 8
    lw $a1, 24($sp)
    jal {LOADIMAGE}
    nop
pg_done:
    subu $v0, $s0, $s1
    lw $ra, 60($sp)
    lw $s0, 56($sp)
    lw $s1, 52($sp)
    lw $s2, 48($sp)
    lw $s3, 44($sp)
    lw $s4, 40($sp)
    lw $s5, 36($sp)
    jr $ra
    addiu $sp, $sp, 64

# ------------------------------------------------------------------
# drawstr(a0 = str, a1 = x, a2 = y): replaces 0x800a5b48
# ------------------------------------------------------------------
drawstr:
    addiu $sp, $sp, -32
    sw $ra, 28($sp)
    sw $s0, 24($sp)
    sw $s1, 20($sp)
    sw $s2, 16($sp)
    move $s0, $a0
    andi $s1, $a1, 0xffff
    andi $s2, $a2, 0xffff
    lui $t0, %hi({STATE})
    addiu $t0, $t0, %lo({STATE})
    addiu $t1, $zero, -1
    sh $t1, 0($t0)
    sb $zero, {TIGHT}($t0)
ds_loop:
    lbu $t0, 0($s0)
    nop
    beqz $t0, ds_end
    addiu $t1, $t0, -2
    beqz $t1, ds_tight
    addiu $t1, $t0, -0x1e
    beqz $t1, ds_tight
    sltiu $t1, $t0, 0x80
    bnez $t1, ds_single
    nop
    lbu $t1, 1($s0)
    sll $t0, $t0, 8
    or $a0, $t0, $t1
    b ds_draw
    addiu $s0, $s0, 2
ds_single:
    move $a0, $t0
    addiu $s0, $s0, 1
ds_draw:
    move $a1, $s1
    bal pglyph
    move $a2, $s2
    addu $s1, $s1, $v0
    b ds_loop
    nop
ds_tight:
    # 02: tight spacing on (ASCII advance - 1), 1e: off
    sltiu $t1, $t0, 3
    lui $t2, %hi({STATE})
    addiu $t2, $t2, %lo({STATE})
    sb $t1, {TIGHT}($t2)
    b ds_loop
    addiu $s0, $s0, 1
ds_end:
    lui $t0, %hi({STATE})
    addiu $t0, $t0, %lo({STATE})
    sb $zero, {TIGHT}($t0)
    lw $ra, 28($sp)
    lw $s0, 24($sp)
    lw $s1, 20($sp)
    lw $s2, 16($sp)
    jr $ra
    addiu $sp, $sp, 32

# ------------------------------------------------------------------
# bt_char(a0 = ptr, a1 = x, a2 = y) -> v0 = advance, v1 = bytes used
# Default character path of the battle message box (BTL_REL 0x80066408).
# ------------------------------------------------------------------
bt_char:
    addiu $sp, $sp, -24
    sw $ra, 20($sp)
    sw $s0, 16($sp)
    lbu $t0, 0($a0)
    addiu $s0, $zero, 1
    sltiu $t1, $t0, 0x80
    bnez $t1, bc_draw
    nop
    lbu $t1, 1($a0)
    sll $t0, $t0, 8
    or $t0, $t0, $t1
    addiu $s0, $zero, 2
bc_draw:
    andi $a1, $a1, 0xffff
    andi $a2, $a2, 0xffff
    bal pglyph
    move $a0, $t0
    move $v1, $s0
    lw $ra, 20($sp)
    lw $s0, 16($sp)
    jr $ra
    addiu $sp, $sp, 24

# glyph_le(a0 = SJIS as read by lhu (byte-swapped), a1 = x, a2 = y): replaces 0x800a575c
glyph_le:
    andi $t0, $a0, 0xff
    sll $t0, $t0, 8
    srl $t1, $a0, 8
    andi $t1, $t1, 0xff
    or $a0, $t0, $t1
    andi $a1, $a1, 0xffff
    j pglyph
    andi $a2, $a2, 0xffff

# ------------------------------------------------------------------
# line_hook: jumped to from 0x800f3d54 (line renderer, default char path)
# frame of 0x800f3a9c: 0x2f(sp) first byte, s1 -> next byte, s0 pen, 0x34/0x38 x/y
# ------------------------------------------------------------------
line_hook:
    lbu $t0, 0x2f($sp)
    nop
    sltiu $t1, $t0, 0x80
    bnez $t1, lh_single
    nop
    lbu $t1, 0($s1)
    addiu $s1, $s1, 1
    sll $t0, $t0, 8
    or $t0, $t0, $t1
lh_single:
    move $a0, $t0
    lh $a1, 0x34($sp)
    lh $a2, 0x38($sp)
    bal pglyph
    addu $a1, $a1, $s0
    addu $s0, $s0, $v0
    sll $s0, $s0, 16
    j 0x800f3ac0
    sra $s0, $s0, 16

# ------------------------------------------------------------------
# fmt_default: replaces formatter default path (0x800f511c), s1 = byte, s0 = dst
# 0x16 00 lo hi rlo rhi : continue reading text at base+lo/hi, return to base+rlo/rhi
# 0x20-0x7f : one ASCII byte
# ------------------------------------------------------------------
fmt_default:
    addiu $t0, $zero, 0x16
    beq $s1, $t0, fd_redirect
    sltiu $t0, $s1, 0x80
    beqz $t0, fd_two
    sltiu $t0, $s1, 0x20
    bnez $t0, fd_two
    nop
    sb $s1, 0($s0)
    j 0x800f49dc
    addiu $s0, $s0, 1
fd_two:
    sb $s1, 0($s0)
    lw $v1, -0x6cc4($gp)
    nop
    addiu $v0, $v1, 1
    sw $v0, -0x6cc4($gp)
    lbu $v1, 0($v1)
    nop
    sb $v1, 1($s0)
    j 0x800f49dc
    addiu $s0, $s0, 2
fd_redirect:
    # 16 00 lo hi rlo rhi: signed offsets from the 0x16 byte to the text and
    # to where the script continues (self-relative: MAPHEAD messages are shown
    # while the script base points at a DG.SCN section)
    lw $t1, -0x6cc4($gp)
    nop
    lbu $t2, 1($t1)
    lbu $t3, 2($t1)
    lbu $t4, 3($t1)
    lbu $t5, 4($t1)
    sll $t3, $t3, 24
    sra $t3, $t3, 16
    or $t2, $t2, $t3
    sll $t5, $t5, 24
    sra $t5, $t5, 16
    or $t4, $t4, $t5
    addiu $t6, $t1, -1
    addu $t2, $t6, $t2
    addu $t4, $t6, $t4
    lui $t7, %hi({STATE})
    addiu $t7, $t7, %lo({STATE})
    sw $t4, 32($t7)
    j 0x800f49dc
    sw $t2, -0x6cc4($gp)

# fmt_endmsg: replaces "ptr += 2" at message end (0x800f5068): return from redirect if any
fmt_endmsg:
    lui $t7, %hi({STATE})
    addiu $t7, $t7, %lo({STATE})
    lw $t0, 32($t7)
    nop
    beqz $t0, fe_plain
    nop
    sw $zero, 32($t7)
    j 0x800f5078
    sw $t0, -0x6cc4($gp)
fe_plain:
    lw $v0, -0x6cc4($gp)
    nop
    addiu $v0, $v0, 2
    j 0x800f5078
    sw $v0, -0x6cc4($gp)

# ------------------------------------------------------------------
# name_s2a(a0 = dst, a1 = src): name-entry buffer (full-width codes) -> ASCII name
# name_a2s(a0 = dst, a1 = src): ASCII name -> full-width codes, at most {NAMELEN} cells
# Used in place of strcpy by the name entry screen (SHOP_REL).
# ------------------------------------------------------------------
name_s2a:
    lbu $t0, 0($a1)
    nop
    beqz $t0, s2a_end
    sltiu $t1, $t0, 0x80
    beqz $t1, s2a_dbl
    nop
    sb $t0, 0($a0)
    addiu $a0, $a0, 1
    b name_s2a
    addiu $a1, $a1, 1
s2a_dbl:
    lbu $t1, 1($a1)
    sll $t0, $t0, 8
    or $t0, $t0, $t1
    addiu $a1, $a1, 2
    ori $t1, $zero, 0x8140
    beq $t0, $t1, s2a_put
    addiu $t2, $zero, 0x20
    xori $t1, $t0, 0x8200
    addiu $t1, $t1, -0x4f
    sltiu $t3, $t1, 10
    bnez $t3, s2a_put
    addiu $t2, $t1, 0x30
    addiu $t1, $t1, -0x11
    sltiu $t3, $t1, 26
    bnez $t3, s2a_put
    addiu $t2, $t1, 0x41
    xori $t1, $t0, {LOWER_HI}
    addiu $t1, $t1, -{LOWER_LO}
    sltiu $t3, $t1, 26
    bnez $t3, s2a_put
    addiu $t2, $t1, 0x61
    lui $t1, %hi({FWSYMS})
    addiu $t1, $t1, %lo({FWSYMS})
s2a_sym:
    lhu $t3, 0($t1)
    lbu $t2, 2($t1)
    beqz $t3, name_s2a
    addiu $t1, $t1, 4
    bne $t3, $t0, s2a_sym
    nop
s2a_put:
    sb $t2, 0($a0)
    b name_s2a
    addiu $a0, $a0, 1
s2a_end:
    jr $ra
    sb $zero, 0($a0)

# pxlen(a0 = string) -> v0 = 2 * ceil(pixel width / 12): a stand-in for strlen where the
# game sizes a slice as (strlen / 2) * 12 px (one 12 px cell per 2-byte character)
# item_phrase(a0 = item id, a1 = mode) -> v0 = ART_BUF holding article/verb + item name
# (ART_PREFIX[mode][kind of item]); see translations/dw/item_articles.txt
item_phrase:
    lui $t0, %hi({ART})
    addiu $t0, $t0, %lo({ART})
    addu $t1, $t0, $a0
    lbu $t1, 0($t1)
    sll $t2, $a1, 1
    sll $t3, $a1, 2
    addu $t2, $t2, $t3
    addu $t2, $t2, $t1
    sll $t3, $t2, 2
    sll $t2, $t2, 3
    addu $t2, $t2, $t3
    addu $t2, $t2, $t0
    addiu $t2, $t2, 128
    addiu $v0, $t0, {ARTBUF_OFF}
    move $t3, $v0
ip_pfx:
    lbu $t4, 0($t2)
    addiu $t2, $t2, 1
    beqz $t4, ip_name
    nop
    sb $t4, 0($t3)
    b ip_pfx
    addiu $t3, $t3, 1
ip_name:
    sll $t2, $a0, 5
    lui $t4, 0x8013
    addiu $t4, $t4, 0x364c
    addu $t2, $t2, $t4
ip_nl:
    lbu $t4, 0($t2)
    addiu $t2, $t2, 1
    sb $t4, 0($t3)
    bnez $t4, ip_nl
    addiu $t3, $t3, 1
    jr $ra
    nop

pxlen:
    addiu $sp, $sp, -8
    sw $ra, 4($sp)
    bal strwidth
    addiu $a1, $zero, -1
    addiu $v0, $v0, 11
    ori $t0, $zero, 0xaaab
    multu $v0, $t0
    mflo $t1
    srl $t1, $t1, 19
    lw $ra, 4($sp)
    sll $v0, $t1, 1
    jr $ra
    addiu $sp, $sp, 8

name_a2s:
    addiu $t9, $zero, {NAMELEN}
a2s_loop:
    lbu $t0, 0($a1)
    nop
    beqz $t0, a2s_end
    nop
    beqz $t9, a2s_end
    sltiu $t1, $t0, 0x80
    bnez $t1, a2s_ascii
    addiu $a1, $a1, 1
    lbu $t1, 0($a1)
    addiu $a1, $a1, 1
    sb $t0, 0($a0)
    sb $t1, 1($a0)
    addiu $a0, $a0, 2
    b a2s_loop
    addiu $t9, $t9, -1
a2s_ascii:
    addiu $t1, $t0, -0x20
    beqz $t1, a2s_store
    ori $t2, $zero, 0x8140
    addiu $t1, $t0, -0x30
    sltiu $t3, $t1, 10
    bnez $t3, a2s_put
    addiu $t2, $t1, 0x4f
    addiu $t1, $t0, -0x41
    sltiu $t3, $t1, 26
    bnez $t3, a2s_put
    addiu $t2, $t1, 0x60
    addiu $t1, $t0, -0x61
    sltiu $t3, $t1, 26
    bnez $t3, a2s_low
    nop
    lui $t1, %hi({FWSYMS})
    addiu $t1, $t1, %lo({FWSYMS})
a2s_sym:
    lhu $t2, 0($t1)
    lbu $t3, 2($t1)
    beqz $t2, a2s_loop
    addiu $t1, $t1, 4
    bne $t3, $t0, a2s_sym
    nop
    b a2s_store
    nop
a2s_low:
    addiu $t2, $t1, {LOWER_LO}
    b a2s_store
    ori $t2, $t2, {LOWER_HI}
a2s_put:
    ori $t2, $t2, 0x8200
a2s_store:
    srl $t3, $t2, 8
    sb $t3, 0($a0)
    sb $t2, 1($a0)
    addiu $a0, $a0, 2
    b a2s_loop
    addiu $t9, $t9, -1
a2s_end:
    jr $ra
    sb $zero, 0($a0)

# ------------------------------------------------------------------
# strwidth(a0 = start, a1 = end) -> v0 pixel width of line-buffer bytes [start, end)
# ------------------------------------------------------------------
strwidth:
    move $v0, $zero
    lui $t9, %hi({FONT})
    addiu $t9, $t9, %lo({FONT})
sw_loop:
    sltu $t0, $a0, $a1
    beqz $t0, sw_end
    nop
    lbu $t0, 0($a0)
    nop
    beqz $t0, sw_end
    addiu $t1, $zero, 0x0d
    beq $t0, $t1, sw_end
    sltiu $t1, $t0, 0x20
    beqz $t1, sw_chr
    addiu $t1, $zero, 3
    beq $t0, $t1, sw_skip4
    addiu $t1, $zero, 0x0f
    beq $t0, $t1, sw_half
    nop
    b sw_loop
    addiu $a0, $a0, 2
sw_skip4:
    b sw_loop
    addiu $a0, $a0, 4
sw_half:
    addiu $v0, $v0, 6
    b sw_loop
    addiu $a0, $a0, 2
sw_chr:
    sltiu $t1, $t0, 0x80
    beqz $t1, sw_sjis
    addiu $t1, $t0, -0x20
    sll $t2, $t1, 3
    sll $t1, $t1, 4
    addu $t1, $t1, $t2
    addu $t1, $t1, $t9
    lbu $t1, 0($t1)
    addiu $a0, $a0, 1
    b sw_loop
    addu $v0, $v0, $t1
sw_sjis:
    addiu $v0, $v0, 12
    b sw_loop
    addiu $a0, $a0, 2
sw_end:
    jr $ra
    nop

# fmt_measure(a0 = line base, a1 = line index, a2 = dst (after "0d xx"), a3 = &max u16)
fmt_measure:
    addiu $sp, $sp, -24
    sw $ra, 20($sp)
    sw $a3, 16($sp)
    sll $a1, $a1, 6
    addu $a0, $a0, $a1
    bal strwidth
    addiu $a1, $a2, -2
    lw $a3, 16($sp)
    nop
    lhu $t0, 0($a3)
    nop
    sltu $t1, $t0, $v0
    beqz $t1, fm_end
    nop
    sh $v0, 0($a3)
fm_end:
    lw $ra, 20($sp)
    nop
    jr $ra
    addiu $sp, $sp, 24

# fmt_ret: formatter epilogue, return max width in 12-px cells (rounded up)
fmt_ret:
    lhu $v0, 0x2e($sp)
    addiu $at, $zero, 12
    addiu $v0, $v0, 11
    divu $zero, $v0, $at
    lw $ra, 0x1c($sp)
    lw $s2, 0x18($sp)
    lw $s1, 0x14($sp)
    lw $s0, 0x10($sp)
    mflo $v0
    jr $ra
    addiu $sp, $sp, 0x30

# ------------------------------------------------------------------
# numw(a0 = dst, a1 = value, a2 = digits, a3 = no padding) -> v0 = new dst (ASCII digits)
# replaces 0x800f54fc. Padding uses '_' (figure space, digit width).
# ------------------------------------------------------------------
numw:
    move $v0, $a0
    lui $t0, 0x8013
    addiu $t0, $t0, 0x7548
    move $t3, $zero
nw_loop:
    beqz $a2, nw_end
    addiu $t1, $a2, -1
    sll $t1, $t1, 2
    addu $t1, $t1, $t0
    lw $t1, 0($t1)
    nop
    divu $zero, $a1, $t1
    mflo $t2
    mfhi $a1
    addiu $t4, $zero, 1
    beq $a2, $t4, nw_out
    nop
    bnez $t3, nw_out
    nop
    bnez $t2, nw_out
    nop
    bnez $a3, nw_next
    addiu $t5, $zero, 0x5f
    sb $t5, 0($v0)
    b nw_next
    addiu $v0, $v0, 1
nw_out:
    addiu $t3, $zero, 1
    addiu $t5, $t2, 0x30
    sb $t5, 0($v0)
    addiu $v0, $v0, 1
nw_next:
    b nw_loop
    addiu $a2, $a2, -1
nw_end:
    jr $ra
    nop

# ------------------------------------------------------------------
# pxtab(a0 = dst, a1 = column px) -> v0 = new dst: writes "0c px", a tab the line
# renderer pads to that pen x (see patch_listtab). Replaces the full-width-space
# padding 0x800ff158(dst, cells, strlen) in list rows.
# ------------------------------------------------------------------
pxtab:
    addiu $t0, $zero, 0x0c
    sb $t0, 0($a0)
    sb $a1, 1($a0)
    jr $ra
    addiu $v0, $a0, 2
'''

SYMS = dict(FONT=FONT, STATE=STATE, SCRATCH=SCRATCH, TIGHT=TIGHT, LOWER_HI=LOWER & 0xff00, LOWER_LO=LOWER & 0xff, NAMELEN=NAMELEN, ZEROROWS=ZEROROWS, RING=RING, NSLOT=NSLOT, SLOTSZ=SLOTSZ,
            CODETAB=CODETAB, GLYPHS=GLYPHS, KEEP_GLYPHS=KEEP_GLYPHS, LOADIMAGE=LOADIMAGE,
            TEXTCOLOR=TEXTCOLOR, ART=ART, ARTBUF_OFF=ART_BUF - ART)

# full-width symbols drawn as centred ASCII (see pg_sjis)
FW_SYMS = [(0x8149, '!'), (0x8148, '?'), (0x8144, '.'), (0x8143, ','), (0x817c, '-'), (0x8195, '&'),
           (0x8166, "'"), (0x817b, '+'), (0x8146, ':'), (0x8147, ';'), (0x8169, '('), (0x816a, ')'),
           (0x815e, '/'), (0x8193, '%'), (0x8168, '"')]


def j(target):
    return struct.pack('<I', 0x08000000 | ((target >> 2) & 0x3ffffff))

def jal(target):
    return struct.pack('<I', 0x0c000000 | ((target >> 2) & 0x3ffffff))

NOP = b'\0\0\0\0'


def patch_exe(exe):
    """exe: bytearray of SLPS_017.97. Applies the engine patches in place."""
    def put(addr, data):
        o = off(addr)
        exe[o:o + len(data)] = data
    code = assemble(SRC, CODE, dict(SYMS, FWSYMS=CODE))
    fwsyms = CODE + len(code)
    code = assemble(SRC, CODE, dict(SYMS, FWSYMS=fwsyms))
    import hazards
    assert not hazards.check(code, CODE), 'load-delay hazard at ' + ' '.join(hex(a) for a in hazards.check(code, CODE))
    code += b''.join(struct.pack('<HBB', c, ord(a), 0) for c, a in FW_SYMS) + bytes(4)
    assert CODE + len(code) <= GFX_DATA, hex(CODE + len(code))
    # keep the controller-button icons (SJIS ａｂｃｄ = circle, cross, square,
    # triangle) by moving them into kept slots the English never uses (々 『 』 and
    # the unused 0xffff entry)
    codes = list(struct.unpack_from('<992H', exe, off(CODETAB)))
    for slot, sj in ((6, 0x8281), (14, 0x8282), (15, 0x8283), (60, 0x8284)):
        src = codes.index(sj)
        g = bytes(exe[off(GLYPHS) + 22 * src: off(GLYPHS) + 22 * src + 22])
        put(GLYPHS + 22 * slot, g)
        put(CODETAB + 2 * slot, struct.pack("<H", sj))
    # clear reclaimed region, then write code/font/state
    put(FREE_START, bytes(FREE_END - FREE_START))
    put(CODE, code)
    put(BTL_DROP, BTL_DROP_TEXT + bytes(FONT - BTL_DROP - len(BTL_DROP_TEXT)))   # after the clear
    ft = font.table()
    assert len(ft) == 96 * 24
    put(FONT, ft)
    st = bytearray(64)
    struct.pack_into('<hh', st, 0, -1, -1)
    put(STATE, bytes(st))
    put(ART, art_data())
    # hooks
    put(0x800a5b48, j(entry('drawstr')) + NOP)           # draw string
    put(0x800a575c, j(entry('glyph_le')) + NOP)          # draw one glyph (LE code)
    put(0x800f3d54, j(entry('line_hook')) + NOP)         # line renderer default path
    put(0x800f511c, j(entry('fmt_default')) + NOP)       # formatter default path
    put(0x800f5068, j(entry('fmt_endmsg')) + NOP)        # end of message: ptr += 2 / return
    # newline width measurement (0x800f5024..0x800f5044)
    put(0x800f5024, assemble('''
        lw $a0, 0x24($sp)
        lw $a1, 0x28($sp)
        addiu $a3, $sp, 0x2e
        jal {M}
        move $a2, $s0
        nop
        nop
        nop
        nop''', 0x800f5024, {'M': entry('fmt_measure')}))
    put(0x800f5180, j(entry('fmt_ret')) + NOP)           # return width in cells
    put(0x800f54fc, j(entry('numw')) + NOP)              # number writer
    patch_script_buffers(exe)
    patch_ne_cursor(exe)
    patch_itemmsg(exe)
    patch_menus(exe)
    patch_yesno(exe)
    patch_yearday(exe)
    patch_evo(exe)
    patch_royal_exe(exe)
    return exe


# ---- Grade R ("Royal Grade", cup 5) ----
# The data for Grade R was in place (description, logo, entry rule "8 Digimon living in
# town", an empty opponent list meaning "any Digimon in town", and the EXE result check
# 0x80105758 that wants 2 wins for cup 5 instead of 3), but it was never put on the
# schedule, had opponent strength 0 (STD 0x80083ebc), no prizes in the result script, and
# STD ran it as a normal 3-round bracket. Now:
#   round 1  the block of four: the player's Digimon battles the other three in turn (the
#            first-round pairing, then slots p ^ 2 and p ^ 3), with the same clean-up STD
#            does between rounds; a loss in any of them ends the run. STD's heap (about
#            160 KB, 133 KB free here) holds one opponent model (60-96 KB) at a time, so a
#            three-enemy battle like the field's (same species) cannot be loaded here.
#            The bracket then credits the block's second-round match.
#   round 2  the final, 1-on-1 against the other block's winner (the normal round 3)
# and STD reports 2 wins for the title, 1 for runner-up.
SCHEDULE = 0x80138268          # 30 days x 6 cup ids (0xff = none), day = (day count % 30)
ROYAL_DAYS = (6, 12, 18, 24)   # days that only had Grade C and one special cup
STD_SETUP = 0x80056e64         # (Digimon id, round index -> entity slot index + 2, cup)
STD_BATTLE = 0x8005772c        # (entity, flag) -> 1 won, -1 lost
STD_STRENGTH = 0x80083ebc      # s16 per cup: opponent stat base
ROYAL_STRENGTH = 200           # Grade B's value: round 1 is three opponents at once


ROYAL_ROUND = ROYAL_CODE          # fixed entry points (each assembled on its own)
ROYAL_RET = ROYAL_CODE + 0x1a0
ROYAL_END = ROYAL_CODE + 0x200
STD_SFX = 0x800d02b8           # (0x10) as STD's loop after a won battle
STD_WON1 = 0x800732d0
STD_WON2 = 0x800577bc
ENEMY_UNLOAD = 0x800bc150      # frees every enemy slot's model
ROYAL_SRC = {ROYAL_ROUND: '''
    royal_round:                      # (a0 opponent list, a1 round, a2 cup, a3 flag) -> v0 result, v1 skipped
        addiu $sp, $sp, -48
        sw $ra, 44($sp)
        sw $s0, 40($sp)
        sw $s1, 36($sp)
        sw $s2, 32($sp)
        sw $s3, 28($sp)
        sw $s4, 24($sp)
        move $s0, $a0
        move $s1, $a1
        move $s2, $a2
        move $s3, $a3
        move $s4, $zero
        addiu $t0, $zero, 5
        bne $s2, $t0, rr_bout         # other cups: one battle in round s1
        addiu $t0, $zero, 1
        beq $s1, $t0, rr_skip
        nop
        bnez $s1, rr_bout             # Grade R final = the normal third round
        nop
    rr_block:                         # Grade R round 1: bouts s4 = 0, 1, 2
        bnez $s4, rr_mate
        nop
        lbu $a0, 0($s0)               # the first-round pairing (slot p ^ 1)
        b rr_setup
        nop
    rr_mate:
        lbu $t1, -0x6a3b($gp)         # player's bracket slot p
        addiu $t0, $s4, 1
        xor $t1, $t1, $t0             # p ^ 2, p ^ 3
        addiu $t2, $gp, -0x6a38       # the 8 entrants
        addu $t2, $t2, $t1
        lbu $a0, 0($t2)
    rr_setup:
        move $a1, $s4
        jal {SETUP}
        move $a2, $s2
        sll $t0, $s4, 2
        lui $t1, 0x8014
        addu $t1, $t1, $t0
        lw $a0, -0x2824($t1)          # entity table [bout + 2]
        nop
        sw $a0, -0x6aa0($gp)
        jal {BATTLE}
        move $a1, $s3
        slti $t0, $s4, 2
        beqz $t0, rr_done             # third bout: STD's loop handles the result
        addiu $t0, $zero, 1
        bne $v0, $t0, rr_done         # lost: out in round 1
        nop
        jal {SFX}                     # won: what STD's loop does after a won round
        addiu $a0, $zero, 0x10
        jal {WON1}
        nop
        jal {WON2}
        nop
        addiu $t0, $zero, 10
        sw $t0, -0x6a9c($gp)
        jal {UNLOAD}
        nop
        addiu $t0, $zero, 5
        sb $t0, -0x6b26($gp)
        b rr_block
        addiu $s4, $s4, 1
    rr_bout:                          # one battle: opponent list[s1] in entity slot s1 + 2
        addu $t0, $s0, $s1
        lbu $a0, 0($t0)
        move $a1, $s1
        jal {SETUP}
        move $a2, $s2
        sll $t0, $s1, 2
        lui $t1, 0x8014
        addu $t1, $t1, $t0
        lw $a0, -0x2824($t1)          # entity table [round + 2]
        nop
        sw $a0, -0x6aa0($gp)
        jal {BATTLE}
        move $a1, $s3
    rr_done:
        b rr_out
        move $v1, $zero
    rr_skip:                          # the block's second match was settled in round 1
        addiu $v0, $zero, 1
        addiu $v1, $zero, 1
    rr_out:
        lw $ra, 44($sp)
        lw $s0, 40($sp)
        lw $s1, 36($sp)
        lw $s2, 32($sp)
        lw $s3, 28($sp)
        lw $s4, 24($sp)
        jr $ra
        addiu $sp, $sp, 48
''', ROYAL_RET: '''
    royal_ret:                        # (a0 rounds played, a1 last result, a2 cup) -> wins
        addiu $t0, $zero, 1
        beq $a1, $t0, rt_cup
        move $v0, $a0
        addiu $v0, $a0, -1
    rt_cup:
        addiu $t0, $zero, 5
        bne $a2, $t0, rt_out
        slti $t1, $v0, 2
        bnez $t1, rt_out
        nop
        addiu $v0, $v0, -1            # Grade R: rounds 1 and 2 of the bracket were one round
    rt_out:
        sll $v0, $v0, 16
        jr $ra
        sra $v0, $v0, 16
'''}


def royal_code():
    """[(address, code)] for the three routines."""
    syms = {'SETUP': STD_SETUP, 'BATTLE': STD_BATTLE, 'SFX': STD_SFX, 'WON1': STD_WON1,
            'WON2': STD_WON2, 'UNLOAD': ENEMY_UNLOAD}
    return [(a, assemble(src, a, syms)) for a, src in sorted(ROYAL_SRC.items())]


def royal_entry(name):
    return {'royal_round': ROYAL_ROUND, 'royal_ret': ROYAL_RET}[name]


def patch_royal_exe(exe):
    import hazards
    parts = royal_code()
    for (a, code), nxt in zip(parts, [p[0] for p in parts[1:]] + [ROYAL_END]):
        assert a + len(code) <= nxt, (hex(a), hex(len(code)))
        assert not hazards.check(code, a), [hex(x) for x in hazards.check(code, a)]
        exe[off(a):off(a) + len(code)] = code
    for day in ROYAL_DAYS:
        o = off(SCHEDULE) + 6 * (day - 1)
        row = bytearray(exe[o:o + 6])
        assert 5 not in row and 0xff in row, (day, row.hex())
        row[row.index(0xff)] = 5
        exe[o:o + 6] = row


def patch_royal_std(d):
    base = 0x80052ae0
    def chk_put(addr, old, new):
        o = addr - base
        assert d[o:o + len(old)] == old, (hex(addr), bytes(d[o:o + len(old)]).hex())
        d[o:o + len(new)] = new
    def W(*ws):
        return b''.join(struct.pack('<I', w) for w in ws)
    # round: opponent setup + battle -> royal_round (result in v0, v1 = 1: no battle held)
    old = bytes(d[0x80057e34 - base:0x80057e98 - base])
    assert old[:4] == W(0x03b21021) and old[-4:] == W(0xa782955c), old.hex()
    new = assemble('''
        addiu $a0, $sp, 0x28
        move $a1, $s2
        lbu $a2, 0($s1)
        jal {RR}
        lh $a3, 0x2e($sp)
        sh $v0, -0x6aa4($gp)
        .word {BNEZ}
        nop
        j 0x80057e98
        nop''', 0x80057e34, {'RR': royal_entry('royal_round'),
                             'BNEZ': 0x14600000 | (0x80057eec - 0x80057e50) >> 2})   # bnez v1 (at 0x80057e4c)
    chk_put(0x80057e34, old, new + bytes(len(old) - len(new)))
    # wins reported to the EXE
    old = bytes(d[0x80058064 - base:0x80058090 - base])
    assert old[:4] == W(0x8782955c), old.hex()
    new = assemble('''
        move $a0, $s2
        lh $a1, -0x6aa4($gp)
        jal {RT}
        lbu $a2, 0($s1)
        j 0x80058090
        nop''', 0x80058064, {'RT': royal_entry('royal_ret')})
    chk_put(0x80058064, old, new + bytes(len(old) - len(new)))
    # opponent strength for Grade R
    chk_put(STD_STRENGTH + 2 * 5, struct.pack('<h', 0), struct.pack('<h', ROYAL_STRENGTH))


def patch_btl(d):
    """BTL_REL.BIN (loaded at 0x80052ae0): battle message box. Markup letters become
    control bytes (C -> 01, R -> 0d, W -> 17, '0' stop -> 1f) so English text can use
    every letter, and the default path draws proportional ASCII via bt_char."""
    base = 0x80052ae0
    def chk_put(addr, old, new):
        o = addr - base
        assert struct.unpack_from('<I', d, o)[0] == old, hex(addr)
        struct.pack_into('<I', d, o, new)
    chk_put(0x80066344, 0x24010030, 0x2401001f)
    chk_put(0x80066350, 0x24010052, 0x2401000d)
    chk_put(0x8006635c, 0x24010057, 0x24010017)
    chk_put(0x80066368, 0x24010043, 0x24010001)
    # "<name> dropped <item>!": middle piece from BTL_DROP (a0 reload, a1 in the delay slot)
    chk_put(0x80065de0, 0x27858b5c, 0x3c050000 | (BTL_DROP + 0x8000) >> 16)
    chk_put(0x80065de8, 0, 0x24a50000 | BTL_DROP & 0xffff)
    # ... then "a Heal Floppy" (item_phrase mode 0) instead of the bare item name
    phrase_call(chk_put, 0x80065e1c, 2, 0, 5)
    # overhead command shout "<command>!": the "!" (gp string, now ASCII) was drawn at
    # 12 * (strlen / 2) and the label was 12 * ((strlen + 2) / 2) wide; now at the pixel
    # width, and the label is width + 4 (the "!" and its gap)
    for jal in (0x80063c0c, 0x80063c60):
        chk_put(jal, JAL_STRLEN, _jal('strwidth'))
        chk_put(jal + 4, 0, 0x2405ffff)                              # a1 = -1: whole string
    for k, w in enumerate((0x0010c843, 0x06010003, 0, 0x26020001, 0x0002c843, 0x00191040,
                           0x00591020, 0x00022880)):
        chk_put(0x80063c6c + 4 * k, w, 0x02002821 if k == 0 else 0)  # move a1, s0
    for k, w in enumerate((0x22100002, 0x0010c843, 0x06010003, 0, 0x26020001, 0x0002c843,
                           0x00191040, 0x00591020, 0x00021080)):
        chk_put(0x80063c9c + 4 * k, w, 0x26020004 if k == 0 else 0)  # addiu v0, s0, 4
    assert struct.unpack_from('<I', d, 0x80066408 - base)[0] == 0x8f829524
    code = assemble('''
        lw $a0, -27356($gp)
        lhu $a1, -27364($gp)
        jal {BT}
        lhu $a2, -27362($gp)
        lhu $t0, -27364($gp)
        lw $t1, -27356($gp)
        addu $t0, $t0, $v0
        sh $t0, -27364($gp)
        addu $t1, $t1, $v1
        sw $t1, -27356($gp)
        j 0x8006646c
        nop''', 0x80066408, {'BT': entry('bt_char')})
    assert len(code) <= 0x8006646c - 0x80066408
    d[0x80066408 - base:0x80066408 - base + len(code)] = code
    return d


SPRITE = 0x80109924            # sprite(prim, x, y, u, [sp+0x10] v, w, h): slice of the text page


def sprite_calls(exe):
    """[(call addr, {reg: (instr addr, imm)}, {stack off: value})] for SPRITE calls."""
    out = []
    n = (0x80118000 - EXE_BASE) // 4
    w = struct.unpack_from('<%dI' % n, exe, 0x800)
    for i, x in enumerate(w):
        if x != 0x0c000000 | (SPRITE >> 2) & 0x3ffffff:
            continue
        regs = {}; st = {}
        for k in range(i - 14, i + 2):
            y = w[k]
            if y >> 26 == 9 and (y >> 21) & 31 == 0:
                regs[(y >> 16) & 31] = (EXE_BASE + 4 * k, y & 0xffff)
            if y >> 26 == 0x2b and (y >> 21) & 31 == 29 and (y >> 16) & 31 in regs:
                st[y & 0xffff] = regs[(y >> 16) & 31][1]
        out.append((EXE_BASE + 4 * i, regs, st))
    return out


def patch_yesno(exe):
    """Packed "Yes/No" labels (はいいえ: はい = cells 0-1, いいえ = cells 1-3 overlap).
    English draws "Yes{X:24}No", so every "No" slice moves 12 px right."""
    n = 0
    for at, regs, st in sprite_calls(exe):
        if 7 in regs and st.get(0x14) == 0x24:
            ia, u = regs[7]
            if u in (0x0c, 180, 204):
                struct.pack_into('<I', exe, off(ia), 0x24070000 | (u + 12)); n += 1
    assert n == 7, n
    return exe


def patch_yearday(exe):
    """Menu header "1年 1日" -> "Year 1  Day 1". The labels are slices of text-page
    row 0xe8, which now holds "Year{X:32}Day" (exe.json 8013df78). The two slices
    move left/widen, and both number loops become left-aligned
    (x = 9 * (count - i) + C instead of 9 * (2 - i) + C) so the digits follow
    their word."""
    def chk_put(addr, old, new):
        o = off(addr)
        assert struct.unpack_from('<I', exe, o)[0] == old, hex(addr)
        struct.pack_into('<I', exe, o, new)
    addiu = lambda rt, imm: 0x24000000 | rt << 16 | imm & 0xffff
    addi_v0 = lambda imm: 0x20420000 | imm & 0xffff
    # the label string no longer fits the crowded gp area: load its address with
    # lui/addiu instead (move $a1, $zero goes into the jal delay slot)
    lab = 0x8013df78
    chk_put(0x800be170, 0x2784874c, 0x3c040000 | (lab + 0x8000) >> 16)
    chk_put(0x800be174, 0x00002821, 0x24840000 | lab & 0xffff)
    chk_put(0x800be180, 0x00000000, 0x00002821)
    # "Year" slice: x 7 -> -34, w 12 -> 24 (u 0)
    chk_put(0x800be77c, addiu(5, 7), addiu(5, -34))
    chk_put(0x800be784, addiu(7, 12), addiu(7, 24))
    # "Day" slice: x 44 -> 17, w 12 -> 18, u 12 -> 32
    chk_put(0x800be7bc, addiu(5, 0x2c), addiu(5, 17))
    chk_put(0x800be7c4, addiu(7, 12), addiu(7, 18))
    chk_put(0x800be798, addiu(2, 12), addiu(2, 32))
    # digit loops: day (first loop) starts at x 38, year (second) at x -8
    for sw_at, k_at, old_k, start in ((0x800bea1c, 0x800bea30, 0xf, 38),
                                       (0x800beb7c, 0x800beb90, -0x16, -8)):
        chk_put(sw_at, 0xafa00024, 0x8fa2003c)          # lw $v0, 0x3c($sp) (digit count)
        chk_put(sw_at + 4, addiu(2, 2), 0xafa00024)     # sw $zero, 0x24($sp) (load delay)
        chk_put(k_at, addi_v0(old_k), addi_v0(start - 9))
    return exe


def patch_script_buffers(exe):
    """Script buffers (set up at 0x800f05c8): MAPHEAD 0x8015afb8 (now up to 0x6800
    bytes), DG.SCN header 0x801617b8 (one sector), DG section 0x80161fb8 (up to
    0x3000 bytes, was 0x2000). 0x80164fb8 and the line buffer stay where they were."""
    def put(addr, data):
        exe[off(addr):off(addr) + len(data)] = data
    def chk(addr, word):
        assert struct.unpack_from('<I', exe, off(addr))[0] == word, hex(addr)
    chk(0x800f05e0, 0x24420fb8); put(0x800f05e0, struct.pack('<I', 0x244217b8))
    chk(0x800f05ec, 0x24422fb8); put(0x800f05ec, struct.pack('<I', 0x24421fb8))
    chk(0x800f0630, 0x24072000); put(0x800f0630, struct.pack('<I', 0x24070800))


# ---- name entry (SHOP_REL, loaded at 0x80080800) ----
SHOP_BASE = 0x80080800
NE_UPPER = 'ABCDEFGHIJKLMNOPQRSTUVWXYZ'
NE_LOWER = 'abcdefghijklmnopqrstuvwxyz'
NE_DIGITS = '0123456789'
NE_SYMBOLS = '!?.,\'"-&+/:;()%'
# mode label slices (x, y, w) of the label row: title, then Letters / Numbers / Symbols /
# Back / Done. Mode labels are centred on the Japanese column centre (x 38).
NE_TITLE = 'Name Entry'
NE_MODES = ['Letters', 'Numbers', 'Symbols', 'Back', 'Done']
NE_MODE_Y = [34, 48, 62, 90, 118]


def fw(c):
    """ASCII character -> 2-byte full-width code drawn by pglyph."""
    if c == ' ':
        return 0x8140
    if c.isdigit():
        return 0x824f + ord(c) - 0x30
    if 'A' <= c <= 'Z':
        return 0x8260 + ord(c) - 0x41
    if 'a' <= c <= 'z':
        return LOWER + ord(c) - 0x61
    return {a: k for k, a in FW_SYMS}[c]


def ne_label_widths():
    w = lambda s: sum(font.ADV[c] for c in s)
    return w(NE_TITLE), [w(m) for m in NE_MODES]


def title_lens():
    """Encoded byte lengths of the list titles whose end the SHOP code patches (scn 001)."""
    import json, textenc
    rows = json.load(open(os.path.join(os.path.dirname(__file__), '..', '..', 'script', 'dw', 'scn', '001.json')))
    en = {r['id']: r['en'] for r in rows}
    trade = [r['en'] for r in rows if r['ja'] == 'ほしいものくれるもの']
    assert len(trade) == 1 and en[131] and en[132]
    n = {131: len(textenc.encode_line(en[131])), 132: len(textenc.encode_line(en[132])),
         'trade': len(textenc.encode_line(trade[0]))}
    assert all(v < 30 for v in n.values()), n
    return n


def patch_shop(d):
    """English keyboard for the name entry screen. The grid keeps 2-byte cells
    (full-width codes, drawn as centred ASCII by pglyph); names are converted to and
    from ASCII when the screen copies them, and the limit is NAMELEN cells."""
    base = SHOP_BASE
    def chk_put(addr, old, new):
        o = addr - base
        assert struct.unpack_from('<I', d, o)[0] == old, hex(addr)
        struct.pack_into('<I', d, o, new)
    # rows: 12-byte slots of the Japanese rows (kana rows are no longer referenced)
    slots = [0x800882d4 + 12 * i for i in range(9)] + [0x80088364 + 12 * i for i in range(8)]
    blank = 0x800883c4
    def rows_of(chars):
        return [chars[i:i + 5].ljust(5) for i in range(0, len(chars), 5)]
    layout = [rows_of(NE_UPPER), rows_of(NE_LOWER), rows_of(NE_DIGITS), [], rows_of(NE_SYMBOLS), []]
    tables = [struct.unpack_from('<I', d, 0x800885b0 - base + 4 * t)[0] for t in range(6)]
    k = 0
    for t, rows in enumerate(layout):
        ptrs = []
        for r in rows:
            a = slots[k]; k += 1
            assert a != blank
            d[a - base:a - base + 12] = b''.join(struct.pack('>H', fw(c)) for c in r) + b'\0\0'
            ptrs.append(a)
        ptrs += [blank] * (9 - len(ptrs))
        struct.pack_into('<9I', d, tables[t] - base, *ptrs)
    # length limit 6 -> NAMELEN cells
    chk_put(0x80084c8c, 0x24010005, 0x24010000 | (NAMELEN - 1))
    chk_put(0x80084cc8, 0x24010005, 0x24010000 | (NAMELEN - 1))
    chk_put(0x80084cb4, 0x8022940a, 0x80220000 | (0x9400 + 2 * (NAMELEN - 1)))
    # on entry the cursor goes to strlen/2, pulled back onto the last cell when the name
    # is full (Japanese: == 6 -> 5). Left at 6, a full 8-cell name (renaming after a
    # rebirth) put the cursor past the end: the next letter overran the buffer and the
    # name box loop never ended (hang).
    chk_put(0x800849a4, 0x24010006, 0x24010000 | NAMELEN)
    chk_put(0x80085780, 0x24050006, 0x24050000 | NAMELEN)          # pad name box to NAMELEN cells
    chk_put(0x800858a0, 0x2a01000c, 0x2a010000 | (2 * NAMELEN))     # trailing-space trim scan
    # name box: title slice, then one 12 px slice per cell (Japanese: 6 cells 14 px apart
    # from x 0x3a); NAMELEN cells 12 px apart, centred in the 147 px box, and the
    # underline cursor on the same grid
    x0 = (147 - 12 * NAMELEN) // 2
    chk_put(0x80086414, 0x2042003a, 0x20420000 | x0)
    chk_put(0x80086490, 0x2202000e, 0x2202000c)
    chk_put(0x800864a8, 0x2a410006, 0x2a410000 | NAMELEN)
    chk_put(0x800864bc, 0x000310c0, 0x00031040)     # sll v0,v1,1
    chk_put(0x800864c0, 0x00431022, 0x00431020)     # add v0,v0,v1
    chk_put(0x800864c4, 0x00021040, 0x00021080)     # sll v0,v0,2  (12 * count)
    chk_put(0x800864c8, 0x2042003b, 0x20420000 | (x0 + 1))
    # copies between the stored (ASCII) names and the entry buffer
    for a in (0x80087bb8, 0x80087bd8):
        chk_put(a, 0x0c024500, 0x0c000000 | entry('name_a2s') >> 2 & 0x3ffffff)
    for a in (0x80087e30, 0x80087e50):
        chk_put(a, 0x0c024500, 0x0c000000 | entry('name_s2a') >> 2 & 0x3ffffff)
    # label slices: the title and modes strings are drawn back to back on one row
    tw, mw = ne_label_widths()
    slot = max(mw)
    ents = [(14, 6, tw)] + [(38 - slot // 2, y, slot) for y in NE_MODE_Y]
    struct.pack_into('<18h', d, 0x800885c8 - base, *[v for e in ents for v in e])
    # Storage windows (0x80083528, only for the two item lists): the title slice was 36 px
    # (three kanji) at x + 56; "On Hand" is 39 px. 48 px at x + 50 keeps the centre; the
    # titles are padded to centre in it (scn 131/132).
    chk_put(0x8008376c, 0x20450038, 0x20450032)
    chk_put(0x80083780, 0x24070024, 0x24070030)
    # After loading a list title, the code overwrites the title's end-of-message byte
    # (byte 6 after three kanji; byte 20 after the ten-kana trade header) with a line
    # break in both line-buffer copies, so the box goes on to draw the list rows from the
    # following lines. The English titles end elsewhere: "On Hand" was cut to "On Han"
    # and a shorter title would end the box before its rows.
    n = title_lens()
    for a, o, k in ((0x800828b0, 0x240, 131), (0x800828c0, 0x3c0, 131),
                    (0x8008291c, 0x260, 132), (0x8008292c, 0x3e0, 132),
                    (0x800844dc, 0x240, 'trade'), (0x800844ec, 0x340, 'trade')):
        old = {131: 6, 132: 6, 'trade': 20}[k]
        chk_put(a, 0xa0430000 | (o + old), 0xa0430000 | (o + n[k]))
    return d


def patch_ne_cursor(exe):
    """Cursor box of the name entry mode keys (EXE data used only by SHOP_REL):
    8 pieces (4 corners, top/bottom/left/right edges), x offsets at gp-0x6f74 and
    widths at gp-0x6f6c. Japanese box: 31 px for 24 px labels; English: slot + 7."""
    b = max(ne_label_widths()[1]) + 7
    ox, ow = 0x8013e8b8, 0x8013e8c0
    assert struct.unpack_from('<8b', exe, off(ox)) == (0, 27, 0, 27, 4, 4, 0, 28)
    assert struct.unpack_from('<8b', exe, off(ow)) == (4, 4, 4, 4, 27, 27, 4, 4)
    struct.pack_into('<8b', exe, off(ox), 0, b - 4, 0, b - 4, 4, 4, 0, b - 3)
    struct.pack_into('<8b', exe, off(ow), 4, 4, 4, 4, b - 4, b - 4, 4, 4)


def ne_modes_text():
    """English modes string: one slice per label, all as wide as the widest label,
    each label centred in its slice."""
    _, mw = ne_label_widths()
    slot = max(mw); s = ''
    for i, m in enumerate(NE_MODES):
        x = slot * i + (slot - mw[i]) // 2
        if x:
            s += '{X:%d}' % x
        s += m
    return s


if __name__ == '__main__':
    code = assemble(SRC, CODE, dict(SYMS, FWSYMS=CODE))
    print('code bytes', len(code), 'ends', hex(CODE + len(code)), 'pool', hex(STR_POOL), '-', hex(FREE_END))


# ---- item names inside sentences: article / verb per item ----
ARTICLES = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..', 'translations',
                        'dw', 'item_articles.txt')


def art_kinds():
    k = {}
    for ln in open(ARTICLES, encoding='utf-8'):
        ln = ln.split('#')[0].strip()
        if ln:
            i, kind = ln.split(':')
            k[int(i)] = ART_KINDS.index(kind.strip())
    assert sorted(k) == list(range(128)), 'item_articles.txt must list items 0..127'
    return bytes(k[i] for i in range(128))


def art_data():
    d = bytearray(art_kinds())
    for mode in ART_PREFIX:
        for p in mode:
            assert len(p) < 12
            d += p.encode('ascii').ljust(12, b'\0')
    assert len(d) == ART_BUF - ART
    return bytes(d) + bytes(ART_END - ART_BUF)


# ---- unused Digimon: Panjyamon (63), Gigadramon (64), MetalEtemon (65) ----
# The path table (from/to lists) stops at id 62, so these three read the next table as
# their evolution lists (Panjyamon -> Vegiemon or invalid ids 85/105/194, Gigadramon ->
# Cockatrimon/Tokomon). The table is copied here with three proper rows added.
EVO_PATH_REFS = (0x800c180c, 0x800c1890, 0x800c19e4, 0x800c1bf0, 0x800c2004, 0x800c21dc,
                 0x800ff8d8, 0x801000a8, 0x801004cc)   # lui v0, 0x8014 / addiu v0, v0, -0x71a4
FF = 0xff
EVO_PATH_NEW = {
    # Panjyamon is a Champion in this game (level 4, Champion stats, Noble Mane only on a
    # Rookie): it gets the Ultimates of Leomon, its line in the anime and card game.
    63: (FF, FF, FF, FF, FF, FF, FF, 40, 13, FF, FF),       # -> Andromon, Mamemon
    64: (FF,) * 11,                                         # Gigadramon: Ultimate, no further
    65: (FF,) * 11,                                         # MetalEtemon: Ultimate, no further
}


def evo_path_table(exe):
    t = bytearray(exe[off(EVO_PATH_OLD):off(EVO_PATH_OLD) + 11 * 62])
    for i in range(63, EVO_PATH_N + 1):
        t += bytes(EVO_PATH_NEW[i])
    return bytes(t)


def patch_evo(exe):
    def chk_put(addr, old, new):
        assert struct.unpack_from('<I', exe, off(addr))[0] == old, hex(addr)
        struct.pack_into('<I', exe, off(addr), new)
    t = evo_path_table(exe)
    exe[off(EVO_PATH):off(EVO_PATH) + len(t)] = t
    hi, lo = (EVO_PATH + 0x8000) >> 16, EVO_PATH & 0xffff
    for a in EVO_PATH_REFS:
        chk_put(a - 4, 0x3c028014, 0x3c020000 | hi)
        chk_put(a, 0x24428e5c, 0x24420000 | lo)


def phrase_call(put_chk, at, src_reg, mode, dst_reg):
    """Replace 'sll v1, src, 5; lui v0, 0x8013; addiu v0, v0, 0x364c; addu dst, v0, v1'
    (address of item `src`'s name) by dst = item_phrase(src, mode)."""
    sll = 0x00000000 | src_reg << 16 | 3 << 11 | 5 << 6
    put_chk(at, sll, 0x00002021 | src_reg << 21)                       # move a0, src
    put_chk(at + 4, 0x3c028013, _jal('item_phrase'))
    put_chk(at + 8, 0x2442364c, 0x24050000 | mode)                     # addiu a1, zero, mode
    put_chk(at + 12, 0x00430021 | dst_reg << 11, 0x00400021 | dst_reg << 11)   # move dst, v0


# ---- item pickup box (0x800aed34 window callback) ----
ITEM_PRE = '"Oh! '            # first half of the row-0x24 fragment (exe_d.txt @8012f388)


def item_names():
    import json
    rows = json.load(open(os.path.join(os.path.dirname(ARTICLES), '..', '..', 'script', 'dw',
                                       'exe.json'), encoding='utf-8'))
    by = {int(r['addr'], 16): r['en'] for r in rows}
    return [by[0x8013364c + 32 * i] for i in range(128)]


def item_w():
    """Slice width of the pickup phrase ("It's a Heal Floppy", ART_PREFIX mode 2)."""
    k = art_kinds()
    return max(sum(font.ADV[c] for c in ART_PREFIX[2][k[i]] + n)
               for i, n in enumerate(item_names())) + 2


def patch_itemmsg(exe):
    """The Japanese box shows  [row 0x24, 48 px][item name, 96 px][row 0x24 from u 48, 36 px]
    and places the second half at 12 * strlen(name)/2. English: the first half ('"Oh! ') is
    ITEM_PRE wide, the middle is item_phrase(id, 2) ("It's a Heal Floppy", "They're
    Sunglasses"), rendered and measured in pixels, and the second half ('!"') follows it."""
    def chk_put(addr, old, new):
        assert struct.unpack_from('<I', exe, off(addr))[0] == old, hex(addr)
        struct.pack_into('<I', exe, off(addr), new)
    pre = sum(font.ADV[c] for c in ITEM_PRE)
    iw = item_w()
    x0 = -0x7d
    assert x0 + pre + iw + sum(font.ADV[c] for c in '!"') <= -0x82 + 0x106 - 4, iw   # inside the box
    addiu = lambda rt, imm: 0x24000000 | rt << 16 | imm & 0xffff
    NOPW = 0
    chk_put(0x800aedb4, addiu(7, 0x30), addiu(7, pre))              # first half width
    chk_put(0x800aede4, addiu(5, -0x4d), addiu(5, x0 + pre))        # item phrase x
    chk_put(0x800aedec, addiu(7, 0x60), addiu(7, iw))               # item phrase width
    # the phrase is rendered into the row at both pickup paths (field item / dropped item)
    # and measured by the window callback
    phrase_call(chk_put, 0x800ad31c, 2, 2, 4)
    phrase_call(chk_put, 0x800ad7b0, 2, 2, 4)
    phrase_call(chk_put, 0x800aee00, 2, 2, 4)
    chk_put(0x800aee10, 0x0c024508, 0x0c000000 | entry('strwidth') >> 2 & 0x3ffffff)
    chk_put(0x800aee14, NOPW, addiu(5, -1))                         # end = none (stops at NUL)
    chk_put(0x800aee18, 0x0002c843, 0x00408021)                     # move s0, v0 (pixels)
    for a, w in ((0x800aee1c, 0x04410003), (0x800aee24, 0x24420001), (0x800aee28, 0x0002c843),
                 (0x800aee2c, 0x03208021)):
        chk_put(a, w, NOPW)
    chk_put(0x800aee38, addiu(2, 0x30), addiu(2, pre))              # second half u
    chk_put(0x800aee54, 0x00101040, 0x02001021)                     # move v0, s0
    chk_put(0x800aee58, 0x00501020, NOPW)
    chk_put(0x800aee5c, 0x00021080, NOPW)
    chk_put(0x800aee60, 0x2045ffb3, 0x20450000 | (x0 + pre) & 0xffff)  # addi a1, v0, x0+pre
    # script control code 09 (item name, 0x800f4cb0): copy "a Heal Floppy" instead of the
    # bare name, and take its length
    phrase_call(chk_put, 0x800f4cdc, 17, 0, 5)                      # a1 = phrase (strcpy src)
    chk_put(0x800f4cf8, 0x00111940, 0x3c040000 | (ART_BUF + 0x8000) >> 16)   # lui a0
    chk_put(0x800f4cfc, 0x3c028013, 0x24840000 | ART_BUF & 0xffff)  # addiu a0, a0, lo
    chk_put(0x800f4d00, 0x2442364c, NOPW)
    chk_put(0x800f4d04, 0x00432021, NOPW)


# Bonus try slot machine (gym training, TRN_REL / TRN2_REL): stop(reel, state) runs when a
# reel is stopped and sets how many extra symbols it slides on (state +0xe + reel). Each game
# draws a mode from [0,0,0,0,0,1,1,1,1,2] (rand() % 10): mode 0 slides the last reel off a
# line the player has hit (no win possible), mode 1 slides any reel onto a match but off
# 7-7-7, mode 2 steers every reel onto 7. Unrigged: no slide, a reel stops on the symbol
# after the press, so the result is the player's timing. The payout check reads only the
# final reel positions (7-7-7 100, the gym's own symbol 40, other line 20, none 5).
SLOT_STOP = {'TRN_REL.BIN': (0x8008f970, 0x8008ff2c), 'TRN2_REL.BIN': (0x8008df20, 0x8008e4dc)}


def patch_slots(name, d, base):
    fn, end = SLOT_STOP[name]
    def word(a):
        return struct.unpack_from('<I', d, a - base)[0]
    assert word(fn) == 0x27bdffe0 and word(fn + 0x14) == 0x00808821 and word(fn + 0x18) == 0x00a08021
    assert word(fn + 0x1c) == 0x24010002 and word(fn + 0x24) == 0 and word(end) == 0x8fbf001c
    at = fn + 0x1c
    struct.pack_into('<3I', d, at - base,
                     0x02111021,                                          # addu v0, s0, s1
                     0x10000000 | ((end - (at + 8)) >> 2 & 0xffff),       # b end
                     0xa040000e)                                          # sb zero, 0xe(v0)


def patch_fish(d, base):
    """FISH_REL: "<item> was reeled in!" / "<item> got hooked!" start with the item:
    "A Digi-Trout was reeled in!" (item_phrase mode 1)."""
    def chk_put(addr, old, new):
        assert struct.unpack_from('<I', d, addr - base)[0] == old, hex(addr)
        struct.pack_into('<I', d, addr - base, new)
    for a in (0x8007ca30, 0x8007ca84, 0x8007cdcc, 0x8007ce18):
        phrase_call(chk_put, a, 2, 1, 4)


# ---- sprite slice arguments ----
SLICE_FUNCS = (0x8010423c, 0x80109924)
SLICE_ARGS = {'x': ('r', 5), 'y': ('r', 6), 'w': ('r', 7), 'h': ('s', 0x10), 'u': ('s', 0x14),
              'v': ('s', 0x18), 'pal': ('s', 0x1c)}


def _imm_writer(exe, start, end, reg):
    """Address of the last 'addiu reg, zero, imm' in [start, end) that is the last write of
    reg there (None if the last write is something else)."""
    last = None
    for a in range(start, end, 4):
        w = struct.unpack_from('<I', exe, off(a))[0]
        op = w >> 26
        if op == 0 and w & 63 in (0x20, 0x21, 0x22, 0x23, 0x24, 0x25, 0x26, 0x27, 0x2a, 0x2b,
                                  0x00, 0x02, 0x03, 0x04, 0x06, 0x07, 0x10, 0x12):
            if w >> 11 & 31 == reg: last = None
        elif op in (0x08, 0x09, 0x0a, 0x0b, 0x0c, 0x0d, 0x0e, 0x0f, 0x20, 0x21, 0x23, 0x24, 0x25):
            if w >> 16 & 31 == reg:
                last = a if op == 0x09 and w >> 21 & 31 == 0 else None
    return last


def slice_set(exe, call, **kw):
    """Change constant arguments of the slice call at `call` (jal to a SLICE_FUNCS entry).
    Each argument must be set by an 'addiu reg, zero, imm' before the call (for stack
    arguments: stored by 'sw reg, off(sp)' and used only for that one store)."""
    w = struct.unpack_from('<I', exe, off(call))[0]
    assert w >> 26 == 3 and ((w & 0x3ffffff) << 2 | 0x80000000) in SLICE_FUNCS, hex(call)
    lo = call - 4 * 48
    for k, v in kw.items():
        kind, n = SLICE_ARGS[k]
        if kind == 'r':
            a = _imm_writer(exe, lo, call + 8, n)
        else:
            st = None
            for b in range(lo, call + 8, 4):
                x = struct.unpack_from('<I', exe, off(b))[0]
                if x >> 26 == 0x2b and x >> 21 & 31 == 29 and x & 0xffff == n:
                    st = b
            assert st is not None, (hex(call), k)
            rt = struct.unpack_from('<I', exe, off(st))[0] >> 16 & 31
            a = _imm_writer(exe, lo, st, rt)
            assert a is not None, (hex(call), k)
            uses = 0
            for b in range(a + 4, call + 8, 4):
                x = struct.unpack_from('<I', exe, off(b))[0]
                if x >> 26 == 0x2b and x >> 16 & 31 == rt:
                    uses += 1
                elif x >> 26 == 0x09 and x >> 16 & 31 == rt:
                    break                            # rt rewritten: later stores use the new value
            assert uses == 1, ('shared constant', hex(call), k)
        assert a is not None, (hex(call), k)
        old = struct.unpack_from('<I', exe, off(a))[0]
        struct.pack_into('<I', exe, off(a), old & 0xffff0000 | v & 0xffff)


def _rw(exe, addr, old, new):
    w = struct.unpack_from('<I', exe, off(addr))[0]
    assert w == old, (hex(addr), hex(w), hex(old))
    struct.pack_into('<I', exe, off(addr), new)


def patch_moveset(exe):
    """Move Set page, its WAZA DATA panel and the Move Set Help page (labels.txt rows
    8012ff88..8013012c). English words need wider cells than the 12px kanji codes."""
    # RANG column: u = 72 + 12(r-1) in row 108 -> u = 160 + 24(r-1) in row 120, x 97 w 20
    for a in (0x800c38e0, 0x800c3c50):
        _rw(exe, a, 0x00021080, 0x000210c0)          # sll v0, v0, 3
        _rw(exe, a + 4, 0x20420048, 0x204200a0)      # addi v0, v0, 160
        _rw(exe, a + 12, 0x2402006c, 0x24020078)     # v = 120
    for a in (0x800c3914, 0x800c3c78):
        _rw(exe, a, 0x24050065, 0x24050061)          # x = 97
    for a in (0x800c3918, 0x800c3c80):
        _rw(exe, a, 0x2407000c, 0x24070014)          # w = 20
    # WAZA DATA RANG: u = 36(r-1) -> 40(r-1), x 103 -> 100, w 36 -> 40
    _rw(exe, 0x800c79ec, 0x000310c0, 0x00031080)
    _rw(exe, 0x800c79f4, 0x00021080, 0x000210c0)
    _rw(exe, 0x800c7a20, 0x2045ff9c, 0x2045ff99)
    _rw(exe, 0x800c7a2c, 0x24070024, 0x24070028)
    # WAZA DATA SPEC: condition row drawn at x 84; cells u 84 + 40(s-1), x 100, w 40
    _rw(exe, 0x800c7094, 0x24050084, 0x24050054)
    _rw(exe, 0x800c7a5c, 0x24020084, 0x24020054)     # poison u 84
    _rw(exe, 0x800c7ac0, 0x240200c0, 0x240200cc)     # LCD u 204
    _rw(exe, 0x800c7b30, 0x00031040, 0x00031080)     # (s-2)*40 ...
    _rw(exe, 0x800c7b3c, 0x20420090, 0x2042007c)     # ... + 124
    for a in (0x800c7a88, 0x800c7aec, 0x800c7b68):
        _rw(exe, a, 0x2045ff9c, 0x2045ff99)
    for a, old in ((0x800c7a94, 0x2407000c), (0x800c7af8, 0x24070024), (0x800c7b74, 0x24070018)):
        _rw(exe, a, old, 0x24070028)
    # headers (row 72)
    slice_set(exe, 0x800c3784, w=88)
    slice_set(exe, 0x800c3a68, u=88, w=72)
    slice_set(exe, 0x800c3b94, u=88, w=72)
    slice_set(exe, 0x800c3f5c, u=160, w=76)
    # help box: [square] Button centred under "Help"
    slice_set(exe, 0x800c40ac, x=-136)
    slice_set(exe, 0x800c40ec, x=-121, w=34)
    # help lines: icon drawn over the 12px gap after "Press "
    slice_set(exe, 0x800c3d5c, x=-130 + 30)
    slice_set(exe, 0x800c3d9c, x=-130, w=178)
    slice_set(exe, 0x800c3dd8, w=146)
    slice_set(exe, 0x800c3e18, x=-130 + 148, u=148)
    slice_set(exe, 0x800c3e58, x=-130 + 163, u=160, w=36)
    # Move Set Help text table: (x, y-1, w, u, v) x 12
    tab = [(-114, -65, 158, 0, 24), (66, -65, 12, 160, 24), (-114, -51, 134, 84, 48),
           (-114, -34, 80, 0, 36), (-6, -34, 110, 84, 36), (-90, -20, 136, 84, 48),
           (-102, 2, 188, 0, 60), (-102, 18, 164, 0, 72), (-102, 34, 126, 0, 84),
           (-102, 50, 162, 0, 96), (-102, 66, 162, 0, 96), (-102, 82, 208, 0, 108)]
    old = bytes.fromhex('8effbfff9c000018' '4200bfff3000a818' '8effcdff48008430' '8effdeff54000024'
                        'faffdeff84005424' 'a6ffecff78005430' '9aff0200cc00003c' '9aff120078000048'
                        '9aff220084000054' '9aff3200a8000060' '9aff4200a8000060' '9aff5200d800006c')
    assert exe[off(0x80130ab4):off(0x80130ab4) + 96] == old
    exe[off(0x80130ab4):off(0x80130ab4) + 96] = b''.join(struct.pack('<hhhBB', *t) for t in tab)
    # [circle] icons over the gaps: "and confirm with _ Button." (L2, L4), "with _ Button" (L3)
    for call, x in ((0x800c4518, -114 + 83), (0x800c4558, -6 + 24), (0x800c4598, -90 + 83)):
        slice_set(exe, call, x=x, u=224)
    # suffixes after "is a move its nature can't swap in"
    slice_set(exe, 0x800c4680, x=-102 + 165, u=168, w=46)
    slice_set(exe, 0x800c46c0, x=-102 + 165, u=128, w=66)


def patch_player(exe):
    """Player status page: the rank ("Intermediate") slice is wider, and "Tamer" follows it
    at the rank's pixel width + 3 instead of 12 px per 2 bytes."""
    _rw(exe, 0x800c4d44, 0x24070030, 0x24070040)                     # rank slice w 64
    _rw(exe, 0x800c4d70, 0x0c024508, 0x0c000000 | entry('strwidth') >> 2 & 0x3ffffff)
    _rw(exe, 0x800c4d74, 0, 0x2405ffff)                           # a1 = -1 (to NUL)
    _rw(exe, 0x800c4d78, 0x0002c843, 0x24590003)                     # t9 = width + 3
    _rw(exe, 0x800c4d7c, 0x04410003, 0)
    _rw(exe, 0x800c4d84, 0x24420001, 0)
    _rw(exe, 0x800c4d88, 0x0002c843, 0)
    _rw(exe, 0x800c4dc0, 0x00031040, 0x00601021)                     # x = 40 + t9
    _rw(exe, 0x800c4dc4, 0x00431020, 0)
    _rw(exe, 0x800c4dc8, 0x00021080, 0)
    # tabs: "Digimon Chart" is wider than its 60 px slot; the tab frame is 76 px
    # (frames drawn by 0x800c49c0(x, width, state)): widen the second frame by 12 and move
    # the third and fourth tabs right by 12
    _rw(exe, 0x800c0d3c, 0x2405004c, 0x24050058)
    _rw(exe, 0x800c0d4c, 0x24040005, 0x24040011)
    _rw(exe, 0x800c0d60, 0x24040038, 0x24040044)
    slice_set(exe, 0x800c0ca4, x=-59, w=66)
    slice_set(exe, 0x800c0ce0, x=25, u=126)
    slice_set(exe, 0x800c0d1c, x=76, u=162)
    # "[circle] Select  [cross] Cancel" on the chart, medal and card pages
    for o, s1, x1, s2, x2, sc in ((0x800c569c, 0x800c56dc, 0x800c571c, 0x800c575c, None, 52),
                                  (0x800c5bf4, 0x800c5c74, 0x800c5cb4, 0x800c5d34, None, 40),
                                  (0x800c6098, 0x800c60d8, 0x800c6118, 0x800c6158, None, 40)):
        x = sc - 101 // 2
        slice_set(exe, o, x=x)
        slice_set(exe, s1, x=x + 15, w=30)
        slice_set(exe, x1, x=x + 55)
        slice_set(exe, s2, x=x + 70, w=31)
    # medal page: the shared "Button" slices show a blank cell
    slice_set(exe, 0x800c5c34, w=12)
    slice_set(exe, 0x800c5cf4, w=12)


def patch_chart(exe):
    """Digimon chart, evolution tree view: wider title, 36 px stage cells after it, and the
    Digimon name centred by pixel width (the JP centred by 12 px per 2 bytes)."""
    slice_set(exe, 0x800c23b4, x=-37, w=72)
    _rw(exe, 0x800c2404, 0x20420030, 0x20420048)                     # stage u = 72 + 36(s-1)
    _rw(exe, 0x800c245c, 0x0c024508, 0x0c000000 | entry('strwidth') >> 2 & 0x3ffffff)
    _rw(exe, 0x800c2460, 0, 0x2405ffff)                              # a1 = -1
    _rw(exe, 0x800c2464, 0x0002c843, 0x0002c843)                     # t9 = width / 2
    _rw(exe, 0x800c2468, 0x04410003, 0)
    _rw(exe, 0x800c2470, 0x24420001, 0)
    _rw(exe, 0x800c2474, 0x0002c843, 0)
    _rw(exe, 0x800c24a0, 0x2043fffc, 0x00401821)                     # v1 = width / 2
    _rw(exe, 0x800c24a4, 0x00031040, 0)
    _rw(exe, 0x800c24a8, 0x00431020, 0)
    _rw(exe, 0x800c24ac, 0x00021840, 0)
    _rw(exe, 0x800c24b0, 0x2402ffa4, 0x2402ffbc)                     # x = -68 - width / 2


# ---- strlen used as a width (12 px per 2 bytes) ----
STRLEN = 0x80091420
JAL_STRLEN = 0x0c000000 | STRLEN >> 2 & 0x3ffffff
# sites whose result only feeds 12 px cell arithmetic (slice widths, centring): pxlen
# returns 2 * ceil(pixel width / 12), so the cell maths keeps working for English
PXLEN_SITES = {
    'EXE': (0x800e482c,),
    # (the tournament-name sites in STD/VS are handled by stdnames.py, the VS 8 x 8 text
    # loops by vsfont.py)
    'TRN_REL.BIN': (0x8008af24,),
}
# x = (120 - 6 * strlen) / 2: centred in 120 px -> (120 - pixel width) / 2
CENTRE_SITES = {'STD_REL.BIN': (0x800636c4, 0x8006375c), 'VS_REL.BIN': (0x80064574, 0x800645bc)}


def _jal(name):
    return 0x0c000000 | entry(name) >> 2 & 0x3ffffff


def _strlen_sites(get, put, name):
    for a in PXLEN_SITES.get(name, ()):
        assert get(a) == JAL_STRLEN, (name, hex(a))
        put(a, _jal('pxlen'))
    for a in CENTRE_SITES.get(name, ()):
        for k, w in enumerate((JAL_STRLEN, 0, 0x00021840, 0x00621020, 0x00021840)):
            assert get(a + 4 * k) == w, (name, hex(a + 4 * k))
        for k, w in enumerate((_jal('strwidth'), 0x2405ffff, 0x00401821, 0, 0)):
            put(a + 4 * k, w)                  # strwidth(a0, -1); v1 = width


def patch_strlen_ovl(name, d, base):
    get = lambda a: struct.unpack_from('<I', d, a - base)[0]
    put = lambda a, w: struct.pack_into('<I', d, a - base, w)
    _strlen_sites(get, put, name)


def _name_then_text(exe, jal, sra, xcalc, reg):
    """'<name><text>' on one text-page row: the text was drawn at 12 * ceil(strlen / 2);
    now at the name's pixel width. jal: strlen call; sra: the 'sra t9, v0, 1' that starts
    the rounding (4 words: sra, bgez, nop, addiu, sra); xcalc: the 3-word '* 12' giving a1
    from reg."""
    _rw(exe, jal, JAL_STRLEN, _jal('strwidth'))
    _rw(exe, jal + 4, 0, 0x2405ffff)
    _rw(exe, sra, 0x0002c843, 0x0040c821)                          # t9 = width
    _rw(exe, sra + 4, struct.unpack_from('<I', exe, off(sra + 4))[0], 0)
    _rw(exe, sra + 12, 0x24420001, 0)
    _rw(exe, sra + 16, 0x0002c843, 0)
    _rw(exe, xcalc, 0x00001040 | reg << 16, 0x00002821 | reg << 21)  # move a1, reg
    _rw(exe, xcalc + 4, 0x00401020 | reg << 16, 0)
    _rw(exe, xcalc + 8, 0x00022880, 0)


def patch_strlen_exe(exe):
    get = lambda a: struct.unpack_from('<I', exe, off(a))[0]
    put = lambda a, w: struct.pack_into('<I', exe, off(a), w)
    _strlen_sites(get, put, 'EXE')
    _name_then_text(exe, 0x800ab4a8, 0x800ab4b0, 0x800ab4dc, 3)    # "<partner> has fallen ill!"
    _name_then_text(exe, 0x800cf3fc, 0x800cf404, 0x800cf428, 18)   # same message, second site


def patch_memcard(exe):
    """Memory card screens: the slot number "２" was drawn at x 48 over "スロット１"; the
    English rows start "Slot" with the digit at x 23 and the overwrite string "2:" redraws the colon. "Player ２" moves to 134."""
    n = 0
    for a in range(0x8010b880, 0x8010c340, 4):
        w = struct.unpack_from('<I', exe, off(a))[0]
        if w != 0x278489f0:                                          # addiu a0, gp, "２"
            continue
        x = struct.unpack_from('<I', exe, off(a + 4))[0]
        if x == 0x24050030:
            _rw(exe, a + 4, x, 0x24050017); n += 1
        else:
            # "Player ２": the shared "２" now reads "2:" (it redraws the colon after the slot
            # digit), so this site points at the old BTL "dropped" string, freed by
            # patch_btl, which now holds a plain "2"
            _rw(exe, a, w, 0x27848b5c)                                # addiu a0, gp, 8013e388
            _rw(exe, a + 4, 0x24050084, 0x24050086); n += 1           # "Player 2" at 134
    assert n == 10, n


def patch_vsreg(exe):
    """Memory card screens: the caption slice (x 70, y 33) was 108 px, the width of the longest
    Japanese caption; "Register Battle Digimon" is 111 px: 112 (the frame is 60..188). The
    "Register Battle Digimon" data box indented its two-character labels by 6 px to line them
    up with the three-character ones; the English labels all start at x 0 so "Species" and
    "Move 1" end before the values at x 42."""
    for a in (0x8010af20, 0x8010b0c8, 0x8010b274, 0x8010b398):
        _rw(exe, a, 0x2402006c, 0x24020070)
    for a in (0x8010c380, 0x8010c3dc, 0x8010c428, 0x8010c50c, 0x8010c54c, 0x8010c58c):
        _rw(exe, a, 0x24050006, 0x24050000)


CARD_COPY = 0x80110870
CARD_COPY_SRC = """
    move $v0, $a0
    blez $a2, done
    move $t0, $zero
loop:
    lb $v1, 0($a1)
    nop
    beqz $v1, term
    andi $at, $t0, 1
    sb $v1, 0($v0)
    addiu $a1, $a1, 1
    addiu $t0, $t0, 1
    slt $at, $t0, $a2
    bnez $at, loop
    addiu $v0, $v0, 1
    jr $ra
    nop
term:
    beqz $at, done
    addiu $v1, $zero, 0x20
    sb $v1, 0($v0)
done:
    jr $ra
    nop
"""


def patch_cardtitle(exe):
    """Memory card file title: the builder copies each field (slot digit, name, species,
    location) over a template of full-width spaces and stops at the terminator; an English
    field of odd length left the second byte of a full-width space ("@") behind it. The copy
    routine (only used by the three title builders) now writes an ASCII space there."""
    o = off(CARD_COPY)
    assert struct.unpack_from('<I', exe, o)[0] == 0x27bdfff0
    code = assemble(CARD_COPY_SRC, CARD_COPY)
    import hazards
    assert not hazards.check(code, CARD_COPY)
    assert len(code) <= 0x801108f4 - CARD_COPY
    exe[o:o + len(code)] = code


COND_TABLE = 0x80130bb4         # status page label slices: x, y, w (s16), u, v (u8)


def patch_status_cond(exe):
    """Status page row 48: Discipline gets its full width (42; the bar starts 42 px right of
    the label), so "/" and Life move 6 px along the text row."""
    def ent(a, x, y, w, u, v, nw=None, nu=None, nx=None):
        o = off(a)
        assert struct.unpack_from('<hhhBB', exe, o) == (x, y, w, u, v), hex(a)
        struct.pack_into('<hhhBB', exe, o, nx or x, y, nw or w, nu or u, v)
    ent(COND_TABLE, -138, 34, 48, 72, 48, nw=42, nu=78)          # Life
    ent(COND_TABLE + 8, -126, 64, 36, 24, 48, nw=42, nx=-127)    # Discipline
    slice_set(exe, 0x800c2a74, u=66)                             # "/" (HP and MP rows)
    slice_set(exe, 0x800c2b10, u=66)


def patch_menus(exe):
    """Menu screens: slice arguments and strlen-sized slices (see translations/dw/labels.txt)."""
    def jal_to(addr, old_target, name):
        w = struct.unpack_from('<I', exe, off(addr))[0]
        assert w == 0x0c000000 | old_target >> 2 & 0x3ffffff, hex(addr)
        struct.pack_into('<I', exe, off(addr), 0x0c000000 | entry(name) >> 2 & 0x3ffffff)
    STRLEN = 0x80091420
    # status page: Digimon name in the Type box
    jal_to(0x800c293c, STRLEN, 'pxlen')
    patch_moveset(exe)
    patch_player(exe)
    patch_chart(exe)
    patch_strlen_exe(exe)
    patch_memcard(exe)
    patch_vsreg(exe)
    patch_cardtitle(exe)
    patch_status_cond(exe)
    patch_sleepmenu(exe)
    patch_sortmenu(exe)
    patch_listtab(exe)


MENU_RECS = 0x8013ab9c          # per-menu records, 16 bytes: flag, rows, ..., x, y, w, h (s16 at +8)


def patch_sleepmenu(exe):
    """Bedtime prompt (menu 11): the window showed 84 px of each text row (7 kana);
    "Sleep Without Saving" is 102 px. Rows, highlight and frame grow to 104 + 2 x 10 px
    margins and stay centred on x 160."""
    for a in (0x8010ac34, 0x8010ac6c):              # row slices (0x80109924: w at sp+0x14)
        _rw(exe, a, 0x24020054, 0x24020068)          # w 84 -> 104
        _rw(exe, a + 0x1c, 0x24050076, 0x2405006c)   # x 118 -> 108
    _rw(exe, 0x8010aca8, 0x2404006c, 0x24040062)     # frame x 108 -> 98
    _rw(exe, 0x8010acb0, 0x24060068, 0x2406007c)     # frame w 104 -> 124
    o = off(MENU_RECS + 11 * 16 + 8)
    assert struct.unpack_from('<4h', exe, o) == (118, 106, 84, 12)
    struct.pack_into('<4h', exe, o, 108, 106, 104, 12)


def patch_sortmenu(exe):
    """Item menu > Sort (0x800e83b4): the three orders are drawn at u 192 of the text page
    and shown as 48 px slices (four kanji) in a 72 px window with a 54 px highlight, which
    cut "Battle Order" (61 px) and "Raising Order" (63 px of ink). Slices 63 px (u 192-254,
    rows used only by these labels; 64 would put the quad's right edge at u 256, which wraps
    to 0), window 88, highlight 70: the original 12 / 9 px margins."""
    _rw(exe, 0x800e846c, 0x24020048, 0x24020058)     # window w 72 -> 88
    _rw(exe, 0x800e865c, 0x24070030, 0x2407003f)     # label slice w 48 -> 63
    _rw(exe, 0x800e8690, 0x24060036, 0x24060046)     # highlight w 54 -> 70


LIST_TAB = 108                  # list rows: count column (code 0c), px


def patch_listtab(exe):
    """Line renderer (0x800f3a9c) code 0c, the list-row tab before a count or price: the
    Japanese pads to the next 8-cell (96 px) column in 12 px cells. With proportional
    names the pen is not on a cell boundary, so counts landed anywhere in a 12 px range,
    and the blank fill started at the 4-px group the last letter was in, cutting it.
    English: pad to LIST_TAB px (longest item name: 105 px), filling from the first
    4-px group after the name (the glyph writer already blanks the rest of its group)."""
    o = off(0x800f3b80)
    assert struct.unpack_from('<I', exe, o)[0] == 0x26310001
    assert struct.unpack_from('<I', exe, off(0x800f3c3c))[0] == 0x26310001
    code = assemble('''
        addiu $s1, $s1, 1
        lbu $s2, -1($s1)
        nop
        bnez $s2, have
        nop
        addiu $s2, $zero, {TAB}
    have:
        slt $at, $s0, $s2
        beqz $at, done
        addiu $t0, $s0, 3
        addiu $t1, $zero, -4
        and $t0, $t0, $t1
        subu $v1, $s2, $t0
        blez $v1, set
        lh $v0, 0x34($sp)
        nop
        addu $v0, $v0, $t0
        sh $v0, 0x24($sp)
        lh $v0, 0x38($sp)
        sh $v1, 0x28($sp)
        sh $v0, 0x26($sp)
        addiu $v0, $zero, 12
        sh $v0, 0x2a($sp)
        jal 0x800a5698
        addiu $a0, $sp, 0x24
    set:
        move $s0, $s2
    done:
        j 0x800f3ac0
        nop''', 0x800f3b80, {'TAB': LIST_TAB})
    import hazards
    assert not hazards.check(code, 0x800f3b80)
    assert len(code) <= 0x800f3c3c - 0x800f3b80
    exe[o:o + len(code)] = code
    # list rows padded with full-width spaces to a cell count (0x800ff158: cells - strlen/2;
    # an English name longer than 2 x cells bytes made the count negative and the loop
    # never ended: jukebox titles up to 30 bytes, place names 29, trade items 18) now end
    # with a pixel tab. Jukebox: trailing pad (clears the rest of the row) after "43 " +
    # title (longest 157 px); transport: place name (151 px), then the price; trade:
    # "wanted" item after a 12 px mark (92 px), then the "offered" item.
    for call, cells, px in ((0x800fe6f4, 12, 180), (0x800fe880, 12, 156), (0x800feab4, 8, LIST_TAB)):
        _rw(exe, call, 0x0c000000 | 0x800ff158 >> 2 & 0x3ffffff, 0x0c000000 | entry('pxtab') >> 2 & 0x3ffffff)
        _rw(exe, call - 4, 0x24050000 | cells, 0x24050000 | px)
