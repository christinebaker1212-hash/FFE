"""Patches to the game's own code (called by build.py)."""
import struct
def apply(R, sym, hook, T):
    def w32(o, old, new):
        assert struct.unpack_from('<I', R, o)[0] == old, hex(o); struct.pack_into('<I', R, o, new)
    w32(0xeb6f8, 0x02011b38, 0x02011f38)          # heap starts 0x400 later: text buffer of the engine
    hook(0x41c68, 'msgbox_init')
