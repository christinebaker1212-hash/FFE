"""Build the English ROMs from the untouched Japanese ones.
   python3 tools/zelda/build.py AGES.gbc SEASONS.gbc OUTDIR      (rgbasm/rgblink in $GBEMU or PATH)
Writes OUTDIR/ages_en.gbc, OUTDIR/seasons_en.gbc."""
import os, sys, json, subprocess, hashlib, tempfile
sys.path.insert(0, os.path.dirname(__file__))
import extract, font, textenc, lettering, gfx
HERE = os.path.dirname(os.path.abspath(__file__)); SCRIPT = os.path.join(HERE, '../../script/zelda')
TOOL = os.environ.get('GBEMU', '')
def tool(n): p = os.path.join(TOOL, n); return p if os.path.exists(p) else n
class Patch:
    """an image being edited; every write to original space states what it expects there"""
    def __init__(s, name, rom):
        s.name, s.jp = name, rom; s.d = bytearray(rom) + bytearray(b'\xFF' * (0x200000 - len(rom)))
        s.sym = {}
    def off(s, bank, a): return a if a < 0x4000 else bank * 0x4000 + a - 0x4000
    def find(s, bank, h, start=0, nth=0):
        """address of the byte pattern (?? = any) in the bank; must be unique unless nth given"""
        import re
        pat = b''.join(b'.' if t == '??' else re.escape(bytes.fromhex(t)) for t in h.split())
        b = s.jp[bank * 0x4000:(bank + 1) * 0x4000]
        hits = [m.start() for m in re.finditer(b'(?=' + pat + b')', b, re.S) if m.start() + (0x4000 if bank else 0) >= start]
        assert len(hits) > nth if nth else len(hits) == 1, (s.name, '%02X' % bank, h, [hex(x) for x in hits][:9])
        return hits[nth] + (0x4000 if bank else 0)
    def w(s, bank, a): o = s.off(bank, a); return s.jp[o] | s.jp[o + 1] << 8
    def put(s, bank, a, data, expect=None):
        o = s.off(bank, a)
        if expect is not None: assert bytes(s.d[o:o + len(expect)]) == bytes(expect), (s.name, bank, hex(a), s.d[o:o + len(expect)].hex())
        s.d[o:o + len(data)] = data
