"""Build raw CD-ROM Mode 2 Form 1 sectors (2352 bytes): sync, header, subheader, 2048 bytes of
user data, EDC (CRC over subheader + data) and Reed-Solomon P/Q parity (ECC, computed with the
header bytes taken as zero, as Mode 2 requires)."""
import numpy as np

SYNC = bytes([0] + [0xFF] * 10 + [0])

_edc = []
for i in range(256):
    e = i
    for _ in range(8): e = (e >> 1) ^ (0xD8018001 if e & 1 else 0)
    _edc.append(e)
EDC = np.array(_edc, dtype=np.uint32)

def edc(data):
    e = 0
    for b in data: e = int(EDC[(e ^ b) & 0xFF]) ^ (e >> 8)
    return e

GF_F = [0] * 256; GF_B = [0] * 256
for i in range(256):
    j = (i << 1) ^ (0x11D if i & 0x80 else 0)
    GF_F[i] = j; GF_B[i ^ j] = i
ECC_F = np.array(GF_F, dtype=np.uint8); ECC_B = np.array(GF_B, dtype=np.uint8)

def _ecc_block(src, major_count, minor_count, major_mult, minor_inc):
    """src: 2340 bytes (header..), returns parity bytes (2 * major_count)."""
    size = major_count * minor_count
    out = bytearray(2 * major_count)
    for major in range(major_count):
        index = (major >> 1) * major_mult + (major & 1)
        a = b = 0
        for _ in range(minor_count):
            t = src[index]
            index += minor_inc
            if index >= size: index -= size
            a ^= t; b ^= t; a = GF_F[a]
        a = GF_B[GF_F[a] ^ b]
        out[major] = a; out[major + major_count] = a ^ b
    return out

def sector(lba, subheader, data):
    """Mode 2 Form 1 raw sector for `lba` (absolute, used in the MSF header)."""
    assert len(data) == 2048 and len(subheader) == 8
    a = lba + 150
    m, s, f = a // 4500, a // 75 % 60, a % 75
    bcd = lambda v: (v // 10) << 4 | v % 10
    hdr = bytes([bcd(m), bcd(s), bcd(f), 2])
    body = bytearray(subheader + data)
    e = edc(body)
    body += e.to_bytes(4, 'little')
    # ECC over a copy with a zeroed header
    src = bytearray(4) + body              # 4 + 8 + 2048 + 4 = 2064
    src += bytes(2340 - len(src))
    p = _ecc_block(src, 86, 24, 2, 86)
    src[4 + 8 + 2048 + 4:4 + 8 + 2048 + 4 + 172] = p
    q = _ecc_block(src, 52, 43, 86, 88)
    return SYNC + hdr + bytes(body) + bytes(p) + bytes(q)
