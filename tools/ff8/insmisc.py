"""Inserters for the text in script/ff8/misc (see misc.py and docs/ff8-text-engine.md).

Space.  English is longer than Japanese, so the stores are laid out again:
  * exe: the function at 0x8001F5A4 is 1024 nops and `jr ra` (a stub every caller enters at
    its start); it becomes `jr ra; nop` and the 4088 bytes after it hold the card name table
    (moved from 0x8005DA40; its one user, 0x80023A30, is pointed at the copy), the card game
    message table shared by roots 17 and 24 (both carried identical copies at 0x801E7DDC and
    0x801842EC; their code is pointed at the shared one), and the draw point / disc messages
    (the table at 0x80055144 holds u32 offsets, so its strings may lie anywhere).
  * root 4: the copy of menu sub-file 0 at 0x8894 and the location table (moved from 0x9410
    to just after that copy; its two users are repointed) share the space up to 0x9010 and
    0x9410-0xA730 (the 1 KB zero pads that end each block are not referenced).
  * root 10: the five refine help blocks are laid out again over 0x5450-0x97B8, which held
    them and their 1 KB pads; the ten lui/addiu pairs that hold the block starts are updated.
    Each recipe record (8 bytes, tables at REFINE_RECORDS) starts with the u16 offset of its
    string from the block start; those offsets are rewritten for the new string positions.
    A string is "source<02>count<02>result": the popup title is source+count, a line break,
    then result (0x801E8A88, centred in 198 px); the help line is count+result (0x801E635C).
  * root 17: the card names (table at 0x1944: u16 tag, u16 offset from 0x1944) use the old
    name area and the old message table area 0x1AFC-0x1F10.
  * root 7: Rinoa's names and help (offsets from 0x3F48) fill 0x3F48 to the end of the file.
  * root 132 (no code loads it) is rebuilt at any size.
  * fixed fields (G.F. templates, debug labels, the Shift-JIS message) are written in place."""
import json, os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asm, enc, lzs, menu, mipsref

SCRIPT = os.path.join(HERE, '..', '..', 'script', 'ff8', 'misc')
EXE_BASE = 0x8000F800                  # RAM address of exe file offset 0
STUB = 0x8001F5A4
FREE_LO, FREE_HI = STUB + 8, 0x800205A4

def rows(name):
    return json.load(open(os.path.join(SCRIPT, name + '.json'), encoding='utf-8'))

def cstr(x, a):
    return bytes(x[a:x.index(b'\0', a)])

def tr(row, orig):
    if row is None or row.get('keep') or not row.get('en'): return orig
    return enc.encode(row['en'])

def pack(strs):
    blob = bytearray(); where = {}
    for s in sorted(set(strs), key=lambda s: (-len(s), s)):
        i = blob.find(s + b'\0')
        if i < 0: i = len(blob); blob += s + b'\0'
        where[s] = i
    return bytes(blob), where

class Regions:
    """First-fit string placement into free byte ranges of a buffer (with suffix sharing)."""
    def __init__(self, ranges):
        self.ranges = [[a, a, b] for a, b in ranges]    # start, fill, end
        self.data = {}
    def put(self, buf, strs):
        where = {}
        for s in sorted(set(strs), key=lambda s: (-len(s), s)):
            hit = None
            for r in self.ranges:
                i = bytes(buf[r[0]:r[1]]).find(s + b'\0')
                if i >= 0: hit = r[0] + i; break
            if hit is None:
                for r in self.ranges:
                    if r[1] + len(s) + 1 <= r[2]:
                        hit = r[1]; buf[r[1]:r[1] + len(s) + 1] = s + b'\0'; r[1] += len(s) + 1; break
            if hit is None: raise ValueError('no room for %r' % s)
            where[s] = hit
        return where

