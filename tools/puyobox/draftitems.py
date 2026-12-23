#!/usr/bin/env python3
"""index|name|description -> quest_items.json.  Equipment descriptions are one line; the numbers line is made from the Japanese."""
import sys, re
import quest as q, draft
from common import rows, save
R = {r['id']: r for r in rows('quest_items')}; bad = []
for l in sys.stdin:
    if not l.strip(): continue
    i, n, d = l.rstrip('\n').split('|'); a, b = R['ITEM:%03d:name' % int(i)], R['ITEM:%03d:desc' % int(i)]; a['en'] = n
    if int(i) in range(32, 144):
        st = b['ja'].split('\n', 1)[1]
        for x, y in (('攻', 'ATK'), ('防', 'DEF'), ('速\u3000\u3000', 'SPD\u3000')): assert x in st, i; st = st.replace(x, y)
        b['en'] = '{spd:0}' + d + '\n' + st
        if q.width(d) > 210: bad.append('%s wide %d' % (i, q.width(d)))
    else:
        b['en'], e = draft.wrap(draft.expand(d), rid=i); bad += e
        if draft.tokens(b['ja']) != draft.tokens(b['en']): bad.append(i + ' tokens')
    if q.width(n) > 108: bad.append('%s name %d' % (i, q.width(n)))
save('quest_items', list(R.values())); print(sum(not r['en'] for r in R.values()), 'empty'); print('\n'.join(bad))
