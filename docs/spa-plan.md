# Sonic Pocket Adventure on Game Boy Color — plan

Owner's request (2026-11-30): build a Game Boy Color port of Sonic Pocket Adventure (SNK/Sega, Neo Geo
Pocket Color, 1999) on branch `claude/sonic-pocket-gbc`. The owner's ROM is in `roms/spa.ngc`
(git-ignored; 2 MB, SHA-1 `5a881d8124d902b4a98d76362ad62566a86f0aba`, "Sonic The Hedgehog - Pocket
Adventure (World) (En,Ja)"). Reference: Valley Bell's disassembly and tools (2023) in
`build/ref/spa/` (git-ignored, never committed); all 71 level data blocks of its offset list match
the owner's ROM byte for byte.

## Rules (as for the FF ports)
- Tools only in the repo: every game byte (graphics, levels, collision, objects, palettes, music,
  sound, text) is read from the owner's ROM when the build runs (`tools/spa/rom.py`). No ROM,
  ROM-derived data, disassembly or build output is committed.
- A native port: our own SM83 engine written from what the disassembly says the game does
  (physics, collision, objects, camera, bosses, special stages, menus), so it plays as the NGPC
  original. No emulation, no code translation.
- Game Boy Color only (CGB flag $C0, a "Game Boy Color only" screen on older systems), MBC5.
- Nintendo Lot Check standards before any release; 0 lag frames; no subagents.
- Owner (2026-12-02 on): **60 pictures a second at all times** ("rewrite as much as possible to maintain 60");
  **flicker is allowed where it looks good on real hardware, and where the NGPC game flickers this one does too**
  (replaces the earlier "no flicker"); everything animated in the original is animated here, 1:1 with the NGPC
  release "but faster, smoother, less laggy"; glitches noticed on the way get fixed without asking; once lag is
  gone, every gameplay element, menu and UI is checked 1:1 against the NGPC; each level, once feature complete,
  is played through with plain input (no cheats, no save states).

## The NGPC game in short (from the disassembly)
- CPU TLCS-900H at 6.144 MHz (32-bit registers), Z80 sound CPU + T6W28 PSG (3 squares + noise,
  stereo). Screen 160 x 152; two scroll planes + 64 sprites, 512 tiles shared, 16 palettes of
  3 colours per plane (+ transparent), 12-bit colour.
- Levels: 13 (Neo South Island 1-2, Secret Plant 1-2, Cosmic Casino 1-2, Aquatic Relix 1-2,
  Sky Chase, Aerobase, Gigantic Angel 1-2, Last Utopia) + Chaotic Space and special stages.
  A level: 32 x 32 blocks (4 x 4 tiles) for plane 1 and plane 2 at the same size, one camera
  for both planes (`SomeLvlDraw2`), collision by tile (26 surface types: floors, slopes of
  11 / 22 / 45 / 67 degrees, ceilings, walls, runnable walls), both planes can collide
  (`GetLevelTileXY`: path layers). Object Y positions count bottom-up.
- Rings are background tiles (animated by rewriting their tiles); the HUD (rings, time) and
  objects are sprites; Sonic is two layered sprites (palettes 0 and 1), about 15 tiles a frame.

## Game Boy Color design
- **One background from two planes**, merged at build time (`tools/spa/convert.py`): each 8 x 8
  cell is plane 1 over plane 2 over the backdrop. Measured: 244-1900 distinct merged cells a
  level, at most 203 on one screen; about 10% of the cells have 5-7 colours and are reduced to 4.
- **Palettes:** 8 BG palettes of 4 colours a level, packed by agglomerative clustering of the
  cells' colour sets weighted by pixels drawn; a cell takes the palette that draws it closest.
  On Neo South Island 1 the only visible loss is a small flower's yellow. Per-zone tuning later.
- **BG tile cache:** the merged cells stay in ROM (16 bytes each, GB planar); ~320 VRAM slots in
  two banks hold what the camera shows, filled as columns / rows scroll in (by DMA in V-Blank),
  least recently seen evicted. Ring animation rewrites the ring tiles' slots.
- **Screen 160 x 144:** the camera keeps the NGPC's horizontal framing; 8 lines fewer, taken
  from the bottom of the view (Sonic stays where the NGPC places him on screen).
- **Sprites:** 40 (10 a line): Sonic / Tails as their two layered parts in 8 x 16 sprites, built
  from the NGPC frames at build time; tiles streamed per frame. Objects get GBC OBJ palettes from
  a small allocator (8 palettes of 3 colours). Big static objects are drawn into the BG where
  needed; flicker only as the NGPC game uses it, or where more than 10 sprites share a line.
- **Sound:** our own driver playing the original sequence data (format: the archive's
  `sound-driver` docs and `spa_drv.c`): the three squares on pulse 1, pulse 2 and the wave
  channel, noise on noise; the "SEGA" voice through the wave channel.
- **CPU:** SM83 at 8.4 MHz (double speed); physics in the original's fixed point, 16-bit where
  it fits.

## Order of work
1. Tools: ROM reader, level merge and palette packing, renderers for checking (done: first
   version).
2. Build skeleton: MBC5 header (CGB only), boot, "Game Boy Color only" screen, the merged level
   data, a level viewer that scrolls a zone with the Control Pad (the BG tile cache in action).
3. Sonic: sprites, physics and collision from the disassembly, the camera, rings, HUD.
4. Objects and badniks, then the zone's boss; then every zone.
5. Special stages, title / menus / puzzle collection, sound, ending.
6. Polish and Lot Check, then a whole-game audit.

## Status
- 2026-11-30: level viewer (step 2) done.
- 2026-11-30 (later), step 3 started: Sonic plays on Neo South Island 1 (`tools/spa/src/plr.s`,
  `coll.s`, `spr.s`; build data `tools/spa/sonic.py`). Our own SM83 code written from the
  disassembly's player routines: standing, walking / running with the original's acceleration,
  friction and slope gravity, rolling, skidding, look up / down (camera shift), spindash, jumping
  (variable height), air control and drag, landing speed from the angle, the ground-following and
  wall / floor / ceiling sensors (BGCollChk1-4 over the game's per-pixel collision tables, both
  planes), balancing at edges, the animation scripts and the 16-angle running frames, the camera.
  Sonic's frames: the two NGPC layers composed and cut into 8x16 sprites in 4 OBJ palettes (at
  most 13 sprites, 7 on a line). The NGPC draws plane 1 in front of Sonic: those cells get the
  GBC's BG priority (palette colour 0 = the colour behind the foreground).
- Background streaming: the region drawn is 25 x 23 cells (2 past the screen on every side); the
  BG map has a WRAM mirror copied by H-Blank DMA during the frame (no CPU, no V-Blank time); new
  tiles go up by DMA in the V-Blank as far as it lasts. Checked in SameBoy: 0 lag frames, 0 VRAM
  writes dropped, every checkpoint equal to a reference render of the level.
