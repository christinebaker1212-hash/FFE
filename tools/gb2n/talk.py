"""FF2 native people scripts (docs/ff2-native.md): what each of FF2's people routines (0E/9923,
0E/9A23: one per person id) does, written by us from the disassembly as short scripts for the native
interpreter (src/talk.s). A script reads the person's 24 bytes of script data (FF2's $7B00, from the
user's ROM: 0E/8200 / 0E/8300) and the save's switches, sets the answers to keywords and key items
($7B20 / $7B30) and returns the message id. The ROM's jump tables say which routine each person uses;
the build matches them to these scripts by the routine's address and reports any it does not know.

Ops (bytes): see OPS. Jump targets are labels (strings in the list)."""

OPS = dict(RET=0x00, IFS=0x01, IFC=0x02, MAP=0x03, EV=0x04, SET=0x05, SHOW=0x06, HIDE=0x07, BTL=0x08,
           IFNOMAIN=0x09, POKE=0x0A, IFBIT=0x0B, IFNBIT=0x0C, GOTO=0x0D, ADDITEM=0x0E, GUEST=0x0F,
           SONG=0x10, OR=0x11, AND=0x12, EOR=0x13, SET44=0x14, IFFULL=0x15, CLR=0x16, EVV=0x17, IFNPC=0x18, ADDU=0x19, REMOVE=0x1A, END=0x1B, NOP=0x1C,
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

# $05 Hilda (Fynn throne room)
R[0x9B8B] = [('IFBIT', 0x1B, 0x08, 'a'), ('MAP', 1, 8), ('MAP', 2, 9), ('MAP', 3, 0x0A), ('MAP', 4, 0x0B),
             ('MAP', 5, 0x0E), ('MAP', 6, 0x0F), ('RET', 0),
             'a', ('IFBIT', 0x1B, 0x20, 'b'), ('RET', 7),
             'b', ('IFC', 0x19, 'c'), ('RET', 8),
             'c', ('IFC', 0x45, 'd'), ('MAP', 0x0A, 0x0A), ('MAP', 0x0B, 0x0B), ('RET', 9),
             'd', ('IFC', 0x46, 'e'), ('MAP', 0x0D, 0x0B), ('MAP', 0x0E, 0x0C), ('RET', 0x0C),
             'e', ('IFC', 0x29, 'f'), ('MAP', 0x10, 0x0B), ('MAP', 0x11, 0x0C), ('RET', 0x0F),
             'f', ('IFC', 0x1D, 'g'), ('MAP', 0x13, 4), ('RET', 0x12),
             'g', ('MAP', 0x15, 0x0D), ('RET', 0x14)]
# $07 Cid (Poft)
R[0x9C3F] = [('IFS', 0x51, 'a'), ('MAP', 1, 3), ('MAP', 2, 5), ('RET', 0),
             'a', ('IFC', 0x01, 'b'), ('MAP', 4, 3), ('MAP', 5, 5), ('MAP', 6, 7), ('RET', 3),
             'b', ('IFC', 0x39, 'c'), ('RET', 7), 'c', ('RET', 8)]
# $08 Minwu (Altair throne room): the canoe, then he joins
R[0x9C82] = [('IFS', 0x50, 'a'), ('MAP', 1, 1), ('RET', 0),
             'a', ('ADDITEM', 0x02, 'full'), ('HIDE', 0x08), ('GUEST', 4), ('SONG', 0x4A), ('RET', 3),
             'full', ('RET', 2)]
# $09 Minwu (the king's room)
R[0x9CB2] = [('IFC', 0x01, 'a'), ('MAP', 1, 3), ('MAP', 2, 5), ('MAP', 3, 6), ('MAP', 4, 7), ('RET', 0),
             'a', ('MAP', 6, 3), ('RET', 5)]
# $0A Minwu (sealed tower)
R[0x9CDF] = [('EV', 1), ('RET', 0)]
# $0B Gordon (Altair exterior)
R[0x9CE8] = [('IFS', 0xC3, 'a'), ('MAP', 1, 1), ('MAP', 2, 2), ('MAP', 3, 3), ('MAP', 5, 0x11), ('RET', 0),
             'a', ('MAP', 6, 3), ('RET', 4)]
# $0C Gordon (Kashuon keep): joins
R[0x9D15] = [('HIDE', 0x0C), ('GUEST', 6), ('SONG', 0x4A), ('RET', 0)]
# $0D Gordon (Altair throne room)
R[0x9D29] = [('IFC', 0x25, 'b'), ('IFBIT', 0x1B, 0x04, 'a'), ('MAP', 1, 0x0A), ('MAP', 2, 0x0B), ('RET', 0),
             'a', ('RET', 3),
             'b', ('IFC', 0x03, 'c'), ('RET', 4), 'c', ('MAP', 6, 0x0B), ('RET', 5)]

R[0x9D60] = [('RET', 0)]                     # $0E Gordon (camp)
# $0F Gordon (Fynn throne room)
R[0x9D64] = [('IFBIT', 0x1B, 0x08, 'a'), ('MAP', 1, 8), ('MAP', 2, 9), ('MAP', 3, 0x0F), ('RET', 0),
             'a', ('IFC', 0x19, 'b'), ('RET', 4), 'b', ('IFC', 0x45, 'c'), ('RET', 5),
             'c', ('IFC', 0x46, 'd'), ('MAP', 7, 0x0C), ('RET', 6), 'd', ('IFC', 0x29, 'e'), ('RET', 8),
             'e', ('IFC', 0x1D, 'f'), ('MAP', 0x0A, 4), ('RET', 9), 'f', ('MAP', 0x0C, 0x0D), ('RET', 0x0B)]
R[0x9DCE] = [('MAP', 1, 1), ('RET', 0)]      # $10 Paul (Altair)
# $11 Paul (Semitt Falls): the slaves freed
R[0x9DD8] = [('HIDE', 0x33), ('HIDE', 0x33), ('HIDE', 0x33), ('HIDE', 0x33), ('HIDE', 0x11), ('HIDE', 0x21), ('SHOW', 0x22), ('SET', 0x84), ('SET', 0x85),
             ('SET', 0x86), ('SET', 0x87), ('RET', 0)]
# $12 Paul (Fynn)
R[0x9E13] = [('IFC', 0x41, 'a'), ('MAP', 7, 0x0F), ('RET', 0), 'a', ('IFC', 0x29, 'b'), ('MAP', 2, 0x0C), ('RET', 1),
             'b', ('IFC', 0x26, 'c'), ('RET', 3), 'c', ('IFC', 0x1D, 'd'), ('MAP', 5, 4), ('RET', 4), 'd', ('RET', 6)]
# $13 Josef
R[0x9E55] = [('IFC', 0x21, 'a'), ('MAP', 1, 1), ('MAP', 2, 2), ('MAP', 3, 3), ('MAP', 4, 5), ('RET', 0),
             'a', ('MAP', 6, 2), ('MAP', 7, 3), ('MAP', 8, 5), ('MAP', 9, 0x14), ('MAP', 0x0A, 6), ('RET', 5)]
R[0x9E9A] = [('HIDE', 0x14), ('POKE', 0x6000, 1), ('RET', 0)]     # $14 (Leila, Paloom: the ship)
R[0x9EA8] = [('RET', 1)]                     # $15
R[0x9EDD] = [('HIDE', 0x17), ('SPECIAL', 2, 0), ('SONG', 0x4A), ('RET', 0)]   # $17 Leila (Fynn castle 1F)
# $18 Leila (Fynn throne room)
R[0x9EED] = [('IFC', 0x45, 'a'), ('RET', 0), 'a', ('IFC', 0x29, 'b'), ('RET', 1),
             'b', ('IFC', 0x1D, 'c'), ('MAP', 3, 4), ('RET', 2), 'c', ('MAP', 5, 0x0D), ('RET', 4)]
# $19 Ricard (Leviathan)
R[0x9F1E] = [('MAP', 1, 8), ('MAP', 2, 9), ('MAP', 3, 0x0B), ('MAP', 4, 0x0A), ('MAP', 5, 0x1D), ('RET', 0)]
R[0x9F40] = [('RET', 0)]                     # $1A dark knight (Bafsk)
R[0x9F4D] = [('IFNOMAIN', 'a'), ('EV', 1), ('RET', 0), 'a', ('RET', 2)]    # $3E

R[0x9F56] = [('RET', 0)]                     # $1C
R[0x9F5A] = [('IFNOMAIN', 'a'), ('EV', 1), ('RET', 0), 'a', ('RET', 2)]    # $1D dark knight (Palamecia)
# $20 the king (Altair)
R[0x9F6B] = [('IFS', 0x50, 'a'), ('RET', 0), 'a', ('IFS', 0x09, 'b'), ('MAP', 2, 1), ('MAP', 3, 2), ('MAP', 4, 3),
             ('RET', 1), 'b', ('IFC', 0x01, 'c'), ('MAP', 6, 5), ('MAP', 7, 6), ('MAP', 8, 7), ('RET', 5),
             'c', ('RET', 9)]
R[0x9FB4] = [('IFC', 0x13, 'a'), ('RET', 0), 'a', ('IFS', 0x37, 'b'), ('RET', 1), 'b', ('RET', 2)]  # $22 Nelly
# $25 the wyvern (Deist)
R[0x9FCE] = [('IFBIT', 0x1B, 0x02, 'a'), ('MAP', 1, 0x0A), ('MAP', 2, 0x0B), ('RET', 0),
             'a', ('IFNBIT', 0x1B, 0x04, 'b'), ('RET', 7),
             'b', ('IFFULL', 'c'), ('MAP', 5, 0x0A), ('MAP', 6, 0x0B), ('RET', 4), 'c', ('RET', 3)]
R[0xA009] = [('POKE', 0x6004, 4), ('EV', 1), ('RET', 0)]          # $26 Cid (Paul's house)
R[0xA017] = [('SHOW', 0x1C), ('HIDE', 0x02), ('HIDE', SELF), ('RET', 0)]   # $27 Cid (Dreadnought)
R[0xA024] = [('ADDITEM', 0x06, 'full'), ('SHOW', 0x24), ('HIDE', 0x2B), ('SONG', 0x47), ('RET', 1),
             'full', ('RET', 0)]            # $2B the Goddess's Bell sign
R[0xA041] = [('MAP', 1, 0x0F), ('RET', 0)]   # $2E Fynn's secret passage
R[0xA04B] = [('MAP', 1, 1), ('RET', 0)]      # $30
R[0xA055] = [('IFFULL', 'a'), ('MAP', 2, 1), ('RET', 1), 'a', ('RET', 0)]  # $31 Scott
R[0xA068] = [('MAP', 1, 0x13), ('MAP', 2, 1), ('RET', 0)]          # $32 Dreadnought guard
R[0xA078] = [('RET', 0)]                     # $33 slaves
R[0xA07C] = [('IFS', 0xC3, 'a'), ('MAP', 1, 1), ('MAP', 2, 2), ('MAP', 3, 0x14), ('RET', 0), 'a', ('RET', 4)]  # $34 Tobul
R[0xA09D] = [('IFS', 0x23, 'a'), ('MAP', 1, 1), ('MAP', 2, 3), ('RET', 0), 'a', ('MAP', 4, 1), ('MAP', 5, 3),
             ('RET', 3)]                    # $35 rebel spy (Bafsk)
R[0xA0C4] = [('IFC', 0x13, 'a'), ('RET', 0), 'a', ('HIDE', 0x36), ('RET', 1)]   # $36
R[0xA0D8] = [('IFFULL', 'a'), ('MAP', 2, 0x17), ('RET', 1), 'a', ('RET', 0)]  # $38 Sunfire holder
R[0xA0EB] = [('IFC', 0x02, 'a'), ('RET', 0), 'a', ('MAP', 2, 0x18), ('RET', 1)]  # $39 Dreadnought core
R[0xA100] = [('ADDITEM', 0x09, 'full'), ('HIDE', 0x3A), ('SONG', 0x47), ('RET', 1), 'full', ('RET', 0)]  # $3A
R[0xA118] = [('IFC', 0x25, 'a'), ('MAP', 1, 0x1A), ('RET', 0), 'a', ('RET', 2)]  # $3B life spring
R[0xA12D] = [('BTL', 1), ('RET', 0)]         # $3C, $5F guards (a battle)

# $3F Gottos: the Fynn rebels return
R[0xA137] = [('HIDE', 0x3F), ('EOR', 0x12, 0x11), ('CLR', 0x5F), ('SHOW', 0x05), ('SHOW', 0x0F), ('SET', 0x12),
             ('SHOW', 0x92), ('SHOW', 0x93), ('SHOW', 0x94), ('SHOW', 0x95), ('OR', 0x52, 0xC0),
             ('POKE', 0x6053, 0xFF), ('POKE', 0x6054, 0xFF), ('OR', 0x55, 0x03), ('OR', 0x5A, 0x0E),
             ('EV', 1), ('RET', 0)]
R[0xA195] = [('IFC', 0x59, 'a'), ('EV', 1), ('RET', 0), 'a', ('MAP', 3, 0x1C), ('RET', 2)]   # $40 doppelganger
# $41-$44 the Mysidian orbs: +10 to a stat of the member the frame counter picks
R[0xA1AF] = [('SPECIAL', 3, 0x10), ('HIDE', SELF), ('RET', 0)]
R[0xA1B3] = [('SPECIAL', 3, 0x11), ('HIDE', SELF), ('RET', 0)]
R[0xA1B7] = [('SPECIAL', 3, 0x14), ('HIDE', SELF), ('RET', 0)]
R[0xA1BB] = [('SPECIAL', 3, 0x13), ('HIDE', SELF), ('RET', 0)]
R[0xA1ED] = [('ADDITEM', 0xBF, 'full'), ('EV', 2), ('RET', 1), 'full', ('RET', 0)]          # $45 orb 5
R[0xA201] = [('IFC', 0x45, 'a'), ('MAP', 1, 0x19), ('RET', 0), 'a', ('IFFULL', 'b'), ('MAP', 4, 0x19),
             ('RET', 3), 'b', ('RET', 2)]   # $46 Fynn castle mirror
R[0xA225] = [('POKE', 0x6008, 1), ('SPECIAL', 4, 0), ('RET', 0)]  # $4D chocobo
R[0xA23A] = [('MAP', 1, 2), ('MAP', 2, 4), ('MAP', 3, 5), ('MAP', 4, 6), ('MAP', 5, 7), ('MAP', 6, 8), ('MAP', 7, 9),
             ('MAP', 8, 0x0A), ('MAP', 9, 0x0B), ('MAP', 0x0A, 0x0E), ('MAP', 0x0B, 0x0D), ('RET', 0)]  # $4E bookshelf
R[0xA280] = [('MAP', 1, 0x16), ('RET', 0)]   # $54 Kashuon keep door
R[0xA28A] = [('SHOW', 0x56), ('HIDE', SELF), ('RET', 0)]          # $55
R[0xA292] = [('SHOW', 0x57), ('SHOW', 0x58), ('HIDE', SELF), ('RET', 0)]   # $56
# $57, $58 the dragoon's child and mother (Deist)
R[0xA29F] = [('IFBIT', 0x1B, 0x02, 'a'), ('MAP', 1, 0x0A), ('MAP', 2, 0x0B), ('RET', 0),
             'a', ('IFC', 0x25, 'b'), ('RET', 3), 'b', ('IFC', 0x19, 'c'), ('RET', 4),
             'c', ('IFC', 0x1D, 'd'), ('RET', 5), 'd', ('IFNPC', 0x58, 'e'), ('RET', 6),
             'e', ('IFFULL', 'f'), ('MAP', 8, 0x0A), ('RET', 7), 'f', ('RET', 6)]
R[0xA2F4] = [('MAP', 1, 0x1B), ('RET', 0)]   # $59
R[0xA2FE] = [('MAP', 1, 6), ('RET', 0)]      # $5E beaver

# ---- after an answer to a keyword (0E/9255) or a key item (0E/93D1): what follows, by person and
# keyword index (id - $F0) / item id. END: the talk ends there (FF2 closes the windows).
KW = {
    0x01: {0x02: [('SHOW', 0x50)]},
    0x12: {0x0C: [('HIDE', 0x5A)], 0x0D: [('HIDE', 0x5B)]},
    0x13: {0x06: [('HIDE', 0x13), ('GUEST', 5), ('SONG', 0x4A)]},
    0x25: {0x0B: [('IFNBIT', 0x1B, 0x02, 'x'), ('SONG', 0x47), ('ADDU', 0x0A), 'x']},
    0x2E: {0x0F: [('HIDE', 0x2E)]},
    0x30: {0x01: [('HIDE', 0x30)]},
    0x31: {0x01: [('ADDU', 0x01), ('HIDE', 0x31), ('HIDE', 0x10)]},
    0x32: {0x01: [('BTL', 3), ('HIDE', 0x32), ('END',)]},
    0x35: {0x03: [('IFC', 0x23, 'x'), ('SHOW', 0x1B), ('HIDE', 0x35), 'x']},
    0x58: {0x0A: [('IFNBIT', 0x1B, 0x02, 'x'), ('ADDU', 0x5F), ('SONG', 0x47), ('HIDE', 0x57), ('HIDE', 0x58), 'x']},
}
IT = {
    0x19: {0x0D: [('GUEST', 8), ('SONG', 0x4A), ('HIDE', 0x19)]},
    0x32: {0x03: [('HIDE', 0x32)]},
    0x34: {0x04: [('REMOVE', 0x04), ('SONG', 0x47), ('AND', 0x1A, 0xEF), ('SHOW', 0xC3), ('SHOW', 0xC4), ('SHOW', 0xCA),
                  ('SHOW', 0x23), ('SHOW', 0x67), ('SHOW', 0x68), ('SHOW', 0x69), ('HIDE', 0x1A)]},
    0x38: {0x07: [('ADDU', 0x08), ('HIDE', 0x01), ('HIDE', 0xDD), ('HIDE', 0x07), ('HIDE', 0x38)]},
    0x39: {0x08: [('EV', 3), ('END',)]},
    0x3B: {0x0A: [('REMOVE', 0x0A), ('SONG', 0x47), ('AND', 0x1B, 0xFB), ('HIDE', 0x25)]},
    0x40: {0x0C: [('HIDE', 0x40)]},
    0x46: {0x09: [('IFS', 0x45, 'x'), ('ADDU', 0x0E), ('HIDE', 0x46), ('EV', 5), ('END',), 'x']},
    0x54: {0x06: [('SONG', 0x47), ('HIDE', 0x54)]},
    0x59: {0x0B: [('SONG', 0x47), ('HIDE', 0x59)]},
}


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
        if op == 'SPECIAL':
            out += bytes([0xFF, it[1], it[2]]); continue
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
    if it[0] == 'SPECIAL': return 3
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
    """(pointer table 512 bytes, scripts blob at base + 512, unknown routines). The blob starts
    with the after-answer list: (person, kind << 7 | index, script address) x n, $FF"""
    jt = jump_tables(rom)
    posts = [(n, k, prog) for n, d in KW.items() for k, prog in d.items()] + \
            [(n, 0x80 | k, prog) for n, d in IT.items() for k, prog in d.items()]
    blobs, where = bytearray(), {}
    head = 4 * len(posts) + 1
    plist = bytearray()
    for n, k, prog in posts:
        prog = prog + [('RET', 0)] if prog[-1:] != [('END',)] else prog + [('RET', 0)]
        a = base + 512 + head + len(blobs)
        plist += bytes([n, k, a & 0xFF, a >> 8])
        blobs += assemble([p for p in prog], a)
    blobs = plist + b'\xff' + blobs
    for addr in sorted(R):
        where[addr] = base + 512 + len(blobs)
        blobs += assemble(R[addr], where[addr])
    unknown = sorted(set(a for a in jt[:0xC0] if a not in R))
    tab = bytearray()
    for i in range(256):
        a = jt[i] if i < 0xC0 and jt[i] in where else 0x9B55
        tab += bytes([where[a] & 0xFF, where[a] >> 8])
    return bytes(tab), bytes(blobs), unknown
