# FF1's polish, carried over to FF3 without losing the game's identity

Written 2026-12-01 for the FF3 session (`docs/ff3-native.md`, same branch). The source is FF1's change log
after the native rewrite (`docs/ff1-native.md` items 9-75, `docs/ff1-menu-audit.md`,
`docs/gb-video-improvements.md`, `docs/ff1-options-proposals.md`). FF1 item numbers are in brackets; read the
item before building, because it says what was done, why, and which bug it hit. The FF2 version of this list
is `docs/ff1-polish-for-ff2.md`. This one is the same list cut for FF3.

## The rule
- **Take as is**: polish and hardware quality (cursor, fades, text, sound faults, Lot Check).
- **Adapt to FF3's systems**:
  - jobs, job levels and Capacity;
  - per-level spell charges, which FF3 calls MP;
  - summons with two results (Evoker / Sage);
  - Mini / Toad;
  - the shared bag and the Fat Chocobo;
  - two hands;
  - rows;
  - guests;
  - FF3's own popping damage numbers and hit counts;
  - three save files.
- **Ask the owner**: FF1's inventions, and options such as DS MP.

FF3 is Color only, so FF1's plain Game Boy and Super Game Boy items do not apply, except the Lot Check
screen for older systems, which FF3 already has.

FF3's session already carries a lot of FF1's work (see `docs/ff3-native.md` 2026-11-28 to 12-01): the hand
rule, fades, the gradient and Config, letter shadow, picture outlines, Bestiary / Sound Test, preset names,
water, Suspend, How many?, the full-HP Potion guard, per-file colours, damage digits, members stepping
forward. **Check off what is there first; only verify it against the FF1 item.**

## 1. Take as is (verify; build what is missing)
### Hand cursor
- The fingertip sits just before the text, the finger at its middle row. At a window's first column the
  hand points at the picture or second line [12].
- The hand is hidden while its window goes up, while text types, and during fades. It shows only once its
  window is whole [17, 32].
- A message waiting for A / B hides only the hands [62].
- A parked hand stays put when a second hand appears; B from a second-level choice goes back with no fade
  [56].
- Holding a direction repeats; holding A in battle selects quickly (18 frames, then every 6) [30].

### Menus
- START closes the main menu; the command cursor is kept; HP gold under a quarter, red when down [50].
- Items and spells that heal are used again and again with the target window open [10, 13, 62]:
  - its bottom row shows the caster's "MP x/y" for the spell's level, or "<item> xN";
  - party-wide heals show a hand on every member, and the hands stay after each cast [65];
  - after a use only the window's inside is redrawn [audit A3].
- "It wouldn't have any effect." with the error sound, and nothing spent, for healing at full HP [21].
  FF3 spells don't grow by use, so it fits spells as well as items.
- Long names: cut with '.' before a count; one condensed last cell in lists [audit A4, 61].
- Yes / No asked in place; No first for anything destructive [60].

### Text
- Typewriter text in dialogue, shop speech and descriptions [16]:
  - about 21 letters a second, twice as fast with A held;
  - a soft click every second letter;
  - Config's Text Speed: Slow / Normal / Fast / Faster / Instant [18].
- The message box opens at once, with the cursor sound on open and on each page, none on close.
- Pages are whole sentences with balanced breaks: no lone last word, no one-line leftover page [41].
- Hardware names: "A Button", "Control Pad", "Game Pak", "power" [50].
- Price questions start on the window's first row [46].

### Screens and palettes
- One palette path: the shadows written by every scene, the V-Blank sending what changed, fades never
  reading palette RAM back [55]. Every screen and map load writes the window palettes itself [38].
- Text shadow with the windows' colour 0 at a quarter of the window colour; no shadow on icons [57, 60].
- LCD colour modes Default / GBC / GBA Corrected, checked pixel by pixel against the computed correction
  [31, 38]. Return to Default [58].
- Gradient details: starts 3 lines into each window's top row; fades with the screen; no frame of
  full-colour gradient under black palettes; each save file keeps its own colour and gradient [23, 29, 57,
  62, 63].

### Field
- People face the party while talked to [32]. Check FF3's own rule first; keep FF3's if it differs.
- Place-name banner on entering a new place (150 frames, cut in H-Blank); play time on the main menu, in
  unused save bytes [22].
- Dash on B: the encounter count stays per step [18].
- Rows and columns drawn a step ahead [61]; doors open while inside a room; rooms shown on teleport arrival
  [24, 42, 58].
- Vehicles anchored to the map within a step [30]. Walking into the ship and sinking into the airship
  before take-off, the song changing when the step ends [61]; FF3 has several airships, the Nautilus and
  chocobos to apply this to.
