"""FF9 movies (.STR/.MBG): sector format and the MDEC bitstream (version 2), decoder and encoder.

Sector (mode 2 form 2, 2324 bytes): u16 0x0160, u16 type (4 video, 8 sound), u16 chunk, u16 chunks, u32 frame,
u32 size of the frame in words, u16 w, u16 h, then a copy of the frame's first 8 bytes, 4 bytes 0, 2292 bytes of data.
The eight video chunks of a frame are stored last to first (chunk 9 begins the frame, chunk 2 ends it).
Frame: u16 count, u16 0x3800, u16 quantiser, u16 2, then variable length codes (16-bit words, high bit first);
macroblocks column by column, blocks Cr Cb Y1 Y2 Y3 Y4."""
import struct
import numpy as np
from numba import njit

SYNC = 2352; DATA = 2292
AC = """0/1 11;1/1 011;0/2 0100;2/1 0101;0/3 00101;3/1 00111;4/1 00110;1/2 000110;5/1 000111;6/1 000101;7/1 000100;
0/4 0000110;2/2 0000100;8/1 0000111;9/1 0000101;0/5 00100110;0/6 00100001;1/3 00100101;3/2 00100100;10/1 00100111;11/1 00100011;
12/1 00100010;13/1 00100000;0/7 0000001010;1/4 0000001100;2/3 0000001011;4/2 0000001111;5/2 0000001001;14/1 0000001110;15/1 0000001101;
16/1 0000001000;0/8 000000011101;0/9 000000011000;0/10 000000010011;0/11 000000010000;1/5 000000011011;2/4 000000010100;3/3 000000011100;
4/3 000000010010;6/2 000000011110;7/2 000000010101;8/2 000000010001;17/1 000000011111;18/1 000000011010;19/1 000000011001;20/1 000000010111;
21/1 000000010110;0/12 0000000011010;0/13 0000000011001;0/14 0000000011000;0/15 0000000010111;1/6 0000000010110;1/7 0000000010101;
2/5 0000000010100;3/4 0000000010011;5/3 0000000010010;9/2 0000000010001;10/2 0000000010000;22/1 0000000011111;23/1 0000000011110;
24/1 0000000011101;25/1 0000000011100;26/1 0000000011011"""
T = {}
for e in AC.replace('\n', '').split(';'): a, b = e.split(' '); r, l = map(int, a.split('/')); T[r, l] = b
for k in range(16): T[0, 16 + k] = '000000000' + format(31 - k, '05b')
for k in range(9): T[0, 32 + k] = '0000000000' + format(24 - k, '05b')
for k in range(7): T[1, 8 + k] = '0000000000' + format(31 - k, '05b')
for k in range(4): T[1, 15 + k] = '00000000000' + format(19 - k, '05b')
T[6, 3] = '0000000000010100'
for k in range(6): T[11 + k, 2] = '00000000000' + format(26 - k, '05b')
for k in range(5): T[27 + k, 1] = '00000000000' + format(31 - k, '05b')
assert len(T) == 111
# decoding table on 17 bits (code + sign): value = run << 16 | (level & 0xFFFF), length; -1 end of block, -2 escape
VAL = np.zeros(1 << 17, 'i4'); LEN = np.zeros(1 << 17, 'i4')
def _put(c, v): n = len(c); a = int(c, 2) << 17 - n; VAL[a:a + (1 << 17 - n)] = v; LEN[a:a + (1 << 17 - n)] = n
_put('10', -1); _put('000001', -2)
for (r, l), c in T.items(): _put(c + '0', r << 16 | l); _put(c + '1', r << 16 | (-l & 0xFFFF))
ENC = np.zeros((64, 1024, 2), 'i4')                       # run, level + 512 -> bits, length
for r in range(64):
    for l in range(-512, 512): ENC[r, l + 512] = (1 << 16 | r << 10 | l & 1023, 22)
for (r, l), c in T.items():
    ENC[r, l + 512] = (int(c + '0', 2), len(c) + 1); ENC[r, 512 - l] = (int(c + '1', 2), len(c) + 1)
for l in (-30,): ENC[0, l + 512] = (1 << 16 | l & 1023, 22)       # the original encoder escapes this one
ZZ = np.array([0,1,8,16,9,2,3,10,17,24,32,25,18,11,4,5,12,19,26,33,40,48,41,34,27,20,13,6,7,14,21,28,35,42,49,56,57,50,43,36,29,22,15,23,30,37,44,51,58,59,52,45,38,31,39,46,53,60,61,54,47,55,62,63])
Q = np.array([2,16,19,22,26,27,29,34,16,16,22,24,27,29,34,37,19,22,26,27,29,34,34,38,22,22,26,27,29,34,37,40,22,26,27,29,32,35,40,48,26,27,29,32,35,40,48,58,26,27,29,34,38,46,56,69,27,29,35,38,46,56,69,83], 'f8')

@njit(cache=True)
def _dec(w, nb, VAL, LEN):
    out = np.zeros((nb, 64), np.int32); p = 0; codes = 0
    def_ = 0
    for b in range(nb):
        v = 0
        for k in range(10): v = v << 1 | (w[p >> 4] >> (15 - (p & 15)) & 1); p += 1
        out[b, 0] = v - 1024 if v & 512 else v; i = 0; codes += 2
        while True:
            a = p >> 4; s = p & 15
            x = (int(w[a]) << 32 | int(w[a + 1]) << 16 | int(w[a + 2])) >> (31 - s) & 0x1FFFF
            v = VAL[x]; n = LEN[x]
            if n == 0: return out, -1, b
            p += n
            if v == -1: break
            if v == -2:
                a = p >> 4; s = p & 15
                x = (int(w[a]) << 32 | int(w[a + 1]) << 16 | int(w[a + 2])) >> (32 - s) & 0xFFFF; p += 16
                r = x >> 10; l = x & 1023; l = l - 1024 if l & 512 else l
            else: r = v >> 16; l = v & 0xFFFF; l = l - 65536 if l & 32768 else l
            i += r + 1; codes += 1
            if i > 63: return out, -2, b
            out[b, i] = l
    return out, p, codes

