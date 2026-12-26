"""Build the English RPG Tsukuru Advance ROM.
usage: build.py jp.gba out.gba [workdir]      (text comes from script/rta/, code from tools/rta/src/)
Prints every line that does not fit and every string without a translation; --strict makes those fatal."""
import sys, os, struct, subprocess, hashlib, json
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
from text import *
from extract_rom import SHA1, FIELDS
from extract_games import GAMES, KINDS, SAMPLES, lz77, sections, cstr
CODE = 0x800000; GAMEAT = {'tutorial': 0x8c0000, 'jewel': 0x8e0000}; GAMEPTR = {'tutorial': 0x18bc8, 'jewel': 0xfeb0}

AFTERNO = ((0x113e14, 0x114396), (0x111f38, 0x11229a), (0x115234, 0x1153dc), (0x1159bc, 0x115de6), (0x119fac, 0x11a340))    # names shown right after a number: they start with a space

class Strings:
    def __init__(s): s.ids = {}; s.data = bytearray(); s.off = []
    def id(s, b):
        if b not in s.ids: s.ids[b] = len(s.off); s.off.append(len(s.data)); s.data += b + b'\0'
        return s.ids[b]
def lzcomp(d):
    """LZ77 (BIOS type 0x10), greedy with lazy matching"""
    out = bytearray(b'\x10' + len(d).to_bytes(3, 'little')); pos = {}; i = 0; n = len(d); toks = []
    def find(i):
        best = (0, 0)
        for p in reversed(pos.get(d[i:i + 3], ())):
            if i - p > 4096: break
            if i - p < 2: continue                     # VRAM-safe
            l = 3
            while l < 18 and i + l < n and d[p + l] == d[i + l]: l += 1
            if l > best[0]:
                best = (l, i - p)
                if l == 18: break
        return best
    def add(i): pos.setdefault(d[i:i + 3], []).append(i)
    while i < n:
        l, o = find(i); add(i)
        if l >= 3 and i + 1 < n:
            if find(i + 1)[0] > l: l = 0
        if l >= 3:
            toks.append((l, o))
            for k in range(1, l): add(i + k)
            i += l
        else: toks.append(d[i]); i += 1
    for i in range(0, len(toks), 8):
        g = toks[i:i + 8]; f = 0; b = bytearray()
        for k, t in enumerate(g):
            if isinstance(t, tuple): f |= 0x80 >> k; b += bytes([(t[0] - 3) << 4 | (t[1] - 1) >> 8, (t[1] - 1) & 255])
            else: b.append(t)
        out.append(f); out += b
    while len(out) & 3: out.append(0)
    return bytes(out)