- Town water and reflections in towns only, cut pixel by pixel and mirrored with the sprite [59, 62, 65].
  The owner's choice for FF3 (see section 3).

### Sound
- The music timer at the NES's 60.0988 Hz. Ticks held off V-Blank-heavy lines [30, 43].
- Color volume steps:
  - two zombie-mode writes ($F7, $F8), with a boot test and restarts where zombie mode is ignored (mGBA)
    [19, 31];
  - no clicks: register writes 3 cycles apart, $4015 off as volume 0 with the DAC on.
- Clear NR10 after any effect that sweeps square 1, and at each music note [25].
- The map song is not restarted after dialogue or menus [20] (check FF3's driver).
- A sound effect started during a load still finishes [32].
- Songs checked against the NSF [8, 19, 31].

### Saves and robustness
- Damaged-save screen and silent mending of impossible records on load [68], with FF3's rules for what is
  impossible (job ids, job levels, statuses, HP / MP over max).
- Soft reset from every frame wait, fades included; buttons let go before the restart; opposite directions
  filtered [50].
- Strict SameBoy checker and the VRAM / OAM checker at 0 [50, 55].

## 2. Adapt to FF3's systems
- **Shops** [14, 61]:
  - after the price, a party window with each member's Attack (weapons) or Defense (armour) now and with
    the item, green better / red worse;
  - "Can't use" by FF3's job rules;
  - then "Equip it now?" (FF3's slots and hands);
  - then "Would you like me to buy the old one from you?" at FF3's sale price.
  - Magic shops: the spell's description at once when the hand moves [47]; per member OK / Known / Can't
    learn by job and FF3's slot rules.
  - How many? and Sell are already done.
- **Job screen**: like FF1's job picker [53]: pictures, the job's name in gold, its stats and magic
  levels, the Capacity cost. FF3's J1 layout is already approved; only add what fits.
- **Results window** [18, 46]: one window with EXP, gil, Capacity, items, then the level and job-level ups
  with what rose, every line FF3 would give.
- **Remembered command / target per member** (done as Config's Cursor), **Auto Retarget** off by default
  [30] (check FF3's own retarget rule first), **free targeting by direction** [12].
- **Select on the map** shows the next standing member (done: B + Select).
- **Secret codes** [37, 45], if the owner wants them: multipliers for EXP, gil and Capacity; No Encounters;
  Save anywhere.
- **Bestiary rewards** [73], if the owner wants them for FF3:
  - certificate on the Game Boy Printer (works on a Color);
  - gold windows;
  - title mark;
  - Arena with any save file's party;
  - Boss Rush with FF3's bosses;
  - a reward item.

### DS MP (an option, off by default; owner's request 2026-12-01)
FF1's Modern MP [30, 31, 58] has an FF3 counterpart: the **3D remake's (DS / Steam) MP**.
- **How it differs from the NES:** it is still eight separate pools, one per spell level, and a spell spends
  1 from its own level. The pools are much larger: the NES caps each at 9, while the remake's grow with
  character level per job up to 99. For example, a Red Mage's level-1 pool is 4 at level 1, 8 at 10 and 49
  at 99; a White / Black Mage at 99 has 99 / 47 / 29 / 32 / 18 / 16 / 10 / 0.
- **Data:**
  - Source: the Steam guide "Final Fantasy III Jobs' Stats Guide"
    (steamcommunity.com/sharedfiles/filedetails/?id=264576217). It has tables for Red Mage, White Mage,
    Black Mage, Scholar, Evoker, Summoner, Magus, Sage and Devout at levels 1, 10, 20, ..., 90, 99.
  - Gaps: no MP tables for the Freelancer, Onion Knight or Knight (the guide's changelog says Devout / Black
    Belt tables were added later), and only every tenth level. Fill between rows by linear interpolation,
    unless a better source (the remake's own tables) turns up; ask the owner.
  - Keep the numbers in the repository as FF1 does (`tools/gbn/modern_mp.py`: taken once from a public
    page, no downloads when building), e.g. `tools/gb3n/ds_mp.py`, with the source named.
- **Rules to copy from FF1's Modern MP:**
  - the switch in Config's Game page with no question;
  - the party's MP converted in proportion when the mode changes (nothing lost);
  - a save from before the option gets its maximum worked out from job and level;
  - the field Magic screen, battle list and Status show the larger numbers ("Lv n  MP cur/max" stays
    FF3's format);
  - inns fill it;
  - an Ether-type item follows FF3's own rule per level.
  - At New Game a Classic / Modern choice can set it, with Classic = the NES's MP [31, 51]. That is the
    owner's choice.
- **Job changes:** FF3 recalculates MP on a job change (3D/AB8F replays the level table). Under DS MP,
  replay the remake's table for the new job instead.

### Modern MP (an option, off by default; owner 2026-12-01: "adapt your own Modern MP system based on the
information that was used for FF1's")
One pool of MP per member and a cost per spell, as in FF1's Modern MP (Dawn of Souls). It is built only from
data the repository already has (`tools/gbn/modern_mp.py`, owner-approved) and FF3's own job tables from the
user's ROM. No new outside data.
- **Spell costs:**
  - an FF3 spell with the same effect as an FF1 spell takes that spell's Dawn of Souls cost
    (`modern_mp.COSTS`): Cure / Cura / Curaga, Fire / Fira / Firaga, Blizzard..., Thunder..., Poisona,
    Sleep, Haste, Protect, Raise, Esuna, Exit, Warp, Toad, Break, Death, Quake, Flare, Holy and so on;
    match by effect, not by English name;
  - any other spell, summons included, costs the average of FF1's spells of its level (the level weights
    `modern_mp.tables()` already makes): 4, 6, 11, 11, 21, 23, 32 and 40 MP for levels 1-8;
  - keep the table in `tools/gb3n/modern_mp3.py` (FF3 spell id -> cost, each with the FF1 spell it copies
    or "level average"), made at build time from FF1's table and FF3's spell list.
- **Maximum MP: the job's charges, valued at the level weights:**
  - max MP = the sum over levels 1-8 of (FF3's MP for that level, for this job and level) x (the level's
    weight), capped at 999;
  - FF3's per-level MP is read from the user's ROM, so each job's magic stays as strong as FF3 made it,
    and a job change recalculates it the way FF3 does (3D/AB8F replays the level table);
  - the "how much magic" balance is FF3's own; only how it is spent changes. Spells of a level a job can't
    use stay barred by job, as now.
  - Example: a job with 4 charges of level 1 and 2 of level 2 has 4 x 4 + 2 x 6 = 28 MP.
  - With the DS MP option as well, the remake's larger pools can be the base instead (much more MP). Ask the
    owner. The recommendation is the NES charges, which keep FF3's balance.
  - Not FF1's random INT-based growth: FF3's jobs and job changes already decide magic, and a growth rule
    of its own would fight them.
- **The rest, as FF1's Modern MP:**
  - the switch in Config's Game page with no question, converting in proportion (charges <-> MP by the same
    weights, nothing lost);
  - a save from before the option gets its maximum from job and level;
  - Status shows "MP cur/max", the Magic screen and battle list show each spell's cost ("Cost n" for the
    spell at the hand, the pool beside it);
  - "Not enough MP." when short;
  - inns / tents / cottages fill it;
  - Ether-type items restore what their FF3 effect is worth at the same weights.
  - The battle party window shows MP right of HP when it fits.
- **Choosing at New Game:** Classic (the NES's charges), DS (the remake's per-level pools) or Modern (this
  one pool), as FF1's Game Style screen with a live description [31, 51]. Config can switch later.

## 2b. Battle
FF3's battle already has its own popping damage numbers, hit counts, step-forward, monster deaths
(crumble), summons and animations, exact or approved by the owner. Of FF1's battle polish, only the rules
apply directly.

### B1. Take as is: order, windows and timing
- **Work the result out before animating**, with the RNG saved and restored; FF3's random order must stay
  as FF3's [24].
- **Effects, then numbers, then deaths.** A spell's number and flinch go to its own target [31].
- **Top window for the name being used** (spell / ability / item while cast; the target's name while
  choosing, at the bottom when the target is under it). An enemy's name stays up at least a second at any
  battle speed; it closes in V-Blank [26, 27, 32, 39, 61].
- **Names window**: counts per kind, never shown empty, shown while an enemy target is chosen [22, 39].
  SELECT hides the target-name window [27].
- **Windows change in place**: a closing message blanked before its tiles are reused; a results page shown
  empty before its text; rows mapped after their letters are up [39, 42, 66].
- **Party lines**: yellow under a quarter of HP, red when down (done as yellow / grey; check); every
  ailment named by FF3's priority; pre-battle ailments turned into battle state before drawing [26, 42].
- **Battle Speed** sets how long a message is held [24]. **Holding A** selects quickly [30].
- **Clear per-battle counters** at the start; **guard name / message lookups** [21, 24, 63].

### B2. Adapt
- Remembered command / target (done), Auto Retarget, free targeting by direction, one results window (see
  2).
- **Healing numbers in green** [26], if FF3's own numbers have no colour for healing: ask, since FF3 shows
  heals its own way.

### B3. Ask the owner (show each in FF3's battle first)
- FF1's labels: a gold "CRITICAL!" with the number, a line clear of what it covers [42, 45]. FF3 has its own
  "Critical hit!" handling; don't double it.
- The quiet message window (only what numbers can't show) [26].
- Enemies flash as they act [22]; members flinch when hit [21].
- The party walking in, and running off when escaping [23, 24]; FF3 has its own escape animation.
- FF1's encounter swirl [23, 34] versus FF3's own transition.
- Boss target hand at the picture's left edge in its middle rows [58, 60].

## 3. Ask the owner (other FF1 inventions)
- Reflections in towns [59, 65]; water in more places (FF3's world water is done).
- A Game Style screen at New Game (Classic / Modern: DS MP, retarget, cursor memory, dash, gradient) [31,
  51].
- FF1-only, leave out: Packs, Formation, Twelve Sages, the 15-puzzle, the post-game shrines, the airship's
  slanted view (FF1 removed it).

## 4. FF1 bugs to search for in FF3's code
- A register pair used as a pointer while its high byte holds a value: FF1's music wrote into $0000-$1FFF
  and switched cart RAM off [45]. Run a write watch on $0000-$7FFF.
- A routine that waits a frame clobbering its caller's HL / BC (the "o&" window [66], the object loop [27],
  ap_stop [55]).
- RAM overlaps (the sound into the save page [36]); FF3 has already met these (PR_BUF over the gradient).
  Keep a RAM map check at 0.
- The V-Blank handler changing VRAM or WRAM bank under the interrupted code [54] (FF3 met this too).
- Builders running on screens they were not meant for, with stale counts (FF1's outline builder in battle)
  [54].
- Waits that must always end: uploads only inside a V-Blank window that never comes [54].
- Data placed over other data: refuse overlaps at build time [64].

## How to work
- One change at a time, checked in SameBoy on the Color (and the Color-only screen on DMG), strict checker
  (`SB_LCHK=1`) and VRAM / OAM checker at 0.
- Record each change in `docs/ff3-native.md`, saying which FF3 rule decided each adaptation.
- For section 3 and DS MP's open points, ask with mock-ups and wait.

## 5. Bestiary: a Strategy page per monster (owner, 2026-12-01)
The owner wants the 攻略法 ("strategy") notes of cour89.com/ff3/monsters/ translated into English for the
Bestiary, with credit to the site ("I really quite like their work"). The site has 197 monster pages
(`/ff3/monsters/001.php` .. `197.php`), each with a short strategy paragraph.
- **The translations are the site author's text, so they stay out of the repository** until the author
  says yes. The owner may ask them through the site's mail link.
  - They live in `roms/ff3_strategy.json` (git-ignored, beside the ROMs: monster id -> English, with the
    page number), made in a work session.
  - The build reads that file if it is there and leaves the Strategy page out if not, as the GBA ROM works
    for FF1's post-game.
  - If the author gives permission, the file can move into the repository.
- **Credit, in the repository now:**
  - `docs/credits.md`: "Bestiary strategy notes: translated from the 攻略法 sections of ファイナルファンタジー3
    完全攻略 (cour89.com/ff3/monsters/), with thanks.";
  - the same credit on the Bestiary's Strategy page in the game.
- **Translate faithfully,** then fit to the Game Boy:
  - keep the author's advice and tone, in plain English;
  - use the project's English names for monsters, spells, items, jobs and places (`docs/glossary-ff3.md`,
    the English script), not the DS remake's;
  - shorten only where the window demands, and say so in a note per entry.
- **The site covers the DS remake** (DS / PSP / iOS / Android); the port plays the Famicom game.
  - Check each tip against FF3's own data in the user's ROM: weaknesses, absorbs, resistances, spells /
    abilities, what the attack inflicts, HP, level, EXP, gil, where it appears.
  - Where the DS differs (stats, DS-only rules such as 4x damage from a double weakness, the DS hero names
    like Luneth falling into the hole), add a short bracketed note or adjust the sentence, and list every
    such change in the file.
  - Match the site's DS numbering to FF3's monster ids by name and stats, at build time from the ROM, with
    a checked table for names that differ.
- **On the Game Boy:**
  - A on a met monster's entry opens its Strategy page, beside FF1-style detail facts (spells / skills,
    inflicts, found);
  - the text is laid out by the build to the small font's width, with pages if it runs long;
  - a ROM bank of its own.
- **Checked:** every page shows on the Color and fits its window; weaknesses and spells named in a tip
  match the ROM's data (the build asserts them); strict checker and VRAM / OAM checker 0.
