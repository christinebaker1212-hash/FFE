"""Memory card save title (root 16, the save overlay loaded at 0x801E4000).

When the game saves, it writes the block's Shift-JIS title (header +4, 64 bytes = 32 full-width
characters), the name the PlayStation memory card screen and card managers show:
"ＦＦ８［01］／hh：mm／" + the place name.  The place name is converted from game text codes by the
table at 0x801EF180 (one Shift-JIS character per code, from code 0x20), which still held the
Japanese kana for the codes the English encoding reuses, so "Dollet: Town" was titled
"Ｄグががブご：Ｔグジぎ".  Here those codes get full-width letters and punctuation.

The converter (0x801E403C) has no length limit.  Japanese place names are at most 15 characters
(13 + 15 = 28 of 32); the English ones run to 32, which would write past the title into the
header's reserved / PocketStation bytes.  The converter's last jr delay slot (v0 = the output
buffer) now cuts the converted name at 18 characters, so the title ends inside its 64 bytes.
The in-game save / load screens show the full name (they read it from the menu text, not here)."""
import os, struct, sys
sys.path.insert(0, os.path.dirname(__file__))
import font_en

BASE = 0x801E4000
TABLE = 0x801EF180 - BASE
CUT_AT = 0x801E40EC - BASE       # nop in the delay slot of the converter's jr ra
MAX_CHARS = 18                   # 13 prefix + 18 = 31 characters, terminator inside the field

SJIS = {"'": '’', '’': '’', '‘': '‘', ';': '；', '#': '＃', '$': '＄', '_': '＿', '[': '［', ']': '］',
        '“': '“', '”': '”', '—': '―'}

def sjis_for(ch):
    if 'a' <= ch <= 'z': return chr(0xFF41 + ord(ch) - 97)
    return SJIS.get(ch)

def table(r16):
    t = bytearray(r16[TABLE:TABLE + 2 * 0xE0])
    for ch, code in font_en.CODE.items():
        s = sjis_for(ch)
        if s is None or not 0x20 <= code < 0x100: continue
        struct.pack_into('>H', t, 2 * (code - 0x20), int.from_bytes(s.encode('shift_jis'), 'big'))
    for code, ch in font_en.ALIAS.items():          # 、。 also stand for , .
        struct.pack_into('>H', t, 2 * (code - 0x20), int.from_bytes({',': '，', '.': '．'}[ch].encode('shift_jis'), 'big'))
    return bytes(t)

def patch(r16):
    r = bytearray(r16)
    assert struct.unpack_from('<I', r, CUT_AT - 8)[0] == 0x27BD0020      # addiu sp,sp,32
    assert struct.unpack_from('<I', r, CUT_AT - 4)[0] == 0x03E00008      # jr ra
    assert struct.unpack_from('<I', r, CUT_AT)[0] == 0                   # nop
    assert r[TABLE:TABLE + 4] == 'バば'.encode('shift_jis')
    r[TABLE:TABLE + 2 * 0xE0] = table(r16)
    struct.pack_into('<I', r, CUT_AT, 0xA4400000 | 2 * MAX_CHARS)        # sh zero,36(v0)
    return bytes(r)

def apply(b):
    b.new[('r', 16)] = patch(b.new.get(('r', 16), b.D.root_file(16)))

def convert_title(title, orig_r16):
    """Re-title an existing save block header (the 64 title bytes) with the new table."""
    old = {orig_r16[TABLE + 2 * k:TABLE + 2 * k + 2]: k + 0x20 for k in range(0xE0)}
    new = table(orig_r16)
    out = bytearray(); i = 0; slashes = 0; name = 0
    while i + 1 < len(title) and title[i]:
        pair = title[i:i + 2]; i += 2
        if slashes >= 2:
            if name == MAX_CHARS: break
            name += 1
            k = old.get(pair)
            if k is not None: pair = new[2 * (k - 0x20):2 * (k - 0x20) + 2]
        elif pair == '／'.encode('shift_jis'): slashes += 1
        out += pair
    return bytes(out) + bytes(64 - len(out))
