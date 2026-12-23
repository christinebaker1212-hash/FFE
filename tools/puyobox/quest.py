"""Puyo Puyo Quest (QUEST/): font, text code, script, item and program strings."""
import struct, re
import cpatch, exetext, exestr, font, questtext as qt
from common import *

FONT = ('roboto-condensed-500', 13, 16, 12)
WIDE = '０１２３４５６７８９／。、（）：'              # first cells of the sheet: half-width originals
SYMBOLS = '～！？♪●・＊□'
WIN_W, WIN_LINES = 216, 4                               # main window: usable pixels and lines
SPACE = 4


def text_glyphs():
    G = font.glyphs(*FONT, metric=True); G['m'] = (9, G['m'][1].crop((0, 0, 9, 16)))      # its last column is empty
    return G


WID = {c: w for c, (w, _) in text_glyphs().items()}; WID[' '] = SPACE; WID['\u3000'] = 6


def width(s, big=1): return sum(WID.get(c, 12) for c in s) * big


def enc(s):
    """English text: two ASCII letters per code, other characters as Shift-JIS"""
    o = b''; run = b''
    def flush():
        nonlocal run, o
        o += run + (b'\1' if len(run) & 1 else b''); run = b''
    for c in s:
        if ord(c) < 128: run += c.encode()
        else: flush(); o += c.encode('cp932')
    flush(); return o


def encode(s):
    return b''.join(qt.cmd(t) if t[0] in '{\n' else enc(t) for t in qt.TOK.findall(s))


def build_font(sheet, exe):
    """new RPG_FNT1 and the tables that go with it"""
    T = font.texture(sheet, 4, 128); old = exe.d[exe.off(0x800b26e4):][:690].decode('cp932')
    old = [exe.d[exe.off(0x800b26e4) + 2 * i:][:2] for i in range(345)]
    rect = lambda i: struct.unpack_from('<4h', exe.d, exe.off(0x80089d98) + 12 * i)
    G = text_glyphs(); cells = []
    for c in WIDE:                                      # wide digits keep their 6-pixel columns, in the new lettering
        d = {'（': '(', '）': ')', '：': ':', '／': '/', '。': '.', '、': ','}.get(c) or chr(ord(c) - 0xfee0); w, im = G[d]
        cells.append((c.encode('cp932'), 6 if d.isdigit() else w, im))
    for c in SYMBOLS:
        i = old.index(bytearray(c.encode('cp932'))); u, v, w, h = rect(i); cells.append((c.encode('cp932'), w, [T[v + y][u:u + w] for y in range(16)]))
    for c, (w, im) in G.items(): cells.append((bytes([ord(c), 0]), w, im))
    R = [[0] * 256 for _ in range(256)]; x = y = 0; codes = b''; rects = b''
    for code, w, im in cells:
        if x + w > 256: x = 0; y += 16
        for r in range(16):
            if isinstance(im, list): R[y + r][x:x + w] = im[r]
            else:
                q = [round(v / 17) for v in im.crop((0, r, im.width, r + 1)).tobytes()][:w]; R[y + r][x:x + len(q)] = q
        codes += code; rects += struct.pack('<6h', x, y, w, 16, 0, 0); x += w
    n = len(codes) // 2; assert n <= 345
    exe.put(0x800b26e4, codes + b'\xff\xff' * (345 - n)); exe.put(0x80089d98, rects)
    return font.pack_texture(R, 4)


def patch_exe(x, refs):
    # every glyph at its own width: scale = character width / 12
    x.poke(0x8002bc24, 0x2403000c, 0x94e30004)          # li v1,12        (was lhu v1,4(a3): width of the cell)
    x.poke(0x8002bc28, 0, 0x14400006)                   # nop             (was bnez v0: half width for the first cells)
    old = x.divert(0x8002ba40, 0)
    s = x.compile(patch_src('quest.c'), {'win': 0x800ef608, 'putc_orig': old})
    x.put(0x8002ba40, struct.pack('<I', 0x08000000 | s['qputc'] >> 2 & 0x3ffffff))
    x.poke(0x800b2998 + 4 * 0x1f, s['goto_text'], 0x8003dddc)
    return s


TERM = re.compile(r'\{(00|1A):[0-9a-f]*\}$')


