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
| `0D xx` | item name (world map text only; item xx - 0x20) | `{0D:xx}` |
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
  AI texts in section 8. The battle overlay (root 26) holds no text.
- **Libra (Scan) descriptions** (`tools/ff8/libra.py`, script/ff8/battle/libra.json): not in the
  monster files but at the end of the Libra spell-effect overlays, battle files 807 and 835
  (LZS; two copies of the same effect code, text identical on all discs). 160 entries: a u16
  offset table followed by the base the offsets are relative to; the index comes from the
  target's battle entry +203. These files were missed by the first scan because they are
  compressed.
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
- World map: the overlay (root 27, LZS) has no text of its own, but it reads its data files by
  LBA from a table of 12 (lba, size) pairs at 0x2CE20 of the decompressed overlay (TEXL, WMY,
  WMX, RAIL, WMSET, MUSIC5..0; these are not in the root table). WMSET.OBJ (LBA 32178, the same
  on all discs) is read whole to 0x800EA000 (the music buffer at 0x801E8000 is the limit) and
  starts with 49 u32 section offsets; the code reaches each section through that table. Section
  13 holds the messages (Air Station, train, blockade, draw point, the car / Garden / Chocobo /
  airship control guides, the Obel Lake quest) and section 31 the place labels, both as u32
  offsets + strings; section 33 holds message templates (message numbers, 0x0A 0x20-0x23 =
  argument 1-4, 0x0A 0xFF = end) from which the draw point and fuel messages are built. The text
  uses `0D xx` (item name, xx - 0x20) besides the field codes. See `tools/ff8/wmset.py`.
- Memory card title: root 16 (raw, the save overlay at 0x801E4000) writes the save block's
  Shift-JIS title as "ＦＦ８［nn］／hh：mm／" + the place name, converted from game codes by a
  table of one Shift-JIS character per code from 0x20 (0x801EF180), with no length limit. See
  `tools/ff8/mcdtitle.py` (full-width letters for the English codes; the name is cut at 18
  characters so the title stays inside its 64 bytes).

## Inserting the English text (`tools/ff8/build.py`, `inserts.py`, `insmisc.py`)
Files that grow past the sectors they had are written after the end of the image (the PVD
volume size and the IMG directory record are updated) and their table entry (root table, field
table in root 2, battle table in root 26, world map table in root 27) is repointed. The exe (SLPS_018.80, identical on all
discs, loaded at 0x8000F800) is written back in place, same size. Findings the inserters rely on:

- **Kernel** (root 129) is copied by root 0 to 0x80077B20; the limit is 0x9E08 bytes (the next
  used data is at 0x80081928, and root 25's debug checksum covers 0x9E07 bytes). Strings are read
  as kernel + header[section] + u16 offset (0x80020F98), so text sections 31-55 can all point to
  one deduplicated blob; data sections 0-30 keep their offsets (code hard-codes some of them,
  e.g. section 2 at 0x80078A98), only their u16 text pointers are remapped.
- **Menu archive** (root 22): sub-file table in the exe at 0x800543F8 (u32 offset|1, u32 size;
  0xFFFFFFFF unused; 186 entries), loader 0x80036078(subfile, dest). Sub-file 1 loads to
  0x801E1000 (room 0x3000, modules start at 0x801E4000); sub-file 87 to 0x801D2000 and
  0x801E7CA0 (room 0x3800). Information: index sub-file 127, chunks 128+n loaded by root 20 to
  0x801D2000 (ref = chunk<<16 | offset, chunk max 0x3800); sub-files 134-159 are free.
  A piece that outgrows its slot is appended to root 22 and its table entry repointed.
- **Monster files** are loaded whole to 0x801A0000; limit 0x801E8000.
- **Libra overlays** (807/835) are streamed through the CD buffer at 0x80087210 and decompressed
  to 0x801A0000; their variables follow the file (0x801DA50C-0x801DDD50 in 807) and RAM up to
  0x801FE000 is zero while the effect runs. The English spills from the old string area to
  0x801E0000 (still within u16 reach of the base). The description is drawn in an engine text
  window (170, 52, 136 x 128: 7 lines, 120 px; longer text scrolls); the window code at
  0x801A887C is patched to 150 x 144 (8 lines, 134 px; the 9th line would meet the info window
  at (16, 180, 296 x 28)), and the name window to width 150. The text is pre-wrapped.
- **Exe free area**: the function at 0x8001F5A4 is 1024 `nop`s then `jr ra` and is only called at
  its start; it is replaced by `jr ra; nop`, which frees 0x8001F5AC-0x800205A4 (4088 bytes of
  always-resident RAM). Card names (table user 0x80023A30, lui 0x80023A38 / addiu 0x80023A44),
  the disc / draw point messages (u32 offsets at 0x80055144) and the card game message table
  (shared by root 17, 1 code ref, and root 24, 26 code refs) are moved there.
- **Overlays**: roots 4, 7 and 10 end their text with 1 KB unreferenced zero pads. Root 4 0x8894
  is an exact copy of menu sub-file 0 (read through 0x801F1050 when a0 = 0); its places table
  (0x9410, u16 n = 251, offsets relative to the table; 0x9010-0x9410 is data) uses ": " where the
  Japanese has a separator so the English fits. Root 10's refine blocks (0x5450, 0x63E3, 0x79EC,
  0x7EEF, 0x8490) are found through ten lui/addiu pairs. Root 132 is never loaded (leftover data).
