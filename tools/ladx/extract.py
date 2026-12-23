"""Extract the Japanese dialogue of Zelda no Densetsu - Yume o Miru Shima DX (Japan, Rev 2).
usage: extract.py ROM.gbc    -> script/ladx/dialogue.json (existing `en` kept while `ja` is unchanged)

688 entries, pointer table 1C:4001; text bank 1C / 1D / 14 for IDs 0xx / 1xx / 2xx. The box shows
two rows of 16 cells; the text is a flat run of cells, so rows and pages are implied by position.
In `ja`: `\n` = end of a 16-cell row, `{PAGE}` = end of a 32-cell page (the game waits for a
button), `{NAME}` = the five name cells, `{END}` / `{ASK}` = end / two-way choice.
Every entry is re-encoded and compared with the ROM bytes."""
import sys, os, json, hashlib
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from table import T
SHA1 = '5fdffae3caef63a9fb295bcbd38f923190254e01'
BANK = (0x1C, 0x1D, 0x14); COUNT = 0x2B0
OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '../../script/ladx/dialogue.json')
def raw(d, i):
    o = 0x1C * 0x4000 + 1 + 2 * i; p = d[o] | d[o + 1] << 8
    q = s = BANK[i >> 8] * 0x4000 + p - 0x4000
    while d[q] not in (0xFE, 0xFF): q += 1
    return BANK[i >> 8], p, d[s:q + 1]
def decode(r):
    end = T[r[-1]]; r = r[:-1]; out = ''
    for k in range(0, len(r), 16):
        row = r[k:k + 16]; s = ''; j = 0
        while j < len(row):
            if row[j] == 0xC0:
                assert row[j:j + 5] == b'\xC0' * 5, 'partial name'
                s += '{NAME}'; j += 5
            else: s += T[row[j]]; j += 1
        full = len(row) == 16
        if full: s = s.rstrip('　')
        out += s
        if full: out += '{PAGE}' if (k // 16) % 2 else '\n'
    return out + end
REV = {v: k for k, v in T.items()}
def encode(s):
    out = b''; row = b''; i = 0
    while i < len(s):
        if s[i] == '{': j = s.index('}', i) + 1; t = s[i:j]; i = j
        else: t = s[i]; i += 1
        if t in ('\n', '{PAGE}'): out += row + b'\xA3' * (16 - len(row)); row = b''
        elif t == '{NAME}': row += b'\xC0' * 5
        elif t in ('{END}', '{ASK}'): return out + row + bytes([REV[t]])
        else: row += bytes([REV[t]])
def main(rom):
    d = open(rom, 'rb').read()
    assert hashlib.sha1(d).hexdigest() == SHA1, 'not the Japanese Rev 2 ROM'
    old = {e['id']: e for e in json.load(open(OUT))} if os.path.exists(OUT) else {}
    rows = []; seen = {}
    for i in range(COUNT):
        b, p, r = raw(d, i); ja = decode(r)
        assert encode(ja) == r, 'round trip %03X' % i
        e = {'id': '%03X' % i, 'addr': '%02X:%04X' % (b, p), 'ja': ja}
        if (b, p) in seen: e['same_as'] = seen[(b, p)]
        else:
            seen[(b, p)] = e['id']; o = old.get(e['id'], {})
            e['en'] = o.get('en', '') if o.get('ja') == ja else ''
        rows.append(e)
    json.dump(rows, open(OUT, 'w'), ensure_ascii=False, indent=1)
    print(len(rows), 'entries,', len(seen), 'distinct,', sum(1 for e in rows if e.get('en')), 'translated')
if __name__ == '__main__': main(sys.argv[1])
