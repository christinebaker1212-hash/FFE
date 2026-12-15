# Kakuge Yarou - Fighting Game Creator (PlayStation, Japan): engine notes

Source disc: `Kakuge Yarou - Fighting Game Creator (Japan).bin` + `.cue`
(one MODE2/2352 track), SHA-1 of the .bin
`412a7d7058a8685d21fd76871d7ce93a1c71e539`. Only this original Japanese disc
is used. No existing English patch is used for anything.
In-game testing needs the Japanese BIOS `scph5500.bin`.

## Disc layout (ISO9660)

| File | LBA | Size | Contents |
|---|---|---|---|
| `SYSTEM.CNF` | 0x17 | 68 | `BOOT = cdrom:\SLPS_025.95;1` |
| `SLPS_025.95` | 0x18 | 372,736 | main executable (all the text) |
| `GAME.DAT` | 0x4A1E | 10,698,752 | 283 compressed files (graphics) |
| `D.DAT` | 0xF126 | 84,010,521 | not yet examined |
| `0.XA` `1.XA` `2.XA` | | 38,436,864 each | XA audio |

## Executable

- PS-X EXE, text loads at `0x80010000` (file offset + 0x800 = RAM − 0x80010000),
  size 0x5A800, entry `0x80056A60`.
- `$gp = 0x80069D80`, verified: it is set at `0x80056ADC` (`lui gp,0x8007 / addiu gp,-0x6280`).

## Text

All on-screen text is Shift-JIS, zero-terminated, inside the executable.
`tools/kakuge/extract.py` writes it to `script/kakuge/`:

| File | Strings | RAM range | Notes |
|---|---|---|---|
| `profiles.json` | 14 | 80010038–8001016C | 7 × (description, name), pointer table |
| `moves.json` | 407 | 80010178–80012270 | per character: 26-byte slots, then 10-byte slots (padded with spaces) |
| `voices.json` | 20 | 8001250C–8001265C | battle shouts (pointer table) |
| `memcard.json` | 61 | 80012BBC–80012E7C, 80013F2C–80014504 | memory card load/save |
| `editor.json` | 77 | 80013278–80013BAC | editor prompts and help lines |
| `story.json` | 46 | 80014AC4–800155A0 | built-in story mode dialogue |
| `system.json` | 43 | 80069EA0–8006A018 | short words read through `$gp` |

Total: 668 on-screen strings. Not translated, by design:
- debug console prints (end in `\n`): `動作が壊れたので補正`, `読込エラー`,
  `★キャラ削除`, `展開 op:…` (×2), `圧縮前 %d → 圧縮後 %d`;
- the kana cycling tables at 80015738–8001589C and 8006A054–8006A0D4
  (hiragana/katakana/small/dakuten variants of one key in name entry);
- the name-entry grids (see below).

Move order by character (the profile order): L-BISS, Battery Kudo, Okuda Kei,
Shigihara Ai, Shia Chen, Kai Mitnick, Yatsuzuki Tetsu.

### Space limits

- Move names: the slots are fixed-width arrays referenced by pointer (`w` refs),
  so a longer English name means a new table elsewhere and repointing.
- The `$gp` words at `0x80069EA0`–`0x8006A0DC` are loaded with `addiu rX,gp,imm`,
  so moved text has to stay within ±32 KB of `gp` (0x80061D80–0x80071D7F) or the
  loads must be rewritten as `lui/addiu`.
- Multi-line messages are built from separately-addressed pieces
  (e.g. `メモリーカード差込口１に` + `メモリーカードが見つかりません`);
  `%16s` is the 16-byte creator name, `%10s` a 10-byte name.
- Long help lines contain runs of full-width spaces (`　`) used as a line break by
  padding to the box width. The English needs a real break, so this goes with the
  wrap patch below.

### Renderer (original)

- Text renderer at `0x8004767C`. Bytes `0x20`–`0x5F` draw from a built-in 8×12
  font at `0x80063298` (capitals only). Every other code goes through the BIOS
  kanji font (Shift-JIS).
