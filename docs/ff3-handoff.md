# FF3 Game Boy Color port — session handoff (2026-11-28)

Paste the "Prompt" section into a new Claude Code session on this repository.

## Prompt

You are continuing the Final Fantasy III Game Boy Color native port in the FFE repository.

**Branch:** `claude/optimistic-archimedes-i1pifh` (commit and push there only; no PRs). Push with
`git push -q || (git fetch -q origin claude/optimistic-archimedes-i1pifh && git merge --no-edit -q FETCH_HEAD && git push -q)`.
Commit messages end with the attribution lines the session gives you; never put a model id in them.

**Read first:** `CLAUDE.md` (binding owner rules), `docs/ff3-native.md` (the FF3 engine's log),
`docs/gb-lessons.md`, `docs/gb-native-reuse.md`, then this file's task list.

**Owner's standing rules (verbatim where quoted):**
- "Tools only in the repo: every game byte comes from my NES ROM at build time. Never commit ROMs,
  ROM-derived data, the disassembly or build output."
- "No subagents, Task delegation or workflows: do all the work yourself in this session."
- "Don't edit FF1's or FF2's files without asking me." (`tools/gbn/` is FF1; read it, don't change it.)
- "Do not use stand-ins for anything, and send me a ROM of each build."
- Don't discuss workload or session counts. Nintendo-level polish; Lot Check met; 0 lag.
- FF3 is GBC-only, a native port: our own SM83 engine written from what the everything8215/ff3
  listing (`build/ref/ff3/ff3j.asm`, never committed) says FF3 does; FF3's rules / formulas / RNG /
  events as on the Famicom, with FF1's native build's conveniences and polish.
- Owner: "Whole project audit must be done after all tasks."

**Build / test:**
- Build: `python3 tools/gb3n/build.py build/ff3_en.nes --out build/ff3.gbc` (~2 min; give the
  command a 600 s timeout). Release ROM: add `--release`, name it `build/FF3 GBC <date><letter>.gbc`,
  and send it to the owner with SendUserFile. Test ROMs: `--map 0 --group 3 --out build/ff3w.gbc`
  (floating continent), `--group 6 --x 34 --y 38 --out build/ff3w3.gbc` (surface world);
  `--dlg T:ID` shows a dialogue on A.
- Emulator harness: SameBoy through `build/sbsh3` driven by the scratchpad's `pv/sb.py`
  (class SB: `f(n,key)`, `tap`, `shot`, `r(addr,n)`, `c('R bank addr n')` WRAM, `c('V bank addr n')`
  VRAM, `c('v')` = VRAM/OAM access violations, must stay 0). Keys a b s(select) t(start) u d l r.
  The scratchpad is not kept between sessions: rewrite the small helpers as needed. Saved states
  are invalid after every rebuild (remake them: e.g. new game → field, or a battle).
- Battle runs with WRAM bank 3 (BZ = FF3 zero page at $D000, W7 = $6000 offset for FF3 $7200-$7EFF);
  menus' canvas is WRAM 2 (MC_MAP $D000 / MC_ATTR $D400); the field's metatile tables in WRAM 1
  (M_P1 $D900 = passability). Bank 0 is full up to `bank0_end` $3E80; free bank-0 bytes only at
  $3EF4-$3EFF and after `wk_new` in the $3F80 section (water.s). CODE11 (bank 125, menus) is nearly
  full; CODE13 (127) has room (it holds a renamed copy of the UI library: shp, nme, bst, wsel).

## Task list (current, 2026-11-28)

### Just done, built, committed (128199d), NOT yet checked in the emulator — check first
- F1 Gradient flicker (e.g. Start for a preset name in name entry): `ui.s u_grbuild` copied the
  gradient's line records mid-frame with interrupts off. Now unchanged records are not copied; new
  ones are copied inside the V-Blank and LYC is re-aimed. Check: name entry Start / letters, Config
  colour changes, every menu with the gradient on.
- F2 Holding B (dash) must not eat A presses (chests, text advance): `text.s wait_keys` now jumps to
  `water.s wk_new` (any newly pressed button; a held B ignored). Check: hold B, open a chest, advance
  text with A; also shops / item / save screens that call wait_keys.
- F5 Start menu reordered: `mm.s MM_ORD` = Item, Magic, Equip, Status, Job, Order, Config, Save,
  Suspend (display row -> command id; dispatch reads `mn_cmd`). Check every command still opens the
  right screen and Save is greyed off world maps.
- F8 Order shows the row: pictures at x 8 (front) / x 16 (back), the member-pick hand follows
  (`mn_px`); Order now moves only the picture. Check the hand at the left edge and Order toggling.

### Open bugs / requests (owner, in priority order)
1. **World-map passability (owner: "the world map can be walked all over end to end", screenshot:
   standing in mountains near a cave on the world map).** Not reproduced yet: on a fresh boot of
   `ff3w3.gbc` the party is blocked correctly. Suspects: WRAM bank not 1 when `M_P1` ($D900, WRAM 1)
   is read after some screen (a menu, a battle, a cutscene, the new menu cut `u_sout`/`u_cut`, the
   battle death wipe `mw_*` using WRAM 7, the water hook `wa_vbl`), or a vehicle state (`veh_step`)
   left on. Write a walker that checks, every step, that the party never stands on a metatile whose
   property-1 bit 0 is set (from `data.Rom.world_tileset(w)['p1']` and `world_tilemap(w)`), across
   menus, battles, map changes and vehicles; then fix the cause. Main loop: `main.s` `.wpass`.
2. F4 Gradient in field message boxes (owner: "Message boxes don't have the gradient, either.
   Why?"): the dialogue box is the window layer on lines 0-47 (`WIN_ROWS` 6, `WIN_LINE` 48),
   palette 3 on normal maps (the map's window palette) / 7 on world maps; its STAT handler at
   LYC 47 turns the window off. Plan: Config's window colour for the box's fill, and when the
   gradient option is on, per-line levels of that palette's colour 2 on lines 0-47 only (restored
   at line 48), as `gr_stat` does for the menus (palettes 1-6).
3. F6 Beautify the Config menu (`cfg.s`, CODE11): layout, page tabs, values, colour preview,
   descriptions — propose and build to FF1's native Config quality.
4. F7 FF1's 1 px black outline around the members' pictures in menus where window colour /
   gradient can change (`tools/gbn/src/ul.s`, read-only reference: BG cells under each 2x3 picture
   get tiles of their own with the outline; ~16 cells a picture). Watch the menu tile pool
   (`U_T0` $48-$FF, 184 tiles in VRAM bank 1) and the cut machinery's free-slot needs.
5. F9 Menu loads too long (Equip etc.): measured member switch on Equip ≈ 28 frames (snapshot 2,
   drawing 10, cut prep 12, upload 3). Speed up the small-font renderer (`ui.s u_emit` etc.), the
   cut (`u_cut`: per-cell bank switching in `u_cfl`, `u_csame`, the old-map swap), fades.
   Idea for the cut: upload the new view's changed tiles to free slots and show the new canvas
   remapped (no old-map resend), then settle back to canonical slots.
6. F3 Whole-project audit, Nintendo-level polish — **after all the tasks above** (owner). Every
   screen and system: title, prologue, new game / names, field, dialogue, chests, shops / inns,
   menus (all), Config, saves / suspend, world maps / vehicles / water, battle (commands, targets,
   magic, items, messages, deaths, victory, run), cutscenes, Lot Check (`docs/gb-release-checks.md`).

### Done this session (2026-11-28, all in `docs/ff3-native.md`)
- Polish pass: every menu in FF1's small font on one UI library (`ui.s`); battle UI as the owner's
  mock-up (`btlvwf.s`); teach magic; Equip job filter / Optimize; Config / Extras / Bestiary.
- Owner fixes: main menu frame overflow, ally targeting direction, smooth battle steps, battle
  start / end garbage, B Dash label, fallen members (battle poses, field leader), world map garble
  after transitions (metatile queue H-Blank leftovers) and passability (bank switched under banked
  code), party behind walls / forests (BG priority), victory text flicker.
- Menus' simple actions are one-step cuts, no fades (`u_sout` / `u_cut`: shown picture kept in
  WRAM 6, changed tiles moved to free slots by DMA runs, sprites held via an OAM-DMA copy page);
  Equip left / right cycles members; Status next member as a cut; Extras / Bestiary moved to CODE13.
- World maps' moving water from FF1's logic (`tools/gb3n/water.py`, `src/water.s`, `src/wsel.s`;
  sea bands, rivers metatile 58 and FF3's tiles $26/$27, coasts and banks; banks 99-101).
- Battle: no "Defeated the enemy!" (nor its wait, `msg_skp`); monster deaths wiped to the pixel
  (`btlmsg.s mon_wipe`, FF3's diagonal at FF3's speed, edge tiles per frame in WRAM 7); battle string
  buffer 96 bytes at WRAM 3 $D180 (FF3's messages run to 51 letters: "couldn't defend" fixed).
- Release ROMs sent: "FF3 GBC polish 2026-11-28(.gbc / b)", "FF3 GBC 2026-11-28c", "...28d".

### Whole port so far (summary)
- FF1 native (`tools/gbn/`): finished, owner played it through and ran it on hardware.
- FF3 native (`tools/gb3n/`, GBC only, base from branch vibrant-davinci): field, towns, world maps,
  vehicles, events / cutscenes, NPCs, dialogue with typewriter text, chests, shops / inns, all menus
  rebuilt, saves / suspend with checks, battle engine from FF3's code (commands, magic, summons,
  AI, animations, 8x16 sprite mode), music / sound from FF3's driver at the NES rate, FF1's
  encounter transition and conveniences, Lot Check items (`docs/ff3-native.md` has the full log).
- FF2: separate session.
