"""Code changes of the FF9 build.  Every routine is checked for R3000 load-delay mistakes (asm.check_load_delay)."""
import os, struct, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'ff8'))
import asm as A

EXE = 0x80010000; OV = 0x800A9800; MENU = 0x801EDF00

def word(f, base, at, old, new):
    """Replace one instruction, checking the one that is there."""
    o = at - base; w = struct.unpack_from('<I', f.b, o)[0]; assert w == old, '%08X: %08X' % (at, w)
    struct.pack_into('<I', f.b, o, new)

def apply(F, at):
    """Patch the files; new code goes to the resident area from address at.  Returns the first free address."""
    exe = F['exe']
    # typing speeds: the English has 2.17 glyphs for each Japanese one, so every setting types that much faster
    for k in range(8): v = exe.b[0x5E12C + k]; exe.b[0x5E12C + k] = min(255, round(v * 2.17))

    # glyph routine 80050F5C: no sprite for a glyph without pixels (space), only its advance
    code, L = A.prog(at, [
        A.srl('at', 'v0', 16), A.andi('at', 'at', 15),
        lambda pc, L: A.beq('at', 'zero', pc, L['skip']), A.or_('t0', 't7', 't0'),
        A.j(0x80050F78), A.sw('t0', 0, 't4'),
        'skip', A.j(0x80050FC8), A.nop()])
    word(exe, EXE, 0x80050F70, A.or_('t0', 't7', 't0'), A.j(at)); word(exe, EXE, 0x80050F74, A.sw('t0', 0, 't4'), 0)
    exe.b[at - EXE:at - EXE + len(code)] = code; at += len(code)

    # names in the battle status list: up to the end mark instead of six letters (Beatrix)
    word(exe, EXE, 0x8002B6BC, A.slti('v0', 's1', 6), A.slti('v0', 's1', 8))

    # battle: the scene file gets 0x2800 bytes instead of 0x2000, taken from the background's 0x6000 (largest: 0x5294)
    b = F[11]
    word(b, OV, 0x800AC0A8, A.addiu('v0', 'v0', 0x7800), A.addiu('v0', 'v1', 0x2800))      # v1 = scene
    word(b, OV, 0x800AC0B0, A.addiu('v0', 'v0', 0x6000), A.addiu('v0', 'v0', 0x5800))
    word(b, OV, 0x800AC9A8, A.addiu('v0', 'zero', 0x2000), A.addiu('v0', 'zero', 0x2800))
    return at
