"""FF8 (Japan) text outside the field, kernel, menu and battle files, found by scanning every
root file, the executable and the battle/field file tables for strings (see docs/ff8-text-engine.md).

Blocks (offsets in the decompressed file; all four discs carry the same text):
  exe 0x45968-0x45A4D   system messages: disc cover / disc change / draw point / disc error
  exe 0x4E240           card names: u16 count (110), u16 offsets (relative to 0x4E240), strings
  root 17               card game overlay: card names of levels 1-7, "X, Y" pairs, game messages
  root 24 0xEA362-      card game messages (a second copy of the root 17 messages)
  root 10 0x5450-0x93B8 refine (RF) help: "item <02> N <02> makes M of X", one string per recipe
  root 4  0x9608-0xA330 location names (Ragnarok / save screen), offsets relative to 0x9608
  root 7  0x3F48-0x4014 Rinoa's Combine / Angel Wing limit names and help
  root 23, root 22 0x1D2800  new-game G.F. records (0x44 bytes, name = 12-byte field)
  root 132              station / place names (u16 count, u16 offsets, strings)
  root 1 (LZS)          Shift-JIS anti-modification message
  root 25               debug menu labels (ASCII, 8/12/16-byte slots)

usage: misc.py extract DISC1.bin  -> script/ff8/misc/<name>.json (keeps existing `en`)"""
import json, os, struct, sys
sys.path.insert(0, os.path.dirname(__file__))
import disc, lzs, text

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', '..')
OUT = os.path.join(ROOT, 'script', 'ff8', 'misc')

def load(d, src):
    if src == 'exe': return d.exe
    x = d.root_file(src)
    n = struct.unpack_from('<I', x, 0)[0]
    return lzs.decompress(x) if n + 4 <= len(x) < n + 4 + 2048 else x

def run(x, a, b):
    """(offset, bytes) of every non-empty 0-terminated string in [a, b)."""
    out = []; i = a
    while i < b:
        e = x.find(b'\0', i)
        if e > i: out.append((i, x[i:e]))
        i = e + 1
    return out

def rows_of(strs, **kw):
    return [dict({'id': o, 'ja': text.decode(s), 'en': ''}, **kw) for o, s in strs]

def blocks(d):
    out = {}
    exe = load(d, 'exe')
    out['exe_sys'] = rows_of(run(exe, 0x45968, 0x45A4D), src='exe')
    t = 0x4E240; n = struct.unpack_from('<H', exe, t)[0]
    offs = struct.unpack_from('<%dH' % n, exe, t + 2)
    out['cards'] = [{'id': k, 'src': 'exe', 'off': t + o, 'ja': text.decode(exe[t + o:exe.find(b'\0', t + o)]),
                     'en': '', 'max': 120} for k, o in enumerate(offs)]
    r17 = load(d, 17)
    names = rows_of(run(r17, 0x1AFC, 0x1DB7), src=17)
    for r in names:
        if '、' not in r['ja'] and len(r['ja']) <= 9: r['max'] = 120
    out['cardgame'] = (names +
                       rows_of(run(r17, 0x1E52, 0x1F0D), src=17))
    r24 = load(d, 24)
    out['cardgame24'] = rows_of(run(r24, 0xEA362, 0xEA41D), src=24)
    r10 = load(d, 10)
    out['refine'] = rows_of([(o, s) for o, s in run(r10, 0x5450, 0x93B8) if len(s) > 4], src=10)
    r4 = load(d, 4)
    out['places'] = rows_of(run(r4, 0x9608, 0xA330), src=4, max=200)
    out['rinoa'] = rows_of(run(load(d, 7), 0x3F48, 0x4014), src=7)
    gf = []
    for src, base, idb in ((23, 0, 0), (22, 0x1D2800, 100)):
        x = load(d, src)
        for k in range(16):
            a = base + k * 0x44
            gf.append({'id': idb + k, 'src': src, 'off': a, 'ja': text.decode(x[a:a + 12].split(b'\0')[0]),
                       'en': '', 'bytes': 11, 'max': 120})
    out['gf_template'] = gf
    r132 = load(d, 132); n = struct.unpack_from('<H', r132, 0)[0]
    offs = struct.unpack_from('<%dH' % n, r132, 2)
    out['stations'] = [{'id': k, 'src': 132, 'off': o, 'ja': text.decode(r132[o:r132.find(b'\0', o)]), 'en': ''}
                       for k, o in enumerate(offs)]
    dbg = []
    sj = load(d, 1)
    for o, s in run(sj, 0, 0x3B):
        dbg.append({'id': o, 'src': 1, 'kind': 'sjis', 'ja': s.decode('cp932'), 'en': '', 'bytes': len(s), 'max': 10 ** 6})
    r25 = load(d, 25)
    for o, s in run(r25, 0x2C, 0x178):
        if not all(32 <= c < 127 for c in s): continue
        slot = len(s) + 1
        while (o + slot) % 4: slot += 1
        dbg.append({'id': 1000 + o, 'src': 25, 'kind': 'ascii', 'ja': s.decode(), 'en': '', 'bytes': slot - 1, 'max': 10 ** 6, 'chars': '_*%'})
    out['debug'] = dbg
    return out

def extract(binp):
    d = disc.FF8Disc(binp)
    os.makedirs(OUT, exist_ok=True)
    for name, rows in blocks(d).items():
        p = os.path.join(OUT, name + '.json')
        if os.path.exists(p):
            old = {r['id']: r for r in json.load(open(p, encoding='utf-8'))}
            for r in rows:
                o = old.get(r['id'])
                if o and o['ja'] == r['ja']: r['en'] = o['en']
        with open(p, 'w', encoding='utf-8') as fh:
            json.dump(rows, fh, ensure_ascii=False, indent=1); fh.write('\n')
        print(name, len(rows))

if __name__ == '__main__':
    if sys.argv[1] == 'extract': extract(sys.argv[2])
