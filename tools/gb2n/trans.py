"""The encounter transition's per-line scroll tables (owner, 2026-12-03: FF1's, tools/gbn/battle.py
trans_tables). Per frame 144 SCX offsets, then 144 SCY offsets (map line - screen line); after the
frames, each frame's colour level (0 unchanged, 1 the map's own colours, 2-9 white levels 1-8).
8 frames: two white flashes over the still map; 24: a swirl, a rolling ripple growing (eased) with
the map drawn in towards the party's line; 16: the lines part, every other one left / right, while
the picture folds onto the party's line and fades to white. src/trans.s plays them."""
import math

TR_FLASH, TR_SWIRL, TR_FADE = 8, 24, 16
TR_FR = TR_FLASH + TR_SWIRL + TR_FADE      # 48 frames
TR_TW = TR_FLASH + TR_SWIRL                # the fade's first frame
CY = 69                                    # the party's middle line (NES y $6C: screen lines 61-76)
TAB = 0x4400                               # (PROPS bank: after FF2's armour / weapon tables)
LV = TAB + 288 * TR_FR                     # each frame's colour level


def tables():
    def ease(u): return u * u * (3 - 2 * u)                         # smoothstep
    out = bytearray(); lv = bytearray(); cy = CY
    def frame(dx, sy):
        out.extend(int(round(dx[y])) & 255 for y in range(144))
        out.extend((int(round(sy[y])) - y) & 255 for y in range(144))
    for t in range(TR_FLASH):                                       # two flashes
        frame([0] * 144, list(range(144)))
        lv.append((3, 7, 3, 1)[t % 4])
    for t in range(TR_SWIRL):                                       # the swirl
        u = (t + 1) / TR_SWIRL
        a = 22 * ease(u); ph = 0.55 * t
        k1 = 2 * math.pi * (1.1 + 0.9 * u) / 144
        z = 1 + 0.7 * ease(u) ** 2
        dx = [a * math.sin(k1 * y + ph) + 0.35 * a * math.sin(2.7 * k1 * y - 1.3 * ph) for y in range(144)]
        sy = [cy + (y - cy) / z + 3 * ease(u) * math.sin(2 * math.pi * y / 48 + 0.8 * ph) for y in range(144)]
        frame(dx, sy)
        lv.append(0)
    for t in range(TR_FADE):                                        # part, fold, white
        u = (t + 1) / TR_FADE
        ph = 0.55 * (TR_SWIRL + t)
        a = 22 * (1 - 0.5 * u)
        k1 = 2 * math.pi * 2.0 / 144
        part = 90 * ease(u) ** 1.5
        z = 1.7 + 14 * ease(u) ** 2
        dx = [a * math.sin(k1 * y + ph) + (part if y & 1 else -part) for y in range(144)]
        sy = [cy + (y - cy) / z for y in range(144)]
        frame(dx, sy)
        lv.append(1 + max(1, min(8, int(round(8 * ease(u))))))
    assert len(out) == LV - TAB and LV + len(lv) <= 0x8000
    return bytes(out) + bytes(lv)


def consts():
    return dict(TR_TAB=TAB, TR_LV=LV, TR_FR=TR_FR, TR_TW=TR_TW, TR_CY=CY)