def symbols(p):
    """addresses of the original routines, by their code"""
    f, S = p.find, p.sym
    S['GETADDR'] = f(0x3F, 'd5 fa a3 cb 21 00 40 df cd')
    S['RDTABLE'] = p.w(0x3F, S['GETADDR'] + 9)
    S['CELLPUT'] = f(0x3F, '12 d5 e5 21 c7 d0 7b c6 10 5f 3a 12')
    S['CELLCLEAR'] = S['CELLPUT'] - 10; assert p.jp[p.off(0x3F, S['CELLCLEAR']):][:3] == b'\x21\x00\xd4'
    a = f(0x3F, 'e5 2a 66 6f e5 cd ?? ?? cd ?? ?? e1 01 00 d2')
    S['P_LINEINIT'] = a + 8; assert p.w(0x3F, a + 9) == S['CELLCLEAR']
    S['MEMCLEAR'] = p.w(0x3F, S['CELLCLEAR'] + 8)
    b = f(0x3F, 'cd ?? ?? cd ?? ?? 18 e5 d1 7d 12', a); assert p.w(0x3F, b + 1) == S['CELLPUT']
    S['TRAMP'] = p.w(0x3F, b + 4)
    S['TRAMPEND'] = S['TRAMP'] + 0x7C
    o = S['TRAMPEND']; assert p.jp[o:o + 4] == b'\xc5\xfa\xd4\xd0'        # getByte follows
    S['GETCHAR'] = p.w(0x3F, a + 16)
    S['P_REVEAL'] = f(0x3F, '16 d0 1e d0 1a 3c 12 fe 10 28')
    S['UPLOADLINE'] = f(0x3F, 'c6 94 57 1e 00 21 00 d2 01 07 1f')
    S['QUEUEDMA'] = p.w(0x3F, S['UPLOADLINE'] + 13)
    up = '%02x %02x' % (S['UPLOADLINE'] & 255, S['UPLOADLINE'] >> 8)
    S['P_SCROLL1'] = f(0x3F, 'af c3 ' + up, nth=0) if False else [x for x in _all(p, 0x3F, 'af c3 ' + up)][0]
    S['P_SCROLL2'] = _all(p, 0x3F, 'af c3 ' + up)[1]; assert len(_all(p, 0x3F, 'af c3 ' + up)) == 2
    S['P_OPTION'] = f(0x3F, '3e 20 cd %02x %02x c3 %02x %02x' % (S['CELLPUT'] & 255, S['CELLPUT'] >> 8, S['TRAMP'] & 255, S['TRAMP'] >> 8))
    S['P_MQEND'] = f(0x3F, '3e 20 01 e0 d3 cd ?? ?? 18')
    m = f(0x3F, 'cd ?? ?? 3e 20 01 e0 d3 cd ?? ?? 7d ea d5 d0'); S['P_MQBLANK'] = m
    S['MQSHIFT'] = p.w(0x3F, m + 1); S['MQSAVE'] = m + 11
    S['MQLOOP2'] = f(0x3F, 'cd ?? ?? fe 10 30 49'); S['MQLOOP4'] = f(0x3F, 'cd ?? ?? fe 10 30 df')
    s1 = S['MQLOOP2'] + 14; s2 = S['MQLOOP4'] + 25; S['P_MQSYM1'], S['P_MQSYM2'] = s1, s2
    for x in (s1, s2): assert p.jp[p.off(0x3F, x)] == 0x28
    S['P_MQMEAS'] = f(0x3F, '1c cb 63 28 e7 18 07')
    st = f(0x3F, 'cd ?? ?? 06 d2 e1 cd'); assert p.w(0x3F, st + 1) == S['CELLCLEAR']; S['P_MQSTART'] = st
    S['MQPREP'] = f(0x3F, 'cd ?? ?? 62 2e d4 2a e0 8a')
    S['P_MQINIT'] = f(0x3F, 'cd %02x %02x 16 d0 28 11' % (S['MQPREP'] & 255, S['MQPREP'] >> 8))
    t = f(0x3F, 'c5 e5 c7 ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ?? ??'); S['P_CODE2'] = t + 3 + 4
    S['CODETAB'] = t + 3
    # free end of bank 3F: filled with the bank number
    b3 = p.jp[0x3F * 0x4000:0x40 * 0x4000]; S['GLUE'] = 0x4000 + len(b3.rstrip(b'\x3f')) + 16
    # switching the LCD off, 41 bytes; the padding at the end of bank 0 takes the new one
    S['LCDOFF'] = o = p.jp.index(bytes.fromhex('f04007d0c5f0ff47e6fee0fff044fe9138fa3e03e0')); S['LCDOFFVAR'] = 0xFF00 + p.jp[o + 21]
    assert p.jp[o + 22:o + 41] == bytes.fromhex('afea97c4ea8bc4ea85c4e040e00f78e0ffc1c9') and not any(p.jp[0x3F00:0x4000])
    if p.name == 'seasons':
        q = bytes.fromhex('e52a666f2a12137d12137c12e12323c9'); o = p.jp.index(q); assert o < 0x4000 and p.jp.find(q, o + 1) < 0; S['ANIMREAD'] = o + 4
    else:                                               # intro: "ld (hl),$5A" with HL already overwritten writes to ROM; no effect, removed
        q = bytes.fromhex('c03e36cdda05365a3e9bcd0b05'); o = 3 * 0x4000 + 0xFBF; assert p.jp[o:o + len(q)] == q; p.d[o + 6:o + 8] = b'\0\0'
