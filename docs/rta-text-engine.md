# RPG Tsukuru Advance (RPGツクールアドバンス) - text engine notes

GBA cartridge, 8 MB, title `RPGTCOOLGBA`, 64 KB flash save, ARM7TDMI (THUMB code at ROM `0x000000`-`0x0effff`).
Addresses below are file offsets; add `0x08000000` for the address the game uses. There is one ROM: no disc image, no
overlays (code runs from ROM) and no load-delay rule. English build: 16 MB, original first 8 MB patched in place.

| Image | SHA-1 |
|---|---|
| Japanese ROM (8,388,608 bytes) | `bb8781959c82e58963b40263061d4a3155f6e880` |
| English ROM | see `patches/README.md` |

## Where the Japanese was
| Store | Place | Format | Limit |
|---|---|---|---|
| Program text (3,283 strings) | `0x0f0000`-`0x137000`, the ranges in `tools/rta/extract_rom.py` | 16-bit glyph codes, 0 at the end, reached by pointers in code pools and tables | the cells a window reserves |
| Strips without terminators | `FIELDS`, `COUNTED` in the extractor (inn, church, shop, save point window) | fixed fields side by side | same |
| Jewel Keeper | LZ77 at `0x71ee14`, pointer `0x00feb0` | a save image, see below | save record sizes |
| Tutorial | LZ77 at `0x79ed28`, pointer `0x018bc8` | a save image | save record sizes |
| Sample data of the editors | `0x71b2b4`-`0x71ee14`, not packed | a save image | save record sizes |
| Lettering in pictures | resource table `0x0fb40c`, 383 entries (tiles, palettes, layouts; some LZ77) | 4 bpp tiles + map | tiles freed by the old lettering |
| Lettering in sprites, logo, endings | `tools/rta/sprites.py`, `make_logo.py`, `script/rta/gfx/` | | |
| Kana to kanji dictionary of the keyboard | `0x12d168`-`0x134b8c` | reading + glyph codes | stays Japanese, it is the input method |

The debug and error texts (save failed, file damaged, link errors, Turbo File) are in the program text and are translated.
On purpose still Japanese: the keyboard's kana and kanji pages with their ひら / カナ tabs, so that Japanese can still be typed.

## Glyph codes
`tools/rta/table.py` (`MAP`). `0x11`-`0x8ff` are glyphs of the 8 x 16 font at `0x72b184`, `0x0a` = new line, `0x0b00`-`0x10ff` =
name codes (kind in the high byte: 0b keyword / hero, 0c class, 0d item, 0e skill, 0f monster, 10 map). In JSON they are `{B03}`, `{D97}`...
In save data text is packed to bytes: glyphs up to 0xff one byte, others high byte first.

## Save image (user game, Jewel Keeper, Tutorial, samples)
Header `RPGTCOOL GBA`, section table at +0x48 (offset, length): 0 system (element names), 1 title + maker, 3 heroes, 4 classes,
5 monsters, 6 skills, 7 items, 9 keywords, 11 maps, 12 messages. Records carry their own length, so the English takes
exactly the bytes of the Japanese (next section). Play data at `0xf000`, sum at the end of the 4 KB block.

**Trap:** at power-on `0x001958` compares the start of each of the first 15 4-KB blocks with 16 bytes of `ff`; one hit and the whole chip is
"empty" and gets reset. Padding made of `ff` did that. The padding is therefore `ff` x 7, `fe`, ... and `build.py` / `check.py` refuse
15 / 16 `ff` in a row.

## How the English is drawn
Each Japanese string is overwritten by a **token** that keeps its length; the English is in the new half of the ROM.

- ROM strings: `0x8000 + id`, then filler `0x00ff` up to the old length, then the old 0.
- Save data, 3 or more bytes: `09 HH LL` + filler (`ff`, `fe`, `08 ff`); 2 bytes: `08 60+id` (ids below 159 only).
- Message boxes: every 8 pixels of a line is one cell `0x4000 | line << 11 | column << 7 | 7 bits of the id`, so the typewriter effect,
  its speed and its sound run cell by cell as before.

