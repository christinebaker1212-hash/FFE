"""FF2 native build: the Super Game Boy bank (src/sgb.s). $4000 the border's tiles and $5000 its map
and palettes (tools/gb/sgb_border.py: our own drawing, no game graphics); $5900 the menus' four
colours, $5908 the world map's, $5A00 per tile-set combination (8 bytes: RGB555 for the plain Game
Boy shades 0-3), $6000 per battle (128 x 8). A shade's colour: of the NES colours the field's (or the
battle's) shading puts in that shade (fdata.shade_levels), the one used most, then the most saturated;
a shade nothing uses keeps a grey."""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, '..', 'gb'))
import fdata as F
import gfx
import btldata

GREYS = [(248, 248, 248), (168, 168, 168), (88, 88, 88), (0, 0, 0)]
MENU = [(31, 31, 31), (26, 26, 28), (17, 17, 21), (1, 2, 18)]       # white, light, labels, FF2's blue


def px_weight(mt, attr, chr_, counts, pal):
    """NES colour -> pixels using it on the map(s): metatile use counts x the metatile's pixels"""
    w = {}
    for m, n in counts.items():
        p = attr[m] & 3
        for t in mt[m]:
            d = chr_[16 * t:16 * t + 16]
            for r in range(8):
                for c in range(8):
                    v = ((d[r] >> (7 - c)) & 1) | (((d[8 + r] >> (7 - c)) & 1) << 1)
                    col = pal[0] if v == 0 else pal[4 * p + v]
                    w[col] = w.get(col, 0) + n
    return w


def shade_cols(cols, weight=None, sl=None, bright0=False):
    """four RGB555 colours for the shades of a list of NES colours (by pixels using them when
    weight is given, else repeats count as use; sl: the shading when not by brightness; bright0:
    shade 0 the brightest colour)"""
    sl = sl or F.shade_levels(cols)
    out = b''
    for s in range(4):
        cand = [c for c in set(cols) if sl[c] == s]
        if cand:
            def sat(c):
                r, g, b = F.rgb(c)
                return max(r, g, b) - min(r, g, b)
            if bright0 and s == 0:
                c = max(cand, key=F.lum)
            else:
                c = max(cand, key=lambda c: ((weight or {}).get(c, 0), cols.count(c), sat(c)))
            out += gfx.w16(gfx.rgb5(F.rgb(c)))
        else:
            out += gfx.w16(gfx.rgb5(GREYS[s]))
    return out


def bank(rom):
    import sgb_border
    chr_, pct, n = sgb_border.make()
    blob = bytearray(b'\xff' * 0x4000)
    blob[0:len(chr_)] = chr_
    blob[0x1000:0x1000 + len(pct)] = pct
    blob[0x1900:0x1908] = b''.join(gfx.w16(r | g << 5 | b << 10) for r, g, b in MENU)
    from collections import Counter
    M = F.M
    pal = list(rom.bank(0)[0x0380:0x03A0])
    mt, at, tp = M.world_tables(rom)
    cnt = Counter(c & 0x7F for r in M.world_rows(rom) for c in r)
    w = px_weight(mt, at, rom.bank(2)[0:0x1000], cnt, pal)
    blob[0x1908:0x1910] = shade_cols([pal[0]] + [pal[4 * p + v] for p in range(4) for v in (1, 2, 3)], w,
                                     F.world_levels(pal), True)      # (white waves, snow, sand)
    f = F.Field(rom)
    assert len(f.combos) * 8 <= 0x600, len(f.combos)
    for k, ((gk, pal), maps_) in enumerate(f.combos):
        mt, a, tp = f.attrs(maps_[0])
        cnt = Counter(c for m in maps_ for r in M.metamap(rom, m) for c in r if c < 0x80)
        w = px_weight(mt, a, M.bg_chr(rom, maps_[0]), cnt, pal)
        blob[0x1A00 + 8 * k:0x1A08 + 8 * k] = shade_cols([pal[0]] + [pal[4 * p + v] for p in range(4) for v in (1, 2, 3)], w)
    for bid in range(128):
        b = btldata.battle(rom, bid)
        blob[0x2000 + 8 * bid:0x2008 + 8 * bid] = shade_cols(b['cols'][0] + b['cols'][1])
    return bytes(blob[:0x2400])
