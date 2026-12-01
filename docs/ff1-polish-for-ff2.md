# FF1's polish, carried over to FF2 (and FF3) without losing the game's identity

Written 2026-12-01 for the FF2 session (`docs/ff2-native.md`). The source is FF1's change log after the native
rewrite (`docs/ff1-native.md` items 9-75, `docs/ff1-menu-audit.md`, `docs/gb-video-improvements.md`,
`docs/ff1-options-proposals.md`). Read the FF1 item named in brackets before building anything: it says what
was done, why, and which bug it hit on the way.

## The rule
FF1's tweaks fall into three kinds:
1. **Polish and hardware quality**: how a cursor sits, how a screen fades, how text types, sound faults,
   Lot Check. These are not game design, so FF2 takes them as they are.
2. **Conveniences that touch FF2's rules or systems**: these are adapted so FF2's own systems decide. FF2
   has no levels or jobs; its weapon skills, spell levels and stats grow by use; it has keywords, a shared
   bag, two hands, rows, guests, armour weight and four save files.
3. **FF1's inventions in the look and feel of battle**, and the extras: the owner chooses. FF2's standing
   order is "match FF2 exactly" for battle animations and "only FF2's original" hand / frame / portraits /
   icons. Show the owner what each would look like in FF2, and build only what they pick.

Never take away something FF2 players do on purpose. The main example: in FF2, casting Cure on a member
already at full HP is how spell levels are trained. FF1's "It wouldn't have any effect." guard must not
block FF2's spells.

Before building any item, check whether FF2 already has it (`docs/ff2-native.md` Progress). Several are
already done: gradient, Config, cursor memory, Bestiary, Arena, Sound Test, dialogue paging, Suspend.

## 1. Take as is (verify each, fix what differs)

### Hand cursor
- One rule [FF1 12]: the fingertip sits just before the text, the finger at the text's middle row. Where text
  starts at a window's first column, the hand points at the picture or second line, so it is never a lone
  fingertip at the screen edge.
- The hand is hidden while its window is still going up, while text types, and during fades [17, 32]. It
  shows only once its window is whole, including on Color gradient screens.
- A message waiting for A / B hides only the hands, not other sprites [62].
- A parked hand stays exactly where it was when a second hand appears [56]. B from a second-level choice
  goes back on the same screen, with no redraw or fade [56].
- Lists never let the hand cover icons or the first letter of the next row [41, 46].
- Holding a direction repeats. Holding A in battle selects quickly: 18 frames, then a press every 6 [30].

### Menus
- START closes the main menu as B does; the command cursor is kept between openings [50].
- HP in gold under a quarter and in red when down, on the Color; grey ink on the plain Game Boy [50].
- Items and spells that heal can be used again and again: the target window stays open [10, 13, 62]. Its
  bottom row shows the caster's "MP x/y" or "<item> xN", updated after each use. A party-wide heal shows a
  hand on every member, and the hands stay after each cast [65].
- After a use, only the target window's inside is redrawn [audit A3].
- Names too long for a row: cut with '.' before a count ("Tyrannosa. 1") [audit A4]. In lists, one
  condensed last cell keeps a long name whole [61].
- Yes / No asked in place (no fade) for small questions: drop, save, suspend, continue [60]. "No" is first
  for anything destructive.
- Values that change redraw in place without scrambling the rows below. FF2 has done this for its own
  renderer (2026-12-01).

### Text
- Typewriter text in dialogue, shop speech and descriptions [16]:
  - about 21 letters a second;
  - twice as fast with A held;
  - a soft noise click every second letter;
  - Config's Text Speed: Slow / Normal / Fast / Faster / Instant [18].
- The message box opens at once, with the cursor sound on open and on each page, and none on close
  [owner, recompiled build].
- Pages are whole sentences with balanced breaks [41]:
  - no lone last word;
  - no single-line leftover page;
  - no line ending on a new sentence's first word.
  FF2 has paging done; check the balance and orphan rules.
