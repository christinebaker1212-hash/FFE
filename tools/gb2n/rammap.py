"""RAM map of the FF2 native engine: every 'section wram / hram' of tools/gb2n/src with its size
(ds lines; sizes from simple expressions and the constants it knows), overlaps reported. A section
whose line says '(shared)' in its comment overlaps others on purpose (the field's map in the menus'
RAM: the field loads it again after any menu) and is listed, not counted.

usage: python3 tools/gb2n/rammap.py"""
import os, re, glob
HERE = os.path.dirname(os.path.abspath(__file__))
CONST = {}
# the menus' modules: a '(shared)' field section may lie over their RAM (not over another field one)
MENUS = {'core.s', 'ui.s', 'vwf.s', 'grad.s', 'rules.s', 'items.s', 'save.s', 'menu.s', 'status.s',
         'magic.s', 'equip.s', 'order.s', 'words.s', 'config.s', 'extras.s'}
# the battle's modules: their '(shared)' sections may also lie over the field's dialogue RAM (no
# dialogue during a battle); title.s's '(shared)' intro state may lie over the battle's (the intro runs
# before any battle); refl.s's '(shared)' field reflection may lie over the battle's screen RAM (the field
# makes it again after a battle)
BATTLE = {'btl.s', 'btl2.s', 'btl3.s', 'btl4.s'}


def val(e):
    e = e.split(';')[0].strip().replace('$', '0x')
    return eval(e, {}, CONST)


def main():
    secs = []
    for f in sorted(glob.glob(os.path.join(HERE, 'src', '*.s'))):
        for l in open(f):
            m = re.match(r'^([A-Z_][A-Z0-9_]*)\s*=\s*([^;]+)', l)
            if m:
                try: CONST[m.group(1)] = val(m.group(2))
                except Exception: pass
    for f in sorted(glob.glob(os.path.join(HERE, 'src', '*.s'))):
        cur = None
        for l in open(f):
            t = l.split(';')[0].strip()
            m = re.match(r'section\s+(wram|hram)\s*,\s*(\S+)', t, re.I)
            if m:
                cur = [os.path.basename(f), val(m.group(2)), 0, [], '(shared)' in l]; secs.append(cur); continue
            if t.lower().startswith('section'):
                cur = None; continue
            if cur is None: continue
            m = re.match(r'^(?:([A-Za-z_.][\w.]*):)?\s*ds\s+(.+)$', t)
            if m:
                n = val(m.group(2))
                cur[3].append((m.group(1), cur[1] + cur[2], n)); cur[2] += n
    secs.sort(key=lambda s: s[1])
    bad = 0
    for k, s in enumerate(secs):
        print('%04X-%04X %-10s %s' % (s[1], s[1] + s[2] - 1, s[0], ', '.join(x[0] or '?' for x in s[3])[:90]))
        for o in secs[:k]:
            if o[1] + o[2] > s[1]:
                ok = (o[4] and s[0] in MENUS) or (s[4] and o[0] in MENUS) or \
                     (s[4] and s[0] in BATTLE and o[0] == 'dlg.s') or (o[4] and o[0] in BATTLE and s[0] == 'dlg.s') or \
                     (s[4] and s[0] == 'title.s' and o[0] in BATTLE) or (o[4] and o[0] == 'title.s' and s[0] in BATTLE) or \
                     (s[4] and s[0] == 'refl.s' and o[0] in BATTLE) or (o[4] and o[0] == 'refl.s' and s[0] in BATTLE)
                if ok: print('   (shared with %s)' % o[0])
                else: print('   ** overlaps %s' % o[0]); bad += 1
    print('%d overlaps' % bad)


if __name__ == '__main__':
    main()
