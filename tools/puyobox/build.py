#!/usr/bin/env python3
"""build.py ORIGINAL.bin OUT.bin [module,module..] [EXE]   (EXE: test image that starts this program directly)"""
import sys, importlib
import disc
from common import Ctx
MODULES = 'pics quest manzai fftext scenes cast box comi exestr'.split()


def build(src, dst, mods=MODULES, boot=None):
    D = disc.Disc(src); C = Ctx(D)
    for m in mods: importlib.import_module(m).build(C)
    out, info = C.finish()
    if boot: out['SYSTEM.CNF'] = D.get('SYSTEM.CNF').replace(b'SLPS_031.14', (boot + '\\' + boot + '.EXE').encode())
    info['moved'] = D.write(dst, out); return info


if __name__ == '__main__':
    a = sys.argv[1:]; m = a[2].split(',') if len(a) > 2 and a[2] else MODULES
    for k, v in build(a[0], a[1], m, a[3] if len(a) > 3 else None).items(): print(k, v)
