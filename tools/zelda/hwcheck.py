"""Hardware rules a Game Boy Color submission had to keep, checked at run time.
   GBEMU=dir python3 tools/zelda/hwcheck.py JAPANESE.gbc ENGLISH.gbc GAME PART [SEED]
PART = boot | menus | text K/N | rooms.  The same inputs go to both ROMs; the emulator records every access the
hardware does not allow (tools/gbc/shim.c, AU_*), with the place in the code. What only the English does is a fault."""
import sys, os, random
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harness import *
from gbemu import L
WARP = {'ages': 0xC47, 'seasons': 0xC63}; FLAG = {'ages': 0x6D1, 'seasons': 0x6CB}
INV = {'ages': 0x688, 'seasons': 0x680}
def newgame(rom, seed=1, model=0x205):
    """power on -> new file -> opening -> free to move"""
    L.em_seed(seed); g = Z(rom, model=model); g.audit()
    g.run(300); g.press('start'); g.run(120); g.press('start'); g.run(60); g.press('start'); g.run(110)
    g.press('a'); g.run(60); g.press('a'); g.run(60); g.press('a'); g.run(20); g.press('start'); g.run(20); g.press('a'); g.run(90)
    g.press('a'); g.run(60); g.press('a')
    for k in range(45): g.run(60); g.press('a')
    return g
def free(g, n): w = g.wram; w[0xC02] = 0; w[FLAG[n]] |= 4
def boot(g, n):
    free(g, n); g.run(6, 'start+select'); g.run(100); g.press('down'); g.run(20); g.press('a'); g.run(150); sr = bytes(g.sram)
    h = Z(g.rom); h.audit(); h.sram[:] = sr; h.run(300); h.press('start'); h.run(120); h.press('start'); h.run(60); h.press('start'); h.run(110)
    h.press('a'); h.run(60); h.press('a'); h.run(300); return [g, h]
def menus(g, n):
    free(g, n); w = g.wram
    for i in range(0x200): w[0x700 + i] |= 0x10         # every room visited: the warp map needs a tree to stop at
    for i, v in enumerate((5, 1, 3, 6, 0x16, 0x19, 0x15, 0x0D, 4, 0x0F)): w[INV[n] + i] = v
    g.press('start'); g.run(80)
    for k in range(5): g.press('right'); g.run(80)
    for k in range(2): g.press('select'); g.run(90); g.press('right'); g.run(90)
    g.press('start'); g.run(100); g.press('select'); g.run(120); g.press('a'); g.run(60); g.press('b'); g.run(20); g.press('b'); g.run(120)
    for m in (3, 4, 5, 6, 7, 8, 10):
        w[0xBA0] = 0
        for a in range(0xBCC, 0xBD0): w[a] = 0
        w[0xBCB] = m; g.run(130)
        for k in ('right', 'a', 'down', 'b'): g.press(k); g.run(40)
        g.press('start'); g.run(60); g.press('b'); g.run(120)
    return [g]
def text(g, n, share):
    import json
    k, c = map(int, share.split('/'))
    for i in range(0x20): g.wram[0x7460 + i] = 0x41 if i < 5 else 0        # the secret word ({0A:02}) the game writes before the message; without it noise is printed
    st = g.save()
    rows = [r['id'] for r in json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../script/zelda/%s_text.json' % n))) if r['id'] >= '0400' and r['ja'] and r['id'][:2] != '0D'][k::c]
    for t in rows: g.load(st); g.play(int(t, 16), limit=1500)
    print(len(rows), 'messages', end=' '); return [g]
def rooms(g, n):
    random.seed(7); w = g.wram; a = WARP[n]; st = g.save()
    for k in range(40):
        g.load(st)
        for i, v in enumerate((0x80 | random.choice((0, 1, 2, 3, 4, 5)), random.randrange(256), 0, 0x57, 3)): w[a + i] = v
        g.run(90); g.run(40, random.choice(('up', 'down', 'left', 'right')))
    return [g]
if __name__ == '__main__':
    jp, en, n, part = sys.argv[1:5]; rest = sys.argv[5:]; res = []
    for rom in (jp, en):
        g = newgame(rom); gs = {'boot': boot, 'menus': menus, 'rooms': rooms}[part](g, n) if part != 'text' else text(g, n, rest[0]); d = {}; low = 0xFFFF
        for x in gs:
            r, l = x.audited(); low = min(low, l)
            for kind, b, p, ex, c in r: d.setdefault(kind, []).append('%02X:%04X(%04X)x%d' % (b, p, ex, c))
        res.append((d, low))
    for lab, (d, low) in zip(('Japanese', 'English '), res):
        print(n, part, lab, 'lowest stack %04X' % low, d or 'no illegal access')
