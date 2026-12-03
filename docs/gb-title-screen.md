# The Final Fantasy Game Boy title screen: one look for every port

Owner's decisions (2026-12-02, binding for FF1, FF2 and FF3):

- The title screen is the **Final Fantasy I・II cartridge's** (the 1994 Famicom compilation): its
  **SquareSoft** logo first, then the **FINAL FANTASY** logo with its underline and the
  **"© 1994 SQUARE"** line, all on the cartridge's blue.
- On 160 × 144 the logo is **stacked and centred**: "FINAL" over "FANTASY <numeral>" (layout A of
  the mock-up `build/mock/title_mock.png`; layout B, staggered, was not chosen).
- **The prologue plays before the title** (not after New Game): **A** shows the rest of a page that
  is still fading in, and on a whole page turns to the next; **START skips** the whole prologue
  straight to the title.
- **Extras are reached only from the title** (owner, 2026-12-02, binding for all three games): on the
  menu, one press of Down past the last word (Continue) changes the menu to show **only "Extras"**
  (in New Game's place, the other words gone); Up brings New Game / Continue back. A opens the
  game's Extras (FF1: Sound Test / Bestiary; the Arena / Boss Rush from the Bestiary). This is the
  **only** way into Extras: remove any other entry (a menu word, SELECT, a Config line) a game has.
  B in Extras returns to the title with "Extras" still showing. A game without Extras keeps the
  two-word menu (Down does nothing past Continue).
- **Continue fades like every other screen** (owner, 2026-12-02): the title fades out to black
  (white on the plain Game Boy, as all its transitions), the suspend question (or the file screen)
  fades in already drawn, and after the choice the map fades in as a file load does. No white
  flash, no window appearing before its screen.
- **Game art may live in the repo** (owner, 2026-12-02). The title art is extracted once from the
  cartridge into `tools/gbtitle/art/` and committed; each game's build lays it out.

FF2 (`tools/gb2n`) is the reference implementation (2026-12-02). This file is the plan for doing the
same in FF1 (`tools/gbn`) and FF3 (its GBC port), and the spec any change to FF2's title must keep.

---

## 1. The sequence

| # | Screen | What happens | Input | Time |
|---|---|---|---|---|
| 1 | SquareSoft | the logo, centred, faded in from black (Color / SGB) or white (plain Game Boy), held, faded out | A or START: fade out early | 16 + 150 + 16 frames |
| 2 | The game's own opening card (optional, per game) | FF2: its staff card (0F/F476: typed letter by letter, each letter rolling down into its cell with the rest of the row rolling along) | START: straight to the title; any button ends the card's hold | ~600 frames + hold 540 |
| 3 | Prologue | the game's prologue, a paragraph a page, lines fading in two at a time; the page waits for A | A: whole page now / next page; START: to the title | 63 frames per pair of lines |
| 4 | Title | FINAL slides in from the right and FANTASY <n> from the left (64 frames, eased), the underline draws left to right (20 frames), the © line and the menu appear | ↑ ↓ choose; A or START picks | — |
| 5 | → New Game | the game's New Game (party / names) | | |
| 5 | → Continue | the game's suspend prompt, then its file screen | | |

All of 1–4 is on one blue screen: there is no LCD-off between them, so no white flash on the
Color. The LCD goes off once, in V-Blank, when the title hands over (step 5).

Music: silent for 1–2 (FF2's card is silent on the NES), the game's prologue song from 3, carried
through the title into the file screen / New Game without a restart.

---

## 2. The art (`tools/gbtitle/art`, `tools/gbtitle/extract.py`)

Extracted from the user's `Final Fantasy I, II (Japan).nes` by running it in the NES emulator
(`build/emu`, cynes): its logo screen at frame 70 and its title screen at frame 400, cut at fixed
rectangles of the 256 × 240 picture.

```
python3 tools/gbtitle/extract.py "roms/Final Fantasy I, II (Japan).nes"
```

| File | From (frame, y0–y1, x0–x1) | Size | Content |
|---|---|---|---|
| `squaresoft.png` | 70, 112–119, 74–164 | 91 × 8 | SQUARESOFT (white, dark grey shadow, the red A accent) |
| `final.png` | 400, 112–151, 26–87 | 62 × 40 | the word FINAL |
| `fantasy.png` | 400, 112–151, 114–208 | 95 × 40 | the word FANTASY |
| `num_ii.png` | 400, 112–151, 218–229 | 12 × 40 | the numeral II (two strokes, cols 1–4 and 7–10) |
| `num_i.png` | 400, 32–71, 221–226 | 6 × 40 | the numeral I (one stroke, cols 1–4) |
| `underline.png` | 400, 75–76, 24–235 | 212 × 2 | the underline (solid white) |
| `copyright.png` | 400, 192–199, 80–167 | 88 × 8 | © 1994 SQUARE |

Each is an indexed PNG with the palette **0 blue (8,16,144), 1 white (236,238,236), 2 dark grey
(84,84,84), 3 red (152,34,32)**. The cartridge draws FF II's logo grey (152,150,152) until it is
chosen; the extractor takes it as white (the lit logo, as FF I's).

Numerals for every game (`title.numeral`):
- **I**: `num_i`.
- **II**: `num_ii`.
- **III**: `num_ii` followed at x 12 by `num_i` (18 × 40): the third stroke at the same 2-pixel
  spacing as II's own.

Re-run the extractor only if the cut changes; the PNGs are the source of truth in the repo.

---

## 3. The layout (160 × 144) — `tools/gbtitle/title.py`

Why stacked: the cartridge's logo is 204 pixels wide (FINAL 62 · gap 26 · FANTASY 95 · gap 9 · II 12).
Closing the gaps still leaves about 165 pixels, and any scaling breaks the pixel art. Stacking keeps
every pixel of the original.

All parts sit on whole tile rows so they can be shown in stages without touching a neighbour:

| Part | Pixels (x, y) | Tile rows | Notes |
|---|---|---|---|
| FINAL | x = (160 − 62) / 2 = 49, y 8–47 | 1–5 | centred |
| FANTASY <n> | x = (160 − w) / 2, y 56–95 | 7–11 | w = 95 + 9 + numeral width (II: 116 → x 22; I: 110 → 25; III: 122 → 19) |
| underline | x 10–149 (140 wide), y 98–99 | 12 | solid white, 2 pixels |
| New Game | y 104 | 13 | the game's menu letters, white |
| Continue | y 120 | 15 | white; dark grey (colour 0) when there is nothing to continue |
| © 1994 SQUARE | x 36, y 136 | 17 | centred |
| SquareSoft (own screen) | x 34, y 68 | 8 | centred |

The menu words are drawn in **the game's own menu letters** (its proportional font, a glyph
function passed to `compose`), left-aligned at x = (160 − widest word) / 2 + 4. The hand cursor
(the game's own, FF2's for FF2) sits at (word x − 18, word y − 4), the FF1 rule: fingertip just
before the text.

`compose(numeral, glyph)` returns the shared tiles (tile 0 = the blue), the SquareSoft and title
maps (20 × 18), the greyed Continue row, the FINAL word as 24 sprites of 8 × 16 (8 columns × 3 rows,
2 tiles each, the word padded to 64 × 48, letters colour 3, see-through 0), the rows of every
part, the menu words' positions, FINAL's landed (x, y) and FANTASY's landed x. Tile count: 144–152
(I, II, III), under the 224 a title may use (ids $00–$DF; $E0–$FF stay the engines' shared tiles).

`preview(d, path)` renders the SquareSoft screen and the finished title side by side for checks
(`build/mock/title_I.png`, `_II`, `_III`).

---

## 4. Colours on every system

The title uses **one 4-colour palette**, and the tiles' colour indices follow the menus' shading so
the same tiles read right everywhere:

| Index | Colour (Color) | Plain Game Boy (BGP %00110110) | Super Game Boy (menus' palette) |
|---|---|---|---|
| 0 | dark grey (84,84,84) | dark grey | grey (17,17,21) |
| 1 | red (152,34,32) | light grey | light (26,26,28) |
| 2 | blue (8,16,144) — the background | black | FF2's blue (1,2,18) |
| 3 | white (236,238,236) | white | white |

- **Color:** BG palette 0 from the composer's colours (RGB555 at build time, through the LCD
  colour correction like every palette). The FINAL sprites use OBJ palette 0 colour 3 (white): the
  engines' hand palette already has white there.
- **Plain Game Boy:** BGP %00110110 (`dmg_b0`); OBP0 %00011000 makes sprite colour 3 white. Fades
  lighten to white, the plain Game Boy's switched-off colour (the engines' rule).
- **Super Game Boy:** the menus' SGB palette (`sgb_menu`); the red accent shows light grey there.
  Fades use the SGB mask (black).
- Attributes (Color, VRAM bank 1) are cleared to palette 0 for both maps when the SquareSoft screen
  is set up.

---

## 5. The runtime (what each engine implements)

### 5.1 VRAM and registers

- **BG tiles in $8800 mode** (LCDC bit 4 = 0): ids 0–127 at $9000, 128–223 at $8800–$8DFF. The
  engines' shared tiles at $8E00–$8FFF (ids $E0–$FF: window frames, digits) are never touched.
- **FINAL's sprite tiles** at $8040 ($8000 tiles 4–51, even numbers for 8 × 16 sprites); sprite
  tiles 0–3 stay the hand.
- **BG map $9800**, the **window map $9C00** filled with tile 0 (blue).
- LCDC: SquareSoft and prologue **$81** (BG only); the slide **$E7** (window on at $9C00, 8 × 16
  sprites, sprites on, BG on); the menu **$83** (the menus' LCDC: 8 × 8 sprites for the hand).
  LCDC changes go through the V-Blank handler's `vb_lcdc` (written at the next V-Blank's start).
- With the LCD on, every VRAM write waits for STAT mode 0/1 (`vram_copy`, a single-cell writer);
  tiles from the art bank go 16 bytes at a time through a WRAM buffer.

### 5.2 SquareSoft (`t_logo`)

1. Keep the menus' Color palette 0 (`ti_pal`) for the hand-over.
2. LCD off in V-Blank (`ti_loff`), clear both maps (and the Color's attributes), load the title's
   tiles, draw the SquareSoft map, set the palette at fade level 4, LCDC $81.
3. Fade in 3 → 0 (4 frames a level), hold 150 frames (A / START: on at once), fade out 1 → 4.

### 5.3 The prologue (per game: its own text)

- **Text:** the game's prologue from the English script, a paragraph a page, wrapped at build time to
  152 pixels in the menus' letters and pre-rendered as 1-bit rows (8 bytes a cell), centred: each
  line's first column and cell count, rows centred vertically ((18 − lines) / 2). One screen cannot
  hold FF2's three paragraphs (19 rows even condensed), hence a paragraph a page.
- **Fade (FF2's 0E/B965):** a pair of lines at a time through grey (colour 0), light grey (1) to
  white (3), 21 frames a level; a line is re-coded by rewriting its tiles (colour c on the blue:
  plane 0 = bits if c bit 0, plane 1 = $FF if c bit 1 else the inverted bits), the same on every
  system.
- **Input:** A while a page fades: every line white at once; A on a whole page: the page fades out
  (light grey, grey, hidden: 6 frames each) and the next comes; A on the last page: the title.
  **START at any time** (also during the card): straight to the title — the stack saved on entry is
  restored (`ti_sp`) and the routine returns to the boot code.
- The text cells use tile ids from 1 on; the title reloads its tiles afterwards (§5.4).

### 5.4 The title (`t_title`)

1. Clear the map (the prologue's last page, or whatever START cut), load the title's tiles (LCD on)
   and FINAL's 48 sprite tiles, set the title palette, fade level 0.
2. **WY = 56** (FANTASY's top row), WX off (167).
3. **The slide, 64 frames**, eased out: remaining distance = (1 − k/63)². Tables made at build time:
   - `TT_SLX[k]`: FINAL's x, from 168 (off the right edge) to 49. FINAL is the 24 sprites (OAM
     entries 8–31), y = 8 + 16 × row + 16, x = FINAL x + 8 × column + 8 (a sprite past 255 is put at
     x 0, off screen).
   - `TT_SLD[k]`: FANTASY's scroll d, from FANTASY x + 116 (= 138 for II: off the left edge) to 0.
     FANTASY is on the BG map at its landed place; SCX = d moves it left by d (`scx_v`, written by the
     V-Blank handler).
   - **The wrap:** the BG map is 256 pixels wide, and FANTASY (116) plus the screen (160) is more than
     256, so while d > FANTASY x + 96 its wrapped copy shows at the right edge, from x =
     FANTASY x + 256 − d. The **window** (blue, from WY down) hides it: WX = FANTASY x + 263 − d
     then, else 167. WX is written right after the frame wait (in V-Blank). FINAL's band (above WY)
     is not covered, and sprites draw over the window.
4. FINAL drawn onto the BG map at its landed place, then its sprites hidden (the same pixels: no
   change on screen), WX 167, LCDC $83.
5. **The underline**, a cell a frame from the left (20 frames).
6. Something to continue? A file in use (the save summaries) or a suspend point. Then the © row and
   the menu rows (Continue's row from the greyed copy when there is nothing).
7. **The menu:** the hand on Continue when there is something to continue, else on New Game (it
   cannot move then); ↑ ↓ swap with the move sound; A or START picks with the confirm sound.
8. **Hand-over:** fade out (the menus' `fade_out`), hand hidden, LCD off in V-Blank, the menus'
   Color palette 0 put back, the renderer's tile checks cleared (`tsum`: the screen tiles hold the
   title's now), `scr_quiet` 0 so the next screen fades in. Returns 0 New Game / 1 Continue.

### 5.5 Boot order (FF2's `t_boot`)

```
t_boot:  call t_logo        ; SquareSoft
         call t_prologue    ; card + prophecy (START returns early)
         call t_title       ; A = 0 New Game, 1 Continue
         and a
         jp z, t_new        ; the game's New Game
         ...                ; the suspend prompt, then the file screen (t_menu)
```

---

## 6. Per game

### FF1 (`tools/gbn`, native, dual-mode) — done 2026-12-02

- `tools/gbn/build.py` `title_source` (bank 88, `TT_BANK`): `compose('I', glyph, extras=...)` with
  FF1's menu font; the build emits the tiles, maps, FINAL's sprites, the slide tables and every
  position as `TT_*` constants. `tools/gbn/src/title.s`: `t_logo` (SquareSoft) and `t_title` (slide,
  underline, menu, Extras); `src/screens.s` `ng_main` runs logo -> prologue (`pro_show`, FF1's own
  intro, crystal theme) -> title; the old title screen, its Battle Speed line (Config has it) and
  `ng_ud` are gone.
- `title.py` `compose(..., extras=((key, text, y, centred), ...))` renders extra text rows
  (`d['extra'][key]`, 20 tiles): FF1 uses "Extras" (y 112, the New Game row: the menu's third state)
  and "Bestiary Complete" (y 0, centred) — FF2 / FF3 can pass the same.
- The Bestiary's reward on this title: the gold SGB border (`tm_draw`, extras.s) once all 128 are
  met. (The "Bestiary Complete" row at the top was removed, owner 2026-12-03: `tt_best` draws
  nothing; FF2 / FF3 should leave it off too.)
- Music: the prologue's crystal theme starts with the prologue and runs on through the title, into
  New Game / the file screen; coming back from Extras it is not restarted unless another song played.
- After a soft reset (or Suspend and quit) the logo and prologue are skipped: the title shows at once
  (no slide), faded in from white.
- Continue with a suspend point: the question is drawn before the screen shows (`yn_susc1s`,
  packs.s), so it fades in with its window; Yes fades out, and the map fades in as from a file
  (main.s: `map_reload` then `ng_in`).
- WRAM: the title's state `tt_k` / `tt_ok` / `tt_bc` / `tt_t` at $CCEB, `tt_q` / `tt_o1` at $DBB5
  (rammap.py free; $D9FC first chosen is the reflections' `rf_pend` equate, which rammap does not
  see: returning from Extras replayed the slide).
- Checked in SameBoy (Color, DMG, SGB) and mGBA (SGB border): strict Lot Check checker and VRAM checker
  0 from power-on through the logo, the prologue (waited out and skipped with START), the slide,
  Down to Extras and back, Extras -> Bestiary -> back, New Game, Continue with a suspend point
  (Yes), the Bestiary code and "Bestiary Complete" with the gold border.

### FF2 (`tools/gb2n`, done)

- `tools/gb2n/build.py` `title_art` (bank 60), `tools/gb2n/src/title.s` (`t_logo`, `t_title`,
  `ti_*` prologue), checked 2026-12-02 on Color, plain Game Boy, Super Game Boy with the strict
  SameBoy checker 0 from power-on through New Game.

### FF3 (GBC only)

- Numeral **III** (`compose('III', glyph)`): FANTASY III is 122 wide (x 19).
- Color only: no plain Game Boy / SGB paths (the "Game Boy Color only" screen comes before all of
  this on older systems, as the brief says).
- Prologue: FF3's own opening text (the crystal's monologue) with the same paging and fades.
- The Color allows smoother touches if the owner wants them (e.g. the logo faded from the blue with
  palette steps instead of only sliding); keep the same layout and timing otherwise.

---

## 7. Lot Check (docs/gb-release-checks.md)

- LCD off only in V-Blank (LY ≥ 145, interrupts off while waiting): only twice — at boot before
  SquareSoft and at the hand-over.
- VRAM / OAM writes only in their windows: every write with the LCD on through the STAT-mode wait;
  OAM through the DMA in V-Blank.
- Palettes (Color) written only in V-Blank (`pal_upd` / the V-Blank upload); on the plain Game Boy
  and SGB no Color registers.
- Soft reset (A+B+Start+Select) works everywhere: every frame wait reads the pad
  (`wait_frame`), including the card's typing and the slide.
- Run the strict checker (`SB_LCHK=1`, `build/sameboy_libretro.so`) **from power-on** — loading a
  save state reports false "uninitialised" reads — on Color, plain Game Boy and SGB, through: the
  whole sequence without input; START during the card; A through every prologue page; New Game into
  naming; Continue with a file and with a suspend point.

---

## 8. Checks before calling it done

1. Screenshots of every stage on every system (FF2's: SquareSoft, card, a fading pair, a whole page,
   slide frames 0 / 20 / 63, underline half, the finished title with and without a file, naming).
2. Strict checker 0 for each run of §7.
3. The title's tiles ≤ 224, FINAL and FANTASY never sharing a tile row (the composer asserts both).
4. The wrap: shots of slide frames 0–20 show no FANTASY pixels at the right edge.
5. After the hand-over the next screen's tiles are clean (no title tiles in menus: the renderer's
   cache was cleared) and the Color's palette 0 is the menus' again.

---

## 9. Pitfalls met in FF2

- A row-copy helper that ends in `vram_copy` returns with BC used up: the callers' row counter in B
  went with it (the title hung in the slide). Keep BC in such helpers.
- A text item's limit in the renderer is the pen's x, not a width; and a number laid out by the
  number writer clears a wider field than its digits (the battle names window, 2026-12-02). For the
  title the menu words are pre-rendered at build time, so neither applies — keep it that way.
- 8 × 16 sprites take even tile numbers; their tiles must not overlap the BG tiles in $8800 mode
  (sprite tiles 4–51 at $8040–$833F are clear of $8800+).
- The prologue's and the title's tile ids overlap: the title must reload its tiles after the
  prologue (it does, with the map blank).
- Save states and the strict checker don't mix (see §7).