- 2026-11-30 (later): all 13 levels in one 4 MB ROM; rings (collection, animation, 100 = a life);
  death in pits, lives, the level again. Object engine (`obj.s`, `obj2.s`, `ospr.s`, `oapi.s`):
  LoadObjects over the level's object lists, the original object RAM layout, animation scripts
  (all 15 commands), sprites from the sprite collection pre-cut into 8x16 cells with a VRAM frame
  cache (uploads by DMA in the V-Blank), object palettes, hit boxes (touch / attack / hurt), push
  boxes (solid objects, PushPlrOutOfBox with the collision scans' fall-back), riding platforms.
  Object programs (`objs.s`, bank 8, each labelled ngp_ + its original address): path swappers,
  springs (DoSpring), monitors (all five items), spikes, star posts (respawn point and time),
  signpost (camera stop, the act's end, the next level). Camera limits; the level time.
  Objects without a port run the generic loop (drawn, hurt / destroyed by the player).
- Also: moving platforms (riding), Chopper; objects whose program is not written yet are only drawn.
  Fixed on the way: a step that began after its V-Blank ended ran the V-Blank uploads in drawn lines
  (corrupt sprite tiles); the object upload queue; DMA register writes made atomic (the line-72
  interrupt starts an H-Blank copy); 16-bit signed compares lost the borrow (`xor` between `sub`
  and `sbc`).
- Bosses (BossObjPrgm -> BossN_Load): the NGPC draws each boss as a tile map on scroll plane 1, locked
  to the boss (LoadBossTiles / LoadBossCamera / SetCameraLock); the arena itself is all plane 2, and the
  camera is locked to one screen during the fight (DoBossCam_X / Y). Sizes: NSI 8x4 tiles, Secret Plant
  5x6, Cosmic Casino 5x5, Aerobase 5x5, Gigantic Angel 8x7, Last Utopia 19x7 (Aquatic Relix's is
  Knuckles, a sprite object). Sprites are out (Sonic alone takes up to 7 of the 10 sprites a line, the
  bosses 5-11 columns), so the boss is composited into the BG: measured on NSI 2, a cell holding boss
  and arena pixels needs 2-7 colours (20 % more than 4). Design: at build time the locked arena screen
  is re-quantised to 4 BG palettes and the boss gets the other 4 (its NGPC palettes, each with one arena
  colour); per boss cell and sub-pixel offset the boss's planes and mask are precomputed, per arena cell
  its planes in each boss palette; at run time a boss cell = (boss & mask) | (arena & ~mask), 16 bytes
  each, uploaded with the frame's tiles. Hit flashes swap the 4 boss palettes.
- 2026-11-30 (later): breakable walls (blocks removed from plane 1, pieces, RNG); the HUD over the
  foreground (BG priority off on the HUD's lines); puzzle parts; Coconuts and Buzzer with their thrown
  objects; corkscrews (the player's corkscrew states and the trigger); fixed: collected rings 128+
  (levels 7 and 8 drew the wrong cell).
- 2026-11-30 (later): Secret Plant's machinery and badniks: pipe caps / pipe ends / tube springs,
  counter-driven swinging platforms (6C-70, GlobalTimer and the zones' own counters), block pairs,
  sinking staircase blocks, vanishing platforms, circling platforms, shutters and doors, the bullet
  train, speed boosters, Spiny (both kinds). Test builds: `--loadall` loads objects already in view
  (the original never does), one-level builds keep the level's real number.
- 2026-11-30 (later): speed and the background, after the owner's report (lag; levels "ruined
  graphically as you go along"). Found and fixed:
  - the tile upload queue had no overflow check: when uploads lagged behind fast scrolling, its
    write pointer lapped the read pointer and up to 128 pending uploads vanished, leaving wrong
    tiles for good. Now 255 entries, never dropped (a full queue waits for the V-Blank); uploads
    also run in the V-Blank in the middle of each 2-frame step (the V-Blank interrupt; a ROM bank
    shadow `cur_rb` lets it restore the bank) and in the H-Blanks of the frame wait's free lines;
    the map is copied only once its tiles are up;
  - `scroll_cells` compared the drawn region unsigned: near a level's top or left edge (row -1) it
    walked 65535 rows one by one (a freeze, level 3 at the start); the camera is clamped to the level
    after SetCameraLimits too;
  - rows past 255 (tall levels: 11) were drawn empty and their rings could not be collected;
  - an object shown with a borrowed palette (all four object palettes taken) gave it back when it
    died, so another palette loaded over the HUD's;
  - a puzzle part's deactivation returned to the object bank without restoring it (a hang).
  Faster (lines of a step's 308, level 1): average 330 -> 212, steps over budget 30 % -> 6 %: object
  index per screen (no list walking), hit boxes with a radius reject and a single-box fast path,
  a rewritten sprite emitter, the HUD with cached digits and OAM entries (also: no blank digit while
  a new one uploads), animation script commands read in one pass, object field access inlined, a
  16-tile collision cache, the ring animation only for ring tiles the drawn map uses, the line
  writer in two passes. Checked: SameBoy VRAM vs the converter's cells every 30 frames of bot play
  on levels 0-7 and 9-11: 0 wrong cells; lag frames per minute of play 1-13 (was up to 162).
- 2026-11-30 (later, second pass): more background faults found with new checks (SameBoy VRAM against
  the converter every 30 frames; an in-ROM recount of every tile slot's uses each step, `--refchk`):
  - a slot's use count was 8 bits: a cell on more than 255 map places (sky) wrapped it, the slot was
    taken for another cell while still on screen. The count now sticks at 255;
  - the player's push-box checks lost their loop count to the position compare: below Y 256 they
    walked 255 records of memory (multi-frame freezes near levels' bottoms, and phantom pushes).
  Speed: drawn region 27 x 25 (3-cell margin) and a long step may leave up to two lines for the next
  (bursts like loops), sprite
  frames found by a build-time table (no binary search / cache scan), frame cache round robin, ring
  animation spread over the 4 steps of a frame, line writer / line release tightened.
  Result (bot play, a minute a level, SameBoy): 0 wrong background cells on levels 0-7 and 9-11; lag
  frames 0 on every level but Neo South Island 2 (1 a minute, rolling through the loop at top speed).
- Movement checked against the original (2026-11-30, owner: "runs so slow compared to NGPC"): the
  original in an NGPC emulator (beetle-ngp libretro core, built in the scratchpad; NGP RAM $4000-$7FFF
  read through sbsh3 with SBSH_CORE; NGP "A" is libretro B) and ours driven with the same input,
  Sonic's X / Y / sub-pixels and the camera compared every frame. Found and fixed: the 8.8 adds lost
  the fraction's carry (rla after the add; player X / Y and every object's add_83): Sonic ran ~4.5%
  slow and accelerated late; the start state (the original stands, loc_3997A3 -> Plr_Stop); only
  sub_39B508's walls clear the X fraction; the object lists every step with no cap (badnik phases).
  Now identical frame for frame over 3,100 frames (run, jump, walls, spindash) in NSI 1. Both run
  the game at 30 steps a second (WaitSomeFrames, FrameWaitCnt 2). NSI 2 (CurLevel $67D2 set during
  the menus) also identical over 1,323 frames once no step lags. Note: a lag frame shifts when a
  fixed per-frame input is read, so lagging builds diverge from the original for that reason alone.
- Speed pass 3 (2026-11-30): a 2-way hit-box radius cache, a distance reject before the box copies
  (its first version clobbered the Y radius and missed hits: fixed), push boxes rejected by radius,
  the BG mirror as the slot record (no MAP_SLOT), released lines' slot counts deferred to spare time,
  sprite requests culled at the source, the field accessors written out in place (build.py
  inline_fields), the drawn region 29 x 27 (margin RM = 4: a late step may leave 3 lines), test
  tools: a timer PC sampler (--samp) and --profobj. Bot minute per level: lag 0 everywhere but
  NSI 3 (1 frame rolling at top speed).
- 60 pictures a second (2026-12-02 .. 12-08; commits 21a23db .. this one). The NGPC game steps 30 times a second;
  here every step is shown as two pictures:
  - **The loop** (`game.s game_loop`): wait for the V-Blank; the step's video work (`pres_mid`, palettes, OAM,
    sprite tiles, the tile queue, the map copy); then the logic (player, objects, rings, level, scroll), then
    `spr_build`, which makes the step's sprites twice: the OAM shadow, and OAMMID (WRAM 2) with every sprite
    moved back by half of what its object moved on screen (`o_hd`, `mid_seg`). The V-Blank at a step's start shows
    the picture between (OAMMID, the scroll half way); the V-Blank in its middle (`vbl_isr`, `in_step`) shows
    the step itself. A step has two frames (about 308 lines of CPU); one that is not done by its second V-Blank
    costs a lag frame (`lag_n`, counted in `wait_vbl`).
  - **Work done ahead** (`game.s pre_run`): the next step's player stage runs in this step's spare time
    (`pres_snap` keeps the scroll the pending picture needs). Not with a boss on. Since 2026-12-09 a coroutine:
    begun with any time left before line 140 (`PRE_END`; during the act results only with room for a whole
    stage, `PRE_RS`, as they draw in the spare time); if the V-Blank comes first, `vbl_isr` stops it (`co_susp`:
    its part of the stack, SP to `co_msp`, about 26-60 bytes, kept in WRAM 6 `CO_BUF` $D180), the V-Blank work
    goes on on time, and the step resumes it where the player stage runs (`co_resume`: copied back to the same
    place; pre_run and game_loop call at the same depth). Before, it ran only when the whole stage (~70 lines)
    fitted: after one long step the stage stayed inside every step while the load stayed high; now it moves back
    to the spare time within a few steps. `sc_late` also checks in a step's first frame (a step has 298 lines
    after its V-Blank work), SC_LN 32 (a column or row costs ~25 lines, 33 at the 90th percentile). Known
    lag spots (hold right with jumps, NSI 1): x 555-597 (a column of new cells, 107 lines, with rings collected),
    x ~3590 (rings scattered on a hit): the objects and the player stage near the limit there; the old build had
    them too. Tried and dropped: the next step's scroll lines ahead too (no lag
    frame fewer on the routes; a line with many new tiles can take 45+ lines and run past the V-Blank).
  - **Scroll** (`view.s`): region 29 x 27 cells, margin 4; a late step may leave one line for the next
    (`sc_late`, SC_DEF); released lines' slot counts in spare time (`oq`).
  - **Animation scripts** (`obj2.s do_anim`): what a script does from a place in one step (sprites, writes to
    the object, one tested byte, the wait, where it is after) is **made at build time** from the owner's ROM
    (`tools/spa/anitab.py`: every pointer to a whole script, then every place a step can leave the script at;
    1312 places, 2593 cases; checked equal to what the engine's own interpreter records). In the ROM: banks
    260-267, a directory by the place's low 10 bits, 42-byte entries, 6 a page. `do_anim` looks there first
    (99.9 % of steps on the test routes); a small table in RAM (the same entry format, kept as scripts run) and
    the interpreter remain for what the walker cannot follow. An object without a script is not interpreted
    (the original reads a 00 at address 0: ended).
  - **The boss overlay** rebuilt for 60 pictures (strips per palette at build time, two sets of VRAM slots).
  - Fixed on the way: `is_on_screen` as the original (X - camera X + 64 < 288, Y + 64 < 280: objects were
    dropped up to 64 px before the left / bottom edge), animal colours and the random generator, ring pickups'
    wrong-colour square, a crash when a badnik is destroyed (banked code calling routines that leave another
    bank mapped: `bank_check` in build.py now refuses that), a ghost sprite at the screen edge.
  - **The fixed bank is full** (about 180 bytes free; test builds need about 90 of them). New code goes into a
    bank and is called through `far_call` (HL routine, A bank); `bank_check` (build.py) lists the routines
    banked code must not call. The low 256 banks are full too: new data goes to banks 256+ (`cur_rbh` is the
    bank's bit 8 for the interrupt handlers: set it with MBC5_BANKH, clear it after).
  - Lag on the test routes (the bot by player step, jump periods 23 / 31 / 45 / 64 / 200 steps, 3600 frames on
    each of the 13 levels: 65 minutes of play): 6 lag frames in all (was 16 before the script table and the
    on-screen fix; hundreds before the 60-picture work began). Left: Gigantic Angel 2's long fall (objects,
    two rows and a column of scroll a step, several steps in a row), single steps in NSI 2, Secret Plant.
  - Next for speed (all six sit in stretches of sustained fast scrolling, 2.5-4 map lines a step): the line
    writer. A line costs about 141 M-cycles a cell (fetch 39, slot lookup 47, mirror + count 55) and its release
    39. Plan: the fetch and the lookup in one pass straight from the block's cells (no IDBUF round trip), the
    mirror written in that pass, the counts in a second pass over the mirror (SLOT_REF is in WRAM 2, CELL_SLOT
    fills WRAM 1: one pass for all is not possible); about 30 M-cycles a cell less (3.8 lines a row).
- **The levels' palette cycles (2026-12-08; the original's LvlInit_* palette objects, sub_39E892: waterfalls,
  the sea's glitter, lights):**
  - `rom.py pal_cycles(lv)` reads each level's init routine: (base palette id, [(steps, palette id)]) per
    cycle; the NGPC changes the last palette line of each plane holding the base id (GetBGPalIDs). Aerobase's
    rocket flames (the timer object loc_3E3F68: a palette onto slot $22 every step, a 160-step pattern) are
    read from that object's code as one more cycle, of 160 one-step states onto that slot.
  - `convert.py`: the colours that change carry a tag in their bits 12+ (`Level.cyc_tags`: cycle, the colour's
    values through the states) through the merge and the palette packing. `dist()` knows the tags (`TRAJ`): a
    cycling colour drawn still costs its mean distance over the states x `ANIM` (4); a still colour drawn with
    a cycling one its worst state x `BLINK` (2); two cycling colours their mean distance over the
    cycle's time.
    `reduce4` keeps the four colours with the least error in a cell with tags. Rings over cycling colours: the
    ring's pixels weigh `RING_C` (3) more there and the packing starts with a palette made for those cells (a
    ring keeps its gold; its cell's water may stand still).
  - `build.py`: per cycle its states (steps, palette number) and, palette by palette, the BG palette entries
    the tags ended up in (level header $900; all
    levels' in bank 2 `BGC_TAB`). `src/bgc.s` (bank 2): `bgc_tick` each step (through `b2_step`, with the ring
    animation's far call), `bgc_vbl` in the step's V-Blank writes the entries of the cycles that changed
    (`game.s bgc_go`: not behind the level's black start). With a boss shown the palettes 4-7 are the boss's:
    not written; all cycles are due again when it goes.
  - Checked against the original in the NGPC emulator (below): NSI's waterfall and sea, AR's waterfall, GA,
    CC's big cycles. The waterfall now also shows the sprites behind it through its holes, as the NGPC (the
    holes' colour became colour 0 of its palette).
  - Cost: the cycling colours cannot share a palette entry with equal still ones, so a few cells lose a
    colour (NSI's tan line at the waterfall's foot now has its own: build.py `LOCAL_PALS`, a palette
    hardly used near a place, swapped for the place's colours while the camera shows it: bgc.s bgc_tick's end).
  - Not animated yet (too few pixels to win a palette: they stand still in their first state): Secret Plant
    2's green lamp (cycle $124, 462 pixels), Cosmic Casino's red / yellow lamp ($1AA) and two of the three
    colours of its sign ($17D). To do them: tile animation (as the rings) with still colours, or a palette
    freed by the zone's objects work.
- The original for reference: `build/ext/beetle-ngp-libretro` through `build/sbsh3` (`Emu(rom, core=...)`):
  title: Start, then A twice (libretro B). Any level: a scratch copy of the ROM in `build/` (never committed)
  whose level start (sub_39E1AB) takes the number N in place of the one it is given (`LD A, N / NOP` over
  `LD A, (XIZ+0Ch)`). Copying LevelTable's entry N over entry 0 is NOT enough: the object list goes by
  CurLevel, so the map gets level 0's objects.
- Found with it and fixed: the lives start at the option less one (ResetLifeCntr: the HUD shows 2), not 3.
- **The original beside the port (2026-12-08): `tools/spa/test/orig.py LEVEL "N:keys ..."`** runs both with the
  same input by game step and compares the player's state (position with fractions, speeds, angle, flags,
  action), `--pic OUT.png EVERY` pictures side by side; a life lost realigns both at the level's start. The
  port's state is read after the step's objects (a frame after a step made ahead by pre_run). Found with it:
  - **The objects ran a step ahead of the player.** The original moves the camera once a step, before the
    object list (RefreshCameras in the root task), from the speeds the player's routine set the step before
    (SetCameraMove): the loader (LoadObjects), IsOnScreen, the off-screen kill and the range checks
    (GetCameraPos) see the step before's camera; only sprites are placed with the player's own predicted
    camera (PlrPlane2Pos: ConvertToScrPos, DoSpriteAnimat, AddSprObj_Plane2). The port used this step's
    camera for all, so everything loaded one step early: a Chopper hit Sonic a step before the original's.
    Now `obj.s ngp_cam` keeps both: `ncam` (the real camera, the step before's) and `scam` (the sprites').
  - Checked after it, two input scripts of 900 steps each: Neo South Island 1, 2 and Secret Plant 1, 2
    identical to the original in every compared field (but the two speeds in the first step of a death: the
    port sets them at once, the original a step later; the positions are the same).
  - The sea's glitter on the boss level (NSI 2) blinked (dots / plain) where the original alternates two dot
    patterns: the arena's four palettes had dropped one of the cycle's two phases. `convert.py dist`: two
    phases of one cycle drawn as one cost ANIM times too (they would move together). Both phases animated now.
- Test tools (`tools/spa/test/`, need `build/sbsh3` from setup_env.sh; run from the repository root):
  `orig.py` (above),
  `lag.py ROM FRAMES WORKERS --steps --period N [--levels A,B]` (lag frames, checker violations, hangs),
  `same.py ROM_A ROM_B FRAMES STEP WORKERS` (two builds' pictures by game step), `sheet.py` (screenshot sheets,
  `--boss` for the `--one --level 1 --pos 5250,560 --boss1` build), `samp.py` (a `--samp` build: sampling
  profile by routine / stage / object program; `--heavy N` only the long steps), `profobj.py` (a `--profobj`
  build: lines per object program), `prof.py` (a `--prof` build: lines per stage).

### Pictures torn or wrong for a sixtieth of a second (2026-12-24)
Found with `test/flash.py` (patches of the screen that differ in one picture only; sprite motion shows up too: look at
the pictures) and SameBoy's write watch on the scroll register:
- The step's V-Blank wrote the scroll last, after every upload: long ones left the top lines at the scroll before
  (the boss fights: a tear in up to 1 picture of 15). Now with the sprites, first (`game.s`, `pres_scr` after `pres_mid`).
- A race in every wait for a V-Blank: the interrupt landing between the check and the `halt` was slept through, to the
  HUD's line 32 (a tear down to there) or, on screens without line interrupts, for a whole frame. The check is now made
  with the interrupts off and the `halt` wakes with them off (`main.s wait_chg`, and the waits of the special stage,
  its results, the movies, the boss compositor). Use `wait_chg` for new waits.
- Chaotic Space: a V-Blank past line 151 left the bands' line interrupt at the scroll before: a strip of the horizon's
  colour a few lines too high in every other picture of a climb or dive. `chaos.s bw_arml` sets the line of this
  picture's scroll when `bw_arm` comes late (row-coloured arenas too).
- A star post restart under water starts in the water's palette (`plr.s plr_init`, `card.s gc_play`).

### A late step's V-Blank and the running map copy (2026-12-24)

- Fault (from the late steps, in the two ROMs before this one): two late steps in a row showed a boss with wrong tiles for 2-3
  frames (Last Utopia; the map had its new attributes and its old tile numbers). `tails.s late_pres` may start the map's H-Blank
  copy, which picks its VRAM bank with rVBK; `main.s bv_go` then put back the interrupted code's bank, so the tile half went into
  the attribute map's bank. Now late_pres leaves the bank the copy needs.
- A half-made copy is no longer shown when a newer one is due but still waits for tiles (view.s); a boss's next picture is not
  begun while the last one's copy has not started (bo_v bit 6: boss.s bw_skip, chaos.s cs_skip).
- `tools/spa/test/mapchk.py`: every frame, the map on screen against the mirror's last 8 states. `tools/spa/test/side.py`: the
  original above the port at the same steps.

### Last Utopia's Emerald, more than 40 sprites (2026-12-24)

- The Emerald knocked loose stuck to the screen's right edge: utopia.s k6_over returned the borrow of "inside" as "past the
  edge". Fixed; its path (out, off the edge, bounces, taken by Sonic) and the moment it is taken are the NGPC's step for step.
- More than 40 sprites (Last Utopia about a third of the fight, GA 2, Secret Plant's fight): a whole figure (Eggman's coat) was
  gone for two pictures of four. ar.s so_objs: those over the 40 are made too and take the last places in the picture between, so
  each is gone for one picture at most (30 times a second: on the Color's screen nearly steady).
- 12 or more background tiles waiting (after a launch) go to VRAM before the next step's work (objs.s sp_ovt): the map waited
  for them up to 20 frames in Gigantic Angel 2.

### Late steps (2026-12-24)
A step that runs over its V-Blank by less than a frame no longer costs a frame: the next step begins at once on the
same clock (`tails.s late_chk`, from `game.s game_loop`), and the V-Blank in its middle does the late step's V-Blank
work and shows its picture (`late_pres`, `in_step` = 2 till then). The game keeps its pace; the picture between is left
out (with a boss in the background, whose map only goes up then, the picture between is shown and the step's own left
out). `lag_n` counts only steps over by a frame or more, `late_n` these late pictures (`test/lag.py` shows both). Not in
fades, cards, results, deaths, behind a level's black start, nor with Start down. The bot's routes over 13 levels, 2400
frames each: lag about 70 -> 15 frames, 314 late pictures (256 of them in Last Utopia's fight); Secret Plant's fight in
rough play, eight bots: 431 -> 66.

### The Duel Room and the link cable (2026-12-25, in progress)
What the original does (link.c, duel.c, rooms.c, hud.c, time_trial.c, system.c DoDuelLink): Room Select DUEL ROOM -> the
connection screen (r13: "just a moment", Sonic waiting; 900 steps at most; then LINK READY and Sonic hopping for 48
steps, or the disconnected text) -> each console sends its GlobalTimer and last open act: the lower timer plays Tails,
the lower act counts -> the duel menu (r03: SONIC RUSH / GET THE RINGS, left / right; a choice is the lower of the two
consoles') -> the act select (r23 / r24: acts to DuelLastAct; the rings' six zones) -> the level (GameMode 3 / 4; both
wait for each other) -> the results (r19) -> the duel's act menu (r18: retry, act select, duel room, quit). In a level
each step sends 4 bytes: x (bit 15 the facing) and y, or the rings; a top nibble 9 (act clear + time), A (dead), B (not
enough rings left), C (time over) ends it. No pause. Mode 3's HUD: the time in hundredths, the rival's walking shadow or
an arrow at the edge; mode 4's: rings / goal, the rival's rings; the goal: 30-90, Sonic's console's; Obj13's wall.
Ours: the same, but the consoles do not wait for each other's bytes each step (the GBs' frames are not in step): the
clock's console sends a byte from the timer interrupt every ~2.5 ms, the other answers from the serial interrupt; packets
of 7 bytes (sync, tag, 4 of data, sum), the latest whole one counts. A tag counts the meeting points (menus, level
starts): a meeting is done when the other's tag and value are ours, or its tag is already the next one's. The result is
worked out from both consoles' last packets, so both see the same. No packet for a second: the disconnected screen.
Test: `tools/gb/sameboy/sblink.c` (two SameBoy consoles joined, `tools/spa/test/link.py`).

### Random play compared with the NGPC (2026-12-25)
`test/osnap.py` with random keys: 12 seeds on each of the 13 levels, 900-1500 steps, the player's state, his animation (script
place, timer, frame) and the camera compared after every step (the random numbers' state copied, the original's late steps
followed). Found and fixed:
- **Objects run in the original's order** (`obj.s ob_run`, `OLIST`): linked lists as the NGPC's, a new object right after its
  maker, what the loader loads first in the loader's list (newest first). By slot number, a tube's mouth could see Sonic after
  the spring that carried him had moved him, a step early.
- The zone counters (arrows, blinking platforms) started 20 steps ahead: they stand still under the title card (`ctr_tick`).
- Steered tubes (path type 1): the first direction came from a stale point (Sonic could be thrown out of the tube's mouth the
  wrong way); the direction is worked out anew each step; with no direction held the speed-up is what the original's registers
  held. The rolling animation in the tubes and up the ramps at the original's speed (`pt_asp`: up to 8 times ours). The Speed
  Booster sound at a launching pipe's end. Gigantic Angel's tubes: the column of light on Sonic while he waits (`ar.s tub_sp`).
- A bounce off a badnik or monitor not used in its step is gone (it threw him up at his next jump); jumping off Sky Chase's
  plane and moving platforms; the pause after a breathed bubble; Gigantic Angel 2's opening a step late.
- Rings in front of machines: `convert.py BACK_WS` (per level, from a sweep) weighs the cells under rings less for their
  background; cycling colours are not mixed with still ones they never equal (`NEVER`: Aerobase's flames).
- Last Utopia's Eggman never threw Sonic once he had grabbed him (held for ever): fixed. Keys pressed while the V-Blank stopped
  the pad read were lost: fixed. Cosmic Casino's flippers threw Sonic off to the side at a wild speed on every flip: fixed.
- `test/drop.py`: every kind of object, Sonic dropped on it in both games with the same keys (a sweep over all levels).

### The background's colours, cell by cell (2026-12-25)
**Correction:** the earlier claims of "no wrong cell" came from `pictour.py`, which averages a cell, passes over what is near
Sonic and only counts big differences. Whole places were wrong all the same: NSI 2's waterfall at 3600,400 flat blue, coloured
squares behind rings, Gigantic Angel's conveyors without their wheels. `test/cellchk.py LEVEL` now compares every cell of a
level with the NGPC's two planes, offline, for each state of the cycling colours, in seconds; `--squares` finds borders of
cells where the NGPC's colour goes on and ours jumps; `--count` for totals.
- The title card locked the squares round every star post to the level's base colours. Each post's place has its own palettes
  now, and the card fades to them (`card.py fade_pals`, record byte +7; `card.s`; `regpal.s` writes all eight after the card).
- `regions.py`: a cell far off counts more than its size (`BAD`), a colour that goes on over a cell's border counts more
  (`SEAM`: no visible squares), and the search also clears palettes and fills them again (`ruin`), 8 rounds: it was stuck with
  palettes nobody used beside brown totems.
- `convert.py ANIM` 4 -> 2: a conveyor's thin moving lines had won over its whole wheels.
- Left (a Color cell has 4 colours, a place 8 palettes): NSI 2's totem poles brown or white for red, the grass seen through its
  waterfalls in steps, grey bars white in places. A list per level: `cellchk.py LEVEL --min 40 --out PNG`.

### Menu screens, openings, rings, the HUD's colours (2026-12-24)
- Game Option, Zone Select, ALL CLEAR and the name entry have the NGPC's colours line by line (`screens.py build_hc` through
  `line_colours`; fades by the rooms' menus' routine: `scr.s sv_hm / sv_hma`, `menu.s hm_*`). A screen with too many tiles has
  its nearest ones made one (`Composer._merge_tiles`). Wrong pixels: options 4535 -> 315, Zone Select up to 1006 -> 0-5,
  ALL CLEAR 2677 -> 457, name entry 142 -> 12. The continue screen stays a shade off (its program is over the fades' limits).
- A level's first screens weigh more in the choice of the colours (`regions.py START_W / START_X`: NSI 1's hills are the right
  brown), and ring pixels too (`convert.py RING_WS`, from a sweep): no blue or dull rings before water and sky.
- The HUD keeps its colours while Sonic has others (under water, Super): in the HUD's lines his palettes 0 and 3 are the plain
  ones (`bgc.s hud_dry_b`, `res.s hud_dry`: V-Blank, line 32, line 128); the ring icon is yellow when the HUD has lent its palette.
- `pictour.py`: a jump of 160 pixels in a step (let go by a box) turned the original's camera round; the tour goes on from there.

### Whole places in wrong colours; the launchers' heads (2026-12-24)
- After a heavy step the region's palettes (`regpal.s rgn_vbl`) were written with the V-Blank already over: the Color drops such
  writes, and the place kept another region's colours until the next border (a spike pit green on blue in Cosmic Casino 2; 8 such
  places on one flight over that level). Now each palette looks at the line first and stays due if it is too late; the level's
  other palette cycles (`bgc.s bgc_vbl`) too. `test/regchk.py` checks it: numbers against the camera, the console's palette
  memory against the ROM's colours. 0 on every level (the boss arenas of NSI 2 and SP 2 report their own palettes).
- Cosmic Casino's launchers had no head: a script address with the bank $3D for $3C (`objcc.s ngp_3CFE21`). `test/scrchk.py`
  looks at every object of a level for a script pointer that is none: 0 now on every level.
- Lesson: small scores of `pictour.py` (4 cells) can be real faults, not only Sonic a few pixels off: look at each.

### Object colours, Cosmic Casino's machine (2026-12-24)
- Colours that objects had borrowed came back very slowly on every level: `ar.s pq_tune`'s round stopped at the first object
  with its own colours (a carry left set). Fixed. A palette held only by borrowers no longer counts as in use (`pq_used`).
- The HUD gives its palette away when an object in the view finds none (`objs.s hud_yld`, `ar.s pq_hud`): its digits then come
  from Sonic's palette 0, its ring from his gold / black one (`SPR_HUDR`, made from the ROM's by `sonic.py hud_px`). It takes one
  back when one is free.
- Cosmic Casino's boss: Robotnik's face and the light band in their own colours; the spike's point and the two springs, lost
  or in black boxes over the arena's yellow and blue (a background cell holds 4 colours), are sprites now (`boss.py b2_part` /
  `b2_sprites`, `boss.s b2_parts`): the pink point as white and red in turn, the springs in the lights' colour (black, blue, cyan).
- Its lag (8 bots x 1800 frames, 50 rings): 163 -> 110-160 with the new sprites (the palette search ends early, `bo_rwb` rewritten,
  the lost rings' animation copy unrolled). What is left falls in the seconds after a hit, with 8 rings about: open.

### Work list (kept current)
- Order from here (2026-12-24, later): boss 6, Chaotic Space, the endings and the Trial Room are done; next the lag
  pass (Sky Chase about 60 lag frames of 2400, Last Utopia 30, GA 2 17, AR 2 7, boss fights in rough play) and the 1:1
  audit's rest. The Duel Room needs the link cable: last.
- The audit's background colours (2026-12-24, `convert.py`, `regions.py`, `src/regpal.s` in each level's header bank, `test/pictour.py`):
  the NGPC has 32 background lines of 3 colours, the Color 8 palettes of 4. (1) Priority chosen by what a cell loses, ring
  cells' palettes by the ring's own pixels, cells and blocks that look alike stored once (30-60 % fewer cells). (2) **Palettes
  by region**: a hardware palette can have other colours in parts of a level more than a screen apart. `regions.py` splits
  the packed palettes into islands of 64 px camera squares, fits each island's four colours, moves the borders, tries
  palettes of their own for badly drawn places (`search`), and makes a cell needed with two palettes two cells (as many as
  fit, `REG_FIT`); `regpal.s` loads the palettes of the camera's square in V-Blank and runs the palette cycles. Places with
  the title card, the results or a boss keep the header's palettes. Colour error, all levels: about a half to a sixth of
  before (NSI 2 7072 -> 2700 M, SP 2 2786 -> 460, CC 2 8475 -> 2370, GA 2 2634 -> 850). Not on Sky Chase and Last Utopia. The rings turn by GlobalTimer, in step with the HUD's icon. Known: one
  totem pole of NSI 2 (X 3632) and those by its boss stay brown (all 8 palettes needed near them). (3) `pictour.py`: the original
  and the port side by side at every place of a level (a cell counts as wrong only if no pair of 8 steps matches);
  differences left are mostly places where the two games' Sonics stand a few pixels apart.
- Cosmic Casino's slot machines (2026-12-24, `src/slot.s`): missing until the audit; all six prizes pay as the NGPC's.
- Secret Plant 2's pink water (2026-12-24), Sonic behind foreground cells, object palettes given back as soon as a slot frees
  up, those in the view first (`ar.s pq_tune`).
- Trial Room (2026-12-24, `trialroom.py`, `src/troom.s`, `src/nent.s`, `src/tend.s`, bank TROOMB 240): TIME TRIAL and ADVANCED
  (50 rings to count), act select, act details, the act with the trial's HUD (hundredths, no lives) and pause box (TRY AGAIN /
  RETIRE), the trial's end card (time, rank, RANK UP, NOT ENOUGH RINGS), top five, best times, the act menu (TRY AGAIN /
  CHANGE ACT / QUIT), the shortcut panel, RESET DATA, the name entry (no name kept yet: first; empty: SONIC). Every signpost
  and boss act's end card looked at (`tb.py` in the scratchpad: the act poked, the boss beaten by force). Missing: TOP 5
  UPDATE (the link cable's).
- The rooms' menus (2026-12-24, `screens.py menu_screen`, `src/menu.s`, bank MOVB): colours line by line as the NGPC's: two
  copies of the palette program (WRAM 5 / 6), the hidden one composed with the highlight and the fade's level, shown whole
  at a V-Blank. Still a plain eight-palette screen, shades off by a step: the continue screen.
- Found with the trials (2026-12-24): (1) the act menu crashed after a death in any act but the first (the screens' per-step
  routine pointer stale: `scr.s tra_go` sets it). (2) A freeze of up to 256 frames in any level: a step's V-Blank work that ran
  past the next V-Blank left `in_step` set until the 8-bit frame count came round (`main.s vbl_isr` now clears it at the
  first V-Blank after it was set, whichever that is). (3) Knuckles' results: the letters up to 16 px off the digits, the
  camera being anywhere in [$18C0, $18D0]: from the KO on the left limit moves to $18D0, a pixel a step (`knux.s kx_pull`);
  six object palettes wanted there: the ACT sprite uses Sonic's fourth, which his clear pose does not (`res.s rs_l7`).
- Puzzle Room (2026-12-24, `puzzle.py`, `trial.py`, `src/puz.s`, `src/trial.s`, bank SAVEB): Build, View, Initialize as the
  NGPC's; the parts found in the acts, the finished boards and pictures in the save.
- The Game Option's unlocked lines (2026-12-24, `screens.py sound_test / all_clear`, `src/opt.s`): SOUND TEST from three
  finished pictures (all 33 songs, the arm's beat by song, the backdrop green / orange by patching the per-line palettes),
  SPECIAL STAGE from six with the first emerald (stage after stage as long as each is cleared and the next one's emerald is
  held; no flowers, no emerald recorded: `cur_level` bit 7), ALL CLEAR! after the sixth; a line shown for the first
  time flashes. Found with it: the special stage did not clear the sprites' frame cache (`ospr.s` FC), so tiles left by the
  results could be taken for Sonic's frames (seen when a stage follows a stage).
- ROM room: the screens' and the puzzle's data now go to the first bank with room (`build.py Fit`).
- Objects of the level lists: complete on every level (2026-12-24).
- Gigantic Angel 2's opening (2026-12-24; Obj7A, GA2_Cutscene, Plr_GA2Wait ..; `utopia.s k6g_*`, `build.py ga2_floor`): missing
  until now, and wrongly noted here as unused: the player's start makes it (Plr_InitRout on level 11 without a star post),
  no object list does. Sonic runs in, skids, looks up; the view goes up to Eggman, who laughs and pulls his lever; the floor
  falls, then Sonic; the HUD and the time start there. Every state on the NGPC's step (0, 9, 53, 60, 79, 89, 113, 237, 247, 248).
  The floor (13 sprites a line) is background while it stands, 16 px at a time taken out as its cells fall. Found by judging
  osnap's level 11 at last (it started at another place). Lesson: what no list makes can still be made by code; look at
  the original's picture before calling something unused.
- Last Utopia's opening started at X 112 for the NGPC's $20 (the run-in ten steps short): fixed, states on the same steps.
- The skid's dust (sub_39948A, DoSkidDust): missing on every level until now (`plr.s skid_chk`, `knux.s skd_*`).
- ROM room (2026-12-24, later): 8 MB was full with bosses 5-6's levels. The special stage took 85 banks: its pictures'
  tiles, maps and attributes are now each kept once (sstage.py pack; a record holds their places: 52 -> 34 banks) and the
  turns' tables have a row per angle instead of per depth (24 -> 7). `BOSS_BANK0` 348; free from about 489.
- Aerobase's objects and Sonic's states there (`src/ar.s`), Gigantic Angel's (`src/ga.s`, same bank): pistons, side springs,
  crushers, wall arrows, sliding / two-part / rising / sinking / circling platforms and platform loops, switches with
  their platforms, lava, corkscrews that carry Sonic, Shellcrackers, Slicers, Asterons; the zone's 272-step counter
  (game.s lvl_tick). Boxes of a length from the level list: made at build time (build.py syn_chunk).
  Each compared with the NGPC (`objcmp.py`): paths identical.
- Found with them (2026-12-24), every zone: `coll.s chk4` looked at solid objects' tops after the ground; the NGPC
  before it (a switch's 3 px plate on the floor was not stood on). `convert.py priority`: a foreground cell with a few
  pixels on colour 0 had no BG priority at all, so platforms showed over walls; now it has, unless half its pixels are.
  `objs.s sp_ovf`: an object wider than 10 sprites takes turns with itself (it lost its end for good).
- The SEGA voice (2026-12-24; SegaScr_PlaySnd, WAVE_OUT): the owner's 13024 samples (8-bit, 8000 Hz) on the wave
  channel, 4 bits with a volume a block of 31 samples (NR50): `voice.py`, `voice.s` (bank 252), played with the
  interrupts off while the screen stands still; keys and steps counted meanwhile. Recorded in SameBoy: correlation
  0.90-0.94 with the original's samples along the whole of it.
- Crushing (2026-12-24; CheckBGDeath): walls or solid objects pushing into Sonic from both sides, or from above and
  below, kill him: `tails.s bg_death` (death 2, then `plr.s death_chk`). The terrain alone can do it in 0-6 % of a
  level's 32 px blocks: worked out at build time (`crush.py`, a bit a block at $7000 of the level's header bank), so the
  eight scans run only there and with a solid object's box within 16 px. Checked with GA's crushers: dead on the NGPC's
  step and place. Found with it: `ar.s in_scr` overflowed 8 bits, so the crushers never pushed at all.
- Background colours: the packing also starts from ring-heavy palettes (`STARTS`), a weight a level for the rings
  (`RING_WS`); the HUD's zero-rings red on every level. (Superseded: palettes by region, below / above.)
- Lag to look at: GA 2 when the springs throw Sonic at full camera speed (12 frames in the bot's 2400: objects 160-220
  lines + scrolling 90-110), with Sky Chase and the general speed pass.
- Aquatic Relix's objects (2026-12-24, `src/ar.s`; also NSI 2's Obj27, SP 2's Obj2E; Obj29 / 2C moved there): Grounders,
  Chop Chop, Whisp, arrow launchers, pillars, circling / swinging platforms, falling blocks, crumbling floors, spring
  boards. Checked with `tools/spa/test/objcmp.py` (both games held at a place, then the same input; every object's path
  compared, Sonic on and against each): identical but for steps the NGPC drops under load. An off-screen swinging
  platform is not moved (it never shows). The level header's copy stopped before the water's height: AR was dry (fixed).
- Object palettes (2026-12-24, `ar.s pq_*`): an object without a free slot takes one none of whose users is near the view
  (64 px; for an object in the view 24 px), else borrows the nearest colours; what it wants is kept (WRAM 6 `PQ_WANT`) and
  `pq_tune` (every 4th step) gives it its own as soon as a slot can be had. A borrower in the view is never recoloured
  by it (`palchk.py`: 0 on 11 levels). Left: places where 5-7 palettes are in the view at once.
- The save (2026-12-24, `src/save.s`, bank 251): two copies in cart RAM ($A000, $B000) with a marker and a sum; one damaged:
  put right from the other; both: a message, erased on the A Button. Kept: the level reached and the next one, Emeralds
  got in stages (not the title code's), the options, the puzzle parts, room for the rooms' records. Written after each act,
  after a special stage and on leaving Game Option; the cart RAM is on only meanwhile. Test: `test/save.py`.
- CONTINUE and the continue screen (2026-12-24, `src/cont.s`; `screens.py zone_page`, `continue_screen`): CONTINUE on the
  title with a save, Zone Select as ContSel_* (a picture for each zone reached, acts, blink, flash), the continue screen
  after a game over with continues left (count, B hurries, the three poses, Sonic's run-off as sprites covered so that
  no line has more than 10; his skin colours laid over the background's as sprites). Continue: the act from its start.
- The quality audit (owner, 2026-12-24: "Audit everything done so far to maintain quality, then finish working"):
  - Super Sonic: item 6's audit below. `test/supchk.py` compares every picture on the screen with the sheet's.
  - Act results: the map copies while they show take only the pictures' rows and never wait for a colour line
    (`rs_mcp`), pictures' tiles queued the step before (`rs_pw`): no late step, no frame in wrong colours, one step
    behind the NGPC on every signpost act. The slide's first two pictures are left out (they are over before the NGPC
    shows them). The resting signpost is drawn into the pictures (12-17 sprites a line, the Color shows 10); while it
    spins its two halves take turns (`objs.s sp_ovf`). The level's main colour behind the words is always kept.
  - Build: levels not in the cache are converted four at once: 55 s for all 13 (was 4 min).
  - Sky Chase: Sonic's figure no longer shows half loaded when a step's V-Blank work starts late (`spr_held`,
    `spr_lat`: the last picture stays until his tiles are up). The boxes round Tails's plane over cloud edges are gone:
    the plane's palettes are chosen at build time so that its edge cells have the clouds' white too (`boss.py
    plane_pals`), and a cell with few of its pixels over sky its palette cannot show stays the level's (`res.s bw_skc`).
  - A crash when Sky Chase loads a second time (after a life): the boss rows' interrupt line stayed on over the load and
    ran the title card's code (`rw_ln` cleared in `bgc.s lv_clr`).
  - The boss acts' results: the words SONIC GOT THROUGH were missing whenever the fight left the camera at another height
    than the one the pictures are made for (nearly always). From the act's clear on the camera now eases to that height, a
    pixel or two a step (`res.s rs_pull`; the NGPC's words are on a plane of their own); levels 3 and 5 have pictures
    now. A freeze at the results' start fixed (a line interrupt left waiting ran the list's end record: `rsxit`). Sonic is
    behind the words also when he lands after they came in (`rs_sbm`). The score's digits show on a line full of sprites
    (AR 2: every other frame first, `rsplan`). Filmed: all signpost acts, levels 1, 3, 5, 7. To film: level 8.
  - `test/psamp.py`: where the time goes in a build as shipped (sampled by the emulator, one sample a line).
  - Sky Chase's lag: 48 of 2400 frames (was 297; `lag.py --steps`; now 42, below). What took it down: its rings' quick tests (`tails.s
    ngp_3E292E`), sprites on the screen placed in 8 bits (`ospr.s spr_q`, `spr.s spr_build`), the line counts skipped
    when no 16-line band can have more than 10 sprites (`objs.s sp_ovf`), no collision scan where the map has none near
    (header flag, `coll.s c_mark`), an object's program found by halves (`objs.s code_find_b`), and the plane's picture
    left as it is for a step that could only end late with it made (`bow.s bw_build`, `BW_LATE`; never two steps
    running: then the plane is a step behind for one picture). These help every level: AR 2 7 -> 4, GA 2 15 -> 13. What
    is left is in the plane's compositor (~70 lines of a late step).
  - The boss fights played roughly (`psamp.py --fight`: to and fro with jumps, hit often): NSI 58 -> 33 lag frames of 2400,
    SP 99 -> 82, Sky Chase 48 -> 42. The scattered rings share the first one's animation step (`objcc.s lr_main`), and
    every object's scan stops at once where no block near has collision (`coll.s c_mark`: a bit a block at $5000 of the
    level's header bank). To do: the rest, 5-60 lines over in a step with 8 rings, the platforms and three shots.
  - The plane in pieces for four frames now and then (seen in a sweep of every level's first seconds; the boss fights
    share the code): the V-Blank in a step's middle started the tiles' general DMA while the map's H-Blank copy still
    ran, which only stops that copy: neither was whole, and the flip followed. `boss.s bw_tup` now waits for the next
    V-Blank then (checked by comparing the tiles in VRAM with the ROM's at each flip, 1600 flips).
  - "GA 1: death a step early" in the comparison is not one: the original clears LevelTime in the step Sonic dies, so
    the same state stands under time 0 there and the step's own time here.
  - Scattered rings in the boss fights were red and green (Sonic's shoe palette was the nearest): the HUD's ring palette.
  - Play began a step after the NGPC's: Sonic has the keys from the card's last step on now.
  - The state at each step's end is the NGPC's on all 13 levels (`osnap.py`, 600 steps each; the "differences" on GA 1, GA 2
    and Last Utopia were the test's: at a death the level's time stands still and the last step's record was written over).
    Last Utopia's boss picks its attacks at random (as the original: another seed, another fight).
  - Seen, to do: NSI 1's palm trunk behind THROUGH / TIME BONUS turns partly black for a few frames while words pass.
- Build: 14 s (was 4 min): the assembler caches its parsing and relaxes all far `jr`s of a pass together (byte-identical).
- Audit, 2026-12-24 (later): the picture tour over all levels with the palettes by region: a few cells a level; the sounds asked
  for in both games compared place by place (`test/sndcmp.py`): the item box's icon sounds and the pipes' entry sound (Secret
  Plant, Gigantic Angel) were missing: added, now the same everywhere.
- Lag, same day: a step ready in the first lines after its V-Blank counts as on time (`main.s WV_LN`: the V-Blank's handler runs
  that long with the boss compositor on; a whole frame was lost for it); the map's new columns / rows drawn in the step before's spare
  time in boss levels (`tails.s sc_ahd`); a boss picture that would come late waits a step from line 80 of the step's first
  frame on too (`defs.s BW_LAT1`); no push-box check when there is none; `far_call` shorter. Sky Chase over eight different bots
  (a scratch test: 12000 frames, rings lost and given back all the time): 555 -> 238. Lag is best judged over several bots:
  one run changes by a factor of 3 from small timing changes.
- Lag to do: Sky Chase (21 of 2400 on the test route), GA 2's start (30: the balls on chains, 21 objects), Last Utopia (24), AR 2 (12).
- Per-level init routines (LevelTable's LvlInit_*): palette cycling done (above; three small cycles
  left still); their object updaters (AR's, AB's, GA's done: game.s lvl_tick; CC's counter, slot reels too)
  - done.
- Water (2026-12-24; `src/ar.s` bank 253, `plr.s in_wtr` / `w_tail`): the level's water height (level header +$56);
  speeds halved on the way in, doubled out, the slower accel / jump / gravity / hurt / rebound values, splash,
  the air count with its jingle, number, drowning; bubble spouts (Obj3C) and the big bubble that fills the air;
  Sonic's underwater palettes. Checked against the NGPC with the water poked over NSI 1 (564 steps identical, then the
  NGPC drops a frame) and AR 1 (same air count, drowned on the same step). The lives icon shares Sonic's palette, so it
  turns too (no spare object palette); a star post restart under water: fixed (2026-12-24), only the card's fade-in still shows the dry colours.
- Known: only four OBJ palettes for objects (four are Sonic's): with more palette ids on screen the
  newest objects borrow the nearest palette. Speed: see "60 pictures a second" above.
- Space: bank 0 is full (see above); the NGPCODE table must stay last in bank 8.
- Tests: `--one --level N --loadall --pos X,Y` builds; scratch tools run.py / objdump.py / ents.py /
  mapshot.py / drive2.py (bot) in the session scratchpad.

- Next: capsule, the first boss, the act results screen and HUD; then zone by zone (gimmicks that
  gate progress first, then the badniks' behaviour); Sky Chase, Chaotic Space, title, menus,
  special stages, ending, sound.

### The whole game: feature checklist (owner, 2026-12-01: "MUST be added and expanded upon")
References the owner named: Sonic Retro's article (weighted higher; not reachable from the build
session: a JavaScript bot challenge, and the Internet Archive's web host fails through the proxy)
and the Sonic Fandom wiki's article (read through its MediaWiki API); every mechanic is checked
against the disassembly before it is written. Status: [x] done, [~] partly, [ ] to do.
- [x] Sonic's moves and physics (spin jump, Sonic spin, spin dash), rings, 100 rings = 1UP, lives,
  star posts, item boxes (Super Ring, Shield, 1UP, Power Sneaker, Invincible Protect) with
  their pictures, ring loss on a hit [x], time over at 10 min
- [x] Music and sound effects (our driver; title, levels, jingles, the objects': `test/sndcmp.py`)
- [x] SEGA screen (palette blend $30 -> $7C through PalBlendLUT, 30 / 90 steps), its voice, title menu (START / CONTINUE /
  GO TO ROOM), title animation (ShowTitleAnim), demo play (690 / 900 steps idle)
- [x] Pause (OPTION -> Start) [x] (levels: the PAUSE bar; special stage: frozen, no bar, as the NGPC shows it),
  reset (A + B + Start + Select, Lot Check) [x] (main.s read_pad and pause.s pz_pad -> pause.s soft_rst: interrupts
  off, an H-Blank copy stopped, cart RAM off, the display off in V-Blank, the sound off, then the boot: memory cleared,
  sound, options, the SEGA screen. Checked from a level, a paused level, the special stage and the title: VRAM
  checker 0, a new game after it as from power-on. Screens that read no keys (title cards, act results, loads) take
  it at their end. The boot's clear_ram moved to pause.s's bank for the room in bank 0)
- [x] Act title cards, goal plate results (score, time bonus, ring bonus), game over, continues
  (continue screen; flowers in special stages give continues), CONTINUE from the save
- [x] Bosses: NSI, SP, CC, Knuckles (AR), Mecha Sonic (Aerobase), GA, LU, Chaotic Space; capsules
- [x] Every zone's gimmicks and badniks (list above), water / drowning / huge bubbles (AR, SP 2)
- [x] Special stages (6: rings, bombs, 3 checkpoints, sparkling flowers = continues) through the big ring with 50 rings at
  an act 1 goal; Chaos Emeralds; the 7th from the LU boss; Chaotic Space only with all 7; good / bad endings, credits
- [~] Rooms ("GO TO ROOM"): Room Select [x], Game Option [x] with its unlocked lines (Sound Test, Special Stage, ALL CLEAR!)
  [x], Puzzle Room [x] (Build, View, Initialize), Trial Room [x] (Time Trial, Advanced, name entry, ranks, best times, RESET
  DATA); [ ] the Duel Room and the Trial Room's TOP 5 UPDATE (the link cable's: last)
- [x] Save data in battery RAM (records, puzzle pieces, progress, options) with checksums (Lot Check)

## Tasks (rewritten 2026-12-01; reference: github.com/cheviman/spa-decomp in build/ref/spa-decomp)
1. Done: the decomp reference. `build/ref/spa-decomp` (git-ignored) with its submodules; the owner's ROM and BIOS
   (`roms/ngpcbios.rom`, CRC32 6EEB6F40) copied into its `rom/`; its listing built with a local AS (upstream
   1.42 Bld 306, one patch in `code96c141.c`: an explicit `+0` keeps the 8-bit displacement, as the original
   assembler did) and normalised (field widths, continuation lines) to the form its tools read; the decompiled C
   (3117 functions) generated into `build/ref/spa-decomp/build/decompiled/`. Names from `names.txt` /
   `symbols.txt` are the naming reference for new code.
2. Boss compositor (boss.py data, src/bow.s in WRAM 7, src/boss.s) and the NSI boss with its capsule. The boss is
   in play (see Status). The capsule (Obj10, written from Obj10_Load .. Obj10_ChkOffScr): its body is the level's
   own plane-2 cells, which the NGPC recolours and re-tiles at run time (Obj10_Cells, Obj10_PalLst, tiles $140-$14C
   from CopyTileBlk); here done once at build time (build.py `capsules`: new blocks with the capsule's 13 tiles
   after the level's and plane-2 lines 14 / 15, its cells weighted in the palette packing so they keep their
   colours). Its closed dome is 9 sprites, up to 14 on one line (the GBC shows 10): the five panels that fly off
   at the burst are drawn into the background (removable cells, as the breakable walls'; `cap_rm` takes them out
   at the burst), the switch and the base stay sprites (at most 9 on a line). Solid on top (its push box); stood
   on: opened (DoActClear: the camera's left limit to its right one, the time stopped), a piece off, after 18 steps
   the burst (three pieces, three animals, then one every 3-10 steps for 90 steps), then the Act Clear theme and
   the results. Found with it: the sprite frame cache forgot a loaded frame when another sprite drawn each step
   took its hint slot (both loaded again every step, so one of them was missing every other step): a miss now
   searches the entries first (ospr.s fc_get). The boss's trigger box was read one table entry early (BossBdyBoxes
   is $3A0683): it now fires at x 5482 as the NGPC's (~5486). The one-way camera (byte_67B4 / 67B5): Boss0_Load stops
   the camera moving up while the player is at or below its screen height, the escape (Boss0_EndCamX, sub_39D0B9)
   also stops it scrolling back left, until the next act (plr.s cam_ow). The capsules of levels 3 and 5 (the
   other layout, Obj10_Cells1) checked too.
3. Bosses 1-6 (boss 1 done: "The bosses"). 4. Zone objects CC..LU. 5. Title cards, results, pause, game over / continue, intro, voice, demo.
6. Special stages, Chaotic Space, ending. 7. Rooms (Trial, Duel, Puzzle), saves. 8. Player features (ring scatter,
   shield, invincibility, shoes, camera edge push), options in play. 9. Sound hookups, headroom, Lot Check, docs.

## Owner's priorities (2026-12-08): title screen, level intros / outros / transitions, end-of-act camera
The single-step audit is tabled (its open findings are listed below). Order: the title screen (garbled
graphics, not 1:1), then title cards, act results and the change of level, the camera after an act, and the
owner's remark that the physics seem wrong (measured identical to the NGPC with held inputs on four levels;
the port samples the pad up to a frame early and shows each step a frame later: to be looked at).

### Per-line palettes (screens.py `build_hc`, scr.s `hc_*`)
The NGPC's title is two planes and sprites, each with its own palettes: 65 of its cells hold 5-8 colours and
a row needs up to 13, so 8 palettes of 4 gave wrong colours ("garbled"). A screen can now carry a palette
program: its 8 BG palettes are rewritten down the screen, in the H-Blanks.
- Build: per row the cells are split over 8 palettes by a local search on the picture's error (per line, a
  palette keeps the 4 colours its cells need there); each palette entry gets the colours it holds down the
  screen (the entry needed latest again is replaced); the loads are placed in the H-Blanks between an entry's
  last use and the colour's first need, earliest deadline first, at most `HC_W` (96) cycles of writes each.
  The title: 344 loads, 439 tiles, 3.9 KB of program; about 1% of the pixels take a neighbouring colour
  (the old build: the ring, Sonic's face and the islands in wrong colours).
- The program is code: a piece per H-Blank (`ld [hl], n` on BCPD: 6 cycles a colour) that sets the next
  piece's address. It runs from WRAM bank 5 (free until a level loads). The STAT interrupt (mode 0, every
  line) enters through 12 bytes of RAM at `stat_vec` ($C0A4), the V-Blank through `vbl_vec` ($FF9B): in the
  game they hold `jp stat_isr` / `jp vbl_isr` (4 cycles more per interrupt); with a program, `hc_ent` and the
  V-Blank routine that writes line 0's palettes and starts over. The frame's sound runs after one of the
  pieces, interrupts on. `dcopy` no longer holds interrupts (it sets the bank shadows first).
- Timing checked in SameBoy with the strict checker (`SB_LCHK=1`: PAL-MODE3-W): writes reach line drawing
  from a budget of about 118 on; 96 leaves room for a sprite on the line and a 6-cycle instruction.
- The program runs while the screen shows whole (fade level 15); a fade or black uses the plain palettes.

### The title's states (scr.s)
SEGA screen -> (A / B: the menu at once, with the music) -> fade out -> the title animation -> PRESS "A"
BUTTON (the music, the copyright line, the words 10 steps on / off, Sonic's first frame 10 steps longer) -> A:
the menu (START / GO TO ROOM, CONTINUE with a save). 690 steps without A, or 900 on the menu without a key: the
demo (not here yet: the SEGA screen again).

### The title animation (ShowTitleAnim; screens.py `title_anim`, scr.s `t_anim`)
Compared frame by frame with the original (scratch tools: every frame of both, the frames where the picture
changes, matched at an offset of 188 frames):
- A: the ring and the logo's first rows come down from 80 lines above, a line a step (the first 16 unseen). The
  picture is one screen with a palette program (`tanim`: 393 tiles); the scroll is SCY plus a stream that
  moves the program's start (palettes, first write, first piece) a line a step (`hcs`, scr.s `ta_scroll`);
  the rows below the picture are the backdrop. Three sparkles (sprites; 6 frames, 2 steps each). Identical to
  the original but for the 152 lines on 144 (rows dropped where the picture repeats).
- B: the logo rises in 6 steps; C: Sonic jumps out of the ring in 16 steps: plane pictures at steps 2, 5, 8, 11,
  14 (each a map variant of the one screen), the sprites' scripts from step 1 (the third from step 6).
- D: one black step, then the title (its own palette program, 491 tiles) fades in from black, 16 a step
  (word_3E78FA), as states of the program (`hcp` / `hcv` / `hcl`: the colours that change, their values at each
  state, each one's H-Blank; scr.s `ta_fade`). A state is patched behind the beam (each piece once its H-Blank
  has run: the frame shows the old state whole, the next the new one; the next state's records are staged in
  the step's idle frame, `ta_pre`). Sonic's last frames are map variants: arms crossed from step 8, the salute
  from 12, pointing (the title's first frame) from 14. The PRESS state starts at step 13 while the fade still
  runs (loc_3E375B: the copyright line, the title music), PRESS "A" BUTTON from step 15, then on / off every 10.
- Loads with the display on: the tiles by H-Blank DMA with interrupts off (the sound switches ROM banks), the
  program's head and shared ends outside its WRAM bank (the title's 4095 bytes of pieces fill the bank).
- Known differences: the black before the title lasts 8 frames for the original's 2 (the title's load: 7.9 KB of
  tiles at 2.3 KB a frame, map, program). To do: load the title during C (tiles numbered with the last
  pictures' tiles, the program in another WRAM bank, the map at $9C00), then only a switch in the black step.
  The music's first sound frame takes over a frame of CPU (seen with the sampler), so the step after it takes 3
  frames: pointing and PRESS a frame late. To look at: the driver's song start (also a lag source in levels).

### The zone title card (Game_TitleCard / ShowTitleCard; card.py, src/card.s in bank CARDB = 14)
The NGPC draws the card on plane 1 (in front) over plane 2 at the player's start: white, the silhouette (a
sprite), the zone's name and ZONE slide in, ACT (sprites) arrives, the level fades in from white behind the card
(FadeInLevelPal, 15 steps), the card slides out, the play starts (Game_StartPlay).
- Build (card.py, from the owner's ROM): per start place (the level's start and each star post) the screen
  with the level's plane-2 cells only (plane-1 cells swapped for their plane-2 variants: a grid per place), and
  the name's 11 pictures (TitleCard_Cam: NAME_X) drawn into the cells they cross (a pool of VRAM bank 1 slots,
  tiles $80-$FF, sent with the map copy that shows them). The band rows (lines 56-95) use a spare palette P
  rewritten in H-Blank per band of lines (the letters' colour, black, two level colours); 16 fade states of the
  palettes and bands. Letter cells over Sonic's place (he stands at Game_StartCam's offsets) get the BG
  priority bit, their level pixels colour 0: Sonic shows behind the letters, between them, as on the NGPC.
  Data in card banks per level (directory, fade states, place records, tiles); records' cells are (row | $80
  for priority, column).
- Run time (src/card.s): `cd_setup` replaces draw_all in level_load (the player held, out of sight); `gc_*` are
  the game object's states (Game_LoadLvl / Game_TitleCard signals 1 and 2, Game_FadeInPal, Game_InitCam,
  Game_StartPlay). At signal 1 the player is shown (standing; no keys until the play: plr.s pad_ngp), the
  objects' loader starts, the HUD object is made hidden (its frames load meanwhile; DoHUD_Main shows it a step
  after Game_StartPlay: `b6714` = byte_6714, `cd_hud`). The card's interrupts: the line interrupt enters WRAM 2
  through `stat_vec` (`stat_ent`: AF and SVBK pushed) and leaves through `cd_xs` in ROM (main.s $0043), the
  V-Blank part through boss.s's BOW hook (a `jp` mirror at WRAM 2 BOW+7); both go back to stat_isr / vbl_isr at
  the end. The bands are not written until the card's first palettes show (`CD_BL`: the load stays black).
- Sprites: Sonic, the silhouette and ACT share lines (13 sprites; the GBC shows 10): `cd_rot` puts Sonic last in
  the picture between two steps, so those lines alternate (Sonic's legs / ACT's cells at 30 Hz) instead of ACT
  losing cells; it rotates only the entries in use (spr_le).
- HUD: its first build waits until all its frames are ready and is made once (not once per request: that was
  10 rebuilds, ~5 frames of lag), the entries after it (Sonic's) set aside and put back (objs.s hud_go,
  HUD_TMP); the zero-rings flash and the ring icon follow GlobalTimer (g_timer) as the original's.
- Checked against the original frame by frame (NSI 1): white to fade start 98 frames in both; HUD at the same
  step; with right held from START, Sonic's X identical from the play's start. Known: the level's load behind
  white takes 9 frames with the display off for the original's 4 black (the card starts ~14 frames later); the slide-out is 1-3 frames
  later than the original's, which catches up after a slow step there. Sky Chase / Last Utopia: no HUD until
  Tails's plane / the Knuckles fight (not in the port yet). All 13 levels and star-post restarts (both camera
  sides) run with the card; lag 0 at every card, VRAM checker 0.

### The act results (TCard results / Game_ActClear; results.py, src/res.s in bank CARDB)
The NGPC slides "SONIC GOT THROUGH ACT n" and the TIME BONUS / RING BONUS / TOTAL SCORE lines in over the level
in bands, counts the bonuses into the score, waits, then the next act.
- Build (results.py, from the owner's ROM): the end camera (signpost acts: from the signpost's place; capsule
  acts: `CAP_CAMS`, measured: level 1 (5920, 550); levels 3 / 5 once their bosses are in); the text layer's
  pictures as the bands move (states), drawn into the level's cells at that camera with two spare palettes P
  and Q rewritten in H-Blank along the rows; a pool of free VRAM slots for their tiles; each state's changed
  cells (P's new ones, Q's, then the level's cells back from the saved rows); the level colours in a band
  sorted by use, the most used as colour 0 (so BG priority over Sonic leaves him visible between letters).
- Run time (res.s): `rs_prep` makes the copies (RAM code, header, events, the new cells' loop `rspq` into
  WRAM 2 $DCA0) a little before the act ends (the signpost's count 20 / the capsule's), `rs_setup` the pool and
  Sonic's box (`rs_sbox`: the letter cells over him get BG priority, `rs_sbp`), the step after the rows under
  the pictures are saved (`rs_rsave`, WRAM 7). A picture is drawn in a step's spare time (`rs_gl` from main.s
  wait_vbl) or at the next step's start; a step that drew one does not also build the next one's tile runs
  (`RS_DRW`). New cells go straight from the ROM through `rspq` (about 40 cycles a cell; the old copy-and-loop
  took 120). The numbers' digits are cached per line (BCD), the ACT / digit palettes taken back from objects
  when all four object palettes are in use (objs.s `pal_mkf`).
- Sprites: the digits, ACT and Sonic can put more than 10 sprites on a line: the overflowing lines rotate
  (flicker) as the NGPC's does there; the TIME BONUS row flickers while it counts.
- Lag: signpost acts (levels 0, 2, 4, 6) 0; the capsule act (level 1): 0 in the results' slide. Test builds:
  `--samp6` (a sampler in WRAM 6, usable on boss levels). Known: Sky Chase's Tornado is not in the port yet.

### The fade after an act (Game_ClearWait / Game_StartFade / Game_FadeOut; bgc.s `fd_*`)
Once the results end (level state 4) the NGPC fades the screen to black with the global fade (SetGlobalFade:
the same amount taken from every colour's red, green and blue), a step every second game step, 15 steps, while the
level goes on (drawn, its objects run); the step after the last, Game_AfterAct and the next level (its load
behind white, then the title card). Last Utopia fades to white instead (not done: its ending is not in yet).
Here: the palettes as shown are read once into WRAM 6 `FD_BUF` (the V-Blank after the first step), darkened there
a step at a time (2 of 31 a component, the last step black) and written whole in the next step's V-Blank; meanwhile
the object palettes and the palette cycles are not written; the act results' line colours (RS_EV) are darkened
in place. Palette RAM is read and written only outside mode 3, the index set for each byte (the results' line
interrupt sets it too). Lag 0.

### The demo (bgc.s `dm_*`, plr.s `pad_ngp`, scr.s `t_demo`)
As LoadDemoPlay / DemoKeys_Proc / DemoPlay_Wait, checked against the original running its demos:
- The title's countdowns (690 steps from the title animation, 900 idle on the title) start it: the two demos
  alternate (NSI 1, Cosmic Casino 1: Demo_LevelList), the random numbers from $1999, pause off (the port has none
  yet), the level started as by START.
- The recorded keys come from the owner's ROM at build time (build.py `demo_tab`: Demo_PtrList's two records,
  pairs of steps and NGPC keys, in bank 2 DEMO_TAB) and replace the player's keys a step at a time (plr.s
  `pad_ngp` through `dm_keys`; none while the title card shows, as the original's player).
- The original reads a key every step from the demo's start, and its play (LevelTime 1) begins at the 70th read:
  the port's load and card take other numbers of steps, so its reads start with the play, as the original's
  70th, and GlobalTimer is set to the original's there.
- A or B (the real keys, as DemoPlay_Wait's BIOS_Joypad) ends it with the title and its music; the 630th step
  from the start (LevelTime 560) with the SEGA screen; the screen black at once (SetEmptyWindow), the music
  stopped, the title's sounds loaded.
- Checked by the key record's position (one read a player step): NSI 1 identical to the original's player
  (position, fractions, speeds) over the whole demo. Found with it: a monitor that Sonic rolled into on the ground
  hopped instead of breaking (objs.s `m_below` returned the attack check's carry; sub_39CE44 clears it): fixed.
  Cosmic Casino 1 parts at step 122, where the original's Sonic bounces off Obj35 (the port has no Cosmic Casino
  objects yet): it comes right with the zone's objects.
- Known: the port reaches the demo ~200 frames later than the original after power on (the Color's boot
  animation, ~150 frames, and the title's few frames).

### The death, time over, GAME OVER / TIME OVER and the load (bgc.s `dth_*`, plr.s `p_tmo`, game.s)
As the NGPC (Game_InLevel, CheckTimeOver, Game_GetOverTxt), checked frame by frame against the original:
- Time over: at LevelTime 17999 with Time Over on, sound $87 and the normal death (death mode 2).
- The life is lost when Sonic falls off the screen's bottom (Death_ChkBelow), not when the next level loads.
- Then a 50-step wait; GAME OVER if no lives are left (its music, 210 steps), else TIME OVER after a time over
  (the star post's time cleared; 30 steps), else no text. The text slides in from x 240 by 4 a step to x 80
  (y $4C); A / B skips (sound 0). Then the global fade (`fd_step`) and the restart / title.
- The words are sprites from the owner's ROM: TIME OVER as one sprite cut freely into cells (sonic.py
  `FREE_CUT`), GAME OVER split at build time into GAME and OVER (`synth_sprites`) so each slides as on the NGPC.
- Loads behind white (Game_LoadLvl's MakeScreenWhite), not black: the Color shows white with the display off, so
  the load turns it off in a V-Blank (bgc.s `lv_white`, an H-Blank copy stopped first) and runs at full speed:
  the RAM clears (`lv_clr`, memclr 8 bytes a pass), the map's tiles copied once (view.s `fl_tiles`, not a GDMA per
  row), then the display on with the first step.
- The clock flashes red from 9:00 (DoHUD_Main: LevelTime >= 16200, Time Over on, GlobalTimer bit 4): red digits
  and colon in the HUD's palette $20 (objs.s `hud_trd`).
- Object palettes with the same colours share a GBC slot (build.py `pal_canon`, bank 2 $7800): the red clock
  no longer borrowed a slot and showed yellow.
- orig.py sets the port's GlobalTimer to the original's after the start (the flashes and cycles keep step).
Lag 0 and 0 VRAM / OAM violations on all 13 levels' bot minute. The load: 9 frames with the display off (was ~35
with it on) for the NGPC's 4 black frames. Known: the card's Sonic shows ~14 frames later than on the NGPC after a
reload (white 305-323 for the NGPC's 306-309: the load, then the card's objects made over the first steps).

### The special stage (SpcStg_*, SSTube, DoSpcStgScript; sstage.py, src/ss.s in bank CARDB)
Entered from the giant ring (Obj11's warp sets `ss_go`, the act's clear runs `ss_run` before the next level).
- The tube: the original builds each picture from two planes (plane 2 behind, reloaded only when its map changes,
  mirrored by the script) and its palette list per line. At build time (sstage.py) the tube script's graph is
  walked from Tube_Straight1 (BGData / DirJump / Jump / ChangePal / CurDir; ChangePal's table and plane 2's state
  are part of a node), each picture composed and fitted to the Color by `build_hc` (at most 256 tiles, per-line
  palettes: a table of line 0's 32 colours and the loads, colour runs, for each line that changes), for each of
  the three palette sets (stages {1,2,7}, {3,4}, {5,6}). ROM banks 300-335: the directory (the graph's
  instructions, the stage scripts with pointers rewritten, the stage -> set table, each set's record list), then
  the records (tiles, map, attributes, table).
- At run time: two VRAM buffers (bank 0 tiles + map $9800, bank 1 tiles + map $9C00), the next picture uploaded
  by general DMA in the V-Blanks (about 3), then shown with its table at a V-Blank (LCDC bit 3); the line
  interrupt writes each line's runs in the H-Blank before it (LYC one line before, then the mode-0 interrupt;
  consecutive lines stay in mode 0). The code that runs in interrupts is copied to $CC00 (SSRAM), the variables
  at $CE00: the level map's RAM is free during the stage.
- The original's timing: 15 white steps, sound $2C, the fade from white (a level each 3 steps), the tube a picture
  each 4 steps (8 frames); the stage script (Wait / TubeDir / objects / GoTo / Checkpoint / Finish / GoSub /
  Return / $FF rings needed, with its 16-bit wait and the re-entry quirk) drives the turns; Finish waits 10 steps,
  then the fade to white (delay 3 here; the original's EnoughSSRings + 2), the next level.
- Found: the pictures start at the NGPC's line 4, so no scroll (SCY 4 had put every palette change 4 lines off).
- Done so far (first part): tube, turns, fades, music, the script, the return.
- Second part (src/ss2.s, bank SS2B = 255): Sonic and his shadow as the original's SSSonic / SSShadow (states
  idle / run / slip / to-bottom / jump / air / land / hurt / emerald; speeds, clamps, gravity, the landing test
  x^2 + y^2 < $2059, the angle by o_atan) and the projection SSGetScrPos / SSTubeBend / SSProjectPos with the four
  bends (turn angle, radii, depth from the tube's direction); the sine and SqrVals tables and the 9 sprite palettes
  from the owner's ROM. Objects keep +00..+4F (do_anim's RAM table is in +50..+79). Order as the original: the
  stage's EachFrm, Sonic, the shadow, then the tube; frames asked for at the step's end, the OAM built after the
  step's middle V-Blank (`ss_half` -> `ssp_oam`, sorted by depth key), frames uploaded in the V-Blank by fc_upload
  (BANKH 0 there: the tube's pictures are read from banks 300+). The shadow flickers every other step as the
  original's script. Found: a relaxed `jr` in the RAM copy jumped into ROM (the build now refuses absolute jumps
  inside ssram); the 24-bit add lost its carry (the jump flew off).
- Third part (2026-12-09): the stage script's objects (rings, bombs, flowers: SSObj_*, their sizes from SSObjSizes,
  the hit test against Sonic, the ring's sparkle at random), the ring counter in big digits (SSRingCnt_Main) and
  the rings Sonic drops when a bomb hits him; all in ss2.s, run in the original's order.
- Speed (to hold 30 steps a second with 12-14 objects in a bend):
  - The projection: the three object radii's x / y for every angle made at build time (`SS_XY`), the bends' turn
    angle by the depth's low byte and the depth term min(n x E / N, 255) for |r2| < 512 as tables (`SS_BEND`);
    quarter-square multiplies, an unrolled 8-bit-quotient division (s2ud). Checked: the objects and sprite
    requests identical to the computed version over 575 steps.
  - The sprites: requests sorted by depth key into a linked list (tail append / head walk), the OAM written by a
    cell loop copied to RAM ($C500, `ssc`) with the frame bank mapped once a sprite; frame-cache entries looked up
    once per request position and kept (WRAM 4 `SSPFC`); the counter's digits only when the count changes.
  - The pictures: map and attributes uploaded straight from ROM (the record keeps them at 32-byte rows), only the
    palette table read into WRAM; reads from banks 256+ by a copy in RAM ($C5B0, `ss_rd4`).
  - A frame not up yet when the OAM is built (the step's logic ran past the middle V-Blank): the frame the same
    object drew in the step before is shown a step more (by maker, `SSPOW` / `SSPLK` / `SSPLM`: its key and
    readiness checked, and drawn in the step before) instead of nothing; the frame pre-pass runs from the last
    request (Sonic, his shadow and the counter's frames first in the V-Blank's uploads). The counter's digit had
    blinked out for a step at most count changes.
  - Sprite limits (30 requests, 40 OAM entries): with ~30 bombs in view (stage 2 on) the stage's objects kept 7
    requests free for the counter, Sonic and his shadow; past 23 the farthest (lowest depth key) are dropped first
    (`ssp_prune`). Sonic and the counter had vanished for ~30 frames in stage 2's bomb fields.
  - Fixed: the special stage's variables' clear wiped the stage number (`ss_stg`): every special stage was stage 1's.
  - Steps a frame late catch up (the next one starts at once while it is lighter); later by 2 frames: from now.
  - Fixed: the V-Blank's DMA could run into the visible lines when the V-Blank began late (it now starts a piece
    only in lines 144-150; pieces started in 151-152 were found to end in line 0's drawing); an attribute address that lost its carry.
  - Speed pass 2 (2026-12-09): bombs drawn by a direct table (`SS_BOMB`, the script's frame list read from the
    owner's ROM and checked); the sort places a key equal to the last placed one right after it (rows of objects
    share a depth) instead of walking the list; the projection SSProjectPos x 50 / (300 - depth) as a table
    (`SS_PJB`, banks 380-383: depth < 256 and |x|, |y + 20| < 256) read by a routine in RAM (`pj_tl`, in the
    HUD's buffer HUDB, free during the stage); the four bends' new coordinate and depth as tables by depth and
    coordinate (`ss_bend_tables` in build.py mirrors the code: SS_BDB, banks 352-375, `bd_tl`); the slow paths
    stay for what the tables do not cover. `--pjchk` builds run every projection both ways and count differences
    (0 over ~60,000 projections on 7 stages). Lag measured on the release build only (lag4.py style: windows
    where the stage plays; the profiling builds' timers cost ~14%) and with a cycle profiler in the SameBoy core
    (scratch, not yet in tools/gb/sameboy): over 2400 frames stage 1 0 frames lost, 2 1, 3 12, 4 11, 5 8, 6 4,
    7 0. What is left are steps of 2.5 frames in bends with many bombs, the time spread over the object scripts
    (~28%), sprite building (~16%), the projection (~11%), requests and pruning (~8%), the frame pre-pass (~8%),
    line interrupts (~7%) and sound (~4%). Candidates: pruning folded into the sort (drop the sorted list's
    tail), a whole-sprite-on-screen path in `ssc`, the request routines merged.
- Fourth part (2026-12-09): the stage's states as SpcStg's (ss.s `ss_ctl`, `ss_ph`): the opening message, START
  (SSMsg_Start), then the script; GET n RINGS! at each goal (Goal2 / Goal3 with Hundred1-2, the tens' digit);
  at a checkpoint the sign (COOL! / NOT ENOUGH RINGS..., its hand, SSChkpt_Shake / _Show / _End, sounds $84 / $C4)
  and the next goal, or the failure (the tube slower every 10 steps to delay 8, then 15, stopped, two waits,
  the fade); at the end with enough rings the clear: CLEAR! flying in and out, the emerald (SpcStg_Object 2 at
  angle $C0, its palette by stage from SSEmeraldPals), the count off, Sonic's pose, the emerald's music, GOT A
  CHAOS EMERALD!, the emerald recorded (`ss_emr`, bit by stage below 6, not from the Game Option), the fade
  (its delay EnoughSSRings + 2 as the original). The message object's signals reach the stage a step later as
  in the original (`ss_mso` after `ss_ctl`). The letters (SSLtr_InitA / InitB, slide, wait, fly off on their
  angle) in a 12-entry table in CK8 (ss2.s `ssm_*`), drawn in palette slot 5 ($7D). The messages' tables, the
  clear signs and the checkpoint sign's sprites come from the owner's ROM (sonic.py SS_MSG_TABS,
  build.py `ss_msg_data`).
- Rows wider than 10 sprites (START with its two flags: 14 cells; GOT A CHAOS EMERALD!: 19): the Color shows 10 a
  line, the NGPC all. Every other frame the OAM is shown from a copy with the messages' entries in reverse order
  (`ssp_o2` -> OAMMID in WRAM 2, `ss_vbl`): the middle of a row always shows, its ends every other frame.
- Fixed with it: the interrupt routines' RAM copy had grown past $CE00 into the stage's variables (the CPU ran
  into empty ROM at the stage's start); a dead copy routine removed, and the build now refuses a copy that
  reaches the variables. The `--pjchk` build's counters moved to $C400 (PL, free in the stage).
- The results (2026-12-09; SSRes_Init .. SSRes_Exit, SpcStg_ShowRes: tools/spa/ssres.py at build time,
  src/ssr.s `ssr_run`, called by ss.s ss_run after the fade to white):
  - Data from the owner's ROM at build time:
    - the tiles: TDat_250462 and the font letters SSRes_Fonts loads;
    - the three pictures: SONIC GOT A, CHAOS EMERALD!, SPECIAL STAGE;
    - the label rows, CONTINUE +1, the digits and the emerald (DrawLargeNumber's four letters);
    - SSRes_PalLst's palettes and FadeOutToBlack's 16 levels (bank 376, SSR_B);
    - the slide: each band's X per step of SlideBands_In, and which rows SSRes_Slide draws whole after it.
  - Plane 1 maps to the Color's BG map cell for cell. The scroll bands are SCX per band: LYC on the line before
    a band, SCX written in that line's H-Blank, and the lines above the first band take the last band's X.
  - The map is written into a WRAM shadow, rows 1-16. The rows that changed go up by general DMA in the V-Blank
    after the step, together with the bands' X and the sprites.
  - The NGPC's plane-1 palettes 5-12 become BG palettes 0-7. Emeralds 3-5 (palettes 13-15) are 8x16 sprites in
    OBJ palettes 0-2, moved with band 2.
  - The states follow the original: Init, the Act Clear music ($24), the slide (38 steps), 60 steps, then the
    tally. The tally counts one ring a step (GetCountStep's step is never read) and the clear bonus 2 a step,
    into the score by 100s; A / B held adds it all at once. The counting sound plays every 3 steps, then $A6.
  - 45 steps later CONTINUE +1 appears when a flower was got: sound group $0B, sound $C6, blinking 15 / 15 over
    120 steps (otherwise a 10-step wait). Then the fade to black, a level every 2 steps, and the next act.
  - Checked in SameBoy: the clear gives 277 rings -> 47700 with the clear bonus (the original's frame shows the
    same 47700); the failure shows SPECIAL STAGE with the ring bonus only.
- Added with it: the continues counter (`conts`, AddContinue). The score and the continues are now cleared at a
  new game (ResetGameCntrs: bgc.s dm_init); the port had kept the old score.
- Timing against the original (scratch scripts: the original's SpcStg State object at RAM 40B2, ReachSSChkpnt,
  EnoughSSRings, SSNextTubeDir, SSCurTubeDir at 68F0-68F3 frame by frame beside the port's). Two faults fixed:
  - the script's Wait set only the count's low byte; the original sets the whole word, and after a GoSub, GoTo or
    Return the count is $FFFF, so the next Wait ran at once. Now the gaps between the turn commands are 170 and
    450 frames in both;
  - letters that appear in place (SSLtr_InitA) wait from the step after they are added (InitA runs in the step
    they are added in and only sets the next state); the rings-needed message lasted a step less (84 frames for 86).
  Now every state change and script event is on the original's frame, counted from the tube's start.
  Each tube picture now shows in the V-Blank 2 frames after the step that picks it, as the NGPC's copy (it was 5):
  its tiles, map and attributes take three or four V-Blanks, so the steps between pictures (ss.s ss_pre) walk the
  tube's instructions with the turn asked so far (ss_peek, no CurDir), upload that picture into the hidden buffer
  and hold it (ss_hold $FF); its BGData releases it (ss_hold 2, counted down in the V-Blank). If the turn asked
  changes the picture, the staged one is dropped (ss_cancel) and the new one staged; if the BGData's picture is
  still another, it is uploaded as before (late). Checked: the same pictures in the same order as before on stages
  1, 4, 6; delays of 2 frames but in the fade-in's first pictures and in late steps (3-4).
- The pause (pause.s ss_pz): Option (Start) stops the stage with sound $88 from SpcStg_PauseOn (the rings-needed
  message) until the controls lock (PauseEnable_Off with byte_6910 bit 0). The NGPC loads its box on plane 1
  (LoadPause_Spc), but the tube covers it there and the original shows no bar (seen in the emulator, two places);
  the port shows none either. The music goes on.
- The Game Option's SPECIAL STAGE (OptScr_SSPlay: the score cleared, stage 0, then stage k while emerald k is held,
  a failure ends it, after the 6th AllClear_Load) needs GetPuzzleOpts >= 2 and emerald 0: it waits for the saves and
  the puzzle's progress.
- The tube's uploads were starved in bomb bends: the sprites' frames (fc_upload) go first in the V-Blank and took it
  all, so a picture's tiles waited 3-4 V-Blanks. Its pieces now also run in lines 151-152 (8 blocks there, 16 before:
  a piece of 16 started there ran into line 0), and every picture shows on time. The sprite cache's fc_drop frees the
  frame's run of cells (as fc_slot does) instead of scanning all 112 cells (about 4 lines a frame dropped); the slot
  clear in ss_new 8 bytes a pass. Levels: the same game state (same.py: two pictures apart on level 1, a sprite frame
  ready a frame sooner).
- Next: the lag left in bomb bends (1 step lost per 2400 frames on stages 3 and 6: 10 of 145 steps there run a few
  percent over; the time is spread over the objects, the animation scripts, the sprite cache and the projection).

### The bosses (boss.s, bow.s, boss.py)
- Boss 1, Secret Plant 2 (Boss1_*, written from the decomp): the Eggmobile drops into the arena, its two
  platforms come out 64 px either side of it and go round it on a 64-px circle (the one stood on swings as a
  pendulum, the other stays opposite: b1_plat / b1_plat2, b1_swing / b1_opp / b1_circ); the boss moves and fires
  its shots on its table (b1_fire); a hit flashes it (bo_pflash); beaten: the platforms fall, explosions, the
  escape (bo_escape: the camera's limits off), the capsule. Checked against the NGPC with the same input
  (tools/spa/test/orig.py-style runs): the boss's state (+38..+49) identical step for step, the shots on the same
  step, the pictures alike. The original could not be made to take a hit in the test runs, so the defeat was not
  compared side by side (it was checked by eye).
- Fixed with it: the boss maps' entries were read one word early (CopyTileMapBlk2 reads from +4: both bosses'
  pictures were shifted); proj_ang's X speed was clobbered (og8 reads into HL: the Buzzers' shots too); the
  capsule held two palette slots while far off screen (now only within 64 px of the screen).
- The shot (B1 shot, AniScr_3A1FD5 switches palettes every 2 steps through the script): native (objs.s b1_sang),
  the palettes held for its life, the frames chosen by step: the fight's lag went from ~35 frames to 2 on the test
  route (2 steps where heavy object steps meet the overlay build: still to do).
- Object palettes when the 4 shared GBC palettes are full (obj2.s pal_add -> pal_near -> objs.s pal_nearc /
  pal_near2): the nearest loaded palette is borrowed, Sonic's 4 palettes included (son_pals, from the ROM at build
  time); black against a colour (or a colour against black) counts 4 times (outlines); the colour distance read
  only 4 bits of green (a yellow / green mix-up: the NSI boss's hammer showed green, now red); one answer kept while
  the loaded palettes stay the same. Limit: the SP fight needs 7 palettes on screen (face 2, HUD 2, platforms 2,
  shots 2, two of them shared), so the platforms' spikes (white / grey) borrow Sonic's white / blue.
- Tools: `tools/spa/test/profobj.py` now works on boss levels (its table at WRAM 7 $DE80, 48 programs).
- The fight's lag (2026-12-13): the sound made ahead (snd.s `snd_ahead`). The frame's sound (snd_run, up to ~25 lines
  with a note start) is made in the step's spare time, a frame or two ahead, as a coroutine (game.s `snd_pre` /
  `co_run`, stopped by the step's V-Blank only, its rest at the step's end, or at once when a frame of it is late:
  `snd_lt`). Its register writes go to a log (two in WRAM 7 `SLOG` $DB00 / $DB80: count, then register / value pairs;
  register | $80 / $40 = zombie-mode volume steps down / up), and the HUD's line only plays a log (`sl_play`). The
  driver writes through a 3-byte stub in WRAM 7 (`SND_W`: `ldh [c], a / ret`, or `jp gw_log` while logging). A frame due
  while one is being made and none ready is counted (`sl_late`) and made at once after it. On levels without a boss a
  frame is made ahead only with 40 lines left before the step's V-Blank (`sl_room`). With it: the compositor's build
  waits when the map copy in flight would only show at the step's V-Blank (bow.s `bw_skip`), and the late part of a
  step (view.s `sc_late`) keeps 50 more lines in a boss fight (`SC_BO`). Lag on the fight route 3 -> 1 frame (also
  through Sonic's death); all 13 levels' bot minutes still 0, the routes identical to the build before.
  Sound: the live path (nothing made ahead) is register for register the build before's; made ahead, a request (an
  effect, a song) is heard up to a frame later (the frames already made do not have it), and a stop and a start in
  the same frame then skip the silent frame between (the notes and envelopes the same, a frame apart).
  Then the last lag frame of the fight route found (test-only stage marks, the stage each V-Blank met, logged with each lag):
  the step's end checked "still in the step" (snd_now), the V-Blank came between the check and the sound's resume, so
  the coroutine ran on after its V-Blank to the end (none stops it then) and the next step began at line 15: late, a
  frame lost. Now the check and the resume run with interrupts off (a V-Blank due stops the coroutine as it starts), and
  snd_pre starts nothing after the step's V-Blank (co_run enables the interrupts once it is marked running). The fight
  route 0 lag (also through Sonic's death); all 13 levels' bot minutes 0, sound register for register the build before.
  Tried and dropped: the compositor's build after the sprites when the step reaches it in its second frame (with a room
  check): more lag, not less.
  The bank-0 room for it: lvl_bgm to card.s, snd_init / snd_lt to bank 9, o_idle to objs.s, prof_end to plr.s; then
  snd_play's body to bank 9 (a stub keeps the caller's banks as mapped: far_call would map back the last far_call's,
  not an object program's: 71 bytes). Tried and dropped: a fast path in spr_q for sprites wholly inside (extents made at
  build time): most requests are 1-2 cells (digits, shots), the check cost more than it saved.
- Boss 2, Cosmic Casino 2 (Boss2_*, boss.s): the bouncing Eggmobile in its cage, the cage's lights (its palette
  script), the floor piece, hits, defeat, escape. Checked against the NGPC with the same input through a whole fight
  (bot runs with rings kept: `RKEEP`): its state identical step for step from the start through the fast phase (after
  1800 steps) and the 8 hits to the defeat; after the escape the NGPC loses a step (its own lag), the port is then one
  step ahead (the harness's `OSKIP` steps the original once more there). Fixed with it: the CC bumpers' angles
  (Obj32 / Obj33), the player's position at the step's start for objects that read it (GetSavedPlrPos: plr.s `sv_px` /
  `sv_py`), the death line at $B8. The red / green bar the port shows at the top right after the escape is the level's
  own track, in view because the port's camera shows that part (not an object: both games' object lists match there).
- Boss 3, Knuckles, Aquatic Relix 2 (boss_knuckles.c; src/knux.s in OBJ2B = bank 254 after objcc.s): the loader
  (boss ID 3: boss.s `ngp_3A0614` -> `k3_load`), objKnuckles' states (intro: the player pushed in and held,
  `p_kxhold` / `p_kxwait` in plr.s; wait, the first punch and the camera lock [$18C0, $18D0]; stand, punch, jump /
  glide / drop / defend, spin charge / release, hurt, KO, the emerald), his flashing after a hit, his collision with
  the level (Obj_AirColl7: `kx_air`, floor / ceiling / walls through coll.s chk1-4 on his plane), the results with
  Param bit 0 (the act not ended: the creator told, res.s `rs_fn`). Checked against the NGPC: both games walk in from
  the ledge above (X 6280, Y 960): intro, wait, lock, stand, the attacks identical step for step (the NGPC's attack
  choice comes from its clock, so each run differs; the port takes the NGPC's random state each step: `RSYNC`). Found
  with it: the edge checks read the object's byte after loading HL (og8 overwrites HL): his glide ended after a step.
  The whole fight checked to the cutscene's start (RSEED: a fixed NGPC random state, so a run can be repeated): the
  8 hits, the KO fall, the landings, the emerald, the results, the player's clear pose, the camera: identical step for
  step. Found with it: (1) the port had no Act Clear pose at all (Game_ClearPose / Plr_ActClear / Plr_ActClrIdle): from
  SetClearPose on, once on the ground, the player strikes the pose (script PAniScr_398A3C, facing left past screen X
  $50) and only animates (plr.s `p_actclr` / `p_actidle`, checked in `plr_frame` before the player's state, flag
  `cp_done`); for every act (signposts, capsules, Knuckles). (2) StartActClear clears the front plane's camera limits
  (GetCameraPtr(0)), not the level camera's: the port had freed the level camera at every act's end (signpost,
  capsule, Knuckles), so the camera could scroll back after DoActClear had fixed it. (3) The harness (orig.py
  `Port.step`) read the port a frame early once the act's clock stopped (it waited for the clock to count the step):
  now it waits for the step's objects by fc_tick then. Until the cutscene and Sky Chase exist, the act ends after the
  results (EndActClear).
- Harness (scratch cmp7.py, from the CC one): Knuckles found by his program range in both; `BXMIN` / `BXMAX` keep the bot
  out of the arena's pit. Found on the way: the level cache (build/spa_cache) did not key on a test build's `--pos`
  (a cached level kept an earlier test start: fixed), and the test driver's fixed title presses could miss the title
  (emu.py `start` now presses A until a level, not the demo, runs).
- The cutscene after Knuckles' results (Boss3_WaitEnd .. Boss3_FadeOut; knux.s `k3_wait` .. `k3_fout`, the fade
  objects `kf_*`, the cutscene's objects `kc_*`): the screen fades out, the results are taken down (res.s `rs_gone`:
  the level's cells under the letters written back from WRAM 7, the pictures' pool slots and the digits freed, the
  P / Q spare palettes given their own colours again), the objects made by Knuckles and his children go (`k3_tree`:
  creator chains up to 3 links), the scene's objects come in (Knuckles getting up, lying, hopping, the Eggmobile
  flying in, the emerald taken, the shake and the punch, Eggman's escape, the debris), the fade out. Checked against
  the NGPC with cmp7 (RSEED fixed): the player's state identical through the fight, the KO, the results and the
  cutscene up to the hand-off. The hand-off to Sky Chase (Boss3_ToSC: Tails's plane flying in, Plr_SCPunched) is
  not in yet (`k3_tosc` loads Sky Chase after the fade for now).
- Found with it: (1) the results' colour lines when the end camera puts the card's first line above the HUD's
  bottom (results.py `colours`: the first segment wraps round to the frame's top, so the next frame starts with the
  card's colours; a blue bar above SONIC GOT before). (2) Sonic was in front of every P / Q cell in his box; now only
  of the letters' cells (attribute bit 4 set by `rspq`: the page byte's bit 7 from results.py). (3) A results picture
  could need more than 256 saved level cells and 54 runs (the cell index 9 bits, 88 runs). (4) The emerald and
  Knuckles came out green / yellow: the off-screen star post held two of the four object palettes and `pal_mkf` (the
  results' ACT / digits) took the emerald's. Now `pal_add` takes a slot whose owners are all well off screen before it
  borrows the nearest one (objs.s `pal_steal`; the owners keep a borrowed slot until they come back and ask again),
  `pal_mkf` first takes an off-screen or the HUD's slot, else the one whose owners lose least by borrowing
  (`pm_err`), and the digits share the ACT sprite's palette when their colours 1 and 3 match (one slot, not two).
- Known: on the score line Sonic, Knuckles, the emerald and the digits can pass 10 sprites a line (the digits are
  placed mid-frame by `rsoam`, outside the level's sprite rotation, so the others drop out there); the pictures can
  run 1-4 steps behind the slide on busy backgrounds (60 new tiles a picture at most); the HUD borrows a palette in
  this act's results.
- Boss 4, Silver Sonic (Aerobase, `silver.s` in bank 250, 2026-12-24): the intro, every attack, the defeat, the results
  sliding out again (`results.py slide_out`, `res.s rs_oslid`), his escape, Sonic's run off; states and times as the NGPC's.
  With it: an object keeps its picture of the step before while the new one's tiles go up (`ospr.s fc_prev`, `FCU`: the
  entry's user, the object and its request's place among that object's), and frame uploads in a step's middle V-Blank
  too (`fl_mid`).
- Boss 5 (Gigantic Angel 2, `angel.s` in bank 250, 2026-12-24): Eggman walks on, is startled and runs to his machine; the
  intro, the fly-in, bobbing and diving, bombs held and dropped, five shots, hits, the defeat, his flight, Sonic's walk to the
  edge and the results. States, their steps and positions as the NGPC's through the intro, the fight and the defeat (the
  first fall 37 steps from a different height).
  - The camera there is asked for by the scene (`cam_follow`: `scr_x` + 1 not 0 = the screen's X this step). The arena
    keeps three background palettes, the machine takes five (`boss.py ARENA_K`; `bgc.s` leaves palettes 3-7 alone meanwhile).
  - `bo_v` bit 4 = this fight: background priority also in the HUD's lines (a bomb held behind the machine:
    a sprite request's flag bit 0 = OAM bit 7, behind colours 1-3) and no palette lent to scattered rings.
  - Palettes short of the NGPC's 16: the flames in Sonic's blue (NGPC light blue), the bomb's band grey (white); a held
    bomb passes behind the arena's red sign for a few frames.
  - Lag in a rough fight: 33 of 1600 frames (scattered rings, his five shots and a new machine map together).
- Found in the special stage with a picture comparison of two builds (2026-12-24): the V-Blank's sprite uploads could run
  while the step was writing the queue, so a half-written frame went up and stayed as garbage while shown (Sonic's ball);
  now locked (`FC_BZ`, fcb.s fc_new2). And Sonic's second colour layer, its tiles not up yet, showed his first one's in
  the wrong colours for a step (a maker number of its own now, ss2.s).

### Chaotic Space and the endings (chaos.py, src/chaos.s, src/csend.s, ending.py, movie.py, src/mov.s)
- Last Utopia won: the act results, then the scene of the breaking platform and the bad ending; with every Emerald the wall
  opens, Sonic turns Super and the docking movie leads to Chaotic Space (level 13). Both endings, the credits and the docking
  are movies computed at build time from the owner's ROM (`ending.py` runs the scenes' objects, `movie.py` packs tiles, maps
  and palettes into banks 488-511 and the free ends of others; `mov.s` in bank MOVB 248 plays them; WRAM 7 and 2 as buffers).
- The fight (`chaos.s`, bank CHAOSB 247, full): the mech is drawn into the background map as runs of cells copied over a
  mirror of the moving space (`cs_build`), its colours and the horizon's bands by line interrupts (`cs_ram`, WRAM 7).
  Identical to the NGPC's step for step (scratch csc.py: seeds, no input, scripted). What it took: the original links
  a new object right after its creator and never clears a record it uses again (`obj_newa`, start values kept), and draws
  random numbers in that order.
- Object palettes 1-3 are fixed there (`oapi.s pq_fix`: slots $81-$83), 4-7 shared as elsewhere.
- The end (`csend.s`, bank MOVB): Eggman's pod as sprites from behind the mech (the mech's cells over it get BG priority),
  the results' words as cells and their numbers as sprites, the plane as cells, its blades and the emeralds as sprites
  before / behind Sonic (two lists in WRAM 2, `ce_oam`), the fade to white, `mv_good`. Stage lengths as the NGPC's to a step
  or two. Running out of rings (death 4): step for step.
- Shared changes made for it: `pal_vbl` keeps a palette write it is too late for (it was lost); red / white / black objects
  get a slot of their own while Sonic is Super (they shared his palette); `sp_ovf` never cuts Sonic's own sprites there.
- Limit: the pod, Eggman and Sonic are over 10 sprites a line for some steps: they take turns.

### Sky Chase (tails.s; the plane through the boss compositor)
- Tails's plane is the NGPC's scroll plane 1, drawn into the background by the boss compositor (bow.s / boss.s, the
  level's whole map as its arena, the propeller as the map's frames); Tails is a sprite (TlsPln_SCInit ..).
- Speed (2026-12-13):
  - `pre_run` (the next step's player stage in spare time) now also runs in boss levels (not during the title
    card: bo_v bit 7). orig.py had seemed to show it breaking 1:1 there, but that was its sampling by frames: it
    caught the player stage half made while the coroutine was stopped. `test/osnap.py` compares the port's state
    as it is at each step's end (a `--snap` build writes it to cart RAM after the step's objects) with the
    original's: identical over 600 steps.
  - `bw_build`: its clipping and the mirror pass patched into the code once a step (bw_clq's bounds, the per-row
    bases, the strip / grid tests: SMC in WRAM 7), so the loops test no flags.
  - The step's tiles from ROM: boss.py makes every record's tile for each frame and sub-pixel offset (8 x 8) in
    record order (`tq`: one sequence per frame and offset, D_TQQ to a bank from D_TQB); `bo_pre` finds the
    step's sequence (bw_tq) and `bw_tup` sends it to the slot set by one general DMA from ROM (`bw_rdma`, bank 0).
    Only the cells merged with the arena are made in BW_BUF (marked in BW_MB, a bit per tile) and sent over them,
    one DMA per run of marked tiles. Full cells are not copied any more.
  - The upload is resumable (`bw_tup`). The ROM part runs only with its lines left (13 tiles a line, plus 2;
    `bw_tqd` once up). Then the marked tiles go up a byte of marks at a time up to line 149 (a done byte is
    cleared). Whatever is left goes in the next V-Blank. It runs after the flush in the step's V-Blank (game.s:
    `bo_tup`; the map copy waits for these tiles). It also runs in the V-Blank in the step's middle, or when a copy
    is waiting. There `rw_arm` (the row colours) runs before the flush, because lines 150-151 must stay free
    for it.
  - The map flip with a boss or the title card is the BOW code's (`boss.s bo_flip`, called by bw_vbl and card.s
    cdv; main.s vbl_isr flips only without them): it waits until the boss's tiles that copy uses are all up.
  - `wait_vbl` took a step that reached its V-Blank in line 153 for a late one (LY reads 0 there) and waited a
    whole frame more; it reads the STAT mode now.
  - Lag on the bot's 3600 frames (lag.py): 871 -> 202 frames (0 VRAM violations); osnap.py `8 600`: identical
    to the NGPC over 600 steps. The boss fights of levels 1, 3 and 5: 0 lag.
- Faults found on the way (fixed):
  - The red / yellow blocks beside the plane: the table of the arena's cells coded for each boss palette and
    class (D_GC, NP x 8 bank / address entries, inside the grid's blob) kept bank numbers relative to the boss's
    banks; `level_banks` relocated only the directory's own records. Wherever a level's boss banks do not start at
    256 (Sky Chase), merged cells took their arena pixels from other data (unused ROM: colour 3). build.py now
    relocates the table.
  - Cells merged with the arena read the strip from the grid's ROM bank (D_GR) instead of the strip's own
    (bw_stb). This made the red / yellow / cyan garbage on the plane; it came with the ROM tile sequences.
  - Row colours were left unarmed in some frames (cyan blocks): at the step's middle the upload, flip and OAM
    DMA ran past line 151 before `rw_arm`.
  - LY reads 0 during most of line 153, so a room check "LY + need < 153" passed there and the upload ran into
    lines 0-5 (wrong slots and a disturbed map copy): the checks refuse below line 144. The interrupt's upload
    (no room check then) still ran past line 153 with many merged runs (stripes in the sky after a minute): now
    resumable, above.
  - The V-Blank handler runs with the ROM bank's high bit at 0 (its tile uploads read banks below 256);
    `bo_vblk` must not restore `cur_rbh` (vbl_tail does). Doing so sent queued level tiles from banks 256 and up
    whenever pre_run's player code was interrupted: plain tiles on the clouds' edges.
  - `bw_rdma` leaves the high bit at 0, because it returns into bw_tup in the switched bank.
- Faults found later (2026-12-13, fixed):
  - `rw_arm` left the ROM bank's high bit at the boss's (1) when it ran before the flush in the step's middle, so
    the level's queued tiles (tq_go) came from banks 256 and up; it now leaves it at 0 (as bw_rdma).
  - The palette lists' line scratch (BW_LC, 6 bytes at BW_V + $28) lay over bw_rr / bw_rs0: in the Cosmic Casino
    fight the row being counted jumped between 0 and 127 (boxes, torn halves). BW_LC is now bw_cnt's scratch
    (BW_AC), not in use while the objects run.
  - Sonic's frame was not sent on late steps: the interrupt's boss upload took lines 144-150, and game_loop's
    `spr_upload` came after it at line 151+ and refused. It now runs first in the step's V-Blank work, up to line
    152 (8 tiles at most); a step whose V-Blank work starts in line 153 or later still shows the frame a step late.
  - The row colour classes (BW_RC) were kept by the screen's cell row: when the camera moved a cell row, each row
    took the classes of its neighbour until recounted (one row a step). They are kept by the level's cell row now
    (BW_RT: each screen row's slot, `boss.s bo_rt` each step; bw_nr and bo_rwb through it), and the row that comes
    into view is the next one counted.
  - Left (CC fight): rows whose classes go stale when the Eggmobile moves sideways show black boxes for some steps
    (also in the build before, fewer); its lag on a fixed-input fight (test: input by game step) 13 -> 29 frames.
- Measured costs per step left (lines): the compositor ~34, the frame wait ~17, sprites (spr_q 12, sp_ovf 9.5),
  sound ~30 (in boss levels made ahead), the rings (tails.s / the ring objects ~29), tp_chase ~15. Lag frames are
  steps where a coroutine resume, objects and the compositor's build fall together.
- The chase's end and results (2026-12-13): the plane drops Sonic on the girder, flies off (bo_off), the results
  come as the original's (checked side by side). Fixed for it:
  - The results had no pictures (Sky Chase had no end camera): results.py `BOSS_CAMS` 8 = (3744, 107), the camera
    in the port's top-down Y (the NGPC's 157 counts from the bottom), measured in both games.
  - With no pictures, `rs_pic` still queued picture 0's tiles through the pool list, which was never filled: they
    went to slot 2, the sky's tile (letters all over the sky). `rs_pre` now does nothing without pictures.
  - The spare palettes P / Q: with equal colour error the pair with fewer cells drawn wins (Sky Chase's sky
    palette as Q made 211 cells a picture, over the 170 the code takes; Gigantic Angel 1: 3943 -> 1427 cells).
- The ring count one below the original's from the start (2026-12-13): the original's object loader starts at the
  camera Game_InitObjs leaves (64) and sweeps on behind the card, so the first ring (296, 176) loads while it is
  still outside the view; the port's camera starts SC_CAM px on, where that ring is already in view: never loaded.
  card.s gc_wait1 now loads once with the camera SC_CAM px back. osnap.py `8 600`: identical.
- The hand-off from Aquatic Relix 2 (2026-12-13; boss_knuckles.c Boss3_ToSC .. Boss3_SCScroll, zone_sky_chase.c
  TailsCutscn_Main / TailsCut_Fly, player_scenes.c Plr_SC*): after the Knuckles cutscene's fade, `k3_tosc` sets
  `sc_scn` ($C6FF) and ends the act: Sky Chase loads behind black (bgc.s `lv_white`, display on) and card.s
  `sc_setup` replaces the card: camera X $40 / NGPC Y $80, no card, HUD or objects, the header's BG palettes and
  Sonic's at level 15 (cf_lvl), the music. knux.s `sc_main`: the camera a pixel right each step, the fade in from
  black (kf_in, delay 1); at its end the player's `p_scpun` (Plr_SCPunched: up from below at -$C00, $80 a step
  down, the punch script), landing on the plane at screen Y $4C (`p_scfall`: Param 9, the plane script
  PAniScr_39876C), Param 10 ends the act (the 30-step fade) and Sky Chase loads again with its card. The plane
  (tails.s `sc_pln` / `sc_fly`) is shown from the step after the punch at its screen place, through the boss
  compositor (the original keeps it hidden during the fade in too). The player and plane are at screen places in
  the original (SprFlags $18): here level places made from the step-end camera. Timing checked against the NGPC:
  punch at camera 95, landing at 132, Param 10 at 268, as the original's steps 32, 69, 205.
  - The act's fade now also darkens the boss's row colours (boss.s `rw_tri`: each component 2 x fd_lv less, as
    the palettes; `bw_arm` runs during fades too). The plane's dark reds go black before the bright cloud behind it:
    the original's subtractive fade does the same.
  - Found with it: a level loaded again found the last load's boss data in WRAM 7 (the compositor's state is not
    all set by its start) and Sky Chase hung at its first step after the scene; `lv_clr` now clears WRAM 7 from
    BW_DIR up (the sound's RAM below kept). A death in a boss level reloads it the same way.
  - Checked: the whole flow from the Knuckles fight (a test build at the arena, `--level 7 --pos 6380,700`,
    Knuckles poked to one hit): results, cutscene, the scene, Sky Chase's card, Sky Chase in play.
- Still to do: the red blocks beside the plane (cells left over from the compositor's mirror, also in the build
  before), cells whose row class is the wrong arena colour (grey / white boxes where the plane meets the cloud:
  one arena colour per boss palette per row), Balkiry / Nebula / bombs against the original.

### The pause (pause.s; pause.c)
- Levels: Option (Start) pauses while the level plays (Game_StartPlay's PauseEnable_Set until the level's state
  changes or the player dies: no card, no demo, no death, level state 0), sound $88, the game stops, the music goes
  on; Option again goes on from the same step. The NGPC shows three rows of the small font's space tile with PAUSE
  in the middle row on lines 64-87 (the port's lines; plane 2 brought in front by timer 0 at line 65, scrolled 4
  pixels left), in front of the sprites. Here the window layer on those lines, its rows 0-2 of the hidden BG map
  (the next map copy rewrites it whole before it shows), 7 tiles made at build time (build.py pause_data: the space
  and the six cells PAUSE crosses, SmallFnt_Space and Text_Pause from the owner's ROM) put into cache slots no cell
  on the screen uses (saved and put back by general DMA), BG priority over the sprites, and BG palette 7 swapped for
  the level's plane-2 palette 0 (white, grey, black) in the H-Blank before line 64 and back after line 87 (the line
  interrupt in WRAM 2 through stat_vec, HUD_TOP's sound kept). A press while a map copy is going on waits a step.
- Checked: the bar matches the original's picture; a run with four pauses and one without end identical (player
  state and pictures at four places); VRAM checker 0 (the checks of the mode and the accesses with interrupts off).
- The special stage: see "The special stage".

### Found by the single-step comparison (tabled)
- 21 object set-up routines ran their first step a step late (the original's `LD (XIZ), XWA` falls through
  into the new routine): `call obj_setprg` and on, in objs.s / boss.s (platforms, monitors' icons, badniks,
  the boss's parts).
- Not done: the original's object pool (30 records, a LIFO free list, records not cleared: a reused record
  keeps stale fractions, which a Spiny's shot shows as a sub-pixel difference); children run in the step
  that makes them (the original inserts them after their maker); (Secret Plant 2's straight Spiny shot is in
  since the objects' pass;) a flags difference in Secret Plant 2 at step 400; the death
  sequence a step early.
- Lag after these changes: period 31, level 0: 1 frame (step 224); was 0.


## Owner's list (2026-12-13)
Owner: "start from the beginning, and work up to what we have now to improve it". In this order; each item
checked off with what was done.
1. [x] The Secret Plant pipe caps "just hold you" (owner's photos: SP 1, the cap at (1547, 592)). Breaking a cap
   starts path type 2 (PathMove_InitRl): the port's `p_path` ran its set-up and returned without switching to the
   path's run state, so every step put Sonic back at the path's first point. Now set-up then `.loop` (PathMove_Exec
   from the next step), as PathMove_Init does for every type.
2. [x] Palettes changing / corrupted when moving fast. The Color has 4 sprite palettes for the objects (the NGPC 16):
   with all 4 taken, a newcomer borrows the loaded palette nearest in colour, but the borrower was not counted, so
   when the slot's owners left it went to the next new object and the borrower showed that object's colours (at
   speed objects come and go every few steps). Borrowers are now counted in the slot's count (obj2.s `pal_cnt`,
   `pal_rem`; objs.s `pal_steal` / `pal_mkf` count the references they move). New check `test/palchk.py` (every
   frame of the lag bot's minute on all 13 levels: an id changing under an object, counts against references): the
   build before had 1-3 changes on NSI 1-2, SP 2 and LU 1 and counts below the references on 11 levels; now 0 / 0.
3. [~] Bosses' graphical errors. Filmed every fight on test builds (bot, rings kept; scratch bfilm.py): what shows
   is one fault, not stale data. A cell the boss's map covers is one GBC background cell: 4 colours, the boss's 3 and
   colour 0 for whatever shows through. Where the level behind is not the arena's plain colour the boss's cell
   cannot show it: NSI's palm trunks go grey inside the Eggmobile's cells, and over Sky Chase's cloud edges a plane
   palette's one colour 0 per row is right for the sky or the cloud, not both (blue / white / grey blocks; the
   plane uses all 6 of its palettes, so no spare copies). The uncounted-row case is already handled (bow.s `.gc`
   counts a row at once). The fix (next, after items 6-7): such cells drawn as the level's own cell with the boss's
   pixels as a sprite over it (exact: sprite colour 0 is see-through): the compositor marks a cell whose arena
   pixels its palette cannot show (build-time wrong-pixel tables, `er` for every arena), leaves its map entry alone
   and lists it; its strip goes up as a sprite tile (slots set aside in boss levels, two sets), the boss palette
   as an object palette, the OAM entries placed as the boss's background (the `ha` part), shown with the flip.
   SP's platforms in Sonic's white / blue: the fight needs 7 sprite palettes (4 shared): to look at with it.
   (2026-12-14) The sprite overlay does not fit: the NSI fight already uses up to 39 of the 40 sprites, 15 on a line,
   and all 8 object palettes (scratch oamcnt.py), so its cells would flicker. Done instead, without sprites:
   - NSI's arena is now one of several colours (boss.py `DYN_ARENA` {0, 2}): each boss palette's colour 0 follows the
     arena row by row (as Cosmic Casino's), so the mountains' dark blue and the trunks' rows show their own colour
     around the Eggmobile instead of grey / blue blocks. Secret Plant stays as it was (its palettes hold the arena's
     yellow; the row colours changed nothing there).
   - Row classes went stale: `bo_rt` took the map's bottom row as D_CH (D_CH - 1 with no sub-cell offset), a row
     past the map, so the row that came into view was never counted, and a move of several rows in a step counted
     only one of them. The rows new under the map are now counted when first drawn (a move of 2 or more: their
     BW_RC slots set to $FF), the bottom row is D_CH - 1 / D_CH - 2. The NSI boss falling through the mountains
     had kept their dark blue on the ground (blocks beside it) until it moved again.
   - The error tables are scaled so that a row's sum (bw_cnt, 8-bit and saturating) cannot reach 255: rows of
     several wrong cells tied at 255 for every class took class 0.
   Left: cells where the arena under the boss has colours of its own inside a row of sky (the brown stump, the
   trunks under the flashing Eggmobile) still show the boss palette's nearest colours; Sky Chase's lag (~238
   frames in the bot's minute) as before.
4. [x] The Room menu cannot be left. Two faults: B was tested after the menu's fade-out, whose steps had cleared the
   pad's presses (so B reopened Room Select), and A on EXIT (code $FF, DoRoomJump's "end the rooms") went back to
   Room Select. scr.s `pmenu` now returns carry for B; Room Select: B or EXIT -> the title; Puzzle Room: B -> Room
   Select. Checked: title -> GO TO ROOM -> B / EXIT -> title, Puzzle Room -> B -> Room Select. (Trial / Duel Room and
   the Puzzle Room's Build / View / Initialize still come back to their menu: item 5.)
5. [ ] Every "later" / unfinished item, level by level from NSI 1: the single-step comparison's tabled items
   (object pool, SP 2's straight Spiny shot [x], the death a step early), water (SP 2, AR), the objects still to port,
   ring scatter [x], shield / invincibility visuals [x] (the shoes have none), the title's load (8 frames for 2), the card's Sonic after a
   reload, the last lag in bomb bends, the intro, saves / CONTINUE / options kept, the rooms (Trial,
   Puzzle Build / View / Initialize, Ranking), the Game Option's SPECIAL STAGE.
6. [x] A playable Super Sonic. The NGPC game has Super Sonic only in Chaotic Space (flying) and in the scene before it
   (SonicTurnSuper / Boss6_SupRise); the rules for playing as him are Sonic 2's, on this game's own pieces
   (plr.s `sup_*`, `p_sup`):
   - turning Super: all six Chaos Emeralds (this game has six: `ss_emr` bits 0-5) and 50 rings or more; in a jump
     (`sup_jf`: S2's jumping flag, set by `p_jump`, cleared when the hit box changes on landing), rising at most 4
     (S2's -$400, the jump's release cap here) or falling, the jump button pressed again; not in the demo, a death
     or from the signpost on;
   - the hold (owner, 2026-12-14: the first version, the NGPC's blue / yellow / white flicker on the spring's pose,
     looked "disastrously bad"): Sonic stops in the air, invincible, for 32 steps (about a second) of the sheet's own
     transformation (Extrachaos97, see below; frames $85-$88, `supsheet.EXTRA`): steps 0-3 hunched, 4-15 arms out (in
     Sonic's colours), 16-17 and 19 the white silhouette, 18 and 20-31 Super with arms out (`sup_seq`); the sound $AC
     and Chaotic Space's music (group $1D, song $3F; not in a boss fight, whose music is locked); an object that moves
     him meanwhile ends it;
   - Super: a steady yellow that glows paler and back every 16 steps (sets 1, 3, 4 of `SUP_PALS`: Super's $110 / $112
     and that mixed a quarter / half toward $111; `sup_glow`), not Plr_CSFrame's $110 / $111 flicker every step
     (a white Sonic every other picture); ground top speed x 5/3,
   - a ring off every 30 steps (a second, S2's 60 frames); at 0 Sonic again at once (his palettes, the level music,
     the invincibility off unless a monitor's time is left); also at the signpost / capsule (the act's music kept)
     and on a death (Death_SuperOut's palettes).
   The palettes go up in the V-Blank through the fade's hook (fd_f bit 6, bgc.s `fd_vbl`, `SUP_PALS` made at build
   time from the ROM's ids), asked for by the player's stage (`sup_pal`: SUP_PS's high nibble) and taken on by the
   step's `death_chk` (low nibble: the set shown), as the stage may run a step ahead of the picture (game.s
   `pre_run`; before, the palette changed a step before the frame). Found with the owner's video (2026-12-14):
   while Super no object was seen at all (monitors, badniks, shots: Sonic pushed invisible monitors): the palette
   write (32 bytes with a STAT check each, ~3-4 lines) pushed the object frames' uploads (ospr.s `fc_upload`) past
   their last line every step, so their queue filled and never drained. Now the write is one quick run in the
   V-Blank's first lines, and an upload may start as long as its copy ends by line 152 (by its size). Also fixed:
   the Super frames past the ROM's ($85 on) read the wrong ROM bank (build.py fixed the banks only up to $84).
   Owner (2026-12-14): "The transformation sprite is cut off." The figures are whole (every coded pixel of the sheet's
   panel is taken); the cut was the Game Boy's 10 sprites a line: the sheet's figures layer two sprites over each
   other for their colours (up to 7 a line), and the overflow rotation (objs.s `sp_ovf`) cycled Sonic's entries with
   the objects', so beside badniks on the same lines (NSI's waterfall robots) his last sprites dropped. The NGPC has
   no line limit: Sonic's entries now stay first after the HUD's and only the objects' runs rotate (0 pictures with
   a Sonic sprite past 10 on a line over 4 levels' Super runs, from 24). The turning frames also take only his facing
   (`P_SF` bit 7), not the flips the jump's rolling script left. While Super no object borrows Sonic's palettes (objs.s `pal_near2`). Found with it: the
   invincibility monitor never set the invincibility attack box (CheckInvinc does while it lasts), so badniks
   touched while invincible were not broken: fixed (plr.s `inv_box`). The HUD's life icon uses Sonic's palette 0, so
   it flickers with him (as it would on the NGPC: one palette slot).
   **His pictures (owner, 2026-12-13: "Use this.")** come from the owner's Super Sonic sprite sheet in this game's
   style, drawn by **Extrachaos97** (credit as the sheet asks), `roms/supersonic_sheet.png` (git-ignored like the ROM, read at build time; without it Super Sonic is
   Sonic's pictures in Super's colours). `tools/spa/supsheet.py`:
   - each of Sonic's frames is found on the sheet by its colours (numpy correlation; the sheet's six colours are
     exactly Super's palettes $110 / $112); the figures it lands on become that frame's Super version, in the
     frame's own place (hit boxes, offsets and animations unchanged): 80 frames;
   - by hand (`BY_HAND`, by the sheet's own panels): the top-speed run's figure-8 "loop" legs are Super's flying dash
     (owner: "Any running sprites that have the loop legs would be replaced by flying graphics"): the sheet's level
     two; push, crouch, balance, the act clear's finger; the two lying / flying frames (mirrored);
   - the dash at 45 degrees (`TURNED`): the sheet's own tilted two, a quarter turn or mirrored, the eye put where the
     level dash's is once turned around the ROM's centre. Pixel perfect is a requirement (owner): only flips and
     quarter turns, never resampling;
   - frames that are another frame turned a quarter or mirrored in the ROM take that frame's Super version (`_derive`);
   - the kicks without a sheet version: Sonic's picture in Super's colours.
   **Audit (2026-12-24, owner: "horribly glitchy looking").** The faults came from the four Super Sonic commits of
   2026-12-13/14 (this branch's own work): the dash used one figure for both of its frames, the tilted dash was placed a few
   pixels off (he jittered on slopes), push / crouch / balance were wrong or Sonic's; and cells of the level in front
   of him cut 8 x 8 holes into him (`convert.py priority`, every level, Sonic too). All fixed;
   `tools/spa/test/supchk.py` compares each picture on the screen with the sheet's figure, whole, on every level.
   Left: a few lag frames while Super at NSI 1's waterfall, AR 2 and GA 2 (4-6 in 440).
   Engine: frame ids $100 + (spr.s `spr_build`: while Super's palettes show, `SUP_PS`), their directory at $4400 of
   bank 4 and their tiles in banks 256+ after the scripts' table (`spr_th` -> MBC5_BANKH around the V-Blank DMA);
   frames up to 15 sprites (VRAM bank 1 tiles 0-31 are Sonic's). The pointer table moved to $4800 (it ran into the
   entries for frames 128-132 before). `restore_bgm` / `play_inv` moved to bank 2 for the fixed bank's room.
7. [x] Title-screen code Up x3, Down x3, Left x3, Right x3 (scr.s `t_code`, run from `scr_step1` while `tc_on` is $A5:
   the SEGA screen, the title's animation, PRESS "A" BUTTON and the menu): all six Emeralds for every game started
   until the power is off (ss_emr bit 7, given at game_start by boss.s `puz_init`) and 50 rings at each start of an act
   or life (ring.s `ring_init`; not in the demo); the ring sound when done (ID + $400: snd.s plays it outside the title's
   sound group). Owner's report "doesn't work" (2026-12-14): its progress byte lay in the screens' staging area (SCRQ,
   overwritten by every row upload) and the ring sound was not in the title's sound group, so nothing was heard; now
   `sv_code` / `tc_on` sit after hc_stub's copy (SCRW + $FE / $FF; build.py checks hc_stub's size).
8. [ ] The 1:1 audit with the NGPC (orig.py / osnap.py level by level, menus, UI, sound).
9. [ ] The later levels: bosses 4 and 5 done (Aerobase, Gigantic Angel); boss 6 (Last Utopia), Chaotic Space, the endings.

- (2026-12-23) Lost rings done (ScatterRings / LostRing: objcc.s ls_scatter, lr_init, lr_main; plr.s plr_hit_b .lose keeps
  the caller's BC / DE / WRAM bank): one ring for two lost, up to 8, shown every other step as the NGPC's. The fault that
  had them parked (Sonic's knockback changing) was a plain `call` from bank 254 to o_land in bank 8, which ran Cosmic Casino
  code; build.py `xbank_check` now stops the build at any call / jump into another ROM bank. osnap NSI 1: identical over
  400 steps with the hit in them. Their colours: the NGPC has 16 object palettes, we share 4, so the palette of owners
  who are all off the view is lent to $1B while a scattered ring or its sparkle shows (objcc.s `ln_get` / `ln_tick`,
  slot bytes' bit 6), and given back when an owner comes near or the last ring goes; test: `test/lnchk.py`.
  Left: a lag frame at some hits (NSI 1, NSI 2, Last Utopia): steps of 300-315 lines with
  18 objects and the level scrolling fast, spread over everything (do_anim 22, obj_blk 12, coll_gen 10 lines).
- (2026-12-23) The shield's and the invincibility's pictures (PowerUp_Init .. PowerUp_Star: objcc.s pw_main, made by the
  monitor, gone with the power): the shield's bubble and Sonic, or nine stars round three points of his trail and Sonic,
  shown in turn, a step each, as the NGPC's (its byte_674F, the player's +47: `P_BLK`; also his blinking for 60 steps
  after a hit's landing, which was missing). Same steps and colours as the original's. Their palette $9B: the icon of
  the item takes it over in its last 30 steps, and it can be lent as the rings' is (`ln_get`), asked for again every 8
  steps. Super Sonic shows neither. Found with it, fixed: "an owner near the view" (ln_chk, pal_steal's ps_off) took the
  camera's Y downwards where objects count upwards, so a palette could be lent away from an object on screen; and the
  local palette's constants were lost when a level came from the build's cache (NSI 1's rings on blue after 8 s).
