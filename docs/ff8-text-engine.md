# Final Fantasy VIII (Japan, PlayStation) — disc layout and text engine

Notes from direct analysis of the four Japanese discs (SLPS-01880..01883). Tools in `tools/ff8/`.

## Disc images
Each disc is one MODE2/2352 track with an ISO9660 file system holding three files:
`SYSTEM.CNF`, the executable `SLPS_018.8n` and one archive `FF8DISCn.IMG` (starts at LBA 826).
`tools/ff8/iso.py` reads Form 1 user data (2048 bytes at offset 24 of each raw sector).

## FF8DISCn.IMG
- Sector 0 of the IMG is the **root table**: `(u32 disc LBA, u32 size)` pairs, zero-terminated (134 on disc 1).
  LBAs are absolute disc sectors.
- Many files are **LZS**-compressed (Square's LZSS: u32 packed size, flag bytes LSB-first,
  1 = literal, 0 = 2-byte back-reference into a 4 KB ring that starts at 0xFEE, length (b1&15)+3).
  `tools/ff8/lzs.py`.
- Root entries (disc 1): 0, 4–21 code overlays; 1 LZS (Shift-JIS anti-mod message);
  **2 = field overlay (LZS)**; 22 = menu/title graphics and menu text (TIMs + text blocks, ~2 MB);
  24 = battle system graphics (LZS); **26 = battle overlay, holds the battle file table**;
  27 = world map overlay (LZS); 31–128 = music (AKAO); **130 = system font**; 131 = UI graphics TIM.
- **Field file table**: inside the decompressed root 2, the longest run of `(LBA, size)` pairs
  (927 entries on disc 1, 1449 / 1788 / 607 on discs 2–4). Fields are triples
  `[background (LZS), DAT (LZS), character models (raw)]`.
- **Battle file table**: root 26 + 0x49728, 1118 entries on disc 1.

## Field DAT (decompressed)
Header: 12 u32 RAM pointers. Section *k* spans `[p[k] - p[0] + 0x30, p[k+1] - p[0] + 0x30)`
(the pointers do not count the 0x30-byte header). Section 0 is the INF (field name at +0, 9 bytes);
**section 8 is the MSD** (message table); section 10 is the JSM field script.
874 distinct fields over the four discs; a field that appears on several discs is byte-identical in each
(text-wise). 831 fields have text, 22,278 messages.

### MSD
u32 offsets (relative to the section start; the first offset / 4 = message count), then the messages,
each ending in 0x00.

## Text encoding
| Bytes | Meaning | Token in `script/ff8` |
|---|---|---|
| `00` | end of message | — |
| `01` | new page (wait for button, clear window) | `{01}` |
| `02` | line break | `\n` |
| `03 xx` | character name (`30` Squall …) | `{03:xx}` |
| `04 xx` | number / variable | `{04:xx}` |
| `05 xx` | icon (button) | `{05:xx}` |
| `06 xx` | text colour | `{06:xx}` |
| `09 xx` | timed pause | `{09:xx}` |
| `0E xx` | inserted term/place name | `{0E:xx}` |
| `20`–`FF` | kana, digits, full-width A–Z, punctuation, a few kanji (収容所駅) | text |
| `19`–`1B xx` | kanji pages (224 each, xx = 20–FF) | text |
| `1C xx` | **per-field kanji** (xx from 20 up, numbered separately in every field) | resolved kanji, else `〓` |

The character table is `tools/ff8/table.py`, read glyph by glyph from the font.

### System font (root 130)
`u32 8, u32 0x1C4`, then a nibble width table (2 glyphs per byte, 888 entries), then a 4bpp TIM
256×252 at VRAM (640,0) whose CLUTs only use 2 bits: it is two 2-bit glyph sheets in one.
Glyph *g* = layer `g & 1` (CLUT selects bits 0–1 or 2–3), cell `g >> 1` (12×12, 21 per row).
Glyph = code − 0x20 for single bytes; `224 + (page − 0x19) × 224 + (xx − 0x20)` for 0x19–0x1B pages
(880 glyphs used). The kanji are ordered by on-reading (悪安暗闇以異違一…).

Width table: nibble per glyph, even glyph = low nibble, odd glyph = high nibble.
The image block's length word is wrong (half the real size); the game uses width × height.

### English font
There is no lower-case Latin in the Japanese font. `tools/ff8/font_en.py` builds the English system
font from `assets/ff8/font_en_sheet.png` (the FF8 PlayStation font ripped by Ultimecia, see
`CREDITS.md`) by overwriting single-byte slots in root 130 (pixels and widths):
| Characters | Codes | Replaces |
|---|---|---|
| `0`–`9` | 53–5C | ０–９ (kept, the engine may print numbers with them) |
| `A`–`Z` | CE–E7 | Ａ–Ｚ |
| `a`–`z` | 20–39 | バ…ぞ |
| `’` `‘` `;` `#` `$` `_` `[` `]` | 3A–41 | ゼ…ど |
| space | 5F | full-width space |
| `! ? … + - = * / % &` | E8–F1 | same marks |
| `“ ” ( )` | F2–F5 | 「」（） |
| `· . , : ~ —` | FA–FF | ・．，：～ー |
`、` and `。` (5D/5E) get the comma and period glyphs. `font_en.encode()` turns English script text
into bytes (straight quotes become “ ” by position, `'` is ’).

### Open item: where the per-field (0x1C) kanji bitmaps live
Each field numbers its own extra kanji from 1C20 (up to 165 in one field, 8,384 field-slots in all).
1C20 is 丈 in bghoke_2, 往 in bcgate_1, 委 in bgbook_1, etc. The bitmaps are **not** in the field's
three files (DAT sections, background palettes/image, models), not in any file of the root, field or
battle tables (raw or LZS; searched for font headers, font CLUTs and raw kanji bitmaps in 4/2/1 bpp),
and the only other font is the 224-glyph kana font (battle table entry 165, used by the save screen).
Until the source is found (next step: trace the field loader in the root-2 overlay, or dump VRAM in an
emulator), these kanji are resolved from context while translating each field and recorded in
`script/ff8/field_kanji.json` (`{field: {"20": "丈", ...}}`); `ja` shows `〓` for unresolved ones.

## Other text (to extract next)
- Menu / tutorial text: root 22, 0x1A7000–0x1D3000 (offset tables + strings, same encoding).
- Battle text: monster files in the battle table; kernel-type data in root 26 / root 24.
- World map: root 27 overlay.
