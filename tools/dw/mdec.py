"""PlayStation STR (MDEC v2/v3) movie frames: parse, decode, re-encode, rewrite in place.

Bitstream: 16-bit little-endian words read MSB first.  Header: u16 mdec_codes/2
(rounded up to 32), u16 0x3800, u16 qscale, u16 version.  Macroblocks run in
columns (x outer, y inner); each holds Cr, Cb, Y0, Y1, Y2, Y3.  Version 2 codes
DC as 10 raw bits; version 3 codes it as an MPEG-1 DC-size VLC plus a
difference from the previous block of the same component (Y shared), in units
of 4 (the 10-bit DC is 4 * (dc - 128)).  AC coefficients use the MPEG-1 B.14
table (first coefficient also uses the '11s' code), escape 000001 + 6-bit run
+ 10-bit signed level, EOB '10'.

Sectors: 2352-byte raw Mode 2 Form 1, submode 0x48 for video.  Each video
sector holds a 32-byte header (0x0160 0x8001, chunk, chunks, frame, words,
bytes used (rounded to 4), width, height, then the first 8 bytes of the frame) and 2016 bytes of frame
data.  The interleaved XA audio sectors are left alone.
"""
import numpy as np, struct

# (run, level) -> code bits (without sign); level > 0
AC = {
 (0,1):'11', (1,1):'011', (0,2):'0100', (2,1):'0101', (0,3):'00101', (3,1):'00111',
 (4,1):'00110', (1,2):'000110', (5,1):'000111', (6,1):'000101', (7,1):'000100',
 (0,4):'0000110', (2,2):'0000100', (8,1):'0000111', (9,1):'0000101',
 (0,5):'00100110', (0,6):'00100001', (1,3):'00100101', (3,2):'00100100',
 (10,1):'00100111', (11,1):'00100011', (12,1):'00100010', (13,1):'00100000',
 (0,7):'0000001010', (1,4):'0000001100', (2,3):'0000001011', (4,2):'0000001111',
 (5,2):'0000001001', (14,1):'0000001110', (15,1):'0000001101', (16,1):'0000001000',
 (0,8):'000000011101', (0,9):'000000011000', (0,10):'000000010011', (0,11):'000000010000',
 (1,5):'000000011011', (2,4):'000000010100', (3,3):'000000011100', (4,3):'000000010010',
 (6,2):'000000011110', (7,2):'000000010101', (8,2):'000000010001', (17,1):'000000011111',
 (18,1):'000000011010', (19,1):'000000011001', (20,1):'000000010111', (21,1):'000000010110',
 (0,12):'0000000011010', (0,13):'0000000011001', (0,14):'0000000011000', (0,15):'0000000010111',
 (1,6):'0000000010110', (1,7):'0000000010101', (2,5):'0000000010100', (3,4):'0000000010011',
 (5,3):'0000000010010', (9,2):'0000000010001', (10,2):'0000000010000', (22,1):'0000000011111',
 (23,1):'0000000011110', (24,1):'0000000011101', (25,1):'0000000011100', (26,1):'0000000011011',
 (0,16):'00000000011111', (0,17):'00000000011110', (0,18):'00000000011101', (0,19):'00000000011100',
 (0,20):'00000000011011', (0,21):'00000000011010', (0,22):'00000000011001', (0,23):'00000000011000',
 (0,24):'00000000010111', (0,25):'00000000010110', (0,26):'00000000010101', (0,27):'00000000010100',
 (0,28):'00000000010011', (0,29):'00000000010010', (0,30):'00000000010001', (0,31):'00000000010000',
 (0,32):'000000000011000', (0,33):'000000000010111', (0,34):'000000000010110', (0,35):'000000000010101',
 (0,36):'000000000010100', (0,37):'000000000010011', (0,38):'000000000010010', (0,39):'000000000010001',
 (0,40):'000000000010000', (1,8):'000000000011111', (1,9):'000000000011110', (1,10):'000000000011101',
 (1,11):'000000000011100', (1,12):'000000000011011', (1,13):'000000000011010', (1,14):'000000000011001',
 (1,15):'0000000000010011', (1,16):'0000000000010010', (1,17):'0000000000010001', (1,18):'0000000000010000',
 (6,3):'0000000000010100', (11,2):'0000000000011010', (12,2):'0000000000011001', (13,2):'0000000000011000',
 (14,2):'0000000000010111', (15,2):'0000000000010110', (16,2):'0000000000010101', (27,1):'0000000000011111',
 (28,1):'0000000000011110', (29,1):'0000000000011101', (30,1):'0000000000011100', (31,1):'0000000000011011',
}
AC_DEC = {v: k for k, v in AC.items()}
ESC, EOB = '000001', '10'
DC_LUM = ['100', '00', '01', '101', '110', '1110', '11110', '111110', '1111110']
DC_CHR = ['00', '01', '10', '110', '1110', '11110', '111110', '1111110', '11111110']
DC_LUM_DEC = {c: i for i, c in enumerate(DC_LUM)}
DC_CHR_DEC = {c: i for i, c in enumerate(DC_CHR)}

