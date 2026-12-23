"""CDDATA.PCK: member table lives in SLPS_028.61 at 0x80066FD8: u32 sector size (0x800), then COUNT*(u32 sector, u32 size)."""
import struct
EXE_BASE, EXE_OFF, TABLE = 0x80010100, 0x800, 0x80066FD8
COUNT = 1074
def table(exe):
    o = TABLE - EXE_BASE + EXE_OFF
    assert struct.unpack_from('<I', exe, o)[0] == 0x800
    return [struct.unpack_from('<II', exe, o + 4 + 8 * i) for i in range(COUNT)]
if __name__ == '__main__':
    import sys
    exe, pck, out = sys.argv[1:4]
    t = table(open(exe, 'rb').read()); d = open(pck, 'rb').read()
    print(len(t))
    import os
    os.makedirs(out, exist_ok=True)
    for i, (s, z) in enumerate(t):
        open('%s/%04d.bin' % (out, i), 'wb').write(d[s * 2048:s * 2048 + z])
