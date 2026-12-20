"""English text in the STR movies (/MOVIE/*.STR).

Only the macroblocks that change are re-encoded (at the frame's own qscale); every
other macroblock keeps its original coefficients, so the picture around an edit is
bit-identical.  Each frame must still fit the video sectors it had.

EDR.STR (ending): the staff roll.  It scrolls up about 0.94 px per frame (sub-pixel)
from frame 369 until it fades to white (frames 2803..2810).  Text
sits in the column x >= 176; video windows sit to its left.  Each Japanese line is
cleared inside its own box (checked to hold nothing but the text and its shadow) and
the English line is drawn there in Liberation Sans Bold, 14.5 px at 73 % width with
0.25 px tracking, white with a 1 px grey drop shadow, all fitted (size, width,
tracking, offset from the line's centroid, grey levels) to the one Latin line of the roll
(FURANKI PUN IN SHEK, which stays as it is).  The square bullet of the section
heads is kept.
"""
import os, sys, struct, hashlib, json
sys.path.insert(0, os.path.dirname(__file__))
import numpy as np
from PIL import Image, ImageDraw, ImageFont
import mdec
import newlogo

HERE = os.path.dirname(os.path.abspath(__file__))
CREDIT_FONT = os.path.join(HERE, 'fonts', 'LiberationSans-Bold.ttf')
SS = 8                     # supersampling for text masks


# ---- text ------------------------------------------------------------------------
_fonts = {}


def font(path, px):
    k = (path, px)
    if k not in _fonts:
        _fonts[k] = ImageFont.truetype(path, px)
    return _fonts[k]


def text_hi(text, size, sx, track=0.0, path=CREDIT_FONT):
    """supersampled mask of `text`, row 0 = cap top (SS rows per output row)."""
    f = font(path, int(round(size * SS)))
    asc, desc = f.getmetrics()
    w = int(f.getlength(text) + len(text) * track * SS / sx) + 4 * SS
    im = Image.new('L', (w, asc + desc + 2 * SS), 0)
    d = ImageDraw.Draw(im)
    x = 0.0
    for ch in text:
        d.text((x, 0), ch, font=f, fill=255)
        x += f.getlength(ch) + track * SS / sx
    a = np.asarray(im, float) / 255
    return a[f.getbbox('H')[1]:]


