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


SFX_NES = 0xBB5F                        # FF2's sound effects (05/BB5F: pointers, then the streams)
S_SFX = 0x5000                          # (MUS_BANK) their copy: NES address - SFX_NES + S_SFX
S_NZ = 0x5500                           # (MUS_BANK) NES noise period -> GB NR43 (16)


def sfx_blob(rom):
    """05/BB5F-BFFF as they are, checked: every effect's two streams (square 2, noise) and their
    loop targets inside the copy (snd.s translates the NES addresses)"""
    b5 = rom.bank(5)
    blob = bytes(b5[SFX_NES - 0x8000:0x4000])
    def rd(a): return b5[a - 0x8000]
    n = 0
    for i in range(33):
        p = rd(SFX_NES + 2 * i) | rd(SFX_NES + 2 * i + 1) << 8
        if p == 0: continue
        assert SFX_NES <= p < 0xC000 - 4, 'sound effect %d at %04X' % (i, p)
        for ch in range(2):
            a = rd(p + 2 * ch) | rd(p + 2 * ch + 1) << 8
            if a >> 8 == 0xFF: continue
            for _ in range(400):
                assert SFX_NES <= a < 0xC000, 'sound effect %d stream at %04X' % (i, a)
                c = rd(a)
                if c == 0xFF: break
                if c == 0xFE:
                    t = rd(a + 1) | rd(a + 2) << 8
                    assert SFX_NES <= t < 0xC000, 'sound effect %d loop to %04X' % (i, t)
                    a += 3
                elif c == 0: a += 2
                else: a += 5
            n += 1
    assert len(blob) <= S_NZ - S_SFX
    return blob


def noise_nr43():
    import math
    periods = [4, 8, 16, 32, 64, 96, 128, 160, 202, 254, 380, 508, 762, 1016, 2034, 4068]
    nz = []
    for p in periods:
        f = 1789773 / p
        best = None
        for sh in range(14):
            for r in range(8):
                g = 262144 / ((r or 0.5) * (1 << sh))
                e = abs(math.log(g / f))
                if best is None or e < best[0]:
                    best = (e, sh << 4 | r)
        nz.append(best[1])
    return bytes(nz)


def mus_bank(rom):
    b13 = rom.bank(13)
    mid = bytearray(b'\xff' * (0x1800 - 0x1000))
    sx = sfx_blob(rom)
    mid[0:len(sx)] = sx
    mid[S_NZ - 0x5000:S_NZ - 0x5000 + 16] = noise_nr43()
    return freq_table() + bytes(mid) + bytes(b13[0x1800:0x4000])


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
