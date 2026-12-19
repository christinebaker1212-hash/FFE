"""Build the English Digimon World image.
usage: build.py ORIGINAL.bin OUT.bin [--jp JPDIR]
JPDIR holds the files extracted from the original (tools/dw/extract_iso.py)."""
import os, sys, argparse
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import disc, engine, build_scn

ROOT = os.path.normpath(os.path.join(HERE, '..', '..'))
SCRIPT = os.path.join(ROOT, 'script', 'dw')


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('src'); ap.add_argument('out'); ap.add_argument('--jp', required=True)
    a = ap.parse_args()
    img = disc.Image(a.src)
    report = []
    exe = bytearray(img.read('/SLPS_017.97'))
    engine.patch_exe(exe)
    mh, dg = build_scn.build(a.jp, SCRIPT, report)
    img.replace('/SLPS_017.97', bytes(exe))
    img.replace('/SCN/MAPHEAD.SCN', mh)
    img.replace('/SCN/DG.SCN', dg)
    img.save(a.out)
    cue = os.path.splitext(a.out)[0] + '.cue'
    open(cue, 'w').write('FILE "%s" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n' % os.path.basename(a.out))
    for r in report: print('WARN', r)
    print('wrote', a.out, cue)


if __name__ == '__main__':
    main()
