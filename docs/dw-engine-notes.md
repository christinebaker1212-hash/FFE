# Digimon World (SLPS-01797, Japan Rev 1) — engine notes

Disc: one MODE2/2352 data track with XA (Form 2) movie/audio sectors. The builder
(`tools/dw/build.py`) edits Form 1 files in place, regenerates their EDC/ECC and never
touches Form 2 sectors, so the output must stay a .bin/.cue.

## Memory map
| What | Where |
|---|---|
| EXE SLPS_017.97 | loaded at 0x80090800; file offset = addr − 0x80090800 + 0x800 |
| gp | 0x8014582c (gp-relative strings 0x8013d830..0x8014582b; the range is full) |
| Battle / story / VS overlays (BTL, STD, VS) | 0x80052ae0 |
| Other overlays ('MWo1' header) | base at header +8 (FISH 0x80070000, SHOP 0x80080800, ...) |
| MOV_REL.BIN | never loaded (stale build); not translated |
| Font code table (SJIS, 992 × u16) | 0x80128e90 |
| 12×11 glyphs (inverted 1bpp, 22 bytes) | 0x80129650 |

## File table
The game does not open files through the ISO directory: an EXE table of 12-byte entries
(lba, size, name ptr) is used. When `disc.replace` moves or grows a file, build.py patches
its entry (DG.SCN at 0x80128a28, MAPHEAD.SCN at 0x80128a34).

## Text engine (tools/dw/engine.py)
The kana/kanji glyphs 62..991 are no longer used; their space (0x80129ba0..0x8012eb90)
holds the new code, the proportional font and a string pool:

| Region | Address |
|---|---|
| CODE (jump table first) | 0x80129ba0 |
| BTL_DROP (battle "dropped" piece) | FONT − 0x20 |
| FONT (proportional, ASCII) | 0x8012a900 |
| STATE (+62 = TIGHT flag) | 0x8012b200 |
| glyph upload ring (64 slots × 88 bytes) | 0x8012b260 |
| STR_POOL (relocated EXE strings) | after the ring .. 0x8012eb90 |

Jump-table entries: `pglyph drawstr glyph_le line_hook fmt_default fmt_measure fmt_ret numw
strwidth fmt_endmsg bt_char name_s2a name_a2s pxlen`.

- **pglyph** draws one glyph into a 16-px text-page column, carrying the partial column
  between glyphs. ASCII is proportional. SJIS full-width digits, A–Z, a–z (private codes
  0x86a1..) and the symbols in `FW_SYMS` are drawn as the ASCII glyph centred in a 12 px
  cell, so the game's own full-width labels (ＨＰ, ＷＩＮ, tournament codes) read as English.
- Button icons (SJIS ａｂｃｄ = ○ × □ △) are moved into kept code-table slots 6/14/15/60.
- **Tight mode**: control 02 turns it on, 1E off; each glyph advances 1 px less, except the
  space, which keeps its full width. Used only for labels a few pixels wider than a fixed slot.
- **drawstr** resets the column cache at the start of every string. A string drawn at x
  clears the rest of its last 16-px column, so a digit overwritten later over a row erases
  what follows it (see memory card below).
- **strwidth(a0, a1)** returns pixel width (a1 = −1: to NUL). **pxlen(a0)** = 2·ceil(width/12)
  is a drop-in for strlen where the game does 12-px-per-2-byte cell maths.
- R3000 load-delay slots: `tools/dw/hazards.py` checks all new code; `patch_exe` asserts
  there are none. Test renderer changes on Beetle PSX (cycle-accurate), not just a CPU sim.

## Script (DG.SCN / MAPHEAD.SCN)
Text block = op 0x1a 00 + message: SJIS pairs, control codes 01..15 (one arg byte; 03 takes
three), 0d 00 = line end, 0d 00 00 00 = message end. Each English message replaces its
bytes with a redirect `16 00 lo hi rlo rhi` to the English text placed in freed space or an
appendix; extra pages chain through new 1a 00 16 00 ops. Section buffers are enlarged
(`patch_script_buffers`). Window: 252 px, speaker line + 3 lines.

## EXE / overlay strings
`tools/dw/insert_exe.py` relocates strings that grow, rewriting every reference it finds
(hi/lo pairs, pointers, gp-relative) in the EXE and the overlays. gp-relative strings must
stay in the gp range, which is full: anything longer must be redirected by code (BTL_DROP).

## Sprite-sliced labels (translations/dw/labels.txt)
Menus draw a packed label row once into a text-page row (256 × 12 px) and then show pieces
of it with slice calls (0x8010423c / 0x80109924: x, y, w, h, u, v, palette). `labels.txt`
gives each row as segments `U+W<|^|> text` (left/centre/right in the slice's u range, `~`
for tight); the loader pads them with `{X:n}`. `engine.slice_set` rewrites the constant
arguments of a slice call where the English needs a wider or moved slice
(patch_moveset, patch_player, patch_chart, patch_yesno, patch_yearday).

