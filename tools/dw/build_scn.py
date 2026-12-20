"""Rebuild MAPHEAD.SCN and DG.SCN with English messages.

Each translated message keeps its op (1a 00) in place; the message bytes become
the redirect  16 00 lo hi rlo rhi  (signed offsets from the 0x16 byte: the English
text, and where the script continues = the original message end). English text is packed into the space
the Japanese messages free up, and into an appendix after the section when needed.
Extra pages ({PAGE}) are chained: the return of page n points at a new
1a 00 16 00 ... op in free space that shows page n+1 and returns to the original end.
"""
import os, sys, json, glob, struct
sys.path.insert(0, os.path.dirname(__file__))
import scn, scanstr, textenc, jiji, poop

SEC_MAX = 0x3000          # enlarged section buffer (see engine.patch_script_buffers)
MAPHEAD_MAX = 0x6800
LIMIT = 252               # dialogue window text width in pixels
MAXLINES = 4              # speaker line + 3 text lines


def load_tr(script_dir):
    tr = {}
    for p in sorted(glob.glob(os.path.join(script_dir, 'scn', '*.json'))):
        for r in json.load(open(p)):
            if r.get('en'):
                tr[r['ja']] = r['en']
    return tr


class Space:
    def __init__(self, data):
        self.data = data
        self.free = []

    def add(self, a, b):
        a = (a + 1) & ~1
        if b - a >= 2:
            self.free.append([a, b])

    def alloc(self, n, prefer=None):
        n = (n + 1) & ~1
        if prefer is not None:
            for f in self.free:
                if f[0] == prefer and f[1] - f[0] >= n:
                    a = f[0]; f[0] += n; return a
        best = None
        for f in self.free:
            if f[1] - f[0] >= n and (best is None or f[1] - f[0] < best[1] - best[0]):
                best = f
        if best:
            a = best[0]; best[0] += n; return a
        a = len(self.data)
        self.data += b'\x00' * n
        return a


def pages_of(en):
    return [p.strip('\n') for p in en.split('{PAGE}')]


def rebuild(data, a, b, fc, tr, report, tag):
    """Return new bytes for section data[a:b]."""
    sec = bytearray(data[a:b])
    items = []
    for s, e, toks in scn.find_blocks(sec, fc, 0, len(sec)):
        ja = scn.tok_text(toks)
        en = tr.get(ja)
        if not en:
            continue
        pages = []
        for pg in pages_of(en):
            txt = textenc.wrap(pg, LIMIT)
            for pr in textenc.check_lines(txt, LIMIT):
                report.append('%s:%04x %s' % (tag, s, pr))
            nl = txt.count('\n') + 1
            if nl > max(MAXLINES, ja.count('\n') + 1):
                report.append('%s:%04x %d lines (window holds %d): %r' % (tag, s, nl, MAXLINES, txt))
            pages.append(textenc.encode_msg(txt))
        items.append((s, e, pages))
    sp = Space(sec)
    for s, e, pages in items:
        sec[s + 2:e] = b'\x00' * (e - s - 2)
        sp.add(s + 8, e)
    for s, e, pages in items:
        # first page text, preferably right after its own stub
        pos = [sp.alloc(len(pages[0]), prefer=(s + 8 + 1) & ~1)]
        ops = [s]
        for pg in pages[1:]:
            op = sp.alloc(8 + len(pg))
            ops.append(op); pos.append(op + 8)
        for i, pg in enumerate(pages):
            sec[pos[i]:pos[i] + len(pg)] = pg
            ret = ops[i + 1] if i + 1 < len(pages) else e
            here = ops[i] + 2                 # the 0x16 byte
            sec[ops[i]:ops[i] + 8] = struct.pack('<BBBBhh', 0x1a, 0, 0x16, 0, pos[i] - here, ret - here)
    return bytes(sp.data)


# ---- item spawns for the evolution items of the unused Digimon ----
# A field spawn block is
#   24 00 6e 63               var 0x6e = random 0..99
#   19 00 0b 00 6e PP 18 00 TT TT 19 00   if var 0x6e <= PP (else go to TT = end of block)
#   74 II XX 00 ZZ 00         put item II on tile (XX, ZZ)
# Freezeland FRZL14 (section 121) and Dino Region KODA07 (section 79) have a Wise Herb Berry
# spawn at 0 %: those become Noble Mane (Panjyamon) and Giga Hand (Gigadramon). Tropica
# Jungle TROP01 (section 12) gets a Metal Banana (MetalEtemon) block after its Orange Banana.
SPAWN_PCT = int(os.environ.get("DW_SPAWN_PCT", 5))   # (tests: 100)
def spawn_block(item, x, z, pct, at, base):
    """22 bytes placed at section offset `at`; script offsets count from `base` (the second
    copy of a map script is a duplicate whose offsets count from its own start)."""
    return struct.pack('<4B', 0x24, 0, 0x6e, 0x63) + bytes((0x19, 0, 0x0b, 0, 0x6e, pct, 0x18, 0)) + \
        struct.pack('<H', at + 22 - base) + bytes((0x19, 0, 0x74, item, x, 0, z, 0))


