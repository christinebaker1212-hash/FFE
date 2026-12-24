#!/usr/bin/env python3
"""Strings of the programs: extract to script/puyobox/exe_quest.json and programs.json and put the English back.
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


def own(D):
    """the strings of all programs but the Quest's: {Japanese: [(program, address, room)]}; box.py has the party games' own texts"""
    S = {}
    for f, n in NAMES.items():
        if n == 'quest': continue
        b = D.get(f); base = struct.unpack_from('<I', b, 24)[0]; L = [(va, t.decode('cp932'), room) for va, t, room in find(b)]
        i = b.find('ものほん中\n\0'.encode('cp932'))                       # nothing prints this one any more
        if i > 0: L.append((base + i - 0x800, 'ものほん中\n', 12))
        for va, t, room in L:
            if t.endswith('\n') or 'ＢＯＸ' in t or t == 'キャンセルの予定': S.setdefault(t, []).append((f, va, room))
    return S


def build(C):
    T = {r['ja']: r['en'] for r in rows('programs')}; S = own(C.D); assert set(S) == set(T) and all(T.values()); n = 0
    for f in {f for v in S.values() for f, _, _ in v}:
        k = f if f.startswith('SLPS') else f.split('/')[0]; x = C.exe(k)
        L = [{'id': '%08X' % va, 'ja': t, 'en': T[t], 'room': room} for t, v in S.items() for g, va, room in v if g == f]
        # a save title is copied as a field of 64 bytes
        n += put(x, C.refs(k), L, lambda e: e.encode('cp932').ljust(63, b'\0') if 'ＢＯＸ' in e else e.encode('ascii'))
    C.info['program strings'] = (sum(map(len, S.values())), 'moved', n)


if __name__ == '__main__':
    D = disc.Disc(sys.argv[1])
    qt.merge(os.path.join(ROOT, 'script', 'puyobox', 'exe_quest.json'), [{'id': '%08X' % va, 'ja': s.decode('cp932'), 'en': '', 'room': room} for va, s, room in find(D.get('QUEST/QUEST.EXE'))])
    qt.merge(os.path.join(ROOT, 'script', 'puyobox', 'programs.json'), [{'id': 'string:%02d' % i, 'ja': t, 'en': ''} for i, t in enumerate(own(D))])
