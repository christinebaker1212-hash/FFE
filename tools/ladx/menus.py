"""File screens, name entry, save menu, game over, title and headings.

`patches(jp, put, bank)` writes everything that is not dialogue. Labels come from script/ladx/menus.json."""
import json, os
from font import GLYPH, width
import logo, signs
H = os.path.dirname(os.path.abspath(__file__))
PUNCT = "-'.,!?&:"
LETTERS = [chr(i) for i in range(65, 91)] + [chr(i) for i in range(97, 123)]
KEEP = {0x3C, 0x3D}                              # the coloured ? and ! of the original font
FREE = [i for i in range(0x70) if i not in KEEP] # kana tiles of the file screens
TILE = {c: FREE[n] for n, c in enumerate(LETTERS + list(PUNCT))}
TILE.update({c: 0x70 + n for n, c in enumerate('0123456789')})
GRID = ['ABCDEFGHIJKLM -\'', 'NOPQRSTUVWXYZ .,', 'abcdefghijklm !?', 'nopqrstuvwxyz &:', '0123456789      ']
def textw(s): return sum(map(width, s)) - 1
def strip(items, cells):
    """[(x, text)] -> `cells` rows of 8x8 bits"""
    w = cells * 8; px = [[0] * w for _ in range(8)]
    for x, s in items:
        assert x + textw(s) <= w and x >= 0, 'label too wide: %r %d > %d' % (s, x + textw(s), w)
        for c in s:
            if c != ' ':
                for y, r in enumerate(GLYPH[c]):
                    for k, b in enumerate(r):
                        if b == '#': px[y][x + k] = 1
            x += width(c)
    return [tuple(tuple(r[c * 8:c * 8 + 8]) for r in px) for c in range(cells)]
def enc(cell, on, off):
    """8x8 bits -> 16 tile bytes with colours on / off"""
    out = bytearray()
    for r in cell:
        v = [on if b else off for b in r]
        out += bytes([sum((p & 1) << (7 - i) for i, p in enumerate(v)), sum((p >> 1) << (7 - i) for i, p in enumerate(v))])
    return bytes(out)
class Pool:
    """hands out tile numbers for label cells; equal cells share one"""
    def __init__(s, ids, blank): s.ids = list(ids); s.map = {((0,) * 8,) * 8: blank}; s.new = {}
    def get(s, cells):
        out = []
        for c in cells:
            if c not in s.map: assert s.ids, 'out of label tiles'; s.map[c] = s.ids.pop(0); s.new[s.map[c]] = c
            out.append(s.map[c])
        return out
