"""Pegasus Boots and Magic Rod for the English Oracle games: what a ring secret of Dreaming Island EX hands over.
usage: oracle.py JP_LADX.gbc AGES.gbc SEASONS.gbc OUTDIR      -> OUTDIR/ages_ex.gbc, seasons_ex.gbc and their .bps
The two Oracle ROMs are the English releases of this project; the pictures of rod and boots come from the LADX ROM."""
import sys, os, re, hashlib
H = os.path.dirname(os.path.abspath(__file__)); sys.path[:0] = [H, os.path.join(H, '..')]
from asm_sm83 import asm
LADX = '5fdffae3caef63a9fb295bcbd38f923190254e01'
def off(b, a): return a if a < 0x4000 else b * 0x4000 + a - 0x4000
COMMON = dict(FIRE=8)
GAME = {
 'ages': dict(sha='b45574733c79003705b3b70efd773921a58a850d', ROD=7, BOOTS=8, SHOOTER=0x0F, TREASURE=0xC69A, WATER=0x54D2, AIR=0xCC5D, SPEEDUP=0xCC6C, SHOTS=0xCCDA,
  CLEAR=0x4A42, SOUND=0x0C98, LINKDIR=0x2B63, ANIMLOAD=0x5378, CHILD=0x53DD, ANIMATE=0x441E, KNOCK=0x4A22, WEAPON=0x166D, ITEMGFX=0x498C, SETANIM=0x49E2,
  VISIBLE=0x1E68, FREEITEM=0x2CF8, COPY=0x047F, SCRIPT=0x0C, OLDSNAKE=0x4B03, HEADTAB=0x6746, HEADREF=0x05EA, HEADER=0x40,
  parent=0x4A02, use=0x55BE, item=0x48C2, icons={'ROD': 0x9D, 'BOOTS': 0x9A}, show=0x6D02, obj=(0x16, 0x5096), sprite={'ROD': (0x1D, 0x7D, 0x1A, 0x20), 'BOOTS': (0x1E, 0x7D, 0x14, 0x50)}, sprites=0x6665,
  gift=0x6B93, usebyte=0x2A, shooter='Pea Shooter'),
 'seasons': dict(sha='8862efcc3656def279e8a710698d8e79248b4cbb', ROD=4, BOOTS=0x0A, SHOOTER=0x13, TREASURE=0xC692, WATER=0, AIR=0xCC78, SPEEDUP=0xCC86, SHOTS=0xCCF1,
  CLEAR=0x49E7, SOUND=0x0C74, LINKDIR=0x2AAA, ANIMLOAD=0x52E2, CHILD=0x532F, ANIMATE=0x4414, KNOCK=0x4A0A, WEAPON=0x165B, ITEMGFX=0x497B, SETANIM=0x49CA,
  VISIBLE=0x1E26, FREEITEM=0x2C3F, COPY=0x045B, SCRIPT=0x0B, OLDSNAKE=0x4B07, HEADTAB=0x66CA, HEADREF=0x05C6, HEADER=0x38,
  parent=0x49A7, use=0x5508, item=0x48AA, icons={'ROD': 0x9F, 'BOOTS': 0xA3}, show=0x6D1F, obj=(0x15, 0x556C), sprite={'ROD': (0x27, 0x60, 0x1E, 0x20), 'BOOTS': (0x3C, 0x61, 0x06, 0x50)}, sprites=0x665A,
  gift=0x6BA9, usebyte=0x46, shooter='Slingshot')}
# ---- texts: {r} red, {b} blue, {w} back to the text colour, {STOP} waits for a button; lines are set here
def texts(shooter):
    a = 'a ' + shooter
    return {
     'T_RINGS': (0x34, 'Hm hmm, okay, nyoro.\nThis word came from afar!{STOP}I brought the {r}Rings{w} over\nfrom {b}Koholint Island{w},{STOP}so go to {b}Kano{w} and have\nher show you, nyoro.'),
     'T_GIFT': (0x34, 'And with them came\nsomething big, nyoro!'),
     'GOT_BOOTS': (0x04, "You got the {r}Pegasus{w}\n{r}Boots{w}!{STOP}Once you've found some\n{r}Zip-Zip Fruit{w}, dash away!"),
     'GOT_ROD': (0x04, 'You got the {r}Magic Rod{w}!{STOP}With {r}Hot-Hot Fruit{w} and\n%s, fire flies!' % a),
     'N_BOOTS': (0x0D, "Pegasus Boots\nOnce you've found some Zip-Zip Fruit, dash away."),
     'N_ROD': (0x0D, 'Magic Rod\nWith Hot-Hot Fruit and %s, it flings fire.' % a)}
