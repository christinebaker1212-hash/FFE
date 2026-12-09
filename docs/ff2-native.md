# FF2 Game Boy: the native port

Owner's decision (2026-11-30, binding; `CLAUDE.md`): **FF2 is a native port, as FF1 and FF3 are.**
Our own SM83 engine on FF1's native modules (`tools/gbn/`), FF2's logic written from what the
everything8215/ff2 disassembly (`build/src/ff2/ff2j.asm`, fetched, never committed) says each
routine does. No recompilation, no emulation layer, no code translation. Every game byte comes from
the user's ROM at build time; FF2's rules, formulas, RNG and events as on the Famicom.

The translated build (`tools/gb2/`, `docs/ff2-gb-status.md`) stays buildable (and in the builder)
until the native one reaches parity. It remains the reference for FF2's behaviour on the GB layout
(its RAM was identical to the NES in every check), together with the NES itself (cynes).

## Owner's direction for this port
- **Menus first**: every menu beautiful, wonderfully functional, instant loads (2026-11-30).
- **FF2's own systems shine through** (2026-11-30): weapon-skill and spell levels with their growth
  toward the next level; the keyword memory (Ask / Learn: who told you, where, whom to ask);
  portraits throughout; stat growth hints on Status (which stats rose in the last battle).
- **FF1's extras come too** (2026-11-30): Sound Test, Arena, Bestiary, window gradients, cursor
  memory, Config, saves / Suspend and FF1's other conveniences, with FF2's data.
- **Only FF2's original graphics** (owner, 2026-11-30): font, digits, window frame, portraits and the
  hand cursor come from the user's ROM; nothing drawn by us (no drawn bars or glyphs). Growth is
  shown in numbers.
- Standing decisions that still apply: dual-mode cartridge (DMG / SGB / CGB, same layouts), 0%
  slowdown on both, SaGa-style layouts for 160 x 144, no blinking in battle, the Select menu
  (OPTIONS / FORMATION / SUSPEND), Lot Check before any release, nothing distributed.

## Method (from FF1, `docs/gb-native-reuse.md`, `docs/gb-lessons.md`)
1. Read the disassembly for meaning, never copy code.
2. Data only from the user's ROM, at build time (the build knows *where* and *how*, holds no bytes).
3. Convert at build time: tiles in GB format, DMG shading, maps, pictures, text layout, tables.
4. Keep FF2's game state in FF2's own layout: the 768-byte save page `$6000-$62FF` (party
   records `$6100` / `$6200`, inventory `$6060`, keywords `$6080`, switches, gil) lives in WRAM as
   one block, so saves, the disassembly's formulas and the reference builds line up byte for byte.
5. Screens are built in a WRAM copy of the map (`smap` / `sattr`, FF1's `screens.s`) and sent up
   in as few V-Blanks as possible; no row-by-row drawing with frame waits (instant loads).
6. Test like the hardware is strict: SameBoy's checker (`SB_LCHK=1`) at 0 on DMG, CGB and SGB;
   look at every screen on every system, frame by frame; play from power-on.

## FF2 data the menus need (save page; `build/src/ff2/ram-map.txt`)
| Where | What |
|---|---|
| `$601C` (3) | gil |
| `$6060-$607F` | inventory (32 item ids; counts in the item records) |
| `$6080-$608F` | learned keywords (16) |
| `$6100 + 64 m` | record 1: id / hand, status, name (6), HP, max HP, MP, max MP, base stats (6), hit / attack, equipment (helmet, armour, gloves, right / left hand, 2 items), modified stats, defence, evade, m.evade, spell list (16) at `+$30` |
| `$6200 + 64 m` | record 2: weapon-skill levels / exp (8 x 2), spell levels / exp (16 x 2), evade / m.evade levels / exp, row |
| bank 9 + fix:E76A | the 12 portraits (24 x 32, 12 tiles each); palette ids b14:890B |
| bank 9 $0320 + F7-FE | FF2's window frame tiles |
| names table ($C0-$E7 spells, $F0-$FF keywords, items from $10) | text from the English script (`script/ff2/names.json` via `tools/ff2/insert.py`) |

## Menu designs (mock-ups for the owner: `tools/gb2n/mockup.py NES OUTDIR`)
- **Main menu**: party window with the four portraits (24 x 32), name, HP / MP current/max in
  narrow digits, an HP bar or the status word; commands Items, Magic, Equip, Status, Words, Order,
  Config, Save, Extras; place, play time, gil and the keyword count below.
- **Status** (two pages, left / right): page 1 the six stats with "+1" beside those that rose in
  the last battle, and the battle values (attack, hit, defence, evade, m.evade, weight); page 2 the
  weapon skills, evade and m.evade with their level and a bar to the next level.
- **Magic**: each spell with its level, a bar to the next level and its MP; Use / Swap / Forget;
  the description of the chosen spell below.
- **Words**: the learned keywords in two columns; for the chosen one: who taught it and where, and
  whom to ask (worked out at build time from FF2's npc / event data).
- **Extras**: Sound Test, Bestiary, Arena, window colour (gradient), cursor memory.

## Milestones
1. **Skeleton** (`tools/gb2n/`): FF1's build skeleton, assembler, test tools and generic modules
   (pal, cc, text / font, screens, sgb, sound output, Lot Check pieces) with FF2's data; boot to a
   screen in DMG / SGB / CGB; strict checker 0.
2. **Menus on a test save** (a save page from the NES or the translated build, `--init`): main
   menu, Items, Magic, Equip, Status, Words, Order, Config, Save / Suspend, Extras; FF2's rules for
   every action (items, spells, equipping, swapping, forgetting) from the disassembly.
3. **Field**: maps, metatiles, walking, people, events, dialogue (FF2's text engine codes), the
   keyword Ask / Learn menus, shops, inns, vehicles, the world map.
4. **Battle**: FF2's rules (skill growth, stat growth, formulas, RNG) with FF1's presentation.
5. **Music** (FF2's sound driver natively, checked against the NSF register stream: the method in
   `docs/ff2-gb-status.md`, "Music"), title, prologue, ending.
6. Parity with the translated build, then the builder switches; Lot Check matrix.

## Progress
- 2026-11-30: decision recorded; FF1's native engine merged into this branch (`tools/gbn/`, its
  docs and test tools); FF1's native build checked here (`tools/gbn/build.py`, 1 min 8 s, 4 MB);
  menu mock-ups made (`tools/gb2n/mockup.py`).
- 2026-11-30: first native build (`tools/gb2n/build.py`, `src/core.s`, `src/ui.s`, `src/menu.s`):
  boot (memory cleared, Color detected, double speed), V-Blank (OAM DMA, screen flip, palettes),
  frame wait (check and halt with interrupts off), joypad; screens built in WRAM and sent to the
  hidden half of VRAM (tile ids 0-127 at $8000 or $9000 by LCDC bit 4, maps $9800 / $9C00 by bit 3),
  shown by one LCDC write; shared tiles = FF2's own font page (tile id = FF2 letter code, so names
  and strings need no conversion; '/' and the hand cursor moved into unused codes). The field menu
  from a save page (`--save`): portraits, names, HP / MP, commands with FF2's hand, gil. Checked in
  PyBoy on Color and plain Game Boy (shots); SameBoy's strict checker not run yet.
- 2026-11-30: menus on a test save (`tools/gb2n/testsave.py`: a mid-game party from the ROM's own
  records, derived values by FF2's routine in py65):
  - **Status** (two pages): stats with growth marks, battle values (evasion / magic defense as
    FF2's own status window: the percent), weapon skills with FF2's icons, level and exp / 100.
  - **Magic**: spell levels and exp, swap, forget, field Cure / Raise / Esuna with FF2's formulas
    and random numbers (MP = level + 1, +2 exp a cast).
  - **Items**: FF2's item effects, swap, discard, spell books with FF2's messages, Cottage.
  - **Equip**: FF2's slot ranges and bow rule, only fitting items listed, swap with the bag; the
    values worked out by `src/rules.s` = FF2's 00/98A2, checked byte for byte against FF2's own
    routine (`tools/gb2n/test/eqcheck.py`, 160 member cases, 0 differ).
  - **Order**: FF2's row menu (front / back per member, not while dead or stone, FF2's check that
    someone stands in front).
  - **Words**: the learned keywords, newest first (who taught a word and where: with the field).
  - **Config**: Battle Speed (FF2's message speed $601F), Cursor Memory, on the Color the window
    colour (red / green / blue, seen at once) and the Gradient, Return to Default; kept in the
    save's native part (`ext_page`, $D300).
  - **Save**: FF2's four files, world map only (message $40 otherwise), overwrite question ($28),
    'Save complete!' ($2A, without the NES's RESET advice); FF2's check bytes ($62FE / $62FF) plus a
    native mark and 16-bit sum; cart RAM enabled only while used (Lot Check); damaged files shown.
    The screen shows the chosen file's party (portraits, HP), gil and words.
  - **Gradient** (Color): each window its own palette (0, 3-7) and ramp from the window colour to
    a third, starting 3 lines into its top row; a line list per screen (reused when the layout
    repeats) played by a two-step STAT interrupt (LYC arms the H-Blank interrupt; no waiting in
    the handler). Color screens are copied by general DMA in V-Blank and shown in the same
    V-Blank; screen changes take 3-4 frames on both systems (SameBoy).
  - Key repeat for held directions; the frame wait halts with interrupts on (no halt bug).
  - Checked in SameBoy (libretro core with `tools/gb/sameboy/sameboy-ffe.patch`, `build/sbsh`):
    strict Lot Check checker and VRAM / OAM checker 0 on Color and plain Game Boy through every
    menu. `tools/gb2n/rammap.py` lists the RAM sections and reports overlaps (0).
  - Next: Extras (Sound Test, Bestiary, Arena: they need the music engine, the battle data and
    the battle), Suspend (with the field), then milestone 3 (field).
- 2026-11-30: **sound** (`src/snd.s`, `sound.py`): FF2's music driver (0D/9800-9C6C: update music,
  init song, the song saved / restored, channel scripts, volume and pitch envelopes, APU updates)
  written natively on FF2's own memory layout; its tables and all 31 songs from the user's ROM (NES
  bank 13 $9800-$BFFF copied to ROM bank 6, the driver's bytes checked by SHA-1, the tables' places
  read from its operands). `tools/gb2n/test/sndcheck.py` runs FF2's driver in py65 and the native
  one in a test build: the driver's zero page and $6F00 page equal byte for byte for every song
  after 1, 60, 600 and 3000 ticks (124 cases, 0 differ). Output through FF1's GB layer (zombie-mode
  volume steps, triangle on the wave channel); FF2's menu sounds (move, confirm, error: fix:DB45,
  DB2E, DE67) on square 2 with the NES sweep emulated; the timer at 60.0988 Hz. Recorded in SameBoy,
  the songs' pitches match the NES reference (FF2's driver -> an NES APU model) at every sampled
  point. Menus: the move sound on directions, the confirm sound on A / B, the error sound when an
  action is refused. Extras: the Sound Test (31 songs). Strict checker 0 with music playing (the
  gradient's H-Blank handler waits for a fresh H-Blank when started late; at most 3 colour writes a
  line; portraits share their window's palette).
- 2026-11-30: **the approved mock-up design restored on every menu** (owner: the earlier request
  meant only FF2's original cursor; FF2's NES font had wrongly replaced our letters and the
  mock-ups' bars, headings and layouts). `gfx.py` makes the look at build time: our Latin font as
  proportional glyph tables (regular / condensed, narrow digits) keyed by FF2's letter codes, FF2's
  icons, the shared tiles (FF2's frame, bars), FF2's hand, FF2's portraits in FF2's own portrait
  palettes (00/83B2 by 0E/890B; the see-through colour on the window's slot, so faces no longer
  show the window colour). `src/vwf.s` draws a screen's display list (texts, bars, portraits on
  tile rows) into screen tiles and sends only the tiles that changed; a new screen fades out and in
  (both systems), updates in place (values, lists, the Words hand) do not. Windows go into two
  groups, each with a base palette (white text, grey labels) and an accent palette (gold headings,
  green / cyan bars and marks, pink ailments); the gradient runs per group and behind the
  portraits. Main menu, Status (Growth / Battle, Skills with bars), Magic, Items, Equip, Order,
  Words (two columns), Config, Save, Extras with the Sound Test: strict checker 0 on Color and plain
  Game Boy.
- 2026-11-30: **owner: "Follow this same mock-up design for every screen in the game."** Every FF2
  screen (field dialogue and keyword windows, shops, inns, the title, New Game, battle, the ending)
  is built in the mock-ups' style: windows with FF2's frame and the gradient, our proportional
  letters, gold headings, grey labels, bars, FF2's portraits in FF2's colours, FF2's hand.
  Fixed: on the main menu the HP / MP figures ended in the left window's frame column, which
  replaced the frame there (the border looked cut off); the renderer now never draws over a frame
  cell on any screen.
- 2026-11-30: **field started** (`src/fld.s`, bank 0, the data bank 8 mapped; `fdata.py` at build time):
  - Maps: FF2's raw 32 x 32 metatile maps (149 distinct) with FF2's trigger numbering done at load as
    00/9D52 does (opened chests from the save's treasure switches become $7F).
  - Tile sets: the maps grouped by tileset, fill tile and BG palettes (108 sets); each set lists the
    (NES tile, palette) pairs its metatiles use (at most 111, one GB tile each). The Color keeps FF2's
    colours (palette in the attribute); the plain Game Boy re-codes each tile at load to four shades
    by the brightness of its palette's colours (shade maps worked out at build time).
  - The camera: the party at (72, 64); 12 x 11 metatiles kept drawn in the 16 x 16-metatile BG map; a
    step draws the incoming column / row first (STAT mode 0 / 1 writes, off screen).
  - Walking with FF2's passability (0F/CBFC: tile properties, doors, people in the way), sprite
    priority from the cell (forests), the party's frames (0F/E32F), FF2's camera arithmetic.
  - People (03/B26F): FF2's multi / single people sets, shown by event switch, graphics slots by
    graphics id, FF2's random movement and animation (03/AF4A, 03/B10D) and its pass rules.
  - Entrances ($80, into the map at 00/B000 / B100) and returns ($40) with FF2's map stack; Start opens
    the main menu, Select Order (menus come back to the map: FF2 loads it again, so the map lives in
    the menus' RAM, `rammap.py` marks it shared).
  - Checked in SameBoy on Color and plain Game Boy (Altair: walking, people, menus), strict checker 0.
  - Next: talking (FF2's people scripts, the dialogue window in the mock-up design, Ask / Learn /
    items with the keyword memory), treasure and doors, the world map, events, shops, inns, battle.
- 2026-11-30: **talking, chests, the world map**:
  - Dialogue window in the mock-up design on the Game Boy's window layer (rows 11-17: the map stays
    put), the English script laid out at build time (`dtext.py`) to the proportional letters' pixel
    widths, five lines a page (paragraphs kept whole, no one- or two-line last pages), members' and
    the guest's names filled in at run time, keyword positions recorded for Learn.
  - Every one of FF2's people routines written as a script (`talk.py`, run by `src/talk.s`), with
    what follows keyword and key-item answers, guests joining, the guest swap, the Mysidian orbs, the
    chocobo; the ROM's jump tables pick each person's script at build time (none unknown).
  - Ask / Learn / Items (FF2's 0E/9145): a choice window over the map with FF2's hand, the keyword
    and item lists in the bottom window, Learn's hand on the keywords in the text, FF2's learn order;
    the keyword memory records who taught a word and where (ext_page).
  - Treasure chests (0F/EF48: items, gil, monsters, songs, the treasure switch), doors drawn open with
    FF2's noise, locked doors' message.
  - The world map: rows from the ROM in four banks, tile sets per system, walking with FF2's world
    passability, entrances and exits.
  - Next: events (cutscenes), vehicles, random battles and the battle engine, shops and inns, the
    title / new game / prologue / ending.

- 2026-11-30: **events, shops, the battle engine** (`src/btl.s` rules, `btl2.s` screen, `btl3.s` fight
  and magic, `btl4.s` victory; `btldata.py` at build time):
  - Events: FF2's bank 13 scripts run natively (people moved, the party driven, dialogue, battles,
    songs, switches, guests). Shops, inns, the statue, the ferries.
  - Battle, FF2's rules from the disassembly with FF2's random table and its order of random numbers:
    formation and surprise (0B/983D), slots and bosses, battle records in FF2's 48-byte layout (the
    members' equipment values through `rules.s`), the monsters' choices (0C/A35E: running, specials,
    targets), FF2's turn order sort, the actions loop (0C/A741), fight (hits, evasion, damage,
    criticals, weapon specials and status), all 34 spell effects (0C/BE8A) with elements, absorb and
    walls, items and Gear (use, swap by FF2's rules), end of round (status wearing off, poison),
    running, victory (05/A47C: gil, items, FF2's growth with its exact 6502 carries: weapon skills,
    spell levels, evasion, HP / MP, stats up and down), defeat (the intro battle goes on).
  - Screen in the approved layout: the monsters from the user's graphics sets (one Game Boy tile per
    FF2 tile and palette, at most 120 per battle; the plain Game Boy shaded per battle), the party's
    battle sprites and poses, the names / party / command windows in the mock-up design, FF2's hand
    and cursor rules (all targets), style A messages (attacker > target / hits or spell and level /
    damage / FF2's message queue in its order), the two-column spell list with MP and cost, Gear.
  - Random encounters (0F/CF57 maps, 0F/C50B world by vehicle and place, 0B/8280 chances).
  - Checked in SameBoy (Color): formation, both sides' attacks, magic, victory with gil, an encounter.
  - Next: the title, New Game, prologue, load / Suspend; vehicles; battle polish (status words and
    poses, effects, sounds); the ending; SGB; the builder; Lot Check.
- 2026-11-30: **the start, vehicles, the ending, Suspend, SGB, Bestiary / Arena, Lot Check, builder**:
  - The start (`src/title.s`): the prologue (the script's text, a paragraph a page, centred), the load
    menu (four files, New Game), New Game with FF2's starting save page from the user's ROM and FF2's
    name entry (the script's letter grid, the member's portrait), the intro battle, Altair.
  - Vehicles (`src/veh.s`): FF2's rules for the canoe / snowcraft, the ship (boarding, leaving it, its
    first event), the ferry, the chocobo (A on / off, it runs home), the airship (boarding, rising,
    flying anywhere without entrances or battles, landing where allowed, FF2's special landing place),
    the Dreadnought's place; speeds by vehicle; the vehicles drawn from FF2's world sprites. Checked in
    SameBoy: ship, chocobo, canoe, airship.
  - The ending (event $E7): the epilogue from the English script (two pages, FF2's time), the 18 staff
    credit pages read from the user's ROM (0E/BE00), each pair with the portrait FF2 shows then
    (0E/BA6B), The End in the ROM's letters; in the mock-up design.
  - Suspend: Save away from the world map makes a suspend point (cartridge RAM $B000, the save page,
    the native part and the field's state, with a mark and sum); the title offers to continue from it.
  - Super Game Boy (`src/sgb.s`, `sgb2.py`): our own border at boot; per screen a palette whose colours
    are what the plain Game Boy's shades stand for: menus in FF2's window blue, each map's tile set and
    the world map (a shade's colour by the pixels using it), each battle's monsters with the windows in
    the menus' colours.
  - Bestiary and Arena (Extras; `src/best.s`, `best.py`): battles mark their monsters as met; the list
    of 128 with a page of FF2's values for each met one (HP, MP, hits x attack, accuracy, defense,
    evasion, magic defense, elements, types); the Arena fights a met monster's formation with the party
    as it is, nothing kept, no game over.
  - Lot Check: soft reset (A + B + Select + Start); the gradient's STAT handler writes at the start of
    its H-Blank (a late start had written in drawing time; a missed interrupt request had made it run
    past its list); strict SameBoy checker and VRAM checker 0 on Color and plain Game Boy through the
    title, names, world, a town, a battle and the ending.
  - Battle fix: a monster that ran away was taken off twice (the battle never ended).
  - The FFE Builder builds FF2 from this port (`--translated`: the earlier build).
  - Open: the Lot Check matrix on Pocket / SGB2 / GBA, a full playthrough.
- 2026-11-30: **the owner's pre-playthrough checks** (story events, the ending, every battle and spell, name entry):
  - Every command FF2's 26 scripts use is implemented (`src/evx.s`): the world map's tiles by the story's
    switches at load (0F/D9A3, through a metatile remap), its special places (0F/C995: crystal rod,
    wyvern, Sunfire, script $16), event types 2-6 (wyvern flight, crystal rod, the airship taxi's flight,
    the Dreadnought exploding and the escape to Altair, the Dreadnought taking the airship), commands
    $E1-$E5, $E8, $E9; the Dreadnought drawn; trigger tiles as 0F/CC30 (types 3-6 by switches).
  - Faults fixed on the way: scripted party moves went the wrong way; the airship taxi never landed;
    the joypad was read during cutscenes; trigger tiles of types 0-2 blocked the way and types 3-6
    never started their events; battle id 0 (in three encounter groups) could not be fought; the
    party hidden behind world tiles; the menus' frames broken after the world map.
  - All 26 scripts run in SameBoy (each finishes, or waits on a person absent from the test map, as
    FF2 would); the finale (script 15) runs from the Emperor battle through its cutscene into the
    credits.
  - Every battle id (254) fought to the end on Color and plain Game Boy, every castable spell (32)
    cast; strict checker 0 (each battle in a fresh SameBoy, the party kept alive by the test, long
    battles given up to 24000 frames). Battle polish found on the way: no blank windows between actions,
    names too wide for the names window on two lines, the gradient's H-Blank writes never in drawing
    time, the plain Game Boy's member sprites shaded by brightness rank inside each palette
    (`btldata.party_obj`: Guy had been one dark grey).
  - Status looks as FF2 (0B/9BB4): the status by FF2's priority (0B/92B8) gives the pose (standing,
    kneeling, stone, dead: 0B/92D6, 934B) and the bubble (0B/92E5); stone kneels in FF2's grey palette
    $7D (the plain Game Boy: its own flat-grey re-coding), a toad or a mini member is one 8 x 8 sprite
    at the member's feet (09/9DC0 / 9D80), the bubbles (0B/9BC0, palette $7C, OAM 32-39) swap their two
    frames every 10 frames (confusion 5: `bub_tick` in the frame wait). Looks refreshed after every
    action and at the round's end. (The bubbles' tiles are bank 09's: FF2 copies them through
    fix:FBBA, which maps bank 09.)
- 2026-11-30: **battle animations and sound effects** (`src/fx.s`, bank FX_BANK; written from 0B/B071-BF24):
  - After the action's first line (attacker > target), as FF2 (0C/A9DF): a member's swing with its
    weapon's graphics and two poses (0B/B469 types from the hands' weapons, 0B/B4B5: blades, fists,
    a bow's arrow flying off, the casting flash in the spell's colour); on the target: a member
    shoved (a critical hit: pushed off and back), a monster's hits by weapon type (slash, burst,
    arrows from its edge: 0B/B199), or the spell's animation (0B/B5FF: 24 kinds, FF2's object
    engine with its frame lists 0B/BF25 and sprite pieces 0B/93FA-95F9, and the special ones:
    rising columns, bolts, shards, a bobbing object, backdrop flashes, the frog / mini leaving the
    monster, falling drops, self-destruct taking the attacker off).
  - Graphics from bank 09 (btldata.fx_gfx: each animation's 12 tiles, the weapons', the hits', the
    battle's own at FF2's sprite $60); tables read from BD11. Effects own OAM 0-7 and 32-39; more
    than 16 sprites take turns per frame. Coordinates are FF2's; positions FF2 fixed for its party
    column moved 48 pixels left for ours. The spell's animation, palette and level come from its
    properties (0C/B457; monsters 0C/B3F8), the HP-restoring effect's sparkle (0C/BD09).
  - FF2's sound effects (05/BA00: square 2 and the noise, data 05/BB5F copied to MUS_BANK $5000,
    checked at build time) with every swing, hit and spell; the music leaves square 2 to them.
  - Plain Game Boy flashes: BGP split at line 95 (the windows keep theirs).
  - Found on the way: MP for a spell on all targets was charged per target (FF2: once; its $2B set
    after the animation); build.py place() appended data after a short code bank instead of at its
    address (padded now, and data over code refused).
