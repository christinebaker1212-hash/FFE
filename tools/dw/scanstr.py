"""Scan files for displayable SJIS strings (chars limited to the game's font table)."""
import re, struct, sys, os, glob
HERE = os.path.dirname(__file__)

def font_chars(exe):
    b = open(exe, 'rb').read()
    o = 0x80128e90 - 0x80090800 + 0x800
    codes = struct.unpack_from('<991H', b, o)
    return set(bytes([c >> 8, c & 255]) for c in codes) | {b'\x81\x40'}

def scan(b, fc, minlen=2, ctrl=True):
    """Yield (offset, bytes) for runs of font chars (2-byte, any alignment),
    allowing the game's control codes 0x01-0x15 + param byte inside."""
    res = []
    i = 0; n = len(b)
    while i < n - 1:
        j = i; cnt = 0
        while j < n - 1:
            pair = b[j:j+2]
            if pair in fc:
                cnt += 1; j += 2; continue
            if ctrl and cnt and b[j] in (0x01,0x02,0x04,0x07,0x08,0x09,0x0c,0x0d,0x0e,0x10,0x11,0x12) :
                j += 2; continue
            break
        if cnt >= minlen:
            res.append((i, b[i:j])); i = j
        else:
            i += 1
    return res

if __name__ == '__main__':
    fc = font_chars(sys.argv[1])
    for f in sys.argv[2:]:
        b = open(f, 'rb').read()
        r = scan(b, fc)
        tot = sum(len(s) for o, s in r)
        print(f, len(r), tot)
