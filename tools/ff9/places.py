"""Place names.  Every field and world map holds an event object (type 5) whose header is
  +4  40 bytes: Shift-JIS "area", 0, "^room", 0      (title of the memory card file: "area" only)
  +2C 84 bytes: "area/room" in glyph codes, FF       (menu LOCATION box; save slots show "area")
Regions of the world map: object 1051 of dir 1 file 10002 (disc 4: 1054 of 10006), its object 0: 64 times glyph string, FF 00,
Shift-JIS string, 00; picked by counting the zero bytes (8004AC50).  The English has no room for the second copy: it is
either empty or a short glyph string, and the card title routine converts it (patches.py).
English from script/ff9/src/places.txt."""
import os, struct, unicodedata
import img, enc

HERE = os.path.dirname(os.path.abspath(__file__)); SRC = os.path.normpath(HERE + '/../../script/ff9/src/places.txt')
AREA, ROOM, CARD, REGION = {}, {}, {}, {}

def load():
    sec = None
    for l in open(SRC, encoding='utf8'):
        l = l.rstrip('\n')
        if l.startswith('['): sec = l
        elif ' = ' in l and l[0] != '#':
            a, b = l.split(' = ', 1)
            if sec == '[areas]':
                b = [x.strip() for x in b.split('|')]; AREA[a], CARD[a] = b[0], b[-1]
                assert len(b[0]) <= 27 and len(b[-1]) <= 15, l         # save slot: 28 bytes; card title: 32 letters, 17 of them "FF9/File00/00:00/"
            elif sec == '[regions]':
                b = [x.strip() for x in b.split('|')]; REGION[a] = b
                assert len(b[0]) <= 27 and len(b[-1]) <= 15, l
            else: ROOM[a] = b

def wide(s): return ''.join('　' if c == ' ' else '’' if c == "'" else chr(ord(c) + 0xFEE0) for c in s).encode('cp932')
def glyphs(s):
    s = s.replace('_', '\0'); return bytes(enc.CODE[c] if c in enc.CODE else {"'": 126, '\0': 128}[c] for c in s)

def leaves(x, b=0):
    for t, k, a, e in img.db_parse(x, b):
        if t == 0x1B: yield from leaves(x, a)
        else: yield t, k, a, e

def patch(x):
    """New contents of a map file, or None."""
    if not AREA: load()
    y = bytearray(x); n = 0
    for t, k, a, e in leaves(x):
        if t != 5: continue
        assert x[a:a + 2] == b'EV'; ja = x[a + 4:a + 0x2C].split(b'\0'); area = ja[0].decode('cp932')
        if not area: assert x[a + 0x2C] == 0xFF; continue
        room = ja[1].decode('cp932').lstrip('^') if len(ja) > 1 else ''
        assert not any(x[a + 0x48:a + 0x80])
        r = '' if not room else unicodedata.normalize('NFKC', room) if unicodedata.normalize('NFKC', room).isdigit() else ROOM[room]
        g = glyphs(AREA[area] + ('/' + r if r else '')) + b'\xFF'
        if sum(enc.ADV[c] for c in g[:-1]) > 150:                       # close letters, so that less of the last member's MP is covered
            m = glyphs(AREA[area] + '/'); t = m + enc.tight(glyphs(r) + b'\xFF')[0]
            if len(t) <= 84: g = t
        c = wide(CARD[area]) + b'\0'; assert len(g) <= 84 and len(c) <= 40
        y[a + 4:a + 0x2C] = c.ljust(40, b'\0'); y[a + 0x2C:a + 0x80] = g.ljust(84, b'\0'); n += 1
    return bytes(y) if n else None

def regions(x):
    """The same size file 10002/10006 with English region names, or None if it has none."""
    if not REGION: load()
    p = x.find('グニータス盆地'.encode('cp932'))
    if p < 0: return None
    o = b''; n = 0
    a = next(a for t, k, a, e in leaves(x) if k in (1051, 1054) and t == 0); p = q = a + struct.unpack_from('<I', x, a + 4)[0]; end = a + struct.unpack_from('<I', x, a + 8)[0]
    while x[q + 0] and n < 64:
        q = x.index(b'\xFF\0', q) + 2; z = x.index(b'\0', q); b = REGION[x[q:z].decode('cp932')]; q = z + 1; n += 1
        g = glyphs(b[0]); c = glyphs(b[1]) if len(b) > 1 else b''; assert 0 not in g + c; o += g + b'\xFF\0' + c + b'\0'
    assert n == 64 and not any(x[q:end]) and len(o) <= end - p, (n, len(o), end - p)
    return x[:p] + o.ljust(end - p, b'\0') + x[end:]