- Wording uses Nintendo's hardware names: "A Button", "Control Pad", "power" [50; Lot Check 4.1].
- Price questions start on the window's first row [46].

### Screens, fades, palettes
- Every menu, shop and sub-screen change fades out and in. The Color fades to black; the plain Game Boy
  fades to white (its switched-off colour) [17, 63]. The SGB keeps black.
- One palette path [55]:
  - every scene writes the 16 Color palettes into shadows;
  - the V-Blank sends what changed;
  - fades show a scaled copy and never read palette RAM back (that read is what caused blown-out borders);
  - every screen and map load writes the window palettes itself [38].
- The Color loads behind a black mask, with no white frames [7]. The plain Game Boy keeps its short
  LCD-off loads. The owner chose load length over black loads there [60].
- Color text shadow, 1 px down-right in the window colour at a quarter [57]. FF2 uses FF1's letters, so
  this fits; the frame's outer line uses the same near-black. No shadow on icons [60].
- Gradient details [23, 29, 57, 62, 63]:
  - starts 3 lines into each window's top row, so windows sharing a border don't bleed;
  - fades with the screen;
  - is rebuilt per fade step;
  - a held Config press doesn't lose steps;
  - the music never runs inside the line handler with interrupts off;
  - no frame of full-colour gradient under black palettes before a fade-in;
  - each save file keeps its own window colour and gradient, and the file screen shows each file in its
    own colours.
- LCD colour modes on the Color: Default / GBC Corrected / GBA Corrected [31, 38], applied wherever a
  screen's colours are written. FF1 checked every screen against the computed correction pixel by pixel.
- "Return to Default" on the Window page [58].

### Field
- People face the party while talked to, and keep facing it until the talk ends [32]. First check what FF2
  itself does in the disassembly, and keep FF2's behaviour if it differs.
- Place-name banner on entering a new place: three rows, 150 frames, cut in H-Blank. Play time on the main
  menu, kept in unused save-page bytes [22, 32].
- Dash on B: 2 px a frame. The encounter count stays per step, so encounters come as often per tile [18].
- New rows and columns drawn a whole step ahead, queued over the step, so no stale rows show while running
  [61].
- Doors drawn open whenever the party is inside a room. Teleports into a room show it from the start. The
  right door closes after stairs [24, 42, 58].
- Parked vehicles, bridges and canals anchored to the map within a step (subtract the in-step scroll) [30].
  Walking into a ship or canoe, and sinking into the airship, with the song changing when the step ends
  [61].
- On the plain Game Boy, hide the dialogue box and banner window with WX = 167 rather than clearing LCDC
  bit 5 mid-frame. Clearing it shifted every line below by one pixel [46].

### Sound
- The music timer at the NES's 60.0988 Hz [30]. Ticks that land in lines 124-153 or 0-1 are held to line
  64, so V-Blank uploads are never late [43].
- Volume steps [31, 37]:
  - on the Color, two zombie-mode writes ($F7, $F8), with a boot test that falls back to restarts where
    zombie mode is ignored (mGBA) [19];
  - on the plain Game Boy, steps down by $08 writes only (the real-hardware rule).
- The triangle on the wave channel [24, 25]:
  - never retrigger channel 3 while it plays on a plain Game Boy, because that corrupts wave RAM for good;
  - legato there; a restart only with the DAC off and the wave RAM rewritten.
- Clear square 1's sweep (NR10) after any sound effect that uses it, and at each music note [25]. A
  leftover sweep bent every later song.
- The map song is not restarted after dialogue or menus; it restarts only after another song played [20].
  Check what FF2's driver does on its own.
- A sound effect started during a masked Color load still finishes [32].
- Check song by song against the NSF (`tools/gbn/sndref.py` method), on both systems [8, 19, 31].

