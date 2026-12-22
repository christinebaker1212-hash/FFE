# Final Fantasy IX (Japan, PS1): discs, text stores and text engine

Everything here was read from the discs' own code and data and, where marked (RAM), checked in
DuckStation (Flathub build, SCPH-5500 BIOS). Tools: `tools/ff9/`.

## Discs
| Disc | Exe | Source SHA-1 | Size |
|---|---|---|---|
| 1 | SLPS_020.00 | a7300a940665e2da1398780a2a1e51c18ca39891 | 743937600 |
| 2 | SLPS_020.01 | b1683bb7359b343865ce560c7ba0475e293b8ff2 | 691410384 |
| 3 | SLPS_020.02 | fc7e0fa9b3de4213d4def61ddab2939c87f500b0 | 731970624 |
| 4 | SLPS_020.03 | 637d2c7829a9d25c94316c06a9a086ac9e4937b0 | 690589536 |

Raw MODE2/2352. SYSTEM.CNF (LBA 23), exe (LBA 24, byte-identical on all discs), FF9.IMG (LBA 981), then
STR/MBG movies, which the game finds by file name through the ISO directory (names in overlay 100).

## FF9.IMG
Header "FF9 ", directory entries; see `tools/ff9/img.py`. 0 code overlays, 1 menu/system data, 2 field text,
3 world map, 4 field maps, 5 battle scenes, 6 battle backgrounds, 7-10 models, 11 AKAO audio, 12 and 13
streamed data (12 world textures, 13 battle effects). Header +12 is the disc mask (1, 2, 4, 8). Files hold 0xDB containers of typed objects (04 TIM, 05 event script, 06 text, 0D glyph
table, 1B nested container...). Overlays are uncompressed.

## RAM map
| Range | Use |
|---|---|
| 80010000-8006F9E7 | resident exe (code, data) |
| 8006F9E8-8008346F | exe BSS, cleared at entry |
| 80083470-~8008D7FF | C library heap handed to InitHeap; nothing calls malloc, always zero (RAM): free; the build keeps its **resident code and strings** here (80083480-8008D600) |
| ~8008D800-8008F7F8 | stack (0x2000) |
| 8008F800- | global game state (pointer at 80067CD4); state+0x1C -> 8008FA50 |
| 800A9800- | main overlay: 10 field, 11 battle, 12 world, 13 cards, 20 title, 21 ending |
| above it | bump heap; top at 80067CD0. Field loader keeps clear of 801D6F00 |
| 801EDF00- | menu overlays 50-62, 101 |

Field text (dir 2) is loaded whole at the heap top; the font TIM (last object) is uploaded and the heap
then continues where the TIM began, so text may grow as long as text and glyph table stay before the TIM.
A preloaded copy of the battle overlay (id 11) lives high in the heap when it fits (resource cache,
8001C468/8001C1DC).

## Text encoding
00-F6 glyph; FA-FE xx two-byte glyph (code >= FC00: area font glyph code-FC00, else main glyph
247+code-FA00); F7 new line; F8 +1 px; FE page break; FF end; F9 cc args control. Argument lengths:
`tools/ff9/ftext.py`.

| Code | Meaning | Code | Meaning |
|---|---|---|---|
| 00 t | page advance after t | 01 t | close after t (ends string) |
| 02 n / 42 | speed / config speed | 03 x16 y8 | window position |
| 04 | string table (ends string) | 06 t i | insert string i of table t |
| 07 n c, 4F m16 | choice count/cancel, mask | 08 / 0C | choice list start / instant text |
| 09 | end, keep window | 0D | width list {u16 px, codes.., FF}..FFFF |
| 0E v / 40 v | item name / number from variable | 0F n, 46 | set / increment text signal |
| 10-17, 18-1B | character names, party slot names | 20-28 | colours |
| 2F, 30-3D, 4B n, 60-67 | icons, buttons | 41 t | pause |
| 43 n / 44 n / 49 n / 4A n | x+=n / tail x / y+=n / y-=n | 48 | centring width |
| 50-55, 58-5C | window style/position | 5F, 70 v, 71 | offsets, "new" mark, tab |

