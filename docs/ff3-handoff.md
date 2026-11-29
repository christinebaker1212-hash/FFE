# FF3 Game Boy Color port — session handoff (2026-11-29)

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
  command a 600 s timeout). Release ROM: add `--release`, name it `build/Final Fantasy III.gbc` (owner, 2026-11-29),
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
  (M_P1 $D900 = passability). Bank 0 is full: `bank0_end` $3E7E of $3E80; free bank-0 bytes only at
  $3EF8-$3EFF and after `wk_new` in the $3F80 section (water.s). CODE11 (bank 125, menus) is nearly
  full; CODE13 (127) has room (it holds a renamed copy of the UI library: shp, nme, bst, wsel).

## Task list (current, 2026-11-29)

### Done 2026-11-29 (see docs/ff3-native.md)
- 128199d's four fixes checked; world-map passability fixed (WRAM bank 1 in load_map / main loop);
  Suspend fixed (A = $11; the point in cart RAM bank 0 $B000); file screen with dividers and per-file
  colours / gradients (owner's request); dialogue box gradient (F4). Release ROM sent:
  "build/Final Fantasy III.gbc" (owner: name every build "Final Fantasy III").
- Test tools rebuilt each session: SameBoy core from source with tools/gb/sameboy/sameboy-ffe.patch
  (RGBDS v0.9.1; a python `hexdump` stand-in; plain `make libretro`, not -j); extra local hooks used:
  SB_PCBAD (print SB_PCLOG hits only when SVBK != 1), SB_PCS=N (PC sample every N instructions).

### Open bugs / requests (owner, in priority order)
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
