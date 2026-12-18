"""Gameplay conveniences added on request (not in the Japanese release).

  * Magic > Battle (arrange): Triangle sorts the character's magic by type.  The kernel's magic
    list is already ordered by type (attack 1-20, recovery 21-28, support 29-35, status 36-48,
    the rest after), so the stock is sorted by magic id; empty slots go last and the sort is
    stable.  The command's help line names the button.
  * Magic > discard prompt: names the character the menu shows (struct byte +8: Laguna, Kiros
    or Ward in the dreams) instead of the main-party member whose struct it is.
  * Switch: Junction Exchange (Square), see junction_exchange().

Code goes in the exe's free area (insmisc.ExeArea), which stays resident; overlays reach it
through a jal that replaces one of their own calls."""
import os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import asm

SAVEMAP = 0x80076098
CHAR_BASE = SAVEMAP + 0x490            # 8 character structs of 152 bytes
CHAR_SIZE = 152
CHAR_MAGIC = 0x10                      # 32 x (u8 magic id, u8 count)
CHAR_SHOWN = 0x08                      # the character the struct stands for (8-10 in the dreams)
PLAY_SE = 0x80030CCC                   # menu sound: a0 = 1 move, 2 confirm, 3 cancel

def hi16(a):
    """High half for lui when the low half is added as a signed immediate."""
    return ((a + 0x8000) >> 16) & 0xFFFF

def words(x, base, a, n):
    return list(struct.unpack_from('<%dI' % n, x, a - base))

def put_words(x, base, a, ws):
    struct.pack_into('<%dI' % len(ws), x, a - base, *ws)

def mul152(dst, src, tmp=None):
    """dst = src * 152 (dst != src): ((src * 5) * 4 - src) * 8."""
    return [asm.sll(dst, src, 2), asm.addu(dst, dst, src), asm.sll(dst, dst, 2),
            asm.subu(dst, dst, src), asm.sll(dst, dst, 3)]

# ---------------------------------------------------------------- magic menu (root 13)

R13 = 0x801E6000                       # magic menu overlay load address
DISCARD_AT = 0x801EB044                # builds "Discard all of {0A:27}'s {0A:26}." (000800 8028)

def magic_discard_name(x):
    """The prompt named the owner by character-struct index ({0A:27} = 0x80020E28(index)), so in
    Laguna's dreams it showed the main-party member whose struct the dream character uses.  Every
    other name in the Magic menu comes from the struct's byte +8 (equal to the index outside the
    dreams; Laguna, Kiros or Ward inside them).  Pass that byte instead.  The extra load takes
    the slot of `addiu a2,a2,0x6098` (folded into the two loads' offsets); `addu a1,s0,zero`
    moves up out of the jal's delay slot."""
    old = [0x3C10801F, 0x2610CF78, 0x3C068007, 0x24C66098, 0x92630069, 0x92670068, 0x00031840,
           0x00071080, 0x00471021, 0x00021080, 0x00471023, 0x000210C0, 0x00621821, 0x00661821,
           0x906604A0, asm.jal(R13), 0x02002821]
    new = ([asm.lui('s0', 0x801F), asm.addiu('s0', 's0', -12424), asm.lui('a2', 0x8007),
            asm.addu('a1', 's0', 'zero'), asm.lbu('v1', 105, 's3'), asm.lbu('a3', 104, 's3'),
            asm.sll('v1', 'v1', 1)] + mul152('v0', 'a3') +
           [asm.addu('v0', 'v0', 'a2'),                   # v0 = 0x80070000 + 152 * index
            asm.addu('v1', 'v1', 'v0'),
            asm.lbu('a2', (CHAR_BASE + CHAR_MAGIC) & 0xFFFF, 'v1'),   # magic id of the slot
            asm.jal(R13),
            asm.lbu('a3', (CHAR_BASE + CHAR_SHOWN) & 0xFFFF, 'v0')])  # the character shown
    assert len(new) == len(old)
    assert words(x, R13, DISCARD_AT, len(old)) == old
    put_words(x, R13, DISCARD_AT, new)

ARRANGE_DRAW = 0x801EA36C              # state 73 (Battle arrange, list): jal 0x801E6F34 (draw)
ARRANGE_FN = 0x801E6F34
TRIANGLE = 0x10                        # s5 = buttons pressed this frame, s3 = menu task

