#!/usr/bin/env python3
"""Build the English Kakuge Yarou disc image.

    python3 tools/kakuge/build.py ORIGINAL.bin OUTPUT.bin [--report]

Reads the original Japanese disc (checked by SHA-1), applies:
  - the English script (script/kakuge/*.json) to SLPS_025.95,
  - the proportional font + renderer (font.py, asm_render.py),
  - 3-line text boxes that break on '\\n',
  - name-entry grid changes (lower-case letters instead of kana),
  - English graphics in GAME.DAT (graphics.py, if present),
and writes a new image with EDC/ECC recomputed. Nothing in the image grows.
"""
import hashlib
import json
import os
import re
import struct
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.dirname(os.path.dirname(HERE))
sys.path.insert(0, HERE)
import asm_render  # noqa: E402
import disc  # noqa: E402
import font  # noqa: E402
import mips  # noqa: E402

SHA1 = '412a7d7058a8685d21fd76871d7ce93a1c71e539'
B = 0x80010000
HDR = 0x800
GROUPS = ['profiles', 'moves', 'voices', 'memcard', 'editor', 'story', 'system']

RENDER = 0x8004767C
MSG = 0x800468B0
SPRINTF = 0x8004B3B0
BOX_W = 252          # usable pixels in a 256-pixel text line (shadow + margin)

# references the walker cannot see (lui in a branch delay slot)
EXTRA_CODE_REFS = {0x80013A74: [0x80042440, 0x800424EC]}

OLD_FONT = (0x80063298, 0x80063598)   # 8x12 caps font, only read by the old renderer

