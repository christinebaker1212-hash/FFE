"""The endings and the credits (endings.c, from the owner's ROM), worked out at build time: what the NGPC shows at each
step of each scene, as planes, sprites and palettes. movie.py makes the Game Boy Color's pictures of it (mov.s plays them).

A scene is a list of steps (30 a second). A step: 'p1', 'p2': the planes, front and back (palette codes, 0 clear), each
with its camera (x, y); 'spr': the sprites [(offset, x, y, palettes of slots 0 / 1, flip)] from front to back; 'st': the
palette state; 'fade': (0 black / 1 white, 0-15: 15 all of it); 'snd': the sounds asked for."""
import numpy as np

import sonic
from screens import blend, tmap

R = 0x200000
FONT = 0x03F5CA                             # (the font's tiles, by character code)


def lines_of(rom, *lists):
    """palette lists -> {line: 3 colours}"""
    d = {}
    for a in lists:
        for ln, pid in rom.pal_list(a - R):
            d[ln] = rom.palette(pid)
    return d


class Plane:
    """a scroll plane: w x h cells of palette codes (line x 4 + index; 0 clear)"""

    def __init__(self, w=32, h=32, base=16):
        self.px = np.zeros((h * 8, w * 8), np.uint16)
        self.base = base

    def copy(self):
        q = Plane.__new__(Plane)
        q.px, q.base = self.px.copy(), self.base
        return q

    def cell(self, t, cx, cy, line, fx=False, fy=False):
        a = np.array(t, np.uint16)
        if fx:
            a = a[:, ::-1]
        if fy:
            a = a[::-1]
        self.px[8 * cy:8 * cy + 8, 8 * cx:8 * cx + 8] = np.where(a > 0, line * 4 + a, 0)

    def map(self, rom, o, tiles, cx0=0, cy0=0, sx=0, sy=0, w=None, h=None):
        """CopyTileMapBlk: the map block at o (from its cell (sx, sy), w x h cells) at cell (cx0, cy0)"""
        m = tmap(rom, o - R)
        W, H = self.px.shape[1] // 8, self.px.shape[0] // 8
        for y, row in enumerate(m[sy:sy + h] if h is not None else m[sy:]):
            for x, e in enumerate(row[sx:sx + w] if w is not None else row[sx:]):
                X, Y = (cx0 + x) % W, (cy0 + y) % H
                t = tiles.get(e & 0x1FF)
                if t is not None:
                    self.cell(t, X, Y, self.base + (e >> 9 & 15), e & 0x8000, e & 0x4000)


def tile_set(rom, *lst):
    d = {}
    for a, base in lst:
        for i, t in enumerate(rom.tile_data(a - R)):
            d[base + i] = t
    return d


def glyph(rom, c):
    return rom.tile_px(rom.b[FONT + 16 * c:FONT + 16 * c + 16])


SIZE = {0: 1, 1: 4, 2: 4, 3: 2, 4: 6, 5: 3, 6: 4, 7: 6, 9: 4, 0x0A: 7, 0x0B: 3, 0x0C: 4, 0x0D: 4, 0x0E: 4}


class Anim:
    """an object with an animation script (DoAnimScript), its palettes and place"""

    def __init__(self, rom, script, x, y, pals, flip=False):
        self.b, self.p, self.t = rom.b, script - R, 0
        self.x, self.y, self.pals, self.flip = x, y, list(pals), flip
        self.cur = []
        self.new = True

    def script(self, a):
        self.p, self.t = a - R, 0

    def step(self):
        b, q, out = self.b, self.p, []
        while True:
            c = b[q]
            if c == 2:
                q = (b[q + 1] | b[q + 2] << 8 | b[q + 3] << 16) - R
                self.p = q
            elif c == 4 or c == 0x0E:
                xx, yy = (sonic.s8(b[q + 4]), sonic.s8(b[q + 5])) if c == 4 else (0, 0)
                out.append((b[q + 2] | b[q + 3] << 8, xx, yy, b[q + 1]))
                q += SIZE[c]
            elif c == 1:
                out = [(b[q + 2] | b[q + 3] << 8, 0, 0, 0)]
                n, nx = b[q + 1], q + 4
                break
            elif c == 3:
                n, nx = b[q + 1], q + 2
                break
            else:
                raise ValueError(hex(q + R))
        self.cur = out
        if n:
            self.t += 1
            if self.t >= n:
                self.p, self.t = nx, 0

    def sprites(self, dx=0, dy=0):
        out = []
        for o, xx, yy, ff in self.cur:
            f = self.flip ^ bool(ff & 0x80)
            out.append((o, self.x + (-xx if f else xx) + dx, self.y + yy + dy, self.pals[ff & 1], f))
        return out


