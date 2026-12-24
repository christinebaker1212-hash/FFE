"""Writes the tables of docs/glossary-puyobox.md from the script (everything from "## Items" on)."""
import os
import re

from common import rows

P = os.path.join(os.path.dirname(__file__), '../../docs/glossary-puyobox.md')
flat = lambda s: re.sub(r'\{[^}]*\}', '', s).replace('　', ' ').replace('\n', ' / ').replace('|', '\\|').strip(' /')


def table(title, L):
    seen = set(); o = ['## ' + title, '', '| Japanese | English |', '|---|---|']
    for a, b in L:
        k = flat(a), flat(b)
        if k in seen or not k[0]: continue
        seen.add(k); o.append('| %s | %s |' % k)
    return '\n'.join(o) + '\n'


def main():
    head = open(P).read().split('## Items\n')[0].rstrip('\n') + '\n\n'
    pick = lambda f, *p: [(r['ja'], r['en']) for r in rows(f) if r['id'].startswith(p)]
    T = [table('Items', [(r['ja'], r['en']) for r in rows('quest_items') if r['id'].endswith(':name')]),
         table('Attacks (Jumbled Puyo Puyo)', [(r['ja'], r['en']) for r in rows('box') if re.fullmatch(r'attack:\d+', r['id'])]),
         table('Settings and menu words (Puyo BOX)', pick('box', 'label')),
         table('Puyo Comi! names', pick('comi', 'name')), table('Puyo Comi! nicknames', pick('comi', 'nickname')),
         table('Lettering in pictures', [(r['ja'], r['en']) for r in rows('pics')]),
         table('Program (debug) strings and words of the PocketStation', [(r['ja'], r['en']) for r in rows('programs')] + pick('comi', 'pocket'))]
    open(P, 'w').write(head + '\n'.join(T))


main()