# Strings that are not text for our font, or need control codes.
# Values are the exact bytes to store (without the terminating NUL).
TAB = lambda x: bytes([0x10 + x // 16])   # noqa: E731  pen to x (multiple of 16)
COND = b'\x01'
NORM = b'\x02'
MONO = b'\x03'     # monospaced: 8-px cells, as the original font

# printf formats that are not in the script: their fields sit in fixed 8-px cells
# of one line that the screen shows in pieces (the story editor's value boxes), so
# they are drawn monospaced. address -> (format, cap in the original)
FORMATS = {
    0x800136D8: (b'%2d%2d%4s%2d%2d', 16),        # demo: far BG, near BG, fighter type, 2 numbers
    0x80013AB0: (b'%3d %3d %3d %3d %3d', 20),    # match: BG motion, scroll, mob, CPU, BGM
    0x80069F48: (b'%2d', 4),                     # story number
}


def fw(s):
    """ASCII -> full-width Shift-JIS (for text the BIOS draws)."""
    out = ''
    for c in s:
        if c == ' ':
            out += '　'
        elif '!' <= c <= '~':
            out += chr(ord(c) + 0xFEE0)
        else:
            out += c
    return out.encode('cp932')


def _cancel_ok(ok):
    # Name entry, bottom row: the cursor boxes are at x 168-199 (取消) and
    # 224-255 (決定). Centre the words in those boxes.
    def at(word, x0):
        w = font.text_width(word)
        x = x0 + (32 - w) // 2
        tab = (x // 16) * 16
        sp = x - tab
        n = round(sp / font.advance(' '))
        return TAB(tab) + b' ' * n + word.encode()
    return at('Cancel', 168) + (at('OK', 224) if ok else b'')


OVERRIDES = {
    # "%10s%10s": two short move names in two 80-pixel fields, condensed
    0x800139B4: COND + b'%s' + TAB(80) + b'%s',
    # "　　%10s": one short move name after a 32-pixel indent
    0x800139C0: TAB(32) + COND + b'%s',
    # "未登録　　": empty move slot (also used in the pairs above)
    0x800139A8: b'Unregistered',
    0x80013A50: _cancel_ok(True),
    0x80013A74: _cancel_ok(False),
    # memory card save title, drawn by the BIOS: full-width only, 64 bytes max
    0x80014470: fw('Kakuge Yarou Creator:') + b'%16s',
}
NOT_IN_SCRIPT = {0x800139B4: 12}   # address -> cap, for overrides of non-script strings
OVERRIDES.update({a: MONO + f for a, (f, cap) in FORMATS.items()})


# --------------------------------------------------------------------------
class Exe:
    def __init__(self, data):
        self.d = bytearray(data)

    def o(self, a):
        return a - B + HDR

    def get(self, a, n):
        return bytes(self.d[self.o(a):self.o(a) + n])

    def put(self, a, bs):
        self.d[self.o(a):self.o(a) + len(bs)] = bs

    def w32(self, a):
        return struct.unpack_from('<I', self.d, self.o(a))[0]

    def set32(self, a, v):
        struct.pack_into('<I', self.d, self.o(a), v)

    def words(self):
        return mips.words(bytes(self.d[HDR:]))


# --------------------------------------------------------------------------
def measure(bs):
    """Pixel width of one line of stored bytes, as the renderer draws it.
    Printf fields count as: %16s 128 (8 full-width chars), %10s/%s 80, %d 18."""
    x = 0
    cond = False
    mono = False
    i = 0
    while i < len(bs):
        c = bs[i]
        if c == 0x25:   # '%'
            m = re.match(rb'%(\d*)([sdxc])', bs[i:])
            if m:
                n = int(m.group(1) or 0)
                x += {b's': 128 if n == 16 else 80, b'd': 18, b'x': 18, b'c': 8}[m.group(2)]
                i += len(m.group(0))
                continue
        if c == 3:
            mono = True
        elif c == 1:
            cond = True
        elif c == 2:
            cond = False
        elif 0x10 <= c < 0x20:
            x = (c & 15) * 16
        elif c < 0x20:
            break
        elif c >= 0x80:
            x += 16
            i += 1
        else:
            ch = chr(c)
            x += 8 if mono else (font.cwidth(ch) + 1) if cond else font.advance(ch)
        i += 1
    return x


def wrap(text, limit=BOX_W):
    """Greedy word wrap by pixels; keeps explicit '\\n'."""
    lines = []
    for para in text.split('\n'):
        cur = ''
        for word in para.split(' '):
            t = word if not cur else cur + ' ' + word
            if cur and measure(t.encode()) > limit:
                lines.append(cur)
                cur = word
            else:
                cur = t
        lines.append(cur)
    return lines


# --------------------------------------------------------------------------
def analyse(W):
    """Per-string display context: ('box', None) or ('line', max_px)."""
    def jal_at(k):
        w = W[k]
        if w >> 26 != 3:
            return None
        return ((w & 0x3ffffff) << 2) | 0x80000000

    def a3_near(k):
        for j in (k + 1, k - 1, k - 2, k - 3):
            x = W[j]
            if x >> 26 == 9 and (x >> 16) & 31 == 7 and (x >> 21) & 31 == 0:
                return x & 0xffff
        return None

    def consumer(i):
        """What the first relevant call after instruction i does with a string."""
        for k in range(i, min(len(W), i + 48)):
            t = jal_at(k)
            if t is None:
                continue
            if t == MSG:
                return ('box', None)
            if t == RENDER:
                a3 = a3_near(k)
                return ('line', a3 * 8 if a3 else 256)
            if t == SPRINTF:
                continue
            return None
        return None

    lo, hi = 0x80010000, 0x80016000
    code = mips.find_code_refs(W, lo, hi) + mips.find_code_refs(W, 0x80069E00, 0x8006A100)
    data = mips.find_data_refs(W, lo, hi) + mips.find_data_refs(W, 0x80069E00, 0x8006A100)
    # pointer tables and their consumers
    tabrefs = mips.find_code_refs(W, 0x8005FF00, 0x80063000)
    tables = {}
    for i, t, _ in tabrefs:
        c = consumer(i)
        if c and t not in tables:
            tables[t] = c
    tstarts = sorted(tables)
    return code, data, tables, tstarts, consumer


class Str:
    def __init__(self, group, rec):
        self.group = group
        self.id = rec['id']
        self.addr = int(rec['addr'], 16)
        self.cap = rec['cap']
        self.en = rec['en']
        self.rec = rec
        self.code = []     # instruction addresses whose low half forms the address
        self.data = []     # word addresses holding the pointer
        self.mode = None   # ('box', None) / ('line', px)
        self.bytes = None
        self.new = None


def load_strings():
    out = []
    for g in GROUPS:
        for r in json.load(open(os.path.join(ROOT, 'script', 'kakuge', g + '.json'), encoding='utf-8')):
            out.append(Str(g, r))
    for k, (a, (f, cap)) in enumerate(sorted(FORMATS.items())):
        out.append(Str('format', dict(id=k, addr='%08X' % a, cap=cap, ja=f.decode(), en=f.decode())))
    return out


def split_rows(text, row):
    """Two rows of `row` pixels in one line: row 2 starts with a tab to x = row.
    Falls back to the condensed set when the normal one needs three rows."""
    for pre in (b'', COND):
        lines = []
        cur = ''
        for word in text.split(' '):
            t = word if not cur else cur + ' ' + word
            if cur and measure(pre + t.encode()) > row - 2:
                lines.append(cur)
                cur = word
            else:
                cur = t
        lines.append(cur)
        if len(lines) <= 2 and all(measure(pre + x.encode()) <= row - 2 for x in lines):
            return pre + TAB(row).join(x.encode() for x in lines)
    return None


def prepare(exe, S, problems):
    W = exe.words()
    code, data, tables, tstarts, consumer = analyse(W)
    byaddr = {s.addr: s for s in S}
    for i, t, _ in code:
        if t in byaddr:
            byaddr[t].code.append(B + i * 4)
    for a, pcs in EXTRA_CODE_REFS.items():
        byaddr[a].code += pcs
    # The zero padding after a string can hold other things the game uses: $gp
    # variables (0x80069EA8-0x80069EB7) and empty strings (0x80069EF4, the blank
    # row of the name-entry candidate view). Anything referenced inside a
    # string's padding ends that string's room, and its bytes are left alone.
    targets = sorted({t for _, t, _ in code} | {t for _, t in data})
    for s in S:
        inside = [t for t in targets if s.addr < t < s.addr + s.cap and t not in byaddr]
        if inside:
            if inside[0] <= s.addr + len(s.rec['ja'].encode('cp932')):
                problems.append('reference into the text of %s %d: %#x' % (s.group, s.id, inside[0]))
            s.cap = inside[0] - s.addr
    for i, t in data:
        if t in byaddr:
            byaddr[t].data.append(B + i * 4)
    for s in S:
        modes = []
        for pc in s.code:
            c = consumer((pc - B) // 4)
            if c:
                modes.append(c)
        for wa in s.data:
            base = max([t for t in tstarts if t <= wa] or [0])
            if base and wa - base < 0x40 and base in tables:
                modes.append(tables[base])
        jw = measure(s.rec['ja'].encode('cp932'))
        if s.group == 'story' or '\n' in s.en or ('box', None) in modes or jw > 256:
            s.mode = ('box', None)
        elif s.group == 'profiles' and s.id % 2 == 0:
            # character-select description: drawn as one 256-px line that the
            # screen shows as two 128-px rows, so the second row starts at x 128
            s.mode = ('split', 128)
        elif s.group == 'moves' and s.rec.get('slot') == 10:
            s.mode = ('cond', 78)
        else:
            # the Japanese text proves how much room the field really has
            lims = [m[1] for m in modes if m[0] == 'line' and m[1] >= jw]
            s.mode = ('line', min(lims) if lims else 256)
        # encode
        if s.addr in OVERRIDES:
            s.bytes = OVERRIDES[s.addr]
        elif s.mode[0] == 'box':
            lines = wrap(s.en)
            if len(lines) > 3:
                problems.append('box > 3 lines: %s %d %r' % (s.group, s.id, lines))
            s.bytes = '\n'.join(lines).encode('ascii')
        elif s.mode[0] == 'split':
            s.bytes = split_rows(s.en, s.mode[1])
            if s.bytes is None:
                problems.append('does not fit two rows: %s %d %r' % (s.group, s.id, s.en))
                s.bytes = b''
        else:
            s.bytes = s.en.encode('ascii')
        if s.mode[0] == 'cond':
            w = measure(COND + s.bytes)
            if w > s.mode[1]:
                problems.append('too wide (%d > %d): %s %d %r' % (w, s.mode[1], s.group, s.id, s.en))
        elif s.mode[0] == 'line' and s.addr not in OVERRIDES:
            w = measure(s.bytes)
            if w > s.mode[1]:
                problems.append('too wide (%d > %d): %s %d %r' % (w, s.mode[1], s.group, s.id, s.en))
        if not s.code and not s.data:
            problems.append('no reference: %s %d' % (s.group, s.id))


# --------------------------------------------------------------------------
class Pool:
    """Free byte ranges; first-fit allocation."""
    def __init__(self):
        self.spans = []

    def add(self, a, b):
        if b > a:
            self.spans.append([a, b])

    def merge(self):
        self.spans.sort()
        out = []
        for a, b in self.spans:
            if out and a <= out[-1][1]:
                out[-1][1] = max(out[-1][1], b)
            else:
                out.append([a, b])
        self.spans = out

    def alloc(self, n, lo=0, hi=0xFFFFFFFF, align=1):
        best = None
        for sp in self.spans:
            a = (sp[0] + align - 1) // align * align
            if a >= lo and a + n <= min(sp[1], hi):
                if best is None or sp[1] - sp[0] < best[1] - best[0]:
                    best = sp
        if best is None:
            return None
        a = (best[0] + align - 1) // align * align
        if a > best[0]:
            self.spans.append([best[0], a])
        best[0] = a + n
        return a

    def free(self):
        return sum(b - a for a, b in self.spans)


def movable(s):
    return not s.code   # only data pointers: any address works


def place_text(exe, S, problems):
    main = Pool()
    sysp = Pool()
    for s in S:
        (sysp if s.addr >= 0x80060000 else main).add(s.addr, s.addr + s.cap)
    for a, cap in NOT_IN_SCRIPT.items():
        pass   # stays in place (override is shorter than its cap)
    main.add(*OLD_FONT)
    main.merge()
    sysp.merge()
    # clear every string area first
    for p in (main, sysp):
        for a, b in p.spans:
            exe.put(a, bytes(b - a))
    main_spans = [tuple(x) for x in main.spans]
    main.spans = []
    sysp_spans = [tuple(x) for x in sysp.spans]
    sysp.spans = []
    # 1. code-referenced strings that fit stay where they are
    taken = []
    for s in S:
        if not movable(s) and len(s.bytes) + 1 <= s.cap:
            s.new = s.addr
            taken.append((s.addr, s.addr + len(s.bytes) + 1))
    # free = spans minus taken
    for spans, pool in ((main_spans, main), (sysp_spans, sysp)):
        for a, b in spans:
            cuts = sorted(t for t in taken if a <= t[0] < b)
            cur = a
            for x, y in cuts:
                pool.add(cur, x)
                cur = y
            pool.add(cur, b)
    # 2. font sets (contiguous 1248 bytes each, 4-aligned)
    fonts = {}
    for name in ('n', 'c'):
        a = main.alloc(1248, align=4)
        if a is None:
            problems.append('no room for font set ' + name)
            return None
        fonts[name] = a
    # 3. everything else, largest first
    rest = sorted((s for s in S if s.new is None), key=lambda s: -len(s.bytes))
    for s in rest:
        n = len(s.bytes) + 1
        if s.addr >= 0x80060000:
            a = sysp.alloc(n)
        else:
            a = main.alloc(n, hi=0x80018000)
        if a is None:
            problems.append('no room: %s %d (%d bytes)' % (s.group, s.id, n))
            continue
        s.new = a
    print('free after placing text: main %d, system %d bytes' % (main.free(), sysp.free()))
    return fonts


def lo16(a):
    return a & 0xffff


def hi16(a):
    return ((a + 0x8000) >> 16) & 0xffff


def write_text(exe, S, problems):
    for s in S:
        if s.new is None:
            continue
        exe.put(s.new, s.bytes + b'\0')
        if s.new == s.addr:
            continue
        if hi16(s.new) != hi16(s.addr) and s.code:
            problems.append('hi half changes: %s %d' % (s.group, s.id))
            continue
        for pc in s.code:
            w = exe.w32(pc)
            exe.set32(pc, (w & 0xffff0000) | lo16(s.new))
        for wa in s.data:
            assert exe.w32(wa) == s.addr
            exe.set32(wa, s.new)
    for a, bs in OVERRIDES.items():
        if a in NOT_IN_SCRIPT:
            assert len(bs) + 1 <= NOT_IN_SCRIPT[a]
            exe.put(a, bs + bytes(NOT_IN_SCRIPT[a] - len(bs)))


# --------------------------------------------------------------------------
# Name entry: the kana page becomes a lower-case page.
KANA_GRID = 0x8001592C      # 4 rows x 15, two bytes per cell
VARIANTS = 0x800637BC       # 60 pointers: alternatives offered for a cell
KANJI = 0x800638AC          # 60 x [kana, first, last] kanji candidate ranges


def name_entry(exe, main_alloc, problems):
    rows = ['abcdefghijklmno',
            'pqrstuvwxyz.,!?',
            "0123456789-':;&",
            '               ']
    cells = ''.join(rows)
    assert len(cells) == 60
    exe.put(KANA_GRID, fw(cells))
    empty = None
    # an existing empty variant entry keeps pointing where it did
    for k in range(60):
        p = exe.w32(VARIANTS + 4 * k)
        if exe.get(p, 1) == b'\0':
            empty = p
            break
    assert empty is not None
    for k, ch in enumerate(cells):
        if ch.isalpha():
            data = fw(ch + ch.upper()) + b'\0'
            a = main_alloc(len(data))
            if a is None:
                problems.append('no room for name-entry variants')
                return
            exe.put(a, data)
            exe.set32(VARIANTS + 4 * k, a)
        else:
            exe.set32(VARIANTS + 4 * k, empty)
        # no kanji candidates: first > last
        struct.pack_into('<HH', exe.d, exe.o(KANJI + 6 * k + 2), 0xFFFF, 0)


# --------------------------------------------------------------------------
def build(src, dst, report=False):
    img = open(src, 'rb').read()
    if hashlib.sha1(img).hexdigest() != SHA1:
        sys.exit('not the original Japanese disc (SHA-1 mismatch)')
    D = disc.Disc(img)
    exe = Exe(D.read_file('SLPS_025.95'))
    problems = []
    S = load_strings()
    prepare(exe, S, problems)
    fonts = place_text(exe, S, problems)
    if fonts is None:
        sys.exit('\n'.join(problems))
    write_text(exe, S, problems)
    # font + renderer + text boxes
    exe.put(fonts['n'], font.blob())
    exe.put(fonts['c'], font.blob(True))
    code = asm_render.build(fonts['n'], fonts['c'])
    exe.put(asm_render.ORIG, code + bytes(asm_render.ORIG_END - asm_render.ORIG - len(code)))
    m, st = asm_render.build_boxes()
    exe.put(asm_render.MSG, m + bytes(asm_render.MSG_END - asm_render.MSG - len(m)))
    exe.put(asm_render.STORY, st + bytes(asm_render.STORY_END - asm_render.STORY - len(st)))

    # name entry variants are allocated from what is left of the text pool
    def alloc_small(n, _cache={}):
        if 'pool' not in _cache:
            _cache['pool'] = leftover_pool(S, fonts)
        return _cache['pool'].alloc(n)
    name_entry(exe, alloc_small, problems)

    try:
        import graphics
        graphics.apply(D, exe, problems)
    except ImportError:
        pass
    D.replace_file('SLPS_025.95', bytes(exe.d))
    if report or problems:
        for p in problems:
            print('PROBLEM:', p)
    if problems:
        sys.exit('%d problem(s); image not written' % len(problems))
    open(dst, 'wb').write(D.img)
    print('wrote', dst)
    return S


def leftover_pool(S, fonts):
    """Bytes of the main text area not used by placed strings or fonts."""
    p = Pool()
    for s in S:
        if s.addr < 0x80060000:
            p.add(s.addr, s.addr + s.cap)
    p.add(*OLD_FONT)
    p.merge()
    used = sorted([(s.new, s.new + len(s.bytes) + 1) for s in S if s.new and s.new < 0x80060000]
                  + [(fonts['n'], fonts['n'] + 1248), (fonts['c'], fonts['c'] + 1248)])
    q = Pool()
    for a, b in p.spans:
        cur = a
        for x, y in used:
            if y <= cur or x >= b:
                continue
            q.add(cur, max(cur, x))
            cur = max(cur, y)
        q.add(cur, b)
    return q


if __name__ == '__main__':
    if len(sys.argv) < 3:
        sys.exit(__doc__)
    build(sys.argv[1], sys.argv[2], '--report' in sys.argv)
