"""A picture tour: the original and the port held at every place of a level that has objects, the pictures compared cell
by cell (the best match over a few steps, so that animation phases do not count).
    python3 tools/spa/test/pictour.py LEVEL OUT.png [--rom ROM] [--max N] [--top N] [--at X,Y_X,Y..] [--pals]
OUT: the worst places, the original / the port / the cells that differ, side by side; a line for each place."""
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from orig import *
from PIL import Image, ImageDraw
import numpy as np
a = sys.argv
opt = lambda n, d: a[a.index(n) + 1] if n in a else d
lv, out = int(a[1]), a[2]
sys.path.insert(0, os.path.join(ROOT, 'tools', 'spa'))
import rom as RM
r = RM.Rom(NGC)
t = r.ptr(0x19F796 + 4 * lv)                                    # (LvlObjList: a list a screen)
places = {}
for off in {r.u16(t + 2 + 2 * k) for k in range(r.b[t] * r.b[t + 1])} - {0}:
    q = t + 2 + off
    for j in range(r.b[q + 1]):
        x, y = r.u16(q + 4 + 10 * j), r.u16(q + 6 + 10 * j)
        places.setdefault((x // 112, y // 96), []).append((x, y))
P = [(sum(q[0] for q in v) // len(v), sum(q[1] for q in v) // len(v)) for k, v in sorted(places.items())]
if '--at' in a:
    P = [tuple(map(int, q.split(','))) for q in opt('--at', '').split('_')]
P = P[:int(opt('--max', 9999))]


def start():
    global o, p, e, R, x, y
    for q in (globals().get('o'), globals().get('p')):
        if q: q.e.p.kill()
    o, p = Orig(lv, 120), Port(opt('--rom', ROOT + '/build/spa.gbc'), lv, 120)
    e, R = p.e, p.R
    g = o.mem(GTIMER, 2)
    e.P(0, R['g_timer'], g.hex())
    if lv in (9, 10, 11):
        e.P(0, R['ctr_a'], o.mem(0x6930, 4).hex())
    q = o.mem(0x6708, 0x50)
    x, y = val(q, 0x12, 2), val(q, 0x16, 2)


def put(X, Y):
    h, hy = '%02X%02X' % (X & 255, X >> 8), '%02X%02X' % (Y & 255, Y >> 8)
    for off, v in ((0x11, '00'), (0x12, h), (0x15, '00'), (0x16, hy), (0x18, '000000000000'), (0x3A, hy), (0x3E, '7800')):
        i = 0x6708 + off - 0x4000
        o.e.P(i >> 12, 0xD000 + (i & 0xFFF), v)
        e.P(0, 0xC400 + off, v)


def step():
    t = o.time()
    for _ in range(12):
        o.step('')
        if o.time() != t:
            break
    for _ in range(40):
        if p.time() >= o.time():
            break
        e.f(1, '-')
    p.t, p.k = e.r(R['fc_tick'], 1)[0], e.r(R['pre_f'], 1)[0]
    return o.time() < t or o.mem(0x67AE)[0] or e.r(R['death'], 1)[0]


def pics():
    n = ROOT + '/build/pt%d_' % os.getpid()
    o.e.shot(n + '1.png', 1); e.shot(n + '2.png', 1)
    im = [np.asarray(Image.open(n + '%d.png' % j).convert('RGB')).astype(int)[:144] for j in (1, 2)]
    return im


start()
res = []
todo = [(X, Y, 0) for X, Y in P]                                    # (killed on the way: another way: 1 Y first, 2 X first)
while todo:
    X, Y, way = todo.pop(0)
    dead, held = False, 0
    for i in range(900):
        q = o.mem(0x6708, 0x50)                                     # (held by an object, a jump of 128 on being let go
        ox, oy = val(q, 0x12, 2), val(q, 0x16, 2)                   #   would turn the original's camera round: from there)
        if i and max(abs(ox - x), abs(oy - y)) > 40:
            x, y, held = ox, oy, held + 1
            if held > 60:
                dead = True
                break
        ox, oy = x, y
        if way != 1 or oy == Y: x += max(-12, min(12, X - x))
        if way != 2 or ox == X: y += max(-12, min(12, Y - y))
        put(x, y)
        if step():
            dead = True
            break
        if (x, y) == (X, Y):
            c = (o.mem(CAMERA, 4), e.r(R['scam_x'], 2) + e.r(R['scam_y'], 2))
            if c == globals().get('C0'):
                same += 1
            else:
                same = 0
            C0 = c
            if same > 6:
                break
    if dead:
        start()
        if way < 2: todo.insert(0, (X, Y, way + 1))
        else: print('%5d,%5d: killed on every way' % (X, Y), flush=True)
        continue
    A, B = [], []
    for i in range(8):
        put(x, y)
        if step(): break
        u, v = pics(); A.append(u); B.append(v)
    if len(A) < 8:
        start()
        print('%5d,%5d: killed there' % (X, Y), flush=True)
        continue
    # a cell's score: the least mean difference between any two of the steps' pictures
    # (held in the air he falls a little between the steps: each pair at its best shift of up to 6 pixels)
    best = np.full((18, 20), 999.0)
    sh = {}
    for iu, u in enumerate(A):
        for v in B:
            m = min(((np.abs(u[8 + dy:136 + dy, 8 + dx:152 + dx] - v[8:136, 8:152])[::2, ::2].mean(), abs(dx) + abs(dy), dx, dy)
                     for dy in range(-6, 7) for dx in range(-2, 3)))
            dx, dy = m[2:]
            sh[dx, dy] = sh.get((dx, dy), 0) + 1
            w = np.pad(u, ((8, 8), (8, 8), (0, 0)), mode='edge')[8 + dy:152 + dy, 8 + dx:168 + dx]
            d = np.abs(w - v).mean(axis=2)
            d[:max(0, -dy)] = 0; d[144 - max(0, dy):] = 0; d[:, :max(0, -dx)] = 0; d[:, 160 - max(0, dx):] = 0
            d = d.reshape(18, 8, 20, 8).mean(axis=(1, 3))
            best = np.minimum(best, d)
    best[:4, :6] = 0                                                # (the HUD)
    best[16:, :4] = 0
    cx, cy = val(o.mem(CAMERA, 4), 0, 2), val(o.mem(CAMERA, 4), 2, 2)
    px, py = (X - cx) // 8, (cy - Y) // 8                           # (Sonic, blinking)
    best[max(0, py - 3):py + 5, max(0, px - 3):px + 4] = 0
    bad = best > 40
    s = float((best * bad).sum())
    print('%5d,%5d: %3d cells, score %5d' % (X, Y, bad.sum(), s), flush=True)
    res.append((s, X, Y, A[-1], B[-1], bad))
    if '--pals' in a:                                               # (the object palettes: id and count, each object's slots)
        q = e.r(R['pal_ids'], 12)
        print('   slots', ['%04X x%d' % (val(q, 3 * k, 2), q[3 * k + 2]) for k in range(4)])
        for i in range(28):
            q = e.R(4, 0xD100 + 128 * i, 0x30)
            if q[1]: print('   object %d prog %02X:%04X at %d,%d slots %02X %02X' % (i, q[2], val(q, 0, 2), val(q, 0x12, 2), val(q, 0x16, 2), q[0x27], q[0x28]))
res.sort(key=lambda t: -t[0])
top = [t for t in res if t[0] > 0 or "--at" in a][:int(opt('--top', 12))]
W = Image.new('RGB', (2 * 490, max(1, (len(top) + 1) // 2) * 160), (255, 0, 255))
for i, (s, X, Y, u, v, bad) in enumerate(top):
    X0, Y0 = i % 2 * 490, i // 2 * 160
    for j, m in enumerate((u, v)):
        W.paste(Image.fromarray(m.astype('uint8')), (X0 + j * 162, Y0 + 12))
    m = Image.fromarray(v.astype('uint8') // 3); d = ImageDraw.Draw(m)
    for cy in range(18):
        for cx in range(20):
            if bad[cy, cx]: d.rectangle((cx * 8, cy * 8, cx * 8 + 7, cy * 8 + 7), outline=(255, 255, 0))
    W.paste(m, (X0 + 324, Y0 + 12))
    ImageDraw.Draw(W).text((X0 + 2, Y0), '%d,%d  %d' % (X, Y, s), fill=(0, 0, 0))
W.save(out)
