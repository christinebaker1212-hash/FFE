"""FF8 (Japan) kernel (root file 129 of every disc): 56 sections, the same layout as the
PC kernel.bin.  Sections 31-55 are text (0-terminated strings); data sections hold u16
offsets into them.  POINTERS lists (data section, entry size, field offset, kind, text section),
found by matching every u16 field against the string starts of each text section.

usage: kernel.py extract DISC1.bin     -> script/ff8/kernel/NN.json (keeps existing `en`)"""
import json, os, struct, sys
sys.path.insert(0, os.path.dirname(__file__))
import text

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = os.path.join(ROOT, 'script', 'ff8', 'kernel')
KERNEL_ROOT = 129

# (data section, entry size, field offset, 'name'|'desc'|'msg', text section)
POINTERS = []
for d, e, desc in [(0, 8, 1), (1, 60, 1), (2, 132, 1), (3, 20, 0), (4, 12, 0), (5, 24, 1),
                   (6, 36, 0), (7, 24, 1), (8, 4, 1), (9, 20, 0), (11, 8, 1), (12, 8, 1),
                   (13, 8, 1), (14, 8, 1), (15, 8, 1), (16, 8, 1), (17, 8, 1), (18, 24, 1),
                   (19, 16, 1), (21, 24, 1), (22, 32, 1), (24, 8, 1), (25, 20, 0), (28, 12, 0)]:
    t = d + 31 if d <= 9 else d + 30 if d <= 19 else {21: 50, 22: 51, 24: 52, 25: 53, 28: 54}[d]
    POINTERS.append((d, e, 0, 'msg' if d == 28 else 'name', t))
    if desc: POINTERS.append((d, e, 2, 'desc', t))
POINTERS.append((30, 2, 0, 'msg', 55))

# attack names shown in the battle banner, a window sized to its text (not a menu column)
BANNER, BANNER_W = {33, 34, 40, 48, 53}, 200

# Squall's limit command, shown only in the battle command window, which root 26 (0x800D5F6C)
# sizes to its longest entry + 27 px; 100 px still clears the party status window
WIDE = {(31, 83): 100}

# data changes (section, byte offset, original, new).  Battle items (section 7, 24 bytes each):
# +0x0D is the status hit chance, which the battle overlay (root 26) copies to 0x800F0532 and
# 0x8009E104 tests per status: 255 applies the status outright; below that the chance is
# rolled against the target's resistance and level, so the Invincible items (status_1 bit 11)
# could fail: Hero Drug (19) and Crusade Drug (21) had 200, their Beta versions (18, 20) 150.  All four
# now apply Invincible every time.
DATA_PATCHES = [(7, 24 * i + 0x0D, old, 0xFF) for i, old in [(18, 150), (19, 200), (20, 150), (21, 200)]]

# strings the engine indexes by character position (number glyphs): inserted unchanged
KEEP = {(55, 76)}

def sections(k):
    n = struct.unpack_from('<I', k, 0)[0]
    offs = list(struct.unpack_from('<%dI' % n, k, 4)) + [len(k)]
    return [k[offs[i]:offs[i + 1]] for i in range(n)]

def strings(sec):
    """(offset, bytes) of every non-empty string in a text section."""
    out = []; i = 0
    while i < len(sec):
        if sec[i] == 0: i += 1; continue
        j = sec.index(b'\0', i); out.append((i, sec[i:j])); i = j + 1
    return out

def kinds(secs):
    """{(text section, offset): kind} from the data pointers."""
    k = {}
    for d, e, f, kind, t in POINTERS:
        D = secs[d]
        for i in range(len(D) // e):
            v = struct.unpack_from('<H', D, i * e + f)[0]
            if v != 0xFFFF: k.setdefault((t, v), kind)
    return k

def extract(bin_path):
    import disc, tr
    D = disc.FF8Disc(bin_path)
    secs = sections(D.root_file(KERNEL_ROOT))
    kd = kinds(secs)
    jw, ew = tr.widths()
    os.makedirs(OUT, exist_ok=True)
    for t in range(31, 56):
        rows = []
        for i, (o, s) in enumerate(strings(secs[t])):
            rows.append({'id': i, 'off': o, 'kind': kd.get((t, o), 'unref'), 'ja': text.decode(s), 'en': ''})
            if (t, o) in KEEP: rows[-1]['keep'] = True; rows[-1]['en'] = rows[-1]['ja']
        # a list column is as wide as its widest Japanese entry; help/message lines get the screen
        for kind in set(r['kind'] for r in rows):
            ws = [max(tr.line_w(l, jw, 13) for l in r['ja'].split('\n')) for r in rows if r['kind'] == kind]
            mx = max(ws) if kind == 'name' else max(ws + [tr.MAXW])
            if kind == 'name' and t in BANNER: mx = max(ws + [BANNER_W])
            for r in rows:
                if r['kind'] == kind: r['max'] = WIDE.get((t, r['off']), mx)
        path = os.path.join(OUT, '%02d.json' % t)
        if os.path.exists(path):
            old = {r['off']: r['en'] for r in json.load(open(path, encoding='utf-8'))}
            for r in rows:
                if not r.get('keep'): r['en'] = old.get(r['off'], '')
        with open(path, 'w', encoding='utf-8') as fh:
            json.dump(rows, fh, ensure_ascii=False, indent=1); fh.write('\n')
    print('kernel text extracted')

if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(sys.argv[2])