def put_messages(data, rows, base, limit):
    F = Fit(data, base, limit); todo = []; done = 0
    for r in rows:
        if not r['en']: continue
        o = int(r['id'].split(':')[1], 16); ja = qt.encode_ja(r['ja']); assert data[o:o + len(ja)] == ja, r['id']
        t = TERM.search(r['ja']); n = 6 if t else 2      # the terminator stays where it is: the script goes on behind it
        en = r['en']
        if t: assert en.endswith(t.group()), r['id']; en = en[:-len(t.group())]
        e = encode(en); room = len(ja) - n; end = base + o + room
        if len(e) <= room:
            j = b'' if len(e) == room else (b'\x1f\xff' + struct.pack('<I', end) if room - len(e) >= 6 else b'\x01\0' * ((room - len(e)) // 2))
            F.d[o:o + len(e) + len(j)] = e + j; F.gap(o + len(e) + len(j), room - len(e) - len(j))
        else: assert room >= 6, r['id']; todo.append((o, room, e, end)); 
        done += 1
    for o, room, e, end in todo: F.gap(o + 6, room - 6)
    F.join()
    for o, room, e, end in sorted(todo, key=lambda t: -len(t[2])): F.d[o:o + 6] = b'\x1f\xff' + struct.pack('<I', F.add(e + b'\x1f\xff' + struct.pack('<I', end)))
    return bytes(F.d), done


SEQ_BASE = 0x80199a70
N = 'SUKE TOWN00 TOWN10 TOWN20 TOWN30 HASI MORI KAWA TOU MITI ISEKI SHEZ'.split()


def put_items(d, rows, base=qt.ITEM_BASE, limit=0x6000):
    F = Fit(d, base, limit); R = {r['id']: r['en'] for r in rows}; todo = []; old = {}
    for i, k, q, s in qt.items(d):
        o = struct.unpack_from('<I', d, 4 * i)[0] - base + (12 if k == 'name' else 16)
        if q not in old:
            old[q] = 0; n = len(s.encode('cp932')) + 1 if k == 'name' else len(qt.encode_ja(s)); F.d[q:q + n] = bytes(n); F.gap(q, n)
        en = R['ITEM:%03d:%s' % (i, k)]; todo.append((o, enc(en) + b'\0' if k == 'name' else encode(en)))
    seen = {}; F.join()
    stat = encode('\nATK')                                # the numbers line: one copy for all items that share it
    for t in sorted({e[e.index(stat):] for _, e in todo if stat in e}, key=len): seen[t] = F.add(t)
    for o, e in sorted(todo, key=lambda t: -len(t[1])):
        if stat in e: k = e.index(stat); e = e[:k] + b'\x1f\xff' + struct.pack('<I', seen[e[k:]])
        if e not in seen: seen[e] = F.add(e)
        struct.pack_into('<I', F.d, o, seen[e])
    return bytes(F.d)


def put_exe_messages(x, rows):
    """window text inside the program: in place, or continued in free space"""
    for r in rows:
        va = int(r['id'][4:], 16); ja = qt.encode_ja(r['ja']); o = x.off(va); assert x.d[o:o + len(ja)] == ja, r['id']
        if not r['en']: continue
        t = TERM.search(r['ja']); n = 6 if t else 2; en = TERM.sub('', r['en']) if t else r['en']; e = encode(en); room = len(ja) - n; end = va + room
        if len(e) <= room:
            j = b'' if len(e) == room else (b'\x1f\xff' + struct.pack('<I', end) if room - len(e) >= 6 else b'\x01\0' * ((room - len(e)) // 2)); x.put(va, e + j)
        else:
            e += b'\x1f\xff' + struct.pack('<I', end); a = x.alloc(len(e)); x.put(a, e); x.put(va, b'\x1f\xff' + struct.pack('<I', a))


def build(D):
    exe0 = D.get('QUEST/QUEST.EXE'); refs = exetext.Refs(exe0); x = cpatch.Exe(exe0, 'QUEST'); info = {}
    G = Archive('QUEST/RPG_GRP.VDD', D.get('QUEST/RPG_GRP.VDD')); Q = Archive('QUEST/RPG_SEQ.VDD', D.get('QUEST/RPG_SEQ.VDD'))
    # two uses of the object particle: "Arle used the X!!" and "Arle gave up on the X."
    dot = x.alloc(4); x.put(dot, b'.\0\0\0')
    x.put(0x80061900, struct.pack('<H', dot + 0x8000 >> 16)); x.put(0x80061908, struct.pack('<H', dot & 0xffff))
    refs.pairs[0x800be1f0] = [p for p in refs.pairs[0x800be1f0] if p[1] != 0x80061908]
    info['moved strings'] = exestr.put(x, refs, rows('exe_quest'), enc)
    G.set('RPG_FNT1', build_font(G.get('RPG_FNT1'), x)); patch_exe(x, refs); put_exe_messages(x, rows('quest_exe'))
    for i, n in enumerate(N, 1):
        d, k = put_messages(Q.get(i), rows('quest_' + n.lower()), SEQ_BASE, 0x8000); Q.set(i, d); info[n] = (k, len(d))
    Q.set('ITEM_DAT', put_items(Q.get('ITEM_DAT'), rows('quest_items'))); info['items'] = len(Q.get('ITEM_DAT'))
    out = {A.name: A.finish(x.d) for A in (G, Q)}; out['QUEST/QUEST.EXE'] = bytes(x.d); info['code left'] = x.left()
    return out, info


if __name__ == '__main__':
    import sys
    D = disc.Disc(sys.argv[1]); out, info = build(D); print(info); print(D.write(sys.argv[2], out))