def _all(p, bank, h):
    b = p.jp[bank * 0x4000:(bank + 1) * 0x4000]; q = bytes.fromhex(h.replace(' ', '')); out = []; i = b.find(q)
    while i >= 0: out.append(i + 0x4000); i = b.find(q, i + 1)
    return out
def assemble(p, src, files):
    """overlay `src` (rgbds) on the image"""
    with tempfile.TemporaryDirectory() as t:
        for n, b in files.items(): open(os.path.join(t, n), 'wb').write(b)
        base = os.path.join(t, 'base.gbc'); open(base, 'wb').write(p.d); out = os.path.join(t, 'out.gbc')
        args = sum((['-D', '%s=$%X' % kv] for kv in p.sym.items()), [])
        subprocess.run([tool('rgbasm'), '-I', t, '-o', os.path.join(t, 'o.o')] + args + [os.path.join(HERE, src)], check=True)
        subprocess.run([tool('rgblink'), '-O', base, '-o', out, os.path.join(t, 'o.o')], check=True)
        d = open(out, 'rb').read(); assert len(d) == len(p.d), (len(d), len(p.d)); p.d[:] = d
def vwf(p):
    symbols(p)
    f = bytearray(b'\xFF' * 0x1000); w = bytearray(256)
    for ch, c in font.CODE.items():
        g = font.glyph16(ch)[5:15]; f[c * 16:c * 16 + 10] = g; w[c] = font.WIDTH[ch]
    d = textenc.DOT; f[d * 16:d * 16 + 10] = font.glyph16('.')[5:15]; w[d] = 4; w[textenc.OPTION] = 8
    sym = p.jp[0x1C * 0x4000 + 0x1520:][:0x54 * 32]
    # (hl) reader of the text tables: other bank
    rd = p.sym['RDTABLE']; assert p.jp[rd + 3] == 0x3E; p.d[rd + 4] = 0x40
    assemble(p, 'vwf.asm', {'font.bin': bytes(f), 'widths.bin': bytes(w), 'symbols.bin': bytes(sym)})
def fixedfont(p):
    """bank 1C font (8-pixel cells: file menu, passwords): Latin glyphs over the Japanese ones"""
    b = 0x1C * 0x4000 - 0x4000 + 0x3F20
    for c in range(0x20, 0x100): p.d[b + c * 16:b + c * 16 + 16] = b'\xFF' * 16
    for ch, c in font.CODE.items(): p.d[b + c * 16:b + c * 16 + 16] = font.glyph16(ch, True)
def text(p, rom, rows, partial=False):
    """tables in bank 40, messages from bank 42 on"""
    info = textenc.Info(rows); tab = bytearray(200); data = bytearray(); addr = {}; base = 0x44 * 0x4000
    for e in rows:
        s = e['en'] if e['id'][:2] >= '04' else ''
        if not s and e['id'][:2] >= '04' and e['ja']:
            assert partial, 'untranslated ' + e['id']; s = '#' + e['id']
        b = textenc.encode(s, e, info); o = base + len(data); data += b
        for t in [e['id']] + e['same']: addr[t] = o
    last = {}
    for g in range(len(rom.groups)):
        if g and rom.groups[g] == rom.groups[0]: tab[g * 2:g * 2 + 2] = tab[0:2]; continue
        tab[g * 2:g * 2 + 2] = len(tab).to_bytes(2, 'little')
        for i in range(rom.group_len(g)):
            o = addr['%02X%02X' % (g, i)]; tab += bytes([o & 255, (o >> 8 & 0x3F) | 0x40, o >> 14])
    assert len(tab) <= 0x4000 and base + len(data) <= 0x200000
    p.d[0x40 * 0x4000:0x40 * 0x4000 + len(tab)] = tab; p.d[base:base + len(data)] = data
    return len(data)