def compact(i, n, u):
    """string id -> token of exactly n compact bytes and, where that is possible, u glyph units (else one fewer or one more)"""
    if n >= 3:
        r = n - 3; assert i // 224 + 1 < 256
        two = min(max(r - (u - 2), 0), r // 2)
        return bytes([9, i // 224 + 1, i % 224 + 0x20]) + b'\x08\xff' * two + bytes(0xfe if j % 8 == 7 else 0xff for j in range(r - 2 * two))      # never 16 ff in a row: at the start of a flash block that reads as an erased chip
    assert n == 2 and i < 159, (i, n)
    return bytes([8, 0x60 + i])

def names_of(game):
    """(kind, id) -> English, for measuring"""
    R = open(sys.argv[1], 'rb').read(); en = load(game); B = R[slice(*SAMPLES)] if game == 'samples' else lz77(R, GAMES[game][0])[0]; S = sections(B); out = {}
    for i, (kind, off) in KINDS.items():
        o, n = S[i]; e = o + n
        while o < e:
            k = '%s%04x' % (kind, o + off)
            if off < B[o + 1] and k in en:
                out[(kind, B[o])] = en[k]
            o += B[o + 1]
    o, n = S[11]; e = o + n; p = o
    while p < e:
        if B[p + 3]: out[('map', B[p])] = en.get('map%04x' % (p + 11 + (B[p + 3] == 2)), '?')
        p += B[p + 1] | B[p + 2] << 8
    r = {}
    for (kind, i), t in out.items():
        for c, k in KIND.items():
            if k == kind: r[(c, i + 8 if c == 'B' else i)] = t
        if kind == 'hero': r[('B', i)] = t
    return r, B

def main():
    src, dst = sys.argv[1:3]; work = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3][0] != '-' else '/tmp'
    R = bytearray(open(src, 'rb').read()); assert hashlib.sha1(R).hexdigest() == SHA1, 'not the untouched Japanese ROM'
    JP = bytes(R); R += b'\xff' * (0x1000000 - len(R)); T = Strings(); err = []; missing = []
    G = {}
    for g in [*GAMES, 'samples']: G[g] = (load(g), rows(g)) + names_of(g)
    # two-byte names can only hold one of the first 159 ids
    for g, (en, rs, nm, B) in G.items():
        for r in rs:
            if r['bytes'] == 2: T.id(tobytes(en[key(r['id'])]))
    for k in ('0f01e6', '0f01f0', '0f01fa', '0f0204', '0f020e'): T.id(tobytes(load('rom')[k]))   # default element names
    assert len(T.off) < 159
    for g, (en, rs, nm, B) in G.items():
        B = bytearray(B)
        for r in rs:
            k = key(r['id']); o = int(r['id'].split(':')[1], 16); n = r['bytes']
            if k not in en: missing.append((g, r['id'])); continue
            t = en[k]
            t = message(g + ' ' + k, t, nm, err) if r['id'].startswith('msg') else t.replace('\\', '\n')
            i = T.id(tobytes(t)); assert len(cstr(B, o)) == n and B[o + n] == 0
            B[o:o + n] = compact(i, n, len(r['ja']) if '{' not in r['ja'] else len(TOK.sub('.', re.sub(r'\{9..\}', '.', r['ja']))))
        assert b'\xff' * 15 not in B, g
        if g == 'samples': R[SAMPLES[0]:SAMPLES[1]] = B; continue
        z = lzcomp(bytes(B)); assert lz77(z, 0)[0] == bytes(B); a = GAMEAT[g]; R[a:a + len(z)] = z
        old = GAMES[g][0] + 0x08000000; p = GAMEPTR[g]; assert struct.unpack_from('<I', R, p)[0] == old; struct.pack_into('<I', R, p, a + 0x08000000)
    # strings in the ROM
    en = load('rom'); rs = rows('rom'); byja = {}
    for r in rs:
        if r['id'] in en:
            t = en[r['id']]; t = t[1:] if any(a <= int(r['id'], 16) <= b for a, b in AFTERNO) else t
            byja.setdefault((r['group'], r['ja']), t); byja.setdefault(r['ja'], t)
    strips = {}; at = {}                               # strings whose fields are shown tile by tile: fields keep their columns
    for o, f in FIELDS.items():
        p = o
        for k, n in enumerate(f): at['%06x' % p] = (o, k, n); p += 2 * n
    for r in rs:
        t = en.get(r['id'], byja.get((r['group'], r['ja']), byja.get(r['ja'])))
        if t is None: missing.append(('rom', r['id'])); continue
        if r['id'] in at:
            o, k, n = at[r['id']]; assert r['cells'] == n; strips.setdefault(o, []).append(t)
            if width(t, C) - 1 > 8 * n: err.append((r['id'], t, 'too wide for its tiles'))
            if k < len(FIELDS[o]) - 1: continue
            i = T.id(strip(strips[o], FIELDS[o])); n = sum(FIELDS[o]); struct.pack_into('<%dH' % n, R, o, *([0x8000 + i] + [0xff] * (n - 1)))
            continue
        if t == '=': continue                          # nothing to translate
        if r['group'] in ('narration', 'chatter', 'tutorial', 'startup') or r['id'][:4] in ('135a', '135b'): t = message(r['id'], t, G['tutorial'][2], err)
        else: t = t.replace('\\', '\n')
        o = int(r['id'], 16); n = max(r['cells'], min(r['room'], 0 if r['cells'] == r['room'] else r['room']))
        i = T.id(tobytes(t)); u = [0x8000 + i] + [0xff] * (r['cells'] - 1); struct.pack_into('<%dH' % len(u), R, o, *u)
    # two-line help of the event commands: own strings behind the pointer tables (ptr.txt), entry n >= 2
    at = 0x7f9fc0
    for k, t in load('ptr').items():
        ls = t.split('\\'); assert len(ls) <= 2
        for tab, t in zip((0x117df0, 0x1185c0), ls + [''] * (2 - len(ls))):
            if width(t, C) - 1 > 160: err.append(('ptr', k, t, width(t, C)))
            if not t: assert not struct.unpack_from('<H', R, struct.unpack_from('<I', JP, tab + 4 * int(k))[0] - 0x08000000)[0]; continue
            assert set(R[at:at + 42]) <= {0, 255}
            struct.pack_into('<21H', R, at, 0x8000 + T.id(tobytes(t)), *[0xff] * 19, 0); struct.pack_into('<I', R, tab + 4 * int(k), at + 0x08000000); at += 42
    # tables and code
    W_ = lambda n, b: open(os.path.join(work, n), 'wb').write(b)
    W_('str_off.bin', struct.pack('<%dI' % len(T.off), *T.off)); W_('str_data.bin', bytes(T.data))
    from font_en import glyph
    adv = bytearray(); row = bytearray()
    for f in (N, C):
        for c in range(0x20, 0x80):
            a, b = glyph(f, chr(c)) if chr(c) in f else (0, [0] * 12); adv.append(a); row += bytes(b)
    W_('font_adv.bin', bytes(adv)); W_('font_row.bin', bytes(row))
    W_('nib.bin', b''.join(struct.pack('<I', sum(15 << 4 * i for i in range(8) if b >> i & 1)) for b in range(256)))
    elf = os.path.join(work, 'engine.elf'); X = 'arm-none-eabi-'
    subprocess.check_call([X + 'gcc', '-mthumb', '-mcpu=arm7tdmi', '-O2', '-ffreestanding', '-fno-builtin', '-nostdlib', '-Wall', '-Wl,-Ttext=%#x' % (0x08000000 + CODE), '-Wl,--build-id=none', '-Wl,-e,draw',
                           '-I' + work, '-Wa,-I' + work, '-o', elf, HERE + '/src/engine.c', HERE + '/src/hooks.S', HERE + '/src/data.S', '-lgcc'])
    subprocess.check_call([X + 'objcopy', '-O', 'binary', elf, elf + '.bin'])
    code = open(elf + '.bin', 'rb').read(); assert CODE + len(code) < min(GAMEAT.values()); R[CODE:CODE + len(code)] = code
    sym = {l.split()[2]: int(l.split()[0], 16) for l in subprocess.check_output([X + 'nm', elf], text=True).split('\n') if len(l.split()) == 3}
    json.dump(sym, open(os.path.join(work, 'sym.json'), 'w'))
    def hook(at, fn): R[at:at + 16] = struct.pack('<HHIII', 0x4778, 0x46c0, 0xe59fc000, 0xe12fff1c, sym[fn] | 1)
    hook(0x1023c, 'draw'); hook(0xdf220, 'expand')
    if os.path.exists(HERE + '/hooks.py'):
        import hooks; hooks.apply(R, sym, hook, T)
    import graphics; at = graphics.apply(R, JP, 0x900000, 0x980000, lzcomp, err)
    import sprites; sprites.apply(R, JP, at + 3 & ~3, 0x980000, lzcomp, err)
    R[0xbd] = -(sum(R[0xa0:0xbd]) + 0x19) & 255
    open(dst, 'wb').write(R)
    print('%d strings, %d bytes of text, %d bytes of code and tables' % (len(T.off), len(T.data), len(code)))
    print(len(missing), 'untranslated', missing[:5]); print(len(err), 'too long'); 
    for e in err[:60]: print(' ', e)
    print('SHA-1', hashlib.sha1(R).hexdigest())
    if '--strict' in sys.argv and (missing or err): sys.exit(1)
main()
