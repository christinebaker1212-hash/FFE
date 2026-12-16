"""Editing pass helper: list unique translated strings in a stable order, English only.

  review.py dump START N [GROUP]   print entries START..START+N as 'FIELD ID | en' (\\n shown as ' / ',
                                   {01} page breaks as ' || '), one per unique ja
  review.py dumpj START N [GROUP]  the same with the Japanese
  review.py show FIELD ID...       print ja and en of the given messages
Fixes are written as tr.py batch files ('@FIELD ID' + text) and stored with 'tr.py put'."""
import json, sys, os
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import tr

def uniq(group=None):
    seen, out = set(), []
    for name in tr.all_fields(group):
        for r in tr.load(name):
            if r.get('en') and r['ja'] not in seen:
                seen.add(r['ja']); out.append((name, r))
    return out

def flat(s):
    return s.replace('{01}', ' || ').replace('\n', ' / ')

if __name__ == '__main__':
    a = sys.argv[1:]
    if a[0] == 'dump':
        u = uniq(a[3] if len(a) > 3 else None)
        s, n = int(a[1]), int(a[2])
        for k, (name, r) in enumerate(u[s:s + n], s):
            print('%d %s %d | %s' % (k, name, r['id'], flat(r['en'])))
        print('# total', len(u))
    elif a[0] == 'dumpj':
        u = uniq(a[3] if len(a) > 3 else None)
        s, n = int(a[1]), int(a[2])
        for k, (name, r) in enumerate(u[s:s + n], s):
            print('%d %s %d\n J %s\n E %s' % (k, name, r['id'], flat(r['ja']).replace('　', ''), flat(r['en'])))
        print('# total', len(u))
    elif a[0] == 'show':
        name = a[1]
        rows = tr.load(name)
        for i in a[2:]:
            r = tr.row(name, rows, int(i))
            print('@%s %s\n%s\n%s\n' % (name, i, r['ja'], r['en']))