@njit(cache=True)
def _enc(co, ENC, buf):
    p = 0; codes = 0
    def_ = 0
    for b in range(co.shape[0]):
        z = [(co[b, 0] & 1023, 10)]; r = 0
        for i in range(1, 64):
            l = co[b, i]
            if l == 0: r += 1
            else: z.append((ENC[r, l + 512, 0], ENC[r, l + 512, 1])); r = 0
        z.append((2, 2)); codes += len(z)
        for v, n in z:
            for k in range(n - 1, -1, -1):
                if v >> k & 1: buf[p >> 4] |= 1 << (15 - (p & 15))
                p += 1
    for k in range(9, -1, -1):
        if 0x1FF >> k & 1: buf[p >> 4] |= 1 << (15 - (p & 15))
        p += 1
    return p, codes

def decode(d, w, h):
    """frame bytes -> (quantiser, coefficients [mbx, mby, 6, 64] in zigzag order)"""
    c, m, q, v = struct.unpack_from('<4H', d); assert m == 0x3800 and v == 2, (hex(m), v)
    X, Y = w + 15 >> 4, h + 15 >> 4; a = np.frombuffer(d[8:] + bytes(8 + (len(d) & 1)), '<u2').astype('i8')
    out, p, codes = _dec(a, X * Y * 6, VAL, LEN); assert p > 0, ('bad code', p, codes)
    return q, out.reshape(X, Y, 6, 64), codes, c

def encode(q, co):
    buf = np.zeros(1 << 16, 'i4'); p, codes = _enc(co.reshape(-1, 64), ENC, buf)
    n = codes // 2 + 2; c = (n + 31) // 32 * 32
    b = buf[:(p + 15) // 16].astype('<u2').tobytes(); b = struct.pack('<4H', c, 0x3800, q, 2) + b
    return b + bytes(-len(b) % 4)

C8 = np.array([[(0.5 ** .5 if u == 0 else 1) * .5 * np.cos((2 * x + 1) * u * np.pi / 16) for x in range(8)] for u in range(8)])
def pixels(q, co):
    """coefficients [..., 6, 64] -> 6 blocks of 8x8 samples (Cr, Cb around 0; Y around 0 = 128)"""
    f = np.zeros(co.shape, 'f8'); f[..., ZZ] = co; s = Q * q / 8; s[0] = 2; f = (f * s).reshape(co.shape[:-1] + (8, 8))
    return np.einsum('ux,...uv,vy->...xy', C8, f, C8)
def coeffs(q, px):
    f = np.einsum('ux,...xy,vy->...uv', C8, px, C8).reshape(px.shape[:-2] + (64,)); s = Q * q / 8; s[0] = 2
    return np.clip(np.rint(f / s), -511, 511).astype('i4')[..., ZZ]

def image(q, co):
    """-> float RGB [h, w, 3], Y, Cb, Cr planes at full size (chroma doubled)"""
    p = pixels(q, co); X, Y = co.shape[:2]
    big = lambda b: b.repeat(2, -1).repeat(2, -2)
    y = np.concatenate([np.concatenate([p[:, :, 2], p[:, :, 3]], -1), np.concatenate([p[:, :, 4], p[:, :, 5]], -1)], -2)
    pl = [z.transpose(1, 2, 0, 3).reshape(Y * 16, X * 16) for z in (y, big(p[:, :, 1]), big(p[:, :, 0]))]
    return pl
def rgb(pl):
    y, cb, cr = pl; return np.clip(np.stack([y + 1.402 * cr, y - .3437 * cb - .7143 * cr, y + 1.772 * cb], -1) + 128, 0, 255)
def ycc(im):
    r, g, b = [im[..., k] - 128. for k in range(3)]; y = .299 * r + .587 * g + .114 * b
    return y, (b - y) / 1.772, (r - y) / 1.402
def blocks(pl):
    """planes -> [X, Y, 6, 8, 8]"""
    y, cb, cr = pl; H, W = y.shape; X, Y = W // 16, H // 16
    m = lambda a: a.reshape(Y, 16, X, 16).transpose(2, 0, 1, 3); half = lambda a: a.reshape(X, Y, 8, 2, 8, 2).mean((3, 5))
    y = m(y); return np.stack([half(m(cr)), half(m(cb)), y[..., :8, :8], y[..., :8, 8:], y[..., 8:, :8], y[..., 8:, 8:]], 2)

def index(read, n):
    """read(k) -> raw sector k; -> {frame: [size, w, h, {chunk: sector}]}"""
    F = {}
    for i in range(n):
        h = read(i)[24:44]
        if h[:4] != b'\x60\x01\x04\x00': continue
        k, c, fr, sz, w, hh = struct.unpack_from('<HHIIHH', h, 4); F.setdefault(fr, [sz, w, hh, {}])[3][k] = i
    return F
def frame(read, e): return b''.join(read(e[3][k])[56:56 + DATA] for k in sorted(e[3], reverse=True))[:e[0] * 4]
