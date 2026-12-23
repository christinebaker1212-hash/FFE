#!/usr/bin/env python3
"""Strings of the programs: extract to script/puyobox/exe_*.json and put the English back.
  extract:  exestr.py DISC.bin        Rows: id (address), ja, en, room (bytes up to the next object)."""
import sys, struct
import exetext, disc, questtext as qt
from common import *

NAMES = {'SLPS_031.14': 'slps', **{'%s/%s.EXE' % (n, n): n.lower() for n in 'GOCHA1 GOCHA2 HORI2 HORI4 KOUSIKI MINPUYO PCOMI PUYO1 PUYO2 QUEST'.split()}}


def find(exe):
    """every address the program refers to that starts a NUL-terminated Shift-JIS string"""
    import re
    R = exetext.Refs(exe); base = R.base; out = []; end = base + len(exe) - 0x800
    for va in sorted(set(R.words) | set(R.pairs)):
        o = va - base + 0x800
        if va % 4 or not 0x800 <= o < len(exe): continue
        m = exetext.STR.match(exe, o)
        if not m or exe[m.end()] or not re.search(exetext.SJ, m.group()) or len(m.group()) > 300: continue
        if len(m.group()) < 4 and va not in R.pairs: continue       # switch tables look like single characters
        if out and va < out[-1][0] + out[-1][2]: print('inside', hex(va), m.group().decode('cp932', 'replace')); continue
        e = m.end(); q = e + 4 & ~3; q = next((v for v in range(e, q) if exe[v]), q); out.append((va, m.group(), q - o))
    return out


def put(x, refs, rows, enc, reuse=True):
    """in place when it fits, otherwise into free space with every reference moved"""
    moved = []; free = []
    for r in rows:
        if not r['en']: continue
        va = int(r['id'], 16); ja = r['ja'].encode('cp932'); assert bytes(x.d[x.off(va):x.off(va) + len(ja) + 1]) == ja + b'\0', r['id']
        e = enc(r['en']) + b'\0'
        if len(e) <= r['room']: x.put(va, e + bytes(r['room'] - len(e)))
        else: moved.append((va, e)); free.append((va, r['room']))
    if reuse:
        for va, n in free:
            if n >= 8: x.put(va, bytes(n)); x.release(va, n)
    seen = {}
    for va, e in sorted(moved, key=lambda t: -len(t[1])):
        if e not in seen: seen[e] = x.alloc(len(e)); x.put(seen[e], e)
        exetext.repoint(x, refs, va, seen[e])
    return len(moved)


if __name__ == '__main__':
    D = disc.Disc(sys.argv[1])
    for f, n in NAMES.items():
        rows_ = [{'id': '%08X' % va, 'ja': s.decode('cp932'), 'en': '', 'room': room} for va, s, room in find(D.get(f))]
        qt.merge(os.path.join(ROOT, 'script', 'puyobox', 'exe_%s.json' % n), rows_); print(n, len(rows_))
