"""FF3 native engine: build-time data for the boot screens (prophecy, load menu, name entry).

From the user's English ROM: the prophecy narration (t8000 entries 0 and 1, centred at 28 columns on
the NES), unwrapped and laid out again as GB pages (centred lines of up to 18 columns, a page ending
at a sentence: the owner's pleasant-reading rule); the name entry's letter grid (t8200 $21: ten
letters a row); "New Game" (t8200 $22)."""
import os, re
import text

PRO_W = 18
PRO_LINES = 8


def prophecy_pages(rom):
    """[[line, ...] per page] (centred with leading blanks)"""
    pages = []
    for tid in (0, 1):
        t = text.decode(text.raw_string(rom, 't8000', tid))
        body = ' '.join(l.strip() for l in t.split('\n') if l.strip())
        for pg in text.pages([body], PRO_W, PRO_LINES):
            pages.append([' ' * ((PRO_W - text.vlen(l)) // 2) + l for l in pg])
    return pages


def grid(rom):
    """80 font codes (8 rows of 10)"""
    s = text.raw_string(rom, 't8200', 0x21)
    cells = []; k = 0
    while k < len(s):
        c = s[k]; k += 1
        if c == 0x17:
            k += 1
            cells.append(s[k] if k < len(s) else 0xFF); k += 1
    cells = (cells + [0xFF] * 80)[:80]
    return bytes(cells)


FF3_HEROES = ('Luneth', 'Arc', 'Refia', 'Ingus')
FF1_EXTRAS = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'gbn', 'src', 'extras.s')


def preset_groups():
    """the four members' preset names (owner, 2026-11-28): FF1's six job lists (tools/gbn/src/
    extras.s np_0-np_5, read here, not copied), lists 0-3 for members 1-4, the names of lists 4-5
    dealt out evenly over the four; FF3's Luneth / Arc / Refia / Ingus first in members 1-4's"""
    src = open(FF1_EXTRAS).read()
    lists = []
    for k in range(6):
        m = re.search(r'^np_%d:\s+db (\d+)\n((?:\s+db [\d, ]+\n)+)' % k, src, re.M)
        assert m, 'FF1 preset list %d not found' % k
        rows = [bytes(int(v) for v in l.split('db')[1].split(',')) for l in m.group(2).strip().split('\n')]
        assert len(rows) == int(m.group(1))
        lists.append([r.decode('ascii').rstrip() for r in rows])
    seen = set(FF3_HEROES)
    def new(names):
        out = [n for n in names if n not in seen]
        seen.update(out)
        return out
    groups = [[h] + new(lists[k]) for k, h in enumerate(FF3_HEROES)]
    for i, n in enumerate(new(lists[4] + lists[5])):     # (each name once: FF3 refuses a name twice)
        groups[i % 4].append(n)
    return groups


def code_data(rom):
    """(the old load menu and name entry's data: gone with them - the title is ttl.s, the name entry nme.s)"""
    return ''


def pro_data(rom):
    """the prophecy pages (TL_PRO .. TL_PRO_END; bank CODE10, copied to WRAM by tl_prophecy)"""
    pro = bytearray()
    for pg in prophecy_pages(rom):
        pro += text.encode('\n'.join(pg)) + b'\x0B'
    pro[-1] = 0
    return 'TL_PRO:\n' + ''.join('    db %s\n' % ', '.join(str(v) for v in pro[k:k + 16])
                                  for k in range(0, len(pro), 16)) + 'TL_PRO_END:\n'


def presets():
    """TL_PN: four pointers, each list: the count, then 6 codes a name ($FF after it)"""
    out = 'TL_PN: dw TL_PN0, TL_PN1, TL_PN2, TL_PN3\n'
    for k, g in enumerate(preset_groups()):
        b = bytearray([len(g)])
        for n in g:
            e = text.encode(n)
            assert len(e) <= 6, n
            b += e + b'\xFF' * (6 - len(e))
        out += 'TL_PN%d:\n' % k + ''.join('    db %s\n' % ', '.join(str(v) for v in b[i:i + 16])
                                          for i in range(0, len(b), 16))
    return out


def ne_data(rom):
    """the rebuilt name entry's letters and hints (nme.s, bank CODE13)"""
    def db(label, data):
        return '%s:\n' % label + ''.join('    db %s\n' % ', '.join(str(v) for v in data[k:k + 16])
                                         for k in range(0, len(data), 16))
    tail = '0123456789' + ".,'-!?&/:"
    return (db('TL_G0N', text.encode('ABCDEFGHIJKLMNOPQRSTUVWXYZ' + tail)) +
            db('TL_G1N', text.encode('abcdefghijklmnopqrstuvwxyz' + tail)) +
            db('TL_H0N', text.encode('SELECT: abc') + b'\0') + db('TL_H1N', text.encode('SELECT: ABC') + b'\0') +
            db('TL_H2N', text.encode('B: Delete   START: OK') + b'\0'))


# ---- the title screen (docs/gb-title-screen.md, owner 2026-12-02): the Final Fantasy I-II cartridge's art
# (tools/gbtitle) laid out for FINAL FANTASY III in the menus' small letters; ttl.s shows it. Bank TTL_BANK
# from $4000, every part 16-byte aligned for the general-purpose DMA (VRAM bank 1 tiles from TT_T0, the map
# cells' attribute $08: bank 1, palette 0; FINAL's sprites in VRAM bank 0 tiles 0-39)
TT_T0 = 0x48                    # (VRAM bank 1: ids $18-$47 are the menus' icons, frames and hand)
TT_EY = 112                     # "Extras", alone on the menu rows (owner: one down past the last choice)


def _gbtitle():
    import importlib.util
    p = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'gbtitle', 'title.py')
    sp = importlib.util.spec_from_file_location('gbtitle_title', p)
    m = importlib.util.module_from_spec(sp)
    sp.loader.exec_module(m)
    return m


def tt_glyph(ch):
    """a letter in the menus' small font (ui.py): 8 rows (bit 7 left), the advance (ui.width's)"""
    import ui
    if ch == ' ':
        return [0] * 8, 3
    cols = ui.glyph_cols(ch)
    assert cols, 'no glyph for %r' % ch
    g = [0] * 8
    for x, c in enumerate(cols):
        for y in range(8):
            if c[y]:
                g[y] |= 0x80 >> x
    return g, len(cols) + 1


def title_bank(rgb555):
    """-> (bank bytes, {constant: value})"""
    T = _gbtitle()
    import numpy as np
    d = T.compose('III', tt_glyph)
    tiles = [d['tiles'][16 * i:16 * i + 16] for i in range(len(d['tiles']) // 16)]
    index = {t: i for i, t in enumerate(tiles)}
    def tid(t):
        if t not in index:
            index[t] = len(tiles)
            tiles.append(t)
        return index[t]
    (mx, ny), (_, cy) = d['menu_xy']
    # "Extras" alone, centred between the two words' rows, at their x
    ex_c, _ = T.text_px('Extras', tt_glyph, 3)
    band = np.full((24, 160), 2, np.uint8)
    m = ex_c >= 0
    band[TT_EY - ny:TT_EY - ny + 8, mx:][m[:, :160 - mx]] = ex_c[:, :160 - mx][m[:, :160 - mx]]
    ext_rows = bytearray(60)
    for r in range(3):
        for c in range(20):
            ext_rows[20 * r + c] = tid(T.tile_of(band[8 * r:8 * r + 8, 8 * c:8 * c + 8]))
    n = len(tiles)
    assert TT_T0 + n <= 256, 'title tiles: %d' % n
    tm, rows = d['title_map'], d['rows']
    blank = tid(T.tile_of(np.full((8, 8), 2)))
    assert blank == 0
    def m32(cells20, r0, r1):                                # rows r0..r1-1 of a 20-wide map, 32 a row
        out = bytearray()
        for r in range(r0, r1):
            out += bytes(TT_T0 + c for c in cells20[20 * (r - r0):20 * (r - r0) + 20]) + bytes([TT_T0]) * 12
        return out
    def keep(rr):                                            # the title map with only the rows in rr
        out = bytearray(20 * 18)
        for r in range(18):
            if r in rr:
                out[20 * r:20 * r + 20] = tm[20 * r:20 * r + 20]
        return out
    fr, fn, ul, cp, mn = (rows[k] for k in ('final', 'fantasy', 'underline', 'copyright', 'menu'))
    assert mn == (13, 16) and ul[0] == 12 and cp[0] == 17, rows
    map0 = keep(range(*fn))
    mapf = keep(set(range(*fr)) | set(range(*fn)) | {ul[0], cp[0]})
    grey = bytearray(tm[20 * mn[0]:20 * mn[1]])
    cr = cy // 8 - mn[0]
    grey[20 * cr:20 * cr + 20] = d['cont_grey']
    blob = bytearray()
    cons = {}
    def add(name, data):
        while len(blob) % 16:
            blob.append(0)
        cons[name] = 0x4000 + len(blob)
        blob.extend(data)
    add('TT_TILES', b''.join(tiles))
    add('TT_LOGO', m32(d['logo_map'], 0, 18))
    add('TT_MAP0', m32(map0, 0, 18))
    add('TT_MAPF', m32(mapf, 0, 18))
    add('TT_FIN', m32(tm[20 * fr[0]:20 * fr[1]], *fr))
    uls = bytearray()
    urow = tm[20 * ul[0]:20 * ul[0] + 20]
    for k in range(1, 21):                                   # the underline, a cell more each frame
        uls += m32(bytes(urow[:k]) + bytes(20 - k), 0, 1)
    add('TT_ULS', uls)
    add('TT_CP', m32(tm[20 * cp[0]:20 * cp[0] + 20], 0, 1))
    add('TT_MN', m32(tm[20 * mn[0]:20 * mn[1]], *mn) + m32(grey, *mn) + m32(ext_rows, *mn))
    add('TT_ATR', bytes([0x08]) * 576)
    add('TT_WIN', bytes([TT_T0]) * 576)
    fin = T.art('final')                                     # FINAL as 40 sprites of 8 x 8 (8 x 5)
    spr = np.zeros((40, 64), np.uint8)
    spr[:, :fin.shape[1]] = np.where(fin == 1, 3, 0)
    add('TT_SPR', b''.join(T.tile_of(spr[8 * r:8 * r + 8, 8 * c:8 * c + 8]) for r in range(5) for c in range(8)))
    # colours: index 0 grey, 1 red, 2 blue, 3 white as FF3's NES colours $00, $16, $02, $30 (the blue the
    # prophecy's screen uses: one blue from the SquareSoft screen to the title)
    base = [rgb555(c) for c in (0x00, 0x16, 0x02, 0x30)]
    spr_pal = [base[2], base[0], base[1], base[3]]           # (sprites: only colour 3, white)
    sp = lambda v: (v & 31, (v >> 5) & 31, v >> 10)
    jn = lambda r, g, b: r | g << 5 | b << 10
    w16 = lambda vs: b''.join(bytes([v & 255, v >> 8]) for v in vs)
    def dark(v, l):
        return jn(*(x * (4 - l) // 4 for x in sp(v)))
    def toblue(v, l):
        return jn(*(x + (y - x) * l // 4 for x, y in zip(sp(v), sp(base[2]))))
    add('TT_PAL', b''.join(w16([dark(v, l) for v in base]) + w16([dark(v, l) for v in spr_pal]) for l in range(5)))
    add('TT_PALB', b''.join(w16([toblue(v, l) for v in base]) for l in range(5)))
    N = 64                                                   # the slide: 64 frames, eased out
    fx, fy = d['spr_xy']
    fanx = d['fantasy_x']
    fw = T.fantasy_line('III').shape[1]
    ease = [(1 - k / (N - 1)) ** 2 for k in range(N)]
    sld = [round((fanx + fw) * e) for e in ease]
    add('TT_SLX', bytes(fx + round((168 - fx) * e) for e in ease))
    add('TT_SLD', bytes(sld))
    add('TT_WXT', bytes((fanx + 263 - dd) if dd > fanx + 96 else 167 for dd in sld))
    assert all(7 <= ((fanx + 263 - dd) if dd > fanx + 96 else 167) <= 167 for dd in sld)
    assert len(blob) <= 0x4000
    cons.update(TT_NT=n, TT_T0=TT_T0, TT_N=N, TT_SPY=fy, TT_FR0=fr[0], TT_FRN=fr[1] - fr[0], TT_UL=ul[0],
                TT_CPR=cp[0], TT_MN0=mn[0], TT_NX=mx, TT_NY=ny, TT_CX=mx, TT_CY=cy, TT_EX=mx, TT_EY=TT_EY,
                TT_WY=fn[0] * 8)
    return bytes(blob) + bytes(0x4000 - len(blob)), cons, d


def title_preview(rgb555, path):
    """the SquareSoft screen and the finished title (checks)"""
    T = _gbtitle()
    _, _, d = title_bank(rgb555)
    T.preview(d, path)