SPAWN_EDIT = {      # section: [(block offset, (item, x, z) expected, new item)]
    121: [(0x2a, (0x3b, 60, 53), 0x7e), (0x7a0, (0x3b, 60, 53), 0x7e)],
    79: [(0x10, (0x3b, 60, 53), 0x7d)],
}
SPAWN_ADD = {       # section: [(offset of the block to extend, (item, x, z) expected, new item, x, z)]
    12: [(0x6a, (0x37, 21, 57), 0x7f, 23, 61), (0x42e, (0x37, 21, 57), 0x7f, 23, 61)],
}


def patch_spawns(i, body):
    body = bytearray(body)
    def base_of(at):
        return at + 22 - struct.unpack_from('<H', body, at + 12)[0]
    for at, (it, x, z), new in SPAWN_EDIT.get(i, ()):
        base = base_of(at)
        old = spawn_block(it, x, z, 0, at, base)
        assert body[at:at + 22] == old, (i, hex(at), body[at:at + 22].hex())
        body[at:at + 22] = spawn_block(new, x, z, SPAWN_PCT, at, base)
    for at, (it, x, z), new, nx, nz in SPAWN_ADD.get(i, ()):
        base = base_of(at)
        old = bytes(body[at:at + 22])
        assert old == spawn_block(it, x, z, old[9], at, base), (i, hex(at), old.hex())
        e = (len(body) + 1) & ~1
        code = old + spawn_block(new, nx, nz, SPAWN_PCT, e + 22, base) + struct.pack('<BBH', 0x16, 0, at + 22 - base)
        code = spawn_block(it, x, z, old[9], e, base) + code[22:]
        body[len(body):] = bytes(e - len(body)) + code
        body[at:at + 4] = struct.pack('<BBH', 0x16, 0, e - base)         # goto the extended copy
    return bytes(body)


# ---- Grade R (cup 5) results in the Coliseum result room (section 212) ----
# The result script starts (tag 0x33, offset 0x0e) with
#   1d 00 25 00                              clear flag 0x25 (entered)
#   19 00 08 00 ff 03 18 00 22 00 19 00 16 00 ce 00   wins == 3 -> winners' chain by cup
#   19 00 08 00 ff 02 18 00 32 00 19 00 16 00 4c 10   wins == 2 -> runners-up chain by cup
#   ...participation prize
# and neither chain has cup 5. Grade R reports 2 wins for the title, 1 for runner-up (the
# STD patch), so the script gets a branch for cup 5 first: winner 10000 Bits and, picked at
# random as Grade S does, one of the evolution items of the restored Digimon (Giga Hand,
# Noble Mane, Metal Banana), then Grade A's Tamer Level chance (19 %) and the medal check
# (section 221 tag 0x33) like every winner; runner-up 3000 Bits and a Revive Floppy (Grade
# A's runner-up prize). Section 212 holds a truncated second copy at 0x1d98 that is never run.
ROYAL_SEC = 212
ROYAL_LIVE = 0x1d98            # end of the live script; the dead partial copy after it is dropped
ROYAL_TEXT = {'full': 0xa0, 'tl': 0x2dc, 'win': 0x436, 'ru': 0x123a}   # JP blocks used as models
ROYAL_ITEMS = ((0x7d, 'Giga Hand'), (0x7e, 'Noble Mane'), (0x7f, 'Metal Banana'))


def royal_texts(jp_sec, fc, tr):
    out = {}
    blocks = {p: (p, e, t) for p, e, t in scn.find_blocks(jp_sec, fc)}
    for k, at in ROYAL_TEXT.items():
        p, e, t = blocks[at]
        en = tr.get(scn.tok_text(t))
        out[k] = textenc.encode_msg(en) if en else bytes(jp_sec[p + 2:e])
        if k == 'win':
            assert en is None or 'Metal Parts' in en and '10000' in en, en
            for it, name in ROYAL_ITEMS:
                out[(k, it)] = textenc.encode_msg(en.replace('Metal Parts', name)) if en else out[k]
        if k == 'ru':
            assert en is None or 'Revive Floppy' in en and '3000' in en, en
    return out


