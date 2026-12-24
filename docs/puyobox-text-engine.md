# Puyo Puyo Box (PlayStation, SLPS-03114) — text engine notes

Single disc, raw MODE2/2352, 141 853 824 bytes. Everything below was read from the programs or measured in RAM in
DuckStation; nothing is taken from outside documentation. Addresses are RAM addresses unless "file" or "LBA" is said.

## 1. The disc

Eleven PS-X programs with a common engine (a bytecode VM that moves sprite objects). `SLPS_031.14` (boot, main menu,
party menus; loads at 0x80120000) starts one of ten others (all at 0x80010000): `PUYO1` Puyo Puyo, `PUYO2` Puyo Tsu,
`KOUSIKI` Official Match, `PCOMI` Puyo Comi!, `QUEST` Puyo Puyo Quest, `GOCHA1` Jumbled solo, `GOCHA2`/`HORI2` two
players, `HORI4` four players, `MINPUYO` everyone.

| Files | What |
|---|---|
| `FIL_*.VDD`, `<dir>/*_GRP.VDD` | pictures: raw 4 or 8 bit pixels, the size is in the program |
| `*_SEQ.VDD` | scene files (scripts, sprite rectangles, texts); `RPG_SEQ` = Quest towns and `ITEM_DAT` |
| `*_SND.VDD`, `RPG_MAP.VDD` | sound, maps |
| `32M.BIN` | 32 MB of zeros that no program names; archives that grow move there |

**VDD**: `u32 count`, records `{char name[16], u32 sector, u32 size}`, members on 2048-byte sectors. The programs do not
read this table: each keeps its own directory `{sector, packed size, unpacked size}`, which must be updated as well.
**CNX** compression: see `tools/puyobox/vdd.py`.

A scene file ends in 32 bytes that start with its load address (e.g. 0x801b5270 for `PP?_TTL`, 0x801a6270 for
`MENU?`/`PCOMI1`, 0x801b0270 for `MCRD1`, 0x80199a70 for the Quest towns, 0x801a1a70 for `ITEM_DAT`). Pointers inside are absolute.

### Sprites

A sheet is a 12-byte header `0,0,W,H,0,0` followed by frames of 12 bytes `{u, v, w, h, xo, yo}` (s16), drawn at
`x - xo`. A rectangle may not cross a 256-pixel border of video memory. Useful VM words:
`2812 9700 SHEET 0 0 ptr` (register sheet), `63 NN SHEET16 0001 0000` (composite), `1080 6c00` sheet, `1080 6a00` frame,
`1180 5000/5400` x / y. The rule-select lines of `PUYO2.EXE` (0x800122b8) are records of s16: `-16 sheet`, `-10 clut`,
`-15 x y frame..`, `-1` end. Portraits of the battle screens are built from 8x8 tiles; `.CEL` lists the tiles that replace others.

## 2. Text stores