- 2026-11-30: **FF2's touches made exact** (owner: "match FF2 exactly"):
  - Monster deaths as 0B/A970: the curtain of FF2's six dither strips (09/9A80-9ADF) sliding down a
    row every 4 frames, the rows erased six steps behind, its sound (killed 4, ran away $0E, inside an
    animation none). FF2 draws the strips with 36 sprites; here they are put into copies of the
    cells' tiles (Color: VRAM bank 1; plain Game Boy: the tiles past the battle's), the same picture
    with no flicker. Bosses: their palettes faded in 4 steps of 6 frames (sound 5; the plain Game Boy
    through its BGP split). The Emperor: the music stopped, sound 6, his tiles eaten away by FF2's
    masks in seven passes, eight tiles a frame, the field jittering a pixel (0B/AAEE).
  - Spells 18-20 shake the field ($39 is the battlefield's scroll, not colour emphasis: 0B/93B6's
    table), 7 shows the monster in the battle's window palette (0B/A216 palette 3) before it dies, 5,
    6, 7, 16 and 17 kill their monster inside the animation (0B/A951), the falling drops (21) replay
    their sound every step (0B/BE5B). Thunder's blackout of the backdrop picture (0B/B9B4) has
    nothing to black out in this layout.
  - Effects one line lower (FF2's sprites show a line below their y).
  - The ROM is built as `build/Final Fantasy II.gb` (owner); the FFE Builder writes the same name.
  - Name entry: two pages of 40 letters, a row between, SELECT the other page, the name in fixed
    places with a gold dash under the one being written. Plain Game Boy menus in four shades (darker
    portraits readable).
- 2026-11-30: **plain Game Boy effect limits, movement glitches** (owner: "fix the plain Game Boy limits
  too"; "a LOT of weird glitches, especially regarding movement"):
  - Plain Game Boy: the death curtain and the recolour (spell 7) work in place on tiles only the target
    shows; a tile another monster shows too is copied from a pool of free tiles first and the target's
    cells moved to the copy (`fx_pool`), so identical monsters keep their look and the curtain clears
    fully in the tightest battles (battle $7D, 120 monster tiles).
  - People: a step right or down ended by writing the destination into the sub position (`set 2, l`
    made fields 2 / 3 into 6 / 7, not 4 / 5): the person snapped back 16 pixels, kept drifting, and
    could not be talked to where they stood. Now as 03/B129: the cell takes the destination.
  - The party may step into the cell someone is leaving; that person then hurries on (moved every
    frame, $750D) as FF2's second loop in 0F/CC83 does (it was missing: the party walked into people).
  - Field fades end black on the Color (the last step had left the screen dim, so the tile set swap
    and the redraw of the new map were visible).
  - New Game sets the world map's return view from the save page as FF2 (0F/C072).
  - Checked with two automatic detectors over SameBoy frame captures (scratch tools): the background
    against the last frame moved by the scroll (sprites masked), and every sprite tracked between
    frames (jumps, sprites popping in or out mid-screen); towns, the hideout, the world map on foot,
    ship and airship, random walks with talking, Color and plain Game Boy: nothing left but fades and
    windows. 48 battles on the plain Game Boy: no hang, strict checker 0.
- 2026-12-01: **the glitches noted on the way** (owner: "fix bugs you have noted"):
  - Name entry: a letter redrew the whole screen (~18 frames: grid letters jumbled, the hand gone,
    presses in that time lost). Now only the name's rows are drawn again (`scr_rows`; an unseen-ink
    span keeps the name row's cells), the hand stays, every press counts; SELECT's page fades.
  - The renderer (`vwf.s`): a cell keeps its tile when its picture is unchanged (each cell's old tile
    saved in the screen buffers' unused columns 20-31 by `smap_keep`), and a new picture goes only
    into a tile no cell on screen shows. Screens drawn again in place (Config values, Bestiary pages,
    Words, Sound Test, Save, Equip list) no longer scramble the rows below a value that grew a digit;
    they keep the hand. Tile checks are a CRC-16 (two letter pictures with the same byte sums showed
    the wrong letter).
  - Window frames in a dialogue after a visit to the world map were garbled (the world's 252-tile set
    overwrites the shared tiles $E0-$FE): every normal map load reloads them.
  - `rammap.py`: the effects' RAM is marked shared (battle only), 0 overlaps.
- 2026-12-01 (later): **story progression, dialogue and RAM** (owner: "playable until the end, all
  dialogue fixed, Lot Check"). Found with new checks (scratch tools, SameBoy):
  - Talk scripts: the ops IFNPC / ADDU / REMOVE / END / NOP had no entries in `talk.s`'s table, so every
    script using them jumped into code (Scott's Ring crashed; Tobul's Mythril, the Sunfire, the Wyvern
    Egg, the mirror, the Dreadnought guard would have too). build.py now checks the table covers
    talk.py's ops.
  - Learn takes the keywords on the page shown, else the greeting, as FF2's 0E/933B ("nothing" only when
    the greeting had none): Hilda's [Mythril] after the Ring could not be learned and the story stopped.
  - The person's script data and answers sat under the screen buffer, where the Ask / Learn / Items
    window is drawn: the answers to key items 5-11 were overwritten. Moved to $C2B8.
  - The menus' cursor memory, the renderer's state and Status's growth snapshot sat under the battle's
    random table ($D580-$D67F): after any battle Magic / Equip / Status showed a member made of random
    bytes, and drawing in battle overwrote 21 of FF2's random numbers. All moved out; the growth hint
    now really snapshots the base stats when a battle starts (it never did).
  - A chest's battle 0 now starts (0F/EF6F); a talk's event or battle no longer replays when A is pressed
    at nothing later.
  - Dialogue pages end where a sentence (else a clause) does: mid-sentence page breaks 195 -> 37 (only
    sentences longer than a page); names and keywords never wrap inside. Script fixes: Tobul (was
    "Dobul"), stray periods before quotes, the Crystal's closing quotes, "It's over".
  - Words shows who told you a word and where (`kwmem.py`: our names in the script's spellings, places
    from the ROM's map links under their world-map entrances); Skills lists the weapons in hand; Magic
    says "No spells learned".
  - A talk script's SET / CLR lost the script pointer (ev_set uses HL): after the first one the rest of
    the script was read from save RAM (the freed slaves set one switch of four; Gottos's return of the
    Finn rebels would have stopped after its CLR).
  - Learn looks at every page of the last message (FF2 kept a whole text in its window; Hilda's
    [Great Battleship] on page 1 of 3 could not be learned).
  - Battle windows change in place: no empty windows between a message, the names and the commands
    (blanked first only when the layout changes and the texts might need tiles on screen).
  - Story chain (scratch driver, real presses, teleports between places, a boosted party for battles):
    New Game, Hilda, the pub guard, Scott's Ring, Hilda's Mythril, Minwu and the Canoe, Josef, the
    Sergeant, the Mythril chest, the slaves freed, Tobul's shops, Hilda's Great Battleship, the rebel
    spy, the Dreadnought's launch in the Bafsk sewer: every switch as FF2. Opening chain also on the plain
    Game Boy.
  - Every path (154) of every person's own routine: the save page after the talk compared with the
    routine simulated on the state before: all as FF2.
  - Checked: every keyword / key-item follow-up script (21, effects compared with the script simulated
    on the state before); every person on all 256 maps asked all 16 keywords and shown all key items
    (no crash, answers read); all 374 chests opened (bag / gil / battle as 0F/EF48); all 468 exit
    groups on all 256 maps (each lands on a walkable cell); random play 30 000 frames on Color, plain
    Game Boy and Super Game Boy with the strict checker: 0.

## FF1's polish carried over (`docs/ff1-polish-for-ff2.md`, from the FF1 branch, 2026-12-01)
Audit of FF2's code against the list (status before this work; "has" = already in FF2):
- Hand: one cursor rule (to check per screen); hidden while windows go up and in fades (has: `scr_show`
  hides it until the screen is up); key repeat after 18 frames (has); **holding A in battle (missing)**;
  parked hand / B back without a redraw (main menu: to check).
- Menus: START closes the main menu, command cursor kept (has; kept across battles since 2026-12-01);
  **HP gold under a quarter / red when down (missing)**; **heals used again and again with the target window
  open and the caster's MP / the item's count shown (missing: one use, back to the list)**; names cut with
  '.' (to check); Yes / No in place (has: Save, Suspend); in-place redraws (has).
- Text: **typewriter text and Text Speed (missing)**; box at once with the cursor sound (to check); pages of
  whole sentences (has since 2026-12-01; orphan rules to check); hardware names (has: "Control Pad", "A
  Button"); price question's first row (to check).
- Screens: fades on every screen change (has); **the plain Game Boy fades to black (FF1: white; SGB black)**;
  one palette path (has: `pal_buf` -> `pal_out` -> V-Blank); Color loads behind black (has: the LCD stays on,
  screens drawn faded to black); **text shadow (missing)**; gradient starting 3 lines in, fading with the
  screen (has); **a window colour per save file (missing: Config is global)**; **LCD colour modes
  (missing)**; Return to Default (has).
- Field: people face the party while talked to (has: FF2's 0F/CCDE turn, people frozen during a talk);
  **place-name banner (missing; places now known from `kwmem.py`)**; play time on the main menu (has);
  **dash on B (missing)**; rows drawn ahead (has: a step draws its column / row first); vehicles anchored
  (has, checked with the movement detectors); WX rule (not needed: FF2's box reaches the screen's bottom).
- Sound: the NES rate timer, the Color's two-write / the plain Game Boy's fifteen-add volume steps, the
  triangle's legato, NR10 cleared at square-1 notes (has: FF1's layer of 2026-11-24); the map song kept
  over talks and menus (has: FF2's driver, `.same`); **the Color's zombie-mode boot test for mGBA
  (missing)**; all 31 songs checked against FF2's driver (has).
- Saves: damaged-file screen (has); **mending impossible records on load (missing)**; soft reset from every
  frame wait (has); **buttons let go before the restart (missing)**; strict checker 0 (has).
- Section 2 (conveniences, adapted): full-HP guard (FF2 has none: kept that way); **shop preview, Equip it
  now, item quantity (missing: the buy list buys one at a time)**; one sell list (has: FF2's shared bag);
  **magic-shop descriptions (missing)**; Optimize, Select-shows-a-member, secret codes, Bestiary rewards
  (owner to decide); **name entry presets on START (missing)**; **one results window (missing)**;
  **remembered command / target (missing)**; Battle Speed (has).

### Section 1, done (each checked in SameBoy on Color, plain Game Boy and Super Game Boy, strict checker 0)
- **Fades** (2026-12-01): a fade out now reaches black (level 4) before a screen is built (the Color's
  stopped one step short, so the main menu was seen being drawn through a dim picture); the plain Game Boy
  fades to white (`dmg_lite`), the Super Game Boy keeps black (FF1's rule). FF2's own flashes
  (`ev_flash`, `dmg_fx`) still darken on the plain Game Boy, as FF2 draws them. The Super Game Boy masks the
  screen black (MASK_EN 2) at the end of a fade out and lifts it (MASK_EN 0) only after the new screen's
  colour packets have gone out (`pal_upd`, `sgb_mask` / `sgb_unmask`): the menu's palette has blue as its
  darkest colour, so the old way showed whole blue frames between the field and the menu. Found on the way:
  the mask routine lost its mode across the queue wait (`sgb_tick` takes L), so the screen stayed black.
  Checked: field -> menu -> field, field -> battle (scratch `pol/fadecap2.py`, `pol/btlcap.py`).
- **Holding A in battle** (2026-12-01): selects quickly, 18 frames then every 6th (`pad_aon` on from
  `bt_main` to `bs_leave`; the menus keep single presses).
- **Main menu HP** (2026-12-01): under a quarter or at 0, the HP numbers take the party window's accent ink
  on the Color (pink, the colour FF2's menu already gives ailments) and grey on the plain Game Boy / SGB.
- **Heals used again and again** (2026-12-01): Cure / Raise / Esuna from the Magic screen and items from the
  Items screen keep the target window open; the screen under it is rebuilt off-screen (`scr_hold`) and shown
  in place with the new HP; the bottom row shows "MP x/y" or "<item> xN". The bag's next item of the same kind
  is used next; the window closes when the MP or the items run out, B goes back. All shows a hand on every
  member, and they stay after each cast; the list's parked hand stays. FF2's rules decide what is refused:
  Cure on a member at full HP (FF2's 0E/A600 check) gives the error sound and the window stays; a Potion at full
  HP is used up, as in FF2. Found on the way: list text under a window drawn later painted into the window's
  left cells (the target window over the Magic list); `dl_cover` now cuts such a text at the window's edge.
- **Typewriter text** (2026-12-01): the field's dialogue pages type at Config's Text Speed (Slow 12, Normal 21,
  Fast 32, Faster 60 letters a second, or Instant; `ext_page + 8`, zero = Normal), twice as fast with A held, a
  soft click on the noise channel every second letter (FF2's songs leave the noise alone), the cursor sound as
  each page opens. Each step draws only the rows that gain letters (`vw_typing`: a partial drawing with a letter
  budget counted from the display list, the replaced tile of a cell freed at once) and sends those map rows;
  timing follows the frame count, so the plain Game Boy keeps the same speed (measured 20 / 40 letters a second
  with A on Color, plain Game Boy and SGB). Config's colour rows sit together (rows 10-12) to make room for the
  new row. Bank 2 holds the code (bank 1 is nearly full).
- **Names cut with '.' before a count**: nothing to do: FF2's battle name window has no counts and wraps a long
  name to two lines (`BT_MONW`).
- **Letter shadow on the Color** (2026-12-01): every text gets a 1-pixel shadow down-right in colour 0 of its
  palette (the menus' near-black blue `OUT` (0, 8, 32), or `TRACK` (0, 16, 48) for accent text: both close to
  the default window colour at a quarter), drawn before the ink; none on icons, bars or unseen ink, none on
  the plain Game Boy / SGB (`vw_shd`). Kept at those fixed colours rather than following a changed window
  colour, so the outside of the windows stays near-black.
- **Impossible records mended on load** (2026-12-01; FF2's rules decide): after a file or the suspend point is
  read (`rec_mend`, title bank): max HP capped at 9999 and max MP at 999 (FF2's caps), HP and MP no more than
  their maximum, a dead member at 0 HP, and a present member at 0 HP marked dead (FF2 marks the fallen at 0
  HP). Checked with a test save holding each case (`--mendtest`).
- **Soft reset** (2026-12-01): waits for the buttons to be let go before the restart.
- **Dash on B** (2026-12-01): on foot, B held doubles the walking speed to 2 pixels a frame (8 frames a step
  instead of 16); FF2's field has no use for B, encounters stay counted per step, and events, the chocobo and
  the vehicles keep their own speeds.
- **The Color's zombie-mode boot test** (2026-12-01, FF1 item 19): at start-up on a Color, a silent test note's
  level is read from PCM12 before and after one `$08` write; if the write is ignored (mGBA 0.10 in Color mode),
  volume changes inside a note restart it instead (`snd_zmb` 0); the two-write step down is checked too
  (`snd_pair`). SameBoy (Color, GBA) keeps zombie mode as the hardware does; mGBA now falls back (checked with
  `sgbrun --cgb`).
- **Place-name banner** (2026-12-01): entering a map of another place than the last one named (the Words
  screen's map -> place table from `kwmem.py`; the world map resets it, so a town is named again on each
  visit) shows the place's name centred in a 3-row window at the top for 150 frames. It is the window layer
  from line 0, hidden from line 24 by WX = 167 in line 23's H-Blank (FF1's rule, not LCDC), with the sprites
  under it hidden; a dialogue window or a map load takes it away. Found on the way: an LYC interrupt left
  armed when an effect ended ran the plain Game Boy's split path and wrote 0 to BGP (a white screen), or on
  the Color a stale gradient pointer; both paths now return when their effect is off, and the banner
  disarms its interrupt.
- **RAM overlap fixed** (2026-12-01): the typing / clipping / shadow variables had pushed the renderer's block
  past `pal_out`; they now sit in the free bytes before it ($C5EC). `rammap.py` is run after every RAM change.
- **Paging rules** (2026-12-01, `dtext.py`): no paragraph ends on a lone word (the word before it moves down
  when it fits) and no line ends on a new sentence's first word; over the whole script lone last words went
  from 343 to 45 and such lines from 128 to 27 (the rest do not fit otherwise), for 10 more pages of about
  1000. The price question (selling) is FF2's dialogue window, so it starts on the first row already.

### Section 4: FF1's bug classes searched in FF2's code (2026-12-01)
- **Register pairs writing into $0000-$7FFF**: SameBoy write watch over field, menus, a battle, a save and a
  suspend point: every write is a bank select from the banking routines (`far_byte`, `fcall`, `bank_call`,
  `far_copy`, the music timer, the field's strip / tile loaders), and cart RAM is switched only by `sram_on` /
  `sram_off`, always in pairs. Nothing stray.
- **A wait clobbering its caller's registers**: `wait_frame` could lose HL on the Super Game Boy when a packet
  went out (`sgb_tick`); it now keeps BC, DE and HL on every system. A scan of every call to a waiting routine
  found no register used afterwards without being reloaded (the routines keep what their callers hold).
- **RAM overlaps**: one found and fixed (the renderer's new variables over `pal_out`, above); `rammap.py` 0;
  nothing else lives in the save page or its native part.
- **Waits that never end**: the frame wait returns at once with the LCD off; the three LY busy waits run only
  with the LCD on, where LY always reaches 144.
- **The V-Blank handler and the Color's VRAM bank**: the handler never touches VRAM (OAM DMA, scroll, LCDC,
  palette registers), so a bank-1 write in the main code cannot be redirected.
- **Stale state**: per-battle counters: the A-repeat count is cleared at each battle's start; armed STAT
  interrupts after an effect ends are now harmless (above). Builders start each screen's window and display
  lists from zero.
- **SGB packet timing and place() overlaps**: already in FF2 (packets spaced by `SGB_GAP`, pulses of FF1's
  length; `place()` refuses overlaps).

### Section 2: FF1's conveniences adapted to FF2 (2026-12-01)
- **Room first**: `shop.s` (shops, inn, ferries, statue) moved out of bank 1 into its own bank (`SHOP_BANK`);
  its calls into bank 1 go through `FAR UI_BANK` (the word lists it passes are bank-1 strings). Bank 1 now
  has about 1.3 KB free. Test hook `--shop N` opens keeper N at field start. Checked: buy, sell, the price
  question, the inn (Color / plain Game Boy / SGB, strict checker 0).
- **Found with it**: the typewriter's row copy started from row 0 instead of the first typed row (`vw_render`
  clears `vw_r0` when it ends), so each typing step copied the menus' buffer rows into BG rows 21-31; they
  scrolled into view as a garbled strip at the bottom of the map after a long message (seen after the inn).
  Fixed (the start row kept across the drawing).
- **Shop preview and Equip it now** (2026-12-01; FF1 items 14 / 61). FF2's rules decide: values from FF2's own
  `eq_update` with the item put in its slot for a moment (then the record restored); weapons show Attack,
  armour and shields Defense and Evasion % (FF2's armour weight lowers evasion, so a heavier piece can show
  Defense up and Evasion down); no "Can't use" (FF2 has no jobs; any member may wear anything); a bow takes
  both hands (FF2's rule), so its preview empties the left hand and equipping it moves the left hand's item
  to a free bag slot (refused with the error sound when the bag is full). FF2's buy flow is kept (A buys at
  once); the comparison shows with SELECT on the list, and after buying a weapon or armour as "Equip it
  now?" (Yes / No, then a member). A replaced item is offered back at FF2's selling price (the shops buy at
  half, the same entry FF2's Sell uses). Colours: better in the accent green, worse in the window's grey
  (FF2's window palette has no red).
- **Item quantity** (2026-12-01; FF1 item 14). FF2's bag decides: it holds one item per slot (32 slots), so a
  consumable's count is capped by the free slots and by what the gil pays for (FF1's 99 owned does not
  apply); up / down 1, right / left 10, the total shown, A buys them all (each into the bag's front as FF2's
  buy does), B goes back. Weapons, armour and books stay one at a time.
- **Magic shops** (2026-12-01; FF1 item 47's per-member status). FF2's learning rules decide (items.s / FF2's
  0E book use): per member OK, Known (among its 16 spells), Full (no free slot) or Can't (dead, stone, toad,
  forgotten: FF2 refuses then); SELECT on the list shows it, and after buying, "Learn it now?" teaches the
  spell to a chosen member on the spot (the book used up; refused with the error sound). FF2's ROM has no
  spell descriptions, so none were written: the status page stands in for the description window.
- **Default names on START** (2026-12-01; FF1 item 45). FF2's own heroes decide: START on an empty name fills
  in the slot's hero (Firion, Maria, Guy, Leon, as FF2's new party), and START again accepts it; START on a
  typed name still finishes it, as in FF2.
- **Owner to decide** (not built): Optimize (FF2's weight / evasion trade-off has no single best answer),
  SELECT showing another member on the map (FF2's leader and its guests are part of the story), secret codes
  (FF2 has no EXP: multipliers would act on gil and growth), Bestiary rewards.
- **Banner hand-off** (2026-12-01): a battle started while the place-name banner was up (a test battle right
  after a map load; in play, an event battle on entering) kept its STAT cut running and the battle's windows
  never showed. The banner now comes down at every screen change: `scr_show` (menus, shops' screens), `bs_open`
  (every battle), map loads and the dialogue window.

### Section 2b: battle (2026-12-01)
- **B1, party lines**: HP under a quarter in yellow on the Color (grey ink on the plain Game Boy / SGB, as the
  main menu), Dead and Stone in red on the Color, the other ailments in gold; the word is FF2's first ailment
  by its own order (`status_word`). The accents' colour 1 is red in battle (both window groups); battle text
  had no use for the green.
- **B1, names window** (FF1 items 41-42, audit A4): each name with its count of living monsters on its last
  row (the count kept clear of the window's frame); a name too wide beside its count takes its two-line form
  (now split at 46 pixels, `btldata.py`), and when the names need a line each, a short form cut with '.'
  (FF1's "Tyrannosa. 1"), made at build time from the script's names. While the Fight hand is on the
  monsters, the names window stands in for the command window (the commands back on the members or with B);
  FF2's own targeting moves stay as they are. Spells keep their list window while choosing.
- **B1, as FF2 already has it**: windows change in place (`bs_wup`); ailments named by FF2's order; Battle
  Speed is FF2's message speed; holding A selects quickly (above); per-battle counters cleared (above). The
  items tied to damage numbers (result before animation, effects then numbers then deaths, the number and
  flinch on the spell's own target) wait on the owner's choice of numbers (B3); FF2's own order of effects,
  messages and deaths is kept meanwhile. The top window for spell names and the bottom target-name window
  change the approved battle layout (FF2's message window already names the spell and the target), so they
  go to the owner with the B3 mock-ups rather than being built.
- **B2, remembered command and target** (FF1 item 18; Config's Cursor Memory, on by default, decides): each
  member's command window opens on its last command (Fight, Run, Magic or Gear: FF2's commands, hands and items
  included under Gear), and the Fight / spell hand starts on the member's last monster while it still stands
  (for Fight, FF2's front-row rule still applies); otherwise FF2's own start. Targets are forgotten at each
  battle's start; commands are kept between battles. Cursor Memory off gives FF2's start every time.
- **B2, Auto Retarget** (FF1 item 30; Config switch, off by default): FF2 wastes a single action whose monster
  has fallen ("Had no effect"), and that stays the default; with the switch on the action goes to the first
  standing monster instead (Fight: the front row only, FF2's rule; spells: any). Members and all-target
  actions are untouched. Checked: Maria's Fight after the Wererat fell: "Had no effect" off, a hit on the
  other Wererat on. Return to Default keeps it.
- **B2, results** (FF1 item 18's one results window; FF2's growth messages decide): every one of FF2's growth
  messages is still shown, now in pages: the member's name on the first line and up to three of its growth
  lines under it, each page held for the message time (Battle Speed), then the next. Gil and items found keep
  their own lines before and after.
- **B3 / section 3, for the owner to choose (nothing built)** (2026-12-01): a sheet of mock-ups drawn over real
  FF2 battle frames captured in SameBoy from the user's ROM (scratch only, never committed): 0 FF2 today;
  1-3 FF3-style popping damage numbers (rise, drop, rest); 4 MISS! over the target; 5 green healing numbers;
  6 gold CRITICAL! with the number and a small "n HITS" label; 7 the quiet message window (only what numbers
  cannot show); 8 dart and flinch; 9 enemies flashing as they act; 10 FF1's death in sliding strips (FF2 fades
  them); 11 one swing per hit with the weapon put away after; 12 the party walking in / running off. Also for
  the owner, not drawn: the remake's attack timing, a top window for spell names and a bottom target-name
  window (B1 items that change the approved layout), water animation / reflections in towns, Optimize,
  SELECT showing another member, secret codes, Bestiary rewards. FF2's own animations, deaths, shoves and
  bubbles stay until the owner picks.
- **LCD colours** (2026-12-01; FF1 items 31 / 38, its curves and saturation step): Config on the Color offers
  Default / GBC / GBA (`ext_page + 9`). The correction runs in one place, `pal_upd`, over the faded palettes on
  their way to the screen (every screen goes through it: menus, field, battle, sprites), and over the
  gradient's colour ramp; DMG / SGB are untouched. Checked on the main menu, field and a battle (strict
  checker 0).
- **Each file in its own colours** (2026-12-01; FF1 items 62-63): the title's file screen shows every saved
  file's window in that file's colour (Config lives in the file's native part; the scan copies it into the
  summary, `SVS_COL`), with its own gradient: after `gr_build`, a screen hook (`scr_hkb`) gives each file
  window a palette of its own (BG 1 / 3 / 4 / 5, free there) and rewrites the gradient's line writes for those
  palettes with the file's colour at the same ramp step. Files never given a colour show FF2's blue; empty or
  damaged ones keep the screen's. Color only. Found on the way: the dialogue's buffers share the screen buffer's
  rows 0-10, so they are not scratch space for screen code.
- **Optimize** (owner said yes, 2026-12-01; FF1 item 22): SELECT on the Equip screen. FF2's rules decide what
  is best: the right hand takes the strongest weapon (most Attack) **of the worn weapon's skill** (FF2's skills
  grow by use, so a bow user stays on bows and a sword user on swords; bare hands take any one-handed weapon);
  the left hand takes a shield only beside a one-handed weapon or none, and a second weapon held there (FF2's
  two-weapon fighting) stays; head, body and arms take the piece with the most Defense + Evasion %, both from
  FF2's own `eq_update`, so armour weight counts. Ties keep what is worn; worn pieces go back into the bag.
  Checked: Firion Longsword -> Mythril Sword (Attack 19 -> 26), Maria keeps her Longbow, Guy keeps two axes.
- **Secret codes** (owner said yes, 2026-12-01; FF1 item 45's Sound Test code): eight songs played in a row in
  the Sound Test, 1 9 8 8 1 2 1 7 (FF2's release, 1988-12-17), open **Codes** in Extras ("A secret opened in
  Extras!"). Kept per file (`ext_page + 10`, `CF_CODE`). **FF2 has no experience points; its rewards are gil
  and growth**, so the multipliers go there: Gil x1 / x2 / x4 / x8 (FF2's gil after a won battle, at most
  65535) and Growth x1 / x2 / x4 (the experience a weapon skill, a spell or evasion gains per battle, at most
  99, FF2's own level step at 100 unchanged), and Encounters On / Off (random battles only; FF2's set battles
  stay). Checked in the Arena: 12 / 24 / 96 gil for x1 / x2 / x8, a skill +2 / +8 for growth x1 / x4.
- **Bestiary rewards** (owner said yes; FF1 item 73): once every monster has been met (all 128 are in some
  battle of the user's ROM), **Rewards** opens in Extras: the **Boss Rush** (FF2's boss battles from the ROM:
  the battles that cannot be fled whose first monster has a boss-sized picture, one per boss, weakest first by
  HP, the final battle left out: 12 of them, Behemoth to Astaroth; `best.py`), fought one after another with
  the party as it is, the time over all of them, a defeat ends it; nothing of it is kept (the save page as it
  was, as the Arena) but the best time (`ext_page + 12-14`); **Gold windows** on the Color (the window colour
  set to gold, its gradient with it; again for the default blue); a **Ribbon** once (FF2's best headgear,
  looked up by name in the user's ROM; needs a free bag slot). Not done: FF1's "Bestiary Complete" on the
  title and its certificate / gold border (no Game Boy Printer path in FF2's engine); the page's header says
  "Bestiary complete" instead. Checked: a short test list (two battles) cleared on Color / DMG / SGB with the
  time and "A new record!", the best shown on Rewards; strict checker 0.
- **A renderer fault fixed on the way** (all menus): the renderer skips sending a tile whose CRC-16 equals what
  the tile held; on the Arena list two different tiles ("cr" of "secret" from the screen before, and a dash)
  had the same CRC, so the dash tile was never sent. A second, independent check byte per tile (`tsum3`, bytes
  rotated and added) is now compared too (the text heap gave the 224 bytes: menus use at most ~200 of it; an
  overflow there would only weaken the second check).
- **Battle mock-ups decided** (the owner left it to me, 2026-12-01): none of B3's sheet is built. FF2's battle
  shows its results as message lines, its monsters fade, its members step forward and are shoved back: the
  numbers over targets, MISS!, green healing, CRITICAL! labels, the quiet window, flashes, flinches, FF1's death
  strips, one swing per hit and the walk-in would each replace something FF2 does in its own way (rule 1, FF2's
  identity first). What did carry over is in 2b (B1 / B2): A held, line colours, the names window with counts,
  remembered targets, Auto Retarget, paged results. SELECT showing another member stays out (owner: no).
- **Owner's report (2026-12-01): field sprites invisible, the opening broken.** Two faults, both found by playing
  the release ROM from New Game and comparing with the NES (cynes, FF2's own input; the NES name entry refuses
  a name equal to an earlier one, 0E/B5D3):
  - Every field sprite (the party, people) was hidden: the place-name banner's cut (`f_wbot`, sprites above its
    line hidden) took 0, "no banner", as "hide everything". Now 0 skips the test. Present since the banner.
  - Every scripted walk lost one step after each repeat (`$F9`): FF2's 03/A006 clears the pressed direction
    only when a command runs, so on the frame that reads `$F9` the party keeps walking one step more; ours
    cleared it every frame. In the opening Firion stopped one cell short of the throne room's stairs, his steps
    up met the wall, and Hilda spoke to him in the corridor. Now cleared as FF2 does. The opening's script now
    matches the NES at all 29 command positions (map and cell), ending before Hilda's throne (map 4, 7, 20), on
    Color, plain Game Boy and SGB (strict checker 0). The earlier story checks teleported between scenes, which
    is why neither showed.
  - All 26 event scripts compared with the NES from one state (the throne room after the opening; each script
    started by its pointer on both, A pressed through the dialogue; scratch `op/evcmp.py`): the map and the
    party's cell agree at every command position both reach (scripts 9 and 16 differ only once both are on
    the world map, where the comparison reads different variables).
- **Battle mock-ups, decided again (owner: "the polish pass for battle doesn't seem to have been used at all",
  2026-12-01)**: the earlier decision (none built) reversed. Built: **popping numbers** in FF3's style over the
  target (`btl4.s b4_pop`): the damage in white, **healing in green** (the amount FF2 computes in 0C/BCFB,
  which FF2 itself never prints), **MISS** for no hits; each rises 9 pixels, falls back, rests and goes (40
  frames), after the action's animation and before any death (B1: effects, then numbers, then deaths; the
  number on its own target). The **message window goes quiet**: it keeps the attacker > target line and the
  hits / spell line (FF2's), the damage / Miss line is the number now; FF2's messages (Critical hit!!, status
  changes, HP recovered) stay. Our own 5 x 6 letters with an outline (`btldata.pop_tiles`, sprite tiles
  $04-$10, OAM 0-5 while an action shows), Color OBJ 6 / 7, the plain Game Boy's OBP0 with a black outline
  while a number shows. Kept as FF2 has them: its shove of a hit member (the flinch), its deaths, swings and
  bubbles. Not built: a top window for spell names (FF2's message window names the spell already) and the
  bottom target-name window (no target stands under a window in FF2's layout). Checked on Color, plain Game
  Boy and SGB (strict checker 0).
- **People face the party all through a talk** (owner, 2026-12-01: "townspeople facing you through the entire
  time they speak"; FF1's section 1 item): the talked-to mark ($0D bit 7) turned the person for one drawn
  frame only, and the next frame drew them in their own facing again. The turn is now stored as their facing
  ($0E), so they face the party for the whole dialogue and after, until they next move. Checked on a town map
  from all four sides (their frame held on every captured frame of the dialogue; strict checker 0). Re-checked
  with it, the other section 1 items for the field and sound: no stale rows while scrolling, FF2's doors, the
  music clock at 60.0988 Hz, wave RAM, zombie-mode volume steps, and the hardware wording.
- **Bestiary: data and Strategy pages** (owner, 2026-12-02: "the handoff that describes a more detailed Bestiary
  from FF3"; its rules `docs/bestiary-strategy.md` on the FF3 branch, binding for all three games). A on a met
  monster: page 1 FF2's values (as before, now with the page counter), then the data page(s), then its Strategy;
  Left / Right / A turn the pages with the menus' fade (A on the last one goes back), B back.
  - **Data** (`tools/gb2n/strategy.py`, read from the user's ROM at build time the way FF2's own code reads it):
    "On hit" (the record's special 0C/9868 +$1D: status 1 or 2 by its bits, or drain HP / drain MP / extra damage /
    heals); **Actions** with the chance per turn while it has MP (0C/A35E: one of 0C/8D73's 8 entries by a roll of
    0-99 against 100 80 60 40 30 20 10 5; attack 0C/8336 gives the spell and its level; Fight and Run counted
    too), "Fight only" when it has no MP or no set; **Drops** with their chances (05/A9D3: one roll of 0-99 per
    defeated monster against 05/AA4F into its set 05/B800, gil amounts from 05/B9E0). The rolls are FF2's (0F/FD11
    over the battle's random table, which 0B/97D5 makes a permutation of 0-255), so the figures are exact. A page
    that cannot hold actions and drops gets a second (12 of 128).
  - **Strategy** (`tools/gb2n/strategy_en.py`, 128 entries, one page each): written from the 攻略法 notes of
    cour89.com's FF2 guide (for the PSP / iOS / Android release; permission and credit in `docs/credits.md`, not in
    the game), matched by the Japanese names in `script/ff2/monsters.json` (123 at once; five the site marks
    "main story" / "first" / "second" by hand). Every fact is set to the user's ROM: HP from the ROM (the site's
    remake HP differs: Behemoth 1620, not 2000), weaknesses / resistances / absorptions, types, what its hits
    inflict, its actions and drops. Left out: places and formations the ROM cannot confirm, spell targets and
    effects of monster attacks not read here, every equipment protection the site names, and anything only the
    remake has. A monster both weak to and resisting one element (the Stone and Mythril Golems) is not said to be
    weak to it. Each entry carries claims (weak / resist / absorb / type / undead / st / special / casts / runs /
    drop / nodrop / hp / mp / hits); `strategy.check` tests every one at build time and stops the build on a
    mismatch (it caught item names with their icon marks), refuses unknown {Names} and letters the font lacks.
    The site's pages 129-170 and 901 are monsters that exist only in the remake's extra chapter: no FF2 entry.
  - **Layout**: the condensed letters, lines of the window's width (x 8-151), rows 3-16, pages within the
    renderer's tiles; a two-page text splits near the middle after a sentence. The renderer's text heap is 288
    bytes; a page's texts past 200 bytes go to $D800-$D8FF (the field's tile properties, idle in the menus and
    loaded again by every return to the map), so every Strategy fits one page. Data in ROM banks 57-59.
  - Found on the way: the Bestiary's types "Earth" and "Magic beast" are FF2's Heavy and Aerial (the site's
    重量級 / 浮遊 match those bits); renamed. The entry index read 3 x m in 8 bits (monsters 86 up read a wrong
    entry; the strict checker caught the echo-RAM read).
  - Checked: every page of all 128 monsters opened in SameBoy on Color, plain Game Boy and SGB (396 pages each), strict
    checker and VRAM checker 0.

### Owner's report (2026-12-02): story events in strange places, the intro; codes
- **Fake Hilda in the weapon shop (fixed).** The shop's Equip-it-now comparisons (rules.s, `eq_*` at $D800) share
  RAM with the field's tile properties (`tprop` $D800-$D8FF), and the shop runs over the map without the reload a
  menu gets. After buying a weapon, 99 bytes of tile properties were stray: the next step read a "trigger" with
  event $0A, FF2's Lamia Queen scene (Hilda's room, 0E/9B59), in Altair's weapon shop; any event could start this
  way. Now the field's tile properties and map ($D800-$DCFF) are parked in cartridge RAM bank 0 $B900-$BDFF while
  a shop runs (`fld_park` / `fld_unpark`). Checked: buying, the tables unchanged, walking runs no event; Ask /
  Learn / Items leave them unchanged too. Also checked against FF2: the switches after the opening equal the NES's,
  the doors' trigger numbering is FF2's raster order, event $0A comes only from person $03 (map 3, after event 9).
- **The intro as FF2 shows it** (owner: "doesn't match FF2's style, doesn't even fade in"). The splash card
  (0F/F476): its lines read from the user's ROM (0F/F692) and drawn in FF2's own splash letters (bank 9 $B000),
  typed a letter at a time, each letter rolling down into its cell over four frames while the rest of the row rolls
  with it (FF2's trail), held 540 frames or until a button. Lines wider than 20 cells split after "BY"; two rows
  a line. Then the prophecy (0E/B890): song 1, blue, the lines fading in two at a time through grey, light grey to
  white (FF2's 16-pixel bands, 64 frames each). FF2 shows it on one screen; at 160 x 144 even the condensed letters
  need 19 rows, so it is a paragraph a page (lines pre-rendered at build time in the menus' letters, 152 pixels),
  each held 7 seconds and faded out; the last waits. A or B ends it at any time (0E/B9B0); the load menu then fades
  in with song 1 again (0E/B642 -> B906). BG only, tiles in $8800 mode below the shared ones, the renderer's tile
  checks cleared after. Color, plain Game Boy (black), Super Game Boy (the menus' blue); strict checker 0.
- **FF1's Konami Code** (owner): Up Up Down Down Left Right Left Right B A on the Order screen (FF1's Formation;
  the B held back, the A used up, the confirm sound) marks the file (`CF_CODE` bits 6-7): Config shows **LCD
  colours** (Color) and Extras opens Codes (Gil / Growth multipliers, No Encounters). Without the mark the LCD row is
  hidden and a loaded file's colours go back to Default (`rec_mend`). The Sound Test code (1 9 8 8 1 2 1 7) sets the
  mark too (FF1's carries the Konami Code's).
- **Bestiary code** (owner): Up Up Up Down Down Down Left Left Left Right Right Right on the Bestiary's list marks
  every monster some battle holds as met (128 / 128; the Rewards open), with the confirm sound.

### Owner's report (2026-12-02, later): battle messages, Dispel, monster names
- **Dispel's line** read "LightningThe barrier vanished!!": FF2 joins an entry with bit 7 to the one before on the same
  line (いなづま + バリアがきえた!! = "Lightning barrier vanished!!"); the English script's other joined parts start with a
  space (" is blocked!!", " aura envelops them!", " went up!!"), Dispel's ($5A) was a sentence. The build gives it its
  joined form (" barrier vanished!!", from the script's text) and Dispel's $55 Death's name ("Death blocked" read as
  blocked twice). A joined line wider than the window's 144 pixels (condensed) drops trailing '!' (`bs_fit`, the
  condensed advances in the battle text bank at `BT_WID`): "Transformation attack is blocked" fits.
- **Monster names cut** ("Sea Snak", "Dual Hea"): a text item's limit is the pen's x (a letter is drawn only if it starts
  left of it), and the names window set it to 47 / 40 as if it were a width; and the names were laid out for 46 pixels
  though the count takes cell 6. Names now fit x 8-47 (btldata NW 41: else two lines, or cut with '.' when they do not
  all fit), the limit is x 48, and the count is one letter of its own width (tx_num's wider field cleared the name's
  last pixels).
- **Empty battles / low rolls (FF2's random from min to max)**: `bmul8` uses B as its loop counter and `brnd` added B
  (the minimum) after calling it, so every roll from min to max came out 0 .. max - min since the battle engine's first
  pass: formations with a minimum count of monsters could have none (battles $09, $0A, $89, $8B with no monster,
  the names window empty), and FF2's damage (attack .. 2 x attack) and spell power ranges were low. `brnd` keeps B now;
  checked: those formations have their monsters, Dispel / Barrier lines, the names windows; strict checker 0 from power-on
  through New Game and a Dispel battle on Color and plain Game Boy.

### The title screen (owner, 2026-12-02)
- The FF I-II cartridge's title (owner's choice after the mock-up `build/mock/title_mock.png`, layout A): SquareSoft
  (faded in, held 150 frames), FF2's card, the prophecy before the title (A shows a fading page at once / turns a whole
  one; START skips to the title from the card or the prophecy), then the stacked, centred FINAL FANTASY II: FINAL slides
  in from the right as 8 x 16 sprites while FANTASY II scrolls in from the left (the window hiding the scroll's wrap),
  64 frames eased out; FINAL drawn onto the map, the underline a cell a frame, the (c) 1994 SQUARE line, New Game /
  Continue (greyed with no file or suspend point), FF2's hand. The art: `tools/gbtitle` (extracted once from the
  cartridge, committed: owner allowed art in the repo), laid out by `tools/gbtitle/title.py` at build time into bank 60
  (`build.py title_art`). Spec and the plan for FF1 / FF3: `docs/gb-title-screen.md`.
- Fixed on the way: the title's row copy returned with BC used up (the slide hung).
- Checked from power-on with the strict SameBoy checker 0 on Color, plain Game Boy and Super Game Boy: the whole
  sequence, START during the card, A through every prophecy page, New Game into naming.

### Extras only from the title (owner, 2026-12-02; all three games)
- One press further down than the title menu's last choice (Continue, or New Game when Continue is greyed) turns the
  menu into a page with "Extras" alone (composed by `tools/gbtitle` as `extras_rows`, y 112); up goes back; A opens
  Extras. It is the only door: "Extras" is gone from the main menu (8 commands; the command window 10 rows, the
  time / gil / words window 8 rows; bank 1's `extras_run` removed).
- No file is loaded at the title, so Extras show the cartridge's record (`best.s` `gx_*`, cart RAM bank 0 $BE00 with a
  mark and a sum): monsters met in every file and the suspend point (brought up to date whenever the title's menu
  shows), the codes, gold windows, the Boss Rush's best time. A file loaded or a New Game takes the record's monsters,
  codes, gold windows and best time; saving, suspending and the Konami Code on Order write back. The first boot after
  the update builds the record from the files (their codes OR'd, the first best time).
- The Arena, the Boss Rush and the Ribbon ask "Whose party?" (the four files; B back): the fight keeps nothing as
  before; the Ribbon goes into that file's bag and the file is saved (once a file). Gold windows are a flag (`cf_rgb`
  returns gold while set); choosing a colour in Config ends them.
- Back from Extras the title is drawn whole at once and faded in, the hand on Extras. The prologue's song plays under
  the title (also when START skipped the prologue before it began) and starts again after the Sound Test changed it.
  Fixed on the way: the menus' last gradient played over the title (the LCD switch-on hands `gr_next` to the gradient).
- Checked from power-on, strict SameBoy checker 0 on Color, plain Game Boy and Super Game Boy: the page both ways,
  Extras with no file, the picker, back to the title, New Game; with a file (Color): the Bestiary from the record (its
  met monsters), an Arena fight with the file's party to the end and back, Continue, the main menu without Extras.

### Owner's report (2026-12-02, later): main menu details, fades, no HP bars
- The gil window had no gradient: `grad.s` `gr_same` skips a line whose colours are unchanged, so windows whose lines
  share a colour no longer lose theirs. The fourth file on the file screen took the third's colours: `title.s`
  `t_fgrad` builds each file's gradient lines; `t_fcol` leaves the plain window colour alone while a gradient is on.
- The hand: its pointing finger lines up with the text's middle (`ui.s` HAND_DY = 4), not the whole picture.
- Main menu: the HP bars are gone and each member's lines are centred beside the portrait. The renderer can draw a
  text half a row lower (`vwf.s` style bit S_HALF, `vw_yo`): name / HP / MP sit centred; a member with an ailment shows
  it as a fourth line in pink (no shift). The bottom window's time / gil / words are centred the same way, and the
  member hand follows the name.
- Fades where a scene changes: the Color no longer shows white during loads. Its LCD stays on behind black palettes
  and VRAM is written in STAT modes 0/1 (`core.s` `vram_set`, `btl2.s` `bs_vput` / `bs_vcopy`, the title's exits via
  `ti_loffd`); the plain Game Boy and Super Game Boy keep their LCD-off loads. Battles fade out to black and back in
  (`bs_fadeout` turns the gradient off from a V-Blank first: it ignores the fade level). `fade_out` starts from the
  level it is at, so a dark screen is not shown again. After the Black Knights' wipe in the opening, the screen stays
  black for 45 frames before Altair fades in. Staying at an inn fades to black (white on the plain Game Boy), pauses,
  and fades back (`shop.s` `inn_run`).
- Checked with the strict SameBoy checker, 0 faults on Color, plain Game Boy and Super Game Boy, through: New Game →
  the opening battle → Altair → the main menu; the file screen; Extras → back to the title; the inn.

### Owner's report (2026-12-03): battle, field, water
- Battle: a monster whose chosen member fell (or turned to stone) before its turn picks a standing member as the
  turn runs (`btl.s` `bt_mretgt`; Fight: the front row first, as FF2 chooses; the times-targeted count for evasion
  growth moves with it). Checked: three members felled mid-round, the bomb that had chosen one of them hit Minwu.
  Party members no longer drift forward while commands are chosen (`btl2.s` counts the member in `bs_i`); button
  presses during attacks make no cursor sounds (the sounds are on only while commands are chosen). Formations are
  centred in the monster area (`bt_centre`), so no monster's back is cut off at the left edge.
- Menus: the hand's finger points at the text's middle on every menu, overlay windows included.
- Field: people standing under the Ask / Learn / Items window are hidden while it is over the map (`f_ovr`, screen
  cells 13-19 x 6-10). The facing is kept through doors, stairs and menus (`face_ok`); the door tiles no longer
  turn into stone; interiors shared between towns show no town name. The world map: holding B (dash) no longer
  blinks the screen black or stops the party; palette 3 stays the forests' greens (no blue trees, no grey sand: the
  leader's colour goes to the sprite palette only); the forests hide the party's lower half on foot (FF2's 0F/C0E7).
- The world map's sea and rivers move as FF1's (`fdata.py` `world_water`, lists made at build time from the user's
  ROM in the water banks WA_CGB / WA_DMG; copied in V-Blank and H-Blanks, `wa_tick` every frame).
- The towns' water moves as FF1's in every town whose tile set has FF2's town water (maps 5, 6, 7, 8, 10, 11, 12,
  64; `town_water`: 32 steps of the water, its shadowed edge and corner, a step every 8 frames); the plain Game Boy
  shades that water light grey with white specks so it shows against the paths.
- The party's reflection in the towns' water, as FF1's (`src/refl.s`, bank RF_BANK): the leader's four tiles mirrored
  below its feet, each pixel shown only over water (a water flag per metatile quarter, made at build time), the far
  row wavering a pixel; the Color blends the leader's palettes half way to the water (OBJ 5 / 6), the plain Game Boy
  and Super Game Boy draw it a shade lighter. Speed (0 lost frames on the plain Game Boy, measured against a build
  without it): the flipped / lighter tiles are made only when the pose changes (cached under the battle's zero page,
  `rf_base`), each frame only the clip is remade when it changes, and the tiles are copied in V-Blank into the
  second of two tile sets ($70-$73 / $74-$77) which is shown once whole. Hidden behind the dialogue window like the
  people; rebuilt after menus and battles (the map loader resets it).
- Checked: strict SameBoy checker 0 on Color, plain Game Boy and Super Game Boy (walking over Paloom's bridges and
  canals, a menu round trip, talking); walking speed equal to the build without reflections on both systems.

### Owner's report (2026-12-03, later): the prelude's note ends
- "Prelude music ... the ends of notes are being held different." The driver was not at fault: its RAM equals FF2's
  own driver tick for tick through the prologue and the title (song 1 checked frame by frame in SameBoy against
  FF2's code in py65), the ticks come at the NES's 60.0988 Hz, and the GB channels' envelopes (measured per voice
  in SameBoy recordings, one channel to the speakers at a time) step exactly where FF2's do. The levels were not:
  the output layer, taken from FF1, played the pulses at 7/8 of the NES volume (FF1's balance against its
  triangle), and with 16 NES steps folded into 14 the steps 4 / 5 and 12 / 13 merged. FF2 shapes its notes with
  software envelopes at low volumes: the prelude's echo voice steps 9-7-6-5-4, and its last step vanished (the
  tail held for three ticks instead of fading); the lead voice's 15-13-11-9-7 came out unevenly (13-11-10-8-6).
  The earlier translated build played the NES steps as they are. Now the native port does too (`snd.s` `aw` .vol,
  `p58` removed): both voices' levels in the NES's exact ratios (9:7:6:5:4, 15:13:11:9:7).

### Owner's report (2026-12-03, last): the towns' choice window, the reflection
- "In towns the command window isn't drawing correctly ... the reflections are split up and garbled." Two faults,
  neither the water's:
  - The Ask / Learn / Items window drew its letters into the tile set's free ids (up to $7F). Town tile set 5
    (Altea and three other maps) has 127 tiles, so the window got one: the hand and a scrap of a letter. It now
    takes the dialogue's top 16 ids ($D0-$DF) when fewer than 16 are free, and the dialogue's drawings keep below
    them while it is up (`vw_dcap`); Ask's list and the answers no longer touch its letters (`dlg.s` ov_show).
  - The reflection's tiles were copied at the start of the main loop's frame, inside the V-Blank. FF2's music
    runs on its own 60.0988 Hz timer, drifting through the V-Blank; while its tick (about 20 lines on the plain
    Game Boy) sat there, the main loop came back after the V-Blank and the copy never started, for stretches of
    frames. The reflection then showed an old pose over the moving party. The copy is now in the V-Blank handler
    (`core.s` rf_vcopy), right after the OAM, whose reflection sprites already point at the set it fills: the
    reflection is in step with the party's frame. The plain Game Boy took 69 lines to make a pose's base (the
    flipped, lighter tiles); the walk's other step is now kept (`rf_bc`, over the gradient's records: menus only)
    and the lighter-shade masks are made once per OBP. Checked frame by frame (reflection pixels against the
    party's flipped tiles) walking along Altea's stream: mismatched frames 72 -> 14 of 324 on the plain Game Boy,
    23 -> 6 on the Color, all single frames at a turn or a scrolling frame. Strict checker 0 on Color / DMG / SGB.

### Owner's report (2026-12-03, last): the first save read back damaged
- "The first save that is made is always a damaged save file, if you save again, it will properly save." The play
  time (`PT_F`, counted in the V-Blank) lies in the file's summed part; summing it and copying 1 KB to cart RAM takes
  about a frame, and a V-Blank between the sum and the copy wrote a different time than the one summed. The first save
  also makes the cartridge-wide record first, so it always met the V-Blank there. The play time is now held while a file
  is summed and written (`pt_hold`, `save.s` sv_write). Checked on a blank cartridge from the world map: file 1 was
  "damaged" after the first save before, "in use" now, on Color / DMG / SGB; strict checker 0.

### Owner's request (2026-12-03): Phoenix Down
- "Phoenix Tail -> Phoenix Down" (owner: "you must change"): the item's name in `script/ff2/names.json` (and
  `translations/ff2_names.py`, the glossary), its description "The down of the immortal bird Phoenix" (was "tail").
  Same length on the NES. Found on the way: `build/ff2_en.nes` had been built before the 2026-12-01 script fixes
  (Tobul, quotes); it is rebuilt (tools/ff2/insert.py from build/ff2_mmc5.nes) for every GB build from now on.

### Owner's report (2026-12-03): menu hands and fades; quicker in-place redraws (FF3's lessons)
- Main menu, choosing a member: the hand now points at the left middle of the portrait, not at the name
  (`menu.s` pick_member).
- Equip fades only on entering, leaving and changing member; choosing a slot and going back to the slots is
  instant (`equip.s`, `scr_quiet` 2). Order's front / back row change no longer fades (`order.s`).
- Speed, from FF3's menu work (`docs/ff3-native.md` on its branch: pre-shifted glyphs, nothing drawn twice):
  - glyphs are plotted a row at a time from build-time rotation tables (`vw_gfast`, tables at UIGFX $7000)
    instead of pixel by pixel;
  - menu redraws without a fade skip every row whose contents did not change: each row's signature (CRC of
    the row's items, texts, the windows over it and the style) is kept in its sattr spare cells 28-30, with a
    generation byte that every non-menu drawing bumps. A matching row keeps its old tiles (`vw_skip`, the old
    cells from smap_keep). Rows with a portrait over them are always drawn.
  - Equip's list <-> slots redraw: 32 frames -> 2 on the Color, the same on the plain Game Boy.
  - Checked: 25 menu screens, a battle, a shop and the dialogue test pixel-identical to the old renderer on
    Color and DMG (only timing moved: battle animation and typing a few frames sooner); strict checker 0 on
    Color / DMG / SGB; `rammap.py` 0 overlaps.

### Owner's request (2026-12-03): the shop's buy flow
- "Welcome > Buy > list > select item > preview everyone's stats if equipped > OK to buy? > Equip it now? > who >
  Thank you, anything else? lingering, with the list after." A on a weapon or armour now shows the party's values
  with it ("OK to buy?" over FF1's comparison), Yes / No; a spell book shows who can learn it the same way.
  Yes: the gil taken, then Equip it now? (or Learn it now?), the member, the old item offered back; then
  "Thank you very much. Anything else?" until a press, and the buy list again (it went back to Buy / Sell / Pass).
  Not enough gil or a full bag: FF2's message, then the list. Consumables keep How many / Total as the
  confirmation. Checked in an armour shop (Color), a magic shop (Color) and an item shop (DMG); strict checker 0
  on Color / DMG / SGB in all three.

### Owner's request (2026-12-03): SELECT on any item shows its description
- SELECT on an item in the Items menu, in Equip's candidate list, and in a shop's buy and sell lists opens a
  description window until A, B or SELECT; the list is the same after. The texts are our own English
  (`tools/gb2n/itemdesc.py`, ROM bank 7 from $4000: a pointer per item id, then the texts), written in the voice
  of FF2's own item and spell lines from what the ROM's data says each item does (NES bank 12: weapons' element,
  monster-type and spell bytes, armours' resistances and boosts, items' attack entries, spell properties): e.g.
  the Wind Flute casts Tornado (double damage to flying monsters), Sage's Wisdom / Saint's Heart set Intelligence /
  Spirit to 99 for the battle, Bacchus's Wine is Berserk with an evasion cost, the Blood Sword drains HP and the
  undead turn it back, the Masamune casts Haste on the party. Key items, consumables, shields, weapons, armour
  and every spell book have one. Laid out at build time in the condensed letters, one page of up to 5 lines of
  140 pixels (the build stops with the list of any text that does not fit).
- Found on the way, two renderer faults, both fixed:
  - Equip's list added its window and texts on top of the display list at every page and after each
    description; the heap of texts overran into the next variables (garbled names). The list now starts from the
    display list as eq_choose found it (`eq_sv`).
  - The row skip assumed, without scr_new, that every cell still holds its last tile; a window drawn over the
    last drawing (eql_draw's) overwrites those cells, and a row with an unchanged signature came back blank.
    `win` now marks the rows it covers in that case (`vw_dt0` / `vw_dt1`) and they are always drawn.
- Checked: Items, Equip (pages, two descriptions in a row), armour and item shops' buy / sell lists on Color and
  DMG; the 25-screen menu tour pixel-identical; strict checker 0 on Color / DMG / SGB.

### Owner's report (2026-12-03): no victory music; members snap back after a command
- Victory as FF2 (0C/ABDF -> 0B/ADBF, "characters run off-screen"): after "You won!" the window stays up while
  FF2's victory song plays (0B/9309, song $15) and every member not dead or stone takes the victory pose (5) and
  back (pose xor 4) three times, 24 frames apart; then the gil / growth / items messages as before
  (`btl2.s` bs_vdance, bs_msgk: the message without bringing the party window back).
- A member who stepped forward to choose a command now walks back 2 px a frame in the walking pose (as FF2's
  0B/A512 moves), after the command and after its action; it jumped back to its place before (`bs_back`).
- Checked with the Land Turtle (HP poked low) on Color, plain Game Boy and SGB: song request, poses, window
  kept; strict checker 0 on all three.
- Test harness note: the scratch SameBoy runner had been given model names SameBoy does not know ("dmg",
  "GameBoy"), which run as a Color; the item-description and shop checks above were redone on a real Game Boy /
  Super Game Boy model (pictures right, strict checker 0).

### Owner's request (2026-12-03): monsters flash when they act (as FF1's port / Dawn of Souls)
- A monster about to act flashes after its first message line, before its attack: a white silhouette and the
  picture in turn, twice, 4 frames each (`fx.s` fx_eflash, from fx_attack for a monster's first target; not for a
  paralysed or sleeping one, which has no animation).
  - Color: the monster's cells switched to BG palette 5 (black, then white x 3; a portrait palette the battle
    does not use) and back to their own attributes; no tiles change.
  - Plain Game Boy / SGB: each tile of the monster gets a silhouette copy (shade index 3 where it has a pixel,
    the black index 2 elsewhere) in a tile no cell shows (fx_pool's list, as the death strips use); its cells
    point at the copies and back. Other monsters of the same kind share those tiles and are not touched. With too
    few free tiles there is no flash.
  - Bosses (12 x 12 tiles, too large for the box tables): the Color turns both monster palettes white; the plain
    Game Boy / SGB set the battlefield's shades to white over black (BGP $30 above the windows' line-95 split;
    bosses fight alone).
- Found on the way: with the split on, nothing wrote BGP above line 95 again after the first frame (only a palette
  update did), so the split's top shades (the boss fade's darker steps too) held for one frame. The V-Blank now
  sends them every frame while the split is on (`core.s`). The flash keeps the split on until the normal shades
  are back, since turning it off mid-frame showed the window frame in the flash's shades for a frame.
- Checked: Grenades (Color: six, the acting one flashes), Sergeants x 4 (plain Game Boy), the White Dragon (Color,
  plain Game Boy, SGB); strict checker 0 on all three.

### Owner's request (2026-12-03): FF1's encounter transition
- A battle from the field (random encounters, event and talk battles: everything through `fld.s` .batl; not the
  Arena / Bestiary / Boss Rush) now opens with FF1's transition (`src/trans.s`, tables `trans.py`, from
  `tools/gbn/battle.py` trans_tables / `loc.s` bt_trans2): 8 frames of two white flashes over the still map, 24
  of the map swirling (a rolling ripple) and drawn in towards the party's line, 16 of its lines parting (every
  other one left / right) as the picture folds onto the party and fades to white, 5 white; the battle then loads
  and fades in from white.
  - Per line SCX / SCY: 48 frames x 288 bytes in ROM bank 5 at $4400 (after FF2's armour / weapon tables; the
    ROM is full otherwise), each frame's colour level after them. Copied per frame into two WRAM page pairs
    ($C0/$C1, $C3/$C4: battle RAM, free while the field hands over), the field's scroll added; the STAT mode-0
    interrupt writes line LY + 1's values in each H-Blank (`core.s` stat_rx, at the top of stat_isr, by HRAM
    `hrx`; gr_frame leaves the STAT interrupt on while it is set).
  - Only the party's four sprites stay; they follow the twist at their line (screen line 69).
  - Sound: FF2's own encounter sound (0F/DC6A): the music held (`tr_mute`, snd_tick skips mus_update; $4015 = $08
    silences pulses and triangle), the noise at full volume, its period (frame / 2) | 3, restarted each frame.
    The battle's song releases the hold.
  - Colours: the Color mixes the palettes towards white (`tr_wh`: pal_upd's white path, c + (31 - c) w / 8; $80
    makes it follow fade_lv x 2, which bs_open's fade-in uses; the window gradient waits until the fade is done).
    The plain Game Boy lightens the shades (its fades go to white anyway). The Super Game Boy lightens for the
    flashes and darkens for the fold, as all its fades end in black, so the battle's fade-in from black follows
    without a jump.
- Checked in SameBoy: throne room, a town (map 5) and the world map, Color / plain Game Boy / SGB; return to the
  field after the battle (scroll, sprites, music, STAT restored); strict checker 0 on all three.

### Owner's request (2026-12-03): a 4 MB ROM, as FF1
- FF2 was already on MBC5 (cartridge type $1B: MBC5 + RAM + battery, from the start); what was small was the ROM:
  1 MB (64 banks, every one in use). It is now 4 MB (256 banks, header size code 7), as FF1 (`build.py`
  ROM_BANKS). Banks 64-255 are empty: 192 banks, 3 MB for new data and code.
- Nothing in the code limited banks to 64: every bank switch writes the whole number to MBC5's low bank register
  (`MBC5_BANKL`, banks 0-255; the high register is only for 256+), and no bank number is stored in 6 bits (the
  `and $3F` sites are map coordinates and NES colours).
- `build.py` now prints how many banks are empty and the last one used; env `GB2N_SPACE=1` lists the room left in
  each used bank (runs of 64+ filler bytes).
- Checked in SameBoy: the full ROM boots through the title, prologue and New Game to name entry, and a field
  battle from the world map returns to the field, on Color, plain Game Boy and SGB; strict checker 0 on all three.

### Owner's reports (2026-12-03, later): Equip SELECT, the bridge reflection, the gradient, a lost battle
- SELECT on an equipped slot in Equip shows that weapon's / armour's description, as in the lists (Optimize moved
  to START; the screen's help line says so).
- The town reflection garbled on Altea's bridge (owner's video): the reflection's tile set (`rf_set`, 0 or 4) lies
  in WRAM under the battle's random table, so after any battle it held a stray value: the reflection's sprites
  pointed at people's tiles, and its copy into VRAM, at a misaligned address, hit the hand's tiles. `refl_new`
  (every map load) now resets it, and every reader masks it to bit 2. The reflection's kept base (under the menus'
  gradient records) is used only if no gradient was built since (`gr_gen`, counted by `gr_recs`).
- The gradient breaking with the cursor's position (owner's video): records on consecutive lines were lost when the
  STAT handler entered late behind the hand's sprite (H-Blank already begun); a late entry now waits for a fresh
  H-Blank, a line later, and takes both records. The town water copy was kept inside V-Blank (`wa_run`).
- A lost battle outside the scripted ones crashed (black screen on the Color): the game over restart jumped to
  `start` without the console flag in A, so the Color ran as a plain Game Boy with Color-only writes. A restart
  (soft reset, game over) now goes through `restart`, which passes $11 on a Color, as the boot does.

### Audit (owner, 2026-12-03): unfinished paths
- Swept every source file for placeholders, "later" / "for now" notes, refusals and fallbacks, and compared the
  menus' item / spell / save rules, the vehicles and the talk / event ops with FF2's code. The one gap: the field
  spells Warp ("Dejon" in the translation, $D0) and Teleport ($E6) were refused in the Magic menu. Everything else
  matches FF2 (items: key items and equipment do nothing, spell books teach, Cottage only on the world map; saving
  only on the world map; every vehicle; battle Gear; talk op 8 is FF2's own no-op).
- Warp / Teleport now as FF2 (0E/AB75-AC15, A83A): only on a normal map (the world map: error sound); a map with
  00/9400 bit 7 set (towns, castles, the final dungeons: `FD_NOWARP` in the field's data bank) shows "There is an
  invisible energy field here, and you cannot warp!" and spends nothing; otherwise MP and 2 exp as every cast,
  FF2's words about the spell (a six-line window), the menus close and the field moves the party (`fld.s .back`,
  `f_warp`): Warp goes back level + 1 maps along the way it came (FF2 unwinds its map recursion; past the first map
  it reaches the world map), Teleport goes to the world map and leaves the caster HP / (16 - level), the level
  after this cast's growth, at least 1.
- Checked in SameBoy (test builds with pokes): Teleport (HP 1000 -> 62, MP and exp paid), Warp levels 1-3 from two
  maps deep (one map back, two, the world map), level 6 from the first map, the energy-field refusal; Color, plain
  Game Boy and SGB, strict checker 0. The full ROM's boot, opening and a battle round trip: strict checker 0 on all
  three.

### Owner, 2026-12-04: FF1's battle system folded in ("a true evolution of FF1's system")
- Work in progress on this branch (btl5.s, btl4.s, core.s): FF1's top window naming a spell during its cast (BG
  rows 24-26 shown on lines 0-23 by a scroll split), FF1's quiet message window (no window for what the numbers
  show: hits, damage, misses, defeats, "HP recovered"), gold CRITICAL! and "n HITS" labels as pop-ups over the
  target / attacker, the victory song started with "Won the battle!!", the enemy flash as FF1's.
- Fixed columns (owner: names, HP, MP and the ailment must not move with their length). The battle's party window:
  the name from x 72, HP current ending at 117, the slash at 119, the maximum ending at 137, MP ending at 151, an
  ailment's word from 121, in narrow 3-pixel digits (gfx.py N_DIGIT0 $D0-$D9, N_SLASH $DA): the window's 80 pixels
  hold a name and 9999/9999 and 999 only so. Everywhere: every digit one width (4 pixels, '1' included), and
  'current/maximum' (ui.s tx_cm) pads the maximum to four digits with a figure space ($DB), so the slash and both
  numbers keep their places on every row. The main menu's and Status's HP / MP lines use the narrow digits too
  (`tx_cmn`: 9999/9999 beside the label in 52 pixels), and the Words count. Checked with a save holding 1234/2000,
  301/330, 99/790 and 7/175 on Color / plain Game Boy / SGB, strict checker 0.
- Ailments as FF1's party lines: "HP/word" (owner: a slash between the HP and the ailment), the HP ending at 117,
  the narrow slash at 119, the word from 123.
- The top window as FF1's: it closes before an effect drawn under it (the first member stands there), always
  before the numbers pop, and stays closed for the action's other targets (btl5.s `bb_dn`); held 60 frames
  (BB_HOLD). Crash fixed on the way: btl5.s called vwf.s's `vb_bit` in bank 2 straight from bank 64 (RST $38 and a
  wiped stack); btl5.s has its own copy (`bb_bit`).
- FF1's party moves (owner's FF1 items 22-24): the party walks in from the right before the first command
  (`bs_walkin`: each member who can move from x 160 + 8k, 2 px a frame, the walking pose every 4 frames); the dart
  (`bs_step` 2 frames of 4 px, `bs_back` 4 px a frame); members flinch when hit (knocked back 8 px, sliding back a
  pixel a frame while the number pops: `bs_flinch` / `bs_flslide`, not for a heal or a MISS); escaping, the members
  who can move turn round (mirrored sprites: `bs_flip`, OAM X flip with the columns swapped), a step sound, a
  moment, then run off to the right 3 px a frame (`bs_runoff`); the fallen and the stone stay.
- Low HP's colour on the main menu (owner: it did not cover the whole number): the Color picks a cell's palette per
  8x8 cell and the main menu's lines sit half a row down, so the digits shared cells with the name above and the MP
  below and the last line drawn won. With the party's accents (acc_a 1, Color) a cell holding white and accent ink
  now keeps the accent palette and shows its white as the accent's colour 1, made white (gfx.py ACC_SETS 'pink':
  shadow, white, pink; vwf.s `vw_mx` / `vw_mix`, letters drawn row by row there: `vw_gslow`). The Status screen's HP
  takes the low-HP colour too. The rotation tables moved to bank 2 $7600 (bank 2's code had reached $7000).

### Owner, 2026-12-04 (later): every item of the list finished, FF1's battle history read through
The owner's list ("dead portraits, a 1 px portrait outline as FF1 / FF3, the victory theme late, FF1's quiet
messages and critical / heal pop-ups, the enemy flash as Dawn of Souls"), then FF1's whole battle history (git log
of tools/gbn) compared with FF2 item by item:
- One swing per hit (1-8) with its slash / burst on the target, the hit count after the swings (aefcf56).
- The target's name in FF1's window while choosing: at the bottom for upper targets, at the top otherwise; SELECT
  hides it for the battle (cfb1d8d).
- The command window drawn before the member steps forward; Run never remembered; no command hand over the names
  (e8e2c29).
- Battle string lookups guarded: an id past its table reads an empty string, and an empty string opens no top
  window (8568262). Items and weapons used in battle are named in the top window. The Gear window's names fit:
  condensed labels, wide names condensed (8aaf5a0).
- The target hand at the picture's first inked column, in its middle rows (the bosses' real left edge, dfb329f).
- FF1's spell ripple, on the target monster only (by element). It is prepared a slice a frame, so no frame runs
  long: DMG and Color timings equal the build without it (3d7aa1d).
- Dead members' own portrait darkened in grey, stone members' in grey (the plain Game Boy: washed out), toads the
  frog; FF2 drew a grave mound and a frog (status.s `portrait_id`, vwf.s `vw_ptake`, c4e7765).
- FF1's black outline on the portraits, Color only (src/ol.s). Each portrait's see-through pixels next to the
  figure, and its gaps, turn black, as six 8 x 16 sprites in VRAM bank 1 made at build time (gfx.py `ol_tiles`).
  While outlines show, the hands are two 8 x 16 sprites. Off when the menus hand back to the field, a battle or the
  title. The plain Game Boy's and SGB's windows are black, so they have none (FF1's rule). Limit: the ring stops at
  the 24 x 32 box (430865b).
- Victory theme: checked in SameBoy. The song is requested 6 frames before "Won the battle!!" shows (bs_vsong ahead
  of the message, since fc4f113).
- CRITICAL! as FF1's (b486c58), a line under what it would cover. It used to sit right above the damage number and
  touched it, and with a critical the hit label's word went into OAM 32+, behind the attacker's sprite (only the
  "1" showed). Now:
  - a member's "n HITS" sits left of its head, right-aligned;
  - CRITICAL! goes a line under the hits label, or under the number (moving with it) when there is none;
  - whatever lies over a member's sprite takes the first sprite slots (OAM 0-7): the labels when a member attacks,
    the number when a member is hit (btl4.s `b4_pnum` / `b4_phits` / `b4_pcrit`).
  Checked on Color and the plain Game Boy, strict checker 0.
- FF1's "It wouldn't have any effect." on the menus' target window (1992acb). A Cure, Potion, Antidote, ... the
  member cannot take now shows FF1's words in place of "On whom?", with the error sound, until a press or 1.5
  seconds (magic.s `tg_refuse`, `tg_msg`). Battle keeps FF2's rule: Cure on a member at full HP is allowed there,
  since casting raises the spell's level.
- Checked and kept as FF2: "Had no effect" for an attack that cannot reach the back row; monster abilities named
  with their level ("Self-Destruct 3", 0C/ACF3). FF2 battle items come from each member's own item slots, not the bag.
- Checks: the release ROM (boot, prologue) and test builds (battle 1 and the Grenade fight, the Items target
  window), strict checker 0 on Color, the plain Game Boy and SGB.

### Owner, 2026-12-04 (last): appearance flashes, numbers, targeting, saves, the inn, battle ailments
- **Shown a frame early (the owner's universal bug).** `vbl_done` is a sticky flag: a V-Blank that passed while a
  screen loaded leaves it set, so the `wait_frame` meant to apply a new LCDC (`vb_lcdc`) returned at once and the
  new screen was drawn under the old settings for a frame. The title showed the finished FANTASY II, then blanked
  and slid in. `wait_vbl` now waits one more V-Blank when a switch is pending (core.s), for every screen that
  switches this way. Checked frame by frame: the title's rows go up only after the switch.
- **The party walked in twice.** `bs_open` slid the party to its places and `bs_walkin` then sent it back past
  the edge and walked it in again. Now only `bs_walkin` brings it in; members who cannot move start at their place.
- **Damage numbers on members** sit left of the sprite, right-aligned (FF1), with CRITICAL! right-aligned under
  them. Before, they lay over the figure: on the plain Game Boy a sprite further left wins, so MISS and numbers
  were cut by the member. Monsters' numbers are kept within the screen (btl4.s `b4_pop`, `b4_pcrit`).
- **Targeting monsters by direction**: up / down / left / right go to the nearest monster that way on the screen
  (the distance that way plus twice the distance across; a fight's back row left out; btl2.s `bs_tdir`). With none
  that way, FF2's own steps: up / down through the list and to all, left / right to the members.
- **Saving faded twice** (the redrawn file list, then the message): the list is now built under the message, one
  fade (save.s, `scr_hold`).
- **A loaded file started at sea**: nothing wrote the party's world position. FF2 copies $42, $27, $28 to $6018,
  $6010, $6011 when saving (0F/DA8F); the save now does too. Files saved with earlier builds keep their old
  position: save them again once.
- **The inn**: FF2's inn event ($14) walks the party into the bed, tints the map blue for the night ($E8), gets up
  and leaves the room (to the town): being sent outside is FF2's. Our night (fade, pause) ran before the walk, so
  nothing happened in bed. It now runs at the script's $E8: fade to black, a pause, back in FF2's blue, then the
  party gets up (evx.s `ev_night`).
- **Battle ailments on the party lines**: only status 1 (Venom, Blind, ...) was named. The battle's own status 2
  (Poison, Sleep, Silence, Paralysis, Confusion, Tiny) is named now too. FF2 cures those at a battle's end (the
  poisoned member healed on the map is FF2's Poison; Venom stays). FF2 writes Poison, Silence, Paralysis, Confusion
  and Forgot in narrow tiles ($D0-$EE) that are our narrow digits, so Poison read "01234"; they are spelt in our
  letters at build time, Paralysis and Confusion as "Numb" and "Dazed" to fit (build.py `NARROW_WORDS`).

### Owner, 2026-12-04 (night): the Bestiary list, the suspend prompt
- **Bestiary list would not scroll down**: its secret-code check (UUU DDD LLL RRR) answers "completed" with carry,
  and a wrong first press ended in `cp b / ret nz`, which leaves carry set for any press above Up's bit: Down. Every
  Down redrew the list in place instead of moving. The wrong-press path returns with carry clear now (`bst_code`);
  the code still completes (checked: 128/128).
- **"Continue from the suspend point?" dark and frameless** (owner's photo, Pocket): the title fades out before the
  prompt, and the prompt went straight to `sv_ynq`, which redraws in place without a fade, so the window stayed at
  black: text and frame black, only the gradient showing. The question fades in first (`t_show`), and it is drawn in
  the suspend point's own window colour (its Config bytes and rewards, SUS + $300, as loading it sets them).
- Strict checker 0 on Color / plain Game Boy / SGB for both screens.

### Owner, 2026-12-05: the Gold windows change the frame
- Owner: "the gold window reward is not actually changing the window border, it changes the colour; anyone can do
  that. Change the border, but keep white text white." The reward no longer touches the window colour (Config's
  stays the player's). It swaps the windows' frame tiles (ids $F7-$FE) for FF1's ornate gold frame (FF1's
  `cert.py` design redrawn in `gfx.py GOLD_*`): on the Color in the accent palette's gold (its line colour 3 gold on
  every accent set), on the plain Game Boy / SGB in four shades. Letters stay white. `gw_frames` (menu.s) loads the
  frame set on every screen build and Config change; `win` gives frame cells the gold palette (`gw_fa`).
- Checked with the reward on: Extras, Bestiary, main menu and its sub-screens, name entry, battle windows, on Color,
  plain Game Boy and SGB; strict checker 0 on all three.

### Owner, 2026-12-05: "ensure the game is beatable start to finish" (sweep)
- Every trigger-tile event entered from its real cell (scratch `sd/tsweep.py`, `dbg6.py`, `dbg7.py`, boosted party,
  monsters cleared): the Dark Knight's capture (event 6, map $6B -> the dungeon $6D), Cid's death (map $72 -> $73),
  the Emperor's first defeat (event 7, map $B1: the three battles, Fynn's celebration, the soldier's news, Hilda),
  Pandaemonium's entrance (map $EA -> $ED), map $D7's, the opening's (map 0, done once). Every one runs to its end.
  The two that seemed to stop were the driver's: its party was wiped (game over, as FF2), and teleporting to event 7
  without Hilda's and Gordon's Fynn switches (5, $0F; set by normal play) leaves the people the script moves hidden,
  as on the NES.
- The world map's special places, each from its cell with the key item: the crystal rod (Mysidia's tower opens,
  map $92), the Leviathan (script $16, map $BD), the Sunfire (event 6, the Dreadnought docks), the wyvern (event 2,
  flies the party to its entrance). Earlier checks stand: all 26 scripts against the NES, every person's routine,
  every key-item follow-up, all chests and exits, all 254 battles, the ending.
- Known, not blocking: FF2 draws the Dreadnought flying (launch, docking, explosion: 03/A5B8, A62F, A71B) with
  sprites; the GB shows these three as screen shakes (switches and positions as FF2's).

### Owner, 2026-12-05: Extras, Bestiary, Config as FF1's (its latest branch)
- Owner: "make the options, Bestiary, everything in the extras menu identical to its appearance in FF1 on the
  latest branch - that includes the reward appearance like the gold windows." Reference: FF1's
  `tools/gbn/src/extras.s` / `loc.s` on `claude/compassionate-bell-bo3yq2`, its screens captured side by side.
  FF2's own letters and window frame stay (the approved mock-up design); layouts, contents, availability and page
  structure follow FF1.
- **Extras** (`src/best.s`, RAM `src/extras.s`): FF1's list (header window with the gold title, Sound Test,
  Bestiary, then Certificate / Arena / Boss Rush once earned) and FF1's Sound Test page. The Codes and Rewards
  entries are gone, as in FF1: the codes live in Config's Game page, the reward is given in the world.
- **Bestiary**: FF1's list (title and count, thirteen a page) and FF1's entry page: the monster's picture from the
  user's ROM (`best.pictures`, bank BPIC_BANK, loaded into tiles above the text's at `vw_cap`, its palettes into
  BG 4-5 on the Color, `bp_hook`), small monsters beside a stats window (HP, MP, Attack, Defense, Evade, M.Def),
  large ones (bosses, the Emperor) over a one-window summary (HP, Attack); Weak / Resist / Absorb below. Left /
  Right step through the monsters met, A opens the detail pages (FF1's header + body windows; FF2's Strategy
  pages with their heading), B back to the list.
- **Certificate** (every monster met): FF1's layout (the party's names, the time, the gold frame); SELECT switches
  the Gold windows on / off (the frame swap of the earlier entry, every window); A asks for the Game Boy Printer
  ("not connected", as FF1 without one).
- **The reward in the world** (FF1's Collector's Ring from Cornelia's greeter): once the Bestiary is complete, an
  Altair townsperson by the entrance (person $66, always there) gives FF2's Ribbon (`rb_talk`, best.s; the words
  are a new system message, `dtext.GIFT_MSG`); a full bag: FF2's "can't carry any more" message, given next time.
- **Config** (`src/cfg.s`, its own bank CFG_BANK 66; `src/config.s` keeps the colours, volume and cursor memory in
  bank 1): FF1's pages. Config: Battle Speed, Text Speed, Volume, Controls ▸, Window ▸ (the Color), Game ▸ (once
  the Sound Test code is in). Controls: B Dash, Cursor (Remember / Reset), Auto Retarget. Window: Window Red /
  Green / Blue, Gradient, LCD (after the Konami Code), Return to Default (window colour, gradient, LCD). Game:
  Gil (Normal / 2X / 4X / 8X), Growth (Normal / 2X / 4X), No Encounters. FF1's look: the page's name in gold in
  the header, Title Case labels from row 5, white values at the right, a ▸ glyph (`gfx.PAGE_ARROW`) for pages;
  A or Right opens a page, B returns with the hand on it, B on Config leaves. New for FF2: Volume (master volume,
  NR50, kept as ext_page + 15 = steps below full; applied by `cf_vol` on every screen build and when a file or
  the suspend point loads) and B Dash (CF_FLAGS bit 3 stops the field's dash). Not taken: FF1's Modern MP (FF2
  has no charges) and the plain Game Boy's Window Black / White (FF2's portraits share those shades): on the plain
  Game Boy / SGB there is no Window page, as on FF1's SGB.
- Checked on Color, plain Game Boy and SGB: every page, page in / out, each setting changed, Return to Default, the
  codes, Volume in NR50, the Ribbon given once; strict checker 0 on all three (Config tour, Extras / Bestiary tour);
  `rammap.py` 0 overlaps.

## Owner, 2026-12-05: plain Game Boy / Super Game Boy readable on the original screens

Owner: "Ensure that the DMG/SGB graphics and palettes on all screens are readable, and would appear well on an
original display, not just an emulator screen. Take account for the small size and poor lighting conditions."

Method: every screen captured on the plain Game Boy and the Super Game Boy (title, intro, name entry, field
in castles / towns / shops, the world map at several places, dialogue, every menu, Config, Extras, Bestiary,
battle phases) and viewed through a simulation of the unlit DMG-01 screen (its four olive shades with the
contrast squeezed to about 3:1, the pixel grid, a little smear). Rule taken from it: whatever must be found
at a glance (the party, people, text, coasts) never relies on dark grey against black or on two neighbouring
shades alone. Found and fixed:

- **Field sprites** (fdata.spr_shades, fld.s fp_obp): people's and the leader's clothes came out dark grey,
  the same shade as most floors, forests and grass, so only their faces showed (the party all but vanished in
  forests). Sprites now use no dark grey: black outline, clothes light grey, skin / white white; a light
  outline colour becomes dark grey at least.
- **Battle members** (btldata.party_obj): the 16 x 24 members were mostly dark grey on the black battlefield.
  Now light grey and white, split at their palette's largest brightness gap (stone members a flat light grey).
  Monster pictures keep all three shades (large enough for detail; their rims are light).
- **World map** (fdata.world_levels, sgb2): by brightness alone the light grassland and the sea fell in one
  shade: on the plain Game Boy coasts showed only by texture, and on the Super Game Boy both were blue (the
  one world colour for that shade). Shades now by role: the sea light grey with white waves (SGB blue / white),
  land dark grey (SGB green), the mountains' rock light grey, the brightest colours white (snow, sand). The
  Color's world map is unchanged (byte-identical captures).
- **Title** (title.s): the greyed Continue and the (c) line were dark grey on black; light grey now (still
  dimmer than New Game's white). The shared title art is untouched; only FF2's plain Game Boy palette.

Checked and kept: menus / dialogue / shops (white text on black windows, light grey labels; SGB black or blue
windows with white text), name entry, Config, Extras / Bestiary lists. Strict checker 0 on plain Game Boy,
SGB and Color (cold boot through field, menus, world map, a battle, a shop; title / Extras / Config);
`rammap.py` 0 overlaps.

## 2026-12-06: walking playthrough (in progress)

Owner: "Start a walking playthrough to the end, fixing bugs along the way, graphical and otherwise." The party
walks every step from New Game (scratch harness: a planner over FF2's map, tile-property, entrance and event
data from the ROM, real presses in SameBoy, random battles fought); events, keywords and items are given the
way a player would. Walked so far: Altair, Gatea, Paloom / Poft, Salamand, Bafsk, Semitt Falls, Kashuon,
the Dreadnought, Deist (Pendant, Wyvern Egg, the spring), the Lamia Queen in Altair, the coliseum, Paul,
Hilda's rescue, Fynn retaken (Gottos), the keywords Mysidia / Book of Ultima / Mask / Ekmetoteroes and the
hidden door. Found and fixed:

- **Talk Items list** (dlg.s): long key-item names ran into the second column; one column now.
- **People after a battle or a menu** (fld.s `f_keep`): the port reloaded the map's people after every battle
  and every menu; FF2 re-inits the map (0F/D07B) without its people load (0F/D083), so people an event hid or
  moved stay so. Visible as the Lamia Queen's fake Hilda standing again in the weapon shop's only doorway after
  the fight (the party could not leave). Cleared on the world map (it has no people), so a world battle does
  not leave the next town empty.
- **Map nesting deeper than 8** (fld.s `.ent`): the port refused to enter a map when 8 were nested; FF2
  recurses on the CPU stack with no such limit. The White Mask's route (Kashuon, the hidden door, the
  tunnels to $55 / $56) nests 15 deep, Pandaemonium 11, the Mysidian Tower and the Mysidia cave 10. Now 16
  (`F_DEPN`); the stack (`f_stk`, 48 bytes) stays in the suspend point's $DF00 block, and the per-map arrays
  that are rebuilt on every load (`f_tk`, `f_tn`, `f_props`) moved to HRAM $FFE0 to make room. The GB stack's
  low water mark over the walk is $DFA8, clear of the block's end ($DF79). Strict checker 0 (Color / DMG / SGB).
- Walked on: the White Mask (14 maps deep), the statue's Kashuon switch, Big Horn and the Black Mask, the
  Doppelganger in the Mysidia cave.
- **Back rows never recomputed** (btl.s, round end): FF2 reruns its back-row rule (0B/9A30) at the end of
  every round (0C/AC13), so once the front row falls the back row can be hit; the port ran it only at the
  battle's setup. With the front row gone, Fight's target choice found no monster and Down (FF2's own loop
  at 0B/A76E) spun for good: the game froze (Red / Yellow Souls in the Mysidia cave). Found by the walk.
- Walked on: the Crystal Rod (the Mysidia cave nests 10 maps).
- Walked on: the Leviathan, Richard joins, the Roundworm, the ship, the Mysidian Tower (the Rod at its door),
  the three mages, Minwu breaking the seal.
- **Map nesting deeper than 16** (fld.s, save.s): the Mysidian Tower nests 17 (its Ultima room behind Minwu's
  door): at 16 the door reloaded the same floor, people Minwu's event had hidden came back and blocked the way.
  FF2's own limit is its CPU stack ($20 at 0F/CAC1: about 44 maps). Now 40 (`F_DEPN`), the stack moved out of
  WRAM (no room left) to cartridge RAM bank 0 `F_STK` = $B800 (on only around each push / pop; Extras use
  $B500-$B7FF from the title only); the suspend point carries a copy (`SUS_STK` $B480, mark 'S' '3' at $B4F8;
  older suspend points are not offered, since the field block's layout changed). Checked: suspend at depth 17,
  stack cleared, soft reset, Continue: all 17 levels back.
- **Richard's name blank** (gfx.py `wide_names`): the English NES build stores the guest's 7-letter name as six
  codes of its own ($E0-$E5, drawn on six tiles there); our proportional font had no glyphs for them, so menus,
  battle and dialogue showed nothing. Those codes now get glyphs spelling the name from the translation
  (insert.py `WIDE_NAMES`), two narrow letters sharing one 8-pixel glyph (one in its condensed form in the
  regular font).
- Walked on: the four crystals and the Book of Ultima (FF2's event then puts the party outside the tower).
- Walked on: Hilda in Fynn (the Cyclone), the Pendant to the mirror (the wyvern hatches), the wyvern from the
  world map (its four special cells around the island at 74,72), the Cyclone's 12 floors to the Emperor and
  the battles with him (event $07), back to Fynn.
- **Measured: choosing Fight takes 15 frames on the Color** (B back to the commands 16), at double speed. A
  profile in SameBoy (scratch build of the core with an instruction histogram per bank:pc, switched on and
  off between frames) shows the whole battle text screen drawn again when only the left window changes
  (commands -> names): letters 25% (each drawn twice on the Color: ink and shadow), the gradient's line
  interrupt 14% (it waits for the H-Blank from the line's start), the row loop 13%, the gradient list rebuilt
  9%, tile checks 5%. Without the gradient: 11 frames. Not yet fixed. On the way, `vw_gsafe` (vwf.s): with
  the party's accent colours on (`vw_mx`) a letter now takes the fast path unless a cell it touches holds ink
  of the other kind (pictures identical).
- Walked on: Cid in Paul's house (map $80, his talk sets $6004 = 4: the airship is the party's, event $19),
  the ship to the canoe crossings and on foot to Poft, the airship to Palamecia (landing on its castle cell
  with the wyvern carried enters $62BE = entrance 18, veh.s as 0F/C7C0), the pit in the castle's first room
  (event $13: map $3F, then $73) and the castle's floors. No game fault on the way; the walker learnt to back
  out of one-wide corridors when a person comes the other way (Paul's house) and to cross the world map leg
  by leg along a full search (the ship's place kept).
- Walked on: Leon's event at the top of Palamecia's castle (map $7C, he joins), the Jade Passage (world
  entrance 29, open after Leon's event), Pandaemonium to its last floor (map $F9), the Emperor (event $0F:
  battle $7E, his dissolve), the ending in Fynn's throne room (entrance $FF: map $FF, the party in the middle
  of its red carpet, the pillars and thrones off to the sides as on the NES), the epilogue, the 18 credits
  pages and THE END. No game fault in the story; the walk is done from New Game to THE END.
- **The Color's fades lost the gradient** (ui.s `fade_out` / `fade_in`, new `gr_fsc`): both switched the
  windows' gradient off, so every screen change on the Color (menus, sub-screens, the title's pages, the
  ending's credits) showed one frame of the windows in their full flat colour, then faded flat. Now the
  gradient fades with the screen, as FF1's (owner, 2026-11-23: the gradient is the windows' colour): each fade
  step copies the line list with every colour scaled as pal_upd scales the palettes (>> level, components
  masked) into the other list page and shows that. Fading out goes a level at a time from the list shown into
  the page not shown, so a page being played is never rewritten; fading in scales the new screen's list, and
  from the second step on (the page then being played) the copy starts in the middle of a frame, behind the
  lines drawn, and runs ahead of the next frame's lines: no band where old and new colours meet. Black: no
  list. A next list the fade darkened is dropped (`gr_next` 0). Checked frame by frame: credits pages, the
  main menu opening, Items and back, the menu closing to the map.

## 2026-12-07: the Fight redraw, the flinch scaled

- **Fight / B in battle (owner: instant).** The bottom windows were drawn again whole on every change
  (display list for both windows, three CRC checks, the renderer, 240 bytes to VRAM): 13 frames to the names
  window, 16 back. Now (`btl2.s bs_wup`, `vwf.s`): the party window's cells are kept as shown when what it shows
  is unchanged (`bs_ph`: a Fletcher check of who is in, names, ailments, HP, MP, accents, the windows reaching
  column 8; its texts are then not even built: `bs_wparty` draws the frame, `bs_wptxt` the texts only when
  needed); the kept cells given back in one pass (`vw_kpre`); the commands / names side taken from a two-slot
  cache in cartridge RAM bank 1 when its display list and tiles match (`vw_lget` / `vw_lput`, RAM on only
  around each access); only columns 0-7 copied to VRAM when the party is kept; no V-Blank wait when the same
  windows stay (the hand and the target's window follow in the same frame). Color: the names window 1 frame
  after the press, hand and target window 3; plain Game Boy 3 / 5 (was 13 / 16). The zombie-mode test moved
  to the outlines' bank (bank 2 full). Tools (scratch): an instruction trace in the SameBoy core (bank, PC, SP)
  and inclusive per-routine costs from it.
- **Flinch by damage (owner).** A member's knock-back and its slide back (1 px a frame) are 8 x damage / max
  HP pixels, rounded up, 1 to 8 (`bs_flamt`): a glancing blow 1 px for one frame, a blow of the max HP or more
  (one that kills from full health) the old 8. Checked on the same hit with max HP 9999 / 3000 / 1000 / 600 /
  450 / 400 / 30: 1, 1, 3, 5, 7, 8, 8.
- Strict checker 0 on Color / plain Game Boy / SGB; RAM map 0 overlaps.

- **Cartridge RAM banking check at boot (owner, after asking whether the bank-1 cache passes Lot Check).** The
  cache keeps to rule 2.3 (RAM on only around each access; the strict checker's battle goes through Fight / B)
  and the saves are in bank 0, but a Game Pak whose RAM does not bank (a flash cart set to 8 KB) would make
  bank 1 the same memory as bank 0 and the cache would overwrite file 1. `title.s t_ramchk` (first thing in
  `t_boot`): each bank's byte at $BFFF kept, a marker per bank written and read back, the bytes put back; on a
  mismatch a window "This Game Pak's save memory cannot be used with this game. Please check the Game Pak."
  and nothing more. Checked in SameBoy with the header's RAM size patched to 8 KB (message on Color / plain
  Game Boy) and as built (straight to the logo).
- **Header title "FINAL FANTASY 2"** (owner; 15 characters, the most a header with the Color flag holds).

## 2026-12-07: opening the main menu from the field (slowdown audit)

- **Black frames between the field's fade-out and the menu's fade-in** (owner: no needless slowdowns). Measured
  as frames at fade level 4 from the press: Color 38, plain Game Boy 54. Now 12 / 23, every picture identical to
  a full draw (snapshot against full draw at each step of a menu tour; the tour against the build before: 0 of
  38 shots differ on the Color).
  - **Snapshot** (`ol.s ms_save` / `ms_rest`, cartridge RAM bank 2): once the main menu has faded in, its tile
    images, cells, attributes and the renderer's row state are copied out; opening it again from the field
    puts them back (only when the menu's display list hashes the same, `ms_tee`). The Color copies the tiles
    by H-Blank DMA. `ms_save` runs after the fade-in, not in the black.
  - **Gradient line lists cached** (`ol.s gq_look` / `gq_store`, bank 3, 8 entries by their window records and
    ramp): `gr_build` takes a list it has made before.
  - **Renderer**: `vw_skip` walks a row by pointer (the cells' tiles marked, the kept cells checked and
    copied in one pass); `vw_sig` walks the display list once per row, its CRC inline; portrait rows kept with
    the rows below them (`vw_pdo`).
  - **`vram_copy` on the Color**: 16-byte-aligned copies with the LCD on go by H-Blank DMA when the source is
    ROM bank 0, cartridge RAM or WRAM bank 0 (never switchable ROM: the music's timer interrupt switches ROM
    banks; a first version read it and garbled a portrait).
- Checked: battle on the Color (a forced battle's round, every shot clean), strict checker 0 on Color / plain
  Game Boy / SGB (it caught a Color-register read on the plain Game Boy in `ms_rest`: fixed), RAM map 0
  overlaps (new HRAM `gq_init` / `gq_vic` / `gq_slot` at $FFDD-$FFDF).
- Left on the plain Game Boy's 23: the renderer's row checks (~66k cycles), putting back 186 tiles by CPU
  (~56k), the music, restoring the shared tiles. Next: the return to the field and the sub-screens.

## 2026-12-07: back to the field from the menus (slowdown audit)

- **Closing the menus** reloaded the whole map: its tile set, the cells, the people's pictures. Frames at fade
  level 4 from the B press: plain Game Boy 30 -> 9, Color 10 -> 7, SGB 2.
  - **The field's VRAM kept** (`ol.s fs_*`, cartridge RAM bank 4: the header's RAM is now 64 KB; old 32 KB
    saves still load, `t_ramchk` checks all 8 banks). While the field fades out (`fld_fadeout`'s frame waits),
    `fs_step` copies tile images $8000-$9BFF and the cells (Color: and their attributes from bank 1) in
    H-Blank bursts (4 bytes a line on the plain Game Boy, 8 on the Color's double speed, 16-byte chunks in
    V-Blank) while the screen is still showing. The plain Game Boy and SGB finish the rest with the LCD off
    once the screen is white / masked (`fs_rest4`; switched off only inside V-Blank). Not on the world map,
    not while the place-name banner shows.
  - **Put back** (`fs_rest`, called by `map_load`) when the map and position match the copy: tile images and
    cells by `vram_copy` (H-Blank DMA on the Color), or LCD off in V-Blank on the plain Game Boy; then
    `fld_gfx`'s tile set, `shared_load`, `fld_drawall` and the people's pictures are skipped. Everything else
    (people, palettes, SGB colours, water, reflections) set up as before.
- Checked: closing with the copy against closing with a full reload (poke `fs_ok` 0), across walking steps and
  a second menu cycle: Color and SGB identical, plain Game Boy one person's walking frame (timing). The menu
  tour against the build before: Color 0 of 38 shots differ; plain Game Boy / SGB only where the test's
  presses landed on other frames (the same screens when driven one press at a time). Strict checker 0 on
  Color / plain Game Boy / SGB; RAM map 0 overlaps (HRAM $FFD7, $FFF8-$FFFE).
- **The world map too** (`wld_load`): its tile set and cells put back the same way, its water's step and pending
  lists kept (the lists hold only what changes, so the tiles must stay at their step); the key also holds which
  of map / world map the copy is of. Frames at level 4 closing the menus on the world map: plain Game Boy
  25 -> 11, SGB 19 -> 5, Color 11 -> 7. Checked against a full reload while walking: tile data and cells
  identical at every water step both runs reached (Color / plain Game Boy / SGB); strict checker 0.
- **Super Game Boy packets timed by the frame counter** (`sgb.s sg_rdy` / `sg_stamp`): a screen's colour packets
  went out 4 frame waits apart, so a load with no frame waits in it (a menu built, a map put back) left them
  all for the fade-in, the screen masked black meanwhile. A packet now goes once 4 V-Blanks have passed since
  the last (the frame counter), or 4 ticks (the old count, for the encounter transition, which holds
  interrupts). Black frames measured from the picture: opening the main menu 40 -> 28, closing it 18 -> 6
  (world map 19 -> 7). Checked: boot, the intro battle, a field battle's transition and colours, strict
  checker 0 on Color / plain Game Boy / SGB.
- **Super Game Boy packets by the music timer** (`sgb.s`): the V-Blank count stops while the LCD is off and froze
  the queue through LCD-off loads; packets are now spaced by the music timer's ticks (`tm_cnt`, counted in
  `timer_int`, LCD on or off; 5 ticks = at least 4 frames), or 4 frame waits while interrupts are held (the
  encounter transition). Long loads send the next packet as soon as its time comes (`sgb_pump`: the main menu's
  build rows, its snapshot copy, the field's put-back copy); the pump never counts frame waits. The all-palette-0
  attribute packet is skipped when it is already in force (`sgb_atr`).
- **Plain Game Boy / SGB menu snapshot copied with the LCD off** (`ol.s ms_loff`): once the screen is white /
  masked (fade level 4), the main menu's tiles go back with the LCD off (switched off only inside V-Blank)
  instead of in H-Blank bursts.
- Black frames now: opening the main menu plain Game Boy 23 -> 21, SGB 28 -> 26 (from the picture), Color 13;
  closing plain Game Boy 9, SGB 8 (mask, the map's colours, unmask: the SGB's 4-frame packet spacing is all that
  is left), Color 7. Checked: strict checker 0 on Color / plain Game Boy / SGB, RAM map 0 overlaps, the menu tour
  against the build before (Color 0 of 38 shots differ; plain Game Boy / SGB only people standing elsewhere after
  the faster close), SGB boot and intro.
- **The main menu's rows rebuilt straight from the snapshot** (plain Game Boy / SGB; `vwf.s vw_sgall`, `ol.s ms_fast`):
  the renderer's row signatures are now built in one pass over the windows and display list (`vw_sgall`, replaces
  the per-row `vw_sig`), so a drawing knows at once whether every row is as stored; when the main menu's snapshot
  went back and all 18 rows match, its cells take their last tiles back in one sweep (no per-row skip work), the
  copy of the snapshot runs unrolled with the LCD off, and the LCD stays off until the menu is built (`scr_show`
  switches it on). The field's put-back copy (`fs_save`) also leaves the LCD off at level 4. `memcpy` / `memset`
  8 bytes a pass. The Color keeps its own path (its copy is H-Blank DMA, already short). Measured from the picture
  (frames until settled / black or white frames): plain Game Boy 38 / 25 -> 34 / 21, SGB 31 / 25 -> 28 / 22, Color
  28 / 12. Checked: menu tour against the build before (Color 0 differences; plain Game Boy / SGB: people standing
  elsewhere on the field after the faster screens; the Order screen's first A press, which the build before
  dropped, now taken), renderer state (cells, tiles) the same after the menu, Items and Equip, the place-name
  banner (its code moved to `ol.s`'s bank: vwf.s's bank 2 was full), strict checker 0 on Color / plain Game Boy /
  SGB, RAM map 0 overlaps.
- **Every faded menu screen built with the LCD off** (plain Game Boy / SGB, `ui.s scr_show`): once the fade has reached
  white / the SGB mask, the LCD goes off (inside a V-Blank) for the build, so its tile copies no longer wait for
  H-Blank. Sub-screens open about a frame sooner on the plain Game Boy (Equip 43 -> 42, Status 47 -> 46), two to three on
  the SGB (Equip 29 -> 27, Status 36 -> 33). Most of what is left is the renderer itself (letters, tile checks: about 26
  frames of full CPU for Equip). Checked: strict checker 0 on Color / plain Game Boy / SGB, menu tour against the build
  before (SGB 0 differences; plain Game Boy only the same people-on-the-field shots as before).
- **Chest messages with English grammar** (owner, 2026-12-07; `grammar.py`, `dtext.py CHEST_TEXT`, `dlg.s` codes $06 /
  $08): "Inside the chest, there was a Potion!", "... was an Ether!", "... were Eye Drops!", "... was Masamune!", "... was
  500 Gil!". A table in the names bank (`NAME_GRAM`, built from the English names) gives each item its form: a / an
  (by sound: an Hourglass, a Unicorn Horn), plural "were" with no article (Eye Drops, Hermes Shoes, gloves and
  gauntlets, Clothes), "was" with no article for unique and proper names (Excalibur, Masamune, Defender, Icebrand,
  Yoichi's Bow, Egil's Torch, the Goddess's Bell) and mass nouns (Garlic, Spider Silk, Sleep Grass, Mythril, the
  armours). The names keep the ROM's casing and icons, as in the menus. "Inside the chest, there" is wider than a line,
  so "there ..." starts the second line, and a name too wide to follow it (measured in the real letters at build time:
  Diamond Breastplate, Sulfuric Acid Bottle, Mythril Armor) goes on the third. The monster chest (message 76) uses the
  same words. Only the native port: the NES patch keeps FF2's own wording. Checked on the Color and the plain Game Boy
  with chests set to each kind of item, gil and a monster chest.
- Translation review (owner, 2026-12-07): `tools/ff2/textdoc.py export OUT.xlsx` writes every line of FF2's English
  (script/ff2 JSON: dialogue, events, system, battle, names, monsters, ending; the native port's own texts: menu strings
  in src/*.s, item descriptions, Bestiary notes, chest / gift messages, keyword-memory names and places) as one sheet
  per area, a stable ID per row; `check IN.xlsx` lists the owner's corrections and any changed codes, `apply IN.xlsx`
  writes them into their sources (textdoc_apply.py: each checked against the text it replaces). The sheet goes to the
  owner only (build/text, never committed). On "Please reinsert": apply, rebuild, the full regression.
- Next: the sub-screens' renderer time, other transitions.

## 2026-12-08: the save-memory check never stops the game (owner's ModRetro Chromatic)

- **Owner's report:** on a ModRetro Chromatic the boot showed "This Game Pak's save memory cannot be used with this
  game. Please check the Game Pak." and nothing more: a dead end. Cause: since the field copy moved to bank 4 the
  header asked for 64 KB of cartridge RAM ($0149 = $05), which few Game Paks and flash carts give; a cart with 32 KB
  repeats its banks from bank 4 on, so the old check (all 8 banks, any mismatch -> stop) failed.
- **Header back to 32 KB** ($0149 = $03, as FF1's native build). The working copies moved into banks 1-3: the field's
  VRAM copy to bank 1 (`ol.s FS_BANK`), the battle window cache to bank 2 $AE00-$AEFF (`vwf.s LC_BASE`, after the menu
  snapshot $A000-$ADFF), the gradient lists stay in bank 3. Bank 0 keeps the saves, the suspend point and the map stack.
- **The check counts banks instead of judging** (`title.s t_ramchk`, `core.s ram_nb`): markers written to banks 3, 2,
  1, 0 and read back from bank 0 up; `ram_nb` = how many leading banks hold their own marker (0-4); only those banks'
  bytes are put back. Every cache asks `ram_nb` first and is simply not used when its bank is missing: the field copy
  (`fs_init`, bank 1), the menu snapshot (`ms_on`, bank 2), the battle cache (`vw_linv` / `vw_ln` / `vw_lput`, bank 2),
  the gradient lists (`gq_look` / `gq_store`, bank 3). Fewer banks only means the old, slower paths (the menus reload
  the map, the battle rebuilds both windows): pictures the same.
- **No dead end:** with 8 KB the game plays and saves as normal; only a Game Pak with no save memory at all gets a
  window ("This Game Pak has no save memory, so the game cannot be saved. Press the A Button to play anyway."), and A
  or START goes on to the title.
- Checked in SameBoy with the header patched to 32 KB, 8 KB and none: `ram_nb` 4 / 1 / 0, new game, field, menus and
  a battle on Color and plain Game Boy; the warning only with none. Menu tour against the build before; strict checker
  0 on Color / plain Game Boy / SGB; RAM map 0 overlaps.

## 2026-12-09: scrambled portraits and battle text left behind (owner's report)

- **Owner's report:** "sprite corruption" on the save screen, on Maria and Guy when inspecting equipment, and battle
  text not cleared. All three reproduced on the build sent on 2026-12-08 (57307a21) and fixed.
- **Portraits (Equip slot list, Save's "Data will be written" question):** an in-place drawing (`scr_quiet`, no fade)
  compared a portrait's rows with the copy `smap_keep` makes at `scr_new`, i.e. the screen *before* the current one
  (`vw_kept` is 0 then, but `vw_pdo` still read the copy). Equip's slot list after the main menu, or Save's question when
  A is pressed on a used file without moving first, then skipped or mapped portrait cells by the main menu's tiles.
  `vw_pdo` now reads the current cell when `vw_kept` is 0. The typing snapshot (`ty_snap`) goes through
  `smap_snap` (core.s: the copy without touching the outline / attribute state, `sk_cp`); `ty_speed` moved to dlg.s
  (bank 2 full).
- **Battle text left behind** ("The monsters strike first!" leaving letters under the next message): the kept
  party-window check (`vw_ksig` mode 0) hashed only windows / texts wholly on its side of column 8; a full-width
  message window crossing it was not counted, so the old text's cells were kept. Windows that cross the column now
  make the check hash all texts (`.wside` / `.dside`).
- Checked: Equip of every member with the slot list, back and member switching; Save (file screen, question at once and
  after moving, both answers, saving over a file); the strike-first message; on Color and plain Game Boy. Menu tour
  identical to the build before on both; Fight / B redraw frames unchanged (Color 2-5, plain Game Boy 5); strict
  checker 0 on Color / plain Game Boy / SGB; RAM map 0 overlaps.
