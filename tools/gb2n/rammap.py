"""RAM map of the FF2 native engine: every 'section wram / hram' of tools/gb2n/src with its size
(ds lines; sizes from simple expressions and the constants it knows), overlaps reported.

usage: python3 tools/gb2n/rammap.py"""
import os, re, glob
HERE = os.path.dirname(os.path.abspath(__file__))
CONST = {}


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
                cur = [os.path.basename(f), val(m.group(2)), 0, []]; secs.append(cur); continue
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
        if k and secs[k - 1][1] + secs[k - 1][2] > s[1]:
            print('   ** overlaps the section before'); bad += 1
    print('%d overlaps' % bad)


if __name__ == '__main__':
    main()