`tools/rta/src/engine.c` (linked at `0x800000`) replaces the draw routine `0x01023c` and the message expander `0x0df220`. Letters are proportional
(`font_en.py`: normal and condensed); a line that does not fit its cells in normal letters uses the condensed ones, both lines
of a page together. `rta_overflow` is called for anything still too wide; the tests put a breakpoint there. Heroes', items' and other names inside a message are looked up when
it is drawn, so names the player types keep working, in Japanese or in English.

String data: ASCII; `01 hi lo` a Japanese glyph (unused in the final script), `02` / `03` capital / capitals, `04 n` centred in n cells, `05` pattern for sentences that the
game puts together from pieces, `0b`-`10 n` names, `13 n` column, `14` / `15` condensed / normal, `16` plural s (not drawn after 1), `{ | }` = heart, note, spade.

Hooks are listed in `tools/rta/hooks.py`: `hook()` replaces a routine, `bl()` one call. The buffers of the engine (0x500 bytes) come from the start of
the heap (`0x02011b38`; literal at `0x0eb6f8` moved to `0x02012038`). The keyboard turns a token into typed letters when a text is opened
(`kb_load`) and leaves the token alone when nothing was changed (`kb_store`); `encode` writes tokens into save data.

## Windows
A window object is made at `0x015840` from a definition: byte 3 = number of text slots, +4 = pointer to the width of each slot in cells, +8 = VRAM to reserve
(ffff = sum of the slots). `0x0162cc` draws a popup entry, `0x016340` a slot, `0x0168fc` / `0x0169fc` printf-style. English words that needed more room got wider
slots or frames: the table in `hooks.py` holds address, old and new bytes, and the build stops if the old bytes differ. Notices that size themselves by the
text length ask `needs()` instead of counting units.

## Files
- `tools/rta/extract_rom.py`, `extract_games.py` - Japanese to `script/rta/*.json` (existing `en` kept when `ja` is unchanged)
- `script/rta/en/*.txt` - the English, one line per string: `|` next page, `\` line break, `^` / `^<20>` centred, `` ` `` condensed, `` `5 `` column 5,
  `` `s `` plural s, `=` keep the original, `@` pattern, `{+B03}` / `{*B03}` name with a capital / in capitals. A string without a line of its own takes the English of the same Japanese.
- `script/rta/gfx/*.txt` - lettering in pictures
- `tools/rta/build.py jp.gba en.gba workdir --strict` - build; needs `arm-none-eabi-gcc`. Stops on untranslated or too long text
- `tools/bps.py make jp.gba en.gba rta_en.bps`
- `tools/rta/check.py jp.gba en.gba rta_en.bps workdir/sym.json --merge` - all automatic checks; copies the English into the JSON
- `tools/rta/gba.py`, `gbadrv.c` - drives the mGBA core (libmgba 0.10.2) from Python: keys, breakpoints, memory, save states, pictures

## Saves and other cartridges
- A save made on the Japanese ROM works; its text stays as it was typed (Japanese).
- Data of the English ROM holds tokens. Text the player typed is ordinary text, but the English of the built-in tutorial and samples only shows on the
  English ROM. Trading such data to a Japanese cartridge shows wrong signs there.
- String ids depend on the build. A later English build with changed texts can show wrong built-in text in an old save; clear the data and load the tutorial again.

## Tested
mGBA 0.10.2 core, always the same key presses on the Japanese ROM beside it; fresh boots and boots with flash written by the game itself. DuckStation is a PlayStation emulator
and cannot run a GBA ROM. Not tested because it needs a second machine or the accessory: a finished cable trade and the Turbo File screens after the connection check
(their texts pass the width checks; "Linking...", "Connection failed." and "A communication error occurred." were seen).
