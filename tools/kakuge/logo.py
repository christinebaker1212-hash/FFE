"""Title logo (GAME.DAT file 005, image 0): 格ゲー野郎 redrawn as KAKUGE YAROU.

The original is painted metal lettering lit from the top left: gold 格
(whose first stroke runs out into a long blade) and silver ゲー野郎, each
letter edged with a rough copper rim (light copper on the lit side, dark
copper on the shaded side, mottled copper, dark brown, near-black outline),
over a blue granite plate that carries the subtitle, beside a gold
silhouette. The redraw keeps the plate, subtitle and silhouette, removes the
old lettering, and paints the blade and new letters with the same layers,
using only colours already in the image's palette.
"""
import colorsys
import math

INTER = 'Inter-Black.otf'


def _hash(x, y, k=0):
    v = (x * 73856093) ^ (y * 19349663) ^ (k * 83492791)
    v = (v ^ (v >> 13)) * 1274126177
    return (v >> 8) & 0xffff


def _noise(x, y, k=0):
    return _hash(x // 2, y // 2, k)


def _text_mask(W, H, s, font, size, x, y, sx=1.0, skew=0.0):
    from PIL import Image, ImageDraw, ImageFont
    S = 4
    f = ImageFont.truetype(font, size * S)
    big = Image.new('L', (W * S * 2, H * S), 0)
    d = ImageDraw.Draw(big)
    cx = 0
    for ch in s:
        d.text((cx, 0), ch, font=f, fill=255)
        cx += f.getlength(ch)
    big = big.crop(big.getbbox())
    w, h = big.size
    big = big.resize((max(1, int(w * sx)), h), Image.LANCZOS)
    if skew:
        w, h = big.size
        big = big.transform((w + int(skew * h) + 1, h), Image.AFFINE,
                            (1, skew, -skew * h, 0, 1, 0), Image.BICUBIC)
    w, h = big.size
    sm = big.resize((max(1, w // S), max(1, h // S)), Image.LANCZOS)
    px = sm.load()
    return {(x + i, y + j) for j in range(sm.size[1]) for i in range(sm.size[0]) if px[i, j] >= 128}


def _blade(W, H, A, B, wmax, power=0.8):
    m = set()
    vx, vy = B[0] - A[0], B[1] - A[1]
    L = vx * vx + vy * vy
    for y in range(H):
        for x in range(W):
            t = ((x - A[0]) * vx + (y - A[1]) * vy) / L
            if not 0 <= t <= 1:
                continue
            dd = abs((x - A[0]) * vy - (y - A[1]) * vx) / math.sqrt(L)
            if dd <= wmax * math.sin(math.pi * t ** power) / 2:
                m.add((x, y))
    return m


def redraw(c, font_path):
    W, H = c.w, c.h
    P = {(x, y): c.get(x, y) for y in range(H) for x in range(W)}
    rgb = c.pal

    def near(hexes):
        out = []
        for h in hexes:
            t = (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))
            out.append(min(range(1, 256), key=lambda i: sum((a - b) ** 2 for a, b in zip(rgb[i], t))))
        return out

    def is_red(i):
        r, g, b = rgb[i]
        return r > 150 and g < 90 and b < 110

    # the blue granite plate (with the red subtitle on it): flood from its body
    plate_cols = set()
    for y in range(92, 108):
        for x in range(40, 150):
            v = P[(x, y)]
            r, g, b = rgb[v]
            if v and not is_red(v) and b >= r + 12:
                plate_cols.add(v)
    plate, st = set(), [(x, y) for y in range(95, 108) for x in range(40, 150) if P[(x, y)] in plate_cols]
    while st:
        q = st.pop()
        if q in plate:
            continue
        v = P.get(q)
        if v is None or not (v in plate_cols or is_red(v)):
            continue
        plate.add(q)
        st += [(q[0] + 1, q[1]), (q[0] - 1, q[1]), (q[0], q[1] + 1), (q[0], q[1] - 1)]
    keep = lambda x, y: P[(x, y)] == 0 or (x, y) in plate or x >= 214 or y >= 88
    out = {q: (v if keep(*q) else 0) for q, v in P.items()}

    # the plate continues up behind the lettering: granite speckle in its colours
    reds = {q for q in plate if is_red(P[q])}
    near_red = {(x + a, y + b) for (x, y) in reds for a in range(-2, 3) for b in range(-2, 3)}
    granite = sorted(P[q] for q in plate if q not in near_red and q[1] >= 60 and not is_red(P[q]))
    rim = near(['88a0c8', 'b0c0d8'])
    for x in range(96, 214):
        top = 84 if x < 128 else 72
        for y in range(top, 88):
            if out[(x, y)] == 0:
                out[(x, y)] = granite[_hash(x, y, 7) % len(granite)]
        for y in range(top, 88):
            if out[(x, y)] != 0 and (x, y) not in plate:
                out[(x, y)] = rim[_hash(x, y) % 2]
                break

    GOLD = (near(['f8f898', 'f8f080', 'f8e868', 'f0d860', 'e8d050', 'e0c048', 'd8b840']),
            near(['f8f8f0', 'f8f8c8']), near(['c0a038', 'a08838']))
    SILVER = (near(['f8f8f8', 'f0f8f8', 'e8e8f8', 'f0e0f0', 'e8e0e8', 'd8e0f0']),
              near(['f8f8f8', 'f8f8f8']), near(['c8c8d8', '9090a0']))
    R1_LIT = near(['c08058', 'b07068', 'c89880'])
    R1_SH = near(['884830', 'a03838', '905040'])
    R2 = near(['a86840', 'a85840', '906050', '884830', 'b07068', 'a86840'])
    R3 = near(['705038', '685850', '786030', '584038'])
    R4 = near(['100808', '281810', '302020'])
    inside = lambda x, y: 0 <= x < W and 0 <= y < H and x < 214 and y < 88

    def paint(face, metal):
        G, HI, SH = metal
        ring, front = {}, set(face)
        for k in range(1, 5):
            nf = set()
            for (x, y) in front:
                for dx in (-1, 0, 1):
                    for dy in (-1, 0, 1):
                        q = (x + dx, y + dy)
                        if q not in face and q not in ring:
                            ring[q] = k
                            nf.add(q)
            front = nf
        for (x, y), k in ring.items():
            if not inside(x, y):
                continue
            if k == 1:
                lit = (x + 1, y) in face or (x, y + 1) in face or (x + 1, y + 1) in face
                pool = R1_LIT if lit else R1_SH
            elif k == 2:
                pool = R2
            elif k == 3:
                pool = R3
            else:
                if _hash(x, y, 9) % 4 == 0:      # rough rock edge
                    continue
                pool = R4
            out[(x, y)] = pool[_noise(x, y, k) % len(pool)]
        ys = [y for _, y in face]
        y0, y1 = min(ys), max(ys)
        for (x, y) in face:
            if not inside(x, y):
                continue
            v = G[min(len(G) - 1, int((y - y0) / (y1 - y0 + 1) * len(G)))]
            up = (x, y - 1) not in face or (x - 1, y) not in face
            dn = (x, y + 1) not in face or (x + 1, y) not in face
            dn2 = (x, y + 2) not in face or (x + 2, y) not in face
            if up and not dn:
                v = HI[_noise(x, y) % 2]
            elif dn:
                v = SH[1]
            elif dn2:
                v = SH[0]
            out[(x, y)] = v

    paint(_blade(W, H, (172, 2), (5, 88), 10), GOLD)
    paint(_text_mask(W, H, 'KAKUGE', font_path, 40, 24, 9, sx=0.86, skew=0.22), GOLD)
    paint(_text_mask(W, H, 'YAROU', font_path, 38, 90, 49, sx=0.86, skew=0.22), SILVER)
    for (x, y), v in out.items():
        c.set(x, y, v)
