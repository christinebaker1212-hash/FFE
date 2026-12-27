#!/usr/bin/env python3
"""Make the SD card zip from a Quartus .rbf:  python3 package.py output_files/ap_core.rbf"""
import json, os, sys, zipfile

here = os.path.dirname(os.path.abspath(__file__))
if len(sys.argv) != 2:
    sys.exit(__doc__)
rev = bytes(int(f'{i:08b}'[::-1], 2) for i in range(256))      # the Pocket wants each byte bit-reversed
bitstream = open(sys.argv[1], 'rb').read().translate(rev)
core = os.path.join('Cores', 'homebrew.PocketVideo')
meta = json.load(open(os.path.join(here, 'dist', core, 'core.json')))['core']['metadata']
name = f"{meta['author']}.{meta['shortname']}_{meta['version']}_{meta['date_release']}.zip"
with zipfile.ZipFile(name, 'w', zipfile.ZIP_DEFLATED) as z:
    for root, _, files in os.walk(os.path.join(here, 'dist')):
        for f in sorted(files):
            p = os.path.join(root, f)
            z.write(p, os.path.relpath(p, os.path.join(here, 'dist')))
    z.writestr(os.path.join(core, 'bitstream.rbf_r'), bitstream)
print(name)