# name and secret-word entry: the 13 x 5 grid, last cell = space.  The secret-word symbols are the
# same in both games and leave out letters that look alike (I O i l o 0 1)
NAMES = 'ABCDEFGHIJKLM' 'NOPQRSTUVWXYZ' 'abcdefghijklm' 'nopqrstuvwxyz' '0123456789.- '
SECRETS = 'ABCDEFGHJKLMN' 'PQRSTUVWXYZ!?' 'abcdefghjkmnp' 'qrstuvwxyz#$%' '23456789&+=@ '
assert len(NAMES) == len(SECRETS) == len(set(NAMES)) == len(set(SECRETS)) == 65
# strings of the file menu and of the list of secret words, 26 (Ages 02:4E7F)
FIXED = {1: '-' * 24, 3: 'Secret Word to Holodrum', 4: 'Secret Word to Labrenne', 5: 'Ring Secret Word', 6: "Clock Shop Ura's Secret Word",
    7: "Ghini's Secret Word", 8: "Ura's Secret Word", 9: "Master Diver's Secret Word", 10: "Ura National Treasure's Word",
    11: "Pirate's Secret Word", 12: "Great Fairy's Secret Word", 13: "Deku Nut's Secret Word", 14: "Daigoron's Secret Word",
    15: "Mayor Rule's Secret Word", 16: "King Zora's Secret Word", 17: "Rascal Fairy's Secret Word", 18: "Lizard Man's Secret Word",
    19: "Mayor Plen's Secret Word", 20: "Library's Secret Word", 21: "Troy's Secret Word", 22: "Mamamu Yan's Secret Word",
    23: "Tinkle's Secret Word", 24: "Goron Elder's Secret Word", 25: "Symmetry Village's Word"}
NOCOLOUR = ['This cartridge is for', 'Game Boy Color only.', 'Please use a', 'Game Boy Color.']
def slices(s, cells=None):
    """a proportional line as 8x16 cells, 1 bit per pixel (0 = ink)"""
    w = font.width(s) if hasattr(font, 'width') else sum(font.WIDTH[c] for c in s); n = cells or (w + 7) // 8; assert w <= n * 8 + 1, (s, w)
    x = (n * 8 - w + 1) // 2 if cells else 0; g = [0] * 16
    for c in s:
        for r, row in enumerate(font.ROWS[c]):
            for i, q in enumerate(row):
                if q == '#': g[r + 3] |= 1 << (n * 8 - 1 - x - i)
        x += font.WIDTH[c]
    return [bytes(255 - (v >> (n - 1 - k) * 8 & 255) for v in g) for k in range(n)]
