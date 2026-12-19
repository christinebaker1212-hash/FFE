"""Digimon World script (DG.SCN / MAPHEAD.SCN) text blocks.

A text block is the script op 0x1a (pad byte 00) followed by message bytes:
  SJIS pairs, control codes (01..15 + 1 arg byte; 03 takes 3 arg bytes),
  0d 00 = end of line, and 0d 00 00 00 = end of message.
"""
import struct, sys

DG_HDR = 226

def sections(dg):
    offs = struct.unpack_from('<%dI' % DG_HDR, dg, 0)
    out = []
    for i in range(DG_HDR - 1):
        a, b = offs[i], offs[i + 1]
        if a == 0 or b < a:
            break
        out.append((a, b))
    return out

def parse_msg(b, p, fc):
    """Parse message bytes at p. Return (end, tokens) where end is just after 00 00, or None."""
    toks = []
    n = len(b)
    while p < n:
        c = b[p]
        if c >= 0x80:
            if p + 1 >= n: return None
            pair = bytes(b[p:p + 2])
            if fc is not None and pair not in fc: return None
            toks.append(("c", (c << 8) | b[p + 1])); p += 2
        elif c == 0x0d:
            if p + 1 >= n or b[p + 1] != 0: return None
            p += 2
            if p + 1 < n and b[p] == 0 and b[p + 1] == 0:
                toks.append(('end',)); return p + 2, toks
            toks.append(('nl',))
        elif c == 0x03:
            toks.append(('k', b[p:p + 4])); p += 4
        elif 0x01 <= c <= 0x15:
            toks.append(('k', b[p:p + 2])); p += 2
        else:
            return None
    return None

def find_blocks(b, fc, lo=0, hi=None):
    """Find 1a 00 text blocks in b[lo:hi] (halfword aligned)."""
    hi = len(b) if hi is None else hi
    out = []
    p = lo
    while p < hi - 4:
        if b[p] == 0x1a and b[p + 1] == 0:
            r = parse_msg(b, p + 2, fc)
            if r and r[0] <= hi and any(t[0] == 'c' for t in r[1]):
                out.append((p, r[0], r[1]))
                p = r[0]
                continue
        p += 2
    return out

def tok_text(toks):
    """Tokens -> readable text: SJIS decoded, \\n for line ends, {CC:XX} for codes."""
    out = []
    for t in toks:
        if t[0] == 'c':
            out.append(bytes([t[1] >> 8, t[1] & 255]).decode('cp932'))
        elif t[0] == 'nl':
            out.append('\n')
        elif t[0] == 'k':
            k = t[1]
            out.append('{%02X:%s}' % (k[0], k[1:].hex().upper()))
    return ''.join(out)

import re as _re
SPK = _re.compile(r'^\{01:(0[0-9A-F])\}([^{}\n]+)\{01:01\}\n')

def split_speaker(text):
    m = SPK.match(text)
    if m and m.group(1) != '01':
        return text[:m.end() - 1], text[m.end():]
    return '', text
