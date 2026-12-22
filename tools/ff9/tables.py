#!/usr/bin/env python3
"""Word tables of the field and world text (code 04): F9 04, u8 n, n x u16 offset (from the first offset), strings
separated by F7, FF.  Code 06 t i inserts word i of table t.  Japanese = English in script/ff9/src/tables.txt."""
import os, struct, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import enc, ftext, script
from glyphtab import MAIN
SRC = os.path.normpath(HERE + '/../../script/ff9/src/tables.txt')

def load():
    T = {}; cur = None
    for l in open(SRC, encoding='utf-8'):
        l = l.rstrip('\n')
        if not l or l[0] == '#': continue
        if l[0] == '[': cur = []; T[l] = cur; continue
        cur.append(tuple(l.split(' = ', 1)))
    return {tuple(j for j, _ in v): [e for _, e in v] for v in T.values()}
TAB = load()

def parse(b, p):
    """Raw words of the table whose code F9 04 is at p."""
    n = b[p + 2]; q = p + 3; o = [struct.unpack_from('<H', b, q + 2 * k)[0] for k in range(n)] + [None]
    end = b.index(b'\xff', q + o[-2]); return [bytes(b[q + s:end if e is None else q + e - 1]) for s, e in zip(o, o[1:])]

def japanese(b, p, area): return tuple(ftext.decode(w + b'\xff', area, MAIN) for w in parse(b, p))

def build(words):
    s = [bytes(enc.encode('一', w.replace('/', '\\/'), 1, 1, strict=True, cap=9999).body[:-1]) for w in words]; o = []; at = 2 * len(s)
    for w in s: o.append(at); at += len(w) + 1
    return b'\xF9\x04' + bytes([len(s)]) + struct.pack('<%dH' % len(o), *o) + b'\xF7'.join(s) + b'\xFF'

def convert(b, p, area):
    ja = japanese(b, p, area); assert ja in TAB, ja
    return build(TAB[ja])
