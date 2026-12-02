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
  (M_P1 $D900 = passability). Bank 0: `bank0_end` $3DA5 (release) of $3E80 since the battle stubs became
  `rst $30` (2026-11-29). CODE11 (bank 125, menus) and CODE3 (110, battle UI) are full; CODE4 (111) has
  ~3 KB, CODE10 (124) and CODE13 (127) have room.

## 2026-11-30 (see docs/ff3-native.md, last entry)
- Menus double-buffered (uflush.s), text renderer uts.s, idle fill of the hidden bank; shop hands; HP/MP
  shadow in messages; Ur dancer jump and music resume; monster crumble at FF3's sweep speed.
- Open: menu loads are one clean step but not instant (Config page 8 frames, shop Buy 9): next steps are
  overlapping the hidden-bank uploads with text drawing, fewer canvas passes (uf_norm / uf_rows / uf_snap),
  and screens that redraw unchanged rows. Owner to decide: inn doorway walk-behind and the piano's front tile
  (both as FF3's data).
- Test builds: `--map 9 --group 0 --x 28 --y 5` (Ur pub: dancer, piano), `--map 41 ... --x 7 --y 6` (inn +
  shop; scratch shop3.py rrrruu walks to the item shop), `--dlg 0:227` (a message with HP / MP).

## Task list (current, 2026-11-29)

### Done 2026-12-01, Strategy pages (see docs/ff3-native.md, "Bestiary Strategy pages")
- 193 translated notes (`tools/gb3n/strategy_en.py`: page, monster id, text, Note:, claims); `tools/gb3n/strategy.py`
  checks the claims and {Names} against the ROM, lays out and pages the text (banks 130-134); `bst.s st_page`.
  Scratchpad tests: `pv/strat.py` (boot -> title -> Extras -> Bestiary, bs_cur poked), `pv/stall.py` (every page,
  strict checker on). The source pages are kept in the scratchpad (`cour/`, `cour.json`), never committed.
- Open from the polish list (LCD colour modes dropped: owner, 2026-12-02): the results-window / Auto Retarget note, B3 mock-ups (wait for the
  owner), Status garble (#73, not reproduced).

### Done 2026-12-01, last+ (see docs/ff3-native.md, "toward first-party quality", all its items)
- Also: Equip list corner garbage (a V-Blank send running into drawing: uf_totc counts each DMA's set-up), Potion at
  full HP kept, inn "cost  40", Job picture, resume question in the menus' style, battle lists hide only the members
  under them, Order's stray mark (outline cell bank), map loads behind black (battle end 18 -> 10), world close 6 -> 3.
  Scratch checks to keep using: dmachk (GDMA may not pass line 153), chkbuf (fixed tiles in bank 1), the states are
  per build (regenerate with tourall.sh; a state saved inside a code bank that changed runs garbage).

### Done 2026-12-01, last (see docs/ff3-native.md, "toward first-party quality")
- Title file screen's bottom row (split row send), Bestiary list garbage after a page, Save on the background fade,
  place names in untitled maps. Black frames: field -> menu 5 (kept 2), close 2 (world 6), Item / Magic 1, Equip /
  Config 2, Status 3, Save 2-3. Next: the main menu's first draw (text ~4 frames, outlines ~2), world close (vehicle
  tiles: 264 blocks), Status; the title / Extras / Bestiary still fade out before drawing.

### Done 2026-12-01, later (see docs/ff3-native.md, "bugs the owner pointed out")
- Menu reopened soon after closing showed field tiles in its names (H-Blank run length overflow; tiles unchanged in
  U_BUF not resent after the field overwrote VRAM); member-choice hand on screen with the command hand parked.
  Black frames: field -> menu 5 (kept 2), close 2, Item / Magic 1, Equip / Config 2, Status 3, backs 2, world close 6.
  Next: world-map close (vehicle tiles), field -> menu's draw, Save (9) / Bestiary / title on the blocking fade.

### Done 2026-12-01 (see docs/ff3-native.md, "black frames down again")
- H-Blank DMA for menu tiles / rows / pictures where unseen, the fade-in's first step sent with the view, fades on
  the whole colour, no wait at close. Black frames: field -> menu 4 (kept menu 2), menu -> field 3, Item / Magic 1,
  Equip / Config 2, Status 3, backs 2, inn 4. Next: the main menu's first draw, Status, shops, Save / Bestiary / title.

### Done 2026-11-30 (see docs/ff3-native.md, "shorter opens and closes")
- Menu transitions: the main menu kept across sub-screens, the field's fade / reload in the background both ways,
  shops / inn open and close in the background, the field's sprites fade in with the map, fades in step. Fully
  black frames: field -> menu 7 (was 10), menu -> field 5 (was 10), Item / Magic 2, shop exit 6 (was ~11). Next:
  the main menu's first draw and sends (field -> menu), Status / Config (5), then Save / Bestiary / title onto
  the background fades.

### Done 2026-11-29 (see docs/ff3-native.md)
- 128199d's four fixes checked; world-map passability fixed (WRAM bank 1 in load_map / main loop);
  Suspend fixed (A = $11; the point in cart RAM bank 0 $B000); file screen with dividers and per-file
  colours / gradients (owner's request); dialogue box gradient (F4). Release ROM sent:
  "build/Final Fantasy III.gbc" (owner: name every build "Final Fantasy III").
- Test tools rebuilt each session: SameBoy core from source with tools/gb/sameboy/sameboy-ffe.patch
  (RGBDS v0.9.1; a python `hexdump` stand-in; plain `make libretro`, not -j); extra local hooks used:
  SB_PCBAD (print SB_PCLOG hits only when SVBK != 1), SB_PCS=N (PC sample every N instructions).

### Open bugs / requests (owner, in priority order)
- Done 2026-11-29: F6 Config, F7 picture outlines, F9 menu speed (see docs/ff3-native.md), the title /
  new game in the default window colour (owner).
6. F3 Whole-project audit, Nintendo-level polish: **done 2026-11-29** (docs/ff3-native.md "Audit"):
   Lot Check passes on the release ROM (lotcheck.py 13/13, mGBA counters 0, SameBoy VRAM checker 0
   over every system incl. the three cutscenes); fixed: WRAM 2-7 cleared at boot, cutscene greyscale,
   the ending's VRAM writes in drawing time, credits centring, suspend sum, Damaged files.
   Next: the owner's play-test of the release ROM. Done after the audit: How many? for selling too; the
   first battle's hang and the menu gradient flicker (owner's report; docs/ff3-native.md).
7. Owner's list of 2026-11-29 (docs/ff3-native.md): done: world-map passability (veh_ship), name-entry
   outline, no B Dash in cutscenes, new-game gradient, Config speed / gauges / warble, Order as one cut, no
   fade backing out, letter shadow in the dialogue box, monsters crumbling pixel by pixel (btlwipe.s).
   Sound Test song names from Zophar's Domain: done (all 65 songs; docs/ff3-native.md).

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
