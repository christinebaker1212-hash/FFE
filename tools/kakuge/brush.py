"""Brush lettering for the story title cards (開幕 終劇 警告 完) and the red
words on the school stage's discs (学芸会), and the handwriting on two signs.

The words are kept in cards/*.png as 1-bit drawings at four times their size. They were set in Knewave, a bold brush typeface by Tyler Finck (SIL
Open Font License 1.1), stretched to the height of the original kanji:

    python3 tools/kakuge/brush.py Knewave.ttf CaveatBrush.ttf   (redraws them)

The handwriting is Caveat Brush by Impallari Type (same licence).
"""
import os
import sys

from PIL import Image, ImageDraw, ImageFont

S = 4
HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), 'cards')
WORDS = {143: ('Opening', 292, 122), 144: ('Finale', 280, 118), 145: ('WARNING', 304, 104),
         146: ('The End', 292, 106)}
DISCS = ['SCHOOL', 'ARTS', 'SHOW']         # 40 px high at their natural width
HAND = ['DEBUG', 'IRON FIST!', 'KEEP', 'OUT', 'STAFF', 'ONLY']


def draw(font, hand):
    os.makedirs(HERE, exist_ok=True)
    f, g = ImageFont.truetype(font, 600), ImageFont.truetype(hand, 600)
    for n, (word, w, h) in [*WORDS.items(), *((d, (d, 0, 40)) for d in DISCS + HAND)]:
        im = Image.new('L', (6000, 1600), 0)
        ImageDraw.Draw(im).text((200, 200), word, font=g if n in HAND else f, fill=255)
        im = im.crop(im.getbbox())
        w = w or im.size[0] * h // im.size[1]
        im = im.resize((w * S, h * S), Image.LANCZOS)
        im.point(lambda v: 255 * (v > 127)).convert('1').save('%s/%s.png' % (HERE, n), optimize=True)


def put(c, n, ramp, w, h):
    """Card n on canvas c (w x h), centred, coverage mapped onto ramp
    (background first)."""
    img = Image.open('%s/%d.png' % (HERE, n)).convert('L')
    sm = img.resize((round(img.size[0] * w / (320 * S)), round(img.size[1] * h / (160 * S))), Image.BOX)
    for y in range(c.h):
        for x in range(c.w):
            c.set(x, y, ramp[0])
    ox, oy = (w - sm.size[0]) // 2, (h - sm.size[1]) // 2
    px = sm.load()
    for j in range(sm.size[1]):
        for i in range(sm.size[0]):
            k = int(round(px[i, j] / 255 * (len(ramp) - 1)))
            if k:
                c.set(ox + i, oy + j, ramp[k])


if __name__ == '__main__':
    draw(*sys.argv[1:3])