## strlen used as width
The game sizes several boxes and centres names with strlen × 6. Those sites now call
pxlen or strwidth (`PXLEN_SITES`, `CENTRE_SITES`, `patch_strlen_exe`, `_name_then_text`
for "<partner> has fallen ill!", whose second half is drawn after the measured name).

## Memory card screens
Rows say "スロット１..." and the game overwrites the digit with gp string "２" at a fixed x
for slot 2 (9 sites) and "プレイヤー１" → "２" (1 site). English rows start "Slot" with the
digit at x 23 (`{X:23}`); the shared overwrite string is "2:" so the colon the column-clear
erases is redrawn. The player site points at the freed BTL "dropped" slot (0x8013e388),
holding "2's", drawn at x 134.

## Battle
Battle box markup: C → 01, R → 0d, W → 17. The "<name> dropped <item>!" middle piece was a
gp string read by BTL; `patch_btl` repoints it (lui/addiu) to BTL_DROP.

## Name entry
SHOP_REL's kana keyboard is replaced by Letters / Numbers / Symbols pages (8 cells; the
original allowed 6). Names are stored as SJIS full-width codes and converted with
name_s2a / name_a2s.
- Entry buffer 0x80169400 (2 bytes per cell, terminator after the cell written, so up to
  0x80169410 with 8 cells; the EXE's next variable is 0x80169414). Cursor cell gp-0x6c36.
- Every length constant must follow NAMELEN: the last-cell checks (0x80084c8c, 0x80084cc8,
  0x80084cb4), the box padding (0x80085780), the trim scan (0x800858a0), the box loop
  (0x800864a8) and the entry clamp at 0x800849a4 (cursor = strlen/2, pulled back onto the
  last cell when the name is full). Missing that last one hung the rename after a rebirth
  (the name is pre-filled with 8 letters).

## Graphics (tools/dw/gfx.py, cards.py, logos.py, stdnames.py)
- VRAM textures uploaded at boot (ETCDAT/*.TIM, SYSTEM_W, FI_INFO, BI_IN) and the EXE are
  only read at power-on: a savestate keeps the old ones, so test them from a fresh boot.
  Files loaded later (STDDAT/GRADE/*.TIM, STDTIM.BIN, CARD.ALL) are read from the disc
  each time.
- gfx.py: menu captions (FI_INFO), status / move labels (SYSTEM_W; their EXE slice tables
  are rewritten), event boxes, the finisher label (BI_IN, "QUICK KILL"; the BTL/STD/VS quad
  constants are patched by `patch_finisher`). GFX_DATA (BTL_DROP − 0x40) holds small tables.
- cards.py: the 66 card name bars in CARD/CARD.ALL.
- logos.py: the tournament logos STDDAT/GRADE/*.TIM (256 × 128). The kana is erased (mask
  from the colour difference against the background / other GRADE badges), the background
  is inpainted and the English word is drawn with Inter Black, its fill and glow copied
  from the original lettering by depth-and-edge-direction matching. CAPV1–4 and CAPVO are
  already Latin.

## Tournaments (STD_REL / VS_REL) — stdnames.py
- Logo per cup id: STD pointer table 0x8008412c (0–5 GRADED..GRADER, 6–10 CAPV1..CAPVO,
  11 FR, 12 GP, 13 TW, 14 CO, 15 NT, 16 MT, 17 DT, 18 DY, 19 WI, 20 AN, 21 HU, 22 BT).
- Participant list (8 Digimon IDs): gp − 0x6a38 (0x8013edf4); participant records via the
  pointer table 0x8013d7d4 (first word = Digimon ID).
- Names were katakana cell codes (STD 0x800841c4 / VS 0x80083864, 14 bytes per ID) drawn
  with two kana fonts in STDDAT/STDTIM.BIN: big 32 × 32 cells (TIM 0x14120, VRAM 768,0;
  indices 9 fill, 0 ring, 14 outline, 15 transparent; cells 55 and 61–63 hold the white
  block and the 1P / Com bubbles) and small 8 × 8 cells (TIM 0x1c180; 0 white,
  1 transparent). Count was strlen(EXE name)/2, IDs 0x4e and 0x3c forced to 10.
- English: letters come straight from the EXE name (0x8013b344 + 52·ID), cell = c & 0x1f
  (A–Z either case → 1–26; anything else → 0, blank). Both fonts carry Latin capitals in
  cells 1–26.
- Big typed-out name: start STD 0x80058cdc / VS 0x8005d8b4 (x = −n·8), update 0x80059dec /
  0x8005e998, draw 0x80059f1c / 0x8005eac8 (pitch 16; the name pointer is kept in the a1
  home slot 0x2c(sp) across the loop). 19 letters (HerculesKabuterimon) = 304 px.
- Bracket: STD 0x8005e2a8 and its identical copy 0x80087430; the slot loop is replaced. The
  old STD name table is now a split table (3 bytes per ID: first column count, second column
  start, second column count). ≤ 10 letters: one column at slot x + 4; longer: columns at
  x and x + 8 (left first), split at a word / camel-case boundary when both fit in 10 rows.
  Rows are 7 px from y = table(0x80084994) + 0x12; 10 rows end at screen y 234.

## Title logo (ETCNA/TITLE256.TIM, TITLE2.TIM) — title.py, newlogo.py, titlebg.py
- 8 bpp, one CLUT. The katakana logo and the red "DIGIMONWORLD" line are replaced
  everywhere by the project owner's DIGIMON WORLD logo (tools/dw/art/dw_logo.png, the
  "Next Order" line removed). newlogo.py scales it with premultiplied alpha and rebuilds
  the palette: the background keeps its own entries, the logo gets the freed ones.
- The new logo's arch leaves parts of the old plate open, so the picture behind is
  rebuilt (titlebg.py), not smeared: TITLE256's ceiling grid is continued line by line
  (horizontal lines every 3.5 px, every slanted line extended along its own slope, seen
  through a per-column fitted screen-blend light), the glow band below by a biharmonic
  fill with the same row's scan-line residual put back; TITLE2's wireframe lines that
  cross the plate are drawn through it. The plate's neutral anti-aliased outline (2 px)
  is erased with it.

## Movies (MOVIE/*.STR) — mdec.py, fmv.py, fmv_op1.py, fmv_op2.py
- STR v2, 320 x 176 in all four movies (OP1 3642 frames, OP2 3271, EDR 3452, ED2 2659); a frame takes 7–10 sectors
  (Form 2 video sectors interleaved with XA audio). mdec.py parses and emits the
  bitstream bit-exactly (round trip at dead zone 0 is lossless) and encodes
  macroblocks; fmv.rewrite() decodes a frame, lets an editor change pixels, re-encodes
  only the macroblocks it touched and writes the frame back into the same sectors.
- Rate control when a frame outgrows its sectors (capacity = its own sector count):
  first drop ±1 levels above a zigzag cut (64 → 32 in steps of 4) across every block of
  the frame (the finest grain, spread evenly), only then a dead zone on the edited
  macroblocks. A dead zone of 1.5 already drops about 2/3 of the coefficients, so it is
  the last resort (credits-roll frames such as 2000 still need 2.0).
- EDR (ending): the credits roll is re-typeset (Liberation Sans Bold at 73 % width) on
  the scrolling canvas; the closing card 制作 / バンダイ → Produced by / BANDAI; the
  end logo; the Coliseum's neon sign コロシアム → COLISEUM (frames 2669–2787: two head
  poses alternate in front of it, each pose gets its own occlusion mask, the fade in/out
  is a least-squares scale against the pose).
- OP1: the logo's arrival (outline in the clouds, code-filled plate, streak, colour,
  zoom, hold, fade) is redone with the new logo; see fmv_op1.py for the measured stages.
- OP2: the elevator buttons 閉/開 → CLOSE/OPEN (frames 1–47; the kanji located by fitting
  the IPA Gothic glyph with an affine transform, the finger kept in front, the button's
  travel in 28–30 followed) and Mom's note (1257–1373; the paper tracked by ECC
  homographies to a template made from the frames, tools/dw/track_note.py →
  data/op2_note_H.json; the handwriting erased by a harmonic fill and rewritten in the
  paper's plane in Patrick Hand thickened to the felt pen; the hand and its toy kept in
  front, the paper in the hand's shadow treated as paper because its writing shows).
- ED2 has no Japanese text.

## Memory cards and Memory Card Battle (VS_REL) — engine.patch_vsreg, vsfont.py
- Card file title: SJIS template "デジモン　…" (0x8013ae10, 64 bytes) with fields copied
  over it at 8 (slot digit), 0xe (Tamer name), 0x1c (species), 0x2e (location) by
  0x80110870 (only the three title builders call it). An odd-length English field left
  half a full-width space ("@"); the copy now writes an ASCII space there
  (`patch_cardtitle`).
- "Register Battle Digimon" (Jijimon's house, the red machine, DG section D150 event 0x55;
  talk with CIRCLE from its right side): caption slice width 108 → 112, data-box labels at
  x 0 (`patch_vsreg`). The VS file is BISLPS-01797DMR0.
- Memory Card Battle needs a VS file in both slots; the slot-2 prompt takes controller 2.
- VS_REL text with its own 8 × 8 font (STDDAT/TAISEN_F.TIM cells, 15 columns from 0,0;
  white 0 on transparent 15): Tamer name in the panel (0x80058c0c), move names in the
  paged info box (0x80058f6c; struct 0x8008504c + 80·player, page +0x2c, scroll +0x2e,
  pages 24 px, window 22 px; slot j rows from the u8 table 0x80083208[6 + 2j + row]),
  VS MODE card names (0x8005b3f4). The SJIS lookup table (0x80083504) now holds vs_char
  (ASCII walker with word wrap), the advance table and a new row table (1–2 rows at +2/+12,
  3 rows at +1/+8/+15); the cell table 0x800836b4 maps i → i.
- TAISEN_F labels (POLY_FT4 quads): titles (120,0) and (120,14) 124 × 14, CLUT rows 1 / 2;
  stage names (120,52), (120,28) 52 × 24 and (172,28) 48 × 24, rows 3 / 4; mode cards
  (0/52/104, 232) 52 × 23, rows 12 / 13 (the "1 vs 1" part is Latin already).
- VS battle HP: 1P 0x8016c904, 2P 0x8016c984.

## Map backgrounds and signage (tools/dw/mapsigns.py)
- `MAP/MAPn/NAME.TFS`: the pre-rendered background. Header u16 tw, th, npal, 0; npal
  256-colour CLUTs (512 bytes each); then tw × th tiles of 128 × 128 8-bit pixels, each
  tile 4 header bytes + 16384 pixel bytes (16388 per tile), row-major. Some maps have
  fewer stored tiles than tw × th (the missing ones are never shown).
- `NAME.MAP`: begins with an offset table (u32 count × 4 = first offset); entries that
  start with TIM magic `10 00 00 00 09 00 00 00` are the 3D objects' 8-bit texture atlases
  (usually 256 × 256) with their own CLUT. CLUT word 0x0000 is transparent and 0x8000
  opaque black, so quantising onto an atlas must skip the transparent entries
  (`Atlases.qpal`). Some atlases hold copies of background areas (e.g. GCAN09, MAYO11,
  GIAS08 objects that overlap the background): edit those too (`tfs_copy`; find them with
  a byte-pattern search of the edited rows).
- File sizes never change; edits are in place (`apply()` returns {path: bytes}, atlas
  edits chain on top of TFS-copied atlas changes for the same map).
- Map name table in the EXE: 0x80135d08 (exe_cur.bin 0xa5d08), 16 bytes per map, index =
  the map id at 0x8013eb8a.
- Warping for tests: Jijimon's House door warp record `fb 00 a3 00 da 00` at 0x8015e20e;
  poke the entrance / map u16 pair at 0x8015e210 and walk up into the door
  (scratch go.py). Warp records in RAM are `fb 00 <entrance u16> <map u16>`.
- JP-state trick: the free-roam savestate made on the JP disc can be loaded on the English
  disc. The EXE in RAM (map-name captions etc.) is then the Japanese one, but everything
  read from the disc after loading (TFS, MAP atlases) is English, so both runs are
  identical for comparing signs side by side.
- Savestates keep VRAM: a map's TFS and atlases are uploaded when the map is entered, so
  after a rebuild re-enter the map (from a state outside it) instead of reusing a state
  made inside it.
- Player position: int32 X 0x80142a0c, Z 0x80142a14 (fixed-point ×32768 copies at
  0x8016c88c / 0x8016c894; poke both to teleport). Camera centre s16 x, y at 0x8013eac0
  (mirrored at 0x8015af20). The camera only follows a moving player, so a teleport does not
  scroll it; walk a few frames afterwards. Background tile streaming: column byte
  0x8013eab6, row byte 0x8013eab8; pinning the camera elsewhere does not stream tiles in.
  Screenshots from the core are 350 px wide.
- Signage pipeline: measure each surface twice by independent means (robust line fits on
  frames / glyph bands / stroke orientation, plus a grid read or an in-game test pattern),
  model the surface (homography quad, bowed edges, a curved face, a seam), lay the English
  out in a flat design space and draw it through the model (`warp_forward` for fonts,
  `pen_cov` / `brush_cov` for single-stroke pen, spray and brush lettering with the
  Hershey futural font), then quantise onto the original CLUT. Erase with board-coloured
  nearest fills for flat paint, course-aligned sampling for brick, and exemplar patch fill
  (`patch_fill`) for rock.
- TRAI00 GREEN GYM board: its atlas is split at x = 32 and the right half is drawn 8 px
  higher on screen (measured with a test grid), so the lettering is laid out in
  seam-corrected space. The Japanese, painted straight across the seam, was broken there.
- MAYO11 DRILL / TUNNEL board (background y 156–228) is outside the camera's reachable
  window (top ≥ 276 there), so it could only be previewed.

## List windows, tabs and shop screens (engine.patch_listtab, patch_sleepmenu, patch_shop)
- Line renderer 0x800f3a9c codes: 00 ends the box (returns 1), 0d end of line, 01 nn
  colour, 03 skips 3 bytes, 0e tab to 11 cells, 0f a 6 px half space, 0c nn tab. The 0c
  handler (0x800f3b80) is rewritten as a pixel tab: advance the pen to x = nn (or to
  LIST_TAB = 108 when nn is 0), blanking the gap with 0x800a5698 so a shorter row erases
  the longer one it replaces.
- Row builders (via 0x800fbd14): 0x800fdf38 storage / items (name, 0c 00, 0f 00, count from
  numw right-aligned with '_' figure spaces, so counts end at the original's 126 px edge),
  0x800fe5b0 jukebox, 0x800fe72c transport, 0x800fe900 trade.
- Pad function 0x800ff158(dst, cells, strlen) writes cells − strlen/2 full-width spaces and
  loops forever if that is negative (an English name over 2 × cells bytes hung the
  jukebox, transport and trade lists). Its three list callers now call `pxtab`
  (writes 0c nn) with a pixel column instead: jukebox 180, transport 156, trade 108.
  SHOP's name-entry caller (0x80085788) still uses it with short strings.
- SHOP_REL (base 0x80080800) writes 0x0d over the title's terminating 00 in the line buffer
  so the box carries on into the rows; the offsets are hard-coded (6 for the storage
  titles, 20 for the trade header) and are patched to the English titles' encoded lengths
  (`title_lens()`, from script/dw/scn/001.json ids 131, 132 and the trade header).
  Storage title slice: x + 50, w 48.
- Shop screens are opened by the script op `1e 00 fe 05 64 NN`: 0x0b Storage, 0x01 Merit
  Points exchange, 0x02 item trade, 0x09 jukebox, 0x0a transport.
- Message boxes: table 0x801658ec stride 0x34; line buffers *(gp − 0x6ce4) + line × 64.
- Sleep prompt (menu 11, drawer 0x8010ac18): cursor records at 0x8013ab9c (16 bytes:
  +8 x, +10 y, +12 w, +14 h). Slices use 0x80109924 (a1 x, a2 y, a3 u, sp+0x10 v,
  sp+0x14 w, sp+0x18 h) — not the a3 = w layout `slice_set` assumes; frame 0x80109b48
  (x, y, w, h). Widened to 104 px rows in a 124 px frame for "Sleep Without Saving".
- Test recipes: Storage room = section 156 / map 211 (warp pair at 0x8015e210). The banker
  only appears with story progress; run its script directly through the scheduler hook
  (section 156 tag 0x51 with flags 0x25 and 0x33 set) and poke the shop id byte after
  `1e 00 fe 05 64` to open the other shop screens. Inventory ids 0x80147760 (30 bytes),
  counts 0x8014777e. Under the hook the storage screen ignores input on both discs.
  Sleep prompt: set the clock (hour gp − 0x6b74) to 21:55, TRIANGLE, choose SLEEP.

## Evolution rules (EXE 0x800abd10 hourly check; docs/dw-player-guide.md)
- Stage timer s16 0x801427a2 (hours since the last evolution). Level 1 at >= 6 h ->
  0x800ff824 (fixed); level 2 at >= 24 h -> 0x800ff898 (Growth form: candidate scored >= 3,
  strictly better replaces); level 3 at >= 72 h -> 0x80100070; level 4 at >= 144 h ->
  0x80100494; level 4 at 360 h -> 0x80100888 (special). Result id in gp - 0x6c24.
- 0x80100070 / 0x80100494: among candidates scoring >= 3, the highest average of the
  partner's stats in the candidate's required stats (HP, MP / 10) wins. 0x80100070 returns
  Numemon (11) when nothing qualifies and the timer is >= 96 h.
- Scoring 0x800ffa20(cur, cand, care_at_most, battles_at_most, best): +1 stats (level-3
  targets: the partner's highest stat is one marked 1; otherwise every listed stat >=),
  +1 care mistakes (>= req, or <= with flag 0x10), +1 weight within req +- 5, +1 bonus (any
  of: cur == bonus Digimon, discipline >=, happiness >=, battles >= (<= with flag 0x01),
  moves learned (0x80100bcc) >=). With a current best: a candidate already raised (flag
  0x200 + id, 0x800ff52c) scores 0 against an unraised best; an unraised one gets +1.
- Partner block 0x8014274c: +0x1e virus (poop left on the ground, 0x800a9390; >= 16 ->
  Sukamon), +0x28 discipline, +0x2a happiness, +0x42 weight, +0x52 care mistakes, +0x54
  battles, +0x56 stage timer. Stats 0x8016c8f0: Off, Def, Spd, Brains, +0x10 HP, +0x12 MP.
- On evolution EVL_REL calls 0x800a70c4 -> 0x800a71e4: care mistakes and battles = 0,
  weight = the new form's base weight.

## Jijimon's talk script (DG.SCN sections 163-168, 180, 201)
- Section header: u16 header size, then (u16 tag, u16 offset) pairs, 0xffff ends.
  Ops seen: 16 00 oooo goto; 17 00 ss 00 tt 00 jump to section ss tag tt; 19 00 <conds>
  18 00 oooo 19 00 = if (else goto oooo); conds 00 ff flag set, 81 ff flag clear, 08 vv nn
  var == n, 0b vv nn var < n, 48 00 or; 1c / 1d set / clear flag; 22 vv var = ?; 1b nn
  speaker; fe 00 end.
- Jijimon's house sections (163, 164, 166-168) end in `17 00 b4 00 33 00` -> section 180
  tag 0x33: story events (Infinity Mountain), then `17 00 c9 00 05 00` -> section 201 tag 5,
  the new-arrival comments (one per recruit: if recruited flag and not commented flag ->
  comment, set the flag, end). With nothing to comment on, 201 ends with
  `17 00 b4 00 4d 00` -> section 180 tag 0x4d (offset 0x3c0): "The town's Prosperity is now
  {04:01}." and one tier line by var 1: <= 10, 30, 50, 70, 99, 100 (op 0b is <=); then the Tamer
  Level / "Town Fully Developed" medal award. Section 158 gives the rule: +1 per Growth,
  +2 per Mature, +3 per Perfect Digimon in town.
- Section 181 tag 8 (hints, reached from 150) is Jijimon's record-keeper, not Jijimon.

### Jijimon's talk menu (tools/dw/jiji.py)

- Section 180 tag 0x4d now points at new script appended to the section: "Hmmm? What can I
  help you with?", choice `1b fd 10 03 <3 offsets> <text> 12 00` (CROSS cancels to the third
  target), Town Status = `16 00 c0 03` (the original Prosperity script), Nothing = goodbye.
- Advice runs a new script op 0x80 (`80 00 <u16 slot offset>`). The dispatcher 0x800f0d38 has
  no handler for 0x59-0x63 or >= 0x80 (they fall into the error path 0x800f0e5c, `addiu v0,
  zero,1; sw v0,-0x6cac(gp)`); that path now jumps to CODE_AT (FREE_END - 0x900, 0x8012e290),
  which handles op 0x80 and otherwise replays the two original instructions.
- The op scores every form the partner can evolve into with the game's own 0x800ffa20 and
  writes free script vars: b0 case (0 infant, 1 Growth, 2 Mature, 3 Perfect), b1 target id
  (for {07:B1}), b3 score, b6 weight (1 heavy, 2 light), b7 slots (1 met list, 2 short
  list), b9 Numemon warning (Growth, >= 48 h: 1/2/3 by hours to 96), bb virus >= 12, bd care
  "fend for itself", be missing bonus (1 discipline, 2 happiness, 3 battles, 4 moves). It
  writes two 128-byte text slots in the section ("Its X is coming along nicely." / "But its Y
  needs ... more work."), shown with ordinary text ops.
- Script condition `0b 00 VV KK` is var <= K (score 2 failed a "< 2" test written as K=2).
- Test hook: scheduler 0x80105854 (Test addresses) with SEC 180, TAG 0x4d; speaker 05 then
  shows the partner's name. Real path: Jijimon's house (map 218), flag 0xcb set (past the
  first errand), talk with CIRCLE held about 6 frames.

## Gym bonus try slot machine (TRN_REL / TRN2_REL) — engine.patch_slots

- Both overlays load at 0x80088800. State (TRN_REL 0x80090610, TRN2_REL 0x8008eabc): +6 reels
  stopped, +8..+a reel positions (13-symbol strips at 0x80090414 / 0x8008e8d0), +0xe..+0x10
  extra symbols a stopped reel slides on, +0x12 sub-position (0-31), +0x18 speed (>> 6 per
  logic tick; logic runs every third frame), +0x22 mode. Payout from the final positions only:
  7-7-7 100, the gym's own symbol 40, any other line 20, no line 5.
- The mode is rand() % 10 into [0,0,0,0,0,1,1,1,1,2]. stop(reel, state) (0x8008f970 /
  0x8008df20) then rigs the slide: mode 0 slides the last reel off a line the player hit,
  mode 1 slides onto matches but off 7-7-7, mode 2 steers every reel onto 7.
- Patched: stop() clears the slide and returns, so a reel lands on the symbol after the press.
  Checked by stopping each reel on a chosen symbol with the mode forced to 0, 1 and 2: the
  English build lands 7-7-7 / 3-3-3 in every mode; the original slides mode 0's 3-3-3 to 3-3-1.
- Item menu Sort window (0x800e83b4): label slices 48 -> 63 px (u 192 + 64 wraps to 0),
  window 72 -> 88, highlight 54 -> 70 (engine.patch_sortmenu).

## Test addresses
| What | Where |
|---|---|
| Map index (u16) | 0x8013eb8a; map table 0x80135d08 (16 bytes): 204 TWNA01, 180 TWNB01, 105–108 Coliseum |
| Battle HP / MP (ours) | 0x8016c904 / 0x8016c906; opponent HP 0x8016ca54 |
| Script variables | *(0x8013eb44) = 0x80164fb8, flags from +0x159 |
| Force a tournament | cup id → 0x80164fb8+0x15c; u16 6, 2 → 0x8013eb84; 0x64 → 0x8013eb74; 0 → 0x8013eb80; then walk |

## Item articles (engine.item_phrase)
- Item table 0x8013364c, 32 bytes per item (name +0, price +0x14, merit u16 +0x18, type +0x1a).
- Field item records 0x801477cc, 11 x 16 bytes: +0 x, +2 y, +4 z (world), +8 item id
  (0xff = empty), +0xc/+0xe tile (tile x = x/100 + 50, tile z = 50 - z/100). Script op
  `74 II xx16 zz16` spawns one (handler 0x800ef620 -> 0x800ce1e0). Poking a record at the
  player's tile and pressing Circle is enough to test a pickup.
- Places that build a sentence from an item name, all now call `item_phrase(id, mode)`
  (new routine, returns a 48-byte buffer ART_BUF): mode 0 "a X", mode 1 "A X",
  mode 2 "It's a X" / "They're X".
  - Pickup window: 0x800ad31c, 0x800ad7b0 (draw), 0x800aee00 (measure), mode 2.
  - Script code `{09:xx}` (handler 0x800f4cb0): mode 0.
  - Battle drop strcat (BTL 0x80065e1c): mode 0.
  - Fishing "X was reeled in!" (FISH 0x8007ca30/ca84/cdcc/ce18): mode 1.
- The article kind per item comes from translations/dw/item_articles.txt (table ART,
  128 bytes; prefixes at ART+128, 18 x 12 bytes).

## Unused Digimon: Panjyamon (63), Gigadramon (64), MetalEtemon (65)
- Digimon records 0x8013b344, 52 bytes (name[20], bones +20, radius +24, height +26,
  type +28, level +29 (3 Rookie, 4 Champion, 5 Ultimate), specialties +30..32, drop item
  +33, drop % +34, moves +35..). Partner id: *(0x8016c8b8); stats from 0x8016c8f0.
- Evolution path table 0x80138e5c: 11 bytes per id (index id - 1): from[5], to[6]. It only
  covers ids 1..62; ids 63..65 read the following table (Panjyamon -> Vegiemon or ids
  85/105/194, Gigadramon -> Cockatrimon/Tokomon). engine.patch_evo copies it to EVO_PATH
  with rows 63..65 and repoints the nine lui/addiu pairs (EVO_PATH_REFS).
- Requirements table 0x801383dc (28 bytes, ids 0..62: bonus Digimon, HP/10, MP/10, Off, Def,
  Spd, Brains, care mistakes, weight, discipline, happiness, battles, techs, flags +0x1a).
  Only read for ids in a to-list, so 63..65 need no rows.
- Evolution check 0x800ff898 (scores each to-list entry with 0x800ffa20, needs >= 3).
- Evolution target stats 0x80138ac0 (14 bytes, ids 0..65): EVL_REL skips the stat change
  for an item evolution (gp - 0x6c22 = 1, set by 0x800cccbc).
- Item evolution 0x800cccbc: items 0x47..0x72 via table 0x801348cc[item - 71]; 0x7d Giga Hand
  -> 64, 0x7e Noble Mane -> 63, 0x7f Metal Banana -> 65. The stage check is in the "will it
  eat this" routine 0x800a9a9c: Noble Mane only on a Rookie, Giga Hand / Metal Banana only
  on a Champion. Electric Ring (83) maps to id 0 (its text says WereGarurumon, which has no
  record or model); it is not obtainable.
- Digimon Chart slots 0x80130dc4 (8 bytes: x, y, icon u, v, CLUT; ids 1..61); the three have
  no slot, so raising them does not show on the chart. Icon sheet ETCDAT/SBOY.TIM (VRAM
  512,256).
- Item spawns (DG.SCN): build_scn.patch_spawns. Script offsets in a spawn block count from
  the script's base (a map's second script copy is a duplicate with its own base); a warp
  (entrance, map) at 0x8015e210 loads the DG section numbered by the entrance.

## Grade R ("Royal Grade", cup 5) — engine.patch_royal_exe / patch_royal_std, build_scn.patch_royal
- Cup ids: 0–5 Grade D, C, B, A, S, R; 6–10 Version 1–4, O; 11–21 the type cups; 22 Beetle.
- Already in the data: description (DG.SCN section 13, "4-way battle royal, 2 rounds, 8
  entrants / Entry requirement - None in particular"), the GRADER logo, the cup-name row
  (EXE 0x80137d44), the cup-table record (rules `08 00 00` = at least 8 Digimon living in
  town; empty opponent list = any town Digimon) and the EXE result check 0x80105744, which
  wants 2 wins for cup 5 and 3 for the others.
- Missing, now added:
  - Schedule: EXE 0x80138268, 30 days × 6 cup ids (0xff = none), row = day count
    (gp − 0x6b2c) % 30. Grade R was on no day; it is added to rows 6, 12, 18 and 24, the
    days that only held Grade C and one special cup.
  - Opponent strength: STD 0x80083ebc, s16 per cup (100 150 200 250 300 **0** ...); cup 5
    now 200.
  - Format: STD's round loop (0x80057c98, rounds s2 = 0..2) calls `royal_round` (EXE, at
    ROYAL_CODE) instead of the inline setup 0x80056e64 + battle 0x8005772c. For cup 5,
    round 1 is the block of four: the player's Digimon fights the first-round pairing
    (slot p ^ 1) and then slots p ^ 2 and p ^ 3, each in its own entity slot, with STD's
    between-round steps after each win (0x800d02b8(0x10), STD 0x800732d0, STD 0x800577bc,
    gp − 0x6a9c = 10, enemy unload 0x800bc150, gp − 0x6b26 = 5); a loss ends it. Round 2 of
    the bracket returns "won, no battle" (v1 = 1 jumps to 0x80057eec), so the bracket moves
    the player on; round 3 is the final. `royal_ret` (replaces 0x80058064) gives the wins:
    2 for the title, 1 for runner-up, 0 for out in round 1.
  - Why not one 4-way battle: STD's heap (K&R free list, head 0x8011c314, 0x801c8d90 to
    0x801efef8, about 160 KB, 133 KB free at round 1) holds the cached model file of one
    opponent (MMD files are 60–96 KB of mesh and animation; 0x800a2c30 mallocs the whole
    file, and on failure calls 0x800a2acc and stalls). Field battles with three enemies use
    one species. Three different opponents at once stall on the second load, so the block
    is played as consecutive bouts.
  - Prizes: result script DG.SCN section 212 (tag 0x33, called from section 153 tag 0x3d).
    It starts `1d 00 25 00` (clear flag 0x25) and branches on var 0xff (wins) for winners
    and runners-up; neither chain had cup 5. A cup-5 branch is appended: winner 10000 Bits
    + one of Giga Hand / Noble Mane / Metal Banana (`24 00 6e 02` gives 0..2), Grade A's
    Tamer Level chance and the medal check (section 221 tag 0x33); runner-up 3000 Bits + a
    Revive Floppy; otherwise it jumps back to the original script. The truncated dead
    copy of the script after 0x1d98 is dropped to make room.
- Script ops met here: `19 00 <cond> 18 00 TT TT 19 00` if/else-goto; cond `08 00 VV KK`
  var == K, `0b 00 VV KK` var <= K (not <: checked in-game), `00 00 FF FF` / `01 00 FF FF` flag tests, high bits
  0x40 / 0x80 OR / AND with the previous condition, `00 00 00 00` "the last item give
  failed"; `16 00 TT` goto; `17 00 SEC TAG` call another section; `2a 00 u32` money;
  `28 00 IT N` give item; `24 00 VV N` var = random 0..N; `35 15 01 00` Tamer Level + 1;
  `1c 00 03 00 64 00 64 0d` discard menu; `1a 00 ...` text; `fe 00` end.
- Section headers: u16 header size, then (tag, offset) pairs up to 0xffff. In section 220
  (Coliseum reception) tag 0x51 is the receptionist's conversation, 0x36 the "not entered"
  line. Tag lookup: EXE 0x800f1004(section, tag); run a script: 0x800f0740(section, tag, 1).
- Test recipes: force a cup (Test addresses above) after a warp with entrance 153 to map
  106, so the cup table (tag 0xa of sections 98/153/179/220) is loaded; the forced start
  ends on a black screen after the last round in the original as well. To run a result
  script, the tournament scheduler 0x80105854 is used as a hook: set flag 0x25, var 4 =
  partner id, var 2 ≠ day, time 13:00 (gp − 0x6b74 hour, − 0x6b72 minute), and patch
  0x801059bc / 0x801059c0 in RAM to `addiu a0, zero, SEC` / `addiu a1, zero, TAG`. The
  BIOS rand() seed is at 0x80009010; money 0x8013ecb4; inventory ids 0x80147760 (30,
  0xff empty), counts 0x8014777e. Enemy HP: entity table 0x8013d7d4[slot] + 0x4c.

## NPCs, talking and poop remarks (tools/dw/poop.py)
- NPC slots 2..9: definition 0x80146e3c + (slot - 2) * 0xc4 (species s16 +0, spawn x/y/z +0xa8/
  +0xaa/+0xac; from the MAP file's NPC list, parsed by 0x800bb384), runtime record 0x8016c938 +
  (slot - 2) * 0x68 (entity +4, position +0x78 x / +0x80 z; speaker id / tag +0x65). Slot pointer
  table 0x8013d7d4 + slot * 4 (0 player, 1 partner): non-zero only while the NPC is out.
  0x800f5660(id) returns the active slot with speaker id `id` (0xff: none); the speaker op
  `1b id` uses it for the name box.
- NPCs are spawned by the map's MAPHEAD.SCN entry (`fb 00 SEC MAP`, then `46 SP` load model,
  `47 SP IDX X` spawn, under flag conditions). Warping by poking 0x8015e210 skips this, so
  rooms entered that way have no NPCs out.
- Talking: 0x800ae7c4 `0x800f0740(section, record +0x65, 1)` (slot gp - 0x6e9c). CIRCLE on a
  trigger tile 0x50..0x6d: 0x800ae9b0 `0x800f0740(section, tile, 0)`; tile grid 0x801c64a8
  (100 x 100, tile x = x / 100 + 50 - (x < 0), z = 50 - z / 100 - (z > 0)). Shop counters,
  Punimon's bed (section 163 tile 0x52) and the Green Gym machines are tiles.
- Recruit flags: section 201 tag 5 lists them (if recruit flag and not commented flag), e.g.
  Patamon 0xe7, Piyomon 0xf5, Unimon 0xe9, Monochromon 0xf7 (any of these: Punimon leaves the
  bed for the item shop), Meramon 0xd1, Tyrannomon 0xd0.
- Poop table 0x801427f0: 100 x (map, tile x, tile z, height), placed by 0x800a8e34 (callers
  0x800a8ca0 on waking, 0x800eb0b4 in the field; partner flag 8 = needs to go).
- Poop remarks: hooks at the two talk calls, the two poop placements and the per-minute
  sleepiness check (0x800abb80); code and tables at POO_AT (0x8012da90, 2 KB from the string
  pool); one remark block per character appended to each town section; flags 720 + index.
  See docs/dw-poop-lines.md.
