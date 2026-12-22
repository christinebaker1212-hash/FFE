"""Code changes of the FF9 build.  Every routine is checked for R3000 load-delay mistakes (asm.check_load_delay)."""
import os, struct, sys
sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'ff8'))
import asm as A
import labels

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

    # key item list: names behind the open parchment (176 x 128 at x = word 801F8D48, y 72) are not drawn, so that the
    # sprite pool has room for its text.  clip = x + 0x2002 while such a name is drawn, else 0
    clip = at; at += 8
    lo = (clip & 0xFFFF) - (0x10000 if clip & 0x8000 else 0); hi = (clip + 0x8000) >> 16
    code, L = A.prog(at, [A.lui('t0', 0x8020), A.lbu('t1', -0x72BC, 't0'), A.lw('t0', -0x72B8, 't0'),
        lambda pc, L: A.beq('t1', 'zero', pc, L['plain']), A.lui('t1', hi), A.addiu('t0', 't0', 0x2002),
        A.sw('t0', lo, 't1'), A.sw('ra', lo + 4, 't1'), A.jal(0x8002B7BC), A.nop(),
        A.lui('t1', hi), A.lw('ra', lo + 4, 't1'), A.sw('zero', lo, 't1'), A.jr('ra'), A.nop(),
        'plain', A.j(0x8002B7BC), A.nop()])
    word(F[55], MENU, 0x801F2AB4, A.jal(0x8002B7BC), A.jal(at)); exe.b[at - EXE:at - EXE + len(code)] = code; at += len(code)

    # the same in the two routines of the battle windows: 8002B970 and 800292AC
    code, L = A.prog(at, guard('t0', 'a0', 'v0', 2) + [
        lambda pc, L: A.bne('at', 'zero', pc, L['skip']), A.nop(),
        A.lui('at', hi), A.lw('v0', lo, 'at'), A.addiu('a0', 't5', 0x2000),
        lambda pc, L: A.beq('v0', 'zero', pc, L['ok']), A.subu('a0', 'a0', 'v0'),
        A.sltiu('at', 'a0', 157), lambda pc, L: A.beq('at', 'zero', pc, L['ok']), A.addiu('a0', 'v1', -74),
        A.sltiu('at', 'a0', 120), lambda pc, L: A.bne('at', 'zero', pc, L['skip']), A.nop(),
        'ok', lambda pc, L: A.beq('t4', 'zero', pc, L['skip']), A.lui('a0', 0x40),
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
    # the status screen copies the command names to its stack: use the shared copy instead (labels are repointed later)
    st = F[56]; word(st, MENU, 0x801EE748, A.andi('v0', 'v1', 3), A.sw('v1', 0x260, 'sp')); word(st, MENU, 0x801EE74C, A.beq('v0', 'zero', 0x801EE74C, 0x801EE7AC), A.j(0x801EE7E0))
    word(st, MENU, 0x801EE750, A.addiu('a0', 'sp', 0x260), A.addu('s1', 'zero', 'zero')); word(st, MENU, 0x801EE8BC, A.addiu('v0', 'sp', 0x260), A.lw('v0', 0x260, 'sp'))

    # COMMAND boxes of the status and ability screens: 70 pixels of text
    word(st, MENU, 0x801EE7E4, A.addiu('v0', 'zero', 0x42), A.addiu('v0', 'zero', 83)); word(st, MENU, 0x801EE81C, A.addiu('v0', 'v0', 0xE4), A.addiu('v0', 'v0', 213))
    word(st, MENU, 0x801EE800, A.addiu('v0', 'zero', 0x48), A.addiu('v0', 'zero', 65)); word(st, MENU, 0x801EE80C, A.addiu('s0', 'zero', 6), A.addiu('s0', 'zero', 5))
    word(st, MENU, 0x801EE8B0, A.addiu('s0', 's0', 15), A.addiu('s0', 's0', 14))                # the experience points stay clear
    word(st, MENU, 0x801EE88C, A.addiu('a0', 'a0', 12), A.addiu('a0', 'a0', 7)); ab = F[51]
    word(ab, MENU, 0x801EE830, A.addiu('v0', 'zero', 0x8E), A.addiu('v0', 'zero', 133)); word(ab, MENU, 0x801EE844, A.addiu('v0', 'zero', 0x46), A.addiu('v0', 'zero', 82))
    word(ab, MENU, 0x801EF2C4, A.addiu('a0', 'a0', 8), A.addiu('a0', 'a0', 7))

    word(F[52], MENU, 0x801F0C60, A.addiu('a0', 'v0', 0x8C), A.addiu('a0', 'v0', 0x92))          # "Slow": right-aligned by its number of letters

    # small menu font 8002A018: its own pitch for every character, small letters from tile row 2 (labels.py)
    t = labels.pitches() + bytes([7]) * 128; exe.b[at - EXE:at - EXE + 256] = t; hi = at + 0x8000 >> 16; lo = (at & 0xFFFF) - (at & 0x8000) * 2
    word(exe, EXE, 0x8002A0D4, A.sltiu('v0', 'v0', 26), A.sltiu('v0', 'v0', 30)); word(exe, EXE, 0x8002A0E8, A.addiu('v1', 'v0', -64), A.addiu('v1', 'v0', -32))
    new = [A.lbu('v0', 0, 'a3'), A.addu('v1', 't2', 'zero'), A.lui('at', hi), A.addu('at', 'at', 'v0'), A.lbu('v0', lo, 'at'), A.sh('t3', -2, 't1'),
           A.sh('a1', 0, 't1'), A.addu('t3', 't3', 'v0')]
    new += [A.j(0x8002A1E0), A.nop()] + [A.nop()] * 5; new = struct.pack('<15I', *new); A.check_load_delay(new, 0x8002A1A4); word(exe, EXE, 0x8002A1A8, 0, 0)
    exe.b[0x1A1A4:0x1A1A4 + 60] = new; at += 256
    word(F[57], MENU, 0x801F44E4, A.sb('v0', 4, 's0'), A.sb('v0', 5, 's0'))         # "Slot 1"

    # save menu: the place name of a slot may have 27 letters instead of 13 (28 bytes are stored); the work copy of the
    # whole "area/room" stops at its buffer's 37 letters
    sv = F[57]; word(sv, MENU, 0x801F90C8, A.slti('v0', 's2', 13), A.slti('v0', 's2', 27))
    code, L = A.prog(at, [A.sltiu('at', 'a2', 38), lambda pc, L: A.bne('at', 'zero', pc, L['ok']), A.nop(), A.addiu('a2', 'zero', 37),
                          'ok', A.j(0x80015D00), A.nop()])
    word(sv, MENU, 0x801F9050, A.jal(0x80015D00), A.jal(at)); exe.b[at - EXE:at - EXE + len(code)] = code; at += len(code)
    # card title: a name without a Shift-JIS copy (world map regions) is converted from its glyph codes; v1 keeps to 15 letters
    code, L = A.prog(at, [A.lbu('v0', 0, 'a1'), A.nop(), A.sltiu('at', 'v0', 0x81), lambda pc, L: A.beq('at', 'zero', pc, L['plain']), A.nop(),
        lambda pc, L: A.bne('v0', 'zero', pc, L['end']), A.nop(),
        A.lui('a1', 0x8006), A.lw('a1', 0x7CD4, 'a1'), A.nop(), A.lw('a1', 0x1C, 'a1'), A.nop(), A.lw('a1', 0x80C, 'a1'),
        'end', A.lbu('v0', 0, 'a0'), A.nop(), lambda pc, L: A.bne('v0', 'zero', pc, L['end']), A.addiu('a0', 'a0', 1), A.addiu('a0', 'a0', -1), A.addiu('v1', 'zero', 15),
        'next', A.lbu('v0', 0, 'a1'), A.addiu('a1', 'a1', 1),
        lambda pc, L: A.beq('v0', 'zero', pc, L['done']), A.sltiu('at', 'v0', 74), lambda pc, L: A.beq('at', 'zero', pc, L['done']), A.nop(),
        A.addiu('at', 'zero', 47), lambda pc, L: A.beq('v0', 'at', pc, L['put']), A.addiu('a2', 'zero', 0x8144 - 0x10000),
        A.addiu('at', 'zero', 15), lambda pc, L: A.beq('v0', 'at', pc, L['put']), A.addiu('a2', 'zero', 0x8140 - 0x10000),
        A.sltiu('at', 'v0', 48), lambda pc, L: A.bne('at', 'zero', pc, L['put']), A.addiu('a2', 'v0', 0x8260 - 16 - 0x10000), A.addiu('a2', 'v0', 0x8281 - 48 - 0x10000),
        'put', A.srl('at', 'a2', 8), A.sb('at', 0, 'a0'), A.sb('a2', 1, 'a0'), A.addiu('v1', 'v1', -1), lambda pc, L: A.bne('v1', 'zero', pc, L['next']), A.addiu('a0', 'a0', 2),
        'done', A.jr('ra'), A.sb('zero', 0, 'a0'), 'plain', A.j(0x8006305C), A.nop()])
    word(sv, MENU, 0x801F9444, A.jal(0x8006305C), A.jal(at)); exe.b[at - EXE:at - EXE + len(code)] = code; at += len(code)
    # title of the memory card file and the names of the "next disc" files, Shift-JIS
    for a, ja, en in ((0x801F4330, 'ＦＦ９／ファイル００／００：００／', 'ＦＦ９／Ｆｉｌｅ００／００：００／'),
                      *((0x801F4318 - 24 * k, 'ＤＩＳＣ　%s～スタート' % n, 'ＤＩＳＣ%s～Ｓｔａｒｔ' % n) for k, n in enumerate('１２３４'))):
        a -= MENU; ja, en = ja.encode('cp932'), en.encode('cp932'); assert sv.b[a:a + len(ja)] == ja and len(en) <= len(ja); sv.b[a:a + len(ja)] = en.ljust(len(ja), b'\0')
    return at
