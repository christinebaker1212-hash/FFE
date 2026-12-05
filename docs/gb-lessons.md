# Game Boy port lessons (FF1 → FF2 / FF3)

Findings from the FF1 port that the FF2 and FF3 ports should apply from the start instead of
rediscovering. Newest first. Each item: what went wrong (or what was slow), why, and what fixed
it in FF1 (file / routine names in this repo).

## Real-hardware findings (owner, EverDrive, 2026-11-19)

- **Garbled letters / tiles on the Color: tile DMA during drawing.** Marked BG tiles go from a
  WRAM copy to VRAM by general-purpose DMA in the vblank. The mark scan called a subroutine
  per tile (~40 cycles), so a 128-tile run spent ~40 scanlines before its DMA started; by
  then LY had wrapped and the DMA ran during drawing, where VRAM writes are dropped (every
  second row pair of a letter lost). Fix (`hdma_bg`): scan the marks a byte (8 tiles) at a
  time, clear marks a byte at a time, start a DMA only while LY is 144-151, and budget 12
  tiles per remaining line (a DMA moves 16 bytes per 32 dots: 14 a line). Check VRAM against
  the tile copy in SameBoy (`GBRUN_VRAM=1`, `SHOTS_KEEP=dir`): it must match at every
  checkpoint. A time check must reject LY < 144 as well as LY > 151.
- **Raster-split effects belong in the window layer.** FF1 builds the dialogue box in the
  other nametable and reveals it with a split growing down to scanline `$1B`; the GB keeps
  one map for both nametables, so the box was drawn over the field row by row and the map
  redrawn after (stilted, slow). Now the box's cells go to the GB window map (`dlg_cell`,
  `$5805` on/off) and the window is switched off at the (scaled) split line each frame. The
  map under the box is never touched. FF2/FF3 use the same kind of box.
- **Check that runtime work-RAM variables do not overlap.** A debug word (ISR_PC) sat inside
  the DMG re-coding masks (RM, 9 bytes): a vblank during a re-coding corrupted that tile.

- **Lock-ups from dispatch targets that testing never reached.** FF1 picks talk routines,
  tile effects, shop types, spell effects and text control codes through jump tables
  (`JMP (ind)` and push-push-RTS). The recompiler only compiled table entries that the
  coverage runs had executed: 99 of 128 map-object (talk) routines, 15 of 19 spell effects,
  15 of 16 tile effects and 4 of 11 ExRAM text control codes were missing, so the GB halted
  on the first person / spell / code nobody had used in testing. Fix: every entry of every
  static jump table is compiled and registered (`recomp.FF1.jump_tables`, `CodeMap(tables=)`;
  ExRAM RTS-dispatch targets listed by `insert.py` in `<rom>.far` as `ex:` lines).
  **FF2/FF3 with disassembly sources:** make sure every routine a table points to is
  translated and reachable, and never let an unknown target halt silently.
- **Battle music briefly sped up on damage.** The NES game itself lags (2 NES frames per
  game frame) on heavy battle frames; the GB reproduced that, then its catch-up pacing ran
  the next game frames back to back, and the music driver (called once per game frame)
  rushed. Only cycle-accurate emulators (Gambatte, SameBoy) show it; mGBA does not. Fix:
  the driver's APU writes go into a per-frame snapshot, queued at each frame wait, and at
  most one queued frame is applied per vblank (`apu.s` APQ, `apq_apply_b`). Sound now runs
  at a steady 60 Hz whatever the game-frame pacing. Use this from the start.
- **A missing `jr` in the native CHR upload** (Color, LCD on) wrote BG tiles over the sprite
  shadow and left WRAM bank 2 selected (hangs, sprite corruption). Check every bank switch
  (`$FF70`, `$4000`, `$2000`) is undone on every path; test the LCD-on paths explicitly.
- **Cart RAM**: use at most 32 KB (4 banks, as retail MBC5 games); clones / old flash carts
  may not bank more. Check at boot that the banks are separate and say so on screen.
- **LCD off is white on a real GBC.** Keep the LCD on during loads behind a black mask (window
  layer, a black palette); write VRAM only in STAT mode 0/1; let bulk fills update shadows
  and rebuild the map / attributes in one pass when the screen is shown (`maprb_b`,
  `repal_b`). Cost here: CGB loads +0.4% of play time.

## Speed

- **Raster-timing busy loops are pure waste on the GB.** FF1 waits out scanlines every frame
  a dialogue box shows (c62:D6B8, a split timed by delay calls), so towns ran up to 75%
  slower on DMG. Replace such loops by their RAM side effects only (`rt_dlgdelay`, as
  `rt_band` for the map-transition band).
- **CGB loads**: with the LCD off, don't recompute cell palettes on every nametable write or
  attribute write; mark them stale and do one pass when the LCD goes on (`repal_b`).
  Whole-nametable clears in bulk on both DMG and CGB (`ntclr_b`, `nf_whole`).
- Measure with Gambatte (`tools/gb/lagcheck.py`) on DMG *and* CGB, in battle, field, towns
  with dialogue, menus and the intro. "Walking keeps pace" on the overworld said nothing
  about towns.
- The dynamic-target lookup must not be a linear search in bank 0 (it overflowed and was
  slow): buckets by low byte in its own bank (`dyn_buckets`, DYN_BANK 61).
