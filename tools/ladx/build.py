"""Build the English ROM of Yume o Miru Shima DX.
usage: build.py [--ex] JP.gbc OUT.gbc [OUT.bps]
       --ex=AGES.gbc,SEASONS.gbc: the Game Boy Color only version (ex.py); the two Oracle ROMs are read for their pictures"""
import sys, os, json, hashlib, re
H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..')]
from asm_sm83 import asm
import font, textenc
SHA1 = '5fdffae3caef63a9fb295bcbd38f923190254e01'
SCRIPT = os.path.join(H, '../../script/ladx')
def off(b, a): return a if a < 0x4000 else b * 0x4000 + a - 0x4000
def db(d): return '\n'.join(' db ' + ','.join('$%02X' % x for x in d[i:i + 32]) for i in range(0, len(d), 32))
def version(src, ex):
    """keep the lines of one version: `;#DX` / `;#EX` ... `;#END`"""
    out = []; on = None
    for l in src.split('\n'):
        m = re.fullmatch(r';#(DX|EX|END)', l)
        if m: assert (m[1] != 'END') or on; on = None if m[1] == 'END' else m[1]
        elif on in (None, 'EX' if ex else 'DX'): out.append(l)
    assert on is None; return '\n'.join(out)
def oracle(paths):
    import ex_oracle; return ex_oracle.load(paths)
def build(jp, partial=False, over={}, ex=False):
    if not ex: return _build(jp, partial, over, False)
    import ex as E
    with E.style(): return _build(jp, partial, over, ex)