- **G.F. name field**: 12 bytes (11 characters) in the 0x44-byte G.F. record that goes into the
  save data. The name entry screen's defaults (menu sub-file 1) fill the same field, so there
  グラシャラボラス is written G-Labolas, and デビルトーマス？ (root 22's unused list) Dvl Thomas?;
  cards, refine help, field and battle text use the full names.
- **Patches**: `tools/bps.py make_sectors` codes each sector against the same sector or against
  the sector a relocated file came from (Mode 2 EDC/ECC do not cover the header, so a moved
  sector differs only in its 4 header bytes).
- **Name entry** (root 12, at 0x801E4000): descriptor table 0x801EE01C, 21 records
  `{u8 max, u8 face, u16 default name, u32 offset into 0x80076098}`. The Japanese maxima (6 for
  the party, 8 for G.F.s and Griever, 2 for Boko) become 11 (the 12-byte fields), 4 for Boko.
  The name window draws each glyph at a 14-pixel pitch; two exe trampolines (`insmisc.name_entry`)
  centre each glyph in its cell (width from 0x8002E3EC) and move the underline sprite down 2.

## Graphics (`tools/ff8/gfx.py`, `battlegfx.py`)

- **Root 131** (4bpp 256x256 UI sheet): the name labels (sprites 8-10, 96x16 at 0,96 / 0,112 /
  0,128) and the vibration label (sprite 160, 88x16 at 0,144) are redrawn from the English font.
- **Menu archive pictures** (8bpp, edited as RGB and mapped back to the CLUT): controller pages
  63-65 (320x216; 5x7 font `tinyfont.py`), tutorial pictures 71 (CHAIN, lettered like SAME and
  PLUS of 73), 72 (shrunken card list; drawn at half size), 74 (battle windows, menu font), 75
  (dummy page), 179 (PocketStation buttons and menu), 180-182 (sketches marked 仮 → TEMP).
  Japanese is taken out by masking it and filling from the outside in (`erase`, `inpaint`);
  coloured annotations and button icons are kept, and stay on top.
- **Battle textures**: Odin's 斬鉄剣 (ZAN / TETSU / KEN, one 128x128 cell each), the 64x128
  squeezed copy with 返し (COUNTER), the sound words プス / スカ (PFFT / DUD) and the dummy
  monster's ダミー / ゴメンネ (DUMMY / SORRY). Each is found by the SHA-1 of its TIM
  (`assets/ff8/battle/sha1.txt`); the lettering is in `assets/ff8/battle/*.png`.
- Left as drawn: the 風 / 雷 on Fujin's and Raijin's clothes and the crests on Minotaur's and
  Sacred's armour (costume design, not text); the card game's SAME / PLUS / COMBO and You Win /
  You Lose / Draw are English in the Japanese release.

## Punctuation (`tools/ff8/punct.py`)

Japanese ends speech (「…」) and thoughts (（…）) without 。, and often leaves a sentence bare at a
line or page break. The English puts the full stop (or a question mark, when the sentence is a
question) before the closing quote or bracket where a spoken line or thought ends; choice lists,
one-word choices, labels, menu help and robot read-outs in capitals are left as they are.

