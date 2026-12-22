"""Build the English FF9 images: python3 tools/ff9/build9.py OUTDIR d1.bin [d2.bin d3.bin d4.bin]

Each source image is the untouched Japanese disc.  Text comes from script/ff9, fonts and pictures from
assets/ff9; nothing else is needed.  See docs/ff9-text-engine.md."""
import hashlib, json, multiprocessing as mp, os, re, struct, sys
import numpy as np
from PIL import Image
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import img, font, ftext, script, stores, enc, disc, patches
from glyphtab import MAIN
from xref import refs
ROOT = os.path.normpath(HERE + '/../..'); SCR = ROOT + '/script/ff9'; ASSETS = ROOT + '/assets/ff9'
G = json.load(open(HERE + '/glyphs.json'))
RES, RES_END = 0x80083480, 0x8008D600        # free resident RAM (see docs): engine additions, then strings
rows = lambda p: {r['id']: r for r in json.load(open(p))}
LOG = []

# ---------------------------------------------------------------- 0xDB containers
def words(x, base=0, out=None):
    """(position, origin) of all offset words of a container and its nested containers."""
    out = [] if out is None else out
    if x[base:base + 1] != b'\xDB': return out
    for k in range(x[base + 1]):
        p = base + 4 + 4 * k; out.append((p, p)); o = p + (struct.unpack_from('<I', x, p)[0] & 0xFFFFFF)
        t, c = x[o], x[o + 1]; q = o + 4 + (2 * c + 3) // 4 * 4
        for i in range(c + 1): out.append((q + 4 * i, q + 4 * i if i < c else q))
        if t == 0x1B:
            for i in range(c): words(x, q + 4 * i + (struct.unpack_from('<I', x, q + 4 * i)[0] & 0xFFFFFF), out)
    return out

def objects(x, base=0, pre=()):
    for t, k, a, b in img.db_parse(x, base):
        yield pre, t, k, a, b
        if t == 0x1B: yield from objects(x, a, pre + (k,))

def splice(x, a, b, new):
    """Replace x[a:b] (an object) and move everything behind it."""
    d = len(new) - (b - a); mv = lambda p: p + d if p >= b else p
    W = [(p, g, struct.unpack_from('<I', x, p)[0]) for p, g in words(x)]
    y = bytearray(x[:a] + new + x[b:])
    for p, g, w in W:
        assert not a <= p < b
        t = g + (w & 0xFFFFFF); struct.pack_into('<I', y, mv(p), (w & 0xFF000000) | (mv(t) - mv(g)))
    return bytes(y)

def pad4(b): return bytes(b) + bytes(-len(b) % 4)

# ---------------------------------------------------------------- text objects
def text8(old, R, name):
    """Field/world object: u32 n, n x {header, lines<<12|width, text, 0}."""
    n = struct.unpack_from('<I', old, 0)[0]; out = bytearray(); rec = []; seen = {}
    for k in range(n):
        r = R[str(k)]; t = enc.encode(r['ja'], r['en'], r['l']); h = enc.header(t, r['w'])
        key = (h, t.body)
        if key not in seen: seen[key] = len(out); out += h + t.body
        o = seen[key]; rec.append(struct.pack('<4H', 8 * n + o, (t.lines & 15) << 12 | min(t.w, 4095), 8 * n + o + len(h), 0))
        check('%s:%d' % (name, k), t, r)
    assert 8 * n + len(out) < 65536, (name, len(out))
    return pad4(struct.pack('<I', n) + b''.join(rec) + out)

def text4(R, ids, limit=None, strict=False):
    """Battle/menu object: u32 n, n x {offset, lines<<12|width}."""
    n = len(ids); out = bytearray(); rec = []; seen = {}
    for i in ids:
        r = R[i]; t = one(i, r, strict); b = enc.header(t, r['w']) + t.body
        if b not in seen: seen[b] = len(out); out += b
        rec.append(struct.pack('<HH', 4 * n + seen[b], (t.lines & 15) << 12 | min(t.w, 4095)))
    return struct.pack('<I', n) + b''.join(rec) + bytes(out)

def one(i, r, strict=True):
    if i in NAMES: r = dict(r, en=NAMES[i])
    if i in GRID:
        t = enc.Text(); t.hdr = []; t.vlist = []; t.body = bytes(enc.grid(GRID[i])) + b'\xFF'; t.w = r['w']; t.lines = 1; return t
    j = max(1, r['l'], r['ja'].count('\n') + 1 if strict else 1)
    t = enc.encode(r['ja'], r['en'], j, strict=strict); check(i, t, r); return t

NAMES = {'names:3': '{St}einer', 'names:7': '{Sa}{la}{ma}{nd}{er}'}          # six glyphs at most
GRID = {'nameent:15': 0, 'nameent:16': 1, 'nameent:17': 2}