ZIGZAG = [0, 1, 8, 16, 9, 2, 3, 10, 17, 24, 32, 25, 18, 11, 4, 5, 12, 19, 26, 33, 40, 48,
          41, 34, 27, 20, 13, 6, 7, 14, 21, 28, 35, 42, 49, 56, 57, 50, 43, 36, 29, 22, 15, 23,
          30, 37, 44, 51, 58, 59, 52, 45, 38, 31, 39, 46, 53, 60, 61, 54, 47, 55, 62, 63]
# PSX MDEC intra quant table (= MPEG-1 default intra matrix), in zigzag order
QZ = [2, 16, 16, 19, 16, 19, 22, 22, 22, 22, 22, 22, 26, 24, 26, 27, 27, 27, 26, 26, 26, 26, 27, 27,
      27, 29, 29, 29, 34, 34, 34, 29, 29, 29, 27, 27, 29, 29, 32, 32, 34, 34, 37, 38, 37, 35, 35, 34,
      35, 38, 38, 40, 40, 40, 48, 48, 46, 46, 56, 56, 58, 69, 69, 83]
QM = np.zeros(64)
for i, p in enumerate(ZIGZAG):
    QM[p] = QZ[i]
QM = QM.reshape(8, 8)

SECT, VID = 2352, 2016


class Bits:
    def __init__(self, data):
        w = np.frombuffer(bytes(data) + b'\0\0', dtype='<u2')
        self.s = ''.join(format(int(x), '016b') for x in w)
        self.p = 0

    def take(self, n):
        v = self.s[self.p:self.p + n]; self.p += n; return v

    def ui(self, n):
        return int(self.take(n), 2) if n else 0

    def si(self, n):
        v = self.ui(n)
        return v - (1 << n) if v >> (n - 1) else v

    def match(self, table, maxlen):
        for n in range(1, maxlen + 1):
            c = self.s[self.p:self.p + n]
            if c in table:
                self.p += n; return table[c]
        raise ValueError('bad code at bit %d: %s' % (self.p, self.s[self.p:self.p + 20]))


