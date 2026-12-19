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
