"""FF2 native sound data (src/snd.s), made from the user's ROM at build time: ROM bank MUS_BANK =
the NES period -> GB frequency table at $4000 (2048 x 2 bytes) and NES bank 13 $9800-$BFFF (FF2's
driver tables and every song) at $5800-$7FFF, so a driver address minus $4000 is its GB address.
The tables' addresses come from the driver's own operands; the driver's code is checked against
the bytes the native port was written from (its SHA-1), so another ROM revision is refused rather
than played wrongly."""
import hashlib

DRIVER = (0x9800, 0x9C6D)               # FF2's music driver in NES bank 13 (0D/9800-9C6C)
DRIVER_SHA1 = '0dcc98bda1ee4322153203fe0af932524aa8d83a'   # (the English NES build's bank 13, which
                                                            #   the port was written from)


def freq_table():
    """NES period (11 bits) -> GB frequency; the same formula for the pulses and the 32-step wave"""
    t = bytearray()
    for p in range(2048):
        x = 2048 - round(131072 * 16 * (p + 1) / 1789773)
        t += max(0, min(2047, x)).to_bytes(2, 'little')
    return bytes(t)


def mus_bank(rom):
    b13 = rom.bank(13)
    return freq_table() + b'\xff' * (0x1800 - 0x1000) + bytes(b13[0x1800:0x4000])


def consts(rom):
    """the driver's tables (NES addresses), read from its own instructions"""
    b = rom.bank(13)

    def op(a):                          # the 16-bit operand of the instruction at NES address a
        o = a - 0x8000
        return b[o + 1] | b[o + 2] << 8
    c = dict(MUS_SONGS=op(0x986E), MUS_FREQ=op(0x9A35), MUS_DUR=op(0x99CD), MUS_VOL=op(0x9B9B))
    for k, v in c.items():
        assert 0x9800 <= v < 0xC000, '%s at %04X: not in the copied range' % (k, v)
    return c


def driver_sha1(rom):
    b = rom.bank(13)
    return hashlib.sha1(bytes(b[DRIVER[0] - 0x8000:DRIVER[1] - 0x8000])).hexdigest()


def check(rom):
    h = driver_sha1(rom)
    assert h == DRIVER_SHA1, 'FF2 sound driver %s: not the one the native port follows' % h