def parse_frame(data, w, h):
    """-> (qscale, version, blocks) ; blocks[mb][b] = (dc, [(run, level), ...]); dc absolute
    (v3: 8-bit units, v2: signed 10-bit)."""
    b = Bits(data)
    b.take(32)
    q = int.from_bytes(bytes(data[4:6]), 'little'); ver = int.from_bytes(bytes(data[6:8]), 'little')
    b.take(32)
    last = [128, 128, 128]
    mbs = []
    for _ in range(((w + 15) // 16) * ((h + 15) // 16)):
        mb = []
        for n in range(6):                    # Cr, Cb, Y0..Y3
            comp = 2 if n == 0 else 1 if n == 1 else 0
            if ver <= 2:
                dc = b.si(10)
            else:
                size = b.match(DC_CHR_DEC if comp else DC_LUM_DEC, 8)
                diff = 0
                if size:
                    v = b.ui(size)
                    diff = v if v >> (size - 1) else v - (1 << size) + 1
                last[comp] += diff; dc = last[comp]
            acs = []; i = 0
            while True:
                if b.s[b.p:b.p + 2] == EOB:
                    b.p += 2; break
                if b.s[b.p:b.p + 6] == ESC:
                    b.p += 6; run = b.ui(6); lev = b.si(10)
                    acs.append((run, lev, True))
                else:
                    run, lev = b.match(AC_DEC, 16)
                    if b.ui(1): lev = -lev
                    acs.append((run, lev, False))
                i += run + 1
                if i > 63: raise ValueError('run past 63')
            mb.append((dc, acs))
        mbs.append(mb)
    return q, ver, mbs, b.p


def emit_frame(q, ver, mbs):
    out = []; ncodes = 0; last = [128, 128, 128]
    for mb in mbs:
        for n, (dc, acs) in enumerate(mb):
            comp = 2 if n == 0 else 1 if n == 1 else 0
            if ver <= 2:
                out.append(format(dc & 1023, '010b'))
            else:
                diff = dc - last[comp]; last[comp] = dc
                size = 0 if diff == 0 else abs(diff).bit_length()
                assert size <= 8, diff
                out.append((DC_CHR if comp else DC_LUM)[size])
                if size:
                    v = diff if diff > 0 else diff + (1 << size) - 1
                    out.append(format(v, '0%db' % size))
            for a in acs:
                run, lev = a[0], a[1]
                esc = a[2] if len(a) > 2 else (run, abs(lev)) not in AC
                if esc:
                    out.append(ESC + format(run, '06b') + format(lev & 1023, '010b'))
                else:
                    out.append(AC[(run, abs(lev))] + ('1' if lev < 0 else '0'))
            out.append(EOB)
            ncodes += 2 + len(acs)
    s = ''.join(out)
    if ver >= 3:
        s += '1111111111'                     # v3 end-of-frame code
    s += '0' * (-len(s) % 16)
    words = [int(s[i:i + 16], 2) for i in range(0, len(s), 16)]
    half = (ncodes + 1) // 2
    hdr = struct.pack('<HHHH', (half + 31) & ~31, 0x3800, q, ver)
    return hdr + struct.pack('<%dH' % len(words), *words)


# ---- pixels <-> coefficients -------------------------------------------------
_k = np.arange(8)
_C = np.cos((2 * _k[None, :] + 1) * _k[:, None] * np.pi / 16) * np.where(_k[:, None] == 0, np.sqrt(.5), 1) / 2
# F = C X C^T  (JPEG FDCT); X = C^T F C


def block_coefs(dc, acs, q, ver):
    F = np.zeros(64)
    F[0] = dc * 8 if ver >= 3 else 2 * dc + 1024
    i = 0
    for a in acs:
        run, lev = a[0], a[1]
        i += run + 1
        F[ZIGZAG[i]] = lev * q * QZ[i] / 8.0
    return F.reshape(8, 8)


def idct(F):
    return _C.T @ F @ _C


def fdct(X):
    return _C @ X @ _C.T


def quant_block(X, comp, q, ver, keep=64, dz=0.0):
    """pixel block (0..255) -> (dc, acs).  dz: levels below dz are dropped (rate control)."""
    F = fdct(X).reshape(64)
    if ver >= 3:
        dc = int(np.clip(round(F[0] / 8), 0, 255))
    else:
        dc = int(np.clip(round((F[0] - 1024) / 2), -512, 511))
    acs = []; run = 0
    for i in range(1, min(64, keep)):
        x = F[ZIGZAG[i]] * 8 / (q * QZ[i])
        lev = int(round(x)) if abs(x) >= max(0.5, dz) else 0
        lev = max(-511, min(511, lev))
        if lev == 0:
            run += 1
        else:
            acs.append((run, lev)); run = 0
    return dc, acs


def mb_order(w, h):
    return [(x, y) for x in range((w + 15) // 16) for y in range((h + 15) // 16)]


def decode_yuv(q, ver, mbs, w, h):
    W, H = (w + 15) & ~15, (h + 15) & ~15
    Y = np.zeros((H, W)); U = np.zeros((H // 2, W // 2)); V = np.zeros((H // 2, W // 2))
    for (x, y), mb in zip(mb_order(w, h), mbs):
        blk = [idct(block_coefs(dc, acs, q, ver)) for dc, acs in mb]
        V[y*8:y*8+8, x*8:x*8+8] = blk[0]; U[y*8:y*8+8, x*8:x*8+8] = blk[1]
        Y[y*16:y*16+8, x*16:x*16+8] = blk[2]; Y[y*16:y*16+8, x*16+8:x*16+16] = blk[3]
        Y[y*16+8:y*16+16, x*16:x*16+8] = blk[4]; Y[y*16+8:y*16+16, x*16+8:x*16+16] = blk[5]
    return Y, U, V


def encode_mb(Y, U, V, x, y, q, ver, dz=0.0):
    blks = [V[y*8:y*8+8, x*8:x*8+8], U[y*8:y*8+8, x*8:x*8+8],
            Y[y*16:y*16+8, x*16:x*16+8], Y[y*16:y*16+8, x*16+8:x*16+16],
            Y[y*16+8:y*16+16, x*16:x*16+8], Y[y*16+8:y*16+16, x*16+8:x*16+16]]
    return [quant_block(b, 0 if n >= 2 else 1, q, ver, dz=dz) for n, b in enumerate(blks)]


def rgb_to_yuv(rgb):
    r, g, b = [rgb[..., i].astype(float) for i in range(3)]
    Y = 0.299 * r + 0.587 * g + 0.114 * b
    Cb = 128 - 0.168736 * r - 0.331264 * g + 0.5 * b
    Cr = 128 + 0.5 * r - 0.418688 * g - 0.081312 * b
    sub = lambda c: c.reshape(c.shape[0] // 2, 2, c.shape[1] // 2, 2).mean(axis=(1, 3))
    return Y, sub(Cb), sub(Cr)


def yuv_to_rgb(Y, U, V):
    U = U.repeat(2, 0).repeat(2, 1) - 128; V = V.repeat(2, 0).repeat(2, 1) - 128
    r = Y + 1.402 * V; g = Y - 0.344136 * U - 0.714136 * V; b = Y + 1.772 * U
    return np.clip(np.stack([r, g, b], -1), 0, 255).round().astype(np.uint8)


# ---- STR container -------------------------------------------------------------
class Str:
    """Raw 2352-byte sectors of one STR file."""
    def __init__(self, raw):
        self.raw = bytearray(raw)
        self.frames = {}                      # frame -> [sector indices in chunk order]
        for i in range(len(raw) // SECT):
            s = self.raw[i * SECT:(i + 1) * SECT]
            if s[18] & 0x08 and s[24:28] == b'\x60\x01\x01\x80':
                ch, nch, fr = struct.unpack_from('<HHI', s, 28)
                self.frames.setdefault(fr, [None] * nch)[ch] = i
        self.w, self.h = struct.unpack_from('<HH', self.raw, 24 + 16)

    def frame_data(self, fr):
        return b''.join(bytes(self.raw[i * SECT + 56:i * SECT + 56 + VID]) for i in self.frames[fr])

    def capacity(self, fr):
        return len(self.frames[fr]) * VID

    def put_frame(self, fr, data):
        secs = self.frames[fr]
        assert len(data) <= len(secs) * VID, (fr, len(data), len(secs) * VID)
        used = (len(data) + 3) & ~3
        data = data + bytes(len(secs) * VID - len(data))
        for c, i in enumerate(secs):
            o = i * SECT
            struct.pack_into('<I', self.raw, o + 24 + 12, used)
            self.raw[o + 24 + 20:o + 24 + 28] = data[:8]
            self.raw[o + 56:o + 56 + VID] = data[c * VID:(c + 1) * VID]
