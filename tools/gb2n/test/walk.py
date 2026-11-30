"""Test helper: a walking route on a normal map (FF2's passability from the ROM's tile properties,
fdata / maps.py), as a key sequence for the SameBoy driver (16 frames a step).

usage: python3 tools/gb2n/test/walk.py NES MAP X0 Y0 X1 Y1   -> e.g. 'r*32,u*16'"""
import os, sys
from collections import deque
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.dirname(HERE))
import maps as M


def passable(rom, m):
    mm = M.metamap(rom, m)
    tp = rom.bank(0)[0x0B00:0x0C00]
    def ok(x, y):
        if x < 0 or y < 0 or x > 31 or y > 31: return False
        c = mm[y][x]
        if c >= 0x39: return True                 # (triggers: chests block, but routes avoid them)
        p = tp[2 * c]
        if p >= 0x40: return False                # (exits / entrances: not on test routes)
        if p >= 0x10: return False
        return (p & 9) == 0
    return ok


def route(rom, m, a, b):
    ok = passable(rom, m)
    prev = {a: None}
    q = deque([a])
    while q:
        c = q.popleft()
        if c == b: break
        for d, (dx, dy) in (('r', (1, 0)), ('l', (-1, 0)), ('d', (0, 1)), ('u', (0, -1))):
            n = (c[0] + dx, c[1] + dy)
            if n not in prev and (ok(*n) or n == b):
                prev[n] = (c, d); q.append(n)
    if b not in prev: return None
    path, c = [], b
    while prev[c]: c, d = prev[c][0], prev[c][1]; path.append(d)
    path.reverse()
    out = []
    for d in path:
        if out and out[-1][0] == d: out[-1][1] += 16
        else: out.append([d, 16])
    return ','.join('%s*%d' % (d, n) for d, n in out)


if __name__ == '__main__':
    rom = M.Rom(sys.argv[1])
    v = [int(x, 0) for x in sys.argv[2:8]]
    print(route(rom, v[0], (v[1], v[2]), (v[3], v[4])))