def entry(p, st):
    """Latin letters in the name / secret-word entry; strings of the file menu"""
    e = p.find(2, '21 bc cb 2a fe 50') - 0x10D; b2 = p.jp[0x8000:0xC000]; f = e - 0x4600
    A = lambda a: a + f                              # address in this game of the code at `a` in Ages
    free = 0x4000 + len(b2.rstrip(b'\2')) + 16
    D = A(0x410E); assert p.w(2, D + 1) == A(0x4E7F) and p.jp[p.off(2, D)] == 0x21
    gl = p.w(2, A(0x4A20)); assert p.jp[gl:gl + 2] == b'\xe5\xc5'
    assert p.jp[0x8A:0x91] == bytes.fromhex('fa97fff57bea97')
    x = {'BASE': e, 'TAIL': free, 'MENUSTR': D, 'GLYPH': gl, 'FARCALL': 0x8A}
    for (a, old) in ((0x4715, 'cd'), (0x477B, 'cd'), (0x47FE, 'fe0c'), (0x485F, '0e02fe0a'), (0x49E6, 'f070f53e05'), (0x4A1B, 'c5790e00')):
        o = p.off(2, A(a)); assert p.jp[o:].startswith(bytes.fromhex(old)), hex(a)
    S = [b'\0'] * 26
    for k, t in FIXED.items(): c = slices(t); assert len(c) <= 16, (t, len(c)); S[k] = bytes([len(c)]) + b''.join(c)
    c = sum((slices(t, 14) for t in NOCOLOUR), []); S[0] = bytes([len(c)]) + b''.join(c)
    o = 0x4040; tab = b''; dat = b''
    x['STRBASE'] = o
    for q in S: tab += (o + 52 + len(dat)).to_bytes(2, 'little'); dat += q
    enc = lambda s: bytes(font.CODE[c] for c in s)
    sym, p.sym = p.sym, x
    assemble(p, 'entry.asm', {'names.bin': enc(NAMES), 'secrets.bin': enc(SECRETS), 'strings.bin': tab + dat}); p.sym = sym
    sy = p.d[0x8000 + free - 0x4000:][:16]; n = int.from_bytes(sy[1:3], 'little'); c1 = n + 130; c2 = c1 + 28
    assert bytes(p.d[p.off(2, c1):][:2]) == b'\x51\0' and bytes(p.d[p.off(2, c2):][:2]) == b'\x51\0'
    W = lambda v: v.to_bytes(2, 'little')
    p.put(2, A(0x4945), W(c1), W(A(0x4957))); p.put(2, A(0x494A), W(c2), W(A(0x4971)))
    p.put(2, A(0x480D), b'\3', b'\5'); p.put(2, A(0x4815), b'\4', b'\5'); p.put(2, A(0x484A), b'\2', b'\4')
    p.put(2, A(0x479B), W(A(0x483F)), W(A(0x47C2))); p.put(2, A(0x48B0), bytes([0x18, 0x30, 0x78]), bytes([0x18, 0x30, 0x48, 0x60, 0x78]))
    # the 64 symbols of the secrets
    old = bytes.fromhex('636567'); o = 0xC000 + p.jp[0xC000:0x10000].index(old); assert o == 0xCB0A or p.name == 'seasons'
    assert len(set(p.jp[o:o + 64])) == 64; p.d[o:o + 64] = enc(SECRETS[:64])
    # the tables of tiles: grid of 13 columns from x = 3; the page buttons of the name entry are gone
    H = gfx.headers(p.jp, True)
    def sheet(i, dst): h, = [h for h in H[i] if h[4] == dst]; return h[1], h[3], bytearray(st.get(h[1], h[3], h[2], h[6]))
    b, a, t = sheet(0xA5, 0xD0A0); b2, a2, q = sheet(0xA5, 0xD4A0)
    for r in range(10):
        for c in range(3, 18):
            i = r // 2 * 13 + c - 3; on = c < 16 and i < 64
            t[r * 32 + c] = 0x80 + i * 2 + r % 2 if on else 2; q[r * 32 + c] = 6 if on else 0x0A
    st.replace(b, a, bytes(t)); st.replace(b2, a2, bytes(q))
    b, a, u = sheet(0xAD, 0xD140); b2, a2, v = sheet(0xAD, 0xD540)      # "wrong secret word": rows 5, 6 with columns 4-15 covered
    for r in (0, 1):
        for c in (3, 16): u[r * 32 + c] = t[(5 + r) * 32 + c]; v[r * 32 + c] = q[(5 + r) * 32 + c]
    st.replace(b, a, bytes(u)); st.replace(b2, a2, bytes(v))
    b, a, t = sheet(0xA5, 0xD1E0); assert t[32 + 9:32 + 14] == b'\x25\x26\2\x27\x28'
    b2, a2, q = sheet(0xA5, 0xD5E0)
    for c in (9, 10, 12, 13): t[32 + c] = 2; q[32 + c] = q[32 + 11]
    st.replace(b, a, bytes(t)); st.replace(b2, a2, bytes(q))
    # 8 x 16 letters shown as one tile sheet: 128 tiles
    for l in gfx.headers(p.jp, False)[0xB]: assert l[4] == 0x8800; p.d[l[0] + 5] = p.d[l[0] + 5] & 0x80 | 0x7F