def _build(jp, partial, over, ex):
    assert hashlib.sha1(jp).hexdigest() == SHA1, 'not the Japanese Rev 2 ROM'
    rom = bytearray(jp) + bytearray(len(jp)); touched = []
    def put(b, a, data, old=None):
        o = off(b, a); assert o + len(data) <= len(rom)
        if old is not None: assert rom[o:o + len(old)] == old, 'unexpected bytes at %02X:%04X' % (b, a)
        for x, y in touched: assert o >= y or o + len(data) <= x, 'overlap at %02X:%04X' % (b, a)
        touched.append((o, o + len(data))); rom[o:o + len(data)] = data
    # ---- dialogue text, banks $41 up
    rows = json.load(open(SCRIPT + '/dialogue.json')); byid = {e['id']: e for e in rows}
    for i, t in over.items(): byid[i]['en'] = t
    bank, data, where, errs = 0x41, bytearray(), {}, []; banks = {}
    for e in rows:
        if 'same_as' in e: continue
        en = e['en'] or ('?{END}' if partial else '')
        try: t = textenc.encode(en, e['ja']) if e['en'] else bytes([0x51, 2, 10, 4]) + b'?\x0F'
        except (ValueError, AssertionError) as x: errs.append('%s: %s' % (e['id'], x)); t = b'\x51\x02\x0A\x04?\x0F'
        if not e['en'] and not partial: errs.append(e['id'] + ': not translated')
        if len(data) + len(t) > 0x4000: banks[bank] = data; bank += 1; data = bytearray()
        where[e['id']] = (bank, 0x4000 + len(data)); data += t
    banks[bank] = data
    if errs: raise SystemExit('\n'.join(errs))
    for b, d in banks.items(): put(b, 0x4000, d)
    tab = bytearray()
    for e in rows: b, a = where[e.get('same_as', e['id'])]; tab += bytes([b, a & 255, a >> 8])
    # ---- engine
    g, w = textenc.FONT.table(); icons = bytearray()
    conv = {k: i for i, k in enumerate(range(0xD6, 0xF0))}
    from table import T
    rev = {v: k for k, v in T.items()}
    for c in list(range(0xD6, 0xF0)) + [rev[x] for x in ('{UP}', '{DOWN}', '{LEFT}', '{RIGHT}')]:
        o = off(0x0F, 0x5000) + 16 * jp[off(0x1C, 0x4641) + c]; icons += b'\xFF\xFF' * bool(ex) + jp[o:o + 16] + b'\xFF\xFF' * bool(ex)
    src = version(open(H + '/engine.s').read(), ex)
    if ex:
        import ex as E, ex_secret; notice = E.notice()
        src = open(H + '/ex_secret.s').read() + ex_secret.source(jp, ex, db) + src
    for n, d in (('TextTable', tab), ('SkipTable', jp[off(0x1C, 0x4841):][:len(rows)]), ('Font', g), ('Widths', w), ('Icons', icons)) + ((('NoticeTiles', notice[0]), ('NoticeMap', notice[1])) if ex else ()):
        src += '\n%s:\n%s\n' % (n, db(d))
    r = asm(src); L = r.labels
    b0 = r.banks[0]
    z1 = b0[0x24C4:]
    end0 = L['Dialog0End']; assert end0 <= 0x2362, hex(end0)
    assert len(b0) <= 0x267B, hex(len(b0))
    put(0, 0x2318, b0[0x2318:end0]); put(0, 0x24C4, z1)
    put(0x40, 0x4000, r.banks[0x40])
    lo8 = lambda n: bytes([L[n] & 255, L[n] >> 8])
    put(0, 0x0490, b'\xCD' + lo8('VHook') + b'\0\0', bytes.fromhex('fa9fc1e67f'))
    put(0, 0x04AE, lo8('VScrollA'), b'\x16\x27'); put(0, 0x04C4, lo8('VScrollB'), b'\x6A\x27')
    put(0, 0x01A8, b'\xCD' + lo8('BootHook') + b'\0\0\0', bytes.fromhex('cd1041cdcb2b'))
    put(0x20, 0x6673, b'\xCD' + lo8('LcdOff') + b'\0' * 4, bytes.fromhex('fafdd6e67fe040'))
    if ex:
        E.patches(jp, put, L); ex_secret.patches(put, L); put(72, 0x4000, r.banks[72])
        import ex_oracle as O
        for b, a, d in O.art(ex) + O.colours(jp): put(b, a, d)
    # ---- menus and pictures
    import menus
    assert bank + 1 < 0x80; menus.patches(jp, put, bank + 1, bool(ex))
    # ---- the old Japanese text, no longer read by anything: blank
    import extract
    used = set()
    for i in range(extract.COUNT):
        b, a, t = extract.raw(jp, i); used.update(range(off(b, a), off(b, a) + len(t)))
    used = sorted(used); start = used[0]
    for k, o in enumerate(used):
        if k + 1 == len(used) or used[k + 1] != o + 1:
            b, a = start >> 14, (start & 0x3FFF) + 0x4000; put(b, a, bytes(o + 1 - start))
            if k + 1 < len(used): start = used[k + 1]
    # ---- header
    rom[0x148] = 6                                 # 2 MB
    rom[0x142] = ord('E'); rom[0x14A] = 1; rom[0x14C] = 0   # English, not for Japan, first version
    if ex: E.header(rom)
    x = 0
    for i in range(0x134, 0x14D): x = (x - rom[i] - 1) & 255
    rom[0x14D] = x; rom[0x14E:0x150] = b'\0\0'; s = sum(rom) & 0xFFFF; rom[0x14E:0x150] = bytes([s >> 8, s & 255])
    return bytes(rom), r
if __name__ == '__main__':
    a = [x for x in sys.argv[1:] if not x.startswith('-')]
    jp = open(a[0], 'rb').read(); rom, r = build(jp, '--partial' in sys.argv, ex=next((oracle(x[5:].split(',')) for x in sys.argv if x.startswith('--ex=')), False))
    open(a[1], 'wb').write(rom); print('built', hashlib.sha1(rom).hexdigest())
    if len(a) > 2:
        import bps
        p = bps.make(jp, rom); assert bps.apply(jp, p) == rom, 'patch round trip'
        open(a[2], 'wb').write(p); print('patch', len(p), 'bytes')
