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
import scn, scanstr, textenc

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
#   19 00 0b 00 6e PP 18 00 TT TT 19 00   if var 0x6e < PP (else go to TT = end of block)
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


def build(jp, script_dir, report):
    fc = scanstr.font_chars(os.path.join(jp, 'SLPS_017.97'))
    tr = {} if os.environ.get("DW_NOTR") else load_tr(script_dir)
    mh = open(os.path.join(jp, 'SCN/MAPHEAD.SCN'), 'rb').read()
    dg = open(os.path.join(jp, 'SCN/DG.SCN'), 'rb').read()
    new_mh = rebuild(mh, 0, len(mh), fc, tr, report, 'M000')
    assert len(new_mh) <= MAPHEAD_MAX, hex(len(new_mh))
    secs = scn.sections(dg)
    out = bytearray(dg[:secs[0][0]])
    offs = []
    for i, (a, b) in enumerate(secs):
        body = dg[a:b] if i == 0 else rebuild(dg, a, b, fc, tr, report, 'D%03d' % i)
        body = patch_spawns(i, body)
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