class ExeArea:
    def __init__(self, exe):
        self.exe = exe; self.pos = FREE_LO
        o = STUB - EXE_BASE
        assert all(b == 0 for b in exe[o:FREE_HI - EXE_BASE]), 'stub is not empty'
        assert struct.unpack_from('<I', exe, FREE_HI - EXE_BASE)[0] == 0x03E00008
        struct.pack_into('<II', exe, o, 0x03E00008, 0)
    def alloc(self, data, align=2):
        self.pos += -self.pos % align
        a = self.pos
        if a + len(data) > FREE_HI: raise ValueError('exe free area full')
        self.exe[a - EXE_BASE:a - EXE_BASE + len(data)] = data
        self.pos += len(data)
        return a

def table16(entries, strs_by_entry):
    """u16 n, n u16 offsets relative to the table start, then the strings (0 = no entry)."""
    n = len(entries)
    blob, where = pack([s for s in strs_by_entry if s is not None])
    head = 2 + 2 * n
    out = struct.pack('<H', n) + b''.join(struct.pack('<H', 0 if s is None else head + where[s]) for s in strs_by_entry)
    return out + blob

# ---------------------------------------------------------------- name entry (root 12)

R12 = 0x801E4000                       # menuitem.ovl load address (it holds the name entry)
NAME_DESC = 0x801EE01C                 # 21 x {u8 max, u8 face, u16 default name, u32 save offset}
# Japanese limits: characters 6, G.F. 8, Boko 2, Griever 8.  Every name field in the save data is
# 12 bytes, so 11 letters is the most it holds; Boko's 2 kana become 4 letters.
NAME_MAX = [11] * 3 + [11] * 16 + [4] + [11]
GLYPH_JAL = 0x801EBD08                 # name window: jal 0x801F16D8 (draw glyph; x,y at 16(sp))
GRID_JAL = 0x801EC09C                  # character grid: the same call, one per letter
GF_NAME_JAL = 0x801E99E4               # G.F. name grid: jal 0x8002C538 (bold text)
BOLD_TEXT, SYS_TEXT = 0x8002C538, 0x8002E8F8   # exe: bold-font / system-font string draw
GF_PITCH = [  # (address, old, new): the G.F. grid's column offset
    (0x801E6230, 0x00063100, 0x00061100),   # cursor:  sll a2,a2,4 -> sll v0,a2,4 (+ addu a2,a2,v0)
    (0x801E62CC, 0x00021100, 0x00021900),   # cursors: sll v0,v0,4 -> sll v1,v0,4 (+ addu v0,v0,v1)
    (0x801E998C, 0x00021100, 0x00021900),   # names:   sll v0,v0,4 -> sll v1,v0,4 (+ addu v0,v0,v1)
]
LINE_JAL = 0x801EBD50                  # name window: jal 0x8002FFF8 (underline sprite; y at 16(sp))
DRAW_GLYPH, DRAW_SPRITE, GLYPH_WIDTH = 0x801F16D8, 0x8002FFF8, 0x8002E3EC

