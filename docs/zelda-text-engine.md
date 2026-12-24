# Zelda no Densetsu – Fushigi no Kinomi (Jikuu no Shou / Daichi no Shou) — text engine notes

Game Boy Color, MBC5, 1 MB. The English images are 2 MB (`0x148` = 6). In the tools "ages" = Chapter of Time
and Space, "seasons" = Chapter of the Earth. Addresses are `bank:address`; those below are of Ages, the code of
Seasons is the same a little further on (`tools/zelda/build.py` finds every routine by its bytes).

## Stores of text
| Store | Where (Ages / Seasons) | Format | English |
|---|---|---|---|
| All messages, item and ring names, place names, menu lines | group table and strings, read through `3F:4F15` | word table of groups, word table per group, codes ending in `00`, dictionary words by codes 02–05 | table in bank `40` (lo, hi, bank per entry), strings from bank `44` on, no dictionary |
| Fixed strings of the file menu and the list of secret words | `02:4E7F` | own table | bank `43` (8x16 cells made from the proportional font) |
| Letters of the name / secret-word entry, the 64 symbols of the secrets | bank 02; symbols `03:4B0A` | 13 x 5 grid | `entry.asm`; both games have the same symbols, look-alikes (I O i l o 0 1) are left out |
| 8x16 font | `1C:7F20`-… | 1 bit per pixel | Latin letters in all used codes |
| Signs, title, dungeon plates, buttons | graphics headers `00:0626` (packed) and `00:05DA` (plain) | bank + storage, address, target, count | new sheets in the room of the old text |
| Era / season signs on the field | table of the objects' graphics in `3F` (`5A14` / `5A79`, 3 bytes per entry, 32 tiles) | entry `70` / `55` | repointed |
| Screen for machines without colour | header 0 | tiles + map | redrawn |
| Secret-word sign of the ending | headers `96`/`97` | 32 tiles | redrawn |

The copyright screen, the staff roll and "The End" are in English in the Japanese games and are unchanged. No other
sheet has Japanese on it; looked through were every sheet of every header table, the objects' table, the per-area
sets in bank 04 and the unreferenced gaps of the graphics banks.

## Codes
`01` new line · `06 xx` picture · `07 xx` go on with message xx of the group · `08`/`0C 08` number · `09 xx` colour ·
`0A xx` name (0 player, 1 child, 2.. secret word) · `0B xx` character set · `0C 10` choice · `0C 18` wait for a key, then
empty box · `0C 20`–`23` place of the box · `0C 28` heart piece · `0C 30` second number · `0C 38` slow · `0D`/`0E` sounds ·
`0F xx` insert message xx; for `07` and `0F`, `FC`–`FF` = message chosen by the game (`CBAF`+). New in the English engine:
`02 xx` go on at pixel xx, `81`–`8F` 1–15 empty pixels, `90` choice arrow, `91` dot of "...".

## The box
Two lines of 16 cells of 8x16 = 128 pixels. After both lines are full a key press brings up to two more. The Japanese
shows one character per cell; the English engine (`tools/zelda/vwf.asm`, bank `41`) draws proportional letters into the
16 cells and shows a cell when all its letters are out, so the speed setting, the sounds and the key presses work as before.
A cell has one palette: where the colour changes, the spaces of the line are widened (`textenc.setline`); behind a
name or number the engine makes the gap itself. `textenc.py` breaks lines at words, keeps every line within 128
pixels (longest name and number counted) and picks the breaks so that a passage needs the same number of key presses as in Japanese.

## Work RAM
Box variables `7:D0C0`–`D0EF`, line buffers `7:D200`–`D3FF`, per-cell lists `7:D400`–`D45F`. The new code also uses
`7:D0F0`–`D0FF` and `7:D600`–`D7FF`: no code of either game touches them (all users of bank 7 read; a write and read watch over messages, menus and
room changes showed only the clearing of the page at start).

## Secret words and the link cable
* Secrets: 20 symbols (game), 15 (rings), 5 (memories); 6 bits per symbol, index into the table of 64. The tables of both games are the same,
  so a secret of one English game works in the other. Secrets of the Japanese cartridges use kana and cannot be typed.
* Cable: one player chooses "Use Link Cable", the other waits at the title screen. Data are the files themselves, the
  text is not involved. English with English was tested in both directions; the save files keep the Japanese format.

## Tools
`extract.py` (messages to `script/zelda/*.json`, keeps translations), `tr.py` (show / enter / check / preview), `build.py` (images),
`verify.py` (checks of the images and patches), `playtest.py` (shows every message in the emulator and compares the box pixel by pixel),
`tools/gbc/` (SameBoy 1.0.2 core driven from Python, two machines on a cable, disassembler).

    tools/gbc/build_emu.sh DIR; export GBEMU=DIR
    python3 tools/zelda/build.py AGES.gbc SEASONS.gbc OUT
    python3 tools/zelda/verify.py AGES.gbc SEASONS.gbc OUT patches

Notes `playtest.py` gives that are not faults: a line with the player's name and then a colour (the game makes the gap), choices that go
on to another message for ever when always answered the same way (Seasons 2504, same in Japanese), 0700 (starts with a message chosen by the game),
lines with a picture (04xx, 0F49).

## Hardware rules (submission-style check)

`tools/zelda/hwcheck.py JAPANESE ENGLISH GAME boot|menus|text K/N|rooms` plays the same inputs on both ROMs while the
emulator records what the hardware does not allow: VRAM/OAM/palette access while the screen is drawn, LCD off outside
VBlank, locked save RAM, banks that do not exist, writes to ROM space, code outside ROM/RAM, invalid opcodes, stack
overflow. All of these were present in the Japanese code; the English images have them corrected (`build.py`, `vwf.asm`):

| Place | Japanese | English |
|---|---|---|
| LCD off, `00:02C1` (both) | waits for line $91, then writes LCDC with sound/STAT interrupts on; an interrupt in between can push the write out of VBlank | routine at `00:3F40`: last check of LY and the write with interrupts masked, retries if late |
| Animated tiles, `00:362F` (Seasons, western coast) | reads locked save RAM through the pointer of an empty slot | reads nothing (`00:3F80`); slot is switched off either way |
| Intro, `03:4FC5` (Ages) | `ld (hl),$5A` with HL already overwritten writes to ROM space | removed |
| Header | region letter J, destination 00 | region letter E (`0142`), destination 01 (`014A`); checksums redone. The game reads neither, nor does the other cartridge |

Not changed: if the warp map (menu 5) is forced open with no room visited, it hangs with the LCD off in both languages.
That was only seen by forcing it from the test; no way to reach it in play is known, but it was not ruled out.
