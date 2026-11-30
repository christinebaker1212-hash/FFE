"""Check the native FF2 sound driver (src/snd.s) against FF2's own (0D/9800): for each song and a
few tick counts, FF2's 'update music' run N times in py65 from the song's start, and the native
driver N times in a test build (--sndtest S N) in PyBoy; the driver's zero page $B0-$E7 and its
$6F00-$6F5D page compared byte for byte.

usage: python3 tools/gb2n/test/sndcheck.py [--songs 0-30] [--ticks 1,60,600,3000] [--nes FILE]"""
import os, sys, subprocess
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..', '..'))
sys.path.insert(0, HERE)
from ref65 import Ref

MZ, MW = 0xCE50, 0xCF40


def main():
    a = sys.argv[1:]
    nes = a[a.index('--nes') + 1] if '--nes' in a else os.path.join(ROOT, 'build', 'ff2_en.nes')
    lo, hi = map(int, (a[a.index('--songs') + 1] if '--songs' in a else '0-30').split('-'))
    ticks = [int(t) for t in (a[a.index('--ticks') + 1] if '--ticks' in a else '1,60,600,3000').split(',')]
    from pyboy import PyBoy
    bad = 0
    gb = os.path.join(ROOT, 'build', 'ff2n_snd.gb')
    for song in range(lo, hi + 1):
        for n in ticks:
            ref = Ref(nes)
            for z in (0xB1, 0xB3, 0xB5):
                ref.mem[z] = 0xFF
            ref.mem[0xE0] = 0x40 | song
            for _ in range(n):
                ref.call(0x9800, bank=13)
            subprocess.run([sys.executable, os.path.join(ROOT, 'tools', 'gb2n', 'build.py'), '--nes', nes, '--out', gb,
                            '--sndtest', str(song), str(n)], check=True, capture_output=True)
            sym = {l.split()[1]: int(l.split()[0], 16) for l in open(gb[:-3] + '.lab')}
            pb = PyBoy(gb, window='null')
            for _ in range(600):
                pb.tick(1, False)
                if pb.memory[sym['eq_done']] == 0xA5: break
            g = pb.memory
            zp_w = bytes(ref.mem[0xB0:0xE8]); zp_h = bytes(g[MZ + k] for k in range(0xB0, 0xE8))
            pg_w = bytes(ref.mem[0x6F00:0x6F5E]); pg_h = bytes(g[MW + k] for k in range(0x5E))
            ok = zp_w == zp_h and pg_w == pg_h
            if not ok:
                bad += 1
                print('song %d, %d ticks differ' % (song, n))
                for nm, w, h, base in (('zp', zp_w, zp_h, 0xB0), ('6F', pg_w, pg_h, 0)):
                    d = [k for k in range(len(w)) if w[k] != h[k]]
                    if d: print('  %s at %s' % (nm, ' '.join('%02X:%02X/%02X' % (base + k, w[k], h[k]) for k in d[:12])))
            pb.stop(save=False)
    print('%d songs x %d tick counts: %d differ' % (hi - lo + 1, len(ticks), bad))


if __name__ == '__main__':
    main()