### Saves and robustness
- A damaged-save screen, and silent mending of impossible records on load (ailment bytes out of range, HP
  over max, "Dead" with HP left) [68]. Write FF2's rules for what is impossible.
- Soft reset from every frame wait, fades included; the buttons let go before the restart; opposite
  directions filtered [50].
- Strict SameBoy checker (`SB_LCHK=1`) and the VRAM / OAM checker at 0 on DMG, CGB and SGB, plus random
  play [50, 55].

## 2. Adapt to FF2's systems
- **Full-HP guard** [21]: for items only, if FF2 itself refuses or the owner wants it; FF2 lets Potions be
  wasted. Never for spells: casting Cure at full HP trains its level. The FF3 session made the same call
  for FF3's cure items.
- **Shop preview** [14, 61]:
  - after the price, a party window with each member's value now and with the item, green better and red
    worse on the Color;
  - for FF2, show Attack for weapons; for armour show Defense and Evasion or Magic Defense, since weight
    lowers them;
  - FF2 has no jobs, so "Can't use" applies only where FF2's rules (bows, two hands) say so;
  - then "Equip it now?", using FF2's slots and two hands;
  - then "Would you like me to buy the old one from you?" (half price), only if FF2's shops buy at half.
    Check 0F's shop code.
- **Item shop quantity** [14]: up / down 1, left / right 10, capped by gil and the bag. FF2's bag holds 32
  ids; respect its own count limit.
- **Sell** [14]: one scrolling list. FF2 has a shared bag, so there are no per-member packs (FF1's Packs and
  Sell-by-pack do not apply).
- **Magic shops**: the tome's description shows the moment the hand moves [47]. The per-member status is
  OK / Known / Full by FF2's 16-spell limit.
- **Optimize** [22]: only if it can follow FF2's weight / evasion trade-off. Otherwise leave it out, or ask
  the owner.
- **Select on the map** shows another member [58]: FF2 shows its leader, and its guests are part of the
  story. Ask the owner whether FF2 wants this at all.
- **Name entry preset on START** [45]: FF2's own default names (Firion, Maria, Guy, Leon) for the slot,
  not random lists.
- **Results window** [18]: one window instead of a run of messages. FF2's growth messages (weapon-skill,
  spell and stat changes) are its identity, so the window must show all of them, with pages if needed.
- **Remembered command / target** [18] and **Auto Retarget** [30]: FF2's commands include the hands and
  Gear. Remember per member, and fall back to FF2's own retarget rule if it has one.
- **Battle Speed** = FF2's message speed ($601F); FF2 has done this.
- **Secret codes** [37, 45]: FF2 has no EXP or levels. If the owner wants codes, multipliers would apply to
  gil and skill / spell / stat growth. Ask first.
