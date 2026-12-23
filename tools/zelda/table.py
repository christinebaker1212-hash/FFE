"""Character table of the Japanese ROMs, read off the 8x16 font at 1C:4000 (1bpp).
A character code c is drawn from 1C:3F20 + c*16, a `06 xx` glyph from 1C:4F20 + xx*16
(xx < 80, kanji) or 1C:5520 + (xx-80)*32 (xx >= 80, 2bpp pictures)."""
_k = ('あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよらりるれろわをん'
      'ぁぃぅぇぉっゃゅょがぎぐげござじずぜぞだぢづでどばびぶべぼぱぴぷぺぽ')
_h = ('アイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワヲン'
      'ァィゥェォッャュョガギグゲゴザジズゼゾダヂヅデドバビブベボパピプペポ')
CHARS = {0x14: '♥', 0x15: '↑', 0x16: '↓', 0x17: '←', 0x18: '→', 0x19: '×', 0x1A: '“', 0x1B: '「', 0x1C: '」', 0x1D: '．', 0x1E: '、', 0x1F: '。',
         0x20: '　', 0x5F: '・'}
for c in range(0x21, 0x5F): CHARS[c] = chr(c)
CHARS[0x22] = '”'; CHARS[0x27] = '’'; CHARS[0x2D] = 'ー'; CHARS[0x5C] = '~'
for i, ch in enumerate(_k + _h): CHARS[0x60 + i] = ch
assert len(_k + _h) == 0xA0
KANJI = '姫村下木東西南北地図出入口水氷池見門手力知恵勇気火金銀銅♪実上四季春夏秋冬右左大小本王国男女少年山人世中々剣花闘将軍真方記者鉄目詩死心節甲邪悪魔聖川結界生時炎凸天空暗黒塔海仙▲'
# number of parameter bytes of the control codes (3F:5664 jump table)
PARAM = {c: 1 for c in range(2, 16)}
PARAM[0] = PARAM[1] = 0
