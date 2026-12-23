"""Shared by the build modules: script rows, archives, file updates."""
import json, os, struct
import vdd, disc
ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')


def rows(name): return json.load(open(os.path.join(ROOT, 'script', 'puyobox', name + '.json')))
def save(name, r):
    with open(os.path.join(ROOT, 'script', 'puyobox', name + '.json'), 'w') as f: json.dump(r, f, ensure_ascii=False, indent=1); f.write('\n')
def patch_src(name): return os.path.join(ROOT, 'tools', 'puyobox', 'patch', name)


class Archive:
    def __init__(s, name, data): s.name = name; s.b = data; s.M = vdd.members(data); s.new = {}
    def index(s, n):
        k = [i for i, m in enumerate(s.M) if m[0].split('.')[0] == n]; assert len(k) == 1, (s.name, n, k); return k[0]
    def raw(s, i): _, a, z = s.M[i]; return s.b[a:a + z]
    def get(s, i):
        if isinstance(i, str): i = s.index(i)
        if i in s.new: return s.new[i]
        x = s.raw(i); return vdd.unpack(x) if vdd.iscnx(x) else x
    def set(s, i, d):
        if isinstance(i, str): i = s.index(i)
        if d != s.get(i): s.new[i] = bytes(d)
    def finish(s, exe):
        """packs the changed members; exe: bytearray of the program whose directory lists this archive"""
        old = disc.dir_records(bytes(exe), s.b); out = {}
        for i, d in s.new.items():
            x = s.raw(i); p = vdd.pack(d, x[4:7].decode('latin1').rstrip('\0')) if vdd.iscnx(x) else d
            assert not vdd.iscnx(p) or vdd.unpack(p) == d
            out[i] = p; assert old[i], (s.name, i)
            for o in old[i]: struct.pack_into('<II', exe, o, len(p), len(d))
        return vdd.build(s.b, out)


class Fit:
    """space inside one buffer: gaps left by old text plus the end of the file"""
    def __init__(s, data, base, limit): s.d = bytearray(data); s.base = base; s.limit = limit; s.gaps = []
    def gap(s, o, n):
        e = o + n & ~1; o = o + 1 & ~1
        if e > o: s.gaps.append([o, e - o])
    def join(s):
        g = []
        for a, n in sorted(s.gaps):
            if g and a <= g[-1][0] + g[-1][1] + 1: g[-1][1] = max(g[-1][1], a + n - g[-1][0])
            else: g.append([a, n])
        s.gaps = g
    def add(s, b, align=2):
        for g in sorted(s.gaps, key=lambda g: g[1]):
            a = g[0] + align - 1 & -align
            if a + len(b) <= g[0] + g[1]: s.d[a:a + len(b)] = b; e = a + len(b) + 1 & ~1; g[1] = g[0] + g[1] - e; g[0] = e; return s.base + a
        s.d += bytes(-len(s.d) % align); a = len(s.d); s.d += b + bytes(len(b) & 1); assert len(s.d) <= s.limit, ('buffer full', len(s.d), s.limit); return s.base + a


class Ctx:
    """one build: programs and archives, opened once and shared by all modules"""
    def __init__(s, D): s.D = D; s.X = {}; s.A = {}; s.R = {}; s.files = {}; s.info = {}
    def exe(s, n):
        import cpatch, exetext
        if n not in s.X:
            f = n if n.startswith('SLPS') else '%s/%s.EXE' % (n, n); d = s.D.get(f); s.X[n] = cpatch.Exe(d, n); s.X[n].file = f; s.R[n] = exetext.Refs(d)
        return s.X[n]
    def refs(s, n): s.exe(n); return s.R[n]
    def arc(s, path):
        if path not in s.A: s.A[path] = Archive(path, s.D.get(path))
        return s.A[path]
    def finish(s):
        for p, a in s.A.items():
            if a.new:
                n = p.split('/')[0] if '/' in p else 'SLPS_031.14'; s.files[p] = a.finish(s.exe(n).d)
        for n, x in s.X.items():
            if bytes(x.d) != s.D.get(x.file): s.files[x.file] = bytes(x.d); s.info[n + ' code left'] = x.left()
        return s.files, s.info
