"""FF3 native engine: the menus' fixed strings drawn at build time (owner, 2026-11-30: "No loads should
be present ANYWHERE for ANY menu"; FF1's menus are instant because its letters are resident tiles, and
FF3's menus keep the small proportional font).

While the build makes the UI's data, every string our generators encode (ui.py, menu.py, shop.py,
soundtest.py, title.py) is recorded; each line of them (split at 0 / 1) is drawn here exactly as
src/uts.s draws it from pen 0 (glyphs pre-shifted, the shadow down-right, U_LINE's cells -> tiles),
and the text after leading icons as well (it starts on a cell of its own). At run time ui.s u_text0,
on a cell boundary with nothing pending, looks the rest of the line up by its codes (src/prx.s in
the index bank: 512 buckets by a 16-bit hash, then the codes compared) and, when found, copies the
finished tiles into the pool (pr_emit in the data bank) instead of drawing them. A line not found
(numbers, names, anything built at run time) is drawn as before. Nothing here is committed: it is
made from the user's ROM (FF3's words) and our own tables at every build."""
import os, sys
import text
import ui

HERE = os.path.dirname(os.path.abspath(__file__))
MODS = {'ui.py', 'menu.py', 'shop.py', 'soundtest.py', 'title.py'}
_rec = set()
_orig = None


def install():
    """record the strings our UI generators encode from now on"""
    global _orig
    if _orig is not None:
        return
    _orig = text.encode

    def enc(s):
        b = _orig(s)
        try:
            f = os.path.basename(sys._getframe(1).f_code.co_filename)
        except Exception:
            f = ''
        if f in MODS:
            _rec.add(bytes(b))
        return b
    text.encode = enc


def keys():
    """the lines (and the text after their leading icons) to look up"""
    out = set()
    for b in _rec:
        for part in b.replace(b'\x01', b'\x00').split(b'\x00'):
            if not part:
                continue
            out.add(part)
            k = 0
            while k < len(part) and 0x50 <= part[k] < 0x80:
                k += 1
            if 0 < k < len(part):
                out.add(part[k:])
    return sorted(out)


def hash16(codes):
    h = 0
    for c in codes:
        h = ((h << 1) | (h >> 15)) & 0xFFFF
        h ^= c
    return h


def render(codes, gly):
    """as ui.s u_text0 + uts.s ut_emit from pen 0: (tiles, pen) or None (icons inside, too long)"""
    pen = 0
    glyphs = []
    for c in codes:
        if c == 0xFF:
            pen += 3
        elif 0x80 <= c <= ui.MENU_LAST:
            w = gly[9 * (c - 0x80)]
            if not w:
                continue
            glyphs.append((c, pen))
            pen += w + 1
            if pen >= 160 - 8:
                return None
        elif 0x50 <= c < 0x80:
            return None                     # (an icon inside: drawn at run time)
        # (codes < $50 and > MENU_LAST: skipped, as u_text0)
    if pen == 0:
        return None
    nc = (pen + 6) // 8
    line = bytearray(8 * (nc + 2))
    for c, p in glyphs:
        rows = gly[9 * (c - 0x80) + 1:9 * (c - 0x80) + 9]
        cell, sh = p >> 3, p & 7
        for r in range(8):
            v = rows[r] << (8 - sh)
            line[8 * cell + r] |= (v >> 8) & 0xFF
            line[8 * (cell + 1) + r] |= v & 0xFF
    tiles = []
    for k in range(nc):
        ink = line[8 * k:8 * k + 8]
        left = line[8 * (k - 1):8 * k] if k else bytes(8)
        t = bytearray(16)
        t[0], t[1] = ink[0], 0xFF
        for r in range(1, 8):
            sh = (ink[r - 1] >> 1) | ((left[r - 1] & 1) << 7)
            t[2 * r] = ink[r]
            t[2 * r + 1] = (ink[r] | (~sh & 0xFF)) & 0xFF
        tiles.append(bytes(t))
    return tiles, pen


def db(data, per=32):
    return ''.join('    db %s\n' % ', '.join(str(v) for v in data[i:i + per]) for i in range(0, len(data), per))


def build(prx_bank, data_banks):
    """the index bank's and the data banks' assembly"""
    gly = ui.glyphs(ui.MENU_LAST)
    emit_src = open(os.path.join(HERE, 'src', 'pre.s')).read()
    entries = []                            # (key, bank, addr)
    banks = [[b, bytearray()] for b in data_banks]
    bi = 0
    base = 0x4200                           # (pr_try at $4000-$41FF in each data bank)
    for k in keys():
        r = render(k, gly)
        if r is None or len(k) > 63:
            continue
        tiles, pen = r
        blob = bytes([len(k)]) + k + bytes([len(tiles), pen]) + b''.join(tiles)
        while bi < len(banks) and base + len(banks[bi][1]) + len(blob) > 0x8000:
            bi += 1
        if bi == len(banks):
            break                           # (out of room: the rest drawn at run time)
        addr = base + len(banks[bi][1])
        banks[bi][1] += blob
        entries.append((k, banks[bi][0], addr, len(tiles)))
    buckets = [[] for _ in range(512)]
    for e in entries:
        buckets[hash16(e[0]) & 511].append(e)
    chain = bytearray()
    ptrs = []
    cbase = 0x4600                          # (prx code at $4400)
    for bk in buckets:
        ptrs.append(cbase + len(chain))
        for k, b, a, nc in bk:
            chain += bytes([b, a & 0xFF, a >> 8])
        chain.append(0)
    assert cbase + len(chain) <= 0x8000, 'prerender index too big'
    tab = bytearray()
    for p in ptrs:
        tab += bytes([p & 0xFF, p >> 8])
    src = 'section bank %d, $4000\nPRX_TAB:\n' % prx_bank + db(tab)
    src += 'section bank %d, $4400\n' % prx_bank + open(os.path.join(HERE, 'src', 'prx.s')).read()
    src += 'section bank %d, $4600\nPRX_CHAIN:\n' % prx_bank + db(chain)
    patches = []
    for n, (b, blob) in enumerate(banks):
        if not blob:
            continue
        s = emit_src.replace('pr_', 'pr%d_' % n)
        src += 'section bank %d, $4000\n' % b + s
        patches.append((b, 0x0200, bytes(blob)))    # (spliced in after assembly: splice())
    used = sum(1 for b, blob in banks if blob)
    print('prerender: %d lines, %d tiles in %d banks, index %d bytes' % (len(entries), sum(e[3] for e in entries), used, len(chain)))
    return src, patches


def splice(rom_banks, patches):
    """the tiles into the assembled banks (as db lines they made the assembly minutes long); the
    room after each bank's pr_try must be empty"""
    for b, off, blob in patches:
        d = rom_banks.setdefault(b, bytearray())
        assert len(d) <= off, 'prerender: bank %d has code past $%04X' % (b, 0x4000 + off)
        d.extend(b'\xff' * (off - len(d)))
        d[off:off + len(blob)] = blob