def name_entry(x, area):
    """Room for the English names (Quetzacoatl is 11 letters) and English-looking cells: each
    letter is centred over its 13-pixel underline, and in its slot of the character grid (the
    Japanese glyphs fill the cell, the Latin ones are left-aligned and narrower), and the
    underline sits 2 pixels lower so descenders (g, j, p, q, y) clear it."""
    import asm
    x = bytearray(x)
    def word(a): return struct.unpack_from('<I', x, a - R12)[0]
    def put(a, w): struct.pack_into('<I', x, a - R12, w)
    assert word(GLYPH_JAL) == word(GRID_JAL) == asm.jal(DRAW_GLYPH) and word(LINE_JAL) == asm.jal(DRAW_SPRITE)
    assert word(LINE_JAL + 4) == asm.sw('t0', 16, 'sp')
    old = [x[NAME_DESC - R12 + 8 * k] for k in range(len(NAME_MAX))]
    assert old == [6] * 3 + [8] * 16 + [2] + [8], old
    for k, m in enumerate(NAME_MAX): x[NAME_DESC - R12 + 8 * k] = m
    # glyph: x += max(0, (11 - width) >> 1); the ink of a Latin glyph spans columns 2..width
    a = area.pos + (-area.pos % 4)
    L = lambda k: a + 4 * k
    glyph = asm.assemble(a, [
        asm.addu('t2', 'a0', 'zero'), asm.addu('t3', 'ra', 'zero'),
        asm.jal(GLYPH_WIDTH), asm.addu('a0', 'a2', 'zero'),
        asm.addiu('t4', 'zero', 11), asm.subu('t4', 't4', 'v0'),
        lambda pc: asm.bgez('t4', pc, L(9)), asm.sra('t4', 't4', 1),
        asm.addu('t4', 'zero', 'zero'),                               # (skipped when >= 0)
        asm.lw('t5', 16, 'sp'), asm.addu('a0', 't2', 'zero'),
        asm.addu('t5', 't5', 't4'), asm.sw('t5', 16, 'sp'),
        asm.j(DRAW_GLYPH), asm.addu('ra', 't3', 'zero')])
    ga = area.alloc(glyph, 4); assert ga == a
    line = area.alloc(asm.assemble(area.pos + (-area.pos % 4), [
        asm.lw('t5', 16, 'sp'), asm.nop(), asm.addiu('t5', 't5', 2),
        asm.j(DRAW_SPRITE), asm.sw('t5', 16, 'sp')]), 4)
    put(GLYPH_JAL, asm.jal(ga)); put(GRID_JAL, asm.jal(ga)); put(LINE_JAL, asm.jal(line))
    # G.F. name grid (0x801E9954: 2 columns 81 apart, rows 13 apart; the item menu's G.F. targets
    # and the other G.F. pickers): the names were drawn with the bold menu font, 8 pixels a letter
    # (8 kana fit; "Quetzacoatl" is 88 and ran into the next column).  Draw them with the system
    # font instead, as the character names in the same windows are: 0x8002E8F8 takes the same
    # arguments (OT, primitive pointer, x, y, string, colour -> CLUT 0x3812 + colour * 128).
    assert word(GF_NAME_JAL) == asm.jal(BOLD_TEXT)
    put(GF_NAME_JAL, asm.jal(SYS_TEXT))
    # and 85 pixels between the columns instead of 81, so an 11-letter name in the left column
    # does not read on into the right one (Sabotender, the widest right-column name, still ends
    # inside the window).  Each site computes v * 81 (v = index & 1) as ((v * 5) << 4) + v; one
    # shift now goes to the register the following addu adds, giving (v * 5) + ((v * 5) << 4).
    for a, old, new in GF_PITCH:
        assert word(a) == old, hex(a)
        put(a, new)
    return bytes(x)

R15 = 0x801E6000                       # junction menu overlay load address
JGF_NAME_JAL = 0x801EC5B4              # junctioned-G.F. grid: jal 0x8002C538 (bold text)
JGF_XY = [  # (address, old, new): x = left + 22 + 74 * (index & 1)  ->  left + 5 + 84 * (index & 1)
    (0x801EC550, 0x000510C0, 0x00051080),   # sll v0,a1,3  -> sll v0,a1,2   (4)
    #  0x801EC554  addu v0,v0,a1                                            (5)
    (0x801EC558, 0x00021080, 0x00021080),   # sll v0,v0,2                    (20)
    #  0x801EC55C  addu v0,v0,a1                                            (21)
    (0x801EC560, 0x00021040, 0x00021080),   # sll v0,v0,1  -> sll v0,v0,2   (84)
    (0x801EC564, 0x24420016, 0x24420005),   # addiu v0,v0,22 -> 5
    # y = top + 6 + 11 * row  ->  top + 5 + 10 * row (v1 = 2 * row on entry)
    (0x801EC56C, 0x00661821, 0x00031880),   # addu v1,v1,a2 -> sll v1,v1,2   (8)
    (0x801EC570, 0x00031880, 0x00661821),   # sll v1,v1,2   -> addu v1,v1,a2 (9)
    (0x801EC574, 0x00661823, 0x00661821),   # subu v1,v1,a2 -> addu v1,v1,a2 (10)
    (0x801EC578, 0x24630006, 0x24630005),   # addiu v1,v1,6 -> 5
]