- **Frame wait: take the vblank count on entry**, before any spare-time work the wait does
  (DMG shading checks, tile re-coding). Taken after it, work that ran past line 144 made the
  wait sleep to the *following* vblank and lost a whole frame (the NES NMI comes during its
  wait loop). This alone halved the town-walk lag on DMG.
- **Flag liveness across unknown edges**: treating every flag as live at returns to unknown
  callers made every ADC/SBC compute V (265 + 102 helper calls). FF1 reads V in a handful of
  places; with PHP..PLP pairs (and PHP/PLA/AND/PHA/PLP masks) modelled and static-flow
  "readers" inside executed instructions ignored, V is provably dead at unknown edges and all
  of them compile to plain arithmetic (recomp.py `liveness`, prints its verdict).
- **Frame wait: check and halt with interrupts off** (`di` / check / `halt` / `ei`). A plain
  check-then-`halt` loop loses a whole frame whenever the vblank interrupt lands between the
  check and the `halt` - which happens when another interrupt (here the LCD-off frame timer,
  left running with the LCD on) wakes the wait just before the vblank. It looked like random
  frame-alignment noise ("a faster routine made lag worse"); fixing it gave CGB -2, DMG -3
  frames on the script. Use `SGBRUN_PROF_LY=1` (LY with each sample) to see such a frame.
- **Batch, don't go per cell**: DrawMapRowCol (64 tiles), the battle panel rows (25 cells)
  and the sprite conversion (64 entries) were 150-250 cycles per item through the generic
  nametable path. Batched writers (`mdf_row/col`, `nrf`, `oamconv_b`) do the shadow in runs,
  owner bits 8 at a time, VRAM two cells per STAT poll. Check preconditions exactly (an
  "own1 == 0" shortcut never held in battle: test the run's own owner bits).
- **The GB has ~59% of the NES's cycles per frame on DMG** (17,556 M-cycles vs 29,780):
  native routines must be well under the 6502 cost, and runtime overhead per frame (sprite
  conversion, OAM clear, indirect reads) is the budget everything else shares.
- Profile by cycles, not instructions (`sgbrun` SGBRUN_PROFC=1 SGBRUN_PROF2=N); profile only
  the waits that lag (SGBRUN_LAG + a list of waits); and remember a helper's [SP] is not the
  caller when it pushes first (use a PyBoy hook at its entry instead).
- **Prove every speed change on the picture**: build the old path behind a switch
  (`GB_MDF=0`) and compare SameBoy VRAM, shadows and owner bits at many points
  (scratch `vramcmp.py` approach). It caught a fast path that wrote the STAT value instead of
  the tile (the poll reuses A) - RAM checks cannot see that.

## Testing

- **Emulators**: Gambatte (libretro, `build/gbrun`) and mGBA (`build/sgbrun`, SGB) are good;
  **SameBoy** is the closest to hardware: build its libretro core (needs RGBDS:
  `git clone --branch v0.9.1 https://github.com/gbdev/rgbds`, `make rgbasm rgblink rgbfix
  rgbgfx`; SameBoy `make bootroms` first, then `make libretro`; a tiny `hexdump` stand-in if
  missing) and run it with `GBRUN_CORE=build/sameboy_libretro.so build/gbrun ...`
  (`sameboy_model` option set by gbrun; WRAM zeroed after load since SameBoy runs a boot ROM).
- RAM equivalence (`firstdiff.py`, `checkall.py`) proves logic, not the picture: compare
  GB frames with NES frames too (scratch `cmpframes.py` approach: same input, NES picture
  cropped to the camera, CGB colours equal the NES palette).
- Random play does not talk to people or cast rare spells: dispatch tables need explicit
  coverage (see above), not luck.

- RAM checks do not see the picture, and the input scripts skip the prologue with a button.
  Two picture bugs went unnoticed for days because of that (found by the release matrix,
  2026-11-21): the SGB prologue text was invisible (a DMG-only shortcut also skipped the SGB
  attribute packets), and on the CGB the prologue's second page stayed black (the vblank
  spent itself on palettes every frame of the fade, so a masked load's tile copy was always
  late and the mask never lifted). Before a release, boot each model with no input and look
  at every screen in each mode, including the ones the scripts skip.
- Run the full checkall before every commit, not a subset: six DMG menu checks differed for
  ten commits (a text-code read through the ROM read-ahead) and only the full run showed it.

## Layout / camera

