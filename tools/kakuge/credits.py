"""Staff roll (GAME.DAT file 282): eight 256x256 pages of anti-aliased white
text. Pages 0-2 and 3-7 are two continuous strips (lines straddle page
edges). Every Japanese line is redrawn in English on its original band:
headings centred, name rows in the original two columns (centred near x 82
and x 166), voice-cast rows aligned on the colon as in the original. Lines
already in Latin letters (STAFF, ZEN, SMC, (C)BROCCOLI, OUTBACK, D.A.S.T and
the copyright line) are left as drawn.

Japanese names keep family-name-first order (see docs/glossary-kakuge.md,
which also lists the readings and marks the uncertain ones).
"""
STRIPS = {'A': [0, 1, 2], 'B': [3, 4, 5, 6, 7]}
FONT = 'Inter-Medium.otf'
SIZE = 11
RAMP = [13, 12, 11, 10, 9, 8, 7, 6, 5, 4, 3, 0]   # dark edge ... white
BG = 14
LEFT, RIGHT, MID = 64, 180, 122     # two name columns, centred line

# (strip, band top, band bottom, items); an item is (text, centre x) or
# ('voice', role, name). None keeps the band as drawn.
LINES = [
    ('A', 4, 15, [('"Kakuge Yarou - Fighting Game Creator"', 126)]),
    ('A', 45, 53, None),                                   # STAFF
    ('A', 91, 102, [('Producer', MID)]),
    ('A', 108, 119, [('Watanabe Yasushi', MID)]),
    ('A', 140, 150, [('Director / Game Design', MID)]),
    ('A', 156, 166, [('Fukushi Mitsuaki', MID)]),
    ('A', 187, 198, [('Programming', MID)]),
    ('A', 204, 215, [('Yone Ken', MID)]),
    ('A', 237, 245, None),                                 # CG
    ('A', 252, 263, [('Utsugi Masato', LEFT), ('Nakano Michihisa', RIGHT)]),
    ('A', 268, 279, [('Kitamura Tetsuo', LEFT), ('Ikenaga Daisuke', RIGHT)]),
    ('A', 284, 295, [('Tsurisaki Chikara', LEFT), ('Hone Bonta', RIGHT)]),
    ('A', 300, 311, [('Kamioka Kayo', LEFT), ('Ueno Yuji', RIGHT)]),
    ('A', 316, 326, [('Fukushi Mitsuaki', LEFT), ('Kunimasa Hiromasa', RIGHT)]),
    ('A', 332, 343, [('Harada Hideki', LEFT)]),
    ('A', 364, 375, [('CG Move Motion Animation', MID)]),
    ('A', 380, 391, [('Utsugi Masato', LEFT), ('Nakano Michihisa', RIGHT)]),
    ('A', 396, 407, [('Ikenaga Daisuke', LEFT), ('Kitamura Tetsuo', RIGHT)]),
    ('A', 412, 423, [('Hone Bonta', LEFT)]),
    ('A', 460, 471, [('Background Design', MID)]),
    ('A', 476, 486, [('Kitamura Tetsuo', MID)]),
    ('A', 507, 518, [('Motion Programming', MID)]),
    ('A', 524, 535, [('Fukushi Mitsuaki', LEFT), ('Tsurisaki Chikara', RIGHT)]),
    ('A', 540, 551, [('Kawase Hisao', LEFT), ('Utsugi Masato', RIGHT)]),
    ('A', 572, 582, [('CG Production Assistance', MID)]),
    ('A', 588, 599, [('Kagura Tsukune', MID)]),
    ('A', 605, 613, None),                                 # ZEN
    ('A', 636, 646, [('Motion Director', MID)]),
    ('A', 652, 663, [('Itano Ichiro', MID)]),
    ('A', 684, 695, [('Character Design / Animation Director', MID)]),
    ('A', 700, 711, [('Fukuyo Takaaki', MID)]),
    ('A', 732, 743, [('Mecha Design / Mecha Animation Director', MID)]),
    ('A', 748, 759, [('Kawahara Tomohiro', MID)]),

    ('B', 12, 23, [('Key Animation', MID)]),
    ('B', 28, 39, [('Fukuyo Takaaki', LEFT), ('Kawahara Tomohiro', RIGHT)]),
    ('B', 44, 55, [('Shimada Toshihiko', LEFT), ('Yamagishi Tetsuichi', RIGHT)]),
    ('B', 60, 70, [('Tani Keiji', LEFT), ('Nakamura Motoi', RIGHT)]),
    ('B', 76, 87, [('Kikuchi Tsutomu', LEFT), ('Watanabe Ritsuko', RIGHT)]),
    ('B', 108, 118, [('In-Between Animation', MID)]),
    ('B', 124, 135, [('Fudesaka Akinori', LEFT), ('Watanabe Kaname', RIGHT)]),
    ('B', 140, 151, [('Hata Koji', LEFT), ('Iwanaga Yukiko', RIGHT)]),
    ('B', 156, 167, [('Yamazaki Makiko', LEFT)]),
    ('B', 188, 198, [('In-Between Check', MID)]),
    ('B', 204, 215, [('Fukuyo Takaaki', LEFT), ('Kawahara Tomohiro', RIGHT)]),
    ('B', 236, 247, [('Background Art', MID)]),
    ('B', 252, 263, [('Kimura Shinji', MID)]),
    ('B', 268, 279, [('Studio Tulip', MID)]),
    ('B', 284, 295, [('Nagao Hitoshi', LEFT), ('Maeda Minoru', RIGHT)]),
    ('B', 300, 311, [('Azuma Koji', LEFT), ('Miyagawa Kazuo', RIGHT)]),
    ('B', 316, 326, [('Ogawa Hitomi', LEFT)]),
    ('B', 348, 358, [('Animation Production Management', MID)]),
    ('B', 364, 374, [('Miyashita Kenji', MID)]),
    ('B', 396, 406, [('Sound', MID)]),
    ('B', 412, 422, [('Harashima Norikuni (X10D)', MID)]),
    ('B', 428, 438, [('Mi2 (X10D)', MID)]),
    ('B', 460, 470, [('Character Voices', MID)]),
    ('B', 476, 487, [('voice', 'Karateka', 'Onozawa Shin')]),
    ('B', 492, 503, [('voice', 'Rider', 'Takahashi Ryuji')]),
    ('B', 508, 519, [('voice', 'Pro Wrestler', 'Konno Tomoki')]),
    ('B', 524, 535, [('voice', 'Schoolgirl A', 'Hikita Noriko')]),
    ('B', 540, 551, [('voice', 'Schoolgirl B', 'Maeda Nozomi')]),
    ('B', 556, 567, [('voice', 'Kung Fu', 'Kono Tomomi')]),
    ('B', 587, 598, [('Casting Assistance', MID)]),
    ('B', 604, 615, [('Tokyo Game Designer Academy', MID)]),
    ('B', 635, 646, [('Voice Recording', MID)]),
    ('B', 652, 662, [("T's Music Studio", MID)]),
    ('B', 684, 694, [('Title Logo Design', MID)]),
    ('B', 700, 711, [('Ozaki Yoshihiro (2ing)', MID)]),
    ('B', 732, 742, [('Guest Character', MID)]),
    ('B', 748, 758, [('Di Gi Charat', MID)]),
    ('B', 763, 775, None),                                 # (C)BROCCOLI
    ('B', 795, 806, [('Assistant Producer', MID)]),
    ('B', 812, 823, [('Tomimatsu Hikaru', MID)]),
    ('B', 844, 854, [('Publicity', MID)]),
    ('B', 860, 871, [('Abe Naoki', MID)]),
    ('B', 891, 902, [('Marketing', MID)]),
    ('B', 908, 919, [('Miyamoto Hide', LEFT), ('Uchida Masamichi', RIGHT)]),
    ('B', 924, 935, [('Yanagisawa Kenji', LEFT), ('Ueda Wakayuki', RIGHT)]),
    ('B', 956, 967, [('Package & Software Manual Production', MID)]),
    ('B', 973, 981, None),                                 # SMC
    ('B', 988, 999, [('Nagase Ryuzo', LEFT), ('Ito Aki', RIGHT)]),
    ('B', 1003, 1014, [('Murmurs Group', MID)]),
    ('B', 1020, 1031, [('Hirata Hiroshi', LEFT), ('Abe Tomomi', RIGHT)]),
    ('B', 1052, 1062, [('Production Assistance', MID)]),
    ('B', 1068, 1079, [('Fukuda Yohei', LEFT), ('Masuda Yuya', RIGHT)]),
    ('B', 1084, 1095, [('Suzuki Hideyuki', LEFT), ('Tsubota Jun', RIGHT)]),
    ('B', 1100, 1110, [('Nishioka Tomomi', LEFT), ('Ishikawa Hiroko', RIGHT)]),
    ('B', 1132, 1142, [('Production', MID)]),
    ('B', 1148, 1158, [('Increment P', MID)]),
    ('B', 1165, 1173, None),                               # OUTBACK
    ('B', 1181, 1189, None),                               # D.A.S.T
    ('B', 1212, 1223, [('Produced by', MID)]),
    ('B', 1228, 1238, [('Increment P', MID)]),
    ('B', 1260, 1272, None),                               # (C)2000 iPC/OUTBACK/D.A.S.T
]
VOICE_COLON = 120          # x of the colon in the voice-cast rows