def junction_gf(x):
    """Junction > G.F.: the left window lists the character's junctioned G.F. in two columns
    (0x801EC4C0), drawn with the bold menu font at 8 pixels a letter, 74 apart, which held 8 kana
    but not "Quetzacoatl" or "Pandemonium".  Draw them with the system font (same arguments as
    the bold routine), start the left column 5 pixels from the window's left edge instead of 22, and put
    the columns 84 apart: the widest names (Pandemonium 78, Sabotender 68) then clear each other
    and the window's right edge.  The system font is taller (capitals 8 rows, descenders 3 more),
    so with all 16 junctioned the 8th row ran into the window's bottom edge: rows 10 apart instead
    of 11, one pixel higher, centre the 8 rows in the window (4 pixels above, 5 below)."""
    import asm
    x = bytearray(x)
    def word(a): return struct.unpack_from('<I', x, a - R15)[0]
    def put(a, w): struct.pack_into('<I', x, a - R15, w)
    assert word(JGF_NAME_JAL) == asm.jal(BOLD_TEXT)
    put(JGF_NAME_JAL, asm.jal(SYS_TEXT))
    assert word(0x801EC554) == word(0x801EC55C) == 0x00451021   # addu v0,v0,a1
    for a, old, new in JGF_XY:
        assert word(a) == old, hex(a)
        put(a, new)
    return bytes(x)

# ---------------------------------------------------------------- exe

def cards_exe(exe, area):
    t = 0x4E240; n = struct.unpack_from('<H', exe, t)[0]
    offs = struct.unpack_from('<%dH' % n, exe, t + 2)
    rs = {r['id']: r for r in rows('cards')}
    strs = [tr(rs.get(k), cstr(exe, t + o)) for k, o in enumerate(offs)]
    new = area.alloc(table16(offs, strs))
    # 0x80023A38: lui v0,0x8006 (delay slot)   0x80023A44: addiu v0,v0,-9662 (table + 2)
    a, b = 0x80023A38 - EXE_BASE, 0x80023A44 - EXE_BASE
    assert struct.unpack_from('<I', exe, a)[0] == 0x3C028006 and struct.unpack_from('<I', exe, b)[0] == 0x2442DA42
    x = new + 2; h = ((x + 0x8000) >> 16) & 0xFFFF
    struct.pack_into('<I', exe, a, 0x3C020000 | h)
    struct.pack_into('<I', exe, b, 0x24420000 | ((x - (h << 16)) & 0xFFFF))
    return new

def sysmsg_exe(exe, area):
    t = 0x45944; base = t + EXE_BASE
    rs = {r['id']: r for r in rows('exe_sys')}
    for k in range(9):
        o = struct.unpack_from('<I', exe, t + 4 * k)[0]
        s = tr(rs.get(t + o), cstr(exe, t + o))
        a = area.alloc(s + b'\0', 1)
        struct.pack_into('<I', exe, t + 4 * k, (a - base) & 0xFFFFFFFF)

def card_messages(r17, area):
    """The card game message table (root 17 0x1DDC = root 24 0xEA2EC) built once in the exe."""
    t = 0x1DDC; n = struct.unpack_from('<H', r17, t)[0]
    offs = struct.unpack_from('<%dH' % n, r17, t + 2)
    rs = {r['id']: r for r in rows('cardgame')}
    strs = [None if not o else tr(rs.get(t + o), cstr(r17, t + o)) for o in offs]
    return area.alloc(table16(offs, strs))

