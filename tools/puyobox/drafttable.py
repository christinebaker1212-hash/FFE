#!/usr/bin/env python3
"""`japanese|english` lines -> every row with that Japanese in the given script files.  _ = full-width space, / = new line
   drafttable.py exe_quest [exe_slps ..] < lines"""
import sys
from common import rows, save
f = lambda s: s.replace('_', '\u3000').replace('/', '\n')
T = dict(map(f, l.rstrip('\n').split('|', 1)) for l in sys.stdin if '|' in l); used = set()
for n in sys.argv[1:]:
    R = rows(n)
    for r in R:
        if r['ja'] in T: r['en'] = T[r['ja']]; used.add(r['ja'])
    save(n, R); print(n, 'missing', [r['ja'] for r in R if not r['en']][:40])
print('unused', [k for k in T if k not in used][:20])