Typing: every glyph costs 8 from an accumulator (window+36) that gains window+41 each frame; default
speeds at 8006E12C by config setting.

## Text containers
* **Field/world** (object 06): u32 n; n x {u16 header offset, u16 lines<<12|width, u16 text offset, u16 0};
  offsets from the first record.
* **Battle scenes and all menu overlays**: u32 n; n x {u16 offset, u16 lines<<12|width}; offsets from the
  first record. The width is the pixel width of the string: menus size their windows from it.
* **Name tables** (abilities, commands, items): u16 offsets inside the data records, from a fixed base.

## Stores
Field 64 files, world 1 table (x15 copies), battle 562 scene files, and:

| Where | Address | What |
|---|---|---|
| exe | 80010DB4 (12) | default character names |
| exe | 80011054 (18) | main menu |
| exe | 80012050 (100) | card names |
| exe | 80068F1C 18-byte recs, base 8006A11C | item names |
| exe | 8006AE18 8-byte recs, base 8006A8F8 | key item names |
| ov 10 | 800A9940 (5), 800AA054 (14) | save/disc change, debug select |
| ov 12 | 800AAE70 (14) | debug select |
| ov 11 | 800AAC18- pointers | target names |
| ov 11 | 800F9584- (count before), 800F9734 (15) | battle messages, scan |
| ov 11 | 800FB764 names, 800FC62C.. help | abilities |
| ov 11 | 800FD1CC- | short item help |
| ov 11 | 800FE9D8- | command names and help |
| ov 13 | 800A9AB8 (53) | card game |
| ov 21 | 800A98EC (6) | ending poem |
| ov 50 | 801EDFC8 (81) | chocograph menu |
| ov 51 | 801EDF40 (16), 801EE69C (8) | ability / equip menu |
| ov 51 | 801F3FB4, 801F72AC names, 801F4414 help, 801F5A1C, 801F5C50, 801F64B4 | abilities, support abilities, commands |
| ov 52 | 801EE0C0 (24) | config |
| ov 54 | 801EDF70 (39) | card menu |
| ov 55 | 801EDF10 (12), 801F3136- | item menu, item and key item help |
| ov 56 | 801EE300 (2), 801EE144, 801F0760 | status screen, commands, abilities |
| ov 57 | 801EDF2C (58) | save/load |
| ov 58 | 801EDF2C (18) | name entry |
| ov 59 | 801EDF1C (12) | party |
| ov 60 | 801F3CA4 (21), 801F3DC4 (4), 801F3E2C (5), 801F3EA4 (4), 801F86E8- | shop, synthesis, item help |
| ov 101 | 801EDF38 (12), 801F48EC | battle results, abilities |

## Details that matter for longer text
* `04` tables: `F9 04, u8 n, n x u16` (offsets from just after the count byte), strings end in F7, the last in FF.
  `06 t i` inserts word i of table t; inside `0D` and `48` lists the operand is **one byte** (`t<<4|i`).
* `0D` (width list) is understood only by the field window routine; menu strings must not use it. A window is
  width+9 by lines*16+6, at most 13 lines; `4F` shortens it by 16 px for every choice that is switched off.
* `FA xx` is letter xx set one pixel closer: used for names that must fit a fixed box.
* Drawing: 80050F5C field, 8002B970 battle and menus, 800292AC battle windows, 8002B644/80029004 names,
  8002A018 small label font; 8002BCF0 measures.
* Sprite pools: 2 x 12288 bytes, 20 bytes a glyph, record at 80076618 (+4 = bytes left). Spaces are not drawn and
  the build adds a guard that keeps the last 0x300 bytes. Least free space seen: battle 5600, ability menu 2932,
  card game 9884.
* Message windows: ten records of 44 bytes at 8007AE80 (+4 x, +6 y, +8 active, +30 text number, +36 state);
  message variables u32 at 8007B068.
