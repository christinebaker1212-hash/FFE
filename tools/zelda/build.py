"""Build the English ROMs from the untouched Japanese ones.
   python3 tools/zelda/build.py AGES.gbc SEASONS.gbc OUTDIR      (rgbasm/rgblink in $GBEMU or PATH)
Writes OUTDIR/ages_en.gbc, OUTDIR/seasons_en.gbc."""
import os, sys, json, subprocess, hashlib, tempfile
sys.path.insert(0, os.path.dirname(__file__))
import extract, font, textenc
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
    info = textenc.Info(rows); tab = bytearray(200); data = bytearray(); addr = {}; base = 0x42 * 0x4000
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
def finish(p):
    p.d[0x148] = 6                                      # 2 MB
    c = 0
    for x in p.d[0x134:0x14D]: c = (c - x - 1) & 255
    p.d[0x14D] = c; p.d[0x14E:0x150] = b'\0\0'; s = sum(p.d) & 0xFFFF; p.d[0x14E:0x150] = s.to_bytes(2, 'big')
def build(paths, out, partial=False):
    os.makedirs(out, exist_ok=True)
    for n, rom in extract.load(paths).items():
        rows = json.load(open(os.path.join(SCRIPT, n + '_text.json')))
        ja = {e['id']: e['ja'] for e in extract.rows(rom)}; assert all(ja[e['id']] == e['ja'] for e in rows) and len(ja) == len(rows)
        p = Patch(n, rom.d); vwf(p); fixedfont(p); k = text(p, rom, rows, partial)
        finish(p); open(os.path.join(out, n + '_en.gbc'), 'wb').write(p.d)
        print(n, 'text %d bytes, SHA-1 %s' % (k, hashlib.sha1(p.d).hexdigest()))
if __name__ == '__main__':
    a = [x for x in sys.argv[1:] if not x.startswith('--')]; build(a[:2], a[2], '--partial' in sys.argv)
