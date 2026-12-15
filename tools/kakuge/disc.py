"""Raw MODE2/2352 disc image access for Kakuge Yarou: ISO9660 lookup, reading
files, and writing file data back with EDC/ECC recomputed (Mode 2 Form 1)."""
import struct

SECTOR = 2352
DATA = 24          # user data offset in a Mode 2 Form 1 sector


# --- EDC / ECC (ECMA-130) ---------------------------------------------------
def _edc_table():
    t = []
    for i in range(256):
        e = i
        for _ in range(8):
            e = (e >> 1) ^ (0xD8018001 if e & 1 else 0)
        t.append(e)
    return t


EDC_T = _edc_table()
ECC_F = [0] * 256
ECC_B = [0] * 256
for _i in range(256):
    _j = (_i << 1) ^ (0x11D if _i & 0x80 else 0)
    ECC_F[_i] = _j
    ECC_B[_i ^ _j] = _i


def edc(data):
    e = 0
    for b in data:
        e = (e >> 8) ^ EDC_T[(e ^ b) & 0xFF]
    return e


def _ecc_part(src, major_count, minor_count, major_mult, minor_inc, dest, dest_off):
    size = major_count * minor_count
    for major in range(major_count):
        index = (major >> 1) * major_mult + (major & 1)
        a = b = 0
        for _ in range(minor_count):
            temp = src[index]
            index += minor_inc
            if index >= size:
                index -= size
            a ^= temp
            b ^= temp
            a = ECC_F[a]
        a = ECC_B[ECC_F[a] ^ b]
        dest[dest_off + major] = a
        dest[dest_off + major + major_count] = a ^ b


def fix_sector(sec):
    """sec: bytearray(2352), Mode 2 Form 1. Recompute EDC and ECC in place."""
    assert sec[15] == 2 and not (sec[18] & 0x20), 'not a Mode 2 Form 1 sector'
    struct.pack_into('<I', sec, 0x818, edc(sec[16:0x818]))
    # ECC is computed with the 4 header bytes taken as zero
    hdr = bytes(sec[12:16])
    sec[12:16] = b'\0\0\0\0'
    _ecc_part(sec[12:], 86, 24, 2, 86, sec, 0x81C)          # P parity
    _ecc_part(sec[12:], 52, 43, 86, 88, sec, 0x8C8)         # Q parity
    sec[12:16] = hdr


# --- ISO9660 ------------------------------------------------------------------
class Disc:
    def __init__(self, image):
        self.img = bytearray(image)

    def read_sector(self, lba):
        o = lba * SECTOR + DATA
        return bytes(self.img[o:o + 2048])

    def read(self, lba, size):
        out = b''.join(self.read_sector(lba + i) for i in range((size + 2047) // 2048))
        return out[:size]

    def entries(self):
        """{path: (lba, size, record_sector, record_offset)} for every file."""
        pvd = self.read_sector(16)
        assert pvd[1:6] == b'CD001'
        res = {}

        def walk(lba, size, path):
            for s in range((size + 2047) // 2048):
                data = self.read_sector(lba + s)
                i = 0
                while i < 2048:
                    ln = data[i]
                    if ln == 0:
                        break
                    r = data[i:i + ln]
                    el, es = struct.unpack('<I', r[2:6])[0], struct.unpack('<I', r[10:14])[0]
                    name = r[33:33 + r[32]]
                    if name not in (b'\0', b'\1'):
                        nm = name.decode().split(';')[0]
                        p = path + '/' + nm if path else nm
                        if r[25] & 2:
                            walk(el, es, p)
                        else:
                            res[p] = (el, es, lba + s, i)
                    i += ln
        root = pvd[156:156 + 34]
        walk(struct.unpack('<I', root[2:6])[0], struct.unpack('<I', root[10:14])[0], '')
        return res

    def read_file(self, path):
        lba, size, _, _ = self.entries()[path]
        return self.read(lba, size)

    def write_data(self, lba, data):
        """Overwrite user data starting at lba; recompute EDC/ECC."""
        for k in range(0, len(data), 2048):
            chunk = data[k:k + 2048]
            o = (lba + k // 2048) * SECTOR
            sec = self.img[o:o + SECTOR]
            sec[DATA:DATA + len(chunk)] = chunk
            fix_sector(sec)
            self.img[o:o + SECTOR] = sec

    def replace_file(self, path, data):
        """Write a file in place. It must fit in the sectors it already has."""
        lba, size, _, _ = self.entries()[path]
        assert (len(data) + 2047) // 2048 <= (size + 2047) // 2048, (path, len(data), size)
        assert len(data) == size, 'size changes are not supported here'
        pad = (-len(data)) % 2048
        tail = self.read_sector(lba + len(data) // 2048)[2048 - pad:] if pad else b''
        self.write_data(lba, bytes(data) + tail)
