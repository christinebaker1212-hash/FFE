"""verify.py ORIGINAL.bin BUILT.bin [PATCH.bps]: checks of a finished image
sectors     sync, address, EDC and ECC of every sector
directory   every ISO file inside the image, no two overlap; every archive member unpacks and every program's own directory lists its sizes
code        no loaded register used in the load's delay slot, in every changed word of every program
text        no Japanese string left in a program; every row of script/puyobox is translated
patch       original + patch = image, byte for byte"""
import glob, hashlib, json, os, re, sys
import numpy as np
import disc, vdd
from common import ROOT
sys.path.insert(0, os.path.join(ROOT, 'tools'))
JA = lambda c: '\u3040' <= c < '\u30fb' or '\u4e00' <= c < '\u9fff'
TABLES = 'ったぷよ', 'あいうえお', 'ノーマル'                      # orders of the letters in the (replaced) letter pictures: tables, never shown


def exes(D): return [n for n in D.files if n.endswith('.EXE') or n.startswith('SLPS')]


def directory(O, D):
    bad = []; f = sorted((a, (z + 2047) // 2048, n) for n, (a, z, _) in D.files.items())
    bad += [('overlap', x[2], y[2]) for x, y in zip(f, f[1:]) if x[0] + x[1] > y[0]] + [('outside', x[2]) for x in f if x[0] + x[1] > D.n]; count = 0
    if sorted(O.files) != sorted(D.files): bad.append('file names')
    P = {n: (O.get(n), D.get(n)) for n in exes(D)}
    for v in D.files:
        if not v.endswith('.VDD'): continue
        a, b = O.get(v), D.get(v); A, B = vdd.members(a), vdd.members(b)
        if [m[0] for m in A] != [m[0] for m in B]: bad.append((v, 'members'))
        for (n, s, z), (n1, s1, z1) in zip(A, B):
            count += 1; x, y = a[s:s + z], b[s1:s1 + z1]
            if x == y: continue
            if vdd.iscnx(x) != vdd.iscnx(y): bad.append((v, n, 'packing'))
            if vdd.iscnx(y): vdd.unpack(y)
        for e, (p, q) in P.items():
            if e.split('/')[0] != v.split('/')[0] and not ('/' not in v and '/' not in e): continue
            r, t = disc.dir_records(p, a), disc.dir_records(q, b)
            if [len(r[i]) for i in r] != [len(t[i]) for i in t]: bad.append((v, e, 'records', [A[i][0] for i in r if len(r[i]) != len(t[i])]))
    return count, bad


def code(O, D):
    bad = []; n = 0
    for e in exes(D):
        a, b = (np.frombuffer(X.get(e), '<u4') for X in (O, D)); assert len(a) == len(b), e; W = b.tolist(); base = W[6] - 0x800
        load = lambda w: w >> 26 in (32, 33, 34, 35, 36, 37, 38) and w >> 16 & 31
        def uses(v):
            op = v >> 26; s, t = v >> 21 & 31, v >> 16 & 31
            return () if op in (2, 3, 15) else (s, t) if op in (0, 4, 5) or 40 <= op <= 46 else (s,)
        def real(w):
            """an instruction the R3000 has (data between the functions is not)"""
            op = w >> 26; return w & 63 in (0, 2, 3, 4, 6, 7, 8, 9, 12, 16, 17, 18, 19, 24, 25, 26, 27, 32, 33, 34, 35, 36, 37, 38, 39, 42, 43) and (w & 63 > 3 or not w >> 21 & 31) if op == 0 else op in (1, 2, 3, 16, 18, 50, 58) or 4 <= op <= 15 or 32 <= op <= 38 and w >> 21 & 31 or 40 <= op <= 46
        for i in np.flatnonzero(a != b).tolist():
            n += 1
            for k in (i - 1, i):
                if k < 512 or k + 1 >= len(W) or not load(W[k]): continue
                p = W[k - 1]; op = p >> 26; nxt = [k + 1]                                                  # after a delay slot: both ways
                if op in (2, 3): nxt = [((p & 0x3ffffff) << 2 | 0x80000000) - base >> 2]
                elif op in (1, 4, 5, 6, 7): nxt = [k + 1, k + ((p & 0xffff ^ 0x8000) - 0x8000)]
                elif op == 0 and p & 63 in (8, 9): nxt = []
                bad += [(e, hex(base + 4 * k)) for x in nxt if 512 <= x < len(W) and all(map(real, W[k - 2:k + 2])) and load(W[k]) in uses(W[x])]
    return n, sorted(set(bad))


def text(D):
    pat = re.compile(rb'(?:[\x81-\x9f\xe0-\xea][\x40-\x7e\x80-\xfc]|[\x20-\x7e\n%]){2,}\0'); bad = []; n = 0
    for e in exes(D):
        for m in pat.finditer(D.get(e), 0x800):
            try: s = m.group()[:-1].decode('cp932')
            except UnicodeDecodeError: continue
            if sum(map(JA, s)) >= max(2, .5 * len(s.strip())) and re.search('[\u3041-\u30f6]{2}', s) and len(s) > 2 and not any(t in s for t in TABLES): bad.append((e, hex(m.start()), s[:20]))
    for f in sorted(glob.glob(ROOT + '/script/puyobox/*.json')):
        for r in json.load(open(f)):
            def walk(x, k=''):
                nonlocal n
                if isinstance(x, dict): [walk(v, q) for q, v in x.items()]
                elif isinstance(x, list): [walk(v, k) for v in x]
                elif isinstance(x, str) and k.startswith('en'): n += 1; bad.extend([(os.path.basename(f), r.get('id'), x[:20])] if any(map(JA, x)) else [])
            walk(r)
            if not r.get('en') and r.get('ja') and 'en' in r and r['id'] != 'P2_EDIT:pieces': bad.append((os.path.basename(f), r.get('id'), 'empty'))
    return n, bad


if __name__ == '__main__':
    src, new = (open(p, 'rb').read() for p in sys.argv[1:3]); O, D = disc.Disc(sys.argv[1]), disc.Disc(sys.argv[2])
    for n, x in (('original', src), ('built', new)): print(n, len(x), 'SHA-1', hashlib.sha1(x).hexdigest())
    print('bad sectors', disc.check(sys.argv[2])); print('archive members %d, faults %s' % directory(O, D)); print('changed words %d, load delay faults %s' % code(O, D)); print('strings %d, Japanese left %s' % text(D))
    if len(sys.argv) > 3:
        import bps
        print('patch gives the image:', bps.apply(src, open(sys.argv[3], 'rb').read()) == new)
