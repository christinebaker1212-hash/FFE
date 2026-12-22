"""Code changes of the FF9 build.  Every routine is checked for R3000 load-delay mistakes (asm.check_load_delay)."""
import os, struct, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'ff8'))
import asm as A

EXE = 0x80010000; OV = 0x800A9800; MENU = 0x801EDF00

def word(f, base, at, old, new):
    """Replace one instruction, checking the one that is there."""
    o = at - base; w = struct.unpack_from('<I', f.b, o)[0]; assert w == old, '%08X: %08X' % (at, w)
    struct.pack_into('<I', f.b, o, new)

def guard(p, a, b, n):
    """at = 1 if packet pointer p lies in the last 0x300 bytes of the current frame's sprite pool.
    80076618 frame number, 80076624 / 80076628 the two pools, one behind the other."""
    return [A.lui('at', 0x8007), A.lw(a, 0x6624, 'at'), A.lw(b, 0x6628, 'at'), A.lbu('at', 0x6618, 'at'), A.subu(a, b, a),
            lambda pc, L: A.beq('at', 'zero', pc, L['g%d' % n]), A.nop(), A.addu(b, b, a),
            'g%d' % n, A.subu(b, b, p), A.addiu(b, b, -1), A.sltiu('at', b, 0x300)]

def apply(F, at):
    """Patch the files; new code goes to the resident area from address at.  Returns the first free address."""
    exe = F['exe']
    # typing speeds: the English has 2.17 glyphs for each Japanese one, so every setting types that much faster
    for k in range(8): v = exe.b[0x5E12C + k]; exe.b[0x5E12C + k] = min(255, round(v * 2.17))

    # glyph routine 80050F5C: no sprite for a glyph without pixels (space), nor when the pool is nearly full, only its advance
    code, L = A.prog(at, guard('t4', 'a0', 'v1', 1) + [
        lambda pc, L: A.bne('at', 'zero', pc, L['skip']), A.nop(),
        A.srl('at', 'v0', 16), A.andi('at', 'at', 15),
        lambda pc, L: A.beq('at', 'zero', pc, L['skip']), A.or_('t0', 't7', 't0'),
        A.j(0x80050F78), A.sw('t0', 0, 't4'),
        'skip', A.j(0x80050FC8), A.nop()])
    word(exe, EXE, 0x80050F70, A.or_('t0', 't7', 't0'), A.j(at)); word(exe, EXE, 0x80050F74, A.sw('t0', 0, 't4'), 0)
    exe.b[at - EXE:at - EXE + len(code)] = code; at += len(code)

    # the same in the two routines of the battle windows: 8002B970 and 800292AC
    code, L = A.prog(at, guard('t0', 'a0', 'v0', 2) + [
        lambda pc, L: A.bne('at', 'zero', pc, L['skip']), A.nop(),
        lambda pc, L: A.beq('t4', 'zero', pc, L['skip']), A.lui('a0', 0x40),
        A.j(0x8002B9B4), A.ori('a0', 'a0', 0xFFFF),
        'skip', lambda pc, L: A.beq('t7', 'zero', pc, L['ret']), A.addiu('v0', 't6', 1),
        A.sw('v0', 0, 't7'),
        'ret', A.jr('ra'), A.addu('v0', 't0', 'zero')])
    word(exe, EXE, 0x8002B9AC, A.lui('a0', 0x40), A.j(at)); word(exe, EXE, 0x8002B9B0, A.ori('a0', 'a0', 0xFFFF), 0)
    exe.b[at - EXE:at - EXE + len(code)] = code; at += len(code)
    code, L = A.prog(at, guard('t1', 'a0', 'v0', 3) + [         # a1 = table entry, t5 = x, a3 = text
        lambda pc, L: A.bne('at', 'zero', pc, L['skip']), A.nop(),
        A.srl('at', 'a1', 16), A.andi('at', 'at', 15),
        lambda pc, L: A.beq('at', 'zero', pc, L['skip']), A.nop(),
        A.sw('v1', -12, 't0'), A.addiu('v0', 'zero', 4), A.j(0x80029370), A.addiu('v1', 't5', 1),
        'skip', A.srl('a0', 'a1', 28), A.addiu('t5', 't5', 1), A.addu('t5', 't5', 'a0'),
        A.lbu('a0', 0, 'a3'), A.addiu('v0', 'zero', 255),
        lambda pc, L: A.beq('a0', 'v0', pc, L['end']), A.nop(),
        A.j(0x80029318), A.nop(),
        'end', A.j(0x80029404), A.nop()])
    word(exe, EXE, 0x80029368, A.sw('v1', -12, 't0'), A.j(at)); word(exe, EXE, 0x8002936C, A.addiu('v1', 't5', 1), 0)
    exe.b[at - EXE:at - EXE + len(code)] = code; at += len(code)

    # names in the battle status list: up to the end mark instead of six letters (Beatrix)
    word(exe, EXE, 0x8002B6BC, A.slti('v0', 's1', 6), A.slti('v0', 's1', 8))

    # battle: the scene file gets 0x2800 bytes instead of 0x2000, taken from the background's 0x6000 (largest: 0x5294)
    b = F[11]
    word(b, OV, 0x800AC0A8, A.addiu('v0', 'v0', 0x7800), A.addiu('v0', 'v1', 0x2800))      # v1 = scene
    word(b, OV, 0x800AC0B0, A.addiu('v0', 'v0', 0x6000), A.addiu('v0', 'v0', 0x5800))
    word(b, OV, 0x800AC9A8, A.addiu('v0', 'zero', 0x2000), A.addiu('v0', 'zero', 0x2800))

    # battle command window: 108 wide instead of 66 (longest name 93), the labels sliding out of it likewise
    o = 0x800FB490 - OV; assert struct.unpack_from('<HH', b.b, o) == (66, 72); struct.pack_into('<H', b.b, o, 108)
    word(b, OV, 0x800EF290, A.addiu('v0', 'zero', 62), A.addiu('v0', 'zero', 104))
    return at