def encode(s, w, running):
    """a colour begins on a cell of 8 pixels: the spaces before it are widened, as in the rest of the script"""
    out = b''; pages = s.split('{STOP}')
    for pi, page in enumerate(pages):
        if pi: out += b'\x0C\x18\x01'
        for li, line in enumerate(page.split('\n')):
            if li: out += b'\1'
            assert li < 2, s
            toks = re.findall(r'\{[rbw]\}|[^{]', line); row = []; pen = 0; spaces = []; colour = 0
            i = 0
            while i < len(toks):                     # punctuation keeps the colour of its word
                if toks[i] == '{w}':
                    j = i
                    while j + 1 < len(toks) and toks[j + 1] in '.,!?': toks[j], toks[j + 1] = toks[j + 1], toks[j]; j += 1
                    i = j
                i += 1
            pend = None
            for t in toks:
                if len(t) == 3:
                    row.append(bytes([9, {'r': 1, 'b': 3, 'w': 0}[t[1]]])); pend = True; continue
                c = ord(t); assert 0x20 <= c < 0x7F
                if t == ' ': spaces.append(len(row)); row.append(w[c]); pen += w[c]; continue
                if pend and pen & 7:
                    g = 8 - (pen & 7); n = len(spaces); assert n, line
                    for k, x in enumerate(spaces): row[x] += g // n + (k >= n - g % n)
                    pen += g
                if pend: spaces = []; pend = None
                row.append(bytes([c])); pen += w[c]
            assert running or pen <= 129, (pen, line)
            for x in row:
                if isinstance(x, int):
                    while x > 15: out += b'\x8F'; x -= 15
                    out += b' ' if x == w[0x20] else bytes([0x80 + x])
                else: out += x
    return out + b'\0'
# ---- pictures
def cell(d, o): return [[d[o + 2 * r] >> 7 - c & 1 | (d[o + 2 * r + 1] >> 7 - c & 1) << 1 for c in range(8)] for r in range(16)]
def pack(c): return bytes(b for r in c for b in (sum((v & 1) << 7 - i for i, v in enumerate(r)), sum((v >> 1) << 7 - i for i, v in enumerate(r))))
def pictures(la):
    L = lambda i: cell(la, 0x2C * 0x4000 + 32 * i)
    flip = lambda c: [r[::-1] for r in c]
    d = [a + b for a, b in zip(L(5), L(6))]; n = [[0] * 16 for _ in range(16)]
    for y in range(16):                              # the arc stays, the rod is turned so that its head leads the swing
        for x in range(16):
            if abs(x - y) >= 4: n[y][x] = d[y][x]
    for y in range(8, 14):
        for x in range(y - 2, min(y + 3, 16)): n[y][x] = 3 if abs(x - y) < 2 else 1
    for x in range(12, 16): n[14][x] = 1
    for y in range(10, 16):
        for x in range(10, 16):
            if d[y][x]: n[18 - y][18 - x] = d[y][x]
    swing = [flip(L(4)), flip(L(3)), L(2), [r[:8] for r in n], [r[8:] for r in n]]
    # the red palette has black as colour 1 and cream as 3: red head, cream shaft, as in the swing
    icon = [[(0, 2, 3, 1)[v] if y < 6 else (0, 3, 2, 1)[v] for v in r] for y, r in enumerate(L(70))]
    return b''.join(map(pack, swing)), pack(icon), pack(L(76))