def sort_magic_code(base):
    """sort_magic(a0 = character index): stable insertion sort of the 32 (id, count) slots by
    id, empty slots (id 0) last.  Leaf routine, t registers only."""
    S = CHAR_BASE + CHAR_MAGIC
    return asm.prog(base, mul152('t0', 'a0') + [
        asm.lui('t1', hi16(S)), asm.addiu('t1', 't1', S & 0xFFFF),
        asm.addu('t0', 't0', 't1'),                          # t0 = slot 0
        asm.addiu('t1', 'zero', 1),                          # i
        'outer',
        asm.sll('t2', 't1', 1), asm.addu('t2', 't2', 't0'),  # t2 = &slot[j], j = i
        asm.lhu('t3', 0, 't2'), asm.nop(),                   # x
        asm.andi('t4', 't3', 0xFF),
        lambda pc, L: asm.bne('t4', 'zero', pc, L['k1']), asm.nop(),
        asm.addiu('t4', 'zero', 0x100),
        'k1',
        'inner',
        lambda pc, L: asm.beq('t2', 't0', pc, L['place']), asm.nop(),
        asm.lhu('t5', -2, 't2'), asm.nop(),
        asm.andi('t6', 't5', 0xFF),
        lambda pc, L: asm.bne('t6', 'zero', pc, L['k2']), asm.nop(),
        asm.addiu('t6', 'zero', 0x100),
        'k2',
        asm.slt('t7', 't4', 't6'),
        lambda pc, L: asm.beq('t7', 'zero', pc, L['place']), asm.nop(),
        asm.sh('t5', 0, 't2'),
        lambda pc, L: asm.beq('zero', 'zero', pc, L['inner']), asm.addiu('t2', 't2', -2),
        'place',
        asm.sh('t3', 0, 't2'),
        asm.addiu('t1', 't1', 1), asm.slti('t7', 't1', 32),
        lambda pc, L: asm.bne('t7', 'zero', pc, L['outer']), asm.nop(),
        asm.jr('ra'), asm.nop()])

def magic_sort(x, area):
    base = area.pos + (-area.pos % 4)
    code, _ = sort_magic_code(base)
    sort_at = area.alloc(code, 4); assert sort_at == base
    base = area.pos + (-area.pos % 4)
    hook, _ = asm.prog(base, [
        asm.addiu('sp', 'sp', -24), asm.sw('ra', 16, 'sp'),
        asm.jal(ARRANGE_FN), asm.nop(),                      # the call this replaces
        asm.andi('v0', 's5', TRIANGLE),
        lambda pc, L: asm.beq('v0', 'zero', pc, L['done']), asm.nop(),
        # [92] = the character on screen.  Not loaded in the jal's delay slot: a load lands one
        # instruction late, so the routine's first instruction would read the old a0.
        asm.lbu('a0', 92, 's3'),
        asm.jal(sort_at), asm.nop(),
        asm.jal(PLAY_SE), asm.addiu('a0', 'zero', 2),
        'done',
        asm.lw('ra', 16, 'sp'), asm.nop(),
        asm.jr('ra'), asm.addiu('sp', 'sp', 24)])
    hook_at = area.alloc(hook, 4); assert hook_at == base
    assert words(x, R13, ARRANGE_DRAW, 2) == [asm.jal(ARRANGE_FN), asm.addiu('a0', 'zero', 1)]
    put_words(x, R13, ARRANGE_DRAW, [asm.jal(hook_at)])
    return sort_at

# ---------------------------------------------------------------- switch menu (root 6)

R6 = 0x801E6000                        # party switch overlay (root 6) load address
SWITCH_DRAW = 0x801E738C               # switch screen, per frame: jal 0x801E6CD4 (cursor draw)
SWITCH_DRAW_FN = 0x801E6CD4
SWITCH_PICKED = 0x801E6DEC             # (task) -> character under the cursor (255 = empty)
SWITCH_SWAP = 0x801E6E48               # (task, held, other) -> 1 when the swap is allowed and made
RECALC = 0x801F5BD4                    # root 4: recompute one character (as the Junction menu does)
SET_HP = 0x801F603C                    # root 4: (character, HP) -> save data and menu cache
MENU_CACHE = 0x801FB008                # root 4: 32 bytes a character, +10 = max HP
SQUARE = 0x80
# the junction data of a character struct: magic stock (0x10-0x4F), commands (0x50-0x52),
# abilities (0x54-0x57), junctioned G.F. (0x58-0x59), junction slots (0x5C-0x6E)
JUNCTION_BYTES = (0x10, 0x6F)
JUNCTION_SKIP = (0x53, 0x5A, 0x5B)