def step(p1=None, p2=None, spr=(), st=0, fade=(0, 0), snd=(), **k):
    return dict(p1=p1, p2=p2, spr=list(spr), st=st, fade=fade, snd=list(snd), **k)


# ---- the pictures before the bad / the good ending's credits: three, each faded in and out over 2 steps a level (the
# bad one's 45 steps, the good one's 90, from the fade in's start)
def pictures(rom, good):
    t = 0x1E6140 if good else 0x1E6134
    m = 0x1E6158 if good else 0x1E614C
    hold = 90 if good else 45
    out = []
    pal = lines_of(rom, 0x3E608E, 0x3E6116 if good else 0x3E6112)
    for k in range(3):
        tl = tile_set(rom, (rom.u32(t + 4 * k), 0))
        p = Plane(20, 19)
        p.map(rom, rom.u32(m + 4 * k), tl)
        steps = []
        pl = (p, 0, 0)
        for i in range(hold):                       # (the fade: its delay 1, a level every other step)
            steps.append(step(p1=pl, fade=(0 if k else 1, max(0, 15 - (i + 1) // 2))))
        for i in range(30):
            steps.append(step(p1=pl, fade=(0, min(15, (i + 1) // 2))))
        out.append(dict(states=[pal], steps=steps, name='pic%d%d' % (good, k)))
    return out


# ---- the bad ending's falling scene (BadEnd_FallLoad ..): the burning piece comes down on the sea, the plane passes;
# the explosion, flashing between two sets of palettes, the plane before it
def falling(rom):
    tl = tile_set(rom, (0x282E84, 0))
    st0 = lines_of(rom, 0x3E60CE)
    st1 = lines_of(rom, 0x3E60CE, 0x3E60E0)
    st2 = dict(st1)
    for ln, pid in rom.pal_list(0x3E6102 - R):
        st2[ln] = [c for c in blend(rom, st1[ln], rom.palette(pid), 0xF0)]
    sky = Plane(32, 32, 32)
    sky.map(rom, 0x28801A, tl)
    fire = Plane()
    steps = []
    cross = Anim(rom, 0x3E7725, 0xC4, 0x40, [0x284, 0x284])
    cross2 = Anim(rom, 0x3E7745, 0xC4, 0x40, [0x287, 0x287])
    head = Anim(rom, 0x3E7735, -0x28, -0x2C, [0x273] * 2)
    tail = Anim(rom, 0x3E773D, -0x28, 0x4C, [0x274] * 2)
    objs = [cross, cross2, head, tail]
    k, dk, cx, cy, t42 = 7, 5, 0x78, -0x78, 60
    cam = cam1 = cx, cy                                    # (a step's planes and sprites show with the next one's palettes)
    last = []

    def draw(k):
        nonlocal fire
        fire = fire.copy()
        fire.map(rom, 0x288316, tl, k, k, k, k, 11 - k, 14 - k)
    draw(7)
    i = n42 = 0
    done = False
    while not done:
        snd = []
        if i >= 15:                                 # BadEnd_Fall
            if i == 15:
                snd.append(0xD5)
            dk -= 1
            if dk == 0 and k:
                draw(k)
                k, dk = k - 1, 5
            cx, cy = max(0, cx - 2), min(0, cy + 2)
            t42 -= 1
            if t42 == 0:
                snd.append(0xD4)
                done = True
        cross.step()
        cross2.step()
        n42 += 1
        for o in (head, tail):
            if o in objs:
                if o is head or n42 & 1:    # (the other: drawn every other step)
                    o.step()
                else:
                    o.cur = []
                if cam1[0] == 0:                    # (the camera as the steps before left it)
                    objs.remove(o)
                elif i:
                    o.x = 0x53 - cam1[0]
                    if o is head:
                        o.y = cam1[1] + 0x4F
        spr = [s for o in objs for s in o.sprites()]
        cross.x -= 1                                # (drawn, then moved)
        cross2.x -= 1
        steps.append(step((fire, cam[0], -cam[1]), (sky, 0, 0), [] if done else last, 0, (0, max(0, 14 - i)), snd))
        cam1, cam, last = cam, (cx, cy), spr
        i += 1
    a = dict(states=[st0], steps=steps, name='fall')
    # the explosion: two steps behind the empty window, then faded in from white, a level every 3 steps
    p1, p2 = Plane(), Plane(32, 32, 32)
    p1.map(rom, 0x28874A, tl)
    p2.map(rom, 0x28844E, tl)
    flash = Anim(rom, 0x3E772D, 0x50, 0x4C, [0x24A] * 2)
    steps, i, out = [], 0, None
    lv = 15
    lt = 0
    while True:                                     # (step 0: the load)
        if i == 1:
            lt = 2
        if i >= 1 and lv:
            lt -= 1
            if lt < 0:
                lt, lv = 2, lv - 1
        shown = i >= 3
        cross.step()
        cross2.step()
        n42 += 1
        cross2.pals = [0x287, 0x287] if not shown else [0x285, 0x285] if n42 & 1 else [0x287, 0x286]
        flash.step()
        flash.pals = [0x296 if shown and (i & 1) else 0x24A] * 2
        spr = [s for o in (cross, cross2, flash) for s in o.sprites()]
        cross.x -= 1
        cross2.x -= 1
        st = 1 if i > 3 and not i & 1 else 0
        if out is not None:
            out += 1
        f = (1, lv) if out is None else (0, min(15, out // 3))
        steps.append(step((p1, 0, 0), (p2, 0, 0), last, st, f, blank=not shown))
        last = spr
        if out is not None and out >= 45:
            break
        if out is None and cross.x == -0x2D:
            out = -1
        i += 1
    b = dict(states=[st1, st2], steps=steps, name='explosion')
    return [a, b]


# ---- the credits (Credits_*): the clouds, Sonic on Tails's plane, the names' panel in from the right, the names rolling up
# (0x906 steps), CONGRATULATIONS!, Sonic's jump off, his picture, THANKS FOR YOUR PLAYING.
N1, N2 = 2, 1
TITLE_ROWS = 0x1E6626


def credit_rows(rom):
    """the names' rows on the plane as they come: [(9 characters, a title's)] from row 20 on"""
    rows = {}
    b = rom.b

    def block(o, row, mask):
        x = 0
        while b[o]:
            if b[o] == 1:
                row, x = row + 1, 0
            else:
                rows.setdefault(row, [bytearray(b' ' * 10), False])[0][x] = b[o]
                x += 1
            o += 1
        return row
    block(0x1E61DB, 20, 0)
    for r in (21, 26, 27, 30, 31):
        rows.setdefault(r, [bytearray(b' ' * 10), False])[1] = True
    for k in range(1, 19):
        base = 20 + 11 * k
        for r in range(base, base + 11):            # (cleared first: asc_3E6567)
            rows.pop(r, None)
        block((rom.u32(0x1E65D6 + 4 * k) & 0xFFFFFF) - R, base, 0)
        m = rom.u32((rom.u32(TITLE_ROWS + 4 * k) & 0xFFFFFF) - R)
        for j in range(11):
            if m >> j & 1:
                rows.setdefault(base + j, [bytearray(b' ' * 10), False])[1] = True
    return rows


def credits(rom, good):
    tl = tile_set(rom, (0x2844C6, 0), (0x285348, 0x1BD), (0x28535A, 0x1BE))
    pal = lines_of(rom, 0x3E6098)
    sky = Plane(32, 32, 32)
    sky.map(rom, 0x288A46, tl)
    panel = Plane(32, 32)
    for y in range(32):
        panel.cell(tl[0x1BD], 10, y, 16)
        for x in range(11, 21):
            panel.cell(tl[0x1BE], x, y, 16)
    rows = credit_rows(rom)
    nrow = max(rows) + 24
    q = Plane(11, nrow)                             # (the panel's 80 pixels from x 80: black, orange, white codes)
    for r, (tx, ti) in rows.items():
        for x, c in enumerate(tx):
            if c != 32:
                q.cell(glyph(rom, c), 1 + x, r, 17 if not ti else 18)
    strip = q.px[:, 4:84]
    steps = []
    son = Anim(rom, 0x3E7661, 0xC4, 0x3B, [0, 7])
    parts = [Anim(rom, a, 0xC4, 0x48, p) for a, p in ((0x3E76E7, [0x207] * 2), (0x3E76FB, [0x208, 0x209]),
                                                          (0x3E7709, [0x20A, 0x20B]), (0x3E7717, [0x20C, 0x20D]))]
    V = dict(state='win', param=0, t42=12, e3=0, cx=-80, y=0, roll=0x906, wraps=0, u44=0, u47=0, u46=0)      # (the fields by their offsets)
    sy = bgx = back = 0
    jump = None
    i = 0
    thanks = None
    pose = None
    marks = {}
    fo = None
    while True:
        snd = [(0, 0x20)] if i == 0 else []
        blank = False
        s = V['state']

        def bob():
            V['t42'] -= 1
            if V['t42'] == 0:
                V['t42'], V['e3'] = 24, -V['e3']
        if i:
            if s == 'win' and V['param']:
                bob()
                V['cx'] += 2
                if V['cx'] == 4:
                    V['state'] = 'staff'
            elif s in ('staff', 'roll'):
                if s == 'staff':
                    V['e3'], V['state'] = -0x20, 'roll'
                    marks['roll'] = i
                bob()
                V['y'] -= 0xB0
                if (V['y'] >> 8) == -256:
                    V['y'], V['wraps'] = 0, V['wraps'] + 1
                V['roll'] -= 1
                if V['roll'] == 0:
                    V['state'] = 'out'
                    marks['rollend'] = i
            elif s == 'out':
                bob()
                V['cx'] -= 2
                if V['cx'] == -80:
                    V['state'], V['e3'] = 'cam', 0
            elif s == 'cam':
                V['cx'], V['n'] = None, V.get('n', 0) + 1
                if V['n'] == 1 + N1:
                    V['state'] = 'ld'
                    marks['cong'] = i
            elif s == 'ld':
                V['u44'], V['state'], V['cy'] = 1, 'in', -0xA0
                tl = dict(tl)
                tl.update(tile_set(rom, (0x28536C, 0xE8)))
                pal2 = dict(pal)
                pal2.update(lines_of(rom, 0x3E60AA))
                cong = Plane(32, 32)
                cong.map(rom, 0x288F16, tl)
            elif s == 'in':
                V['cy'] += 4
                if V['cy'] == 0:
                    V['state'] = 'arr'
                    V['n'] = N2
            if V['state'] == 'arr':
                V['n'] -= 1
                if V['n'] < 0:
                    V['u47'], V['t42'], V['state'] = 1, 30, 'wait'
            elif s == 'wait':
                V['t42'] -= 1
                if V['t42'] == 0:
                    V['state'] = 'pose'
            elif s == 'pose':
                V['u46'], V['state'] = 1, 'posel'
                blank = True
            elif s == 'posel':
                tl = dict(tl)
                tl.update(tile_set(rom, (0x286110 if good else 0x28560E, 0xE8)))
                lst = [rom.u32((0x1E616C if good else 0x1E6164) + 4 * j) for j in range(2)]
                pose = []
                for m in lst:
                    p = Plane(32, 32)
                    p.map(rom, m, tl)
                    pose.append(p)
                an = (0x3E7793, 0x3E77B7, 0x3E77D5) if good else (0x3E7781, 0x3E77A5, 0x3E77C9)
                ov = [Anim(rom, an[0], 0x50, 0x4C, [0x290, 0x291]), Anim(rom, an[1], 0x50, 0x4C, [0x292, 0x20D]),
                      Anim(rom, an[2], 0x50, 0x4C, [0x209] * 2)]
                marks['pose'] = i
                V['t43'], V['t42'], V['b'], V['state'] = 70, 10, 0, 'blink'
                s = 'blink'
            if s == 'blink':
                V['t43'] -= 1
                if V['t43'] == 0:
                    V['t42'], V['state'], s = 170, 'end', 'end'
                    thanks = Anim(rom, 0x3E77E1, 0x50, 0x9C, [0x29F] * 2)
                    marks['thanks'] = i
                else:
                    V['t42'] -= 1
                    if V['t42'] == 0:
                        V['t42'], V['b'] = 10, V['b'] ^ 1
            if s == 'end' and fo is None:
                V['t42'] -= 1
                if V['t42'] == 0:
                    fo = 0
                    marks['fade'] = i
        # the objects (drawn, then moved)
        spr = []
        if not V['u46']:
            if jump is None:
                son.step()
                spr = son.sprites()
                if V['u47']:
                    jump = 0
                else:
                    sy += V['e3']
                    if V['u44'] and 0x3B + (sy >> 8) != 0x63:
                        sy += 256
                    if son.x == 0x6C:
                        V['param'] = 1
                    if son.x != 0x20:
                        son.x -= 2
                    son.y = 0x3B + (sy >> 8)
            else:
                if jump == 0:
                    son.script(0x3E7673)
                    jx, jy, vx, vy, jump = son.x * 256 + 0x80, son.y << 8, 0x180, -0x4A0, 1
                son.step()
                spr = son.sprites()
                vy += 0x40
                jx, jy = jx + vx, jy + vy
                son.x, son.y = jx >> 8, jy >> 8
            for p in parts:
                p.step()
                spr += p.sprites()
                if not V['u47']:
                    p.x, p.y = son.x, son.y + 13
            back = V['u44']                         # (the sprites behind the words: SprFlags $10)
            bgx = bgx - 0x60
            if bgx >> 8 == -256:
                bgx = 0
        elif pose:
            back = 0
            for o in ov:
                o.step()
            if thanks:
                thanks.step()
                spr = thanks.sprites()
                if thanks.y != 0x4C:
                    thanks.y -= 1
            spr += [q for o in ov for q in o.sprites()]
        if fo is not None:
            fo += 1
        f = (0, max(0, 14 - i)) if fo is None else (0, min(15, fo))
        d = step(None, (sky, bgx >> 8, 0), spr, 0, f, snd, blank=blank, back=back)
        if V['state'] == 'in' or V['state'] in ('arr', 'wait', 'pose') or pose is None and V['u44']:
            d.update(p1=(cong, 0, V['cy']), st=1)
        elif pose:
            d.update(p1=(pose[V['b']], 0, 0), st=1)
        elif V['cx'] is not None:
            d.update(panel=V['cx'], roll=(-V['y'] >> 8) + 256 * V['wraps'], mark=V['state'])
        steps.append(d)
        if fo == 15:
            break
        i += 1
    for i in range(len(steps) - 1, 0, -1):          # (planes and sprites show with the next step's palettes)
        a, b = steps[i], steps[i - 1]
        steps[i] = dict(b, fade=a['fade'], snd=a['snd'])
    steps[0]['spr'] = []
    return dict(states=[pal, pal2], steps=steps, name='credits%d' % good, strip=strip, marks=marks)


def get_more(rom):
    """GET MORE CHAOS EMERALD!: Eggman, faded in and out (90 steps; A after the first 60)"""
    pal = lines_of(rom, 0x3E610C)
    p = Plane(32, 32)
    x, y = 3, 11
    for c in rom.b[0x1E61BE:0x1E61BE + 64]:
        if c == 0:
            break
        if c == 1:
            x, y = 3, y + 1
            continue
        if c != 32:
            p.cell(glyph(rom, c), x, y, 16)
        x += 1
    egg = Anim(rom, 0x3E77ED, 0x50, 0x50, [0x1D2, 0x1D3])
    steps = []
    for i in range(15 + 90 + 15):
        egg.step()
        f = max(0, 14 - i) if i < 105 else min(15, i - 104)
        steps.append(step((p, 0, 0), None, egg.sprites(), 0, (0, f)))
    return dict(states=[pal], steps=steps, name='getmore')


def docking(rom):
    """the scene before Chaotic Space (CSIntro_*): Eggman's craft comes to the big machine over the sea, sinks into it, its
    hatch shuts (five pictures of the map, 8 steps each); from black, back to black"""
    tl = tile_set(rom, (0x242B54, 0x10))
    pal = lines_of(rom, 0x3E800E)
    pal[48] = lines_of(rom, 0x39EC00)[48]          # (the level's: the horizon)
    ids = [rom.palette(rom.u16(0x1E8026 + 2 * i)) for i in range(3)]
    states = [pal]
    for c in ids:
        states.append(dict(pal))
        states[-1][0x14] = c
    sea = Plane(32, 32, 32)
    sea.map(rom, 0x250E5A, tl, 0, -7, 0, 0, 32, 32)   # (its camera 56 down)
    mech = Plane()
    mech.map(rom, 0x2518DE, tl, 7, 4)
    craft = Anim(rom, 0x3E55C5, -0x14, 0x24, [0x1ED, 0x1E7])
    egg = Anim(rom, 0x3E555F, -0x14, 0x24, [0x1D3, 0x1D2])
    jet = Anim(rom, 0x3E8354, 0x64, 0x50, [0x114] * 2)
    steps, i, n, cyc, st = [], 0, 0, 0, 0
    X, Y, vx, vy, turned, wait = -0x14 * 256, 0x24 * 256, 0x200, 0, 0, 0
    k = out = None
    while True:
        snd = [(0, 4), 0xAD] if i == 0 else []
        spr = []
        if k is None:                               # CSIntro_Craft, Egg
            if turned == 1:
                egg.script(0x3E834A)
                turned = 2
            craft.step()
            egg.step()
            for o in (craft, egg):
                o.x, o.y, o.flip = X >> 8, Y >> 8, bool(turned)
                spr += o.sprites()
            if not turned and X >> 8 == 0x64:
                vx, vy, turned, wait = 0, 0x80, 1, 8
                snd.append(0xAE)
            if wait:
                wait -= 1
            else:
                X, Y = X + vx, Y + vy
                if Y >> 8 == 0x3D:
                    k, wait = -2, 0
        else:                                       # CraftDn; CSIntro_Anim, Frame, End (Eggman stays, behind the hatch)
            egg.step()
            egg.y = Y >> 8
            spr = egg.sprites()
            if k == -2:
                snd.append(0xAF)
                k = -1
            elif k == -1:
                snd.append(0xB0)
                k, wait = 0, 8
            if k >= 0 and k < 5:
                wait -= 1
                if wait == 0:
                    mech = mech.copy()
                    mech.map(rom, rom.u32(0x1E802C + 4 * k), tl, 9, 4, 0, 0, 6, 3)
                    k, wait = k + 1, 8
                    if k == 5:
                        wait = 46
            elif k == 5:
                wait -= 1
                if wait == 0:
                    out = 0
                    k = 6
        jet.step()
        spr += jet.sprites()
        if i & 1:
            cyc = (cyc + 1) % 3
            st = 1 + cyc
        if out is not None:
            out += 1
        f = max(0, 14 - i) if out is None else min(15, out)
        steps.append(step((mech, 0, 0), (sea, 0, 0), spr, st, (0, f), snd, back={0x1ED, 0x1D3}))
        if f == 15 and i:
            break
        i += 1
    return dict(states=states, steps=steps, name='docking')