def place(hi, sub, sx):
    """downsample a text_hi mask placed `sub`/SS of a row lower; x scaled by sx."""
    a = np.pad(hi, ((sub, (-(hi.shape[0] + sub)) % SS), (0, 0)))
    W = int(np.ceil(a.shape[1] * sx / SS)) + 1
    m = np.asarray(Image.fromarray((a * 255).astype(np.uint8)).resize((W, a.shape[0] // SS), Image.BOX), float) / 255
    rows = np.where(m.max(1) > 0.02)[0]
    return m[:rows[-1] + 1]


def put_text(Y, mask, x, y, fill, shadow, bg, sh=(1, 1)):
    """composite white text with a drop shadow onto Y at (x, y) = cap top-left."""
    H, W = Y.shape
    def blend(m, ox, oy, val):
        h, w = m.shape
        y0, x0 = max(0, oy), max(0, ox)
        y1, x1 = min(H, oy + h), min(W, ox + w)
        if y1 <= y0 or x1 <= x0:
            return
        mm = m[y0 - oy:y1 - oy, x0 - ox:x1 - ox]
        Y[y0:y1, x0:x1] = Y[y0:y1, x0:x1] * (1 - mm) + val * mm
    blend(mask, x + sh[0], y + sh[1], shadow)
    blend(mask, x, y, fill)


# ---- EDR staff roll --------------------------------------------------------------
# Every line moves linearly: its luminance centroid is at frame row  b - v * f  (fitted
# over the ~170 frames each line is on screen, residual < 0.12 px; the speed eases from
# 0.9403 to 0.9357 px per frame, so the text is drawn at fractional rows).  x0..x1: the
# Japanese line's columns; keep: columns below it are left alone (the square bullet);
# ex: where the English starts.
ROLL_END, ROLL_FADE = 2811, 2803
FURANKI = (1236.000, 0.938761)          # the Latin line (kept), for calibration
CREDITS = [
    #  b,          v,     x0,  x1, keep, ex, text
    (525.365, 0.940250, 177, 289, 187, 191, 'Chief Producers'),          # チーフプロデューサー
    (553.309, 0.940216, 191, 227, 0, 191, 'Makoto Asanuma'),              # 浅沼 誠
    (580.406, 0.940194, 191, 238, 0, 191, 'Tomoaki Imanishi'),            # 今西 智明
    (608.077, 0.940139, 190, 238, 0, 191, 'Hirofumi Inagaki'),            # 稲垣 浩文
    (648.686, 0.940004, 177, 256, 187, 188, 'Producer'),                  # プロデューサー
    (676.352, 0.939968, 191, 238, 0, 191, 'Takayuki Shindo'),             # 新藤 貴行
    (717.254, 0.939854, 177, 277, 187, 188, 'Game Production Staff'),     # ゲーム制作スタッフ
    (744.932, 0.939814, 190, 238, 0, 191, 'Naoki Akiyama'),               # 秋山 直樹
    (772.064, 0.939748, 191, 238, 0, 191, 'Keiichi Asai'),                # 浅井 恵一
    (799.441, 0.939688, 191, 238, 0, 191, 'Yasuhito Ide'),                # 井手 康仁
    (826.684, 0.939640, 191, 238, 0, 191, 'Takami Kubo'),                 # 久保 貴美
    (854.052, 0.939524, 191, 238, 0, 191, 'Takahiro Sawamura'),           # 澤村 崇公
    (881.313, 0.939478, 191, 238, 0, 191, 'Yasuko Kadoya'),               # 角屋 靖子
    (908.657, 0.939440, 190, 238, 0, 191, 'Hirokazu Tanaka'),             # 田中 博一
    (936.077, 0.939383, 190, 238, 0, 191, 'Satoshi Takayashiki'),         # 高屋敷 哲
    (963.330, 0.939356, 190, 238, 0, 191, 'Hiroyuki Nakatsukasa'),        # 中務 博之
    (990.852, 0.939319, 190, 238, 0, 191, 'Kazuhisa Higuchi'),            # 樋口 和久
    (1018.104, 0.939217, 191, 249, 0, 191, 'Shinichiro Fukunishi'),        # 福西 新一郎
    (1045.532, 0.939150, 190, 238, 0, 191, 'Nobuyoshi Yokota'),            # 横田 延良
    (1099.891, 0.939043, 191, 238, 0, 191, 'Hideki Ono'),                  # 小野 英樹
    (1127.704, 0.938993, 190, 238, 0, 191, 'Yoshihiro Koyama'),            # 小山 義広
    (1154.642, 0.938942, 191, 238, 0, 191, 'Yuta Goto'),                   # 後藤 憂太
    (1181.995, 0.938900, 191, 238, 0, 191, 'Mitsuhiro Hamada'),            # 濱田 光宏
    (1209.239, 0.938841, 191, 227, 0, 191, 'Hitoshi Saito'),               # 斉藤 仁
    (1263.643, 0.938712, 190, 238, 0, 191, 'Kumi Matsui'),                 # 松井 久美
    (1290.916, 0.938640, 190, 227, 0, 191, 'Atsushi Minowa'),             # 箕輪 敦
    (1318.358, 0.938582, 191, 238, 0, 191, 'Takashi Yoshida'),           # 吉田 貴司
    (1345.830, 0.938531, 191, 227, 0, 191, 'Osamu Watanabe'),            # 渡辺 治
    (1373.054, 0.938468, 191, 238, 0, 191, 'Hiroshi Watanabe'),          # 渡辺 紘史
    (1400.461, 0.938409, 191, 238, 0, 191, 'Koji Yamada'),               # 山田 耕治
    (1427.426, 0.938350, 191, 227, 0, 191, 'Takashi Ikeda'),             # 池田 崇
    (1454.708, 0.938312, 191, 238, 0, 191, 'Tadao Yoshikawa'),           # 吉川 忠男
    (1486.341, 0.938275, 177, 266, 0, 178, 'J-Works Ltd.'),              # (有)ジェイワークス
    (1516.314, 0.938171, 191, 227, 0, 191, 'Minoru Yamada'),             # 山田 稔
    (1543.111, 0.938084, 191, 238, 0, 191, 'Yuko Ishii'),                # 石井 祐子
    (1573.772, 0.938024, 177, 266, 0, 178, 'Arts Vision Inc.'),          # (株)アーツビジョン
    (1601.128, 0.937992, 191, 249, 0, 191, 'Masayoshi Kinouchi'),        # 木野内 正義
    (1641.928, 0.937909, 177, 229, 187, 188, 'Voice Cast'),              # 声の出演
    (1669.542, 0.937832, 190, 247, 0, 191, 'Minami Takayama'),           # 高山 みなみ
    (1696.625, 0.937774, 191, 238, 0, 191, 'Toshihide Tsuchiya'),        # 土屋 利秀
    (1723.732, 0.937744, 190, 238, 0, 191, 'Kenichi Suzumura'),          # 鈴村 健一
    (1751.053, 0.937683, 191, 246, 0, 191, 'Kaori Mizuhashi'),           # 水橋 かおり
    (1778.082, 0.937617, 191, 238, 0, 191, 'Masako Miura'),              # 三浦 雅子
    (1808.582, 0.937521, 177, 258, 0, 178, 'KY Projet Inc.'),            # (株)KY・プロジェ
    (1849.846, 0.937453, 177, 246, 187, 191, 'CG Movie'),                # CGムービー
    (1876.910, 0.937402, 177, 263, 0, 178, 'Tom Create Ltd.'),           # (有)トムクリエイト
    (1904.158, 0.937362, 190, 238, 0, 191, 'Yuji Yokoyama'),             # 横山 裕司
    (1931.170, 0.937306, 191, 238, 0, 191, 'Hirokazu Saito'),            # 斎藤 博一
    (1958.540, 0.937265, 190, 238, 0, 191, 'Masaomi Suzuki'),            # 鈴木 雅臣
    (1985.594, 0.937195, 190, 227, 0, 191, 'Shigeru Tanaka'),            # 田中 茂
    (2025.703, 0.937104, 177, 255, 187, 188, 'Marketing'),               # マーケティング
    (2049.100, 0.937049, 191, 238, 0, 191, 'Hirotaka Watanabe'),         # 渡辺 浩孝
    (2076.207, 0.936981, 191, 249, 0, 191, 'Takahiro Sasanoi'),          # 笹野井 隆広
    (2116.879, 0.936943, 177, 281, 187, 191, 'Special Thanks'),          # スペシャルサンクス
    (2144.167, 0.936836, 191, 238, 0, 191, 'Takekazu Hongo'),            # 本郷 武一
    (2171.418, 0.936759, 191, 249, 0, 191, 'Ayumi Horimura'),            # 堀村 有由文
    (2198.567, 0.936714, 191, 238, 0, 191, 'Kensuke Ota'),               # 太田 健介
    (2250.480, 0.936625, 177, 226, 0, 178, 'WiZ Inc.'),                  # (株)ウィズ
    (2277.731, 0.936538, 190, 238, 0, 191, 'Akihiro Yokoi'),             # 横井 昭裕
    (2305.230, 0.936513, 191, 247, 0, 191, 'Kenji Watanabe'),            # 渡辺 けんじ
    (2332.136, 0.936476, 191, 238, 0, 191, 'Makoto Kitagawara'),         # 北川原 真
    (2359.224, 0.936413, 191, 238, 0, 191, 'Akiyasu Nishimura'),         # 西村 明泰
    (2412.567, 0.936311, 190, 238, 0, 191, 'Yoshihiko Tomizawa'),        # 富沢 義彦
    (2465.813, 0.936219, 177, 263, 0, 178, 'Tom Create Ltd.'),           # (有)トムクリエイト
    (2492.839, 0.936121, 190, 227, 0, 191, 'Hitoshi Muto'),              # 武藤 仁
    (2519.767, 0.936031, 190, 238, 0, 191, 'Yoshiki Miyagi'),            # 宮城 嘉樹
    (2571.689, 0.935826, 190, 238, 0, 191, 'Toshihiro Suzuki'),          # 鈴木 敏弘
    (2598.603, 0.935754, 191, 238, 0, 191, 'Yoshiaki Orihara'),          # 折原 能章
    (2625.702, 0.935732, 190, 236, 0, 191, 'Mikiko Hara'),               # 原 みき子
]
ROLL_STYLE = dict(size=14.5, sx=0.73, track=0.25, fill=245.0, shadow=80.0, dy=-4.6)
HALF = 8                                 # rows cleared each side of a Japanese line's centroid


class RollText:
    """hi-res masks of the English lines, placed at fractional rows."""
    def __init__(self):
        s = ROLL_STYLE
        self.hi = [text_hi(t, s['size'], s['sx'], s['track']) for *_, t in CREDITS]
        self.cache = {}

    def mask(self, i, frac):
        k = (i, int(round(frac * SS)) % SS)
        if k not in self.cache:
            self.cache[k] = place(self.hi[i], k[1], ROLL_STYLE['sx'])
        return self.cache[k]


def edit_roll(f, Y, U, V, rt, log=None):
    """Edit frame f of EDR in place (Y 176x320, U/V 88x160); returns the dirty macroblocks."""
    H, W = Y.shape
    if f >= ROLL_END:
        return set()
    bg = 0.0 if f < ROLL_FADE else float(np.median(Y[:, 300:]))
    dirty = set()
    s = ROLL_STYLE
    for i, (b, v, x0, x1, keep, ex, text) in enumerate(CREDITS):
        c = b - v * f
        if c + HALF < 0 or c - HALF >= H:
            continue
        a0, a1 = int(np.floor(c - HALF)), int(np.ceil(c + HALF))
        r0, r1 = max(0, a0), min(H, a1 + 1)
        bx0, bx1 = max(x0 - 1, keep, 176), min(W, x1 + 3)
        if r1 > r0:
            cx0 = (bx0 + 3) // 2                       # chroma: clear of a window's colour bleed
            cu = np.abs(U[r0 // 2:(r1 + 1) // 2, cx0:(bx1 + 1) // 2] - 128).max()
            cv = np.abs(V[r0 // 2:(r1 + 1) // 2, cx0:(bx1 + 1) // 2] - 128).max()
            if log is not None and max(cu, cv) > 12:    # colour = not our grey text
                log.append('EDR frame %d line %d: colour %.0f in the cleared box' % (f, i, max(cu, cv)))
            Y[r0:r1, bx0:bx1] = bg
            U[r0 // 2:(r1 + 1) // 2, cx0:(bx1 + 1) // 2] = 128
            V[r0 // 2:(r1 + 1) // 2, cx0:(bx1 + 1) // 2] = 128
        top = c + s['dy']
        iy = int(np.floor(top)); m = rt.mask(i, top - iy)
        put_text(Y, m, ex, iy, s['fill'], s['shadow'], bg)
        t0, t1 = min(a0, iy), max(a1, iy + m.shape[0] + 2)
        tx1 = max(bx1, ex + m.shape[1] + 2)
        for my in range(max(0, t0) // 16, min(H - 1, t1) // 16 + 1):
            for mx in range(bx0 // 16, min(W - 1, tx1) // 16 + 1):
                dirty.add((mx, my))
    return dirty


# ---- movie rewriting -----------------------------------------------------------
def decode_mbs(q, ver, mbs, w, h):
    return mdec.decode_yuv(q, ver, mbs, w, h)


def rewrite(raw, editor, log=None, frames=None):
    """raw: STR sectors; editor(f, Y, U, V) -> dirty MB set.  Returns new raw bytes."""
    s = mdec.Str(raw)
    editor.raw = raw
    w, h = s.w, s.h
    order = mdec.mb_order(w, h)
    index = {xy: i for i, xy in enumerate(order)}
    nchanged = 0
    if frames is None:
        frames = sorted(s.frames)
        if getattr(editor, 'frames', None) is not None:     # the editor's own range
            frames = [f for f in frames if f in editor.frames]
    for f in frames:
        d = s.frame_data(f)
        q, ver, mbs, _ = mdec.parse_frame(d, w, h)
        Y, U, V = mdec.decode_yuv(q, ver, mbs, w, h)
        Y0 = Y.copy()
        dirty = editor(f, Y, U, V)
        if not dirty:
            continue
        new = [list(mb) for mb in mbs]
        enc = {xy: mdec.encode_mb(Y, U, V, xy[0], xy[1], q, ver, 0.0) for xy in dirty}
        for xy, mb in enc.items():
            new[index[xy]] = mb
        data = mdec.emit_frame(q, ver, new)
        # too big: first drop +-1 levels at the highest frequencies (zigzag >= cut), spread
        # over every block of the frame, cut lowered step by step (the gentlest loss: the
        # picture's finest grain, evenly); then a dead zone on the edited blocks
        cut = 64
        while len(data) > s.capacity(f) and cut > 32:
            cut -= 4
            for i in range(len(new)):
                src = enc[order[i]] if order[i] in enc else mbs[i]
                new[i] = [(dc, _trim(acs, cut)) for dc, acs in src]
            data = mdec.emit_frame(q, ver, new)
        dz = 0.0
        if len(data) > s.capacity(f):
            for dz in (1.5, 2, 2.5, 3, 4, 5, 6, 8, 10, 12, 16, 20, 24, 32, 40, 48):
                for xy in dirty:
                    new[index[xy]] = mdec.encode_mb(Y, U, V, xy[0], xy[1], q, ver, dz)
                data = mdec.emit_frame(q, ver, new)
                if len(data) <= s.capacity(f):
                    break
        assert len(data) <= s.capacity(f), (f, len(data), s.capacity(f))
        if log is not None and cut < 64:
            log.append('frame %d: +-1 levels above coefficient %d dropped to fit' % (f, cut))
        if log is not None and dz > 0:
            log.append('frame %d: dead zone %.1f to fit' % (f, dz))
        s.put_frame(f, data)
        nchanged += 1
    return bytes(s.raw), nchanged


# ---- EDR closing card: 制作 / バンダイ -> Produced by / BANDAI ------------------------
# White text centred on a flat background that fades from white to black, then the text
# fades out (frames ~3326..3440).  Per frame the background level and the text level
# are measured on the original and the English is drawn with the same two levels.
CARD = dict(frames=(3300, 3445), box=(124, 66, 198, 103),
            ref=3400,                                    # frame with the text at full white
            lines=[('Produced by', 9.0, 0.86, 0.3, 70, 160), ('BANDAI', 15.0, 0.84, 0.6, 84, 160.5)])
# lines: text, cap height (px), width scale, tracking, cap-top row, centre x


class Card:
    def __init__(self):
        self.masks = []
        for text, cap, sx, tr, top, cx in CARD['lines']:
            size = cap / _cap_ratio(CREDIT_FONT)
            m = place(text_hi(text, size, sx, tr), 0, sx)
            self.masks.append((m, int(round(cx - m.shape[1] / 2)), top))
        self.ref = None


def _cap_ratio(path):
    f = font(path, 1000)
    b = f.getbbox('H')
    return (b[3] - b[1]) / 1000.0


def edit_card(f, Y, U, V, card, ref_mask):
    a, b = CARD['frames']
    if not a <= f < b:
        return set()
    x0, y0, x1, y1 = CARD['box']
    out = np.ones(Y.shape, bool); out[y0:y1, x0:x1] = False
    bg = float(np.median(Y[out]))
    txt = float(np.percentile(Y[ref_mask], 90))
    if abs(txt - bg) < 3:
        return set()
    txt = min(txt, 255.0)
    Y[y0:y1, x0:x1] = bg
    U[y0 // 2:y1 // 2, x0 // 2:x1 // 2] = np.median(U)
    V[y0 // 2:y1 // 2, x0 // 2:x1 // 2] = np.median(V)
    for m, x, top in card.masks:
        h, w = m.shape
        Y[top:top + h, x:x + w] = Y[top:top + h, x:x + w] * (1 - m) + txt * m
    return {(mx, my) for mx in range(x0 // 16, (x1 - 1) // 16 + 1) for my in range(y0 // 16, (y1 - 1) // 16 + 1)}


# ---- logo: デジモンワールド -> DIGIMON WORLD ----------------------------------------
# Same design as the English start-screen logo (title.py): one line of Inter Black with
# the original's backward slant, the red DIGIMONWORLD line dropped.  The movie logo is
# layered (measured outward from the tile fill): white ring 2 px, black ring 3 px, a thin
# white border, black.  The English fill copies the original tile pixels from the same row
# at the same tile phase (period 8 px), so the tiles and the top-to-bottom gradient carry
# over.  Built at 4x and box-filtered to the frame at the logo's sub-pixel position.
LS = 4
INTER_BLACK = '/usr/share/fonts/opentype/inter/Inter-Black.otf'


def logo_mask_hi(text, box, shear, track=0.04, path=INTER_BLACK):
    x0, y0, x1, y1 = box
    f = ImageFont.truetype(path, 240)
    tr = track * 240
    l, t, r, b = f.getbbox(text)
    im = Image.new('L', (int(f.getlength(text) + tr * len(text)) + 80 + int(abs(shear) * (b - t)), b - t + 40), 0)
    d = ImageDraw.Draw(im)
    x = 20 - l + max(0, shear) * (b - t)
    for ch in text:
        d.text((x, 20 - t), ch, font=f, fill=255)
        x += f.getlength(ch) + tr
    if shear:
        im = im.transform(im.size, Image.AFFINE, (1, shear, -shear * im.height, 0, 1, 0), Image.BICUBIC)
    im = im.crop(im.getbbox())
    bh, bw = (y1 - y0) * LS, (x1 - x0) * LS
    w = min(bw, round(im.width * bh / im.height))
    a = np.asarray(im.resize((w, bh), Image.LANCZOS), float) / 255
    return a, x0 * LS + (bw - w) // 2, y0 * LS


def logo_sprite(rgb, fill, box, shear, rings, period=8, white=235.0, border=225.0):
    """English logo at LS x the frame grid: (rgb_hi float HxWx3, cover_hi) for the frame's
    full width and the rows of `rgb`.  fill: the original tile-fill mask (for the texture)."""
    from scipy.ndimage import distance_transform_edt as edt, binary_erosion
    H, W = fill.shape
    fill = binary_erosion(fill)            # inner tile pixels only (edges are blurred into the ring)
    a, ox, oy = logo_mask_hi('DIGIMON WORLD', box, shear)
    M = np.zeros((H * LS, W * LS)); M[oy:oy + a.shape[0], ox:ox + a.shape[1]] = a
    m = M >= 0.5
    d = edt(~m) / LS                       # distance from the letters, in frame pixels
    w_white, w_black, w_border = rings
    # tile texture on the frame grid: same row, same phase
    T = np.zeros((H, W, 3))
    for y in range(H):
        for dy in (0, -period, period, -2 * period, 2 * period, -3 * period, 3 * period):
            yy = y + dy
            if 0 <= yy < H and fill[yy].sum() > 8:
                xs = np.nonzero(fill[yy])[0]
                for x in range(W):
                    c = xs[(xs - x) % period == 0]
                    T[y, x] = rgb[yy, c[np.argmin(np.abs(c - x))]] if len(c) else rgb[yy, xs[np.argmin(np.abs(xs - x))]]
                break
    Thi = T.repeat(LS, 0).repeat(LS, 1)
    out = np.zeros((H * LS, W * LS, 3))
    out[m] = Thi[m]
    ring = (~m) & (d <= w_white)
    out[ring] = white
    r2 = w_white + w_black
    brd = (d > r2) & (d <= r2 + w_border)
    out[brd] = border
    cover = d <= r2 + w_border
    return out, cover


def down(hi, sub):
    """box-filter a LS x image to the frame grid after moving it `sub`/LS rows down."""
    if sub:
        hi = np.concatenate([np.zeros((sub,) + hi.shape[1:]), hi[:-sub]]) if sub > 0 else \
             np.concatenate([hi[-sub:], np.zeros((-sub,) + hi.shape[1:])])
    H, W = hi.shape[0] // LS, hi.shape[1] // LS
    return hi.reshape(H, LS, W, LS, *hi.shape[2:]).mean(axis=(1, 3))


# EDR opening: the logo scrolls up over black, centroid row 252.323 - 0.940744 f
# (residual 0.07 px), visible frames 37..320.  Reference frame 180: logo rows 38..131.
# The DIGIMON WORLD logo (newlogo.py) takes its place: letters as wide as the katakana
# plate (250 px), centred on the same point, moving with it at sub-pixel precision.
EDR_LOGO = dict(frames=(30, 325), ref=180, v=0.940744, rows=(38, 131), width=250, cx=160.0)


class MovingLogo:
    """The DIGIMON WORLD logo over black, scrolled with the original's measured motion."""
    def __init__(self, raw, cfg):
        self.cfg = cfg
        self.cache = {}

    def sprite(self, cy):
        """the logo centred at row cy, at 1/8-px steps (cached per phase)."""
        n = int(np.floor(cy)); k = int(round((cy - n) * 8))
        if k == 8:
            n, k = n + 1, 0
        if k not in self.cache:
            self.cache[k] = newlogo.place(self.cfg['width'], self.cfg['cx'], 100.0 + k / 8.0)
        rgba, x0, y0 = self.cache[k]
        return rgba, x0, y0 + n - 100

    def draw(self, f, Y, U, V):
        c = self.cfg
        dy = -c['v'] * (f - c['ref'])
        H, W = Y.shape
        cy = (c['rows'][0] + c['rows'][1]) / 2.0 + dy
        rgba, x0, y0 = self.sprite(cy)
        r0 = min(int(np.floor(c['rows'][0] + dy)) - 3, y0)
        r1 = max(int(np.ceil(c['rows'][1] + dy)) + 4, y0 + rgba.shape[0])
        r0 -= r0 % 2; r1 += r1 % 2
        a, b = max(0, r0), min(H, r1)
        if a >= b:
            return set()
        rgb = np.zeros((b - a, W, 3))
        newlogo.composite(rgb, rgba, x0, y0 - a)
        yy, uu, vv = mdec.rgb_to_yuv(rgb)
        Y[a:b] = yy; U[a // 2:b // 2] = uu; V[a // 2:b // 2] = vv
        return {(mx, my) for mx in range(W // 16) for my in range(a // 16, (b - 1) // 16 + 1)}


def rgb_to_yuv_full(rgb):
    return mdec.rgb_to_yuv(rgb)


def _trim(acs, cut):
    """drop +-1 AC levels at zigzag index >= cut (runs re-joined)."""
    out = []; i = 0; carry = 0
    for a in acs:
        run, lev = a[0], a[1]
        i += run + 1
        if i >= cut and abs(lev) == 1:
            carry += run + 1
            continue
        out.append((run + carry, lev)); carry = 0
    return out


def edr_editor(log=None):
    rt = RollText()
    card = Card()
    state = {}
    def ed(f, Y, U, V):
        d = set()
        if EDR_LOGO['frames'][0] <= f < EDR_LOGO['frames'][1]:
            if 'logo' not in state:
                state['logo'] = MovingLogo(ed.raw, EDR_LOGO)
            d |= state['logo'].draw(f, Y, U, V)
        if COLISEUM['frames'][0] <= f < COLISEUM['frames'][1]:
            if 'col' not in state:
                state['col'] = ColiseumSign(ed.raw)
            d |= state['col'].draw(f, Y, U, V)
        d |= edit_roll(f, Y, U, V, rt, log)
        if CARD['frames'][0] <= f < CARD['frames'][1]:
            if 'ref' not in state:
                state['ref'] = state_ref()
            d |= edit_card(f, Y, U, V, card, state['ref'])
        return d
    def state_ref():
        # the glyph pixels of the Japanese card, from the reference frame
        s = mdec.Str(ed.raw)
        q, ver, mbs, _ = mdec.parse_frame(s.frame_data(CARD['ref']), s.w, s.h)
        Yr = mdec.decode_yuv(q, ver, mbs, s.w, s.h)[0]
        x0, y0, x1, y1 = CARD['box']
        m = np.zeros(Yr.shape, bool); m[y0:y1, x0:x1] = Yr[y0:y1, x0:x1] > 200
        return m
    return ed


# ---- EDR: the Coliseum's neon sign コロシアム -> COLISEUM ------------------------------
# A held shot (frames 2669..2787): the sign is still, two Digimon heads in front of it
# bob between two poses (frames alternate), and the whole shot fades in (2669..2698)
# and out (2760..2787) linearly.  The English sign is built once per pose on that pose's
# full-brightness frame and laid on every frame as the difference from the original
# pose, scaled by the frame's brightness (least squares against the pose), so the fade
# and anything else in the frame carry through.  The heads: the thick yellow core
# (5x5 opening of the yellow pixels) grown 2 px through yellow (not orange) pixels.
# The letters: the map signs' neon tubes (mapsigns.neon_tubes) in the original's
# colour ramp (yellow core, orange, red, dark red), on the sign's quad.
COLISEUM = dict(frames=(2669, 2788), poses=(2700, 2699), box=(48, 36, 132, 72))


def _head_mask(sub):
    from scipy import ndimage as nd
    r, g, b = sub[..., 0], sub[..., 1], sub[..., 2]
    yel = (r > 110) & (g > 0.6 * r) & (b < 0.9 * g)
    head = nd.binary_opening(yel, structure=np.ones((5, 5)))
    for _ in range(2):
        head |= nd.binary_dilation(head) & (g > 0.72 * r) & (r > 90)
    return nd.binary_fill_holes(head)


def coliseum_sign(sub, heads):
    """sub: the sign's box (rgb float) at full brightness; returns (new, touched)."""
    import mapsigns
    from mapsigns import Geom, neon_tubes, dilate
    x0, y0, x1, y1 = COLISEUM['box']
    r, g, b = sub[..., 0], sub[..., 1], sub[..., 2]
    yy, xx = np.mgrid[y0:y1, x0:x1]
    green = (g > 110) & (r < 170) & (g > b + 30)                 # the sign's tube frame
    inner = mapsigns.in_quad(xx, yy, [(55.5, 44), (124.5, 42), (124.5, 61), (55.5, 63)]) & ~green
    warm = ((r > 90) & (r - b > 40)) | ((r > 150) & (g > 120) & (b < 140) & ~green)
    erase = dilate(warm, 1) & inner & ~heads
    clean = inner & ~dilate(warm, 1) & ~heads
    bgc = np.median(sub[clean], 0) if clean.sum() > 5 else np.array([20, 10, 30.])
    bg = sub.copy(); bg[erase] = bgc
    geom = Geom([(57, 45.5), (123, 43.5), (123, 59.5), (57, 61.5)])
    k = geom.h / 33
    d, dg, _ = neon_tubes('COLISEUM', geom, (x0, y0, x1, y1), 8.0 * k, 26.5 * k, 7.0 * k * 0.9, ss=4, drop=0.35)
    ss = 4
    bgs = np.repeat(np.repeat(bg, ss, 0), ss, 1)
    h = 0.5
    ramp = [(1.0 * h, (250, 170, 40)), (1.8 * h, (240, 110, 40)), (2.6 * h, (240, 64, 48)), (3.3 * h, (232, 48, 40)),
            (4.0 * h, (144, 32, 24)), (4.8 * h, (96, 32, 32)), (5.6 * h, (56, 36, 32)), (6.3 * h, None)]
    col = bgs.copy()
    for (k0, c0), (k1, c1) in zip(ramp, ramp[1:]):
        sel = (dg > k0) & (dg <= k1); t = ((dg - k0) / (k1 - k0))[..., None]
        c1_ = bgs if c1 is None else np.array(c1, float)
        col = np.where(sel[..., None], np.maximum(bgs, np.array(c0, float) * (1 - t) + c1_ * t), col)
    col = np.where((dg <= ramp[0][0])[..., None], np.array(ramp[0][1], float), col)
    core = np.clip((1.0 - d) / 0.35, 0, 1)[..., None]
    col = col * (1 - core) + np.array((250, 240, 60), float) * core
    out = col.reshape(y1 - y0, ss, x1 - x0, ss, 3).mean((1, 3))
    inq = mapsigns.in_quad(xx, yy, [(56, 44), (124, 42), (124, 61), (56, 63)])
    touched = (erase | (np.abs(out - bg).sum(-1) > 4)) & inq & ~heads & ~green
    new = sub.copy(); new[touched] = out[touched]
    return new, touched


class ColiseumSign:
    def __init__(self, raw):
        st = mdec.Str(raw)
        x0, y0, x1, y1 = COLISEUM['box']
        self.poses = []
        for f in COLISEUM['poses']:
            q, ver, mbs, _ = mdec.parse_frame(st.frame_data(f), st.w, st.h)
            Y, U, V = mdec.decode_yuv(q, ver, mbs, st.w, st.h)
            sub = mdec.yuv_to_rgb(Y.clip(0, 255), U.clip(0, 255), V.clip(0, 255)).astype(float)[y0:y1, x0:x1]
            new, touched = coliseum_sign(sub, _head_mask(sub))
            self.poses.append((sub, new - sub, touched))

    def draw(self, f, Y, U, V):
        x0, y0, x1, y1 = COLISEUM['box']
        rgb = mdec.yuv_to_rgb(Y.clip(0, 255), U.clip(0, 255), V.clip(0, 255)).astype(float)
        sub = rgb[y0:y1, x0:x1]
        best = None
        for o, dlt, t in self.poses:
            k = float((sub * o).sum() / max((o * o).sum(), 1e-6))
            e = float(np.abs(sub - k * o).mean())
            if best is None or e < best[0]:
                best = (e, k, dlt, t)
        _, k, dlt, t = best
        if k < 0.02:
            return set()
        sub[t] = np.clip(sub[t] + k * dlt[t], 0, 255)
        rgb[y0:y1, x0:x1] = sub
        ch = np.zeros(Y.shape, bool); ch[y0:y1, x0:x1] = t
        y2, u2, v2 = mdec.rgb_to_yuv(rgb)
        H, W = Y.shape
        Y[ch] = y2[ch]
        cc = ch.reshape(H // 2, 2, W // 2, 2).any((1, 3))
        U[cc] = u2[cc]; V[cc] = v2[cc]
        return dirty_mbs(ch)


def dirty_mbs(ch):
    """the macroblocks (mx, my) holding any changed pixel (a chroma sample covers 2x2
    pixels, which never straddle a macroblock)."""
    H, W = ch.shape
    m = ch.reshape(H // 16, 16, W // 16, 16).any((1, 3))
    return {(int(mx), int(my)) for my, mx in zip(*np.nonzero(m))}


def op1_editor(log=None):
    import fmv_op1
    return fmv_op1.op1_editor(log)


def op2_editor(log=None):
    import fmv_op2
    return fmv_op2.op2_editor(log)


MOVIES = {
    '/MOVIE/EDR.STR': edr_editor,
    '/MOVIE/OP1.STR': op1_editor,
    '/MOVIE/OP2.STR': op2_editor,
}


def _src_hash():
    h = hashlib.sha1()
    import fmv_op1, fmv_op2, titlebg
    import mapsigns
    for p in (__file__, mdec.__file__, CREDIT_FONT, newlogo.__file__, newlogo.ART, fmv_op1.__file__,
              fmv_op2.__file__, fmv_op2.IPAG, fmv_op2.NOTE_FONT, fmv_op2.NOTE_DATA,
              titlebg.__file__, mapsigns.__file__):
        h.update(open(p, 'rb').read())
    return h.hexdigest()[:16]


def apply(img, cache_dir=None, log=None):
    """Rewrite the edited movies' sectors in the disc image (video sectors only)."""
    done = []
    for path, mk in MOVIES.items():
        _, _, lba, size = img.files[path]
        n = size // 2048
        raw = bytes(img.img[lba * mdec.SECT:(lba + n) * mdec.SECT])
        key = hashlib.sha1(raw).hexdigest()[:16] + '-' + _src_hash()
        cp = os.path.join(cache_dir, path.strip('/').replace('/', '_') + '.' + key) if cache_dir else None
        if cp and os.path.exists(cp):
            new = open(cp, 'rb').read()
        else:
            new, _ = rewrite(raw, mk(log), log)
            if cp:
                os.makedirs(cache_dir, exist_ok=True)
                open(cp, 'wb').write(new)
        for i in range(n):
            o = (lba + i) * mdec.SECT
            a, b = raw[i * mdec.SECT:(i + 1) * mdec.SECT], new[i * mdec.SECT:(i + 1) * mdec.SECT]
            if a != b:
                img._write_sector(lba + i, b[24:24 + 2048], b[16:24])
        done.append(path)
    return done
