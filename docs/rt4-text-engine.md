# RPG Maker 4 (RPGツクール4) — text engine notes

Two MODE2/2352 images with one data track each: **disc 1** RPG Tkool 4 (SLPS-02861, 107,805 sectors) and
**disc 2** Character Tkool (SLPS-02862, 24,339 sectors). Everything below was read from the discs and checked in RAM
with a scripted emulator. Tools: `tools/rt4/`. Text: `script/rt4/`.

# Disc 1

## Files
| File | LBA | Contents |
|---|---|---|
| `SYSTEM.CNF` | 23 | starts `SLPS_028.61` |
| `SLPS_028.61` | 24 | program, 552,960 bytes, load `0x80010100`, entry `0x80013eb4`, code to `0x80065000`, bss to `0x80166ee0` |
| `CDDATA.PCK` | 300 | everything else: 1073 members, table in the program at `0x80066fd8` (`0x800`, then u32 sector, u32 size; last entry marks the end), loader `0x80047394` |
| `MOVIE2/*.STR` | 30002– | 61 magic and summon movies; frames of each were looked at, none has lettering |
| `DUMMY` | 94155 | 27,648,000 unused bytes; the longer program is written here and the directory record of `SLPS_028.61` points to it |

`CDDATA.PCK` members: 0 title logo and shared pictures (TIM) · 1–6 code overlays · 90/91 sample game (scenario, system) as
memory card images · 92–95 sound · 96–135 music · 136–540 character pictures · 541–652 monsters · 653–1007 map tiles ·
1008 window graphics · 1009–1062 battle backgrounds · 1063–1072 placeholders.

| Overlay | RAM | Job |
|---|---|---|
| 1 | `0x8016f400` | the player: field, menus, shop, title, staff roll |
| 2 | `0x8016f400` | start menu |
| 3 | `0x8016f400` | on-screen keyboard, kana-kanji dictionary, all name lists of pictures, sounds, effects |
| 4 | `0x801a1800` | battle |
| 5 | `0x80183800` | map and event editor |
| 6 | `0x80183800` | database editor, memory card screens of the editor |

## Text stores
| Store | Script file | Format | Reader | Limit |
|---|---|---|---|---|
| program | `exe.json` | Shift-JIS, NUL ended, 4-byte slots, reached by data pointers or `lui`/`addiu` pairs | menus `0x800192b4`; memory card text; save titles | slot, or moved (below) |
| overlays 1–6 | `ovl1`…`ovl6.json` | same | same | same |
| sample scenario | `scenario.json` | member 90: memory card file, LZSS (4 KB window, 18 byte matches), 32-bit sum | event interpreter `0x80182dd4` | 31 columns per line, record lengths are rebuilt |
| sample system | `system.json` | member 91: same container | database | fixed fields: names 16, item texts 32, words 8, commands 14 characters |
| pictures | `images1.py` | members 0 (logo), 634 (警告1, 警告2, 制裁 on a monster: WARNING 1, WARNING 2, PUNISHMENT), 977 (town signs) | — | same size |

Records of the sample data: u32 (type in the low byte, length in halfwords above), u32 id, payload; `0xffffffff` ends.
Rows marked `"copy": n` are copied byte by byte inside a function; their English must fit *n* bytes with the NUL.
Rows with `"ref"` tell how the text is reached. `tools/rt4/strings.py` finds the texts by their references and checks
that every one decodes and encodes back to the same bytes.

Control codes: `\n` new line · `\t` + 3 digits = text colour (`{C:578}`) · `\b` + digit = line spacing (`{L}`) · trailing
`\a\a` = "!" with a sound (`{BEL}`) · F080–F08F = the game's own glyphs (`{G:f08d}`), mostly buttons and arrows.

## Drawing
`0x8005cd74` compiles a string to 16-bit codes: a glyph slot number (0–0x2f3), `fffc` space, `fffe` new line, `fffd xxxx`
colour, `fffb` line spacing, `ffff` end. The glyph cache (`0x80159eb0`, 756 entries: character, 2 state bits + 10-bit use
counter) is filled into VRAM at (768,0) and (704,0) by `0x8005d890`, one 12×12 cell each; `0x8005d7cc` gives the codes
back. `0x8005d204` draws the codes: sprite plus shadow for each character, 12 pixels apart. Bitmaps are 11×11 one-bit
cells found by `0x8005c8b0`.

Menus are static structures. A window has: item list, heading list, x/y, padding, `w h ix iy cols rows` in 12-pixel cells,
column width, cursor width. An item has a flag word, a text pointer (direct or through a pointer) and a second text.
All open menus share a pool of 8 × 468 codes at `0x80096fb0`.

## English engine (`tools/rt4/engine.c`)
26,768 bytes in the RAM between the end of bss and the overlays, `0x80166ee0`–`0x8016f400`. Nothing in the code of the
program or any overlay refers to this range, and it stays zero in RAM through editor, game and battle on the Japanese disc.
The code rides behind the program (inside its bss), a stub moves it to its place before the C runtime starts and
flushes the instruction cache.

