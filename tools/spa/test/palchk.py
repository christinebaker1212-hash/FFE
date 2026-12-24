"""Object palette check: a minute of the lag bot (right, a jump every 90 frames) on each level, every frame each
live object's palette slots (WRAM 4 OBJS + $27 / + $28: GBC OBJ palette 4-7, bit 7 borrowed) and the id loaded in
that slot (pal_ids); a slot whose id changes while an object keeps it is an object in the view shown in another palette's
colours (the fault the owner saw at speed). Also the slots' counts against the references to them.
    python3 tools/spa/test/palchk.py [ROM] [FRAMES] [WORKERS] [--levels A,B,..]"""
import sys
from concurrent.futures import ThreadPoolExecutor
from emu import Emu, ram, ROOT

OBJS, NOBJ = 0xD100, 28


def one(args):
    rom, R, lv, n = args
    e = Emu(rom)
    e.start(R, lv)
    pid = R['pal_ids']
    held = {}                                       # (object, ref) -> (program, slot, id)
    bad, badc, leak, ex = 0, 0, 0, []
    for i in range(n):
        e.f(1, 'r' if i % 90 < 80 else 'ra')
        ids = e.r(pid, 12)
        sl = [(ids[3 * k] | ids[3 * k + 1] << 8, ids[3 * k + 2]) for k in range(4)]
        ob = e.R(4, OBJS, NOBJ * 128)
        cx, cy = (int.from_bytes(e.r(R[k], 2), 'little') for k in ('cam_x', 'scam_y'))
        refs = [0] * 4
        now = {}
        for o in range(NOBJ):
            b = ob[o * 128:(o + 1) * 128]
            prg = b[0] | b[1] << 8
            if not prg:
                continue
            x, y = b[0x12] | b[0x13] << 8, b[0x16] | b[0x17] << 8
            vis = x < 256 or ((x - cx + 16) & 0xFFFF < 192 and (y - cy + 16) & 0xFFFF < 176)   # (in the view)
            for r in (0x27, 0x28):
                s = b[r]
                if s == 0xFF or not 4 <= (s & 0x7F) < 8:
                    continue
                refs[(s & 0x7F) - 4] += 1
                k = (o, r)
                now[k] = (prg, s, sl[(s & 0x7F) - 4][0])
                if vis and k in held and held[k][:2] == now[k][:2] and held[k][2] != now[k][2]:
                    bad += 1
                    if len(ex) < 8:
                        ex.append('frame %d object %d slot %02X: id %04X -> %04X' % (i, o, s, held[k][2], now[k][2]))
        held = now
        if i % 30 == 0 and any(refs[k] > sl[k][1] for k in range(4)):
            badc += 1
        if i % 30 == 0 and any(refs[k] < sl[k][1] for k in range(4)):
            leak += 1
    e.q()
    return 'level %2d: palette changed under an object %d times, counts below references %d / above %d (checks every 30 frames) %s' % (
        lv, bad, badc, leak, '; '.join(ex))


if __name__ == '__main__':
    a = [x for x in sys.argv[1:] if not x.startswith('--')]
    rom = a[0] if a else ROOT + '/build/spa.gbc'
    n = int(a[1]) if len(a) > 1 else 3600
    w = int(a[2]) if len(a) > 2 else 4
    lv = [int(x) for x in sys.argv[sys.argv.index('--levels') + 1].split(',')] if '--levels' in sys.argv else range(13)
    R = ram(rom)
    with ThreadPoolExecutor(w) as ex:
        for r in ex.map(one, [(rom, R, l, n) for l in lv]):
            print(r, flush=True)