- When the field camera changes, re-check every screen laid out for the old one (title menu,
  world map, FORMATION). Screens that set their own camera must restore the field camera on
  every exit path (FF1's shop returned without a screen clear: `shopw` stub).

## Release requirements (all ports)
Every port must meet the Nintendo Lot Check standards in `docs/gb-release-checks.md` before
any release (owner, 2026-11-20). Design for them from the start in FF2/FF3: keep save data
apart from working buffers (cart RAM disabled after each save access), clear memory at boot,
soft reset, LCD/VRAM/OAM timing, no debug code in release builds, and for FF3 a "Game Boy
Color only" screen on older systems.



## Native rewrite (2026-11-21)
- Test from power-on the way a player does (title, New Game, every screen in order) before
  handing over a ROM: test builds that start on the field (`--start`, `--battle`) skipped the
  party creation, where the first native ROM had wrong job pictures, misplaced names and the
  wrong default party. Compare each screen with the NES (cynes shots) for layout, colours and
  animation, not only for "it runs".
- Masked loads on the Color (native engine): with code that writes VRAM directly all over a
  load, a mode-2 STAT interrupt that spins until mode 0 makes every write safe without
  touching that code (the CPU only runs in mode 0 / V-Blank). Costs: ~half the CPU during the
  load (fine at double speed, far too slow on a DMG: a town entry took 73 frames instead of
  13, so DMG / SGB keep the LCD off); pause the guard around long RAM-only work and wait for
  mode 0 / 1 when resuming. Palette RAM ignores writes in mode 3: start the 64-byte palette
  read-back / restore early in the V-Blank (LY 144-147), not after a long V-Blank handler.
  Restore the scroll registers with the palettes, or the first frame shows the old scroll.
  Measure load times against the NES itself (cynes, frame by frame) before and after.
- Check every new screen against the NES picture (tools/gb/formations.py / battleshot.py give
  NES reference shots) on both CGB and DMG before calling it done. The fiend / Chaos battle
  shipped with swapped cell nibbles and an off-by-one attribute row because only one mode was
  looked at, and only at a glance.
- Keep the V-Blank interrupt short: VRAM uploads that wait for lines 144-151 starve if the
  handler does other work there (the music engine in V-Blank froze DMG battles). Non-VRAM work
  (music) runs from the line-64 STAT interrupt.
- Look at several frames after an input, not one: a window that "looks fine" at one frame can
  still take 40 frames to settle or never settle.
- PyBoy runs a dual-mode cart (header $80) as a Game Boy Color unless `cgb=False` is passed:
  a "DMG" check in PyBoy without it tests the CGB path.
- A "fix" isn't done until the picture that showed the bug has been looked at again: the DMG
  white boxes behind large enemies survived a first fix aimed at the wrong cause (the real one:
  a row counter overflowing at 36 tiles).

## Music: check the engine and the sound hardware separately (2026-11-22)
- **Multi-write register steps must not be split by an interrupt (2026-12-03).** A zombie-mode step down
  is $F7 then $F8 on a Color (the first write inverts the level) and up to 15 $F8 adds on a plain Game Boy;
  if the music runs with interrupts on, a line / V-Blank handler between the writes plays the wrong level
  for its whole length (FF1: 0.3 % of steps, at the quiet ends of notes). Wrap each group in di / ei.
  Find it with the watch core over $FF00-$FF7F: any other I/O write between a group's writes is a handler.
  sbsh's `--model` takes SameBoy's names ("Game Boy", "Game Boy Color"); "dmg" silently runs a Color.
- **Engine first, exactly:** run the game's own music code (6502, from the ROM) in py65 from the
  GB engine's RAM state at a frame and compare the next frames' channel RAM and register values
  (FF1: every song, fresh and after the town theme: identical). Audio comparisons cannot prove
  this: pitch detectors pick harmonics, envelopes repeat every note so alignment slips by one.
- **Measure audio robustly:** downsample very high-rate recordings first (SameBoy writes 2 MHz:
  FFT bins of 64 Hz), cut frames at each machine's own rate (NES 60.10, GB 59.73 per second),
  align by the pitch sequence, take levels from percentiles (a DC step inside a frame doubles a
  peak-to-peak value), and run parallel jobs with separate output names.
- **"Zombie mode" (NRx2 = $08 adds 1 to the playing volume) is right on hardware, SameBoy and
  Gambatte, but mGBA 0.10 ignores it in Game Boy Color mode:** every volume change inside a note
  is lost there (garbled envelopes, sustained decays). The native FF1 build tests it at boot on a
  Color (a silent note, PCM12 read before and after one $08 write: 1 -> 2 works, 1 -> 1 not,
  anything else = PCM12 unreadable, keep zombie mode) and otherwise changes volume by a restart
  with the new level (mGBA's restart keeps the duty position and timer: no pitch loss there; on
  hardware a restart reloads the timer: ~10-20 cents flat at FF1's change rate, so not used).
- The hardware ignores a zombie write until the envelope clock's first tick after a restart
  (1/64 s): a test must wait. Some Color revisions read PCM12 wrongly in double speed.
- mGBA's sound output has no high-pass filter: volume steps show as low-frequency content in
  any measurement (Game Boy mode too); compare like with like.

## Banked code: cross-bank calls and bank-switching helpers (2026-11-22)
- The assembler does not know banks: a `call` into another switchable bank assembles and then
  runs whatever that address holds in the mapped bank. Moving FF1's Options to bank 99 left
  the title calling `opt_save` from bank 2: New Game broke only after a soft reset.
  `tools/gbn/xbank.py SYM` lists every call / jp / jr into another bank; after moving code,
  the only entries left should be bank-0 code calling a bank that is mapped at that moment.
- A bank-0 routine that switches the ROM bank and does not restore it (`text_pals` used to
  select the common bank) is safe only from bank 0; called from a banked module it returns
  into the wrong bank (a white screen at boot). Keep such helpers bank-neutral (data in RAM)
  or restore the bank.
- Functions that answer with a flag need it set at every exit: a loop that falls through
  `cp N / jr c` leaves carry clear (FF1 `sv_any` said "a save exists" with none).
- Find free space by runs of $FF in the built ROM per bank, not by the last label: bank 0 had
  ~1.7 KB free after the screen framework.
- Video study for new features (docs/gb-video-improvements.md): sample every frame at 2 fps,
  then 60 fps around the moments that matter (an attack, a death, a transition), and measure
  timings in frames before writing code.

## Shared work RAM (2026-11-22)
- Reusing another module's RAM is safe only for variables that module sets before every use.
  The gradient's event lists first went into the battle's RAM; one byte there (`vw_spr`, "draw
  text as sprites") is never reset by the battle, so every battle message turned grey. List
  each region's variables and their initialisation before sharing it.
- Sum the `ds` sizes per `section wram` and check the sections for overlaps after adding
  variables: a new buffer at $CDE3 overlapped the last byte of the screen module's section (the
  name entry's letter case).
- Palette writes on the Color are ignored in mode 3: a per-line effect writes in the H-Blank of
  the line before (LYC one line early, then wait for mode 0); whole-palette fades rewrite every
  colour, so pause per-line palette effects during a fade.

## Memory corruption: find the writer, do not guess (2026-11-23)
- **A callee that uses a loop counter register as scratch turns the loop into a RAM walker.**
  `obj_anim` (the map objects' step) used B as scratch; `obj_frame` loops over the 15 slots with
  B. A finished step set B to the object's y, so the loop ran on through RAM in 16-byte
  "objects", copying bytes +2/+3 to +4/+5 and clearing +8/+9/+13 wherever byte 0 was non-zero:
  the dialogue / banner text buffer and font table ($CB00-$CCFF, broken message window and place
  name), game flags, and with y = 0 (B wraps to 255) the party records at $D100: names
  "Todd -> ToTo", "Rienne -> RiRine", weapons erased (the Warrior's record starts with class 0,
  so the loop skipped it). It depended on townspeople's timing, so scripted runs missed it for
  days while the owner saw it every session, and it looked like a shop / save / transition bug.
  Save every register a loop keeps across a call, in the callee or at the call.
- **Find the writer with a write watchpoint.** `build/sameboy_watch.so`: the SameBoy libretro core
  with a write callback (scratch SameBoy tree, libretro.c patched): `SBSH_CORE=build/
  sameboy_watch.so SB_WATCH=CC14-CC18 build/sbsh ROM` prints every write to the range with PC,
  ROM bank, SP and the stack's top return addresses. Dump the suspect RAM (sbsh `r`), diff it
  against a clean run, watch the changed bytes, map the PCs with the .sym file. The offsets of
  the damaged bytes (here: +2..+11 of 16-byte records) often name the structure doing it.
- **Variables that other screens read must not share the map's metatile queue** ($C100-$C8FF,
  unioned with battle / shop / menu RAM): walking writes queue entries over them. The battle's
  name-window flags (`ban_on`, `ban_attr`) lived there and the field's window code read them:
  sprites hidden under the window and a junk window palette in towns. List, for every shared
  region, which files read each variable (a script over the .lab and the sources does it).

## Moving code breaks fall-throughs and registers (2026-11-23, later)
- **A routine that ends by falling into the next one breaks when either moves.** `bt_lvchk` ended
  with `ret c` and fell into `bt_levelup`; moving `bt_levelup` for room made it fall into
  `bt_rf`, which returns: no level ups at all, for a whole release. End every routine with an
  explicit `jp`/`ret`; before moving code, search for labels that nothing calls (a script over
  the .sym and the sources lists them: here `bt_levelup` had no callers).
- **A call inserted at a routine's top can clobber its argument.** `call bt_ban_off` at the top
  of `bt_erase_enemy` overwrote A (the enemy's slot), so the dissolve and the erase hit other
  cells and the dead enemy came back with the next row refresh. Save the arguments first.
- **`push bc ... pop af` loses a counter:** F keeps only bits 4-7, so a count in C became 0
  (the battle reward loop). Pop into the register you pushed.
- **Records left uninitialised for unused slots** share RAM with the map queue; any loop over all
  slots must not read them. Clear unused slots where the mode starts.
- **Test like a player, from New Game, without pokes:** the owner found these by playing; the
  test builds that start in a battle or a town with a poked save page hid them (levels never
  checked past a test party's fixed level, the reward loop never compared with FF1's sums).
  `scratchpad pt/grind2.py`: New Game, the field, battles fought with Fight, rewards checked
  against FF1's sums from the ROM's enemy data, rests at the inn.

## Hardware traps found by the owner on real units (2026-11-23)
- **Never retrigger channel 3 while it plays on a DMG / Pocket:** a trigger that meets the
  channel's wave RAM read corrupts the first bytes of wave RAM, permanently, so every later
  song's wave channel sounds wrong. Change the frequency without the trigger bit while the note
  sounds; restart only a stopped channel, with the DAC off (NR30 = 0) and the wave RAM written
  again. The Color does not corrupt; SameBoy shows it in DMG mode (read $FF30-$FF3F raw).
- **WX 167 does not hide an enabled window:** with the window enabled and WX parked at 167 the
  window covered the whole frame. Keep the window off (LCDC bit 5) when nothing should show.
- **Test in SameBoy (and Gambatte), not PyBoy** (owner: PyBoy is inaccurate). `tools/gb/sameboy/
  sbsh.c` drives the SameBoy libretro core with the mgsh protocol (frames with keys, bus reads,
  PPM shots, 48 kHz WAV, save states, any model: DMG, Pocket, Color 0-E, GBA).
- **Battle black on the DMG is colour 3**, not 0: effects that blank pixels must use the blank
  tile's own value (read tile 0).
- **Uninitialised WRAM flags bite later:** a "work out silently" flag left at its power-on value
  skipped messages until the first attack set it. Clear new flags where the mode starts.
- **Reset every sound register an effect touches.** FF1's map-change wipe sound turns on square
  1's hardware sweep (NR10 = $1A); the wipe silenced the channel but left the sweep on, and the
  music engine never writes NR10, so every later square-1 note slid down in pitch: "Cornelia
  breaks every song after it" (owner, real Game Boy Color and Chromatic). Found only when the
  owner pointed at the transition sound; my earlier before/after recordings compared two broken
  runs. Now the wipe clears NR10 when it ends and the music clears it at every square-1 note.
  Check: read $FF10-$FF26 raw before and after each effect; compare against a run that never
  plays the effect, not against another run that does.

## Raster lists and guards (2026-11-23, night)
- **A line-interrupt chain loses events on adjacent lines.** Each handler waits for its line's
  H-Blank, then sets the next LYC. When it runs late, the next LYC lands on a line that has already
  begun, and that interrupt never comes: one gradient record was lost every frame (a window's top
  showed the window above's colour). After writing LYC, compare it with LY and handle a reached
  event at once, clearing the STAT request so it is not handled twice.
- **A STAT guard that holds the CPU through modes 2 / 3 halves the main code's speed.** The Color
  masked loads guard VRAM writes that way; a RAM-only computation run during a load (the gradient
  build: 15 frames) should pause the guard (`gd_off`) and resume it after (`gd_resume`).
- **Sound checks across builds or options: compare the sound registers at each V-Blank, not the
  audio samples.** A music tick on another line shifts every sample, while the registers per frame
  must match exactly (the gradient run: equal apart from a cursor beep starting a frame apart).
- **Per-line colour checks:** map each palette value written by the list to the screen colour
  seen; one value showing as two colours means a lost or late record. Take each pixel's palette
  from the attribute map (a shared window border follows its cell's palette, not the window
  drawn last) and the most common colour per line (sprites over windows).
- **Long work inside a line handler (the music) delays the next line events.** Let line events
  interrupt it (IE = STAT only, `ei`; V-Blank must wait when its handler restores a ROM bank the
  long work does not record), and never start it late in the frame: it runs into V-Blank and
  every V-Blank wait behind it (fades, uploads) misses a frame. Do not give it a record of its own
  on the line before another event: attach it to that event, after its writes.

## Timer music, KEY1, wiki data, options that change game data (2026-11-24)
- Music at the NES's rate: drive it from the timer (TAC, TMA with a fractional reload), not from
  V-Blank. A tick that falls near V-Blank must not run there (it held up the V-Blank uploads and
  showed as garbage tiles on the DMG): defer it (`mus_pend`) to a STAT event mid-frame.
- KEY1 ($FF4D) reads $FF on a DMG: test `is_cgb` before reading it (the timer ran at half rate).
- `bank_call` passes only HL (the routine) and A (the bank) and clobbers B: pass arguments in WRAM
  and save BC around it when the caller needs them. A table in another bank is read with
  `far_byte`, never by address from the code bank that happens to be mapped.
- Small fixed tables from outside sources (the wiki's Dawn of Souls MP data) go into the
  repository as tool data (owner, 2026-11-24): never make the builder download anything.
- An option that changes how game data is read (Modern MP) keeps a per-member "mode" byte in the
  save page: a file saved in one mode and loaded with the option set the other way is converted
  on first use (battle start, Magic / Status screens, Options). Options are global, files are not.
- Test scripts: the RAM-backed "in battle" test (ROM bank 6 mapped) is false during bank-switched
  animations: confirm over several checks before deciding a battle ended.

## Shared RAM, test harness traps (2026-11-24, later)
- A flag the interrupt handlers read must never live in RAM another screen reuses: the airship
  view's `ap_on` in the battle's tile stage made the per-line handler run in battles (DMG only,
  by chance of the bytes). Tables may share RAM if they are rebuilt whenever the feature starts.
- Code in a switchable bank must not call a bank-0 routine that maps another bank and leaves it
  mapped (`q_mt` maps the map's bank): the return lands in the other bank's data. Save / restore
  `rombank` in such a callee.
- Screenshot helpers named by frame number overwrite each other across runs: copy per run.
- Measure audio glitches per channel against the NES model; a square wave never overshoots both
  neighbouring samples, a click does.

## Line splits, SGB pulses, shared stages (2026-11-24, last)
- A window cut at line N must be armed at LYC = N - 1 and written in that line's H-Blank: an
  interrupt at line N's mode 2 goes through the dispatch and lands mid-line (measure a screenshot's
  line N: 144 window pixels showed). Gradient records with a cut need the same.
- SGB packets: hold every P1 pulse (reset, bits, stop) about 5 us. mGBA / SameBoy accept 2 us; a
  real SGB can drop a packet, which shows as a screen keeping the previous screen's colours.
- The Color's WRAM $D000-$DFFF is banked: a buffer there (bt_stage $DC00) moves with SVBK. Copy
  between banks through fixed RAM ($C000-$CFFF) only.
- A V-Blank uploader in the interrupt must yield to the main uploaders (bt_vbl): the plain Game Boy
  has no spare V-Blank, and a loop waiting for bt_upn never ends. Shared stages (bt_stage) need the
  same check before writing.
- Mid-turn owner reports without a reproduction: check which system (the SGB look: black windows,
  grey frames, sprite colours from the cell's palette) before chasing the Color.
- A masked load (LCD on behind black, a mode-2 interrupt holding the CPU through each line's
  mode 3) leaves the main code about a third of the plain Game Boy's time: a town's load went
  from 12 white frames to 71 black ones. The Color (double speed) can afford it; on the DMG the
  LCD-off load stays (2026-11-24), unless the load's CPU work shrinks first.

## RAM sections running into each other (2026-11-24)
- The FF1 native build's sound variables (snd.s, `section wram, $CFC0`) grew past $CFFF into FF1's
  save page at $D000: the music engine rewrote the ship's flag / position and the airship's flag
  every note. Found in the playthrough (Bikke skipped "take my ship": the ship flag was already
  set at New Game) with the SameBoy write watchpoint on $D000-$D003.
- The assembler gives no overlap error for RAM `ds` (unions are deliberate there), so a section
  can silently run into the next. `asm_sm83.PROTECT_RAM` now names ranges no lower section may
  run into (the FF1 native build protects the save page $D000-$D3FF); add any other region that
  must stay intact.
- Saves from the affected builds are mended on load / resume (extras.s `sv_fix`): ship / airship
  flags other than 0 / 1 reset.

## V-Blank copies, line 153 and the music timer (2026-11-25)
- **Test LY right before the copy, not before the work that leads to it.** The water's uploader
  tested LY, then spent a line on a mask and addresses: a copy passed at 151 began at 153 and ran
  into line 0's mode 3. Put every per-item decision in build-time lists, and test LY last.
- **Line 153 reads LY 0 on the plain Game Boy** (most of the line). A handler that defers work "from
  line 124 on" by LY alone runs it in line 153: the music timer did, for ~10 lines, in the middle of
  a V-Blank tile copy (the copy finished at line 9). Any interrupt that can land in V-Blank must
  treat LY 0-1 as V-Blank too; a copy started late in line 152 has no room for any interrupt.
- **Budget the DMG's V-Blank by measurement.** The FF1 native build's V-Blank handler runs until
  line 148, so field uploads get lines 148-153 (about three 16-byte copies). Log LY at the routine's
  entry (SameBoy core with `SB_PCLOG`, `tools/gb/sameboy/sameboy-ffe.patch`).
- **Do not copy the same tile twice**: an entry whose four corners are one tile (the river) made four
  identical copies per step.
- **Animated tiles after a load**: a load puts the tiles back at their first picture; draw them at
  the current step inside the load (LCD off / masked), not on the first field frame (FF1's palette
  cycle shows ~60 frames before the field runs).
- **Testing the VRAM/OAM checker in SameBoy:** build the libretro core from SameBoy (commit ea667ad
  tested) with `tools/gb/sameboy/sameboy-ffe.patch` applied (`git apply`), RGBDS v0.9.1 on PATH and a
  `hexdump` stand-in that prints `0x%02x, ` per byte; `build/sbsh` command `v` returns the count of
  CPU writes the hardware dropped (VRAM in mode 3, OAM in modes 2-3), stderr lists the first 40 with
  bank:PC and LY.
- **Check that the checker is loaded.** `build/sbsh` loads `build/sameboy_libretro.so` (or `SBSH_CORE`); an unpatched
  core has no `GB_vchk_n` / `GB_lchk_n` and every count reads 0 without complaint (found 2026-12-05 after the
  container was rebuilt). `nm -D` the core for `GB_lchk_n`, and run a positive control (the old recompiled
  `build/ff1_gb.gb` with `SB_LCHK=1` prints LCHK lines at once).
- Test-start builds (`--start`) have a party with 0 HP: give it stats with `--init` (character
  records at save page $100 + $40 n: HP $0A, max $0C, strength $10, damage $20, hit $21, level $26)
  before testing battles, or the game-over path resets RAM.

## Registers that are pointers, MBC writes, RAM overlaps (2026-11-25, later)
- **A stray write to $0000-$1FFF switches cart RAM off; one to $4000-$5FFF changes its bank.** The sound
  engine kept a note's volume in B while BC still had to point at the frequency shadow; the `ld [bc], a`
  that followed went to $0600-$0FFF, the MBC5's RAM enable. Cart RAM went off whenever a note started,
  so any save, load or check that took longer than a note (the suspend point's 1.4 KB sum on the title
  with its music playing) read $FF or wrote nothing, and the title never offered Continue. A write
  watch on the MBC's ranges finds it at once: `SBSH_CORE=build/sameboy_watch.so SB_WATCH=0000-1FFF`
  (and `4000-5FFF`) prints every write with value and bank:PC; a correct build shows only the save
  routines' $0A / $00. Run it after any change to code that runs in interrupts.
- **When a routine's register holds a pointer, give temporaries a register whose pair is free** (here H:
  HL was popped right after). Writing through a half-clobbered pair is silent: nothing in RAM changes.
- **The assembler does not check RAM sections against each other.** `python3 tools/gbn/rammap.py` lists
  every `ds` by address and reports overlaps; four were found after one session (a new option byte
  pushed a block onto the shop's variables, a moved buffer sat on the Suspend's and name entry's, two
  "free" bytes taken twice). Run it after adding RAM; the overlaps it still lists are the documented
  unions (read their comments).
- **Save states and cart RAM in sbsh:** paths in `S` / `L` are relative to the repository root (the
  process's cwd), not the script's. `c OFF N` reads the cartridge RAM (all banks: bank x $2000 + offset).
  Run a flow that writes cart RAM from boot in one process when in doubt.

## Assembler and comments, outline underlays (2026-11-25, last)
- **The SM83 assembler reads a double quote inside a comment as the start of a string**: a comment holding
  `"..."` fails with "unknown instruction ;". Quote the owner without double quotes in source comments.
- **Outlines for sprites with no colour to spare**: when a sprite's palette is full, draw the outline in the
  background under it (copies of the cells' tiles with the outline pixels set to a black the cells' palette has).
  Work it out from the sprite tiles in VRAM so every pose and screen is covered, rebuild only when a picture
  moves or changes, and put back only cells still showing the outline tile (the screen may have drawn there).
- **VRAM with the LCD on: hold interrupts between the mode test and the access.** An interrupt between them
  (music timer, STAT) returns into mode 3; the SameBoy checker counted the writes. `di`, test STAT, access, `ei`.


## Waits that must always end (2026-11-25, owner: a battle's results softlocked on DMG; battles slow to start)
- **Never gate an upload on a V-Blank window without a fallback.** On the plain Game Boy the battle frame got control
  back from `wait_vbl` at LY 148 almost every frame (the V-Blank handler itself takes ~4 lines), and some frames at
  152-153 or even line 0. Uploads that ran only "while LY is 144-149/151" (map rows, tiles, the fiend flash rows)
  then made no progress for as long as the frame stayed late, and every loop waiting for them (`bt_flush`, the
  results) hung; when they did progress it was a tile or two a frame (slow battle starts). Now every such upload has
  a fallback that always progresses: `vput` (one byte, written only in mode 0/1, interrupts off for the check and
  the write), `row_safe` (a map row that way), `row_put` (a row in the window with interrupts off, else row_safe).
- **The V-Blank handler keeps the VRAM bank of the code it interrupts** (Color): it saves VBK, selects bank 0 for
  its own map writes (box_vbl, q_flush), and restores it. Before, an interrupted attribute row continued in bank 0
  (tile numbers = attribute bytes) and the handler's tile rows could land in bank 1 (attribute bytes = tile
  numbers: mirrored letters, wrong palettes) - the garbled battle in the owner's photo.
- **No spin on LY with the LCD off** (LY stays 0): `vb_wait`, `pg_push` / `ngm_push` / `pal_win` check the LCD first;
  `wait_vbl` returns at once with the LCD off (no V-Blank interrupt would ever set vbl_done).
- **A wait for "a V-Blank with room" must not rely on the handler being short.** The Color's fade (`fd_vbl`) wanted
  LY 144-147 after the frame wait and simply waited again otherwise; the handler returned at 146-148, so any heavier
  frame missed it every time. Now a miss takes the next V-Blank's first line before its handler (`vb_top`: interrupts
  on up to line 143, then off until 144) and drops that one V-Blank interrupt; `pg_push` / `ngm_push` use `vb_top` too.
- **State that lives in shared RAM must be reset by every screen that reads it.** The picture outlines (ul.s) keep
  their counts in the field's metatile queue and their cells in the battle's tables; only the menus' `scr_open`
  cleared them, but the battle's `scr_show` / `scr_upd` ran the outline builder too. Entering a battle from the field,
  it worked through hundreds of garbage "pictures" a VRAM byte at a time (each access waiting for a free line in the
  Color's masked load: 1300 frames to start a battle) and stamped outline cells over the enemies (the salmon block
  with mirrored letters in the owner's Pocket photo). Fixed at the battle's own reset (`sgb_btl0`), and the builder
  now refuses out-of-range counts (`ul_chk`). Found by timing each step of the battle load with the PC-log core.
- **Waits for the V-Blank handler's own work** (the battle's top window rows, `win_up`) get a frame limit and then
  do the work themselves (`box_fb` -> `box_safe`).
- Test every battle to its end, not just its start: `scratchpad sc/bf3.py` fights each of the 128 formations with A
  until the field (PC log: `main`) or game over, and calls a run stuck when the screen does not change for 60
  presses.

## Shadows, banks and shorelines (2026-11-25)
- **Never read colours back from the screen.** The Color's palette RAM can hold a raster effect's line colour or a
  fade's half-way colour at the moment it is read. Keep the screen's colours in RAM shadows written by every scene, send
  them up at the V-Blank's start, and let fades and transitions show a scaled copy (src/pal.s).
- **A routine that maps another ROM bank must not be called straight from a banked caller.** make_oam and map_at map
  the map's bank; called from bank 99 / 111 they returned into the wrong bank (rst $38 loop, RAM overwritten with $39).
  Go through bank_call, or a bank-0 wrapper that restores the bank (refl.s rw0 / rw1).
- **Test LY with interrupts already off.** `ldh a, [rLY]` / `cp` / then `di`: an interrupt between the test and the
  `di` can run past the V-Blank, and the copy that follows lands in drawing time.
- **Water is what is drawn, not what the walking property says.** Coast metatiles are walkable but half drawn as
  sea; the reflection decides by the 8 x 8 quarter's tile (a build-time table from the map's own water tiles).
- **Keep a routine's argument registers across helpers that send SGB packets** (sgb_amb0 clobbered HL inside ap_stop:
  pc_menu then bank-called a WRAM address).

## Per-frame tile uploads on the plain Game Boy (2026-11-26)
- The overworld's V-Blank handler alone runs to about line 149 on the plain Game Boy, and the water copies take
  148-150: a main-loop copy after the frame wait has no room. Put a small per-frame upload in the handler right
  after the OAM DMA (src/refl.s rf_dma), unrolled (5 cycles a byte), and keep it double-buffered: switch the
  sprites to the new tiles only when all are up.
- Sprites built over several steps in the main loop can be caught half-made by the DMA when the loop runs into
  the next V-Blank: build them in a scratch copy and put them in the OAM copy in one short step with interrupts
  off.
- A heavy per-frame computation on the plain Game Boy shows as a step taking two frames (mcount advancing every
  other frame): measure the step's pace against the build before. Move conversions to build time (pre-shaded
  pictures, whole-quarter tables) and skip the work when its inputs have not changed.

## Line effects, idle H-Blanks and the test harness (2026-11-26, last)
- A STAT interrupt on every line costs the plain Game Boy about half of each line (dispatch, pushes, table
  reads). When the effect changes on only some lines (the airship's even tilt: about 2 in 5), list those lines
  at build time and use LY = LYC on the line before each, waiting in the handler for that line's H-Blank before
  writing: the write lands between lines, and a late interrupt only moves the change a line.
- On the plain Game Boy the overworld's V-Blank is full; small per-frame copies (water) fit in the main loop's
  idle lines instead: 2 bytes per H-Blank start with interrupts off, stopping at line 128, the rest in the
  V-Blank if the loop runs late.
- RAM used by the music engine is not in any `ds` section (NES_RAM = $DE00, the whole page): rammap.py cannot
  see it. A table placed there (the airship's old sky colours at $DEC0) is overwritten every frame.
- build/sbsh model names must be exactly "Game Boy", "Game Boy Color", "Super Game Boy"; anything else (e.g.
  "dmg") silently runs as a Color, and plain Game Boy timing checks then pass for the wrong system.
- Test the owner's own spot: a pace measured somewhere else said nothing about the frames the owner saw.
- **`bank_call` returns with B = the caller's ROM bank** (it saves the bank in B across the call). A caller
  that keeps something in B must save it itself: the dialogue printer keeps its line start in B, and the
  item-name lookup moved behind a `bank_call` (2026-11-27) put every line after an item name in a wrong
  place (chest messages: "Inswas found!!"). Fixed in `dlg_nidx` (2026-11-28).
- **The music engine's RAM page is `NES_RAM` = $DE00-$DEFF**, an `equ`, so `rammap.py` does not see it and
  lists it as free. Nothing else may live there (the shrine people's script pointer briefly did).

## Game Boy Printer, unlockables and test harness traps (2026-11-29)
- The Game Boy Printer protocol (link port, internal clock): `$88 $33`, command, compression 0, length (2), data,
  a 16-bit sum of command..data, then two `$00` sends whose answers are alive (`$81`) and the status. Init (1), data
  (4: 640 bytes = 2 tile rows of 20 tiles, up to 9 bands), an empty data packet, print (2: sheets, margins, palette,
  exposure), then status (15) polls until "printing" (bit 1) clears; bits 5-7 are errors. Print from your own cell
  map and a known font (colour indices) rather than reading VRAM back. On the Color run the link clock at single
  speed (8192 Hz) for the printer: switch speed in V-Blank (KEY1 + STOP, IE 0, P1 $30) and fix the timer reload.
- SameBoy's core has a printer (Core/printer.c, not in the libretro build by default): the patched core
  (`SB_PRINTER=out.pgm`, build/sameboy_print.so) writes what was printed. A full page takes ~18 s of emulated
  printing (one second per 8 rows), so a test must wait ~25 s before it sees "Printed."
- sbsh `C OFF HEX` writes cart RAM directly (records, a crafted save file: "FF1N", the page, its sum); mGBA's
  `--sram` in sgbrun did not reach bank 1 here: use SameBoy for cart RAM set-ups, and a scratch build to force a
  picture for mGBA's SGB border.
- A reward that unlocks on "all 128 met" must also come to players who finished before the update: the record is
  written by the next battle's marking when the bits are already complete.
- Bank 0 full: move a routine that is only ever called (not fallen into) to another bank behind an 8-byte stub;
  check every caller for B / HL (bank_call clobbers them). A full section elsewhere: move a block (a few draw
  calls) into a helper in the bank's free space, which saves bytes instead of adding them.
- A talk kind no object uses (FF1's kind 0: object 0 only) can carry a new routine without growing the table.
- Shell heredocs: an unquoted `<<EOF` turns `\\x` into `\x` before Python sees it; a replace() that silently finds
  nothing makes a test look like a game bug. Assert the replace happened.

## Build with and without the optional ROMs (2026-12-03)
- FF1's post-game reads the user's Dawn of Souls GBA ROM when it is in `roms/`; without it the builder leaves the
  shrines out and their banks (119-215) empty. Items 76-77 (the Bestiary's detail / Strategy pages) were only built
  without it: their banks (119, 121, 123) and a code section placed right after an 8-byte stub table (`bs_dtab`,
  528 bytes with the GBA ROM) collided, and the new skill rows met Dawn of Souls names (a skill listed twice, effect
  tags too long for 18 columns). Fixed: the tables in banks 216-217 / 220+, `bs_dtab` at 107:$6820, tags once per
  skill, "(Dmg)", a too-long tag on the next row. Before calling a change done, build both ways
  (`build.py` and `build.py --gba /nonexistent --out build/nogba.gb`).