- `0x800479D0` is not a help-box wrapper (as first assumed): it builds the
  candidate list of the name-entry screen. Help lines are drawn line by line by
  the message routines below.
- Name entry letter grids: `0x800158A8` (full-width A–Z, symbols, digits, 132 bytes)
  and `0x8001592C` (hiragana, 124 bytes); `0x800159A8` is a blank grid.

## The English build (`tools/kakuge/build.py`)

`python3 tools/kakuge/build.py ORIGINAL.bin OUTPUT.bin` checks the SHA-1 of the
original disc and writes the English image (same size, EDC/ECC recomputed by
`disc.py`). `verify.py` checks every reference and draws every string through the
patched routines in a CPU emulator (unicorn, with the BIOS font).

- **Renderer** (`asm_render.py`): a new routine in place of `0x8004767C`, same
  interface. Bytes `0x20`–`0x7F` draw a proportional Latin font (`font.py`; a
  normal and a condensed set, each widths[96] + bitmaps[96×12]); bytes ≥ `0x80`
  still go to the BIOS font through `Krom2RawAdd`; `0x01`/`0x02` switch the
  condensed set on/off; `0x03` switches to monospaced 8-px cells (as the old
  font); `0x10`–`0x1F` move the pen to x = 16·n (columns). Ink and
  shadow colours are as before (ink 1, shadow 2 one pixel to the right; ink
  replaces a shadow, a shadow never covers ink). The 12 Latin rows go to rows
  2–13 of the 16-row line so they sit where the kanji did.
- **Load delay**: the R3000 has a load delay slot (the instruction after a load
  still sees the old register). unicorn does not model it, so a hazard is
  invisible in `verify.py` but real on the console and in Beetle PSX: an early
  build read a pixel byte in a branch delay slot and used it at once, which
  smeared every glyph. `asm_render.load_hazards` checks every routine we
  assemble, and the build fails on a hazard.
- **Fixed-cell printf lines**: the story editor prints its values with
  `%2d%2d%4s%2d%2d` (demo) and `%3d %3d %3d %3d %3d` (match) into one line and
  shows 16- or 32-pixel pieces of it in separate boxes, which relied on the old
  8-px font. These formats (and the story number `%2d`) are stored with the
  `0x03` prefix (`build.FORMATS`); they no longer fit in place and are moved.
- **Character-select descriptions** (`profiles`, even ids) are drawn as one
  256-px line that the screen shows as two 128-px rows. They are word-wrapped
  into the two rows (row 2 starts with a tab to x 128), in the condensed set if
  the normal one would need three rows.
- **Message boxes**: `MSG` (`0x800468B0`) and the story routine (`0x80044FF4`)
  are rewritten to draw up to 3 lines split at `\n` (shared `LINES3` at MSG+8),
  so English help and dialogue wrap by pixel width instead of full-width padding.
- **Text placement**: strings that fit stay where they are; the rest are placed
  into the freed string areas (plus the old 8×12 font, no longer read), and every
  reference is rewritten. The `$gp` words at `0x80069EA0`–`0x8006A0DC` are reached
  by `lui`/`addiu` pairs, so they are placed in their own pool near the original
  area. Fixed slots (`%10s` move-name pairs, Cancel/OK on the name entry) are
  written as overrides with column tab codes. The memory-card save title is drawn
  by the BIOS, so it is stored full-width (`Kakuge Yarou Creator:%16s`).
  The zero padding after a string is not always free: the `$gp` variables at
  `0x80069EA8`–`0x80069EB7` and the empty string at `0x80069EF4` (the blank row
  of the name-entry candidate view) sit in the padding of extracted strings, so
  any referenced address inside a padding ends that string's room and is kept.
- **Name entry**: the hiragana grid becomes `a`–`z`, punctuation and digits; each
  letter cell offers its capital as the variant, and the kanji-candidate ranges
  are emptied (first > last).
- **Graphics**: `graphics.py` redraws the Japanese pictures in GAME.DAT, then
  `gamedat.rebuild` lays the files out again and the file table in the EXE is
  rewritten (see below).

## GAME.DAT

