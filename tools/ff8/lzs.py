"""Square LZS (FF7/FF8): u32 compressed size, then flag bytes (LSB first, 1 = literal byte,
0 = 2-byte reference: offset = b0 | (b1 & 0xF0) << 4 into a 4 KB ring buffer that starts
at 0xFEE, length = (b1 & 0x0F) + 3)."""
import struct

def decompress(data, with_header=True, limit=None):
    if with_header:
        n = struct.unpack_from('<I', data, 0)[0]; src = data[4:4 + n]
    else:
        src = data
    out = bytearray(); p = 0; L = len(src)
    while p < L:
        flags = src[p]; p += 1
        for bit in range(8):
            if p >= L: break
            if flags >> bit & 1:
                out.append(src[p]); p += 1
            else:
                if p + 1 >= L: p = L; break
                b0, b1 = src[p], src[p + 1]; p += 2
                off = b0 | (b1 & 0xF0) << 4; ln = (b1 & 0x0F) + 3
                # ring offset -> absolute position in output
                pos = len(out)
                start = pos - ((pos - 18 - off) & 0xFFF)
                for k in range(ln):
                    q = start + k
                    out.append(out[q] if 0 <= q < len(out) else 0)
            if limit and len(out) >= limit: return bytes(out)
    return bytes(out)

def compress_literal(data):
    """Store-only LZS (all literals). Valid, larger than the input by 1/8."""
    out = bytearray()
    for i in range(0, len(data), 8):
        chunk = data[i:i + 8]; out.append((1 << len(chunk)) - 1); out += chunk
    return struct.pack('<I', len(out)) + bytes(out)
