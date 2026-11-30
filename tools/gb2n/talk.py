"""FF2 native people scripts (docs/ff2-native.md): what each of FF2's people routines (0E/9923,
0E/9A23: one per person id) does, written by us from the disassembly as short scripts for the native
interpreter (src/talk.s). A script reads the person's 24 bytes of script data (FF2's $7B00, from the
user's ROM: 0E/8200 / 0E/8300) and the save's switches, sets the answers to keywords and key items
($7B20 / $7B30) and returns the message id. The ROM's jump tables say which routine each person uses;
the build matches them to these scripts by the routine's address and reports any it does not know.

Ops (bytes): see OPS. Jump targets are labels (strings in the list)."""

OPS = dict(RET=0x00, IFS=0x01, IFC=0x02, MAP=0x03, EV=0x04, SET=0x05, SHOW=0x06, HIDE=0x07, BTL=0x08,
           IFNOMAIN=0x09, POKE=0x0A, IFBIT=0x0B, IFNBIT=0x0C, GOTO=0x0D, ADDITEM=0x0E, GUEST=0x0F,
           SONG=0x10, OR=0x11, AND=0x12, EOR=0x13, SET44=0x14, IFFULL=0x15, CLR=0x16, EVV=0x17,
           SPECIAL=0xFF)
SELF = 0xFF                 # HIDE SELF: the person talked to

# ---- the routines (by their address in bank 14), from the disassembly
R = {}
R[0x9AA3] = [('RET', 0)]                     # no routine (person $00)
R[0x9B55] = [('RET', 0)]                     # generic: slot 0
R[0xA37A] = [('RET', 0)]
R[0xA3C4] = [('RET', 0)]
R[0xA3ED] = [('RET', 0)]
R[0x9C30] = [('HIDE', SELF), ('BTL', 1), ('RET', 0)]          # a monster: hidden, a battle
R[0x9F62] = [('HIDE', SELF), ('RET', 0)]
R[0x9F44] = [('EV', 1), ('RET', 0)]          # an event (slot 1), words slot 0
# townsfolk whose words follow the story (switches tested in order)
R[0xA308] = [('IFS', 0x50, 'a'), ('RET', 0), 'a', ('IFS', 0xC3, 'b'), ('RET', 1), 'b', ('IFS', 0x51, 'c'),
             ('RET', 2), 'c', ('IFC', 0x38, 'd'), ('RET', 3), 'd', ('IFC', 0x39, 'e'), ('RET', 4),
             'e', ('IFC', 0x20, 'f'), ('RET', 5), 'f', ('IFC', 0x25, 'g'), ('RET', 6), 'g',
             ('IFC', 0x03, 'h'), ('RET', 7), 'h', ('IFS', 0x04, 'i'), ('RET', 8), 'i', ('IFS', 0x05, 'j'),
             ('RET', 9), 'j', ('RET', 10)]
R[0xA37E] = [('IFC', 0x33, 'a'), ('RET', 0), 'a', ('IFC', 0x2B, 'b'), ('RET', 1), 'b', ('RET', 2)]
R[0xA398] = [('IFC', 0x1A, 'a'), ('RET', 0), 'a', ('IFC', 0x23, 'b'), ('RET', 1), 'b', ('IFC', 0x51, 'd'),
             ('IFC', 0x39, 'd'), ('RET', 2), 'd', ('RET', 3)]
R[0xA3C8] = [('IFC', 0x41, 'a'), ('RET', 0), 'a', ('IFC', 0x29, 'b'), ('RET', 1), 'b', ('IFC', 0x1D, 'c'),
             ('RET', 2), 'c', ('RET', 3)]
R[0xA3F1] = [('IFC', 0x41, 'a'), ('RET', 0), 'a', ('RET', 1)]
# $01 Hilda (Altair throne room)
R[0x9AA4] = [('IFS', 0x50, 'a'), ('MAP', 1, 1), ('MAP', 2, 0x11), ('MAP', 0x14, 2), ('RET', 0),
             'a', ('IFC', 0x08, 'b'), ('RET', 3),
             'b', ('IFS', 0xC3, 'c'), ('MAP', 5, 2), ('MAP', 6, 3), ('MAP', 7, 0x14), ('MAP', 8, 5), ('RET', 4),
             'c', ('IFS', 0x51, 'd'), ('MAP', 0x0A, 3), ('RET', 9),
             'd', ('IFS', 0x09, 'e'), ('IFNOMAIN', 'e0'), ('POKE', 0x62F5, 0x80), ('SHOW', 0x09), ('RET', 0x0C),
             'e0', ('RET', 0x0B),
             'e', ('IFC', 0x13, 'f'), ('MAP', 0x0E, 3), ('MAP', 0x0F, 6), ('MAP', 0x10, 7), ('RET', 0x0D),
             'f', ('IFC', 0x2B, 'g'), ('RET', 0x11),
             'g', ('IFC', 0x0C, 'h'), ('RET', 0x12),
             'h', ('RET', 0x13)]
# $03 Hilda (her room)
R[0x9B59] = [('IFC', 0x25, 'a'), ('RET', 0), 'a', ('IFNOMAIN', 'b'), ('EV', 2), ('RET', 1), 'b', ('RET', 3)]
# $04 Hilda (camp)
R[0x9B76] = [('IFC', 0x17, 'a'), ('MAP', 1, 1), ('RET', 0), 'a', ('RET', 2)]


def assemble(prog, base):
    """a script -> bytes (jump targets absolute, little-endian)"""
    labels, pos = {}, 0
    for it in prog:
        if isinstance(it, str): labels[it] = base + pos; continue
        pos += size(it)
    out = bytearray()
    for it in prog:
        if isinstance(it, str): continue
        op = it[0]
        out.append(OPS[op])
        for a in it[1:]:
            if isinstance(a, str):
                v = labels[a]; out += bytes([v & 0xFF, v >> 8])
            elif op == 'POKE' and a > 0xFF:
                out += bytes([a & 0xFF, (a >> 8) - 0x60])
            else:
                out.append(a)
    return bytes(out)


def size(it):
    n = 1
    for a in it[1:]:
        n += 2 if isinstance(a, str) or (it[0] == 'POKE' and a > 0xFF) else 1
    return n


def jump_tables(rom):
    """person id -> routine address (0E/9923 for ids < $80, 0E/9A23 for the rest)"""
    b = rom.bank(14)
    return [b[0x1923 + 2 * i] | b[0x1924 + 2 * i] << 8 if i < 128 else
            b[0x1A23 + 2 * (i - 128)] | b[0x1A24 + 2 * (i - 128)] << 8 for i in range(256)]


def script_data(rom):
    """the 24 bytes of each person's script data (0E/8200, 0E/8300 pointers)"""
    b = rom.bank(14)
    out = bytearray()
    for i in range(256):
        t = 0x0200 if i < 128 else 0x0300
        j = i & 0x7F
        p = (b[t + 2 * j] | b[t + 2 * j + 1] << 8) - 0x8000
        out += b[p:p + 24]
    return bytes(out)


def build(rom, base):
    """(pointer table 512 bytes, scripts blob at base + 512, unknown routines)"""
    jt = jump_tables(rom)
    blobs, where = bytearray(), {}
    for addr in sorted(R):
        where[addr] = base + 512 + len(blobs)
        blobs += assemble(R[addr], where[addr])
    unknown = sorted(set(a for a in jt if a not in R))
    tab = bytearray()
    for i in range(256):
        a = jt[i] if jt[i] in where else 0x9B55
        tab += bytes([where[a] & 0xFF, where[a] >> 8])
    return bytes(tab), bytes(blobs), unknown