def check(i, t, r):
    if re.search('[ぁ-んァ-ヶ一-龥]', re.sub(r'\{[^}]*\}', '', r['ja'])) and not r['en']: LOG.append((i, 'untranslated'))
    if t.warn: LOG.append((i, t.warn[0]))
    if t.ink > 288 or (t.ink > 262 and t.lines < 12 and t.ink > r['w']): LOG.append((i, 'wide', t.ink, r['w']))
    if t.lines > 13 and t.lines > r['l'] and not t.has4F: LOG.append((i, 'tall', t.lines, r['l']))

# ---------------------------------------------------------------- font
def build_font(x, area):
    """Directory 1 file 10000: English glyphs in the main font, symbols of the script behind them."""
    ob = list(objects(x)); T = next(o for o in ob if o[1] == 13); M = next(o for o in ob if o[1] == 4 and o[2] == 0)
    x = bytearray(x); tb = font.table(x[T[3]:T[4]]); im, cl, pos, cp = font.tim(bytes(x[M[3]:M[4]])); old = im.copy()
    E = np.array(Image.open(ASSETS + '/font_en.png')); J = json.load(open(ASSETS + '/font_en.json'))['glyphs']
    new = np.zeros(im.shape, 'u1'); new[:E.shape[0]] = E; tab = []
    for i, g in enumerate(J):
        r, q = divmod(i, 16); w = g['w'] if i != 15 else 0          # width 0: nothing to draw (space)
        tab.append((q * 16, r * 13, w | g['xoff'] << 4, (g['advance'] - 1) << 4))
    for n, name in enumerate(enc.EXTRA):
        i = 178 + n; r, q = divmod(i, 16)
        if name in enc.LIGS:
            c, e = (enc.CODE[l] for l in name); cell = lambda k: E[k // 16 * 13:k // 16 * 13 + 13, k % 16 * 16:k % 16 * 16 + 16]
            g = np.zeros((13, 32), 'u1'); g[:, J[c]['xoff']:J[c]['xoff'] + J[c]['w']] = cell(c)[:, :J[c]['w']]; at = J[c]['advance'] + J[e]['xoff']
            m = cell(e)[:, :J[e]['w']]; z = g[:, at:at + J[e]['w']]; z[m > 0] = m[m > 0]; a = J[c]['advance'] + J[e]['advance']; assert not g[:, 15:].any(), name
            new[r * 13:r * 13 + 13, q * 16:q * 16 + 16] = g[:, :16]; tab.append((q * 16, r * 13, 15, (a - 1) << 4)); enc.ADV[i] = a; continue
        s = enc.EXTRA_SRC[name]
        g, a = (font.glyph(old, tb[MAIN.index(s)]), (tb[MAIN.index(s)][3] >> 4) + 1) if len(s) == 1 else area[name]
        cols = np.nonzero(g.any(0))[0]; w = min(15, cols[-1] + 1); new[r * 13:r * 13 + 13, q * 16:q * 16 + 16] = g[:, :16]
        tab.append((q * 16, r * 13, w, (a - 1) << 4)); enc.ADV[i] = a
    raw = (new[:, 0::2] | new[:, 1::2] << 4).tobytes(); p = M[4] - len(raw)
    q = M[3] + 8 + struct.unpack_from('<I', x, M[3] + 8)[0] + 12; x[q:q + len(raw)] = raw
    for i, e in enumerate(tab): struct.pack_into('<4B', x, T[3] + 12 + 4 * i, *e)
    blank = (0, 0, 0, 0)
    for i in range(len(tab), len(tb)): struct.pack_into('<4B', x, T[3] + 12 + 4 * i, *tab[enc.CODE['?']])
    return bytes(x)

def symbols():
    """Symbols copied from the Japanese area fonts (assets/ff9/symbols.json): name -> (bitmap, advance)."""
    J = json.load(open(ASSETS + '/symbols.json'))
    return {n: (np.array([['.123'.index(c) for c in r] for r in v['rows']], 'u1'), v['advance']) for n, v in J.items()}

# ---------------------------------------------------------------- executable and overlays
# groups whose strings live in the resident pool, shared by every overlay; the rest stay in their overlay
SHARED = {'item', 'keyitem', 'itemhelp', 'abil', 'abilhelp', 'support', 'cmd'}
MOVED = {'names', 'menu', 'card', 'savedisc', 'debug', 'cardgame', 'poem', 'choco', 'config', 'cardmenu', 'save', 'party', 'nameent'}

class Code:
    """A code file with its load address."""
    def __init__(s, key, b): s.key, s.b, s.base = key, bytearray(b), stores.base_of(key)
    def u32(s, a, v=None):
        if v is None: return struct.unpack_from('<I', s.b, a - s.base)[0]
        struct.pack_into('<I', s.b, a - s.base, v)
    def u16(s, a, v): struct.pack_into('<H', s.b, a - s.base, v)
    def put(s, a, x): s.b[a - s.base:a - s.base + len(x)] = x

def repoint(F, key, old, new):
    """Change every lui/addiu pair that builds address old (in the file itself, and everywhere for the exe)."""
    n = 0
    for k, c in F.items():
        if k == 'm10001' or (key != 'exe' and k not in (key, 'exe')): continue
        for pc, kind, v, hi in refs(bytes(c.b), c.base, old, old + 1):
            if pc == 0x8006C48C: continue                     # a function of overlay 51, same number by chance
            assert kind == 'addiu', (k, hex(pc), kind)
            w = c.u32(pc); rs = w >> 21 & 31; lw = c.u32(hi); assert lw >> 26 == 0xF and (lw >> 16 & 31) == rs
            for q in range(hi + 4, pc, 4):                    # the high half must serve this pair only
                x = c.u32(q); assert not uses(x, rs), (k, hex(q), hex(pc))
            if (w >> 16 & 31) != rs:
                for q in range(pc + 4, pc + 4 * 12, 4):
                    x = c.u32(q)
                    if uses(x, rs): assert False, ('late use', k, hex(q), hex(pc))
                    if writes(x) == rs or x >> 26 in (2, 3, 4, 5, 6, 7) or x == 0x03E00008: break
            c.u32(hi, lw & 0xFFFF0000 | (new + 0x8000 >> 16 & 0xFFFF)); c.u32(pc, w & 0xFFFF0000 | new & 0xFFFF); n += 1
    assert n, (key, hex(old)); return n

def uses(w, r):
    op = w >> 26; rs = w >> 21 & 31; rt = w >> 16 & 31
    if op == 0: return rs == r or rt == r
    if op in (4, 5) or op >= 0x28: return rs == r or rt == r
    if op in (2, 3, 0xF): return False
    return rs == r
def writes(w):
    op = w >> 26
    if op == 0: return w >> 11 & 31
    if op in range(8, 16) or op in range(0x20, 0x27): return w >> 16 & 31
    return -1

def merge(l, gap=3):
    out = []
    for a, b in sorted(set(l)):
        if out and a <= out[-1][1] + gap: out[-1][1] = max(b, out[-1][1])
        else: out.append([a, b])
    return out

class Space:
    def __init__(s, ranges): s.r = [list(r) for r in ranges]; s.at = {}
    def add(s, b, lo, hi):
        """Place a string inside [lo, hi); identical strings are shared."""
        if b in s.at and lo <= s.at[b] < hi: return s.at[b]
        for r in sorted(s.r, key=lambda r: r[1] - r[0]):
            if r[1] - r[0] >= len(b) and lo <= r[0] and r[0] + len(b) <= hi:
                a = r[0]; r[0] += len(b); s.at[b] = a; s.w(a, b); return a
        raise SystemExit('no room for %d bytes at %x: %s' % (len(b), lo, [(hex(a), z - a) for a, z in s.r]))

def build_code(d, SY):
    _, cov, raw = script.system(d); F = {k: Code(k, b) for k, b in raw.items()}
    exe = F['exe']; assert not any(exe.b[RES - exe.base:RES_END - exe.base]), 'resident area is not empty'
    code_end = patches.apply(F, RES)
    sp = {k: Space(merge(v)) for k, v in cov.items()}
    for k in sp: sp[k].w = F[k].put; [F[k].put(a, bytes(b - a)) for a, b in sp[k].r]
    pool = Space([[code_end + 3 & ~3, RES_END]]); pool.w = exe.put
    # whole blocks into the resident pool
    for g in sorted(MOVED):
        ids = ['%s:%d' % (g, k) for k in range(stores.GROUPS[g][0][3])]
        x = text4(SY, ids, strict=True); a = pool.r[0][0] + 3 & ~3; pool.r[0][0] = a + len(x); assert pool.r[0][0] <= RES_END
        exe.put(a, x)
        for c in stores.GROUPS[g]: repoint(F, c[1], c[2], a)
    for g in sorted(SHARED):                                  # tables: one copy of the strings, all bases moved
        base = RES & ~0xFFFF | RES & 0xFFFF
        for k in range(tabn(stores.GROUPS[g][0])):
            i = '%s:%d' % (g, k); t = one(i, SY[i]); a = pool.add(enc.header(t) + t.body, RES, RES_END)
            for c in stores.GROUPS[g]: setrec(F, c, k, a - RES, t)
        for c in {(c[1], c[2]) for c in stores.GROUPS[g]}: repoint(F, c[0], c[1], RES)
    rest = [(g, c) for g, cs in stores.GROUPS.items() if g not in SHARED | MOVED for c in cs]
    for n, (g, c) in enumerate(rest):                         # tables: base at the overlay's big free range
        if c[0] == 'tab':
            lo = max(sp[c[1]].r, key=lambda r: r[1] - r[0])[0] & ~3; repoint(F, c[1], c[2], lo); rest[n] = (g, c[:2] + (lo,) + c[3:])
    for g, c in sorted(rest, key=lambda t: t[1][0] != 'block'):
        f = c[1]
        for k in range(c[3] if c[0] == 'block' else tabn(c)):
            i = '%s:%d' % (g, k); t = one(i, SY[i])
            if c[0] == 'block':
                lo = c[2] + 4; a = sp[f].add(enc.header(t) + t.body, lo, lo + 65536)
                F[f].u16(lo + 4 * k, a - lo); F[f].u16(lo + 4 * k + 2, (t.lines & 15) << 12 | min(t.w, 4095))
            else: a = sp[f].add(enc.header(t) + t.body, c[2], c[2] + 65536); setrec(F, c, k, a - c[2], t)
    print('resident: code to %X, strings free %d' % (code_end, pool.r[0][1] - pool.r[0][0]), {k: sum(b - a for a, b in s.r) for k, s in sp.items()})
    return {k: bytes(c.b) for k, c in F.items()}

def tabn(c): return c[6]
def setrec(F, c, k, off, t):
    q = c[4] + c[5] * k; F[c[3]].u16(q, off)
    if c[7]: F[c[3]].u16(q + c[7], (t.lines & 15) << 12 | min(t.w, 4095))

# ---------------------------------------------------------------- one disc
BATTLE = {}
def one_file(a):
    """New contents of a field, world or battle file."""
    dr, i, k, x = a; LOG.clear(); o = [(a, b) for _, t, _, a, b in objects(x) if t == 6]
    if not o: return dr, i, k, None, [], 0, len(x)
    assert len(o) == 1; old = x[o[0][0]:o[0][1]]
    if dr == 5: new = pad4(text4(BATTLE[k], ['%d:%d' % (k, q) for q in range(struct.unpack_from('<I', old, 0)[0])]))
    else: name = '%03d' % k if dr == 2 else 'world'; new = text8(old, rows('%s/field/%s.json' % (SCR, name)), name)
    y = splice(x, *o[0], new); return dr, i, k, y, list(LOG), max(b for *_, a, b in objects(y)), len(x)

def files(d):
    """{(dir, index): new contents}, exe"""
    out = {}; enc.icons(d.exe()[0x800:])
    out[1, 21] = build_font(d.file(1, 21), symbols())
    tasks = [(dr, i, e[0], d.file(dr, i)) for dr in (2, 3) for i, e in d.dirs[dr][2].items()]
    for i, r in rows(SCR + '/battle.json').items(): BATTLE.setdefault(int(i.split(':')[0]), {})[i] = r
    tasks += [(5, i, e[0], d.file(5, i)) for i, e in d.dirs[5][2].items()]; big = []
    with mp.get_context('fork').Pool() as pool:
        for dr, i, k, y, log, used, n in pool.imap_unordered(one_file, tasks, 4):
            LOG.extend(log)
            if y: out[dr, i] = y
            if dr == 5 and y: big.append((used, k, n))
    print('battle files, largest', sorted(big)[-5:], 'grown past their sectors', sum(u > l for u, _, l in big))
    C = build_code(d, rows(SCR + '/system.json'))
    for i, e in d.dirs[0][2].items():
        if e[0] in C: out[0, i] = C[e[0]]
    out[1, 22] = C['m10001']
    return out, d.exe()[:0x800] + C['exe']

def main(outdir, srcs):
    os.makedirs(outdir, exist_ok=True)
    for n, p in enumerate(srcs, 1):
        d = img.FF9Disc(p); k = int(d.exe_name[-1]) + 1; f, exe = files(d); dst = '%s/ff9_en_disc%d.bin' % (outdir, k)
        mv = disc.rebuild(p, dst, f, exe); json.dump(mv, open(dst[:-4] + '.moves.json', 'w'))
        open(dst[:-4] + '.cue', 'w').write('FILE "%s" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n' % os.path.basename(dst))
        print('disc', k, dst, 'moved by', mv[-1][1] - mv[-1][0], 'sectors')
        for l in sorted(set(LOG), key=str): print('  !', *l)
        LOG.clear()

if __name__ == '__main__': main(sys.argv[1], sys.argv[2:])