def build(la, src, name):
    G = GAME[name]; assert hashlib.sha1(la).hexdigest() == LADX and hashlib.sha1(src).hexdigest() == G['sha'], 'other ROM than expected'
    d = bytearray(src); touched = []
    def put(b, a, data, old=None):
        o = off(b, a); data = bytes(data)
        if old is not None: assert d[o:o + len(old)] == bytes(old), '%02X:%04X %s' % (b, a, d[o:o + len(old)].hex())
        for x, y in touched: assert o >= y or o + len(data) <= x, 'overlap %02X:%04X' % (b, a)
        touched.append((o, o + len(data))); d[o:o + len(data)] = data
    def free(b):
        x = src[b << 14:(b + 1) << 14]; k = 0x4000
        while x[k - 1] == x[-1]: k -= 1
        return 0x4000 + k + 8 & ~7
    w = src[0x107000:0x107100]                       # letter widths of the English text engine
    swing, rod, boots = pictures(la); T = texts(G['shooter']); sym = {k: v for k, v in G.items() if isinstance(v, int)} | COMMON
    # texts: the groups they belong to get longer tables at the end of bank 40
    tab = 0x40 * 0x4000; u16 = lambda o: src[o] | src[o + 1] << 8
    ptr = [u16(tab + 2 * g) for g in range(100)]; at = 0x3000; assert set(src[tab + at:tab + 0x4000]) == {0xFF}
    data = b''; base = 0x4100
    for g in (0x04, 0x0D, 0x34):
        end = min(p for p in ptr if p > ptr[g]); rows = bytearray(src[tab + ptr[g]:tab + end]); assert len(rows) % 3 == 0
        for k, (tg, s) in T.items():
            if tg != g: continue
            sym[k] = len(rows) // 3; a = base + len(data); rows += bytes([a & 255, a >> 8, 0x60]); data += encode(s, w, g == 0x0D)
        assert len(rows) <= 0x300; put(0x40, 0x4000 + 2 * g, at.to_bytes(2, 'little')); put(0x40, 0x4000 + at, rows); at += len(rows)
    assert not any(src[0x60 * 0x4000:0x61 * 0x4000]) or set(src[0x60 * 0x4000:0x61 * 0x4000]) == {0xFF}
    put(0x60, base, data)
    # code
    code = open(H + '/oracle.s').read(); out = []; on = None
    for l in code.split('\n'):
        m = re.fullmatch(r';#(AGES|SEASONS|END)', l)
        if m: on = None if m[1] == 'END' else m[1]
        elif on in (None, name.upper()): out.append(l)
    code = '\n'.join(out); db = lambda b: ' db ' + ','.join('$%02X' % x for x in b)
    h = off(1, G['HEADTAB']); code = code.replace(' INCTAB', db(src[h:h + 2 * G['HEADER']])).replace(' INCSWING', db(swing))
    for b, s in ((1, 'FREE1'), (3, 'FREE3'), (6, 'FREE6'), (7, 'FREE7'), (G['SCRIPT'], 'FREES')): sym[s] = free(b)
    r = asm(code, sym); L = r.labels
    for b, s, first in ((1, 'FREE1', 'HeaderTab'), (3, 'FREE3', 'LoadRings'), (6, 'FREE6', 'BootsParent'), (7, 'FREE7', 'RodItem'), (G['SCRIPT'], 'FREES', 'Snake'), (0x60, None, 'RodSwing')):
        a = L[first]; body = bytes(r.banks[b]).ljust(0, b'\0')[a - 0x4000:]; assert a + len(body) <= 0x8000, 'bank %02X full' % b
        put(b, a, body)
    word = lambda x: x.to_bytes(2, 'little')
    put(0, G['HEADREF'] + 1, word(L['HeaderTab']), word(G['HEADTAB'])); put(3, 0x4968, word(L['LoadRings']), b'\x8D\x49')
    s = off(G['SCRIPT'], G['OLDSNAKE']); i = src.find(b'\xCB' + src[s - 12 + 0:s], s - 60, s) ; ref = bytes(word(G['OLDSNAKE'])); q = src.find(b'\x00' + ref, s - 20, s); assert q > 0 and src[q - 3] == 0xCB
    put(G['SCRIPT'], (q + 1 & 0x3FFF) | 0x4000, word(L['Snake']), ref)
    for item, parent, use in (('ROD', 'RodParent', 3), ('BOOTS', 'BootsParent', 2)):
        n = G[item]
        put(6, G['parent'] + 2 * n, word(L[parent])); put(6, G['use'] + 2 * n, bytes([use, G['usebyte']]), bytes([0, G['usebyte']]))
        put(0x1C, 0x5BC0 + 32 * (G['icons'][item] - 0x90), rod if item == 'ROD' else boots)
        put(0x3F, G['show'] + 7 * n, bytes([0, G['icons'][item], 2 if item == 'ROD' else 5, 0, 0, 0xFF, sym['N_' + item]]))
        sub, sheet, tile, pal = G['sprite'][item]; put(0x3F, G['sprites'] + 3 * sub, bytes([sheet, tile, pal]), b'\0\0\0')
        b, a = G['obj']; put(b, a + 4 * n, bytes([0x38, 0, sym['GOT_' + item], sub]), b'\0\0\xFF\0')
        put(0x3F, G['gift'] + 3 * n, b'\0\0\x4C')
    put(7, G['item'] + 2 * G['ROD'], word(L['RodItem']), word({'ages': 0x2CE1, 'seasons': 0x2C28}[name]))
    if name == 'seasons':                            # the swing of the Rod of Seasons: Link's pose and no blow of its own
        put(6, 0x5548 + 2 * 4, src[off(6, 0x5548 + 2 * 7):][:2]); put(7, 0x6351 + 4 * 4, src[off(7, 0x6351 + 4 * 7):][:4])
    d[0x14E:0x150] = b'\0\0'; d[0x14E:0x150] = (sum(d) & 0xFFFF).to_bytes(2, 'big'); return bytes(d), L, sym
if __name__ == '__main__':
    la, out = open(sys.argv[1], 'rb').read(), sys.argv[4]
    for name, p in zip(('ages', 'seasons'), sys.argv[2:4]):
        s = open(p, 'rb').read(); d, L, sym = build(la, s, name); open('%s/%s_ex.gbc' % (out, name), 'wb').write(d); 
        import bps; p = bps.make(s, d); assert bps.apply(s, p) == d; open('%s/%s_ex.bps' % (out, name), 'wb').write(p); print(name, hashlib.sha1(d).hexdigest(), 'patch', len(p))
