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

### Per-field (0x1C) kanji: the field font block
Each field numbers its own extra kanji from 1C20 (up to 165 in one field, 8,384 field-slots in all;
1C20 is 丈 in bghoke_2, 往 in bcgate_1, ...). The bitmaps are a small font block at the end of the
field's **background** file (first file of the triple), found by tracing the code:

- The field overlay (root 2, runs at 0x8009a000) loads the background to RAM 0x800e3000, uploads the
  palettes (`+0xC`, 256x24 at VRAM (0,232)) and the 16 MIM strips (832x16 each, from `+0x300C`),
  then calls the exe's font loader `0x8002c358(*(u32*)0x800e3000, 1)`.
- The background's first word is therefore a RAM pointer (base 0x800e3000) to the font block:
  `u32 off_widths, u32 off_tim`, nibble widths, then a 4bpp TIM (e.g. 256x24 px). The loader copies
  0x1C0 bytes of widths to 0x800823bc and the image to VRAM (832,256). (With a1 = 0 the same
  loader takes the system font: widths to 0x800821f8, image to VRAM (960,256).)
- The exe's character fetch (0x8002fed0) joins 0x19–0x1F with the next byte; the width lookup
  (0x8002e430) maps 0x1Cxx to glyph `(xx-0x20) | 0x400`, the extra bank.
- The image uses the system-font layout: two 2-bit layers, glyph g in layer g&1, cell g>>1, 21
  cells of 12x12 per row.

`tools/ff8/fieldfont.py` reads these blocks. The 8,384 used slots are 967 distinct bitmaps; each
was read by eye from the game's own glyph and then checked, one by one, against a sentence that
uses it (lookalikes such as 撮/掃, 科/料, 般/船, 営/宮, 誉/営, 逮/速, 普/音, 郎/朗, 護/讃, 鍛/般,
慮/虚, 璧/壁, 讐/誉, 嘆/喫, 渋/法 were caught this way). The main kanji table in `table.py` got
the same context pass (fixes: 1ACF 窟, 1A92 刊, 1B74 菜, 1BE8 葉). The result
is `script/ff8/field_kanji.json` (`{field: {"20": "丈", ...}}`). One bitmap is blank (all pixels 0;
it is used, e.g. bcmin22a, cwwood1) and is written as `　`. Some fields use
roman letters, symbols (◎★☆■◆▽□▼♂♪→↑※Ⅲ “ ” ［ ］ ＿ ￣) from this bank too.

## Other text stores
Found by scanning every root file, the executable and every file of the field and battle tables
for 0-terminated strings that read as Japanese (bigram check against the field script):
- **Kernel** (root 129, `tools/ff8/kernel.py`) and **menu archive** (root 22, `tools/ff8/menu.py`).
- **Monster files** in the battle table (indices 167-310, `tools/ff8/battle.py`): name in section 7,
  AI texts in section 8. No other battle file, and not the battle overlay (root 26), holds text.
- `tools/ff8/misc.py` (script/ff8/misc):
  - exe 0x45968-0x45A4D: disc cover / disc change / draw point / disc error messages;
  - exe 0x4E240: card names (u16 count 110, u16 offsets relative to 0x4E240);
  - root 17: card game overlay (card names of levels 1-7, "X, Y" lists, game and rule messages);
    root 24 0xEA362: a second copy of the card game messages;
  - root 10 0x5450-0x93B8: refine help, one 3-line string per recipe;
  - root 4 0x9608-0xA330: location names (offsets relative to 0x9608; root 4 differs between
    discs only in 8 bytes outside the text);
  - root 7 0x3F48: Rinoa's Combine / Angel Wing names and help;
  - root 23 and root 22 0x1D2800: new-game G.F. records (0x44 bytes, 12-byte name field);
  - root 132: station / place names (u16 count, u16 offsets);
  - root 1 (LZS): Shift-JIS anti-modification message; root 25: ASCII debug menu labels.
- The world map overlay (root 27) has no text of its own.