def junction_exchange(x, area):
    """Switch: with a character picked up (Circle), Square on another one exchanges their junction
    data: G.F., stocked magic, commands, abilities and junctions.  On the same side (two party
    members, or two reserves) only the junction data moves; across sides the two also change
    places, through the screen's own swap routine, so a character the story keeps in (or out of)
    the party cannot be moved and the buzzer sounds as for Circle.  Both characters are then
    recomputed as after a junction change, and HP above the new maximum is lowered to it."""
    lo, hi = JUNCTION_BYTES
    base = area.pos + (-area.pos % 4)
    swap, _ = asm.prog(base, mul152('t0', 'a0') + mul152('t1', 'a1') + [
        asm.lui('t2', hi16(CHAR_BASE)), asm.addiu('t2', 't2', CHAR_BASE & 0xFFFF),
        asm.addu('t0', 't0', 't2'), asm.addu('t1', 't1', 't2'),
        asm.addiu('t3', 'zero', lo),
        'loop'] + sum([[asm.addiu('t4', 'zero', k),
                        lambda pc, L: asm.beq('t3', 't4', pc, L['skip']), asm.nop()]
                       for k in JUNCTION_SKIP], []) + [
        asm.addu('t5', 't0', 't3'), asm.addu('t6', 't1', 't3'),
        asm.lbu('t7', 0, 't5'), asm.lbu('t8', 0, 't6'), asm.nop(),
        asm.sb('t8', 0, 't5'), asm.sb('t7', 0, 't6'),
        'skip',
        asm.addiu('t3', 't3', 1), asm.slti('t4', 't3', hi),
        lambda pc, L: asm.bne('t4', 'zero', pc, L['loop']), asm.nop(),
        asm.jr('ra'), asm.nop()])
    swap_at = area.alloc(swap, 4); assert swap_at == base
    base = area.pos + (-area.pos % 4)
    clamp, _ = asm.prog(base, [                               # (character): HP <= max HP
        asm.sll('t0', 'a0', 5), asm.lui('t1', hi16(MENU_CACHE)),
        asm.addiu('t1', 't1', MENU_CACHE & 0xFFFF), asm.addu('t0', 't0', 't1'),
        asm.lh('a1', 10, 't0')] + mul152('t2', 'a0') + [
        asm.lui('t3', hi16(CHAR_BASE)), asm.addu('t2', 't2', 't3'),
        asm.lhu('t4', CHAR_BASE & 0xFFFF, 't2'), asm.nop(),
        asm.slt('t5', 'a1', 't4'),
        lambda pc, L: asm.beq('t5', 'zero', pc, L['ok']), asm.nop(),
        asm.j(SET_HP), asm.nop(),
        'ok', asm.jr('ra'), asm.nop()])
    clamp_at = area.alloc(clamp, 4); assert clamp_at == base
    base = area.pos + (-area.pos % 4)
    hook, _ = asm.prog(base, [
        asm.addiu('sp', 'sp', -32), asm.sw('ra', 16, 'sp'), asm.sw('s0', 20, 'sp'), asm.sw('s2', 24, 'sp'),
        asm.jal(SWITCH_DRAW_FN), asm.nop(),                  # the call this replaces
        asm.andi('v0', 's4', SQUARE),
        lambda pc, L: asm.beq('v0', 'zero', pc, L['done']), asm.nop(),
        asm.lbu('v0', 56, 's1'), asm.nop(),                  # a character is picked up
        lambda pc, L: asm.beq('v0', 'zero', pc, L['done']), asm.nop(),
        asm.jal(SWITCH_PICKED), asm.addu('a0', 's1', 'zero'),
        asm.addu('s2', 'v0', 'zero'), asm.lbu('s0', 57, 's1'),
        asm.addiu('v0', 'zero', 255),
        lambda pc, L: asm.beq('s2', 'v0', pc, L['buzz']), asm.nop(),
        lambda pc, L: asm.beq('s0', 'v0', pc, L['buzz']), asm.nop(),
        lambda pc, L: asm.beq('s0', 's2', pc, L['buzz']), asm.nop(),
        asm.lbu('v0', 42, 's1'), asm.lbu('v1', 66, 's1'), asm.nop(),
        lambda pc, L: asm.beq('v0', 'v1', pc, L['exch']), asm.nop(),
        asm.addu('a0', 's1', 'zero'), asm.addu('a1', 's0', 'zero'),
        asm.jal(SWITCH_SWAP), asm.addu('a2', 's2', 'zero'),
        lambda pc, L: asm.beq('v0', 'zero', pc, L['buzz']), asm.nop(),
        'exch',
        asm.addu('a0', 's0', 'zero'), asm.jal(swap_at), asm.addu('a1', 's2', 'zero'),
        asm.jal(RECALC), asm.addu('a0', 's0', 'zero'),
        asm.jal(RECALC), asm.addu('a0', 's2', 'zero'),
        asm.jal(clamp_at), asm.addu('a0', 's0', 'zero'),
        asm.jal(clamp_at), asm.addu('a0', 's2', 'zero'),
        asm.jal(PLAY_SE), asm.addiu('a0', 'zero', 2),
        lambda pc, L: asm.beq('zero', 'zero', pc, L['done']), asm.sb('zero', 56, 's1'),
        'buzz',
        asm.jal(PLAY_SE), asm.addiu('a0', 'zero', 5),
        'done',
        asm.lw('ra', 16, 'sp'), asm.lw('s0', 20, 'sp'), asm.lw('s2', 24, 'sp'),
        asm.jr('ra'), asm.addiu('sp', 'sp', 32)])
    hook_at = area.alloc(hook, 4); assert hook_at == base
    assert words(x, R6, SWITCH_DRAW - 4, 3) == [asm.addu('a0', 's1', 'zero'), asm.jal(SWITCH_DRAW_FN),
                                               asm.addiu('a1', 'zero', 1)]
    put_words(x, R6, SWITCH_DRAW, [asm.jal(hook_at)])

# ---------------------------------------------------------------- apply

def apply(b, area):
    D = b.D
    r13 = bytearray(b.new.get(('r', 13), D.root_file(13)))
    magic_discard_name(r13)
    magic_sort(r13, area)
    b.new[('r', 13)] = bytes(r13)
    r6 = bytearray(b.new.get(('r', 6), D.root_file(6)))
    junction_exchange(r6, area)
    b.new[('r', 6)] = bytes(r6)