# ---------------------------------------------------------------- overlays

def root17(r17, msg_table):
    x = bytearray(r17)
    base = 0x801E6000
    n = mipsref.relocate(x, 0x801E7DDC, 0x801E7E50, msg_table - 0x801E7DDC)
    assert n == 2, n
    T = 0x1944; rs = {r['id']: r for r in rows('cardgame')}
    ents = [struct.unpack_from('<HH', r17, T + 4 * k) for k in range(110)]
    lo, hi = 0x1AFC, 0x1F10
    x[lo:hi] = bytes(hi - lo)
    reg = Regions([(lo, hi)])
    strs = []
    for tag, o in ents:
        a = T + o
        strs.append(b'' if r17[a] == 0 else tr(rs.get(a), cstr(r17, a)))
    where = reg.put(x, strs)
    for k, ((tag, o), s) in enumerate(zip(ents, strs)):
        struct.pack_into('<HH', x, T + 4 * k, tag, where[s] - T)
    return bytes(x)

def root24(r24z, msg_table):
    x = bytearray(lzs.decompress(r24z))
    n = mipsref.relocate(x, 0x801842EC, 0x80184360, msg_table - 0x801842EC)
    assert n == 26, n
    return lzs.compress_best(bytes(x))

def root4(r4, menu0_rows):
    x = bytearray(r4)
    f0 = 0x8894                       # copy of menu sub-file 0 (read through 0x801F1050)
    import inserts
    file0 = inserts.build_file2(r4, f0, menu0_rows)
    if f0 + len(file0) > 0x9010: raise ValueError('root 4 menu copy too long')
    # location table
    P = 0x9410; n = struct.unpack_from('<H', r4, P)[0]
    offs = struct.unpack_from('<%dH' % n, r4, P + 2)
    rs = {r['id']: r for r in rows('places')}
    strs = [tr(rs.get(P + o), cstr(r4, P + o)) for o in offs]
    x[f0:0x9010] = bytes(0x9010 - f0); x[P:0xA730] = bytes(0xA730 - P)
    x[f0:f0 + len(file0)] = file0
    T = f0 + len(file0); T += T & 1
    head = 2 + 2 * n
    reg = Regions([(T + head, 0x9010), (P, 0xA730)])
    where = reg.put(x, strs)
    struct.pack_into('<H', x, T, n)
    for k, s in enumerate(strs): struct.pack_into('<H', x, T + 2 + 2 * k, where[s] - T)
    m = mipsref.relocate(x, 0x801F9410, 0x801F9411, (0x801F0000 + T) - 0x801F9410)
    assert m == 3, m
    return bytes(x)

def root7(r7):
    x = bytearray(r7); R = 0x3F00; S = 0x3F48
    rs = {r['id']: r for r in rows('rinoa')}
    recs = [list(struct.unpack_from('<HH', r7, R + 8 * k)) for k in range(9)]
    strs = []
    for a, b in recs:
        strs += [tr(rs.get(S + a), cstr(r7, S + a)), tr(rs.get(S + b), cstr(r7, S + b))]
    x[S:] = bytes(len(x) - S)
    where = Regions([(S, len(x))]).put(x, strs)
    for k in range(9):
        struct.pack_into('<HH', x, R + 8 * k, where[strs[2 * k]] - S, where[strs[2 * k + 1]] - S)
    return bytes(x)

REFINE_BLOCKS = [0x5450, 0x63E3, 0x79EC, 0x7EEF, 0x8490]
REFINE_RECORDS = [(0x3488, 230), (0x3BB8, 271), (0x4430, 138), (0x4880, 140), (0x4CE0, 238)]
REFINE_END = 0x97B8
REFINE_PAD = 4

