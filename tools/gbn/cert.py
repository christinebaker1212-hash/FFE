"""The completion rewards' own graphics (extras.s cf_* / gs_*; owner, 2026-11-29): the ornate window frame
of the certificate and of the Gold windows style (drawn here: no game data), as the font's frame codes
$10-$18 (top-left, top, top-right, left, right, bottom-left, bottom, bottom-right, inside), for the Color
(colour indices as the font: 0 outside, 1 the frame's band, 2 inside, 3 the frame's line) and for the
plain Game Boy (its pre-shaded font's values: 0 -> 3, 1 -> 2, 2 -> 3, 3 -> 0); and the gold colours."""

# the top-left corner, the top edge and the left edge: a double line on the band, a stud in the corner
TL = ['00000000',
      '03111111',
      '01333333',
      '01311111',
      '01313333',
      '01313111',
      '01313122',
      '01313122']
TOP = ['00000000',
       '11111111',
       '33333333',
       '11111111',
       '33333333',
       '11111111',
       '22222222',
       '22222222']
LEFT = ['01313122'] * 8
FILL = ['22222222'] * 8


def hflip(t): return [r[::-1] for r in t]
def vflip(t): return t[::-1]


def tiles():
    return [TL, TOP, hflip(TL), LEFT, hflip(LEFT), vflip(TL), vflip(TOP), vflip(hflip(TL)), FILL]


def gb(t, remap=(0, 1, 2, 3)):
    out = bytearray()
    for row in t:
        v = [remap[int(c)] for c in row]
        out.append(sum((x & 1) << (7 - i) for i, x in enumerate(v)))
        out.append(sum((x >> 1) << (7 - i) for i, x in enumerate(v)))
    return bytes(out)


# the gold colour (RGB555, before the LCD colour mode): the frame's band only; its lines and the letters
# stay white (colour 3, shared with every white element; owner, 2026-12-05)
GOLD_BAND = (27, 19, 5)


def rgb555(c): return c[0] | c[1] << 5 | c[2] << 10


# the Collector's Ring (owner, 2026-11-29: a mild reward for the whole Bestiary): armour id 71 (after Dawn of
# Souls' 41-70), a ring (type 3) every job wears: weight 1, defence 6, resists Stone (Protect Ring: 8, Death);
# given by Cornelia's greeter (object RING_OBJ, talk kind 0: loc.s t_ring, extras.s rg_talk) to a party that has met all 128
RING_ID, RING_NAME, RING_STATS, RING_OBJ = 71, "Collector's Ring", (bytes([1, 6, 0x02, 0]), 0x0000, 3), 0x36
RING_T1 = ("Every monster in the world, met and recorded? Remarkable! "
           "Please, take this Collector's Ring. It suits a scholar of the wilds.")
RING_T2 = "You have no room to carry it. Come back when you do."


def source():
    db = lambda b: ''.join('            db ' + ', '.join('$%02X' % x for x in b[i:i + 16]) + '\n'
                           for i in range(0, len(b), 16))
    cgb = b''.join(gb(t) for t in tiles())
    dmg = b''.join(gb(t, (3, 2, 3, 0)) for t in tiles())
    import text
    rg = ('RING_ID = %d\nRING_OBJ = $%02X\nsection bank 107, $7700\nrg_t1:\n' % (RING_ID, RING_OBJ) + db(text.encode_dialogue(RING_T1)) +
          'rg_t2:\n' + db(text.encode_dialogue(RING_T2)))
    return (rg + 'GS_BAND = $%04X\n' % rgb555(GOLD_BAND) +
            'section bank 107, $6E40\ngs_tcgb:\n' + db(cgb) + 'gs_tdmg:\n' + db(dmg))