def nocolour(p, st):
    """screen of the machines without colour: ゼルダの伝説 ふしぎの木の実 / ~時空の章~ and the notice"""
    from lettering import small, swidth
    (o1, b1, m1, a1, d1, v1, n1), (o2, b2, m2, a2, d2, v2, n2) = gfx.headers(p.jp, True)[0]
    t = bytearray(st.get(b1, a1, m1, n1)); mp = bytearray(st.get(b2, a2, m2, n2)); assert d1 == 0x9000 and n1 <= 0x40
    X0, Y0, W, H = 3, 2, 14, 4; pos = [(c, r) for r in range(H) for c in range(W)]
    px = lettering.topx(b''.join(bytes(t[mp[(Y0 + r) * 32 + X0 + c] * 16:][:16]) for c, r in pos), pos)
    for x, y in px:                                  # the ornaments only just reach in from the sides
        if 5 <= x < 107 or px[x, y] == 3 or 8 <= y < 21 and 2 <= x < 110: px[x, y] = 0
    for y, s in ((1, 'The Legend of Zelda:'), (11, 'Mysterious Fruit'), (21, 'Chapter of Time and Space' if p.name == 'ages' else '~ Chapter of the Earth ~')):
        bold = swidth(s, True) <= 104; x = (W * 8 - swidth(s, bold)) // 2; tight = swidth(s) > 106
        for k in s.split(' '): small(px, k, x + 2 * tight, y + 1, 3, bold); x += swidth(k + ' ', bold) + 1 - tight
    t = t.ljust(0x400, b'\0') + lettering.frompx(px, pos)
    for i, (c, r) in enumerate(pos): mp[(Y0 + r) * 32 + X0 + c] = 0x40 + i
    st.replace(b1, a1, bytes(t))
    for r in range(8, 16):
        for c in range(1, 19): mp[r * 32 + c] = 0
    for l in range(4):
        for c in range(14):
            for k in (0, 1): mp[(8 + l * 2 + k) * 32 + 3 + c] = 0x80 + (l * 14 + c) * 2 + k
    st.replace(b2, a2, bytes(mp))
def finish(p):
    p.d[0x148] = 6                                      # 2 MB
    assert p.d[0x142] == ord('J') and p.d[0x14A] == 0; p.d[0x142] = ord('E'); p.d[0x14A] = 1      # an English cartridge: region letter, destination
    c = 0
    for x in p.d[0x134:0x14D]: c = (c - x - 1) & 255
    p.d[0x14D] = c; p.d[0x14E:0x150] = b'\0\0'; s = sum(p.d) & 0xFFFF; p.d[0x14E:0x150] = s.to_bytes(2, 'big')
def build(paths, out, partial=False):
    os.makedirs(out, exist_ok=True)
    roms = extract.load(paths)
    for n, rom in roms.items():
        rows = json.load(open(os.path.join(SCRIPT, n + '_text.json')))
        ja = {e['id']: e['ja'] for e in extract.rows(rom)}; assert all(ja[e['id']] == e['ja'] for e in rows) and len(ja) == len(rows)
        p = Patch(n, rom.d); vwf(p); fixedfont(p); k = text(p, rom, rows, partial)
        st = lettering.Store(p, rom); lettering.draw(p, st, roms['ages'].d); lettering.title(p, st); nocolour(p, st); entry(p, st)
        assert st.objs == [{'ages': 0x70, 'seasons': 0x55}[n]], st.objs
        finish(p); open(os.path.join(out, n + '_en.gbc'), 'wb').write(p.d)
        print(n, 'text %d bytes, SHA-1 %s' % (k, hashlib.sha1(p.d).hexdigest()))
if __name__ == '__main__':
    a = [x for x in sys.argv[1:] if not x.startswith('--')]; build(a[:2], a[2], '--partial' in sys.argv)
