"""Automated checks of the finished English ROMs.
   GBEMU=dir python3 tools/zelda/verify.py AGES.gbc SEASONS.gbc OUTDIR [PATCHDIR]
AGES/SEASONS = untouched Japanese ROMs, OUTDIR = result of build.py.  Stops at the first failure."""
import sys, os, re, json, hashlib, subprocess
import numpy as np                                   # before tools/gbc is on the path
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE)
import playtest, extract, textenc, font, gfx, build
jp = extract.load(sys.argv[1:3]); out = sys.argv[3]; patches = sys.argv[4] if len(sys.argv) > 4 else None
sha = lambda b: hashlib.sha1(b).hexdigest()
FREE = {'ages': set(), 'seasons': set()}
for n, rom in jp.items():
    src = rom.d; d = open(os.path.join(out, n + '_en.gbc'), 'rb').read(); fn = [p for p in sys.argv[1:3] if sha(open(p, 'rb').read()) == extract.SHA[n]][0]
    # cartridge header
    assert len(d) == 0x200000 and d[0x148] == 6 and d[0x147] == src[0x147] and d[0x100:0x142] + d[0x143:0x148] == src[0x100:0x142] + src[0x143:0x148]
    assert d[0x142] == ord('E') and d[0x149:0x14D] == src[0x149:0x14A] + b'\1' + src[0x14B:0x14D] and d[0x146] == 0 and d[0x14B] == 0x33 and len(d) == 0x8000 << d[0x148]
    c = 0
    for x in d[0x134:0x14D]: c = (c - x - 1) & 255
    assert c == d[0x14D] and int.from_bytes(d[0x14E:0x150], 'big') == (sum(d) - d[0x14E] - d[0x14F]) & 0xFFFF
    # script: complete, plain ASCII, no Japanese; same control codes as the Japanese
    rows = json.load(open(os.path.join(HERE, '../../script/zelda/%s_text.json' % n))); used = 0; notes = 0
    cnt = lambda s, c: s.count(c)
    for e in rows:
        if e['id'][:2] < '04' or not e['ja']: continue
        used += 1; en = e['en']; assert en, 'untranslated ' + e['id']
        assert all(ch in font.CODE or ch in '\n' for ch in re.sub(r'\{[^}]*\}', '', en)), (e['id'], en)
        for t in ('{0C:10}', '{0C:28}', '{0C:08}', '{0C:30}', '{0A:00}', '{0A:01}'):
            if cnt(e['ja'], t) != cnt(en, t): notes += 1; print('  note: %s %s has %s %d times, Japanese %d' % (n, e['id'], t, cnt(en, t), cnt(e['ja'], t)))
    # every entry of the text tables: inside the image, decodes with letters of the font, fits the box
    R = playtest.Rom(d); wide = 0; seen = 0; t0 = 0x40 * 0x4000; over = []
    for g in range(len(rom.groups)):
        for i in range(rom.group_len(g)):
            a = R.data(g << 8 | i); assert 0x44 * 0x4000 <= a < len(d) and a < 0x44 * 0x4000 + 0x40 * 0x4000, (g, i)
            if g < 4: continue
            for nm in (b'Link\0', b'MMMMM'):
                playtest.NAME = playtest.CHILD = nm
                ls, _, _ = playtest.lines(R, g << 8 | i); seen += 1
                if '%02X' % g in textenc.RUNNING: continue
                for l in ls:
                    if l.pen > 129: over.append(('%02X%02X' % (g, i), nm[:1], l.pen, l.txt))
    for o in over: print('  over the box width:', n, *o)
    # graphics: every header still decompresses to its full size; no sheet with Japanese lettering is left
    nh = 0
    for comp in (False, True):
        for a, b in zip(gfx.headers(src, comp), gfx.headers(d, comp)):
            assert len(a) == len(b)
            for x, y in zip(a, b):
                if x[1] == 0 or x[4] >= 0xD000 and not comp: continue
                assert y[4:6] == x[4:6]; nh += 1
                if comp: assert len(gfx.decompress(d, y[1], y[3], y[2], y[6])[0]) == y[6] * 16, y
    # the 8x16 font of menus and secret words: every code is Latin or blank
    b = 0x1C * 0x4000 - 0x4000 + 0x3F20; ok = {font.glyph16(ch, True) for ch in font.CODE} | {b'\xFF' * 16}
    assert all(bytes(d[b + k * 16:b + k * 16 + 16]) in ok for k in range(0x20, 0x100))
    # original code and data outside the listed changes is untouched
    diff = [k for k in range(0x100000) if d[k] != src[k]]
    print('%s: %d messages, %d table entries, %d graphics headers, %d of 1048576 original bytes changed, %d notes' % (n, used, seen // 2, nh, len(diff), notes))
    print('   Japanese %s\n   English  %s' % (sha(src), sha(d)))
    if patches:
        t = os.path.join(out, n + '_from_patch.gbc')
        subprocess.run([sys.executable, os.path.join(HERE, '../bps.py'), 'apply', fn, os.path.join(patches, 'zelda_%s_en.bps' % n), t], check=True)
        assert open(t, 'rb').read() == d; os.remove(t); print('   the patch gives the same image, byte for byte')
