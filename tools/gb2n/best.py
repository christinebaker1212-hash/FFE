"""FF2 native build: the Bestiary / Arena bank (src/extras.s). From the user's ROM (FF2's monster
properties 0C/87C3 through its value tables 0C/8CC3, 8D03.., as the battle engine reads them: meanings
from the everything8215/ff2 disassembly) and the English script's monster names. Layout:
$4000 per monster (128) the detail page's address, $4100 the Arena's battle id ($FF none: the first
battle whose monster set holds it), $4180 the name's address; then the texts.
The page itself is drawn by src/best.s."""
import os, sys, json
HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, '..', '..'))

ELEM = ['Ice', 'Body', 'Poison', 'Death', 'Bolt', 'Mind', 'Fire', 'Matter']     # bits 7-0
TYPES = ['Undead', 'Werebeast', 'Dragon', 'Mage', 'Giant', 'Heavy', 'Aquatic', 'Aerial']
S_WHITE, S_DIM, S_GOLD = 0, 1, 2


def stats(rom, mid):
    b12 = rom.bank(12)
    z = b12[0x07C3 + 10 * mid:0x07CD + 10 * mid]
    hpmp = lambda v: b12[0x0CC3 + 2 * v] | b12[0x0CC4 + 2 * v] << 8
    tab = lambda base, n: b12[0x0D03 + base + n]
    hi, lo = lambda b: b >> 4, lambda b: b & 15
    return dict(hp=hpmp(z[1]), mp=hpmp(z[2]),
                hits=tab(0x00, hi(z[3])), acc=tab(0x10, lo(z[3])), atk=tab(0x20, hi(z[4])),
                evx=tab(0x00, hi(z[5])), ev=tab(0x10, lo(z[5])), df=tab(0x20, hi(z[6])),
                mevx=tab(0x00, lo(z[6])), mev=tab(0x10, hi(z[7])), typ=tab(0x40, lo(z[7])),
                strong=tab(0x50, hi(z[8])), weak=tab(0x60, lo(z[8])), absorb=tab(0x60, lo(z[9])))


def arena_ids(rom):
    b11 = rom.bank(11)
    out = [0xFF] * 128
    for need in (lambda c: c & 0x0F, lambda c: c >> 4):     # (a battle sure to bring it first, else
        for bid in [i for i in range(0x100) if i & 0x7F != 0x7F]:   # one that may; not the intro
            p = b11[0x0620 + 8 * (bid & 0x7F):0x0628 + 8 * (bid & 0x7F)]   # battle; counts: 0B/8BA0 +
            c6 = p[7] if bid & 0x80 else p[6]               #   4 x byte 6 (ids $80 up: byte 7), low
            cnt = b11[0x0BA0 + 4 * c6:0x0BA4 + 4 * c6]      #   nibble the least, high the most
            for k, m in enumerate(b11[0x0AA0 + 4 * p[5]:0x0AA4 + 4 * p[5]]):
                if m < 128 and out[m] == 0xFF and need(cnt[k]): out[m] = bid
    return out


def bank(rom, enc):
    """$4000 per monster 16 bytes: HP, MP (2 each), hits, accuracy, attack, defense, evasion x, %,
    magic defense x, %, resisted, weak, absorbed elements, types; $4800 the Arena's battle ids; $4880
    the names' addresses; $4980 the names (FF2 letter codes, 0)"""
    names = {e['id']: e['en'] for e in json.load(open(os.path.join(ROOT, 'script', 'ff2', 'monsters.json')))}
    d = bytearray(0x980)
    ar = arena_ids(rom)
    nb = bytearray()
    for m in range(128):
        s = stats(rom, m)
        d[16 * m:16 * m + 16] = bytes([s['hp'] & 0xFF, s['hp'] >> 8, s['mp'] & 0xFF, s['mp'] >> 8, s['hits'],
                                       s['acc'], s['atk'], s['df'], s['evx'], s['ev'], s['mevx'], s['mev'],
                                       s['strong'], s['weak'], s['absorb'], s['typ']])
        d[0x800 + m] = ar[m]
        a = 0x4980 + len(nb)
        d[0x880 + 2 * m:0x882 + 2 * m] = bytes([a & 0xFF, a >> 8])
        nb += bytes([enc.get(ch, enc[' ']) for ch in names[m]] + [0])
    out = bytes(d) + bytes(nb)
    assert len(out) <= RUSH_AT, len(out)
    out = out + bytes(RUSH_AT - len(out)) + bytes(boss_rush(rom)) + b'\xff'
    out = out + bytes(0x17F0 - len(out)) + bytes([last_boss(rom)])      # BST_LAST
    assert len(out) <= 0x1800, len(out)
    return out