def root10(r10):
    x = bytearray(r10); base = 0x801E6000
    rs = {r['id']: r for r in rows('refine')}
    blocks = []
    for s, (rt, rn) in zip(REFINE_BLOCKS, REFINE_RECORDS):
        e = r10.find(b'\0' * 16, s)
        out = bytearray(); a = s; newoff = {}
        for part in bytes(r10[s:e]).split(b'\0'):
            newoff[a - s] = len(out)
            out += tr(rs.get(a), part) + b'\0'; a += len(part) + 1
        blocks.append(bytes(out))
        for k in range(rn):
            old = struct.unpack_from('<H', r10, rt + 8 * k)[0]
            struct.pack_into('<H', x, rt + 8 * k, newoff[old])
    x[REFINE_BLOCKS[0]:REFINE_END] = bytes(REFINE_END - REFINE_BLOCKS[0])
    pos = REFINE_BLOCKS[0]; moved = {}
    for s, blk in zip(REFINE_BLOCKS, blocks):
        if pos + len(blk) + REFINE_PAD > REFINE_END: raise ValueError('refine text does not fit')
        x[pos:pos + len(blk)] = blk
        moved[base + s] = base + pos
        pos += len(blk) + REFINE_PAD
    m = mipsref.remap(x, lambda a: moved.get(a))
    assert m == 10, m
    return bytes(x)

def root132(r):
    n = struct.unpack_from('<H', r, 0)[0]
    offs = struct.unpack_from('<%dH' % n, r, 2)
    rs = {x['off']: x for x in rows('stations')}
    strs = [tr(rs.get(o), cstr(r, o)) for o in offs]
    blob, where = pack(strs)
    head = 2 + 2 * n; head += head & 1
    out = bytearray(struct.pack('<H', n) + b''.join(struct.pack('<H', head + where[s]) for s in strs))
    out += bytes(head - len(out)) + blob
    out += bytes(-len(out) % 4)
    return bytes(out)

def gf_names(x, src):
    x = bytearray(x)
    for r in rows('gf_template'):
        if r['src'] != src or not r.get('en'): continue
        b = enc.encode(r['en'])
        if len(b) > 11: raise ValueError('G.F. name too long: %r' % r['en'])
        x[r['off']:r['off'] + 12] = b + bytes(12 - len(b))
    return bytes(x)

def debug_root25(x):
    x = bytearray(x)
    for r in rows('debug'):
        if r['src'] != 25 or not r.get('en'): continue
        o = r['id'] - 1000; b = r['en'].encode('ascii')
        if len(b) > r['bytes']: raise ValueError('debug label too long: %r' % r['en'])
        x[o:o + r['bytes'] + 1] = b + bytes(r['bytes'] + 1 - len(b))
    return bytes(x)

def debug_root1(z):
    x = bytearray(lzs.decompress(z))
    for r in rows('debug'):
        if r['src'] != 1 or not r.get('en'): continue
        o = r['id']; b = r['en'].encode('cp932')
        if len(b) > r['bytes']: raise ValueError('debug message too long')
        x[o:o + r['bytes']] = b + bytes(r['bytes'] - len(b))
    return lzs.compress_best(bytes(x))

# ---------------------------------------------------------------- menu text: glyph pool
# The menu text routine 0x8002EB1C writes a 24-byte sprite packet per character into the frame's
# primitive pool ({cur, end} at *(0x800821E0); the menu's two pools start at 0x80069218 and
# 0x8006C218, 0x3000 apart, with end = start + 0x2570) and 0x8002A878 only reports an overflow,
# so nothing stops a frame from writing on.  Past `end` there are 0xA00 free bytes, then the
# frame's drawing-environment packets (offset, clip; at end + 0xA00) and, after the second
# block, game data.  Japanese pages fit; English needs a glyph per letter and per space, and a
# Weapons Monthly page turn (two pages, titles padded with spaces to put "n/4" at the right)
# reached ~513 per frame: it overwrote the drawing environment and game data (a crawling page
# turn on hardware-timed emulators, a shifted camera and no control in the field afterwards).
#   * The space (code 0x5F, glyph 0x3F) is a blank cell: it only advances the pen now.
#   * A glyph that would start past end + TEXT_ROOM is dropped (pen still advances), keeping
#     0x300 bytes before the drawing environment for the frame's other primitives.
TEXT_GLYPH = 0x8002EC38                # addu a2,s0,zero: first instruction of the packet
TEXT_WIDTH = 0x8002ED40                # width lookup for a single-byte glyph (t0 = glyph)
PRIM_POOL = 0x800821E0                 # -> {u32 cur, u32 end}
SPACE_GLYPH = 0x5F - 0x20
TEXT_ROOM = 0xA00 - 0x300 - 24