- **Bestiary rewards** [73]: certificate (Game Boy Printer), gold windows, title mark, SGB border, Boss Rush
  (the Emperor and FF2's bosses), an FF2 item as the ring. Build these only if the owner wants them for FF2.

## 2b. Battle, in detail
FF1's battle polish comes as a set. Groups B1 and B2 are rules about order, windows and timing, and they
fit any battle, FF2's included. Group B3 changes how a battle looks and reads, so it is the owner's
choice (section 3). The "numbers" items depend on each other: popping numbers are what let the message
window stay quiet, so offer them to the owner together.

### B1. Take as is: order, windows and timing
- **Work the result out before animating** [24]:
  - run the action's rules silently with the RNG saved and restored, then again for real;
  - labels can then show early, and the animation always matches the outcome;
  - FF2's random-number order must come out exactly as FF2's, so check it with the RNG tests.
- **Effects, then numbers, then deaths** [31]:
  - an enemy's death waits for its number's pop;
  - the top window closes before an effect drawn under it;
  - a spell's number and flinch go to the spell's own target, never the last target hit. FF1 had this
    bug: `bt_effect` never set the target.
- **Top window, for the name being used** [26, 61]:
  - while a spell, enemy ability or item spell is cast;
  - while a target is chosen, it shows that target's name, and moves to the bottom when the target stands
    under it [27, 32];
  - an enemy's spell or ability name stays up for at least a second, whatever the battle speed;
  - it closes in V-Blank, so no sliver of its border stays [39].
- **Names window** [22, 39]:
  - each kind's count after its name;
  - never shown empty: draw the names first, then show the window;
  - shown while an enemy target is chosen (a binding owner rule for all ports);
  - SELECT hides or shows the target-name window [27].
- **Windows change in place** [39, 42, 66]:
  - a closing message is blanked before other text reuses its tiles;
  - a results page is shown empty before its text is written;
  - rows are mapped only once their letters are uploaded;
  - FF2 has done "no empty windows between messages" (2026-12-01).
- **Party lines** [26, 58]:
  - yellow under a quarter of HP and red when down, on the Color (grey ink on the plain Game Boy);
  - every ailment named, worst first by FF2's own priority (0B/92B8);
  - pre-battle ailments turned into battle bits before anything is drawn [42].
- **Battle Speed** sets the hold time of a message, with numbers and labels held together. FF1's table is
  52 44 36 30 24 16 8 1 frames, against 120 on the NES [24]. Use FF2's message speed values.
- **Holding A** selects quickly: 18 frames, then a press every 6 [30].
- **Clear every per-battle counter at a battle's start** [21, 24]. Leftovers made FF1 write past OAM and
  run garbage commands.
- **Guard name and message lookups**: no window for an out-of-range slot, id or message number [63].

### B2. Adapt to FF2: conveniences
- **Remembered command and target per member**, with Config's Cursor Remember / Reset [18, 22]. FF2's
  commands include the two hands and Gear; a target that is gone falls back to the first living enemy.
- **Free targeting by direction** [12]: the nearest living enemy that way, wrapping round. FF2's "all
  targets" choice stays as FF2 has it.
- **Auto Retarget**, off by default [30]: an attack on an enemy already gone goes to the first living one.
  With it off, FF2's own rule applies. Check whether FF2 retargets anyway (FF1 says "Had no effect").
- **One results window** [18, 46]:
  - gil, items, then FF2's growth: weapon skills, spell levels, HP / MP, stats up and down;
  - pages, every line FF2 would print, nothing dropped;
  - the stats that rose take a row of their own if needed.
- **Healing an already-full target**: in battle, only if FF2 itself refuses it. FF2 lets you cast healing
  on full targets to train the spell.

### B3. Ask the owner (FF1's inventions; show each in FF2's battle first)
- **Popping numbers** [21, 26, 31]:
  - damage numbers and "MISS!" pop up over the target (rise, drop back, hop once, rest), as in FF3;
  - our own bold 6 x 6 glyphs with a 1-px outline, as sprites;
  - healing numbers in green, with no flinch.
  FF2's order is "only FF2's original graphics" for icons and cursors, but it did approve our own
  letters, bars and digits on its menus (2026-11-30). Ask whether battle numbers count as letters.
- **Labels with the numbers**:
  - a gold "CRITICAL!" shows with the number, a line clear of whatever it would cover [42, 45];
  - "n HIT(S)" over the attacker after the swings [22, 26];
  - FF2's message already reads "x hits": the label would replace that line, not repeat it.
- **Quiet message window** [26]: no window for plain hits, damage, misses, kills or healing (the numbers
  show them). It stays for ailments, criticals, ineffective, running away, victory and growth. This only
  makes sense together with popping numbers.
- **Weapon and swing rules** [24, 26, 28, 29]:
  - one swing per hit (at least 1, at most 8), each hit's burst on the target, 3 frames a burst (3 small /
    4 large / 8 boss);
  - the weapon shown in every swing and put away after the swings, so it never covers the hit count;
  - FF2 already has its own swings, weapon graphics and burst types from 0B/B469 / B4B5. Ask whether the
    hit count should drive the number of swings, or FF2's own animation stays as it is.
