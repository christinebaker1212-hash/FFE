# Pocket Monsters (Game Boy): text engine

Red (Rev 1), Green (Rev 1), Blue, Pikachu/Yellow (Rev 3), Gold (Rev 1), Silver (Rev 1), Crystal.
No disassembly or other translation was used: everything here comes from the ROMs.
Tools: `tools/pm/` (extract, translate, build, check), script: `script/pokemon/`, English: `translations/pokemon/`.

## How the Japanese games store text

- One byte per character; the character tiles stand in video RAM at 80–FF, one tile per kana. Codes below 60 are
  commands or kana with a voicing mark, which is drawn into the row above. `50` ends a string.
- A *text stream* begins with command bytes (`00` text, `01` string from RAM, `02` packed number, `09` number, `06` wait for a
  button, `08` code follows, `0a` pause, `0b`… sounds; Generation 2 also `14` name buffer, `15` day of the week), then the
  characters. `4f` lower row, `51` new page, `55` wait and scroll one row, `57` end, `58` wait and end.
- Text stands beside the code that uses it, in nearly every bank. The pointers are immediate operands
  (`ld hl,text`), map tables and script commands. `extract.py` finds the streams by these references and by their shape;
  `extract_menus.py` finds the strings that the code prints with `ld de,string / call PlaceString` or through tables.
- Names of Pokémon, moves, items, trainers, places: fixed-width (5 letters for Pokémon) or 50-terminated lists; see
  `extract.py`. Encyclopedia entries: own bank(s), `extract_dex.py`.
- Lettering in pictures (title, "PP", "ID No", trainer card, staff names, slot machine, town signs, the Super Game Boy
  borders): `lettering.py`, `gfx.py`; compressed pictures of Generation 2: `lz.py`.

| Game | free text routines | PlaceString | names, text and English code are added in |
|---|---|---|---|
| Red, Green | bank 0 | 0:0405 | banks 20–3f (ROM 512 KB → 1 MB, MBC3) |
| Blue | bank 0 | 0:194a | banks 20–3f (512 KB → 1 MB) |
| Yellow | bank 0 | 0:1798 | banks 40–7f (1 → 2 MB) |
| Gold, Silver | bank 0 | 0:0f46 | banks 40–7f (1 → 2 MB) |
| Crystal | bank 0 | 0:1057 | banks 60–7f, empty in the original (stays 2 MB) |

## The English engine (`tools/pm/engine.asm`)

- One narrow font (`translations/pokemon/gfx/narrow.txt`) for everything. Letters are drawn at run time, proportional,
  into free tiles; the tile map then points at them. The boxes and windows keep the size and place they have in Japanese.
- Text in a stream is replaced in place by `20 nn nn` (number of an English text), menus by `21 nn nn` or `22 nn`, names by
  `10–1f id`, two bytes that fit every buffer of the game. The game keeps copying them like its own five-letter names.
- Texts are compressed with a dictionary of letter groups (`translations/pokemon/dictionary.txt`).
- Free tiles: 80–E2 (C1–E2 while a keyboard with single letters is shown). When they run out the engine looks at the
  tile map and at the saved windows and frees everything that is not in use. In the party screen of Generation 2 it may also
  use the tiles of the map, which is loaded again afterwards.
- Work area: 48 bytes under the stack that no game uses (`df00`, Crystal `c000`), and a few free bytes of high RAM.
- Text box: two rows of 144 pixels (the lower one 136 in Generation 1, where ▼ stands in the row), wrapped at words, with a wait
  before every scroll. Where a Japanese page had no wait and the English needs more than two rows, the rows are 8 pixels
  apart on this page (up to four). Speed: a pause after every second letter, so that a text takes as long as in Japanese.
- Numbers that the game prints are drawn again in the narrow font by `Redraw`.
- Code of the games that counted on five-letter names or wrote letters to the screen itself is changed in
  `gen1_layout.txt` and `gen2_layout.txt`; every line there gives the address, the old and the new code, and the build
  stops if the old code is not found.

- Lesson in catching (Generation 2): the game presses its own buttons from a list that counts reads of the pad. The original
  reads the pad thousands of times while it writes a text, the engine only now and then, so `gen2.py: tutorial()` takes
  the measured difference out of the list; the lesson runs as long as in Japanese.

## Build and checks

```
python3 tools/pm/build.py GAME ja|loc ROM_DIR OUT_DIR
```
`ja`: Japanese names of Pokémon and moves; `loc`: the localized ones (`names_localized.py`). Everything else is the same.
The build checks the SHA-1 of the original, the width of every row, room for every string, and overlaps.

- `readback.py` plays every dialogue text in an emulator and reads the letters back from the picture.
- `placecheck.py` compares every window and frame with the original.
- `release.py` builds all 14 versions, makes the patches and applies each one to the original again.
- `leftover.py` looks for Japanese text that is still in the ROM.
- `play.py` drives a ROM by script and takes pictures (PyBoy; DuckStation does not run Game Boy games).

## Text that no game shows

Translated where it is a string; these stay as they are because nothing refers to them: Red/Green 0x57196 and Yellow 0x57461
(second copy of a fisherman's text), the tails at Blue 0xffef and Yellow 0x5fde5, 0x2882, and an unused title screen in Crystal
(43:4009 with its picture at 43:40b1, 48b1, 5ab1).

## Limits that come from the hardware

- Typed names keep five letters: the save data and the link cable have room for five.
- A Pokémon without nickname that is traded to an unpatched Japanese cartridge shows a wrong name there, because its
  name is stored as a number. Between two patched games of the same kind it is right.
- Names that the game gives itself (the rival before he is named, Mother, gift Pokémon) are saved as numbers in the name lists; new
  entries go to the end of those lists, so that saves stay right with later versions of a patch. A save file from
  the unpatched Japanese game keeps its Japanese letters in names, for which the English font has no pictures: start a new game.
- Generation 2 checks every nickname (Gold 1:6a71; in Crystal also 5f:5073, for mail and the Battle Tower) and turns letters that no
  name can have into question marks. The name codes 10-1F and the byte after them have to pass, see the end of `gen2_layout.txt`.
