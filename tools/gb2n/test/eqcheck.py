"""Check the native eq_update (src/rules.s) against FF2's own 'update character equipment' (00/98A2):
random party set-ups (equipment from every slot's range, stats, skill levels, handedness) in save
pages; FF2's routine in py65 vs the native routine in a test build (--eqtest) in PyBoy; record 1
$6116-$612F, the hands and the battle record compared.

usage: python3 tools/gb2n/test/eqcheck.py [CASES] [--nes build/ff2_en.nes]"""
import os, sys, random, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
sys.path.insert(0, HERE)
from ref65 import Ref


def make_page(rng):
    p = bytearray(0x300)
    for m in range(4):
        r1, r2 = 0x100 + 64 * m, 0x200 + 64 * m
        p[r1] = m | (0x80 if rng.random() < 0.3 else 0)
        for k in range(6):
            p[r1 + 0x10 + k] = rng.randint(1, 99)
            p[r1 + 0x20 + k] = rng.randint(1, 99)
        p[r1 + 0x19] = rng.choice([0] + list(range(0x70, 0x7A)))
        p[r1 + 0x1A] = rng.choice([0] + list(range(0x7A, 0x8E)))
        p[r1 + 0x1B] = rng.choice([0] + list(range(0x8E, 0x98)))
        hands = [0, 0, 0x30] + list(range(0x31, 0x70))
        p[r1 + 0x1C] = rng.choice(hands)
        p[r1 + 0x1D] = rng.choice(hands)
        for k in range(8):
            p[r2 + 2 * k] = rng.randint(0, 15); p[r2 + 2 * k + 1] = rng.randint(0, 99)
        p[r2 + 0x30] = rng.randint(0, 15); p[r2 + 0x32] = rng.randint(0, 15)
    return p


def main():
    a = sys.argv[1:]
    nes = a[a.index('--nes') + 1] if '--nes' in a else os.path.join(ROOT, 'build', 'ff2_en.nes')
    cases = int(a[0]) if a and a[0].isdigit() else 8
    from pyboy import PyBoy
    rng = random.Random(2)
    bad = 0
    for c in range(cases):
        page = make_page(rng)
        ref = Ref(nes)
        ref.load(0x6000, page)
        for m in range(4):
            ref.call(0x98A2, bank=0, a=m)
        sp = os.path.join(ROOT, 'build', 'eqcase.bin'); open(sp, 'wb').write(page)
        gb = os.path.join(ROOT, 'build', 'ff2n_eq.gb')
        subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'gb2n', 'build.py'), '--nes', nes, '--save', sp,
                        '--out', gb, '--eqtest'], check=True, capture_output=True)
        sym = {l.split()[1]: int(l.split()[0], 16) for l in open(gb[:-3] + '.lab')}
        pb = PyBoy(gb, window='null', cgb=True)
        for _ in range(200):
            pb.tick(1, False)
            if pb.memory[sym['eq_done']] == 0xA5: break
        g = pb.memory
        for m in range(4):
            r1 = 0x6100 + 64 * m
            want = ref.mem[r1 + 0x16:r1 + 0x30]
            have = bytes(g[0xD100 + 64 * m + k] for k in range(0x16, 0x30))
            wb = ref.mem[0x7D7A + 48 * m:0x7D7A + 48 * m + 48]
            hb = bytes(g[sym['btl_recs'] + 48 * m + k] for k in range(48))
            if want != have or wb != hb:
                bad += 1
                print('case %d member %d differs' % (c, m))
                print('  rec1 want', want.hex(), '\n       have', have.hex())
                print('  btl  want', wb.hex(), '\n       have', hb.hex())
        pb.stop(save=False)
    print('%d cases x 4 members: %d differ' % (cases, bad))


if __name__ == '__main__':
    main()