- **Movement** [22, 24]:
  - members dart forward 4 px a frame for 2 frames to act and dart back after;
  - members flinch when hit: knocked back 8 px, sliding back while the number shows;
  - FF2 has its own shove for criticals. Ask before replacing or adding to it.
- **Enemies flash as they act** [22]: a silhouette for 4 frames a phase.
- **The remake's attack timing** [24]: dart 2, stand 6, weapon raised 4, swing, the number held 52 frames
  at speed 1, dart back 2.
- **Deaths** [24, 31, 58]: FF1 dropped its sliding strips for vanishing in place and made a boss's defeat
  about 3.3 times as long. FF2 has FF2's own curtain and boss fades (exact, 2026-11-30). Keep FF2's
  unless the owner says otherwise.
- **The party walks in and runs off** [23, 24]: walking in from the right, turning and running off when
  escaping. FF2 has its own.
- **Boss target hand** at the picture's left edge in its middle rows, worked out from the picture [58,
  60]. This one is probably just polish; check that it fits FF2's bosses.

## 3. Ask the owner (FF1's inventions; FF2's "match FF2 exactly" may say no)
Show a mock-up or a short capture in FF2's battle before building any of these:
- Everything in 2b group B3.
- Ailment bubbles [42]: FF2 has its own (0B/92E5). Keep FF2's.
- Raster spell ripples on the target [32]. FF2 has its own spell animations.
- The party walking in, and the encounter swirl / white transition [23, 34]. Use FF2's own transition
  unless the owner asks.
- Water animation and reflections [33-35, 59, 62, 65] (FF1 kept reflections in towns only); the airship's
  slanted view was removed in FF1 [64].
- Picture outlines [48, 49]: FF2's menus use BG portraits, so this probably does not apply.
- FF1-only, leave out: Classic / Modern style, Modern MP, job picker, Packs, Formation, Twelve Sages,
  15-puzzle, the post-game shrines.

## 4. FF1 bugs to search for in FF2's code
Each of these happened in FF1's native code, which FF2 reuses or copies (`docs/gb-lessons.md` has the
details):
- **A register pair used as a pointer** while its high byte holds a value. FF1's music wrote through BC
  into $0000-$1FFF and switched cart RAM off at every note [45]. Run a SameBoy write watch on $0000-$7FFF.
- **A routine that waits a frame clobbering its caller's HL / BC**: the battle "o&" window [66], the
  object loop running through RAM [27], ap_stop crashing the SGB shop [55]. Look at every call that can
  wait.
- **RAM overlaps**: sound variables into the save page [36]; two features sharing a byte [45]. FF2 has
  `rammap.py`; keep it at 0 and guard the save page.
- **Uploads that only run inside a V-Blank window the plain Game Boy never reaches** [54]: every wait must
  end. Fall back to mode 0 / 1 writes; the frame wait returns at once with the LCD off.
- **The V-Blank handler changing VRAM bank (Color) under the interrupted code** [54].
- **Counters cleared at battle start** [21, 24]: leftover bytes made the damage-number routine write past
  OAM, and the command slots ran garbage.
- **Builders that run on screens they were not meant for** (FF1's outline builder in battle: 1305 frames to
  start) [54]: guard counts, reset state per scene.
- **Data placed over other data** [64]: build.py place() must refuse overlaps (FF2 does).
- **SGB packets**: about 5 µs pulses. 2 µs dropped packets on a real SGB [32].

## How to work
- One owner-visible change at a time, checked in SameBoy on Color, the plain Game Boy and the SGB (strict
  checker 0), then record it in `docs/ff2-native.md` with what it means for FF2.
- For section 3, ask with mock-ups and wait. For section 2, say in the log which FF2 rule decided the
  adaptation.