def rows(): return {r['id']: r for r in json.load(open(H + '/../../script/ladx/menus.json'))}
def hstripe(row, col, t): a = 0x9800 + row * 32 + col; return bytes([a >> 8, a & 255, len(t) - 1]) + bytes(t)
def patches(jp, put, bank, ex=False):
    R = rows(); en = lambda i: R[i]['en']
    def label(i): 
        assert textw(en(i)) <= R[i]['max_px'], '%s: %d px of %d' % (i, textw(en(i)), R[i]['max_px']); return en(i)
    def J(b, a, n): o = b * 0x4000 + a - 0x4000; return jp[o:o + n]
    both = lambda a, d: [put(b, a, d) for b in (0x2F, 0x0F)]
    # ---- letters of the file screens
    for c, t in TILE.items():
        g = GLYPH[c]; w = len(g[0]); x = (8 - w) // 2
        both(0x5000 + t * 16, enc(tuple(tuple(1 if x <= k < x + w and r[k - x] == '#' else 0 for k in range(8)) for r in g), 0, 3))
    pool = Pool([t for t in FREE if t not in TILE.values()] + [0x7A, 0x7B], 0x7E)
    # name byte = ASCII; the table is read with byte - 1
    tab = bytearray([0x7E] * 256)
    for c, t in TILE.items(): tab[ord(c) - 1] = t
    put(0x1C, 0x4641, tab); put(0x1C, 0x4741, bytes(256))
    grid = ''.join(GRID); assert len(grid) == 80
    put(1, 0x4C0C, bytes(0 if c == ' ' else ord(c) for c in grid))
    s = b''.join(hstripe(6 + 2 * n, 2, [0x7E if c == ' ' else TILE[c] for c in r]) for n, r in enumerate(GRID))
    assert len(s) <= 185; put(8, 0x6540, s + b'\0', b'\x98\xC2\x88')
    # ---- labels of the file screens
    old = bytes.fromhex('99e403141e033099eb01080c99ef0202110c')
    if ex:                                         # three commands; the arrow is moved by ex_secret.s
        t = pool.get(strip([(10, label('file.erase')), (48, label('file.copy')), (86, label('file.secret'))], 15)); put(8, 0x6328, hstripe(15, 4, t), old)
    else:
        t = pool.get(strip([(0, label('file.names')), (50, label('file.erase')), (90, label('file.copy'))], 15)); put(8, 0x6328, hstripe(15, 4, t), old)
        put(1, 0x4958, b'\x50', b'\x54'); put(1, 0x495C, b'\x78', b'\x74')      # arrow x
    q = J(0x2F, 0x53C0, 16); both(0x53C0, bytes(b << 2 & 0xFF | 3 for b in q))     # the ? moves up to the word
    def sub(old, new, count=1):
        """replace the data of a stripe (address, length, data) of the erase and copy screens"""
        old = bytes.fromhex(old); o = 8 * 0x4000 + 0x2600; z = 8 * 0x4000 + 0x27BA
        for _ in range(count):
            o = jp.index(old, o, z); put(8, o - 8 * 0x4000 + 0x4000 + 3, new, old[3:]); o += 1
        assert jp.find(old, o, z) < 0
    t = pool.get(strip([(5, label('erase.who'))], 6)); sub('984206 0f29307e080c3c', bytes(t) + b'\x3C')
    never = bytes(pool.get(strip([(0, label('cancel'))], 7)))
    sub('99e406 232e1927232128', never); sub('99e306 232e1927232128', never)
    sub('99c600aa', b'\xA9'); sub('99c500aa', b'\xA9')                 # dakuten of the Japanese labels
    sub('982200c9', b'\x7E', 2)
    for a in ('982600c9', '986400c9', '986d00c9'): sub(a, b'\x7E')
    t = pool.get(strip([(5, label('copy.who'))], 11)); sub('98420b 0f29307e13091c7e02110c3c', bytes(t) + b'\x3C')
    a, b = label('copy.from'), label('copy.to')
    t = pool.get(strip([((40 - textw(a)) // 2, a)], 5)) + [0x7E] * 4 + pool.get(strip([((40 - textw(b)) // 2, b)], 5))
    sub('98830d 3f0f29303f7e7e7e7e3f13091c3f', bytes(t))
    for t, c in pool.new.items(): both(0x5000 + t * 16, enc(c, 0, 3))
    left = len(pool.ids)
    # ---- secret names and the name of the debug save
    from asm_sm83 import asm
    code = asm(SECRET % (en('name.zelda').lower(), en('name.totak').lower())).banks[1][0x4AF2 - 0x4000:]
    assert len(code) <= 0x4B35 - 0x4AF2, len(code)
    put(1, 0x4AF2, bytes(code).ljust(0x4B35 - 0x4AF2, b'\0'), bytes.fromhex('2180db19'))
    old = bytes.fromhex('040d3e1a27')
    for n, c in enumerate(en('name.debug')): put(1, 0x473E + 5 * n, c.encode(), old[n:n + 1])
    # ---- save menu and game over: tiles $80-$CF now come from our own copy
    menu = bytearray(J(0x0F, 0x4400, 0x500)); assert menu == J(0x2F, 0x4400, 0x500)
    P = Pool([i for i in range(0xA9, 0xD0) if i not in (0xAE, 0xAF, 0xBE, 0xBF)], 0x7F)
    n = lambda i, c: P.get(strip([(3, label(i))], c))
    keep, quit_, cont, nosave = n('save.keep', 10), n('save.quit', 8), n('save.continue', 10), n('save.nosave', 13)
    for t, c in P.new.items(): menu[(t - 0x80) * 16:(t - 0x7F) * 16] = enc(c, 3, 0)
    put(bank, 0x4000, bytes(menu)); put(0, 0x2E5A, bytes([0x3E, bank]), b'\x3E\x0F'); put(0, 0x2E5F, b'\x21\x00\x40', b'\x21\x00\x44')
    def swap(first, last, new):
        i = jp.index(bytes.fromhex(first), 8 * 0x4000 + 0x2A00); j = jp.index(bytes.fromhex(last), i) + len(bytes.fromhex(last))
        put(8, i - 8 * 0x4000 + 0x4000, pad(new, j - i))
    swap('99070 0b3'.replace(' ', ''), 'b4b9bab5b6b6b7b8', hstripe(9, 4, cont) + hstripe(11, 4, quit_) + hstripe(13, 4, nosave))
    swap('98c803ad7f7fb3', '992607b0b1b2b4b5bbbcbd', hstripe(7, 5, keep) + hstripe(9, 5, quit_))
    put(1, 0x414B, b'\x27', b'\x2C'); put(1, 0x436C, b'\x20', b'\x24')          # arrow x
    # ---- photo album
    import album
    album.patches(jp, put, en, lambda s: [enc(c, 0, 3) for c in strip([(0, s)], 16)])
    album.caption(jp, put, en)
    # ---- pictures
    put(0x2F, 0x4900, logo.draw(jp, 1)); put(0x0F, 0x4900, logo.draw(jp, 0))
    for b in (0x2F, 0x0F):
        for ad, d in signs.patches(jp, b): put(b, ad, d)
    return left, len(P.ids)
def pad(s, n):
    """fill up with blank stripes on row 8 of the paper"""
    r = n - len(s); assert r == 0 or r >= 4, (len(s), n)
    while r:
        k = min(r, 14); k -= 4 if 0 < r - k < 4 else 0
        s += hstripe(8, 5, [0x7F] * (k - 3)); r -= k
    return s
SECRET = '''
 section bank 1, $4AF2
 push de
 ld hl, Zelda
 call Cmp
 ld a, $60
 jr z, .hit
 pop de
 push de
 ld hl, Totak
 call Cmp
 ld a, $3C
 jr nz, .no
.hit:
 ld [$D368], a
.no:
 pop de
 jr Out
Cmp:                      ; name number de against hl, capitals and small letters alike
 push hl
 ld hl, $DB80
 add hl, de
 pop de
 ld b, 5
.next:
 ld a, [de]
 inc de
 xor [hl]
 inc hl
 and $DF
 ret nz
 dec b
 jr nz, .next
 ret
Zelda: db "%s"
Totak: db "%s"
Out:
'''