* Key item name records (8006AE18) are read with `lh`: offsets must stay below 0x8000.
* Fixed boxes, all checked by the build: battle help 156 px x 3 lines; help in a confined window 147 px (card
  choice, ability target; rectangle set by 800357F8), item sorting 129 px; save CHECK box 182 px x 3; chocograph hints
  150 px x 4, names 96 px; key item parchment 176 x 128 (scrolls, clipped by the build's own variable at 800834D8);
  battle scene file slot 0x2800 bytes; place names 84 glyph bytes; memory card title 32 letters.
* The end offsets in 0xDB groups can point past a table; the last glyph table of a font is read without them.
* Objects of type 14 are precomputed sector lists `{key, sector, sectors, key}`; the build rewrites them after a move.

## Changing maps and menus (useful for tests)
State G = 8008F800: +0 flags (bit 1 leave), +8 mode (0 title, 1 field, 2 battle, 3 world, 4 ending, 8 loading,
9 cards), +B disc mask; 8008FA5C field number. Exit kinds: 1 field, 2 battle, 3 world, 4 number 3E80 = the
ending on disc 4, 9 card game. Script command MENU = 800323A8(id, sub): 1 name, 2 shop, 3 party, 4 save,
5 chocographs, 8 disc change (sub = (disc-1)<<14 | next field).

## Lettering in pictures
| Where | What | Tool |
|---|---|---|
| dir 1: 40-43, 60, 1100, 10000, 10002 (disc 4: 10006), 12000, 12001; disc 4: 12100 (Blackjack) | disc prompts, title screen, card notice, SELECT notice, continents, the eight heroes' words | `pics.py` |
| overlay 62, file offset 20C, 194 x 168, 256 colours | warning when the wrong disc is in | `pics.py` |
| dir 4, 44 field files | place title cards (scene object 0A) | `titles.py` |
| dir 13, 21 files | battle effects: the character 黙, bubbles, developers' notes | `effects.py` |
| `/SEQ01/FMV002.STR` (disc 1), `/ENDING/FMV059.STR` (disc 4) | logo line, ending poem | `movies.py` |

All other picture stores (models, battle and world textures, fields, effects) were looked at sheet by sheet on all
discs. What stays: status kanji in dir 1 file 1 that no code uses, and kanji glyph tables.

**Scene object 0A** (field background): header with counts and offsets (animations, layers, lights, cameras); layer
records of 56 bytes (u32 flags, bit 1 = shown, bits 8-19 depth; +8 x, +10 y, +38 tiles, +40 positions, +44 tiles list);
position word x = ox + (w>>22), y = oy + (w>>12 & 1023); tile = two words: palette row 0-8, palette x 9-14, page 15-19,
depth 20-21, blend 22-23, v 24-31; u 0-7, w 8-17, h 18-27, semi-transparent 28. Tiles are 16 x 16, colour 0000 is
see-through. `tools/ff9/titles.py` redraws the layers inside the tiles that are there.

**Battle effect file** (dir 13): part table, script at 400, then parts at sector starts. Picture part: u32 a, u32 b;
at a u32 t, u32 n, n rectangles in VRAM words; at b the palettes; pictures from t on, row by row; filler 55 to the end
of a sector where a part is split. The colour depth is not stored: 黙 is 4-bit, its shade 8-bit.

**Movies**: frames of 10 sectors, 0-1 audio, 2-9 video (form 2), bitstream version 2; the edited frames are encoded
again with the original quantiser and fit the original sectors.

## Rebuild plan
Overlay strings: offsets are u16 from an unchanged base, so new text goes into the old text bytes and, when
that is not enough, past the end of the overlay file. FF9.IMG is rebuilt in place; later sectors move, so
sector headers (MSF), FF9.IMG directories, sector lists and the ISO directory are updated.
What does not fit in an overlay goes to the resident area; `build9.py` prints the room that is left and stops when a
string breaks a limit.

`python3 tools/ff9/build9.py OUTDIR DISC.bin...` builds the discs; `tools/bps.py` makes and applies the patches.