| Store (script file) | Where | Format | Reader | Limits |
|---|---|---|---|---|
| Quest dialogue (`quest_*.json`) | `RPG_SEQ.VDD`, 12 scene files at 0x80199a70 | Shift-JIS words + `FFnn` commands (dispatch table 0x800B2998), inline in the VM script after word `21 00 00 00` | putc 0x8002BA40 | buffer 0x8000 bytes; window 216 px, 4 lines of 12 px |
| Quest items (`quest_items.json`) | `ITEM_DAT` at 0x801a1a70 | pointer table, 20-byte records with name and description pointers | same | buffer 0x6000 bytes |
| Quest program (`exe_quest.json`, `quest_exe.json`) | `QUEST.EXE` | Shift-JIS, NUL; pointers and lui/addiu pairs | several | per row (`room`) or relocated |
| Comic scenes before a match (`manzai1/2.json`) | `PP1_SEQ`, `PP2_SEQ`, one file per opponent | operation E0 -> `{x,y,w,h}` + two-byte codes `tN wN qN rr ss xx/mm cc ee`; up to 80 characters per scene | own typewriter | bubble w x 16 px, h lines of 24 |
| Opponent introductions (`cast.json`) | `PP2_SEQ`, operation 1C / 0x80017A5C | two-byte codes `rr wN pp ee`, characters from a list at 0x800100FC | own typewriter | panel width checked in `cast.py` |
| Memory card messages, how-to-play demos, rule lines, Puyo Comi! windows (`fftext.json`) | `MCRD1*`, `MENU1`, `MENU2`, `PCOMI1` | 16-bit codes: < 0xFF00 a glyph (index into a sprite list), else a command | renderer A (sprites; SLPS 0x80134728, PUYO2 0x800523D0, PCOMI 0x80029044, KOUSIKI 0x80041C34) and B (canvas) | widths and lines in `fftext.STORES` |
| "Secrets" of Puyo Tsu's opening (`scenes.json`) | pictures `P2_INFO4/5` + table in `PUYO2.EXE` | one sprite per character | FUN_80035b40 | 141 px x 7 lines |
| Party menus: help lines, attacks (`box.json`) | `GOCHA1/2`, `HORI2/4`, `MINPUYO` | `rr`/`ee`, `nn`; 60-byte slots, records of 0x84 bytes | canvas at (832,480); 12 x 12 letters | 2 lines / 3 lines |
| Puyo Comi! (`comi.json`) | `PCOMI1` + programs `PDA.BX`, `PDA_DBG.BX` | one byte per character = glyph number of `PCOMI03`, 0 ends, `FF 01` nickname, `FF 02` random number | own | name 10 cells, nickname 5, message 2 x 18, profile 12 x 18; 0xa000 bytes for the file |
| Program strings (`programs.json`, `exe_quest.json`) | all programs | Shift-JIS, NUL: debug messages, error messages, memory card save titles | printf / card | in place or relocated |
| Lettering (`pics.json`) | pictures of all archives | pixels | — | redrawn by `pics.py`; copies in several archives are found by content |

Save titles are full-width Shift-JIS (`ＰＵＹＯ　ＰＵＹＯ　ＢＯＸ　Ｓｙｓｔｅｍ`) because the BIOS browser needs it.

## 3. What the patch changes in the programs

All new code is C or MIPS assembled with the load-delay slots kept (`cpatch.py`), placed **inside functions that nothing
refers to** (`deadcode.py`: no jal, j, branch, data word or address pair anywhere reaches them), so no program grows.
`verify.py` checks every changed word for a register used in its load-delay slot.

- **Quest** (`patch/quest.c`): letters of Roboto Condensed at their own width; strings may hold ASCII pairs; `FF1F ptr`
  continues a text elsewhere in the buffer, so every message keeps its original address. Speech lines hang by 24 px.
- **Comic scenes, introductions, secrets** (`patch/manzai.c`, `cast.c`, `scenes.c`): proportional letters, with the letter
  speed set so that a message takes as long to appear as in Japanese.
- **FF texts** (`patch/fftext.c`): width in the glyph code; speed -1 becomes -2, i.e. about twice the letters in the same time.
- **Party menus** (`patch/box.c`): help lines and attack boxes with proportional letters. The right arrow of the attack
  box follows the width of the English name (functions 0x80040310/0x80040400 in GOCHA1).
- **Puyo Comi!**: the fields stay as they are, since they are also the record in the save and on the PocketStation.
  The three blank codes 60/90/C0 are `'` `"` `&`. Five codes whose letter exists twice (katakana ヘ ベ ペ リ look like
  the hiragana, and a second ～) are cells of two letters: `ED` uk, `7E` ai, `83` an, `F8` le, `FE` as. The
  keyboard gives the twin letter instead, so nothing can no longer be typed.

The name keyboards of Official Match and Puyo Comi! open on the kana page, as in the original; "ABC" (or R1) turns to
the Latin page.