def text_skip_spaces(exe, area):
    o = TEXT_GLYPH - EXE_BASE
    old = struct.unpack_from('<2I', exe, o)
    assert old == (asm.addu('a2', 's0', 'zero'), asm.addiu('v0', 'zero', 5)), [hex(w) for w in old]
    assert struct.unpack_from('<3I', exe, TEXT_WIDTH - EXE_BASE) == \
        (asm.lui('v0', 0x8008), asm.addiu('v1', 'v0', 8696), asm.sra('v0', 't0', 1))
    base = area.pos + (-area.pos % 4)
    code, _ = asm.prog(base, [
        asm.addiu('v0', 'zero', SPACE_GLYPH),
        lambda pc, L: asm.beq('s0', 'v0', pc, L['skip']),
        asm.lui('v0', (PRIM_POOL + 0x8000) >> 16),
        asm.lw('v0', PRIM_POOL & 0xFFFF, 'v0'), asm.nop(),
        asm.lw('v0', 4, 'v0'), asm.nop(),                       # end
        asm.addiu('v0', 'v0', TEXT_ROOM),
        asm.sltu('v0', 'v0', 's2'),                              # packet would start too far
        lambda pc, L: asm.bne('v0', 'zero', pc, L['skip']), asm.nop(),
        asm.j(TEXT_GLYPH + 4), asm.addu('a2', 's0', 'zero'),    # draw: back (v0 = 5 again)
        'skip',
        asm.j(TEXT_WIDTH), asm.addu('t0', 's0', 'zero')])
    at = area.alloc(code, 4); assert at == base
    struct.pack_into('<I', exe, o, asm.j(at))                    # delay slot: addiu v0,zero,5

def apply(b):
    D = b.D
    exe = bytearray(b.exe)
    area = ExeArea(exe)
    cards_exe(exe, area)
    r17 = D.root_file(17)
    msg = card_messages(r17, area)
    sysmsg_exe(exe, area)
    b.new[('r', 12)] = name_entry(D.root_file(12), area)
    import features
    features.apply(b, area)
    text_skip_spaces(exe, area)
    b.exe = bytes(exe)
    b.notes.append('exe free area: %d of %d bytes used' % (area.pos - FREE_LO, FREE_HI - FREE_LO))
    b.new[('r', 17)] = root17(r17, msg)
    b.new[('r', 24)] = root24(D.root_file(24), msg)
    import inserts
    b.new[('r', 4)] = root4(D.root_file(4), inserts.menu_rows('000000'))
    b.new[('r', 7)] = root7(D.root_file(7))
    b.new[('r', 10)] = root10(D.root_file(10))
    b.new[('r', 132)] = root132(D.root_file(132))
    b.new[('r', 15)] = junction_gf(b.new.get(('r', 15), D.root_file(15)))
    b.new[('r', 23)] = gf_names(D.root_file(23), 23)
    b.new[('r', 22)] = gf_names(b.new.get(('r', 22), D.root_file(22)), 22)
    b.new[('r', 25)] = debug_root25(D.root_file(25))
    b.new[('r', 1)] = debug_root1(D.root_file(1))