RUSH_AT = 0x17C0                            # (BST_RUSH = $57C0: the Boss Rush's battles, $FF ends)


def boss_rush(rom):
    """the Boss Rush (a Bestiary reward): FF2's boss battles from the user's ROM: battles that cannot be
    fled whose first monster has a boss-sized picture (size class 8 and up), one per boss, weakest first
    (by its HP); not the final battle ($7E: it runs the ending)"""
    b11 = rom.bank(11)
    seen, out = set(), []
    for bid in range(0x7E):
        p = b11[0x0620 + 8 * bid:0x0628 + 8 * bid]
        if not p[0] & 8 or (p[1] >> 4) < 8: continue
        m = b11[0x0AA0 + 4 * p[5]]
        if m >= 128 or m in seen: continue
        seen.add(m)
        out.append((stats(rom, m)['hp'], bid))
    return [b for _, b in sorted(out)][:24]


def last_boss(rom):
    """the final battle's ($7E) first monster: the Emperor (the Boss Rush opens once he is met)"""
    b11 = rom.bank(11)
    p = b11[0x0620 + 8 * 0x7E:0x0628 + 8 * 0x7E]
    m = b11[0x0AA0 + 4 * p[5]]
    assert m < 128, m
    return m


def pictures(rom, arena):
    """the Bestiary's pictures (owner, 2026-12-05: FF1's entry page): each monster as its Arena battle
    shows it (that battle's graphics set, palettes and the monster's size class), made from the user's
    ROM. Blob: $4000 + 4 m: bank offset (from the first picture bank), address; an entry: width, height,
    tiles n, the Color's two palettes (RGB555, 16 bytes), the map (w x h: tile index | $80 the second
    palette), n Color tiles (colour indices), n plain Game Boy tiles (shaded for BGP $36, the
    battle's shade map). Returns the banks' contents (16 KB each)."""
    import btldata as B, fdata as F
    b11 = rom.bank(11)
    cn = B.canon(rom)
    rgb = F.nes_rgb555()
    entries = []
    for m in range(128):
        bid = arena[m]
        if bid == 0xFF:
            entries.append(None); continue
        bd = B.battle(rom, bid & 0x7F)
        p = bd['p']
        ms = list(b11[0x0AA0 + 4 * p[5]:0x0AA4 + 4 * p[5]])
        k = ms.index(m)
        cl = bd['cls'][k]
        tl, (w, h) = B.class_tiles(rom, cl)
        gs = bd['gset']
        bank, base = rom.bank(7 + (gs >> 2)), (gs & 3) * 0x0E00
        sl = F.shade_levels(bd['cols'][0] + bd['cols'][1])
        shades = [[F.SH2IDX[sl[c]] for c in bd['cols'][q]] for q in range(2)]
        uniq, mp = {}, []
        for i, t in enumerate(tl):
            t = cn[gs * 0xE0 + t - 0x20] if t >= 0x20 else 0
            pal = bd['pal'][k]
            if cl >= 9:
                bw = 9 if cl == 15 else 6
                r, col = divmod(i, w)
                blk = (r >> 1) * bw + (col >> 1)
                a = b11[0x1216 + 9 * (cl - 9) + (blk >> 2)]
                pal = (a >> (6 - 2 * (blk & 3))) & 1
            key = (t, pal) if t else (0, 0)
            if key not in uniq: uniq[key] = len(uniq)
            mp.append(uniq[key] | (pal << 7))
        cgb, dmg = bytearray(), bytearray()
        for (t, pal), _ in sorted(uniq.items(), key=lambda x: x[1]):
            g = F.nes2gb(bank[base + 16 * (t - 0x20):base + 16 * (t - 0x20) + 16]) if t else bytes(16)
            cgb += g
            dmg += F.recode(g, shades[pal])
        pals = bytearray()
        for q in range(2):
            for c in bd['cols'][q]: pals += rgb[2 * (c & 0x3F):2 * (c & 0x3F) + 2]
        assert len(uniq) <= 128, (m, len(uniq))
        entries.append(bytes([w, h, len(uniq)]) + bytes(pals) + bytes(mp) + bytes(cgb) + bytes(dmg))
    banks, cur = [], bytearray(0x200)
    idx = bytearray(0x200)
    for m, e in enumerate(entries):
        if e is None: continue
        if len(cur) + len(e) > 0x4000:
            banks.append(cur); cur = bytearray()
        idx[4 * m:4 * m + 3] = bytes([len(banks), (0x4000 + len(cur)) & 0xFF, (0x4000 + len(cur)) >> 8])
        cur += e
    banks.append(cur)
    banks[0][0:0x200] = idx
    return [bytes(b) + b'\xff' * (0x4000 - len(b)) for b in banks]
