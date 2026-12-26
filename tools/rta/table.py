"""RPG Tsukuru Advance: glyph code <-> character table (16-bit codes, font at 0x0872b184).
Kanji 0x100-0x7a2 follow JIS X 0208 level 1; the rest is a list in the game's own order."""
import json, os
_LOW = {0x00: None, 0x0a: '\n', 0x20: '　', 0x21: '!', 0x25: '%', 0x2a: '×', 0x2b: '+', 0x2c: ',', 0x2d: '-', 0x2e: '.', 0x2f: '…',
        0x3a: ':', 0x3f: '?', 0x40: '~', 0xff: '‼'}
def _run(d, start, s):
    for i, c in enumerate(s): d[start + i] = c
MAP = dict(_LOW)
_run(MAP, 0x11, 'らりるれろガギグゲゴっヴゃゅょ'); _run(MAP, 0x22, 'がぎぐ'); _run(MAP, 0x26, 'げござじ')
_run(MAP, 0x30, '0123456789'); _run(MAP, 0x3b, 'ずぜぞだ'); _run(MAP, 0x41, 'ABCDEFGHIJKLMNOPQRSTUVWXYZぢづでどば')
_run(MAP, 0x60, 'びabcdefghijklmnopqrstuvwxyz')
_run(MAP, 0x7b, 'あいうえおかきくけこさしすせそたちつてとなにぬねのはひふへほまみむめもやゆよ。わを、んヲァィゥェォャュョッーアイウエオカキクケコサシスセソタチツテトナニヌネノハヒフヘホマミムメモヤユヨラリルレロワンぶべぼぱぴぷぺぽザジズゼゾダヂヅデドバビブベボパピプペポぁぃぅぇぉ')
_K = json.load(open(os.path.join(os.path.dirname(os.path.abspath(__file__)), 'kanji.json'), encoding='utf-8'))
_run(MAP, 0x100, _K['jis']); _run(MAP, 0x7b0, _K['tail'])
MAP = {k: v for k, v in MAP.items() if v and v != '\0'}
REV = {}
for k, v in MAP.items():
    assert v not in REV, (hex(k), hex(REV.get(v, 0)), v); REV[v] = k