def royal_script(at, tx):
    """Script bytes for section offset `at` (copy 1: offsets count from 0)."""
    B = bytes.fromhex
    full = [B('19 00 00 00 00 00 18 00'), None, B('19 00 1b 05'), ('T', tx['full']), B('1c 00 03 00 64 00 64 0d')]
    def prize(money, it, text, after):
        p = [B('2a 00') + struct.pack('<I', money), B('1b ff'), ('T', text), bytes((0x28, 0, it, 1))]
        f = list(full); f[1] = ('G', after)
        return p + f + [bytes((0x28, 0, it, 1))]
    code = [B('1d 00 25 00'),
            B('19 00 08 00 03 05 18 00'), ('G', 'back'), B('19 00'),
            B('19 00 08 00 ff 02 18 00'), ('G', 'ru'), B('19 00'),
            B('24 00 6e 02')]
    for n, (it, name) in enumerate(ROYAL_ITEMS):
        if n:
            code += [('L', 'w%d' % n)]
        if n < len(ROYAL_ITEMS) - 1:
            code += [B('19 00 08 00 6e') + bytes((n,)) + B('18 00'), ('G', 'w%d' % (n + 1)), B('19 00')]
        code += prize(10000, it, tx[('win', it)], 'p%d' % n) + [('L', 'p%d' % n)]
        if n < len(ROYAL_ITEMS) - 1:
            code += [B('16 00'), ('G', 'tl')]
    code += [('L', 'tl'), B('24 00 6e 63'),
             B('19 00 20 00 15 01 0a 00 18 00'), ('G', 'end'), B('19 00'),
             B('19 00 0b 00 6e 13 18 00'), ('G', 'end'), B('19 00'),
             B('35 15 01 00 1b ff'), ('T', tx['tl']),
             ('L', 'end'), B('17 00 dd 00 33 00'),
             ('L', 'ru'), B('19 00 08 00 ff 01 18 00'), ('G', 'back'), B('19 00')]
    code += prize(3000, 0x0b, tx['ru'], 'rend') + [('L', 'rend'), B('fe 00'),
             ('L', 'back'), B('16 00 12 00')]
    # layout: code, then the texts (a text op is 1a 00 16 00 <text - here> <next op - here>)
    def size(x):
        return len(x) if isinstance(x, bytes) else {'G': 2, 'L': 0, 'T': 8}[x[0]]
    labels, pos = {}, at
    for x in code:
        if isinstance(x, tuple) and x[0] == 'L':
            labels[x[1]] = pos
        pos += size(x)
    out, texts, tpos = bytearray(), bytearray(), pos
    for x in code:
        here = at + len(out)
        if isinstance(x, bytes):
            out += x
        elif x[0] == 'G':
            out += struct.pack('<H', labels[x[1]])
        elif x[0] == 'T':
            t = x[1] + bytes(len(x[1]) & 1)
            k = texts.find(t)
            if k < 0 or k & 1:
                k = len(texts); texts += t
            out += struct.pack('<BBBBhh', 0x1a, 0, 0x16, 0, tpos + k - (here + 2), 6)
    assert at + len(out) == pos
    return bytes(out + texts)


def patch_royal(body, jp_sec, fc, tr):
    body = bytearray(body)
    assert body[0x0e:0x12] == bytes.fromhex('1d 00 25 00'), body[0x0e:0x12].hex()
    e = (len(body) + 1) & ~1
    body[len(body):] = bytes(e - len(body)) + royal_script(e, royal_texts(jp_sec, fc, tr))
    body[0x0e:0x12] = struct.pack('<BBH', 0x16, 0, e)
    return bytes(body)


def build(jp, script_dir, report):
    fc = scanstr.font_chars(os.path.join(jp, 'SLPS_017.97'))
    tr = {} if os.environ.get("DW_NOTR") else load_tr(script_dir)
    mh = open(os.path.join(jp, 'SCN/MAPHEAD.SCN'), 'rb').read()
    dg = open(os.path.join(jp, 'SCN/DG.SCN'), 'rb').read()
    new_mh = rebuild(mh, 0, len(mh), fc, tr, report, 'M000')
    assert len(new_mh) <= MAPHEAD_MAX, hex(len(new_mh))
    secs = scn.sections(dg)
    poop._blocks.clear()
    out = bytearray(dg[:secs[0][0]])
    offs = []
    for i, (a, b) in enumerate(secs):
        if i == ROYAL_SEC:
            assert dg[a + ROYAL_LIVE:a + ROYAL_LIVE + 12] == dg[a:a + 12], 'section 212 layout'
            b = a + ROYAL_LIVE
        body = dg[a:b] if i == 0 else rebuild(dg, a, b, fc, tr, report, 'D%03d' % i)
        body = patch_spawns(i, body)
        if i == ROYAL_SEC:
            body = patch_royal(body, dg[a:b], fc, tr)
        if i == jiji.SEC:
            body = jiji.patch_section(body, report)
        body = poop.patch_section(i, body, report)
        body = body + b'\x00' * (-len(body) % 0x800)
        if i:
            assert len(body) <= SEC_MAX, (i, hex(len(body)))
        offs.append(len(out)); out += body
    offs.append(len(out))
    struct.pack_into('<%dI' % len(offs), out, 0, *offs)
    return new_mh, bytes(out)


if __name__ == '__main__':
    rep = []
    mh, dg = build(sys.argv[1], sys.argv[2], rep)
    print('\n'.join(rep)); print(len(mh), len(dg))
