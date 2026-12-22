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
streamed data. Files hold 0xDB containers of typed objects (04 TIM, 05 event script, 06 text, 0D glyph
table, 1B nested container...). Overlays are uncompressed.

## RAM map
| Range | Use |
|---|---|
| 80010000-8006F9E7 | resident exe (code, data) |
| 8006F9E8-8008346F | exe BSS, cleared at entry |
| 80083470-~8008D7FF | C library heap handed to InitHeap; nothing calls malloc, always zero (RAM): **free** |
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
| 02 n / 42 | speed / config speed | 03 w16 l | window size (header) |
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

## Rebuild plan
Overlay strings: offsets are u16 from an unchanged base, so new text goes into the old text bytes and, when
that is not enough, past the end of the overlay file. FF9.IMG is rebuilt in place; later sectors move, so
sector headers (MSF), FF9.IMG directories and the ISO directory are updated.
