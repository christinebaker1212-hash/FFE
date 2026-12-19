"""EXE / overlay string discovery with reference analysis.

A "string" is a run of font characters / control codes / printable ASCII ending in
NUL, starting at a NUL boundary. References found:
  ptr  - a 32-bit word in the image equal to the address
  hilo - lui rX,hi + (addiu|ori|lb|lbu|lh|lhu|lw) rY,lo(rX) in code
  gp   - addiu rY, gp, off  (gp-relative)
"""
import struct, collections, os, sys
sys.path.insert(0, os.path.dirname(__file__))
import scanstr

GP = 0x8014582c
LO_OPS = (0x09, 0x0d, 0x20, 0x21, 0x23, 0x24, 0x25)


def refs_map(body, base, gp=GP, code_end=None):
    """Return dict addr -> list of (kind, where)."""
    n = len(body) // 4
    words = struct.unpack_from('<%dI' % n, body)
    out = collections.defaultdict(list)
    lim = n if code_end is None else (code_end - base) // 4
    for i, w in enumerate(words):
        if base <= w < base + len(body) + 0x100000:
            out[w].append(('ptr', base + 4 * i))
    # lui tracking per register within a window
    for i in range(lim):
        w = words[i]
        if w >> 26 != 0x0f:
            continue
        rt = (w >> 16) & 31; hi = w & 0xffff
        stop_next = False
        for j in range(i + 1, min(lim, i + 24)):
            x = words[j]; op = x >> 26
            if stop_next:
                if op in LO_OPS and (x >> 21) & 31 == rt:
                    imm = x & 0xffff
                    a = (hi << 16) | imm if op == 0x0d else ((hi << 16) + (imm - 0x10000 if imm & 0x8000 else imm)) & 0xffffffff
                    out[a].append(('hilo', base + 4 * i, base + 4 * j))
                break
            if op in LO_OPS and (x >> 21) & 31 == rt:
                imm = x & 0xffff
                if op == 0x0d:
                    a = (hi << 16) | imm
                else:
                    a = ((hi << 16) + (imm - 0x10000 if imm & 0x8000 else imm)) & 0xffffffff
                out[a].append(('hilo', base + 4 * i, base + 4 * j))
            # stop once rt is written by anything
            if op == 0 and (x >> 11) & 31 == rt and x & 0x3f not in (0x08, 0x18, 0x19, 0x1a, 0x1b):
                break
            if op not in (0, 1, 2, 3, 4, 5, 6, 7, 0x28, 0x29, 0x2a, 0x2b, 0x2e, 0x3a) and (x >> 16) & 31 == rt:
                break
            if op in (2, 3) or (op == 0 and x & 0x3f in (0x08, 0x09)):
                stop_next = True
        if gp is None:
            continue
    if gp is not None:
        for i in range(lim):
            w = words[i]
            if w >> 26 == 0x09 and (w >> 21) & 31 == 28:
                imm = w & 0xffff
                a = (gp + (imm - 0x10000 if imm & 0x8000 else imm)) & 0xffffffff
                out[a].append(('gp', base + 4 * i))
    return out


def is_text_byte_ok(b, i, fc):
    c = b[i]
    if c >= 0x80:
        return 2 if bytes(b[i:i + 2]) in fc else 0
    if 0x20 <= c < 0x7f:
        return 1
    if 1 <= c <= 0x15 and c not in (0x0b,):
        return 2 if c != 3 else 4
    return 0


def find_strings(body, base, lo, hi, fc, min_chars=1):
    """Strings in [lo, hi): (addr, bytes) for NUL-bounded runs with >= min_chars SJIS chars."""
    out = []
    p = lo - base
    end = hi - base
    while p < end:
        if body[p] == 0:
            p += 1; continue
        q = p; nj = 0; ok = True
        while q < end and body[q] != 0:
            k = is_text_byte_ok(body, q, fc)
            if not k:
                ok = False; break
            if body[q] >= 0x80: nj += 1
            q += k
        if ok and q < len(body) and body[q] == 0 and nj >= min_chars:
            out.append((base + p, bytes(body[p:q])))
            p = q
        else:
            # skip to next NUL
            while p < end and body[p] != 0: p += 1
    return out


def decode(b):
    out = []; i = 0
    while i < len(b):
        c = b[i]
        if c >= 0x80:
            out.append(b[i:i + 2].decode('cp932')); i += 2
        elif 0x20 <= c < 0x7f:
            ch = chr(c)
            out.append('{%}' if ch == '%' and False else ch); i += 1
        elif c == 0x0d:
            out.append('\n'); i += 2
        elif c == 3:
            out.append('{03:%s}' % b[i + 1:i + 4].hex().upper()); i += 4
        else:
            out.append('{%02X:%02X}' % (c, b[i + 1])); i += 2
    return ''.join(out)
