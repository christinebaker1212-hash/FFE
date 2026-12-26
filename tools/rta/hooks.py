"""Patches to the game's own code (called by build.py)."""
import struct
VENEER = [0x1024c, 0x10414]                       # body of the replaced draw function: room for calls into the expanded ROM
def apply(R, sym, hook, T):
    at = [VENEER[0]]; made = {}
    def w32(o, old, new):
        assert struct.unpack_from('<I', R, o)[0] == old, hex(o); struct.pack_into('<I', R, o, new)
    def target(o):
        a, b = struct.unpack_from('<HH', R, o); assert a >> 11 == 30 and b >> 11 == 31, hex(o)
        d = (a & 0x7ff) << 11 | (b & 0x7ff); d -= (d >> 21) << 22
        return o + 4 + 2 * d
    def bl(o, old, fn):
        """call at o, which went to old, now goes to fn"""
        assert target(o) == old, (hex(o), hex(target(o)))
        if fn not in made:
            v = made[fn] = at[0]; at[0] += 16; assert at[0] <= VENEER[1]; hook(v, fn)
        d = (made[fn] - o - 4) >> 1 & 0x3fffff
        struct.pack_into('<HH', R, o, 0xf000 | d >> 11, 0xf800 | d & 0x7ff)
    w32(0xeb6f8, 0x02011b38, 0x02012038)          # heap starts 0x500 later: text buffers of the engine
    hook(0x41c68, 'msgbox_init')
    bl(0xe1958, 0xeb008, 'help_copy')
    for o in (0x5c916, 0x5ffbc): bl(o, 0x5d134, 'title_a')
    bl(0xa13be, 0x63d1c, 'title_b')
    for o in (0x5d24c, 0x5d282): bl(o, 0x5d360, 'title_glyph_a')
    for o in (0x63e2c, 0x63e62): bl(o, 0x5d428, 'title_glyph_b')
    bl(0x5f180, 0x7cd0, 'title_quote'); bl(0x5f9d4, 0xff1c, 'maker_cells')      # (options), maker's name before the title: centred by its cells
    hook(0xff74, 'encode')
    bl(0xdba42, 0xde7dc, 'kb_load'); bl(0xdc07e, 0xde850, 'kb_store'); bl(0xdba8a, 0x15acc, 'kb_tiles')
    hook(0xdf048, 'rows')
    # windows that size themselves to their text
    for o in (0x651d6, 0x651e8, 0x6530c, 0x6531e, 0x7bb68, 0x7bb7a, 0x839aa, 0xa652c, 0xa653e, 0xa8e1e, 0xa8e2c, 0xa9044, 0xa9064,
              0xa915e, 0xa9168, 0xa9174, 0xa9180, 0xa918c, 0xa922a, 0xa9a52, 0xa9a82): bl(o, 0xff1c, 'needs')
    assert R[0x12334a:0x12334e] == bytes((2, 3, 2, 2)) and R[0x83bde] == 2; R[0x12334a:0x12334e] = bytes((3,) * 4); R[0x83bde] = 3; assert R[0xa2420] == 10; R[0xa2420] = 8; assert R[0x844cc] == 16; R[0x844cc] = 15; assert R[0x8bd4a] == 2 and R[0x8bd6a] == 4; R[0x8bd4a] = 7; R[0x8bd6a] = 2; assert R[0x8bd60] == 6; R[0x8bd60] = 11; assert R[0x8d8f2] == 7; R[0x8d8f2] = 5
    for o in (0x83b88, 0x83aca, 0x7e57a): assert R[o] == 5; R[o] = 6                     # these popups are a cell wider
    # popup menus: cells drawn per word
    # text slots of the windows (width in cells): room for the English words
    for o, was, new in ((0x120350, (3, 9), (4, 10)), (0x120140, (2,) * 8, (3,) * 8), (0x120f60, (2,) * 5, (3,) * 5), (0x122ba6, (2, 2, 1, 1, 1, 0), (4, 3, 3, 3, 3, 7)), (0x122baf, (11,), (12,)),
                        (0x11c04f, (7,), (9,)), (0x11c054, (14,), (16,)),
                        (0x124774, (4,) * 7, (6,) * 7), (0x124d82, (2, 4, 4, 2), (3, 4, 4, 3)), (0x124e62, (2, 4, 4, 2), (3, 4, 4, 3)),
                        (0x124b7f, (2,), (3,)), (0x124bb7, (2,), (3,)), (0x124c62, (4,), (5,)), (0x124c9f, (2,), (3,)), (0x124d3b, (2,), (3,)),
                        (0x124e22, (2,), (3,)), (0x124ebb, (2,), (3,)), (0x124ef3, (2,), (3,)), (0x12518c, (2,), (4,)), (0x124f72, (1,), (2,)), (0x12100c, (4,), (5,)), (0x122ba1, (8,), (5,))):
        assert tuple(R[o:o + len(was)]) == was, hex(o); R[o:o + len(was)] = bytes(new)
