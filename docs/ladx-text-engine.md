# Zelda no Densetsu: Yume o Miru Shima DX (Japan, Rev 2) - text engine

1 MB MBC5 cartridge (`BB:AAAA` = bank:address, file offset `BB * $4000 + AAAA - $4000`), GBC enhanced, SGB, GB compatible.
Source SHA-1 `5fdffae3caef63a9fb295bcbd38f923190254e01`. Nothing in the ROM is compressed.

## Text stores
| Store | Where | Format | Read by |
|---|---|---|---|
| Dialogue, signs, map names, books (688 entries, 665 distinct) | pointers 1C:4001 (2 bytes each); text in banks 1C / 1D / 14 for IDs 0xx / 1xx / 2xx | flat run of cells, 16 a row, 32 a page; `FF` end, `FE` choice, `C0` x5 the name | 00:2500-2788, one letter every 2 frames |
| May B skip it | 1C:4841, one byte per ID | flag | 00:2497 |
| Letter to tile / letter to dakuten | 1C:4641 / 1C:4741 | 256 bytes each | dialogue, file screens |
| Font | 0F:5000 (GB), 2F:5000 (GBC) | 8x8, 2 bpp | dialogue, file screens |
| Name grid | 01:4C0C, stripes 08:6540 | name bytes / draw requests | name entry |
| File, erase, copy screens | draw requests in banks 08 / 20 / 24 (GBC attributes) | address, length, tiles | file screens |
| Save menu, game over | tiles through 00:2E5A / 2E5F, maps | lettering drawn as tiles | mode 0B / game over |
| Title | 0F:4900 (GB), 2F:4900 (GBC) | picture | title |
| Headings of the file screens | 0F / 2F:4000 | picture | file screens |
| Photo album (GBC): buttons, print errors, printing | sprites 35:5200, sprite lists 28:4439-4E71, help lines 35:6B00 / 6C00 | picture | album |
| Caption under the photo of Christine | 10 / 30:5BE0, 5CD0, 5CE0, 5D80 | picture | that scene |
| Secret names, debug save name | 01:4AF2, 01:473E | name bytes | file screens |
| Staff roll | bank 17 | already in Latin letters: left as it is | ending |

All tile banks were looked through for other lettering; none has any Japanese.

## The Japanese engine
State in `C19F` (bit 7 = box at the bottom): 1-4 wait, 5 open, 6/7 next letter, 9 page full (A next, B skip), 10/11 scroll,
12 end, 13 choice, 14/15 close. `C170/C164` counts cells, `C177` holds the answer, `DB4F` the five-letter name, `DB6E` =
"stole from the shop" (the name becomes どろぼー / Thief). Drawing goes through requests at `D601` in VBlank.

## The English engine (`tools/ladx/engine.s`, bank $40, hooks at 00:0490, 04AD, 04C3 and in 00:2318-2362 / 24C4-267A)
- The state machine, counters and answers stay, so all game code that watches them works as before.
- Proportional 1-px font, 128 px a line, 2 or 3 lines a page. GBC: a 128x40 bitmap in WRAM bank 6 shown by 80 tiles of
  VRAM bank 1 ($9000-$94FF, never used by the game), copied by GDMA. GB / SGB: only 32 tiles are free, so two lines show at a
  time and a three-line page has one more button wait.
- Text in banks $41 up, table of 3 bytes (bank, address) per ID. Page header: layout | turn steps << 4, letters, frames, cells.
- **Timing**: a page takes the frames of the Japanese page (2 a cell, 10 for a scroll in the middle) whatever its length in English.
- The B button skips exactly the entries it skips in Japanese.
- RAM: `D56C-D57F` (after the saved background; nothing refers to it), `C171`, `C108`, `C3C3` (bytes of the old engine),
  on GB `DC40-DC7F` (GBC palette buffer; filled with a marker and watched through menus, warps and the ending: never written).
- VBlank: worst frame 9.4 of 10 lines on GBC (GDMA counted at 8 us a tile). On GB the request code was too slow for a letter
  that covers two tiles, so those are copied by `GBFast`; all dialogue drawing now ends by line 6 (Japanese: 7).

## Names in save files
Five letters. A name byte is the letter's ASCII code (stored + 1 inside the grid tables, like the Japanese). A kana name
in an old Japanese save shows as wrong letters; the save itself works.

## Build and checks
```
python3 tools/ladx/extract.py JP.gbc                 # Japanese -> script/ladx/dialogue.json, keeps `en`
python3 tools/ladx/build.py JP.gbc EN.gbc EN.bps     # 2 MB ROM and patch
python3 tools/ladx/check.py JP.gbc EN.gbc EN.bps     # decodes the finished ROM and compares it with the script
```
The build blanks the old Japanese text, fails on a line over 128 px, a page over three lines or a page count that differs from
the Japanese, and refuses overlapping writes. Tested in PyBoy 2.9.1 and Gambatte (cycle-accurate; every dialogue compared on screen), driven by `tools/ladx/play.py`: all 665 dialogues on GBC
(every pixel compared) and on GB (every line on view).

## Hardware audit (`tools/ladx/lotcheck`)
`audit.py ROM.gbc cgb|gb TOUR` runs the ROM in a strict bus model (`strict.c`) with random RAM at power-on and lists what the
hardware forbids: video memory while drawing, OAM, echo RAM, FEA0-FEFF, locked save RAM, reads of RAM never written, LCD off
outside VBlank, stray jumps, bad banks, stack. Tours: boot, dialogue, menus, album, names (random bytes as the name), badsave
(noise in save RAM), ending, fuzz (random buttons). Faults planted on purpose are found.

Result on GBC: none, apart from the ending's reads below. On GB: only the writes to FF70 that the Japanese does in every frame (no effect there).
- Changed for it: GB letters by fast copy; third lines end a pixel earlier (tip of the arrow); no FF70 access of our own on GB.
- Faults of the Japanese ROM, mended: tiles copied with the screen on at start-up (`BootHook`), work RAM banks 2-7 not cleared
  (`ClearBanks`), screen switched off in mid-frame by the GBC item screen (`LcdOff`, one frame longer at most).
- Left as in the Japanese: a few stray *reads* in the ending (03:64FD, 650D, 6517, 17:59F5); nothing visible depends on them.
- Header: 2 MB, region letter E, destination 01 (not Japan), version 0.
- Buttons are named the official way: +Control Pad, A Button, B Button, START Button, SELECT Button.
