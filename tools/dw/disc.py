"""Rebuild a raw MODE2/2352 PlayStation image with replaced files.

Files that still fit in their original sector allocation are rewritten in place;
larger files are moved to the end of the image (directory record LBA/size and the
PVD volume size are updated). Form 2 (XA audio/video) sectors are never touched.
EDC/ECC are regenerated for every sector written.
"""
import struct

SECT = 2352

# ---------- EDC / ECC (ECMA-130) ----------
_EDC = []
for i in range(256):
    e = i
    for _ in range(8):
        e = (e >> 1) ^ (0xD8018001 if e & 1 else 0)
    _EDC.append(e)

_F = [0] * 256
_B = [0] * 256
for i in range(256):
    j = (i << 1) ^ (0x11D if i & 0x80 else 0)
    _F[i] = j & 0xFF
    _B[i ^ j & 0xFF] = i


def edc(data):
    e = 0
    t = _EDC
    for b in data:
        e = (e >> 8) ^ t[(e ^ b) & 0xFF]
    return e


# Straight port of the well-known ECM ecc_computeblock
def _computeblock(src, major_count, minor_count, major_mult, minor_inc, dest, doff):
    size = major_count * minor_count
    for major in range(major_count):
        index = (major >> 1) * major_mult + (major & 1)
        ecc_a = 0
        ecc_b = 0
        for minor in range(minor_count):
            temp = src[index]
            index += minor_inc
            if index >= size:
                index -= size
            ecc_a ^= temp
            ecc_b ^= temp
            ecc_a = _F[ecc_a]
        ecc_a = _B[_F[ecc_a] ^ ecc_b]
        dest[doff + major] = ecc_a
        dest[doff + major + major_count] = ecc_a ^ ecc_b


def ecc_sector(sector):
    saved = bytes(sector[12:16])
    sector[12:16] = b'\0\0\0\0'
    # P: src = sector+0xC (2064 bytes as 1032 words), 86 major, 24 minor, mult 2, inc 86
    src = sector[12:]
    tmp = bytearray(172)
    _computeblock(src, 86, 24, 2, 86, tmp, 0)
    sector[2076:2076 + 172] = tmp
    src = sector[12:]
    tmp = bytearray(104)
    _computeblock(src, 52, 43, 86, 88, tmp, 0)
    sector[2248:2248 + 104] = tmp
    sector[12:16] = saved


def msf(lba):
    a = lba + 150
    m, s, f = a // 4500, (a // 75) % 60, a % 75
    bcd = lambda v: ((v // 10) << 4) | (v % 10)
    return bytes([bcd(m), bcd(s), bcd(f)])


SYNC = b'\x00' + b'\xff' * 10 + b'\x00'


def make_form1(lba, data2048, subheader):
    s = bytearray(SECT)
    s[0:12] = SYNC
    s[12:15] = msf(lba)
    s[15] = 2
    s[16:24] = subheader
    s[24:24 + 2048] = data2048.ljust(2048, b'\0')
    struct.pack_into('<I', s, 2072, edc(s[16:2072]))
    ecc_sector(s)
    return bytes(s)


class Image:
    def __init__(self, path):
        self.img = bytearray(open(path, 'rb').read())
        self.walk()

    def nsect(self):
        return len(self.img) // SECT

    def data(self, lba, n=1):
        out = bytearray()
        for i in range(n):
            o = (lba + i) * SECT
            out += self.img[o + 24:o + 24 + 2048]
        return bytes(out)

    def walk(self):
        """Index files: path -> (dir_sector_lba, offset_in_dir_bytes, lba, size)."""
        pvd = self.data(16)
        assert pvd[1:6] == b'CD001'
        self.files = {}
        root = pvd[156:190]
        def rec(lba, size, path):
            nsec = (size + 2047) // 2048
            buf = self.data(lba, nsec)
            off = 0
            while off < len(buf):
                ln = buf[off]
                if ln == 0:
                    off = (off // 2048 + 1) * 2048
                    continue
                e = buf[off:off + ln]
                elba, esize = struct.unpack_from('<I', e, 2)[0], struct.unpack_from('<I', e, 10)[0]
                flags = e[25]; nl = e[32]; name = e[33:33 + nl]
                if name not in (b'\0', b'\1'):
                    p = path + '/' + name.decode().split(';')[0]
                    if flags & 2:
                        rec(elba, esize, p)
                    else:
                        self.files[p] = (lba + off // 2048, off % 2048, elba, esize)
                off += ln
        rec(struct.unpack_from('<I', root, 2)[0], struct.unpack_from('<I', root, 10)[0], '')

    def read(self, path):
        _, _, lba, size = self.files[path]
        return self.data(lba, (size + 2047) // 2048)[:size]

    def _write_sector(self, lba, data2048, subheader):
        need = (lba + 1) * SECT
        if len(self.img) < need:
            self.img += bytes(need - len(self.img))
        self.img[lba * SECT:(lba + 1) * SECT] = make_form1(lba, data2048, subheader)

    def _patch_dir(self, path, lba, size):
        dlba, doff, _, _ = self.files[path]
        sec = bytearray(self.data(dlba))
        struct.pack_into('<I', sec, doff + 2, lba)
        struct.pack_into('>I', sec, doff + 6, lba)
        struct.pack_into('<I', sec, doff + 10, size)
        struct.pack_into('>I', sec, doff + 14, size)
        o = dlba * SECT
        sub = bytes(self.img[o + 16:o + 24])
        self._write_sector(dlba, bytes(sec), sub)
        self.files[path] = (dlba, doff, lba, size)

    def replace(self, path, data):
        dlba, doff, lba, size = self.files[path]
        old_n = (size + 2047) // 2048
        new_n = (len(data) + 2047) // 2048
        if new_n <= old_n:
            for i in range(new_n):
                o = (lba + i) * SECT
                sub = bytearray(self.img[o + 16:o + 24])
                if i == new_n - 1:
                    sub[2] |= 0x81; sub[6] |= 0x81   # EOR|EOF on last sector
                elif i < old_n:
                    pass
                self._write_sector(lba + i, data[i * 2048:(i + 1) * 2048], bytes(sub))
            # clear EOF flags of the remaining old sectors? keep their contents.
        else:
            lba = self.nsect()
            for i in range(new_n):
                last = i == new_n - 1
                sm = 0x89 if last else 0x08
                sub = bytes([0, 0, sm, 0, 0, 0, sm, 0])
                self._write_sector(lba + i, data[i * 2048:(i + 1) * 2048], sub)
            self._set_volume_size()
        self._patch_dir(path, lba, len(data))

    def _set_volume_size(self):
        sec = bytearray(self.data(16))
        n = self.nsect()
        struct.pack_into('<I', sec, 80, n)
        struct.pack_into('>I', sec, 84, n)
        o = 16 * SECT
        self._write_sector(16, bytes(sec), bytes(self.img[o + 16:o + 24]))

    def save(self, path):
        open(path, 'wb').write(self.img)


def selftest(path):
    """Regenerate EDC/ECC of some original sectors and compare."""
    img = open(path, 'rb').read()
    for lba in (16, 17, 23, 30, 1000, 147319):
        s = bytearray(img[lba * SECT:(lba + 1) * SECT])
        if s[18] & 0x20:
            continue
        t = make_form1(lba, bytes(s[24:2072]), bytes(s[16:24]))
        print(lba, 'ok' if t == bytes(s) else 'MISMATCH')


if __name__ == '__main__':
    import sys
    selftest(sys.argv[1])