- One-byte characters 0x20–0x7e are drawn from a proportional font (`font.txt`, advance table built with it). Japanese
  characters keep the 12×12 cells, so games written in Japanese look as before.
- One ASCII byte counts as half a full-width cell, so fields, cursors and centring keep their arithmetic. Runs of two
  or more spaces snap to 6-pixel columns.
- Words are never split: text that reaches the right edge of its window moves to the next line as a whole word.
- The drawing routine stops before the end of the primitive buffer (`0x800f1d68`, 2 × 98,800 bytes).
- The code pool of open menus is handed out back to back instead of in fixed shares, so the long English lists fit.
  Highest use seen: 3068 of 3744.
- Strings that do not fit their slot are moved into freed Japanese strings of the same module, or into the engine's
  string pool; pointers and `lui`/`addiu` pairs are rewritten.
- `layout.py` widens every window until its texts fit (393 windows) and moves numbers that stand inside a gap.
- Button captions ("Back", "Test Play" ...) were pieces of a picture with kanji; they are drawn as text.
- Default words that are longer than their save field ("Consecutive Magic" in 14 letters) are stored as a two-byte token and
  read back in full everywhere. While such a word is edited the keyboard shows what fits the field; unchanged, it is
  restored in full.
- The on-screen keyboard types ASCII on its letter pages; the kana pages and the dictionary still work.

## Save files
Titles are ASCII: bytes 0–31 kind and number, 32–47 project name, 48–63 time; the BIOS shows 0–15 and 32–47. Saves of the
Japanese disc 1 load, and Character Maker data from both the Japanese and the English disc 2 is read. The other way round,
the *Japanese* disc 1 does not show the names of data saved with the *English* disc 2.

# Disc 2 (Character Tkool)

| File | Contents |
|---|---|
| `SLPS_028.62` | program, load `0x80010000`, entry `0x8001c7b4`; every text (`disc2.json`, 369 strings) is between `0x80010000` and `0x8001c800` |
| `DATA.NPK` | 43 pictures; 1024-byte chunks, LZSS; table at `0x800a29b0`. Changed: 3–5 (menu background), 33 (test screen list), 34 (its box) |
| `ANM_TTL.APK` | title logo |
| `SAMPLE.IDX/DAT` | sample drawings; their names are codes (P-001), nothing to translate |
| `DUMMY.DAT` | unused; holds the longer program |

Four text renderers: **A** 13-pixel object font (`0x800bfea0`: captions, help balloons, dialogs), **B** 8×16 console
(memory card utility), **C** full-width letters from a texture (names of saved data), **D** outlined letters of the monster window
(`0x8003f0b4`). `engine2.c` (8,904 bytes) lies directly behind the program's variables at `0x801f6f60`; the heap, which the program
never uses, starts behind it. Over 26 KB of stack stay unused at the deepest point measured.
A and D draw English proportionally; B draws ASCII by itself; C keeps full-width letters.

Help texts have `px` and `lines` limits in `disc2.json`, taken from the balloon size (250 pixels, 4 lines).

## Left as they are
- `SAMPLE.IDX` codes; the size tags Ｓ－ Ｍ－ Ｌ－ ＬＬ; kana in the font textures.
- Two kana pages of the name entry screen that the program can no longer reach.
- Brush strokes on the hanging scrolls in map picture 977: no readable writing.
- ATTACK, EXTRA, GUARD, TEST PLAY and all other lettering that is English on the Japanese disc.

# Building
```
python3 -I tools/rt4/build1.py  SOURCE1.bin OUT1.bin
python3 -I tools/rt4/build2.py  SOURCE2.bin OUT2.bin
python3    tools/rt4/bpsbig.py  make SOURCE1.bin OUT1.bin patches/rt4_disc1_en.bps
python3 -I tools/rt4/verify.py  1 SOURCE1.bin OUT1.bin patches/rt4_disc1_en.bps
```
The build needs `mipsel-linux-gnu-gcc`, `verify.py` needs `numpy`. The build stops if the source is not the untouched Japanese image, if a patch breaks a load
delay slot (`asm.check_load_delay`) or overwrites the target of a branch (`asm.check_sites`), or if a string does not fit.
`verify.py` checks every sector (address, EDC, ECC), the file system, both archives, the patch, that no Japanese is left in a text
store, and the width of every fixed text.

## Tested with
SwanStation (the libretro core derived from DuckStation), driven by script, always from a fresh boot of the built image and
with the Japanese disc as the control: title, both sample game modes, intro, field menus, shop, inn, battle, staff roll, all
editor menus and all 42 event commands, memory card load, save, copy, delete and format, import of all six kinds of Character
Maker data; on disc 2 all six editors, their help balloons, test mode, device settings and the memory card utility. Random-button
runs watched the engine's code, the free RAM, the glyph counters and the code pool.