class Strip:
    """Pages stacked vertically, addressed as one tall canvas."""

    def __init__(self, pages):
        self.pages = pages
        self.w, self.h = 256, 256 * len(pages)

    def get(self, x, y):
        return self.pages[y // 256].get(x, y % 256)

    def set(self, x, y, v):
        if 0 <= x < self.w and 0 <= y < self.h:
            self.pages[y // 256].set(x, y % 256, v)


def _render(font_path, text):
    """Coverage rows for text (1x, 4x supersampled) as {(x, y): 0..1}."""
    from PIL import Image, ImageDraw, ImageFont
    S = 4
    f = ImageFont.truetype(font_path, SIZE * S)
    asc, desc = f.getmetrics()
    im = Image.new('L', (int(f.getlength(text)) + 8 * S, asc + desc + 4 * S), 0)
    ImageDraw.Draw(im).text((4 * S, 2 * S), text, font=f, fill=255)
    bb = im.getbbox()
    # keep a fixed vertical frame (ascender to descender) so lines share a baseline
    im = im.crop((bb[0], 2 * S, bb[2], 2 * S + asc + desc))
    w, h = (im.size[0] + S - 1) // S, (im.size[1] + S - 1) // S
    big = Image.new('L', (w * S, h * S), 0)
    big.paste(im, (0, 0))
    sm = big.resize((w, h), Image.BOX).load()
    # the faintest edge pixels (under 16%) are left out: the roll must still
    # compress into the 21 sectors of the original file
    return {(i, j): sm[i, j] / 255 for j in range(h) for i in range(w) if sm[i, j] >= 40}, w, h


def apply(page_canvases, font_path):
    strips = {k: Strip([page_canvases[p] for p in v]) for k, v in STRIPS.items()}
    for strip, y0, y1, items in LINES:
        if items is None:
            continue
        st = strips[strip]
        for y in range(y0 - 1, y1 + 2):
            for x in range(256):
                st.set(x, y, BG)
        mid = (y0 + y1 + 1) // 2

        def put(text, x0):
            cov, w, h = _render(font_path, text)
            top = mid - (h * 9) // 20                # baseline sits like the Japanese
            for (i, j), v in cov.items():
                st.set(x0 + i, top + j, RAMP[min(len(RAMP) - 1, int(v * len(RAMP)))])
            return w

        spans = []
        for it in items:
            if it[0] == 'voice':
                _, role, name = it
                put(role, VOICE_COLON - 4 - _render(font_path, role)[1])
                put(':', VOICE_COLON)
                put(name, VOICE_COLON + 5)
            else:
                text, cx = it
                w = _render(font_path, text)[1]
                x = cx - w // 2
                if x < 2 or x + w > 254 or any(a < x + w + 6 and x < b + 6 for a, b in spans):
                    raise ValueError('credit line does not fit: %r' % text)
                spans.append((x, x + w))
                put(text, x)