## 4. Limits, measured

| Pool | Size | Highest seen |
|---|---|---|
| Quest objects (one per letter), 0x800be998, 0xE0 bytes each | 500; when empty the allocator 0x80014b14 hands out a dummy, no crash | 147 in the English shop list (Japanese 115), 110 at the wedding (Japanese 71) |
| Quest primitives, 0x7c84 bytes x 2 at 0x800dd4d0 | 29 696 bytes per frame | 9 960 (Japanese 9 600) |
| Objects of PUYO1, PUYO2, KOUSIKI, GOCHA1 (same allocator) | 500 | 79, 48, 36 (Japanese 15), 46 in menus, dialogs and matches; the longest text page has 66 letters |
| Objects of SLPS_031.14 (allocator 0x80122940, free list 0x8016d6c8) | 240 | 123 used (main menu, English) |
| `PCOMI1` | 40 960 bytes | see the build log |

Spaces make no object. The demo and rule texts draw into a canvas and use no objects.

## 5. PocketStation program

`PDA.BX` and `PDA_DBG.BX` (raw ARM, base 0x02000000, 65 536 bytes) are the same program; the second one is the test version
with its pictures 0x24 bytes earlier. Title at file 4..68, 32-pixel-wide 1-bit pictures from 0x31b8, 256 letters of 8x8
from 0x39b8 (drawn 6 pixels apart), words at 0x1244 and 0x1fbc. **DuckStation does not emulate the PocketStation**, so
this part was checked as pictures only and has not been run.

## 6. Left as it is

- Japanese that is not text: the character-order tables of the renderers, and the kana of the two name keyboards.
- Copies that no program can reach: PUYO1 members 056-088 (introductions) and 098, PUYO2's comic scenes 039-055 and
  Puyo Comi! pictures, the older `MM_MES` sheets, unused kanji of `PCOMI03`.
- The scribble on Satan's forehead in `ED_CHU` and the tiny signs of some town pictures: strokes without readable characters.
- `P2_EDIT:pieces` (個 behind a number) is empty in English on purpose: "4", not "4 pieces".
- Text that already was Latin: battle name plates, staff rolls, `STAGE`, `GAME OVER`, `PREASE WAIT`.

## 7. Building and testing

```
python3 tools/puyobox/build.py "Puyo Puyo Box (Japan).bin" "Puyo Puyo Box (English).bin"
python3 tools/puyobox/bpsdisc.py make "Puyo Puyo Box (Japan).bin" "Puyo Puyo Box (English).bin" patches/puyobox_en.bps
python3 tools/puyobox/verify.py "Puyo Puyo Box (Japan).bin" "Puyo Puyo Box (English).bin" patches/puyobox_en.bps
```

Needs Python 3 with numpy and Pillow, and `mipsel-linux-gnu-gcc`. `build.py ... [modules] EXE` makes an image that
boots straight into one program. Texts of every store are checked against their width and lines during the build.

Aids for test runs with `duck.py` (DuckStation, its GDB server for memory):

- Quest: byte 0x800fbdd4 = 2 runs the VM script at pointer 0x800fbdd8 (index 0x800fbdd5); `8c 00 08 00 8a 00 AREA ENTRANCE`
  (u16 words) goes to an area, the address of a word `21` shows that message. Money 0x800fbf5c, items 0x800fbf66, level
  0x800fbf48, EXP 0x800fbf54.
- Matches: field at player struct + 0x4c, 36 bytes per cell, 8 x 16; writing 0 to row 2, column 3 makes that player
  lose. Structs: PUYO1 0x800c9db8, PUYO2 0x800cab08, KOUSIKI 0x800b3250 (stride 0x139c); GOCHA1 0x800d1b20, GOCHA2
  0x800b8bb0, HORI2 0x800b91d8, HORI4 0x800b9508, MINPUYO 0x800b9260 (stride 0x1418).