- 283 files; the file table at `0x80061D38` holds (sector, size) pairs.
- Custom compressor, decoder at `0x80047318`: a control byte with a 2-bit command
  plus a 6-bit count; the commands are zero run, literal, byte run and back-reference
  (distance 1–255, or a multiple of 256). `gamedat.compress` is greedy;
  `gamedat.compress_best` finds the cheapest parse and is used for a file that
  would otherwise need more sectors than the original. The decoded files are
  standard TIM images; file 4 is an archive of separately compressed TIMs.
- `rebuild` keeps every file in its original sectors when its sector count is
  unchanged, so a patch only carries the files that were redrawn.

### Redrawn graphics (0-based file numbers)

| File | Picture | English |
|---|---|---|
| 3 image 11 | move-attribute icon sheet | MULTI HIT, DOWN, LAUNCH, BLOW AWAY, AIR ONLY, FIRE, BOLT, NO GUARD ×4, THROW, YAROU n BAR(S), RECOVER, STK/CHG/SP, NONE (未使用: the game shows a 32-pixel strip of it), YES/NONE/ATTACK/DEFENSE |
| 3 image 12 | title-screen wallpaper tile | rebuilt from the new logo |
| 4 (archive) | editor and menu frames | every label, tab and title |
| 5 image 0 | title logo | KAKUGE YAROU, same gold/silver/copper lighting |
| 15, 32, 43 | stage backgrounds | 大福飯店 → DAIFUKU RESTAURANT; 清酒 → SA·KE, 愛のしじみ汁 → CLAM SOUP OF LOVE; 全クラス合同 学芸会 → ALL-CLASS JOINT · SCHOOL ARTS SHOW |
| 165, 199, 213 | their stage-select thumbnails | follow the redrawn stages |
| 143–146 | story title cards 開幕 / 終劇 / 警告 / 完 | Opening / Finale / WARNING / The End |
| 274–277 | the same cards as thumbnails | |
| 151 | continue screen | I'll give you one more chance / Try Again / Give Up |
| 282 | staff roll (8 pages of 256×256) | every Japanese line, in two columns as drawn |

The other neon signs in stage 32 are a few pixels of scribble and are left as
drawn; so are lines of the staff roll already in Latin letters.

Tools: `gfx.py` (TIM canvas, small fonts, lettering helpers), `logo.py` (the
logo), `brush.py` (brush lettering for the title cards), `credits.py` (staff
roll), `signs.py` (repainting and lettering in 8-bpp stage art).

## Testing in an emulator

`tools/kakuge/play.py` runs a libretro core headless (tested with Beetle PSX,
software renderer, built from source with `make HAVE_HW=0`) and follows a
script of `wait`, `press`, `shot`, `save`/`load` (savestates), `dump` (RAM) and
`sram` (memory card) commands:

    python3 tools/kakuge/play.py mednafen_psx_libretro.so GAME.cue BIOS_DIR SCRIPT OUTDIR

Running the same script on the Japanese and the English image gives
screenshot pairs to compare. Menus confirm with ○.

`poke ADDR HEX` writes RAM once; `pin ADDR HEX` writes it before every frame
until `unpin`. A button written `2/circle` is pressed on controller 2 (VS
Battle needs both pads). Fighter state is in two 0x118-byte structs; the
health word (100 = full) is at 0x8006A724 for the left fighter and 0x8006A83C
for the right. With `pin 8006a83c 00000000` every round ends in a K.O. as soon
as it starts, so a script of `press circle` / `wait 20` / `shot` runs a whole
story route — every text box, VS card, speech bubble, ending and the staff
roll — in about 400 shots (two and a half minutes). `pin 8006a724 00000000`
loses instead, for the continue and game over screens.

Played through this way in both images: all seven story routes to their
endings and the staff roll, continue / game over, VS Battle (two pads) to the
result, User Game with an edited match, Options (every value), Memory Card,
and in the editor every tab, every text-entry prompt, the special actions and
battle type, the story demo / match editor with Color Adjust, character
create / delete, and the graphic editor with its palette, grid and menu.
