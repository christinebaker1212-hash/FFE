# FF3 for the Game Boy Color: the native engine

Owner (2026-11-22): **"Using the lessons learned from Final Fantasy I GB's branch, continue native
translation of FF3 until 100% native code is achieved."** As for FF1 (branch
`claude/compassionate-bell-bo3yq2`, `docs/ff1-native.md`): FF3's engine is written by hand as
native Game Boy Color code from what the disassembly (everything8215/ff3; the annotated source
`build/ff3/src_gb`, generated from the listing and the user's ROM, never committed) says each
routine does. Only *data* comes from the user's ROM at build time. The recompiled build
(`tools/gb3`) stays available until the native one reaches parity.

## Rules
- Nothing game-specific in the repo: every byte (maps, tiles, palettes, text, stats, scripts,
  songs) is read from the user's ROM when the build runs (`tools/gb3n/data.py`).
- Game rules exactly as on the Famicom (formulas, RNG use, encounter rates, AI, events).
- Screens as already approved for the recompiled build (`docs/ff3-gb-status.md`), the owner's
  standing requests built in from the start: Select menu (Options / Suspend; B + Select changes
  the walking member), suspend points, menus shown complete with fades (no half-drawn windows,
  no white flashes), condensed names in lists, dialogue paged at sentence / speaker boundaries
  with natural line breaks, music checked against the owner's NSF (never committed).
- Lot Check designed in (`docs/gb-release-checklist.md`): Color only with the warning screen,
  LCD off only in V-Blank, VRAM / OAM in their windows, cart RAM only around save accesses,
  soft reset, memory cleared at boot.
- 0 lag frames: one engine frame per GB frame, the picture written natively.

## Verification
- Data decoders checked against the NES (cynes) RAM / CHR of the same scene
  (`/tmp` scripts in the session; the checks will move into `tools/gb3n/check.py`).
- State checks: the NES and the native build with the same inputs, FF3's game state block
  ($6000-$7FFF layout kept where the save and the checks need it) compared at checkpoints.
- Pictures: SameBoy / mGBA screenshots of every screen; lag: Gambatte lagcheck.

## Milestones
1. Boot, a normal map from the ROM's data, the party walking (passability), camera, sprites.
2. All maps loaded at run time, the world maps, triggers (exits, doors, stairs, treasure),
   NPC objects, the event script interpreter, dialogue.
3. Menus (main, items, magic, equipment, status, jobs, order, save, Select menu / suspend /
   options), shops, inns.
4. Title, prophecy, new game (names), the story scenes and cutscenes.
5. Battle (formations, the approved layout, commands, jobs, magic, summons, items, AI,
   animations, rewards, capacity, levels).
6. Vehicles (Nautilus, Invincible, chocobos, ...), music and sound effects, the ending.
7. Parity checks over the whole game, Lot Check pass, release.

## Data (FF3 formats, as decoded in data.py)
- Map properties: 16 bytes, 02/A000 + 16 id (02/B000 for the second set): byte 0 bits 5-7
  tileset, bits 0-4 start x; byte 1 bits 0-4 start y (bit 5 gil chests 16-31, bits 6-7 water
  animations); byte 2 title; byte 3 fill metatile (outside 0-31); bytes 5-9 palettes (general
  palettes 00/9100, /9200, /9300: BG 0-2, OBJ 2-3); byte 10 song; byte 14 treasure set.
- Layout: id 00/8A00 (00/8B00 from world 2), pointer 11/8000 + 2 id (page low 5 bits | $80,
  bank $11 + top 3 bits), RLE (bit 7: value, then count) into 32 x 32 metatiles.
- Tileset (8): 01/A380 + $200 ts: TL, TR, BL, BR tile ids (128 each); 01/B180 + $80 ts:
  palette per metatile; 01/B500 + $100 ts: 2 property bytes per metatile; metatiles $80-$FF =
  copies through 3A/93C1 (triggers).
- Properties byte 1: bit 7 trigger (byte 2 high nibble = trigger type, fix:E669 table), bit 6
  random battles, bits 0-2: 0 stairs, 1 / 2 floor level, 3 impassable, 4-7 bridge.
- BG tiles: subset id 00/8C00 (00/8D00 from world 2); 00/8E00 + 16 id: 8 block pointers
  (bank 3 + top 3 bits), block lengths fix:DF00; menu window / font 0D/B700 (144 tiles at $70).
- Map character: 0E/8000 + $100 job (16 tiles); its colours 00/9690 + 4 job.

## Progress
- 2026-11-22: milestone 1: `tools/gb3n/data.py` (map properties, layout, tileset, palettes,
  BG / character tiles; checked against the NES RAM and CHR of map 181: layout, metatiles,
  attributes, properties, palettes and tiles identical apart from FF3's run-time trigger ids
  and water frames), `tools/gb3n/src/main.s` (boot on a Color with double speed and cleared
  memory, the map drawn into a 16 x 16 metatile BG ring, d-pad walking one metatile in 16
  frames with FF3's passability rule, the entering line queued and written in V-Blank, the
  character sprite), `tools/gb3n/build.py` (`build/ff3n.gbc`; `--map ID --world W`).
  Then: walking frames and facing from fix:DC1A / DC2A (attributes converted to CGB OAM).
- 2026-11-22: milestone 2 started: every map packed at build time (`build.py pack`: 3 map
  groups x 256 ids = 768 entries of 64 bytes: layout / tile set banks, tileset, start, fill,
  title, song, flags, the 32 NES colours; 244 distinct layouts 16 a bank, 59 BG tile sets 4 a
  bank, the 8 tilesets, the walking characters; 1 MB ROM). `load_map` (cur_grp / cur_map)
  copies the entry, layout and tileset tables into WRAM bank 1 (FF3 rewrites trigger tiles at
  run time), the tiles into VRAM and the palettes through NES_RGB. Checked: maps 1, 6, 12, 20,
  40, 60, 100, 181 (castles, towns, shrine, field, crystal hall, cave).
  ROM banks: 8 tilesets, 9-11 map entries (group 0: world 0 / props 02/A000, group 1: world 1 /
  props 02/B000, group 2: worlds 2+ / tables 00/8B00, 00/8D00), 12-27 layouts, 28-43 BG tiles,
  44 characters + frames.
- 2026-11-22: triggers: ids given at load as 3A L3A_91C8 (tiles $60-$63 / $70-$7C, per tile
  and per type counters, TRIG_T / TRIG_O from 3A/921F / 923F); fix:E669 types: 0 exit to the
  previous map, 1 exit to the world, 4 entrance, 5 door (shown open, metatile $7E), 6 locked door
  (the unlock flag comes with events), C-E impassable, F event (scripts later). A map stack
  (group, map, x, y; 16 levels) as FF3's nested `map main` calls ($29 / $2A / $48 pushed).
  Map loads during play keep the LCD on (FF1 lesson): palettes black in V-Blank, tiles by
  general-purpose DMA 64 blocks a V-Blank, the view through the queue two rows a frame, then the
  palettes. Checked: town house door in and out (map 6 -> 7 -> 6).
- 2026-11-22: world maps: tilemaps decoded at build time (06/9000.. row pointers + RLE, fix:CCBB /
  CC47) into ROM banks 48-63 (worlds 0 / 1 share one), world tilesets (L3A_8F43: common
  metatiles 0-63 + the world's 64-127, attributes, properties), tiles (FDDC6: 0A/8C00 + 0A/9400 +
  $400 (w & 6)), palettes (L3A_9091), entrance destinations (00/8800, 00/8840). Groups 3-7 =
  world 0-4 (`build.py --group 3 [--x --y]`); coordinates wrap at 256 on a world map. On foot:
  impassable when property 1 bit 0 is set (fix:C65D mask 1); entrances (property 1 bit 7,
  property 2 bit 7 clear) enter map 00/8800 + id of the world's map set, the world position
  pushed. Checked (PyBoy state + pictures): world 0 walking, castle entrance -> map 78 ->
  exit -> back on the world map at the entrance.
- 2026-11-22: NPCs (`src/npc.s`): object blocks in FF3's layout ($7000 / $7100 -> N_OBJ / N_OB2),
  lists from 2C/8000 (map properties byte 4), npc switches (save block $6080, new-game values
  00/B600), speeds (01/9E00 / 9F00), graphics ids (00/9400 / 9500) and the three graphics
  formats of FDF41 (converted at build time), the animation frames (3B/B41A), FF3's random
  movement (one npc a frame, fix:FE00 random table), npc passability (L3B_B110 / B0C5: party
  destination, tile, z-level, other npcs), frame selection by movement type, priority halves,
  the party blocked by npcs (fix:E3F1, marks them touched). Sprites 3 pixels up as FF3 (party
  too). Checked against the NES (map 6 entered through a poked entrance trigger: elder and
  the two flower pots; NPC graphics slots of map 181 identical to the NES CHR RAM).
- 2026-11-22: dialogue (`text.py`, `src/text.s`): every string of the four dialogue tables read
  from the English ROM, the NES layout (26 columns) undone into paragraphs, laid out again for
  the GB box (owner's request: pleasant pages): 18 columns, 4 lines a page, paragraphs balanced
  (fewest lines, least ragged), whole paragraphs / sentences per page, a sentence longer than a
  page split at a clause; the box in the window layer at the top (20 x 6), cut at line 48 by an
  LYC interrupt, tiles above sprites; a page turns on any button (fix:ECAB).
  Events (`src/event.s`): A in front of a person (fix:EA26 / E494; it turns to the party), its
  script (2C/8200 / 8400: conditional blocks on the event switches, dialogue ids -> $0740),
  the event script (2C/8600; banks 2C / 2D copied whole), one command a frame while the party
  stands (fix:D219, $FE repeat of the previous command): npc commands (move / face / show / hide
  / animation), party moves / facing, dialogue ($F0 / $F1), event and npc switches, items
  ($E7 / $F6, "Can't carry anymore."), gil, HP / MP restore, exits / entrances, waits, end.
  Checked: map 6, the elder Dahn's two pages.
- 2026-11-22: treasures and trigger events: per-map treasure / trigger lists (10/A000 / A200 by
  map properties bytes 14 / 15), chests opened at load by the treasure switches ($6040, all on
  at a new game), A on a chest / hidden treasure (fix:E917 / F549: contents 01/9C00 / 9D00,
  arrows x20, inventory 3C/937E, gil chests by item price 10/9E00, switch toggled, the chest
  redrawn open, messages $0101 / $0102 / $0150 / $0159 / $0176), locked doors (Thief: unlocked
  flag $6021, $017A, else $0103), type-F trigger tiles (2C/8880 scripts, 3C/9274 switch update,
  then the tile's own passability), map titles (byte 2, t8200) when a map comes up; dialogue
  codes {02} / {18} item names (icons and leading blanks dropped), {03} price, {05} gil.
  Checked: map 181 chest (Potion), the cave's trigger scene.
- 2026-11-22: new game state computed at build time as 3A L3A_8E76 (GAME_BANK $5400). Field
  main menu (`menu.py`, `src/menu.s`), owner's mock N5B / N6: party window (name + Lv, job name
  condensed from the ROM's names, HP cur/max in the status colour of 3C/95D7: green / orange /
  pink, MP of the 8 levels in 3-px digits with slashes), commands (t8200 $0131), Gil / Capacity
  in small digits, guest window; FF3's hand (fix:D5EB, tiles $E4). It is the window layer over
  the whole screen with the menu palettes (fix:E1BC) in CGB palettes 4-7: the field's BG map,
  tiles and palettes 0-3 are never touched, so opening / closing is one frame with no white
  flash and no palette change on exit (the owner's three recompiled-build complaints). The
  stack moved to WRAM 0 (the menu canvas is in WRAM bank 2).
- 2026-11-22: the walking character from $600E (graphics: toad / mini / job, fix:DD2D; colours
  3A/9050 incl. the Onion Knights' per-slot colours); B + Select = fix:F72C (next living member);
  Select menu (owner's decision): Options (Battle Speed = FF3's message speed 1-8, Music / Sound
  Volume 0-7) and Suspend ("Create a Suspend Point and return to the Title?" Yes / No: the save
  block, the place and the map stack to cart RAM bank 1 with the RAM enabled only around the
  copy, then a restart). The boxes are the window layer at the top cut by LYC at the box's
  height (the field and the party stay visible below). Module code now placed one after the
  other in bank 0 by build.py (`engine_src`), RAM sections after.
- 2026-11-22: character select (3D/A6B4), Status (mock S5: labels from t8200 $0147, condensed
  where the mock has them, values as 3C/8998: level / job level + 1, EXP, to next level from
  39/80B0, HP / MP, the 5 stats $6117-$611B, attack $6123 + $6128 with multiplier $6121 + $6126,
  hit % (3C/89DE), defense $612D x $612B, evasion $612C, magic defense $611F, magic evasion
  $611E; toad / mini 1), Order (3D/A696: battle row $620F toggled). Found: general-purpose
  DMA ignores the low 4 bits of the source address (tile data must be 16-aligned).
- 2026-11-22: Item menu (`src/item.s`, mocks S1 / S2): the inventory one item a row (icon from
  0D/B500 in VRAM bank 1, name, count), 13 rows scrolling; A marks, A again uses, A on another
  swaps (3C/9FA5), B unmarks / leaves; use (3D/A033): prompt from t8200 $5B + n in a top box,
  the item's row, a party window (name, HP in the status colour), the member hand; effects:
  Potion 30 / Hi-Potion 120 (3D/A4B5 power: base + base * (random / 2) / 256, x 3, one target;
  FF3's random table walk fix:C711), Elixir (HP / MP to max), Phoenix Down, the status cures
  (stone, toad, silence, blind, poison), Luck Mallet (mini toggled); a member the item does
  nothing for asks again (as 3D/A13C). Text decoder: t_open shared, a canvas target for menu
  messages. Later in this menu: the trash can, Midgard Bread, the Otter's Head, spell items.
- 2026-11-22: Magic menu (`src/magic.s`, mock S3): name + Use / Swap / Item (words from t8200
  $36), 3 levels a page ("Lv n  MP cur/max", 3 slots: the $6207 bit masks laid out as 3D/A2B4,
  written back as 3D/A1C9); Use: the class check (per-item job masks precomputed from 30/9400
  class bytes and 00/8900, 35/B8FD), MP of the level, the caster's status, then the field
  spells of 3C/9971 (Cure 42 / Cura 125 / Curaga 180 / Curaja 220 or full on one, Life, Life2,
  Heal, Soft, Blindna, Poisona, Toad, Mini) on one member or all (left / right; the healing
  multiplier job level / 32 + level / 16 + spirit / 16 + 1, divided by the living targets:
  3D/A466 / 3C/9B7A), MP - 1; Swap (3C/96F5); Item (3C/9897, $016B / $016E). Later: Exit /
  Warp / Sight.
- 2026-11-22: FF3's equipment recalculation 31/AA16 (battle algorithm $05) written natively
  (`src/equip.s` eq_calc: hand types, weapon type, element-boost bits (FF3's bug kept: cleared at
  31/AF16), the 5 items' properties 30/9400, stat bonuses +5, mod. stats capped 99, hit
  multiplier / %, Monk / Karateka unarmed attack, bow + arrow, dual wield, shields, absorbed /
  weak elements, evade multiplier / %, defense, status resistance, magic evasion / defense ->
  $611C-$612F; FF3's zero page as HRAM Z_xx, its $7400 buffer as WRAM). Check: on the new-game
  party it reproduces FF3's own $6110-$612F byte for byte. Equip menu (mock S4): name, Attack… /
  Defense… (from t8200 $3E), the 5 slots (empty: t8200 $DD-$E1), Remove Equipment (3C/9DA2),
  taking items off (3C/9D68, "inventory full" $016B), the slot's inventory items (3C/9C3C: class
  check, the weapon combination table 3C/9D4B, arrows up to 20, "Can't equip." $016F), values
  recomputed after every change.
- 2026-11-22: Job menu (`src/job.s`, owner's choice J1): name + job, Capacity; the open jobs
  (crystals: fix:F38A) one a row (condensed name, job level, CP cost), 12 a page (left / right);
  CP costs as 3D/AD85 (nibble differences x 4 - job level, at least 0); the checks of 3D/AE23
  (minimum level, no equipment, capacity) with their messages; "Change jobs?" (A); the change as
  3D/AB8F (CP paid, job level / EXP swapped through $6210, base stats and MP growth of the new
  job, its level table replayed level by level 3D/AC31: stats + amount and MP + 1 capped at 99,
  mod. stats = base, current MP at most max), values recomputed. FF3's bank $39 copied whole
  into JOB_BANK. Menu messages up to 4 lines.
- 2026-11-22: Save menu (`src/save.s`, owner's choice V1; on world maps only, as FF3): the three
  files (lead member, Lv, save count) and the chosen file's party, "This erases old data." Yes /
  No, FF3's slot format and checks (3D/AE5C / AE97: $6019 = $5A, the byte-sum complement in
  $601A; the world position as FF3's view corner), the save count as $7F38-$7F3A, "Saving is
  complete.", then "You can turn the power off now." (no RESET on a Game Boy); cart RAM bank 0,
  enabled only around each access.
  Bank 0 was full: the menu modules (menu, Select menu, item, magic, equip, job, save) now run in
  their own ROM bank CODE1 (80), entered by a bank-0 far call; the small tables they read are
  generated next to them (menu.py code_data: palettes, digits, the hand, command words, job-name
  tile counts, EXP table, class masks, the GB-only words); tiles come from MENU_BANK through a DMA
  helper (vcopyx); bank-0 routines that switch ROM banks (text, npc graphics, the walking
  character) restore the caller's bank (rbank). World maps: their BG tiles $70-$FF are map
  tiles, so the full-screen menus load the font there while they cover the screen and put the
  world tiles back on closing; the dialogue box / Select boxes on world maps use a font copy in
  VRAM bank 1 (no npcs there) and the menu window palette (the world palettes have none); the
  hand moved to sprite tiles $10-$13.
- 2026-11-22: the boot screens (`title.py`, `src/title.s`): a suspend point first ("Continue from
  Suspend point?" Yes: restored and erased); the prophecy (t8000 0 / 1 from the ROM, unwrapped
  and laid out as 8 GB pages of up to 8 centred lines of 18, broken at sentences; each page
  fades in (the text colour only), holds 3 s or until a button, fades out); the load menu (New
  Game, Battle Speed (FF3's message speed, left / right), the three files as on the save screen,
  the chosen file's party; a file loads into the save block and starts on its world map at its
  position); New Game: the name entry (t8200 $21 grid, ten letters a row; FF3's rules of 3D/B895:
  six letters, A types and then confirms, B backs up into the previous member, no name like an
  earlier member's), then map 0 with world 0 at FF3's start position on the map stack. The LCD
  goes on once at boot with black palettes. `build.py` without --map / --group builds the real
  boot; with them the test start as before.
- 2026-11-22: Lot Check items: the Color-only screen on other models ("This Game Pak is designed
  only for use with the Game Boy Color(TM) system.", this project's TM glyph, LCD off in V-Blank,
  then halt; checked in PyBoy DMG) and the soft reset (A + B + Start + Select in the joypad read:
  cart RAM and sound off, the boot path).
- 2026-11-22: sound (`src/snd.s`; owner: "the music is horribly wrong. Reference and adapt this
  music", with the NSF). FF3's own driver (bank $36: 8003 update, 8925 music, 8B9D effects, the
  volume / pitch envelopes) written for the GB and run from the V-Blank interrupt; its variables
  keep FF3's layout ($7F40-$7FFF at $CC40-$CCFF) and the song data are read from four GB banks
  (81-84: FF3's bank $36 + one of the song banks $37 / $38 / $39 / $09, so the driver's NES
  addresses map directly). Output: pulse 1 / 2 -> CH1 / CH2 (duty, volume, period through a
  2048-entry period table; a volume change retriggers), triangle -> CH3 (a 32-step triangle
  wave, silent when FF3's linear-counter value is 0), noise -> CH4 (NES period -> the nearest GB
  NR43); the DMC voice only clears its key flag (FF3 only silences it). Checks
  (`tools/gb3n/sndcmp.py`, with the owner's NSF, never kept in the repo):
  - `state`: FF3's driver in the NSF (py65) and the GB driver (PyBoy) frame by frame from the song
    start: all 63 songs in the NSF identical over 900 frames (song $36 is not in the NSF). This
    found one bug (the DMC key flag).
  - `voices`: each voice alone, NES by libgme (`build/nsfrender`), GB by mGBA (test builds with
    env GB_SND_MASK = NR51), audio cut at each side's frame rate (NES 60.10 Hz, GB 59.73 Hz: the
    GB plays the same frames 0.6% slower) and the GB put through the Color's output filter
    (mGBA leaves it out; without it volume steps read as 60 Hz thumps). Pulses / triangle: the
    same notes and lengths (frames sounding on one side only: 0-5 per voice, pitch median 0
    cents); noise a little brighter (about +1-2 semitones of spectral centroid, the NR43 steps).
    (Found with it: the alignment lag must come from all voices, a silent GB window counted as
    misses, and the two frame rates kept apart, else the comparison drifts.)
  Music in the game: a map's song on every map load (property byte 10; bit 7: the song from
  conditional trigger script $38 + n at 2C/8870, as fix:E8DB; checked: map 10 -> $0C as FF3), a
  world map's song and sound effect from 3B/A027 / A047 by world and vehicle, event command $F8
  (songs, fade out, resume, stop, sound effects), song 1 on the prophecy and the load menu.
  `build.py --song N` builds a test ROM that plays song N throughout.
  Later the same day: the NES pulse sweep (rising / falling jingles, songs 48-53) runs in software
  for both GB pulses (divider, reload, mute rule; the period's high bits kept from key-on as
  FF3's hold path writes only $4002 / $4006). `sndcmp.py voices` over all songs: pulses and
  triangle sound on the same frames as the NSF (a note's end differs by at most one frame: the GB
  driver runs from the LCD interrupt, a third of the way into its frame), pitch median 0 cents;
  sweep slides agree within the 2-frame measuring window. Fixed with it: the driver's bank
  writes went through the rom_bank shadow, so code in another bank (CODE1 menus) lost its bank
  when the interrupt returned; it now writes the MBC5 register directly.
- 2026-11-23: shops and inns (`shop.py`, `src/shop.s`), from talking to persons $E3-$FB / $E0-$E2
  (the trigger script loaded as FF3's $7B00). Shops as 3D/AF1F: buy 1 / 4 / 10 (FF3's discounts:
  4p - 104p / 256, 10p - 510p / 256), not enough gil, 99 a slot, a free slot; sell 1 / all at
  half price, key items and the toad / mini magic refused; FF3's cursor / confirm / error sounds.
  GB layout (windows sharing borders, as FF1's GB shop): message 3 lines (rows 0-4), a band with
  the choices (Buy / Sell / Exit, 1 / 4 / 10, 1 / All at FF3's columns) and the shop's name or
  How many? beside the gil (rows 4-7), the eight goods one a row (rows 8-15: icon, name, price at
  the right; the 135 names longer than ten letters drawn at build time in the condensed letters,
  banks 85-87) or the inventory to sell (scrolling, name : count). Inns as 3C/8E8D: cost = living
  members x 5 x the script's price, the question's pages in a box, Yes / No and the gil with its
  last page, gil taken (or "You don't have enough money."), HP restored, then the inn's event.
  Checked in PyBoy: buying (gil, inventory, discount prices), selling (75 Gil for a Potion),
  the inn (40 Gil, HP to max). Fixed with it: t_num printed every number in text as 0 (chest
  gil, prices); text code $04 (a price); menu strings ({0E}) unwrapped at 20 columns before the
  18-column rewrap ("You're carrying too much to buy more." no longer leaves "too" alone).
  Not yet: the shop's party sprites that show who can equip an item; the fat chocobo ($FC-).
  Next: battle (its music comes with it), vehicles.
- 2026-11-23: **battle** (`src/btl*.s`), FF3's battle code ported routine by routine from the
  disassembly, the presentation native. Logic in CODE2 (bank 89), presentation in CODE3 (bank
  110), shared helpers in bank 0 (`btlbase.s`); build.py makes the bank-0 stubs for calls between
  the two banks (A passed and returned). Done: encounters (map / world rates and groups), init
  (monster set and counts, slots, character / monster properties, equipment 31/AA16, strike first
  / ambush / back attack), FF3's target cursor (32/9A1C: the 2 x 4 grid per formation), monster
  AI (31/A732 with the special-attack scripts and target rules), the attack order (34/9777 with
  FF3's quicksort), the turn loop (34/8074), Fight (35/A104 knight cover, 30/9E8A + 31/A000: hits,
  evade, elements, crits, damage, drain, weapon statuses, two hands), magic (31/AF77 and all 57
  attack effects, reflect, the magic messages), the action script (34/8FF7 with its RAM effects:
  text buffer, status merges, near fatal, monster deaths' experience and slots), poison, the
  battle-over check, victory (35/BB49: experience, gil, capacity, drops, job and character level
  ups), the save back, rows, the inventory consolidated, defeat -> the start. Presentation: the
  battlefield and party column (owner's layout), one full-width message window for FF3's five
  message windows (the target after the attacker behind an arrow, long texts wrapped), damage
  numerals as sprites, monsters removed when they die. **Checks** (`btlcmp.py ID --turns N` /
  `--end`: the NES from build/ff3/cave.state with the same party and seed, A pressed on both):
  battles $04 / $08 identical after two turns (all battle state, the RNG counters included),
  battle $10 (monster spells killing three members) after one turn, battle $04 to the field:
  the save block $6000-$63FF identical. Not yet: Item / Magic / job commands for the members,
  run / escape actions, confusion / sleep actions, bosses' graphics, back attacks, the walk-in,
  attack / spell animations (a pause for now), summons' animations.
- 2026-11-23 (later): battle commands Item (35/ADAF: FF3's hand / inventory grid, swaps with the
  two-hand, shield and arrow rules, items used with their targets) and Magic (35/B648: the spell
  list from the learned bits, X for spells the job can't cast, MP per level) in the owner's tall
  list window; the job commands (jump, terrain, peep, scan, steal, buildup, sing, scare, cheer)
  and their actions, run / escape, asleep / paralysed / confused members; bosses (2A/8000
  tilemaps, 2E/9068 graphics, 2E/8FC0 attribute data: Land Turtle as the NES), event battles
  ($F7), back attacks (mirrored battlefield, the party on the left), the battle's end (Fanfare
  with the cheer, Requiem). Battle code now in banks 89 / 110 / 111 with bank-0 stubs. Checks:
  battles $00-$04 end to end with the save block identical to the NES, $05-$08 the same defeat.
- 2026-11-23 (later): **vehicles** (`src/veh.s`, FF3 bank 3E): the vehicle in $600F, passability
  by vehicle, canoe / ship boarding and getting off (the ship parked), airships boarded with A,
  the ship taking off as the Enterprise, landing by FF3's landing masks, speeds, the vehicle and
  parked-vehicle sprites (0B/8800), the event commands $CA / $CB / $CE / $CF, the Invincible's
  inside (A beside it, B aboard). Not yet: the Invincible's sprite and jump, the Nautilus diving /
  surfacing, the floating continent's edge, lift-off / landing animations, the chocobo running
  off, the fat chocobo.
- 2026-11-23 (later): the Invincible (sprite 3C/8857, its jump 3D/B66F, parked with its shadow),
  the Nautilus diving / surfacing, the floating continent's edge (airships down to worlds 2 / 3),
  the fat chocobo (bank and withdraw, 3D/B383), monster-in-a-chest battles.
- 2026-11-23 (later): **cutscenes** (`src/cut.s`, bank CODE5 with NES bank 1F at $6000; data
  `cut.py`, banks CUTD / CUTD2): the crystal prologue ($DB, 1F/A326), the epilogue ($DC, 1F/B146)
  and the ending with the end credits ($DD, 1F/B5B6 / B94A), all as native code from the
  disassembly with FF3's timing. Kit: FF3's cutscene graphics directory (1F/A01B, its RLE
  sources decompressed at build time), palette sets (1F/B300) and fades (1F/A0E8 / A10A), its
  sprite list turned into GB OAM each frame (camera, culling, attributes), text pages re-laid out
  for the GB view (staff lines as they are, story pages wrapped at 18 from the script). The
  epilogue's pages scroll up through the 32-row BG ring (each row written as it comes into view);
  star scenes run at FF3's NES pace (2 frames an iteration, a V-Blank count). Ending: the land
  revealed from the middle, clouds, crystal, night / dawn / day, birds, flash; credits: the party
  (names, levels), the cast, 20 staff pages revealed from the edges, THE END over the stars; FF3's
  4-tiles-a-frame graphics pace kept so the credits keep the NES's timing (within 3%). Checked in
  SameBoy against the NES (cynes) frame by frame at key points.
  Next: the field effects ($D0 shake, $D1 / $E2 flash, $D2 / $D3 blue dusk, $DA dance, $E0 / $E1
  palettes), show / hide player and guest, the guest NPC that follows the party ($EE), the
  special animations ($EF: statues and the Saronia gate (map tiles + $602E, also re-applied on
  world 3 loads), explosions, Bahamut, the Invincible rising, the circling stars), then battle
  animations.
- 2026-11-23 (later): **field effects and the rest of the event script**: the guest NPC ($EE: it
  follows four steps behind on maps, onto the party's tile on world maps where the party waits
  for it; its graphics / colours; B talks to it), show / hide party and guest (C8-CD), screen shake
  ($D0), flash ($D1 / $E2), blue dusk and back ($D2 / $D3), map palettes ($E0 / $E1), people's
  dance ($DA), jumps / circle / spin (object commands A / B / E / F), special animations ($EF,
  `src/anim.s` in bank CODE6 with 3A / 3B / 3C tables at their NES addresses): explosions,
  statues and Saronia's gate (map tiles + $602E, re-applied on world 3 loads), the airship /
  boulder breaking up, cannon balls, the Enterprise landing, the Invincible rising, Bahamut,
  circling stars and lights, the spinning walker ($602F bit 6). World map: FF3's extra sprite
  graphics (3D/BDE0) and objects each frame (Leviathan's shadow, boulder, whirlpool, Hein's
  castle and Bahamut orbits, the floating continent overhead, the chocobo running off).
  Fixed: the parked-Invincible code had cleared OAM 4-27 on every map (people hidden on maps).
  Test hook (RAM, `tst_choc`): $D0-$E3 runs that event command, $F0-$FF special animation n.
  Next: battle animations, then the parity / Lot Check pass on the native build.
- 2026-11-23 (battle animations, `src/btlanim.s` CODE7, `src/btlfx.s` CODE8): attacks (FF3 33/A0C0:
  blades, blunt, claws, bare hands, bow + arrows, harp, boomerang, full moon, shuriken; the
  projectile vectors 33/BF5F-BFE4 with FF3's sine table, the angle to the target 33/A7A5, hit
  animations 0-5 with FF3's random calls), monsters' attacks and the hit on members. Whole battles
  with each weapon give the NES's save block (`BTL_POKE="6203=.. 6205=.." btlcmp.py ID --end`).
  Magic (34/8577, 33/BAFD): the black / white casting, the flight to each target, the spell's hit
  frames (06/8C00 lists, 00/9708 frames, 6 x 6 sprites). Item spells skip the casting as FF3 does
  ($CC set). **The 8 x 16 sprite mode**: FF3 shows up to 36 effect sprites next to the party's 24
  (NES: 64 sprites); the GB has 40. While a spell shows, the party's and the effect's 8 x 8 sprites
  are paired into 8 x 16 sprites (vertical neighbours of one palette), each pair's tiles composed
  (flips put into the pixels) from a WRAM 5 mirror of VRAM bank 1 sprite tiles into 64 slots
  (tiles $00-$7F, restored from the mirror after), staged in WRAM 6 and sent by GDMA in V-Blank
  (24 pairs a frame); least recently used slots are reused, the party's pairs kept while its
  sprites stay. Measured: the casting loop runs one step a frame as on the NES.
  Cross-bank stubs are 6 bytes now (`far_s`), which freed ~650 bytes of bank 0.
  Then: the special spells (kill, drain, quake, earthquake with FF3's random shake, meteo,
  tsunami, glare / explode flashes, enemy flame / blizzard / thunder with the party hidden as FF3
  does), the reflection wall, the post-spell split / brak2 / toad / mini (state as FF3: slots,
  experience counts), the monsters' pre-attack flash (attribute table by GDMA), the death /
  escape wipe (2F/BB94: diagonal, the new tilemap over the old), defend, cheer, scare, buildup
  (overload burst), jump (leaving / landing, $7E22), row changes, the party's escape, the victory
  cheer tiles (2F/A963). Fixed: numerals ($69-$75) and the hand ($76-$79) moved off the members'
  animation tiles (digits showed in victory poses). Parity: btlcmp `--end` identical (battles 0-4,
  weapon pokes). Then: the battle start walk-in (2F/B469); no white screen at a battle's start /
  end (the LCD stays on behind black, as the field's loads; the battle's window off at its end);
  summons (`src/btlsum.s`, CODE9 with bank 32 at $6000): FF3's casting, the party's palettes
  cycled / faded, the creature from 2A/9440 (size, place, palettes, layout) as 8 x 16 pairs with
  the party hidden (Leviathan 8 x 9 = 40 pairs), in / out; attacks done: chocobo dash / shake /
  kick, Ramuh's mind blast and bolts (the hit frames via 33/B943), Ifrit's healing light, Titan's
  clobber / stomp (FF3's random places) and earthen fury, Shiva's icy stare, Odin's protective
  light / slash / Zantetsuken (FF3's state: experience, slots cleared), Leviathan's demon eye /
  tidal wave (FF3's random shakes; the wave sprites still to draw), Bahamut's aura / rend.
  Fixed: the 8 x 16 mode's data had sat under the stack ($C800 down); its flags are in HRAM now,
  its sprite list in WRAM 5 and the tile mirror in WRAM 6.
  Then mega flare and the cannon with FF3's random places (32/85F8 / 8600, counter 0).
  Then hellfire / inferno (the monsters' rows, 34/86D2), and simplified GB versions of
  mesmerize (FF3: a line-by-line raster wave), diamond dust (48 drifting snowflakes) and
  cyclone (whirl sprites): all 24 summon attacks animate, with every random call FF3 makes.
  Remaining (visual only): those three in full, the tidal wave's waves, the flare wave's cloud
  (10/8BD5), the boss death, the split's fade-in.
- 2026-11-23 (Lot Check on the native build, `docs/gb-release-checklist.md`): `build.py --release`
  leaves out the test hooks (blocks marked `[TEST]`: tst_choc's event / animation runner, the
  forced back attack, btlcmp's seed). `lotcheck.py --game ff3 --release` on it: 13 of 13 (header,
  logo, checksums, flags, $FF padding: two world-map quarters of open sea are marked
  `uniform_data_N` in the .sym, no test pad / test symbols). `termcheck.py ff3` (now also the
  native engine's title / menu / shop text): 0 flagged. Items by section: 1 header: pass. 2 LCD
  off only in V-Blank (lcd_off waits for LY >= 144; battles no longer turn it off at all), VRAM /
  OAM / DMA timing (mGBA SGBRUN_LOTCHECK, see below), cart RAM enabled only around save accesses
  (save.s), save check with a message: as on 2026-11-22. 3 soft reset, memory cleared at boot,
  the Color-only screen: as on 2026-11-22; GBA: not checked (owner's hardware). 4 names: pass;
  colour: the CGB palettes are FF3's; no undisclosed code in the --release build.
  mGBA `SGBRUN_LOTCHECK=1` (sgbrun --cgb, 5000 frames: walking on the world map into an
  encounter, the battle to a defeat, the restart): LCD off outside V-Blank 0, VRAM writes in mode 3
  0, OAM writes in modes 2/3 0, OAM DMA / GDMA outside V-Blank 0, cart RAM on at a frame end 0, cart
  RAM accessed while off 0, palette writes in mode 3 0. Found on the way: after a defeat the game
  jumped to the boot with A not $11 and showed the Color-only screen (black) for good; it now
  restarts as the soft reset does. The release ROM's boot and title (3600 frames) under the
  checker found two general-purpose DMAs started after V-Blank had ended (vcopy right after a long
  V-Blank handler; menu_vbl's second 36-block copy): both now start only at LY 144-147 / 144-150,
  else in the next V-Blank. Then every counter 0 (52 instructions with cart RAM on: the boot's save
  check between its enable and disable). Not yet run under the checker: a spell / summon in the
  8 x 16 mode (its GDMA starts in its V-Blank handler, at most 24 pairs).
- 2026-11-28 (this branch, owner: "combine your efforts"): the engine moved here from
  `claude/vibrant-davinci-lc8boi`. Fixed from the owner's play: monster tiles $70-$7F showed the
  field font (FF3's 4 x 4 monsters sit at the bottom of a 4 x 6 slot over a cleared pattern table:
  the slot's tiles are cleared first); the V-Blank handler keeps the VRAM bank (an interrupted copy
  into bank 1 went on into bank 0); the command window's first column cleared (names showed
  through); damage numerals by side as FF3 ($7E4F the target's side by $7E6F, $7E5F the attacker's
  by $7E9A bit 7: a monster's hit on a member showed over a monster); the exit to the world map at
  FF3's place (00/8880 / 88C0 by $0730 = map property 11 or event $F9, fix:E2CE), not the New Game
  position; the earlier engine's name entry (picture, name, job, 9 x 5 letters, SELECT case, B
  delete, START OK; FF3's duplicate-name rule); FF3's screen wipes (`src/wipe.s`, CODE6): curtains
  closing / opening on maps (3E/D08C / D066), the world map's split sliding apart / together
  (3E/CF79 / CF9F), 3 lines a frame; the black is the window layer with palette 7 black, switched
  at the edges from the LY interrupt; the sound's frame at its own early LY interrupt while an edge
  is low on the screen (run at the edge, it held the V-Blank interrupt past the V-Blank). The
  Color-only message moved out of bank 0 (it was full). Mock-ups sent: main menu (FF1's
  arrangement), dialogue box (margin, typed text), battle commands over the HP side.
- 2026-11-28 (later): from the owner's play:
  - colour 0 of BG palettes 1-3 is the backdrop, as the NES PPU draws it (`build.py bd_col0`).
    The stray bytes at $3F04/8/C had shown as green blocks on maps and a green band round the
    dialogue box.
  - The main menu's command words were read with an 8-bit pointer step, and the table now crosses
    a page (Status / Order / Job / Save garbled); `jb_cost` indexed the same way.
  - The encounter transition draws the whole 16 x 16 metatile ring first (`ring_fill`): its twist
    and zoom showed stale cells beyond the 12 x 12 view.
  - The member steps forward for its command and back after (34/9940 / 99FD).
  - Damage numerals and MISS in FF1's bold digits with a 1-pixel black ring; sprite palette 3 is
    set for them (the hits' animations leave their colours there).
  - The prophecy as FF3's (3A/8726): NES-blue screen, lines faded in one by one with FF3's flicker,
    settling in grey. A, B or START ends it.
  - Name entry: START with no name types a preset (FF1's lists, read at build time, in four groups
    with Luneth / Arc / Refia / Ingus).
  - Mock-ups sent: main menu A / B (small letters only, spaced out) and the battle screen (commands,
    target, hits narrated in the left window, outlined numbers).
  - Open: the blue strip behind the party (not reproduced; screenshot asked).
- 2026-11-28 (polish pass, owner: "Nintendo level polish on all screens"; "don't stop until everything
  we have discussed is implemented"):
  - Menus rebuilt on one UI library in FF1's small font (`src/ui.s`, bank CODE11; a renamed copy for
    bank CODE13, `build.py ui13`): black letter shadow, FF1's hand rule (the fingertip just before the
    text, the finger on the line's middle), fades between screens, the windows' gradient and colour
    from Config. Main menu (all four members' pictures, nine commands: Item, Magic, Equip, Status,
    Order, Job, Save, Config, Suspend), Item, Magic (Use / Swap / Item; Exit, Warp, Sight with FF3's
    minimap), Equip (only what the job can wear; Optimize above Remove), Status, Job, Save and the
    title's file screen, Config (FF1's: Battle Speed, Text Speed, Volume, Controls: B Dash / Cursor,
    Window: Red / Green / Blue / Gradient, Return to Default; kept in cart RAM with a check), Extras
    (FF1's Bestiary with FF3's battle pictures, the Sound Test), shops / inns / the fat chocobo
    (`src/shp.s`), name entry (`src/nme.s`), the Select menu (FF3's: the next member).
  - Teaching magic: a bought spell is used on a member from the Item screen (FF3's rule).
  - Closing a menu on the field no longer flashes garbage; the map wipes keep their place.
  - Battle (the owner's mock-up): `src/btlvwf.s` draws the battle windows in the same small font.
    The battle code still draws its windows into the menu canvas; before a V-Blank wait finds it
    changed, each changed row is drawn again in the small font into tiles of VRAM bank 1 $70-$EF
    (staged in WRAM 4, sent by the V-Blank with the window's map once all are sent; a tile on screen
    is never rewritten: a changed cell takes a free tile). Strings that need more room than their
    cells (names, messages) are kept per row and squeezed (letter gaps dropped) to fit. Layout: the
    commands and the party list side by side (the member choosing or acting in yellow, HP current /
    max, below a quarter yellow, fallen grey; HP updated right after the damage numbers); while a
    target is chosen the left window names it and how many of its kind stand ("x4"), a member, or
    "All"; the action narrated in the left window (actor, "1 Hit" / "n Hits" in the label colour,
    "> target", the status); battle messages over both windows, wrapped by their width; at the
    battle's end the messages replace each other with no windows between (the victory flicker
    fixed). Item and magic lists in the tall window with full names, counts, FF3's icons (tiles
    $F0-$F6 per list), "Lv n  MP cur/max"; FF3's EXP / HP / MP tiles drawn as letters. Config's
    window colour and gradient apply in battle (text palettes 4-6 under the menus' line handler; the
    battlefield's palettes 1-3 put back each V-Blank). Config's Cursor: Remember starts each member
    on the command chosen last.
  - Fixed: a V-Blank wait inside a tile copy put the code bank back instead of the copy's source
    (the defend animation showed noise); the field's metatile queue could write VRAM after the
    V-Blank ended (40 checker hits on the way to the first battle): it now stops at LY 152 and keeps
    the rest for the next V-Blank. VRAM checker 0 over field, menus and battles.
- **2026-11-28, the owner's play (later):** fixed: main menu words past the command window's frame
  (wider window, Gil window below it); targeting an ally no longer needs the opposite direction to come
  back (left / right swap sides on a back attack); the members' steps forward / back smooth again (the
  windows' drawing waits while they move); no garbage at the battle's start and end (the gradient's
  window kept off until the windows are drawn); Config's Controls page reads "B Dash"; members at 0 HP
  fall (battle: the kneeling / fallen poses from FF3's status; field: the next standing member walks);
  world map tiles garbled after a transition (the metatile queue's H-Blank leftovers) and its
  passability (a bank switched under banked code); the party behind walls, roofs and forests (FF3's
  BG priority: `src/wipe.s pl_pri`).
  - **Menus without fades for simple actions** (owner: Lot Check, "far too many fade ins and fade
    outs"): Optimize, Remove Equipment, a slot's list and back, an item's use, the target window,
    casting, Swap and the Status screen's next member are cuts. `u_sout` keeps the shown picture (the
    pool's tiles, the canvas and its attributes in WRAM 6); the new view is drawn unseen (the canvas's
    V-Blank copy held); `u_cut` then moves every shown tile the new view rewrites to a free pool slot
    (one DMA per run of tiles, inside the V-Blank), shows the old picture through those slots, sends
    the new tiles and then the new canvas: the view changes in one step, never blank. Equip: left /
    right go to the member before / after (owner); the header picture is the member's again after an
    action (`u_k` was the fades' counter). Extras / Bestiary moved to bank CODE13 (room for the cut).
  - **The world maps' moving water** (owner: "use our animation logic from FF1, because that logic
    animates coastlines properly too"): `water.py` (build time, from the user's ROM) and
    `src/water.s` / `src/wsel.s`: FF1's method on FF3's common world tiles: the open sea (FF3's tiles
    $22-$25) in four bands of 4 lines, a pixel sideways per 16 frames each, in turn; the rivers
    (metatile 58, tiles $4C / $4D) and FF3's vertically animated tiles $26 / $27 downwards; every
    coast / bank tile's water pixels move with them (30 tiles), the land and the shore's foam still.
    Copy lists per step in banks 99-101 (a step's changes, and every slot at each step for after a
    load: the water keeps its step through battles and menus), sent in the V-Blank from the main
    loop's frame wait (bank 0's free space $3EC0 / $3F80, state in HRAM). Worlds 0-3; the undersea
    world has no open water. VRAM checker 0.
  - Battle (owner, later the same day): FF3's "Defeated the enemy!" is not shown (nor its wait);
    a monster's death is FF3's diagonal sweep at FF3's speed but to the pixel: the cells the edge
    crosses get tiles of their own each frame (the old picture with the pixels behind the edge
    cleared, built in WRAM 7 from a copy of the monster tiles, sent to free tiles $70-$FF in two
    sets), the free tiles' pictures put back after (`btlmsg.s mon_wipe`). The battle string buffer
    held 32 bytes and FF3's longest messages run to 51 letters ("Was ready to run and couldn't
    defend" ran into the next variables: "couldn&&&&"): it is 96 bytes in WRAM 3's unused $D180 now.
- 2026-11-29 (branch optimistic-archimedes):
  - Checked in SameBoy: 128199d's fixes (gradient records swapped in V-Blank: no line changes per
    frame on name entry; a held B no longer eats A; the Start menu's order; Order's rows). Main menu
    pictures at x 6 (front) / 14 (back): a pixel clear of the frame and the name.
  - **World-map passability** (owner: walked over mountains): `load_map` wrote the field's tables
    (M_P1, M_ENT, layouts: WRAM 1) into whatever WRAM bank the calling screen left (the title, menus,
    events); once something selected bank 1 again (the battle's return) the field read stale or empty
    tables. `load_map` and the main loop's frame wait (`water.s wa_vbl`) now select bank 1. Found
    with a SameBoy core hook (`SB_PCLOG` + `SB_PCBAD`: a PC reached with SVBK != 1) and a random
    walker (menus, Select, battles) checking every step against the ROM's property 1.
  - **Suspend** hung on a black screen: it jumped to `start` with A != $11, so the boot check took
    the console for a non-Color. And the suspend point was in cart RAM bank 1, which the 8 KB
    cartridge mirrors onto bank 0: it overwrote save files 1-2. Now bank 0 $B000-$B7FF.
  - **File screen** (owner: separation, per-file gradients as FF1): the files in one window's three
    parts with dividers (ui.py `divider_tiles`, from FF3's frame tiles), each part in its file's own
    window colour and Gradient (kept at cart RAM bank 0 $AC10 + 8 f with a check, beside FF3's block;
    loading a file makes it the windows' colour); "Empty" for an unused file. The gradient has four
    ramps now (`GR_BASE` / `GR_RMP` at WRAM 2 $D380 / $D300, `GR_WR` a ramp per window).
  - **Dialogue box** in Config's window colour with the gradient (`ui.s dg_*`, `wp_on` = 3): the
    box palette's colour 2 per line on lines 0-47 (palette 3 on maps, 7 on world maps), the map's
    colour back at line 48; flat with Gradient off.
  - Noted for the audit (all settled there): soft reset inside menus, the stack's room under ui.s's
    WRAM, the suspend point's check.
  - **Config** made beautiful (cfg.s): where you are in the title (Config > Window), pips for the
    speeds and volume, red / green / blue bars in their own colours with the number, arrows at the
    value at the hand, a help window for the row at the hand (ui.py CFG_HELP, bank CODE10); gauges stop
    at their ends; new glyphs $D0-$D4 in the menus' table only.
  - **Picture outlines** (FF1's): `src/ul.s` (bank CODE14 = 102), run from u_flush / u_cut: window-fill
    pixels touching a picture (4-neighbour) take colour 0; the cells get pool tiles of their own just
    above the canvas's slots, sent only when changed (per-slot sums in WRAM 5, dropped for slots the
    coming upload rewrites and at each u_cls) so cuts keep their free slots. Header pictures at x 10.
  - **Title / new game in the default window colour** (FF1's rule, owner): cfg.s cfg_defwin at the
    start of tl_flow; a file or a suspend point brings its own.
  - **Menu speed** (frames from the key to the final picture, SameBoy): opening 59 -> 50, back to the
    main menu 60 -> 41, Item 33 -> 25, Magic 50 -> 34, Equip 45 -> 33, Status 48 -> 35, Equip's next
    member 31 -> 31 but as a real cut (it had been falling back to the blanked-words path). How: the
    gradient paused while the screen is black between fades (gr_held), only the ramps in use faded
    (u_gnr), the UI tiles in one copy (menu.py lays them out at MENU_BANK $7000) and the pictures in
    one (WRAM 7 staging), 64-tile upload batches from line 145, the canvas waited for instead of three
    fixed frames, u_cut's moves found outside the V-Blank. Tried and dropped: the gradient's records in
    two interrupt steps (the handler's entry outlasts short H-Blanks). Left: the gradient's H-Blank
    wait (~25 % of the CPU on screens with gradients; bank 0 is full), text rendering.
  - **Shops: How many?** (owner): Buy goes straight to the goods; A on one opens a window in the
    menus' style (item, Owned, How many? with yellow arrows, Total in red when the gil is short): up /
    down 1, left / right 10, from 1 to what the bag (99) and the gil allow; the cost as FF3 prices a
    bundle (greedy 10 / 4 / 1, `shp.s sq_cost`). The goods' empty slots dropped from the list; the fat
    chocobo's refused deposit keeps its words; event $D8 (reset the game) through the soft reset.
    Selling too (owner): Sell goes straight to the bag; A on an item opens the same window (1 to the
    count carried, Total at FF3's sale price: the price x the count / 2, as its 1 / All; never red);
    A sells and FF3's "What will you sell?" comes back; FF3's 1 / All step is gone (All is the most).
  - **Audit (finished 2026-11-29)** on the release ROM: lotcheck.py 13/13; mGBA SGBRUN_LOTCHECK
    counters 0 over boot / prologue / title / new game (cart RAM on only in the boot checks); SameBoy
    VRAM checker 0 over menus, Config, the file screen, shops, battles, vehicles, the random walker
    and all three cutscenes. Fixed by the audit:
    - the suspend point checked by a sum ($B7FE); a file with FF3's mark but a failing check shows
      Damaged (red) and cannot be loaded (sbsh3 `C OFF HEX` writes cart RAM for the test);
    - u_grramp's ramp count before any u_cls;
    - boot clears WRAM banks 2-7 and HRAM too (only bank 1 was cleared; `main.s wram_clr` in the free
      rst area at $0000);
    - the cutscenes start out of greyscale (`cs_grey` was never cleared: the opening's crystal and
      staff could show grey on dark grey instead of FF3's blues on black);
    - the ending's reveal: its rows were copied into VRAM by the CPU after the V-Blank had ended (91
      writes in drawing time); now queued in WRAM 4 and sent by DMA in the V-Blank (`en_rowq`,
      `en_wdma`);
    - the opening's staff pages centred in the view as blocks; a page wider than 18 columns
      (DIRECTOR / PRODUCER) shows the role over the name; the end credits' member names centred over
      their level.
    Checked and fine: the soft reset everywhere (in Config, B registers first in SameBoy, which emulates
    key bounce with Start / Select bouncing twice as long, so Config closes and the main menu resets
    a moment later with the keys held: on hardware too, any game reacts to the first key down);
    the stack (watch on $C782-$C7C0 over battles, menus, the save screen and cutscenes: deepest
    $C79E, the music inside an interrupt in battle: 98 of the 126 bytes above ui.s's WRAM, which ends
    at $C781); the epilogue's scroll (its 32-row ring never overwrites a row in view); the airship's
    landing (only on grass; the Enterprise lands as the ship, from FF3's table).
    Left as they are: the gradient's H-Blank wait (~25 % of the CPU on screens with gradients; bank 0
    is full); the epilogue's pages are double-spaced when they fit in 18 rows, single-spaced when not
    (FF3's English text wrapped at 18 columns).
  - **Owner's report after the audit (2026-11-29): the first battle hung; the gradient still flickered on
    menu changes.** Both fixed:
    - The hang: the title's prophecy text is laid out in WRAM 2 $D800 (`PR_BUF`, "free at the title"),
      over the gradient's tables; the battle's gradient (`ui.s u_grbt`) set its window but not its ramp
      byte `GR_WR`, so the prophecy's letters stayed there: levels $F0-$FF, and level $FF is the frame's
      sound record, so the music ran a second time at line 136 with interrupts on, every frame wait
      returned after the V-Blank (LY 5-12), and `vcopy` (DMA only from LY 144-147) waited forever in
      the scripted Altar Cave battle (event command $F7). `u_grbt` now sets the ramp to 0.
    - The flicker, two causes: the fades rewrote the gradient's ramp (`u_grramp`, 64 colours) while the
      screen drew, so part of a window showed the new step and the rest the old; now built in a staging
      copy (WRAM 2 `GR_RMPN` $D280, count in `GR_RNEW`) that `wipe.s gr_vbl` copies in before the frame
      (a frame later when the palettes are also due, so their upload stays inside the V-Blank). And a
      race in the line handler: `gr_stat` checked LY, then wrote LYC, but LY could reach that line in
      between; the match passed unseen and the rest of the frame had no gradient (flat windows for a
      frame). `main.s gr_lyc` (bank 0 $001E) writes LYC, reads LY again and takes a reached record at
      once (its request dropped).
    Checked: a new game through the scripted first battle on the release ROM; 980 frames of menu
    changes (open, Item, Magic, Equip, Status, Config, Save, back, close) with no frame breaking a fade;
    SameBoy strict checker (SB_LCHK) 0, VRAM checker 0, mGBA Lot Check counters 0, lotcheck.py 13/13.
  - **World-map passability, the third report (2026-11-29): the real cause.** On foot, a blocked step
    asks whether the party could board the canoe or the ship there (FF3 3E/C51B: $C5DE, then $C61B).
    `veh.s veh_ship` had FF3's first test inverted: FF3 `LDA $6020 / LSR / BCS -> SEC` (bit 0 set:
    no boarding, stay) was `rra / ccf / ret nc` ("go on"), and the next test read $6020 bit 5 instead
    of bit 6. $6020 bit 0 is set from the start of every new game, so every tile the party may not
    walk on let it through. My earlier "fix" (the field's WRAM bank) and its check used a test start
    whose save block is all zeros ($6020 = 0), where the bug cannot show. Also added FF3's ship blocks
    (3E/C4B8: the floating continent's (67, 32) while $6020 bit 2 is set; world 3 west of x = $A6
    while the ship is chained, bit 5), which were missing. Checked on the real path: a new game
    through the Altar Cave and out of its exit, then random walks with every step tested against
    FF3's own tile properties and mask (3E/C6CD): 0 steps onto a blocked tile, every attempt refused
    (66 on world 0); world 3 with $6020 = $01: 57 refused, 0 through. The test hooks' body moved to
    bank CODE10 (extras.s tst_run, release builds still strip it): test builds had overflowed bank
    0 and silently kept the old ROM.
  - **Black windows after a new game (owner):** the root of this and of the first battle's hang: the
    title copied the prophecy (821 bytes) into WRAM 2 $D800-$DB34 (`PR_BUF`, "free at the title"),
    over the menus' gradient records, window table, ramps per window and counts (`u_gnr` $D96B among
    them). Afterwards `u_gnr` held a letter ($DF): the fades built 223 colours and ran over the ramp's
    base (`GR_BASE`): black windows until Config's Gradient switch rebuilt it. The prophecy is now read
    from its bank (title.s `pr_get`, CODE10) as it is drawn, nothing copied; `u_grramp` takes 64 colours
    at most.
  - **Config (owner: slow, values shifting, text warbling):** the arrows either side of the value at the
    hand are gone (they moved the gauges / bars and made every Up / Down redraw two rows); Up / Down now
    move the hand at once and redraw the help only; the gradient's records are made again only when the
    windows change (`GR_DIRTY`, set by u_cls / u_box / u_grbt: they were made on every u_flush, a fifth
    of each move); the help and a changed value's row go to VRAM with their letters in one V-Blank
    (`ui.s u_flushr`: u_flush sent the tiles a V-Blank before the map, so for a frame the old map
    showed the new letters: the warble; it waits for a V-Blank started by line 148, four tries, then
    u_flush). Frames from a press to the finished picture: 12-17 -> 4-5 (the hand: the next frame).
    Checked frame by frame: 50 moves and changes on the three pages, never a state between old and new.
  - **B Dash in cutscenes (owner):** the dash read the real pad; it reads `mpad` now (an event's own
    pad while it moves the party, which never holds B).
  - **Outlines vanishing for 4 frames (owner: name entry, every letter / Start):** the drawing code
    asked for the canvas copy (`m_dirty`), then `u_flush` ran the outline engine, which takes the old
    outline off before putting the new one on; a V-Blank in between copied the canvas without it.
    `u_ul` now clears the request first (the flush sends the finished canvas). Measured: the picture's
    outline pixels stay constant through letters, deletes and Start's preset name.
  - **Order (owner: the outline, then the picture, then the window edge moved, one after another):**
    the row toggle is now a cut (`u_sout` ... `u_fadein`): the picture, its outline and the hand change
    in one frame (measured: two states only, before and after); the hand stays shown while the cut is
    made; the outline no longer goes into the windows' frame cells (ul.s: fill cells only), so the
    window's edge never changes (its map column checked in VRAM through toggles).
  - **Back from a member choice (owner: a fade-out played):** Order's B went through the main menu's
    `.re` (the menu drawn again and faded in from black although nothing had changed); it returns to
    the command list as it is now, as Magic / Equip / Status / Job already did. Measured: screen
    brightness constant through B on all five.
  - **Letter shadow in the dialogue box (owner: none in messages):** the field font's letters ($80-$F6, in every
    normal map's tile set and the world maps' copy) get the menus' shadow at build time (build.py / data.py
    `shadow_font`: colour 1 a pixel below-right of the ink, on the fill only). The box's inside uses a palette of
    its own (BG 6, `DG_Q`: the frame's colours 0 and 3, the shadow = a quarter of the window colour as the menus'
    `u_wcol`, the gradient's level as colour 2), so the frame keeps its grey bevel; set each V-Blank while the box
    shows, its colour 2 with the frame's in each gradient line, back from `pal_sh` when the box closes
    (`extras.s dg_vbl` / `dg_stat`, moved from ui.s to CODE10 for room; `text.s win_open` sets the inside's
    attributes). Checked: normal maps, the world map, the opening event's boxes; the prophecy (colour 1 = its
    blue) and the Color-only screen (colour 1 = white) look as before.
  - **Bank 0 room:** the battle banks' cross-bank stubs are `rst $30` / bank / routine (4 bytes, was `call
    far_s`: 6); `main.s rst_far` at $0030 jumps to far_s. bank0_end $3E73 -> $3DA5 (release).
  - **Monster deaths crumble (owner: more granular and staggered, same time, not an angular wipe):** new
    `btlwipe.s` (CODE4; CODE3 was full). Each pixel of a dying monster goes when x + y + n < S, n its rank in a
    blue-noise order of its 8 x 8 cell (four orders, by the cell's place; masks made at build time,
    build.py `wipe_tables`), so a band W + 14 pixels wide crumbles as the edge moves; the edge runs from the dying
    monsters' first inked pixel to their last (+ the band, a quarter trimmed off each sparse end) in FF3's 79
    frames: one Goblin crumbles over ~75 frames instead of being swept in ~20. A crumbling cell keeps one free
    tile from its first lost pixel to its last (single set, refreshed in V-Blank: every frame, or every 2nd /
    4th frame when more than 16 / 32 cells crumble at once, 24 tiles a frame at most); W is the widest of
    32 / 16 / 8 whose most crumbling cells at once fit the free tiles (worked out from the dying cells per
    diagonal before the wipe). Checked in SameBoy on the real path (the first Goblin), all three Goblins at once
    from either side (back-attack flag poked), a 12-free-tile build (W falls to 8, no garbage); VRAM checker 0,
    strict Lot Check checker 0 from power-on through the battle. Found on the way: the direction flag was first
    stored with WRAM 3 selected (into the battle's own RAM); fixed before release.
  - **Sound Test names from Zophar's Domain (owner):** done once the network allowed zophar.net. The titles are
    Zophar's set's (its .m3u gives each title's NSF track; soundtest.py `ZOPHAR`, names only); song -> track as
    sndcmp.py `track_of`, plus song $36 = track 65 "Crystal Room". Checked with sndcmp state against Zophar's NSF:
    songs $36, $3F, $40 and a control ($20) identical from their start for 20 s. FF3 has 65 songs ($00-$40, the
    driver's four tables), so the Sound Test now offers 65 (it stopped at $3E: "Last Battle -2-" and "Piano
    Practice 1" were missing). bst.s: a title over up to 3 rows (the other name in brackets on rows of its own,
    word-wrapped to the window in the small font), "Now playing" on row 9, its pool tiles after the name's; the
    table in CODE10 (CODE12 was full), read with u_fstrb.

- **2026-11-30, owner's video report (garbled words, slow menus, then "I want INSTANT loads, NO artifacts"):**
  - **Menus double-buffered (`uflush.s`, rewritten):** the pool's tiles ($48-$FF) live twice, in VRAM bank 1 and
    VRAM bank 0 (a cell's attribute picks the bank); `uf_front` is the bank the shown canvas uses. `UF_DB1` /
    `UF_DB0` (WRAM 2) hold the tiles each bank lacks (`dbm_set` marks both when a tile is drawn). A send is either
    *fast* (the changed tiles, rows and pictures fit one V-Blank: all in that V-Blank, tiles into the shown bank)
    or a *flip*: the other bank gets every tile it lacks over as many V-Blanks as needed (nothing shows: no cell
    uses it), then one V-Blank sends the canvas pointing at it (only the rows that differ: every row with pool
    cells, plus the changed ones), the pictures and the sprites (OAM first, so the hand comes with its words), and
    the banks swap. With the screen black, or nothing shown yet: tiles into bank 1, the whole canvas. The old
    tile moves, `U_SBUF` and its copies are gone. Bank 0's pool covers the field's tiles $48-$FF: `u_closeb`
    loads them again from the map's tile set (`uf_b0`, with the water redrawn whole). While a screen waits for a
    key, `u_keys` -> `uf_idle` fills the hidden bank in that frame's V-Blank (8-tile bitmap bytes; a tile sent
    with neighbours it did not need is just its current pixels again).
  - **Text renderer (`uts.s`, CODE14):** glyphs pre-shifted at build time (`ui.py ps_data`, 88 glyphs x 8 shifts,
    $5000), a line's glyphs listed by `u_text0` (UT_L) and drawn in one pass; the shadow by a carry chain across the
    cells; U_LINE left clear by the emitter (no 160-byte clear per line); a cell whose new pixels equal the slot's is
    not marked (a screen drawing the same words again costs no upload). About 2x faster.
  - `ul.s`: no outline work when no member picture is shown (it took a frame on every send of most screens).
  - Shop (`shp.s`): the hands are set before the canvas goes (`sp_lhand`, `sp_chand`), the How many? box keeps
    the hand until it shows.
  - Measured (SameBoy, press to change, one clean step every time): Config page 24 -> 8 frames; shop Buy 14 -> 9,
    Sell 10 -> 5, quantity 6 -> 4, cursor moves 2; Job / Config / shop / main menu frame by frame: no mixed
    frames, hand with its words; field identical after a menu that used bank 0. The menu gradient's line handler
    still costs about a third of each menu frame (tried an H-Blank-interrupt version: six palette writes do not
    fit an H-Blank with the interrupt's latency on lines with sprites, so it stays as it was).
  - **HP / MP in messages:** FF3's E H M P X tiles ($76-$7A) now get the letter shadow (build.py map tile sets,
    menu.py font block).
  - **Ur dancer:** people's jumps went left both ways (fx.s: the left / right test was overwritten by an add before
    the branch): she ended 6 tiles off; the song to resume was saved with bit 7 (snd.s, 36/8949 masks it): the
    pub's music came back as song $80 + id, garbled. Both checked on map 9 (dancer back at (29,5), song $1F
    resumed).
  - **Monster crumble at the NES's speed (owner):** the edge moves at FF3's sweep speed (the whole area's span in
    78 frames, `MW_DF`) over the dying monsters only: one Goblin ~14 frames (was 79).
  - Checked against FF3's data, not changed (owner to decide): the inn's exit column is FF3's passable doorway
    with its walk-behind tiles (the party hides behind the wall for two steps, as FF3's tile data says); the tile
    in front of Ur's piano is plain floor (the piano objects stand on the blocked row above), which is where one
    stands to play it.
- **2026-11-30 (later): no loads in the menus (owner: "No loads should be present ANYWHERE for ANY menu"; the small
  font kept, owner's choice).**
  - **Text drawn at build time** (`prerender.py`, `src/prx.s`, `src/pre.s`): every fixed menu string our generators
    make is drawn by the build exactly as `uts.s` would draw it; at run time a line found by its codes (512 hash
    buckets, codes compared) is copied as finished tiles. Names, numbers and ROM name tables are still drawn live.
    The tiles are spliced into the banks after assembly (as `db` lines they made the build 7 minutes long).
  - **Menu changes draw the next view while the old one fades** (`ui.s u_fadeoutb` / `u_openb`, `uflush.s fd_prep` /
    `fd_tick`): the fade-out's steps are worked out one at a time and played by the V-Blank; the sprites are held
    as shown (qbuf); the next view is drawn into the hidden VRAM bank, which the V-Blank fills meanwhile; once black,
    one flip. Used for the main menu's Item / Magic / Equip / Status / Job / Config and their returns, and for
    opening the main menu from the field (there the field's sprites live in bank 1, so the tiles go after black).
    Black between fade-out and fade-in: Item / Magic / Status / Equip about 2 frames (were 5-10), Config 4, the main
    menu from the field about 7 (was 19).
  - **Sends:** every DMA inside the V-Blank (`uf_need` / `uf_room`; the old check let a DMA start on lines 0-143 and
    the pictures lost bytes); a send that fits one V-Blank goes whole in one (`uf_totc`, `uf_whole`; the V-Blank
    handler leaves the sprite copy to it, `uf_go`); a flip resends every row whose cells change bank (`uf_onb`: they
    kept showing the old bank, garbage once it was refilled - the shop's leftover line); Magic sent once.
  - **Faster drawing:** window rows filled straight (`u_rowf`), canvas clear, gradient levels by table and per row,
    the picture outlines' masks from the build (`build.py ul_masks`), no sums in the outlines, `pal_up` unrolled, no
    gradient interrupts while black.
  - **Bug found on the way:** `uflush.s`'s RAM sat inside `magic.s` SPL ($C6E0-$C6F7, an equate, so the overlap check
    missed it): opening Magic overwrote the send's state. Moved to $C620 (and `ut_n` to $C637).
  - Checked: Config tour, menu tour, shop tour (every step one change, VRAM = canvas), pictures' tiles = ROM, DMA
    starts only in the V-Blank (HDMA5 watch), strict Lot Check checker 0, VRAM checker 0, Lot Check 13/13.
  - Left: the main menu's own drawing (live names / numbers, the outlines) outlasts the fade (returns ~6 black
    frames); the fade-in's steps are still worked out by `u_scale` (most of a frame each); the shops, Save, the
    Bestiary and the title still use the blocking fade.
- **2026-11-30 (last): shorter opens and closes, everything in step (owner: "No loads should be present ANYWHERE
  for ANY menu").** Fully black frames between fade-out and fade-in now (SameBoy, counted from the pictures): field
  -> main menu 7 (was 10 this morning, 19 before the background fades), main menu -> field 5 (was 10), Item /
  Magic 2 (was 3), back to the main menu 3 (was 4; 6 before the main menu was kept), Status / Config 5, shop open
  8, shop exit 6 (was about 11), inn open 9, inn exit 7.
  - **The main menu kept** (`uflush.s mc_*`, WRAM 4 + WRAM 6 $D600): coming back from Item / Magic / ... with nothing
    it shows changed (a hash of the save block's first 512 bytes, the place, world map or not), its canvas, pool
    tiles, outlines and gradient records are put back instead of drawn again; copied a part a frame while the menu
    waits. Restored screens are pixel-identical to fresh draws.
  - **Field -> menu:** the UI's 48 tiles go in from the V-Blank as soon as the field's fade is black (`ut_vbl9`;
    `u_opdo` waited for a V-Blank begun before line 148 that the handler's own copies never left); the hidden
    bank's tiles start at black too, not after the whole menu is drawn (`uf_vup`'s `u_opend` gate).
  - **Menu -> field in the background** (`fd_close`, `fp_vbl`): the fade-out runs in the V-Blanks while the field's
    pool tiles go into VRAM bank 0, sized to each V-Blank's lines; a view shown from bank 0 (the shops) is flipped to
    bank 1 first, the same picture. `font_back`'s copy (the same bytes) skipped then. The field's people, leader and
    vehicles: every copy first, chained in the V-Blanks (`vc_win`), then the 8x16 sprite mirror for them all
    (`fld_gfx`, `vcopy`'s `vc_mode`) - a V-Blank per person before.
  - **The field's sprites fade in with the map** (`fld_spr`; they appeared after the fade-in) - menu, shops, inn.
  - **Shops / inn / chocobo open in the background** (`u_openb`); the shop's choices and goods are drawn before its
    fade-in (they appeared after it, a second step), its hand at once.
  - **Sends from black:** the V-Blank copies bank 1's tiles from the start of each V-Blank to line 152 while the
    rows are scanned (`uf_pl`); the main loop's copier no longer waits a V-Blank when the V-Blank took its byte
    first; the gradient's records swap at once while it is paused (`gr_swap9`).
  - **Fades even:** the gradient's ramp goes in with its palettes (it lagged a frame: dim blue bands on the last
    frame of every fade-out); the fade-in's steps are worked out (`FD_TAB`) while the step before shows (`fi_run`):
    Config faded in three frames a step; the frames are pixel-identical to before. The palette upload never starts
    past line 149 (`pal_late`): the hand stayed lit on black frames when it did.
  - **Bug fixed on the way:** the main menu read its place from the wrong WRAM bank ("Dark Crystal of Water" from
    whatever WRAM 2 held); a map with no title ($FF) shows no place.
  - Checked: end screens of 12 menu paths identical to before; DMA starts only in the V-Blank (HDMA5 watch) on every
    path; config / menu / shop tours (VRAM = canvas); world-map closes (bank 0 = the map's tiles); strict Lot Check
    checker 0 and VRAM checker 0 through a battle.
  - Left: the main menu's own first draw (live names / numbers, outlines, ~8 frames of CPU) and its sends (~290
    blocks over 5 V-Blanks, 3 the floor) set field -> menu's black; Save, the Bestiary and the title still use
    the blocking fade.
- **2026-12-01: black frames down again (owner: "Keep going until there are no loads anywhere").** Fully black
  frames between fade-out and fade-in (SameBoy, Altar Cave state; was -> now): field -> main menu 7 -> 4, again
  (kept menu) 6 -> 2, main menu -> field 5 -> 3; Item 2 -> 1, back 3 -> 2; Magic 2 -> 1, back 3 -> 2; Equip 3 -> 2,
  back 3 -> 2; Status 5 -> 3, back 3 -> 2; Config 4 -> 2, back 3 -> 2; Job back 5 -> 3; inn open 10 -> 4. The fades
  start a frame sooner after the press; the frames themselves are identical to before (checked frame by frame).
  - **H-Blank DMA** where nothing it writes can show: bank 1's pool tiles while the field fades out (those its held
    sprites leave free) and every remaining one once black (`hb_up`); at black, the canvas's rows (`hb_rows`), the
    members' pictures (`hb_pics`, from ROM through `main.s hb_romb`) and the field's people / vehicle tiles at a menu's
    close (`vcopy` -> `vc_hb`). Each run starts with interrupts off around the line read (an interrupt between them
    once started one in the V-Blank), keeps its VRAM bank selected to the last block (each block goes to the bank
    selected when it is copied: the first version wrote bank 0) and ends by line 140.
  - **The fade-in's first step goes with the send:** worked out at the fade-out's black step (`fd_tick`, also when
    the drawing outlasts the fade), staged before the send (`fi_mprep`) and uploaded at its end in the same V-Blank
    with the gradient restarted (`fi_vup`; only with 3.5 lines left, else as before), then `fi_run` goes on from its
    second frame.
  - **Fades on the whole colour:** the three steps (x 3/4, 1/2, 1/4, as `u_scale`) by shifts and masks on RGB555
    (`fd_scl`); the field's fade scales no gradient ramps (it has none).
  - **Closing:** no V-Blank wait after the menu goes off at black (`u_closeb`); `fd_close`'s remainder by H-Blank DMA.
  - **Fixed on the way:** the V-Blank handler's tail runs with the line interrupts on (the gradient's first line
    was shown a line late in some frames); `menu_pals` no longer marks the palettes due before `u_closeb` clears
    them (the party's sprite lit for a frame on the black screen); a new flag first placed on the sound engine's
    byte (`mc_rk` moved onto `$C3A0`: the menu's copy-back wrote into echo RAM and crashed) - RAM is now checked
    with a scratch script that sizes every `section wram` / `ds` (the assembler does not catch overlaps).
  - Checked: frame-by-frame novelty against the previous build on 16 menu paths (no new picture anywhere), end
    screens of the 12 cmp paths, GDMA starts only in the V-Blank and H-Blank runs ending by line 138, the gradient's
    line writes in step, the strict Lot Check checker 0, world-map open / close and the inn (test builds).
  - Left: the main menu's first draw (~8 frames of text / outlines CPU) still sets field -> menu (4); Status's draw
    (3); the shops; Save / Bestiary / title on the blocking fade.
- **2026-12-01 (later): bugs the owner pointed out in my own test pictures** ("you should know better than to print this
  screenshot and not notice anything"):
  - **A menu opened again soon after closing showed the field's tiles in its names** (the shop map: rows of the
    first two members replaced by the people's sprite tiles). Two faults: an H-Blank run of 17 bytes is 136 blocks,
    which overflowed HDMA5's 7-bit length - 8 blocks went and 17 bytes were marked sent (runs are now 16 bytes at
    most); and a view drawn from the field sends only the tiles whose pixels changed in U_BUF, while the field's
    people's tiles had gone over the pool in VRAM bank 1 at the close - the plain send from the field now marks all
    of bank 1's pool. Cost: field -> main menu 5 black frames (4 before, partly from tiles that were never sent).
  - **The member-choice hand** (Magic / Equip / Status / Job / Order) sat off the screen's left edge (6 pixels of its
    fingertip showed); its fingertip now goes 4 pixels into a front-row picture's margin, and the command's hand
    stays parked at the command, as FF1's main menu.
  - Also: the field's sprite tiles go into the 8 x 16 mirror during the close's fade (WRAM only).
  - Checked: the reopen on the shop map frame by frame; end screens (Order differs: the hands), DMA windows, strict
    Lot Check checker 0, menu tour, world map close, shop / inn. My test helpers had pressed Start with every
    "right" (the key names were spelt out letter by letter) - fixed; the test pictures behind this were read again.
  - Black frames now (Altar Cave): field -> menu 5, the kept menu 2, menu -> field 2; Item / Magic 1, Equip 2,
    Status 3, Config 2, backs 2; inn 4; shop open 3, exit 2; world-map close 6 (its vehicles' tiles at black).
- **2026-12-01 (last): toward first-party quality** (owner: "Don't come back until it's Nintendo first party quality"):
  - **The title's file screen lost its bottom row** (the third file's frame; long-standing): a row run split over two
    V-Blanks went on at `32 x rows` worked out as `swap` + `add` - right below 8 rows only - so the rest went to row 1
    and row 17 was never sent. Any screen sent in two V-Blanks was hit (`uflush.s uf_final`).
  - **Bestiary: garbage in row 4 after a monster's page** - the page's picture goes straight into VRAM bank 1 over
    the pool and unchanged list tiles were not resent; back on the list every pool tile is (`bst.s bs_dirty`). The
    names moved a cell right: the hand no longer touches the numbers.
  - **Save opens and closes with the background fade** (9 -> 3 black frames from the main menu after Item, 2-3
    otherwise; back 3-5): the file screen's gradient waits for the fade-in when the view before is still fading
    (`uflush.s fd_wpon`), the fade-in's first step also checks the ramps' count (`fi_chk`).
  - **The main menu names the place in a town's untitled maps** (shops, inns: FF3 titles only the town;
    `main.s mp_set`, none on a world map).
  - Faster: H-Blank copies at black also use the V-Blank (a general DMA, `main.s vc_hb`); the outlines' free-slot
    search no longer restarts per cell (`ul.s ul_fr`); the field's fade starts before the icons' copy.
  - Tried and kept as it was: the hand shown with the view - every screen keeps the owner's FF1 rule (hidden while a
    window changes); the gradient's line interrupt by H-Blank (mode 0) interrupts - ~1 frame on the file screen only,
    with palette writes too close to mode 3 when sprites share a line; deferring the world map's vehicle tiles past
    the close (events use them).
  - Checked: menu tour, strict Lot Check checker 0 (menus, Save, world close, Extras / Bestiary), GDMA in the V-Blank
    only, H-Blank runs by line 137, Lot Check 13/13; save to a file and its listing; a battle start to finish.
  - Black frames now: field -> menu 5 (kept 2), menu -> field 2 (world map 6), Item / Magic 1, Equip / Config 2,
    Status 3, Save 2-3, backs 2.
  - Then (same day): **the Equip list's top-left window corner turned to garbage** - a send judged to fit one V-Blank
    (14 blocks a line, no set-up per DMA) ran its last rows at line 153 and on into line 0's drawing, where a CGB's DMA
    writes land on the address the PPU reads (the window map's first cells got an attribute byte). Each DMA now counts
    3 blocks of set-up (`uflush.s uf_totc`; SameBoy measures ~10.5 blocks a line with them). The DMA check (scratch
    dmachk) now flags any GDMA that could pass the end of line 153 (start anywhere in its line, 14.3 blocks a line):
    clean over menus, Save, world map, shops, battle, title / Extras / Bestiary.
  - **A Potion at full HP is no longer used up** (FF1's convenience; FF3 already keeps cure items with nothing to cure:
    `item.s it_effect`). The item / magic target windows' names and hand a cell right, clear of the pictures.
  - **"cost  40 Gil"**: the inn's cost and the shop's total are one string (three `u_text` calls each began on a cell).
  - **The Job screen's picture at (10, 8)** as Status / Magic / Equip (at 16 its outline touched the name).
  - **The title's "Continue from Suspend point?"** in the menus' style (`nme.s cs_ask`: the main menu's Suspend box,
    small font, Yes first) instead of the old large-font window over a flat screen.
  - Checked and left as FF3 has it: shop bulk prices (10 at once for 10 x price less 51/256: 12 Potions 1502), "Replace
    data?" for an empty file, the dialogue's balanced line breaks.
  - **Map loads behind black faster** (every battle's end 18 -> 10 black frames; doors too): `load_map`'s tile copies by
    H-Blank DMA while the screen is black (`main.s lm_blk` / `lm_cw`), and `draw_view` writes each row at once in the
    frame's H-Blanks (`dv_fl` / `dv_q`: `q_flush` already syncs each entry to an H-Blank's start; interrupts off for the
    row, only with the lines for it before the V-Blank, or in the V-Blank after its handler) instead of two rows a
    V-Blank. Bank 0's new pieces sit in unused vector bytes ($33 - no rst $38 anywhere -, $43, $F1); nothing else moved.
    The battle text buffer's clear runs two bytes a pass. Left: FF3 itself cuts from the battle to black (no fade).
  - **Battle Item / Magic lists** hide only the members whose sprites reach into the tall window (all four were hidden;
    the owner's rule: the party stays visible in battle).
  - **A stray mark beside the pictures after Order's row change**: a picture's old outline cell put back as the fill kept
    the pool's VRAM bank 0 in its attribute (bank 0's tile $44 showed). Fixed tiles get bank 1 back (`ul.s`). The canvas
    check (scratch chkbuf, used by the menu tour) now also counts fixed tiles without bank 1: 0 over menus, sub-screens,
    Save, Config pages, Order, shops / inn, title / Extras / Bestiary / name entry.
  - **World-map menu close 6 -> 3 black frames**: the close's mirror-only pass during the fade (`uflush.s fld_mir`)
    leaves out the vehicles' tiles from $80 - they have no 8 x 16 mirror, and vcopy sent them to VRAM bank 1 by the
    V-Blanks (where the fading menu shows; they arrived two black frames late); fld_gfx's copy pass at black sends them.
  - Black frames now: field -> menu 5 (kept 2), close 2 (world map 3), Item / Equip 1, Magic 1, Config 2, Status 3,
    Save 3 / back 3-4, backs 2, battle end 10.

### 2026-12-01, the owner's ten-point list (shops, battle lists, numerals, Equip, Suspend, Save, Status)
  - **Shop icons**: English spell names carry FF3's font icons $72 (summon) / $74 (white) / $75 (black), and two key
    items $70 / $71; the menus mapped only $50-$6F, so magic shops showed frame tiles. They now sit in the UI icon slots
    of $50-$55, which no menu text uses (`menu.py`, `ui.s u_text`).
  - **Shop contents checked against FF3's code**: FF3 copies eight bytes after the type (3D/B220), and its list's text
    ends at the first 0 (3D/F0F0: an empty slot returns end-of-string). Our copy dropped the 0s and read on into the
    next shop's script, so the next shop's type byte ($0A) became a "Flame Rod". Lists now end at the first 0
    (`shop.s sh_prices`). Ur's magic shop sells only Poisona in FF3's own data (npc $F3, `0A FD 00`); every shop's list
    was printed from the ROM and read the same way.
  - **Battle Magic / Item lists in one step** (`btlvwf.s bv_cuton` / `bv_cut`): the window's map, WY, the sprites
    (held as shown from a copy until then) and the gradient's records change in one V-Blank - the sprites from the
    V-Blank's own OAM copy, the map and records later in the same V-Blank. Opening, closing and page changes all go
    this way; a page is drawn whole first (no rows a frame while a cut is pending). Backing out keeps the member
    stepped forward and shows its commands with the list's close (FF3 stepped back and forward again).
  - **The battle Item list in pages of two columns**: FF3's two-column grid had become a list scrolling by half pages
    with left / right; now the page is columns 2k and 2k + 1 (the hands, then four items a column), down / up run
    through both columns and on to the next / previous page, left / right turn the page. "L.Hand" was overdrawn by
    the item name of the row before (a stale name flag on label rows) and hidden by the hand; labels at cell 2, the
    strings drawn again on every page.
  - **Damage numerals in front of the party**: on the Color a lower sprite number is in front, and the numerals used
    24-39 behind the party's 0-23. While they show, the party moves to 16-39 (a rotation right after a V-Blank) and
    the numerals take 0-15; centred on the member's picture (its six sprites' box), not left of its first sprite.
  - **Equip: "Defense"'s last letter** shared cell 14 with the values drawn again on every preview; the labels start at
    cell 9 (the name's six letters end by cell 8).
  - **Suspend**: the question box (cells 4-18) leaves the pictures and outlines shown; nothing hides.
  - **Save**: the question window is full width over the first two files (its rows' gradient its own: a narrower box
    shared the files' ramps, a bright band); the pictures under it go with the flip. FF3's question for an empty file
    is kept.
  - **No white frame at a soft reset or suspend**: the LCD was turned off at start (white on the Color); VRAM is now
    cleared with the LCD on behind black palettes, 1 KB a V-Blank (`cfgs.s boot_vclr`).
  - **Torch passages kept through a battle** (owner: the passage by the rightmost flame did not stay open): FF3 opens
    them in its map buffer (3B/B8A6) and reloads the map after every battle (3F/E279), which closes them. They are
    logged per map (`cfgs.s pass_ev`) and put back on a battle's reload (`pass_re`); leaving the map closes them, as
    in FF3. Reproduced and checked on map 82 (four torches, npc $02 at (8, 2), event $71).
  - **Status garble (St:ength) not reproduced**: 3 x 300 random fast left / right presses on the Status screen and 60
    menu -> Status -> member -> back rounds with mixed jobs, HP / MP, each view compared pixel for pixel with a clean one
    (the release before this one too): no difference. Asked the owner for the steps.
  - Checks: strict SameBoy checker and VRAM/OAM checker 0 over the menus, sub-screens, battle lists; GDMA / H-Blank DMA
    checks clean; Lot Check 13/13; the Color-only screen on DMG / SGB.
  - Not instant yet: a battle list's new page takes ~15 frames to draw (the small-font renderer, one clean step).

### 2026-12-01, the owner's FF1-polish list and MP options: plan (in progress)
The owner's order (after the ten-point list): FF1's polish carried over (`docs/ff1-polish-for-ff3.md`), the MP options,
battle B1 / B3, the FF1-bug search, then the Bestiary Strategy pages. Working order and state:
  1. **Room**: CODE11 / CODE13 are full; the ROM goes to 4 MB (banks 128+; MBC5's low bank register already reaches
     255). A new bank CODE15 carries Config (moved out of CODE11) and the new screens on its own copy of the UI (as
     CODE13), and the MP helpers.
  2. **MP modes** (save byte $6012: 0 Classic, 1 Adjusted, 2 Modern; Config's Game page and a Game Style screen at New
     Game):
     - Modern: one pool per member ($6030 + 2 m, 16 bits); max = sum over levels of FF3's own max charges x FF1's level
       weights 4 6 11 11 21 23 32 40, capped 999 (worked out when needed, so job changes and level ups follow FF3);
       spell costs by FF1 Dawn of Souls equivalent (`tools/gb3n/modern_mp3.py`), else the level weight; switching
       converts in proportion; "Cost n", "MP cur/max", "Not enough MP."; inns / Elixir fill it, Ether by its charges x
       the weights.
     - Adjusted: FF3's per-level charges, but each level's max from the DS remake's job tables (Steam guide "Final
       Fantasy III Jobs' Stats Guide", stored in `tools/gb3n/ds_mp.py` with its source; rows every 10 levels,
       interpolated). The guide's tables cover Red / White / Black Mage, Scholar, Evoker, Summoner, Magus, Sage, Devout;
       its Devout table equals its Magus table and its Summoner table its Evoker table (copy slips in the guide?), its
       Sage row 80 is the Magus row and Magus row 90 has a 19 between 23 and 32: such rows are interpolated and noted.
       Jobs without a table keep FF3's charges (asked the owner).
  3. Section 1 items not yet in FF3 (typewriter, instant box, balanced pages, facing, banner / play time, rows ahead,
     vehicles, repeated heals, "no effect" for spells, palette path, sound fixes, save mending, soft reset, wording).
  4. Section 2 adaptations, battle B1, B3 mock-ups (waiting for the owner), section 4 bug search.
  5. Bestiary Strategy pages.
  - **MP modes done** (2026-12-01): Config > Game (MP: Classic / Adjusted / Modern, a live description; a change
    converts the party's MP in proportion) and a Game Style screen at New Game (`gst.s`), both in bank CODE15
    (Config moved there with its own copy of the UI; ROM now 4 MB). Adjusted: each level's max is the larger of
    FF3's own and the DS table's (more forgiving, never below the NES; so leaving it loses nothing). Modern: the pool
    and costs as planned; field and battle casts check and pay it ("Not enough MP." in the field: a message after
    FF3's $5A-$79; in battle the error sound, as FF3 for an empty level); inns / event $D5 / Elixir fill it; job
    changes, battle ends and every load clamp it; the battle list, Magic screen and Status show each mode's numbers
    (Modern: pool and per-spell cost). Checked in SameBoy: conversions (5/9 3/9 -> 38 -> 4/9 4/9), a Modern Fire
    paying 5 of 100, a Classic Fire one charge, the screens in all three modes; strict checker 0; Lot Check 13/13.
    Owner's rules followed: FF3's per-level charges stay the record (job changes and level ups as FF3); the DS
    data and FF1's costs live in the repository as tables; no game data added.
  - Section 1, checked or built (2026-12-01): typewriter text (A doubles it, Text Speed: there) now with FF1's soft
    click every second letter (`text.s tw_inc`, bank 0: CODE6 is full); the box opens at once (it did) with the cursor
    sound at the open and each page; pages: FF3's balanced paragraphs plus FF1's rule against a one-line page after a
    full one (`text.py pages`); people facing the party: FF3's own rule kept (those with movement type & $30 = 0 turn,
    event.s); the place-name banner: FF3's own map titles kept; rows ahead: FF3's 32 x 32 ring already draws them out of
    view (walk checked); play time: not yet (bank 0 has ~20 bytes; it needs a frame counter in the V-Blank).

  - Section 1, more (2026-12-01, later): the target windows show "<item> xN" (long names cut with ".") or the caster's
    "MP cur/max" for the spell's level (Modern: the pool; `itm.s im_tcnt`, `mgm.s mgm_tmp`), redrawn after each use;
    play time on the main menu (`main.s pt_tick`: the music timer's ticks into FF3's unused save bytes $6038-$603C,
    held while a save sums and copies; the Gil window joined to the commands by a divider for Gil / Capacity / Time /
    place; a 4-line place drops Capacity as before; the file screen has no free row for it); parked vehicles already
    anchored (their y + SCY constant through a step); boarding as FF1 [61]: the party walks into the ship / canoe (the
    vehicle drawn at its tile, the leading half hidden from half way, vehicle and song at the step's end:
    `veh.s veh_set / veh_pon / veh_ph`) and sinks into the airship / Nautilus (16 frames, the airship in front:
    `vehx.s veh_sink`; veh_a moved to CODE10 for bank 0 room); sound: FF3's GB sweep was already off (the NES
    sweep runs in software), the map song already continues through menus and dialogue; pulse volume changes by
    zombie-mode steps instead of restarts (FF1's rule and boot test: `snd.s out_pulse`, `cfgs.s boot_snd`); the music
    at the NES's 60.0988 Hz from the timer (`snd.s snd_tmr`: TMA 120 + 5/16; the timer only counts ticks, the sound
    still runs at the line handler's point, line 47, once per tick counted - now and then twice; measured tempo ratio
    1.0066 against the old build). Regression found and fixed the same day: a first version ran the sound from the
    timer at any line; a sound frame takes up to 76 lines with the gradient's line interrupts, so it ran into the
    V-Blank, and the play-time tick in the V-Blank plus the soft-reset check after the halt made wait_vbl return a
    line later (148): the battle's tile copies (`water.s vc_win`, lines 144-147) and the monster crumble
    (`btlwipe.s mw_vbl`) waited for good - fights stalled after the first hit. Now the reset check is before the
    halt, the play time counts the timer's ticks (601 in 10 s: within 0.002 % of real time, checked 100.0 s over
    5973 frames), and mw_vbl takes lines 144-151 (each tile copy checks line 152); silent mending of impossible records on
    every load (`mpx.s sv_mend`: job, level, job levels, HP / max HP, Dead with HP, HP 0 alive, charges; the title's
    file load had not clamped MP either); the soft reset from every frame wait (fades, cutscenes), the buttons let go
    before the restart, opposite directions filtered (`main.s wait_vbl / soft_rst / read_pad`); Lot Check wording
    already as FF1's. Checked in SameBoy: strict checker 0 (12-path suite, boarding, sinking, title, prologue), GDMA /
    H-Blank DMA checkers 0, Lot Check 13/13. Not yet: LCD colour modes (Default / GBC / GBA Corrected: every palette
    path - pal_up, the gradient's line writes, the Bestiary, Config - needs the correction).
  - Section 2, shops (2026-12-01): weapons / armour - A on one turns the goods window into the party preview (the item
    and Attack or Defense on row 9; each member's value now and with it, green better / red worse, or Can't use by
    FF3's job masks; FF3's slots: weapons in the right hand, arrows and shields in the left, helmets / armour / gloves
    their own) with How many? over the message and choices; once bought, Equip it now? (only members who can use it),
    then "Would you like me to buy the old one from you?" at FF3's half price (not offered for an item worth nothing).
    Rules decided by FF3: its job masks (can_equip), its slots and the two-hand table (eqx_put refuses a bad pair with
    FF3's "Can't equip."), its sale price. Magic shops - the spell's description at once in the message window while
    the hand is on it (`tools/gb3n/spelldesc3.py`: our words; the power from each spell's attack record in the ROM;
    targets checked against the record's flags at build time; summons: "two results", FF3's Evoker / Summoner rule);
    the party preview shows OK (green: the job can cast it) / Can't cast / Known / Full, by FF3's rule that anyone may
    learn a spell, three a level (3D/A15F); then Teach it now? (item.s itx_teach). The old Equip screen (unreachable
    since the rebuilt one) removed from CODE1 for room. Noted for the owner: the translation names the Sight spell
    item "Sightro" (item table and an NPC line) while the spell table says "Sight"; left as the translation has it.
  - Bestiary Strategy pages (2026-12-01, owner's task): the 攻略法 notes of cour89.com's FF3 bestiary (pages 1-197 of the
    DS / PSP remake; 193 matched to FF3's monsters by their Japanese names, all 193 names checked against the ROM's:
    #112 Sea Dragon is the remake's alone, and pages 191, 196 and 197 do not exist on the site) translated faithfully into `tools/gb3n/strategy_en.py`, with
    this project's names (the ROM's: the remake's Flame Rod / Ice Rod / Light Rod are FF3's Burning / Freezing / Shining
    Staff, which cast Fire / Blizzard / Thunder when used - checked in the weapon records). Each note was checked against
    the user's ROM (monster records 30/8000: weak elements byte 5, strong byte 11 with the absorb bit in byte 13, attack
    ailment byte 10 with FF3's status-2 bit; the special-attack script 30/9200 and its rate byte 3, a percent a turn with
    no HP condition, the script's 8 entries picked at random; the item set 10/9B80: drops by FF3's table 48/48/48/48/24/
    24/12/4 of 256, Steal from the first four at 48/48/48/112, at any job level). Where the remake differs (often: weapon-
    type weaknesses, ailments on hits, magic the NES monster never casts, HP, Steal's job-level rule, the Mognet events,
    Darkness / Advance commands, Bronze Knuckles and other remake items) the page says so in a "Note:" after the text, in
    the label colour; the text stays as the author wrote it. Every entry lists the claims its text and note rely on;
    `tools/gb3n/strategy.py` checks all of them against the ROM at build time and stops on a mismatch, resolves every
    {Name} against the ROM's item / spell names (their in-game icons in place of the site's ● / 「」 marks) and refuses
    an unknown one, wraps the lines to 144 pixels of the small font (at most 4 icons a line) and pages them within the
    menus' tile pool (fewest pages, breaks after paragraphs or sentences, the credit never alone). Data: banks 130-134.
    In the game (`bst.s st_page`): A on a monster's page opens its Strategy pages (name and page / pages on row 1, the
    lines from row 3, the credit "Strategy: cour89.com FF3 Kanzen Kouryaku, translated with thanks" at the end: the font
    has no kana / kanji), left / right turn the pages, A the next (on the last page: back), B back to the monster.
    The monster page shows "A: Strategy" set into its picture window's frame when the monster has pages. Checked in
    SameBoy (Color): all 320 pages of the 193 monsters opened and turned with the strict checker on: 0; the 12-path
    suite and the battle-finishes check 0; Lot Check 13/13; the Color-only screen on a Game Boy. Fixed on the way:
    ui.width did not count the spell icons ($70-$7F) as the cells u_text gives them (lines with one ran off the window).
  - Strategy pages rewritten to the NES game (owner, 2026-12-02: "remove the credits from the game itself ... edit and
    adjust all entries to match their NES counterparts EXACTLY ... changing fight strategies when applicable"): each of
    the 193 entries is now one page of strategy built on the user's ROM, with no notes: weaknesses, resistances and
    absorbed elements (30/8000 bytes 5 / 11 / 13), what its attacks inflict (byte 10), what it casts and how often
    (the script 30/9200 and its rate), hits per attack (the attack multiplier of stat set 30/9000 + 3 x byte 9), HP,
    drops and Steal (10/9B80). Weapons named for their element were checked in 30/9400 byte 0 (spears and the Air Knife
    wind, the Serpent Sword lightning, the Wightslayer and Holy Lance holy, the Salamander Sword fire, the Freeze
    Blade ice, the Kotetsu / Ashura / Kiku-ichimonji / Masamune dark). Places, events and rules only the remake has were
    taken out; splitting is named only where the monster casts Multiply. The credit line is gone from the game
    (docs/credits.md keeps it); the page counter shows only for entries of more than one page.
  - Bestiary data pages (owner, 2026-12-02: "the first page is the image, then the really cool 'effective/not
    effective' and more information about gil and items ... then the strategy"; "plan for" monsters with many attacks;
    black magic black, white magic white): between the picture page and the strategy, pages built from the ROM by
    `strategy.py data_pages`: a row of seven element glyphs (sprites OAM 24-30, own OBJ palettes; under each Weak /
    Abs / Res / -), Attack (hits, what they inflict), Capacity, Uses (Fight only; one line per attack with its chance;
    bosses: the 8 steps in order); then Drops (FF3's victory roll, 35/BC7E: random 0..6 below byte 15's top 3 bits,
    then the 8 slots; 184 monsters never drop) and Steal (the item a successful Steal takes). Everything decided:
    docs/bestiary-strategy.md "Data pages". Fixed on the way: a dark ghost under the fire glyph (the glyphs had used
    OAM 0-6, which ul.s outlines as a member picture); the strategy checker now knows a monster with roll 0 never
    drops (entry 19's drop sentence went; entry 18's "and bows": FF3's bows have no element); the script shown in
    order only for monsters met in FF3's boss battles (battle count byte bit 6) and in no random encounter (the
    first version went by picture size: Vulcan shown in order, Unne and nine other bosses at random).
  - The two hidden codes from FF1 (owner, 2026-12-02: FF3 was missing them; `src/kn.s`, docs/gb-release-checks.md
    "FF3 native build: hidden features"): the Konami Code on the Order screen marks the file (save byte $6015) and
    Config's Game page shows EXP / Gil / Capacity multipliers (Normal-12X); the Sound Test code (songs 1 9 9 2 1 1 2
    4) arms the next file loaded: multipliers to 128X, No Encounters ($601F; enc.s / vehx.s keep the roll, no
    battle), Save on every map with the exact place kept per file (cart RAM $B800 + $100 file: kn_plsave /
    kn_plload; loading resumes there as a suspend point). The level check repeats while an EXP multiplier is on
    (FF3 levels a member once a battle). Fixed on the way: the Sound Test opened on a file's Gil + 1 (xm_song
    shares $DFB1 with svm.s's SVB). No LCD colour row or LCD colour modes in FF3 (owner, 2026-12-02: "I don't
    want that LCD row ... We'll leave it at this").
  - The Bestiary code (owner, 2026-12-02: Up Up Up Down Down Down Left Left Left Right Right Right on the Bestiary's
    list, `bst.s bs_kfeed`): every monster marked as met in the Bestiary's cart RAM record ($AE00, its check redone;
    kept for all files), FF3's magic sound, the list drawn again (1/231 -> 231/231); listed for Lot Check.
  - Owner (2026-12-02): songs skipping in battle; KO'd members gaining EXP and healed by Potions.
    - Music: the timer counts ticks at the NES's 60.0988 Hz, the sound plays them at the line handler's sound point
      once a frame (59.73 Hz). Every 2.7 s the tick's moment passes the sound point, and the few lines of jitter there
      (heavier when battle actions start) gave 0, 2, 0, 2 sound frames for ~25 frames: the music stuttering in bursts.
      Measured with test counters in SameBoy (frames 87-116, 253-277, 414-438, ... of a battle). Now `snd.s snd_dq`
      keeps a one-tick buffer (the count -1 to 2, snd_tv bits 0-1 = count + 1): one sound frame each frame, a tick
      early when it is late, a second one only when a whole tick is spare. 4000 battle frames: 3972 frames of one, 20
      single catch-ups (one each ~160 frames, as the two rates need), no tick lost. The LCD-off path (the timer plays
      at once) leaves none pending.
    - EXP: `btlwin.s` - the results window's snapshot (`rs_snap`, FF1's [18, 46]) had been put between FF3's member
      offset and its dead / stone test (35/BD9B), so the test read a stat byte and KO'd members gained EXP (and could
      level up). The offset is read again. Checked: members KO'd mid-battle keep their EXP, the others gain it.
    - Potions: not reproduced. FF3's own rules are in place and checked in SameBoy: in battle every item but Phoenix
      Down (and Soft on stone) goes through 35/A3D7, which drops dead / stone targets (a Potion on a KO'd member: no
      effect, HP stays 0); in the field the Item menu says "It wouldn't have any effect." for a KO'd member (pre-battle
      KO and KO in battle both tried). Asked the owner where it happened.

### 2026-12-02, the new title screen (owner: docs/gb-title-screen.md; Extras only from the title)
- Boot order: the SquareSoft logo (faded in from black, held, faded into the blue), the prophecy (FF3's own
  line fade, now before the title; A shows a page whole / turns it, START skips), then the Final Fantasy I-II
  cartridge's title: FINAL slides in from the right as sprites, FANTASY III from the left by the BG scroll
  (the window hides the 256-pixel wrap), 64 frames eased; the underline drawn left to right; "(c) 1994 SQUARE";
  New Game / Continue (greyed with nothing to continue). Code: `src/ttl.s` (CODE15), `src/title.s tl_flow`;
  art: `tools/gbtitle` (committed, owner), laid out by `title.py title_bank` into bank 160.
- Extras (Sound Test, Bestiary) only from the title: one Down past the last choice shows "Extras" alone, Up
  brings the two back; back from Extras the title fades in with the hand on Extras. Removed from the file
  screen (svm.s: load mode's top line is Battle Speed alone) and the unused Select menu.
- Song 1 from the prophecy on through the title, Extras, the file screen, the suspend question and New Game
  (never restarted; bst.s xm_run's exit no longer restarts it either).
- Continue: the suspend question if a point is kept (B: the title), else / then the file screen (B: the title).
- Fixed on the way (both older than the title, found by the strict checker from power-on): the boot's black
  palette upload ran at any line with the LCD on (main.s start: now in a V-Blank), and the gradient's line
  handler (text.s gr_stat) wrote six palettes after one mode check, running into the drawing when entered late
  (now checked again every two palettes).
- Main menu (owner: Gil / Capacity / Time "top heavy", no place shown): the window's lines are centred in its six
  rows (no place or a 1-line one: rows 12-15; 2-3 lines: 11-16; 4: Capacity's row taken, as before); and a save
  loaded straight into an untitled map (a suspend point, a Sound Test file's place) now names the place
  (kn.s mp_find: the map's title, else the nearest titled map below it in the map stack - what walking in had
  kept). Maps with no title of their own and none below them (the opening Altar Cave floors, which FF3 never
  names) still show none.
- Fixed (owner, 2026-12-03: garbage over the title as it fades after Continue / New Game): after a visit to
  Extras, its fade-out had left `uf_dark` (the menus' "the screen is black") set while the title faded back in;
  `tt_done` re-arms the V-Blank's fill of the hidden VRAM bank, which with `uf_dark` set fills bank 1 - the
  title's own tiles - while the title still showed. `tt_done` now clears `uf_dark` (the next fade-out sets it
  again once black). Checked on every path back to the title (Extras, the file screen's B) with Continue and
  New Game, frame by frame; strict checker 0, lotcheck 13/13.
- Bestiary Strategy pages (owner: "all gone", Cloud of Darkness): all 193 are in place (after the data pages:
  picture, Data, Drops / Steal, Strategy). 38 monsters never had one: the source's 197 monster pages do not
  cover the bosses and summons ($C9-$E6: Bahamut ... both Cloud of Darkness forms) nor Captain, Phoenix,
  Nept Dragon, Hobgoblin, Xande Clone, Amon, Spriggan, Terrible Dragon, Hecatoncheir.
- Towns' moving water and the party's reflection (owner, 2026-12-03: "re-use FF1's town water and reflection
  logic for all towns"; tools/gbn's logic, our own code here). `tools/gb3n/twater.py` finds tileset 4's water
  (the open-water tile, its shadow, the shadow's corner, the shore lines) in each town graphics subset, from the
  user's ROM, and makes FF1's two-band moving pictures (64 steps, one per 4 frames; step 0 is each tile as drawn,
  so nothing jumps after a load or a menu) plus each tile's water mask for the reflection: 11 variants for 24
  maps, banks 161-166 (the map entry's bytes 14 / 15). A step is staged in WRAM 1 during the frame
  (`src/wsel.s tw_stage`) and sent by a general DMA per tile early in the V-Blank handler (`src/reflv.s`): copied
  after the handler, a 5-tile step began at lines 146-150 and sometimes showed split over two frames. After a
  menu closes (`ui.s u_closeb`) the current step and the reflection are drawn at once under the black screen.
  The reflection (`src/refl.s`, CODE9): the leader's four sprites mirrored below the party (OAM after the
  people), each tile cut to the water's pixels under it (masks from twater.py, 2 tiles combined per row by the
  sprite's X), wavering a pixel at the far row, drawn in OBJ palettes 6 / 7 faded towards the water's colour
  (fades in / out over 12 frames), tiles made in the frame and sent by DMA into one of two sets ($F8-$FF, VRAM
  bank 1) in the V-Blank. 0 lag frames, VRAM checker 0, strict checker 0, lotcheck 13/13. Not done: castle moats
  (tileset 3) and tileset 5's water (FF3 draws them with other tiles; ask the owner).
- Prelude note ends (owner, 2026-12-03: "the ends of notes are being held different"): the driver was checked
  against FF3's own (the owner's NSF in py65: 1988 frames of the title's prelude identical in order), and in
  SameBoy the channels play exactly the volume the driver asks for every frame (0 frames off in ~2000 per pulse;
  each note falls in the NES's two-frame steps, CGB-C and CGB-E rules both). The weak point was the boot test
  (`cfgs.s boot_snd`): it only tried a step up, and the step down ($F7 then $F8, the hardware's rule) is taken
  as +1 by some emulators - there every fading note rose instead of dying away. As FF1 does, the test now also
  tries one step down; where it does not come back to 1, `snd_zmb` = 3 and a step of n down is 16 - n steps up
  (the level wraps round; `snd.s out_pulse .zd`). Checked in SameBoy on both paths (the fallback forced):
  volumes exact; strict checker 0, lotcheck 13/13, a battle to its end.

### 2026-12-03 (later), the owner's list: item descriptions, the shop flow, the sell box's gradient, full names
- Item descriptions (owner: "Pressing Select on an item (even in shops!) should show text that describes what
  that item does ... accurate, not too terse, with some personality ... explains the technical without getting
  too technical"): Select on an item in the Item screen, both Equip screens and the shops' buy / sell lists opens
  its page(s) over the whole screen (`src/idsc.s`, CODE15; A / Right / Left turn pages, A on the last, B or
  Select close; a buzz where an entry has none: the Remove row, empty slots). The words are ours
  (`tools/gb3n/itemdesc_en.py`, in the voice of the English insert's own lines); `itemdesc.py` checks every claim
  an entry makes against the user's ROM at build time (elements, ailments, spells cast, ammunition, back-row
  weapons, resistances / weaknesses by FF3's rule, immunities, stat bonuses, who may equip it, the healing items'
  amounts, the item-select scripts) and adds the numbers from the ROM (Attack / Hit rate, Defense / Evasion rate /
  Magic defense, the +5 bonuses, the jobs). Banks 150-151. The battle Item list has none (FF3's grid has no free
  button there).
- FF3's item select (B facing someone or something: `src/event.s isel_npc`, `src/itm.s isel_go`) was missing:
  key items such as the Magic Key on locked doors, Nept's Eye, the Dwarf's Horn and the Lute could not be used.
  The Item list opens to pick one; FF3's script table (2C/8800 + 2 (id - $98), the other worlds +$30) and its
  switch checks decide the event, as 3F/EAF6 does. Locked doors (tiles $90-$9F with M_P1 bit 7) as FF3's npc $DF.
- The shop flow (owner: list > stats preview > OK to buy? > Equip it now? > who > anything else): already ours
  since 2026-12-01 - the preview is the party's Attack / Defense after equipping, How many? is the "OK to buy?"
  (A buys, B backs out), then Equip it now? and the member, then "Thank you so much! Anything else?". Fixed in it:
  B on Equip it now? left the shop's loop (it now returns to the list).
- The sell window's gradient (owner: "the selling window's gradient doesn't go all the way down"): How many?'s
  box over the list took the list window's ramp (each row takes the outermost window's), so it never darkened at
  its bottom. A window drawn by `ui.s u_boxtop` now has its own ramp while it shows (`GR_TOP`, `u_grwin .wd`),
  closed by `u_boxend`; the shops' How many? box uses it.
- Full item names (found while checking): the menus and the dialogue read a 16-byte names table, so 29 names were
  cut at 15 letters ("Ring of Protec", "Turtle Shell C", "Three-Section"), and the English insert's "'s" tile ($C9,
  only in Little People's Bread) showed as our preview arrow. NAME_BANK (159) now holds every name in full
  (`build.py item_names`: $4000 + 32 id for the menus, `ui.s u_iname`; $6000 + 32 id for the dialogue,
  `src/tname.s`, CODE1), "'s" as ' and s everywhere (`text.item_name`, the battle strings, the Bestiary). Room: the
  Equip slots' labels are "R.Hand" / "L.Hand" and the names start at cell 7 (90 px at most); the item / shop rows'
  tiles hold the widest name with its count / price (12 / 14). In the dialogue a name longer than a line less its
  "!" breaks at a blank ("Ring of / Protection!"), and on a page's last line it starts the next page (the chest
  messages: three of these items are in chests).
- Little People's Bread from the Item screen (found while checking the names): it opened the minimap from inside the
  Item screen and came back to a black screen and a garbled main menu. It now leaves the Item screen first, as Sight
  does from Magic (`itm.s .br`: `mgm_quit` = 2, then the main menu's `.sight` path shows the minimap).
- Locked doors (found while checking the key items): FF3's tile type 6 was not handled, so a door the Thief or the
  Magic Key unlocks never opened. Now as FF3 (fix:E6A8): with $6021 bit 6 set (event switch $0E: the Thief's
  ability or the key's event) the door opens with sound $92 like a type-5 door, and the next step clears the bit
  (fix:E38B) (`main.s .t6`, `.go2`). Checked: the Magic Key on map 78 opens the door, walking on locks it again.

### 2026-12-03 (last), the guest on the main menu, the whole-game hunt
- The guest (owner: "The Guest DOES have free space - move the Gil/Capacity/Time up, and place them below ... ONLY
  reposition when a guest is actually there. Otherwise, keep its normal position, and better center that position"):
  with a guest in the party (GS+$0B) the main menu's lower window shows Gil / Capacity / Time on its rows 11-13 and the
  guest's picture below them (`mm.s mn_guest`; OAM 24-29, OBJ palette 4, the picture in VRAM bank 0 $8180 as slot 4 of
  `uflush.s uf_pics` / `hb_pics`). Its tiles are FF3's guest pictures (CHGFX $7C00 + 96 (guest - 1)); its colours FF3's
  own (3C/82D8 + $19, the sprite colour sets at 7F/E1CC; Toad colours when the whole party is a Toad, as FF3), made by
  `ui.py guest_cols` at build time; the outline from `build.py ul_masks` (masks 24-31). The field's tiles under it are
  sent back when the menu closes (`uflush.s ug_back`). The place line has no room then and is left out while a guest
  is there. Without a guest the window is centred on what it shows: Gil / Capacity / Time on rows 13-15 with no place,
  one row higher for 1-2 place lines, two for 3, three for 4 (Capacity left out then, as before).
- The dialogue's $0C code (found in the hunt): the shown member's name (GS+$0E), as FF3 - it printed the first
  member's name ("Doga: <leader> and the others..." named the wrong one after Select had changed the shown member).
- Monsters that split (found in the hunt): FF3's 31/BF53 after a character's weapon hits was missing (`btlmagic.s
  f_split`, called from `btlfight.s` at 31/A28D): a living monster with byte $38 = $4F splits into the first free slot
  unless both hands' weapons carry the no-split flag; the copy appears with "Divided" (`btlfx.s spl_anim`). Checked on
  formation 131 (the Death Claws split).

### 2026-12-04, pictures shown for a frame before they should be
- The owner: "the title screen - it shows the full title for a frame, then blanks out and does the title animation ...
  It shows up in some other little places, too." Found with a one-frame flash finder (SameBoy, every frame captured: a
  frame far from both its neighbours, or a full picture right before a flat one) run over boot / prophecy / title, New
  Game, Continue, Extras, soft reset, menus, walking, a battle won and a battle lost.
- The prophecy (`title.s tl_prophecy`): its first page showed whole for one frame, green, before it blanked and the
  lines faded in. Palettes 4-6 (hidden / fading / shown) were set in `pal_sh` but `pal_dirty` was not, so the window
  came on with the colours those palettes held before (the shown text in every line). Now uploaded in the V-Blank
  before the window shows. Finder: 0 frames over 1500 frames of prophecy and title.
- The battle's end ("The enemies were wiped out!", the results, a party wiped out): the gradient was turned off before
  the black, so the windows showed flat for one frame. `btlgfx.s btl_end` now sets the black palettes and the
  gradient's ramp at black in one V-Blank, as a fade's last step (`ui.s u_pstep0`), and only then turns the gradient off.
- The results' treasure line read "PotionTreasure:" (FF3's Japanese order, and the name cut at 15 letters). Now
  "Treasure: Potion" with the full name from NAME_BANK, its icon dropped (`btlwin.s rs_iname`; the battle message's
  item type the same, `btlmsg.s bm_iname`; message $29 is the only one of that type). The widest, "Treasure:
  Three-Section Staff", is 138 of the line's 144 pixels.
- Left as they are (the finder's other hits): the encounter transition's white flashes and the fade to white are meant.

### 2026-12-05, playthrough sweep: the story chain to the Sealed Cave and the Jinn
- A bot (scratch, never committed) plays the story with the release ROM: Ur, the Nepto shrine trigger, Cid's airship,
  the Sealed Cave (maps 103-106), the Jinn and Sasune. Engine faults it found and fixed:
  - World-map event triggers (FF3 3E/C6DF: a tile with p2 bit 7 runs trigger p2 & $7F for any vehicle) were missing:
    the trigger at (90,59) that opens map 95 (Cid's airship) never fired (`vehx.s vstep`, `event.s trig_id`).
  - The boulder at (81,54) on world 0 (3E/C603: refused on foot, by chocobo and by airship while $6020 bit 0 is set).
  - The vehicle event switches (3B ev_vsw: the airship / chocobo flags) and landing (`vehx.s veh_land` used map_at,
    which leaves the world tiles' ROM bank mapped in banked code: a hang on every landing; now `map_atb`).
  - **A battle's reload kept no npcs:** FF3 reloads the map after a battle (3F/E7F8) without loading its npcs again, so
    what an event moved, showed or hid stays. Ours reloaded the npc list, so the Jinn's event (2D/A6A5) waited forever
    for an object hidden mid-move ("13 13" after battle $4E). `cfgs.s pass_np` keeps them when `pass_bt` is set (a
    battle's reload); the prologue / epilogue's return (`event.s cut_go`, also 3F/E7F8) sets it too.
  - Bank 0 room: the $D9 / $DE / $DF event commands moved to CODE10 behind rst $30 stubs (test builds had overflowed
    bank 0 by the 17 bytes of the test hooks since the triggers' stubs).
  - **The canoe never moved** (since 2026-11-29): `veh.s veh_step` compared the vehicle with 3 for the ship's blocks and
    then returned `ret c` for every other vehicle with the compare's borrow still set (canoe = 2 < 3), so every canoe step
    was refused. The ship's check now runs only for the ship; no other `cp` / `ret c` pair of this kind in the engine.
  - Then: Sasune (Cid joins), Takka's ram (switch $14), the canoe across the lake, the airship blasting the boulder
    (event $11), Canaan (Cid leaves, event $34) and the giant bird to Dragon's Peak (world trigger 2, map 92) all play.
  - The bird's nest (map 94) and Bahamut ($55): FF3's must-flee fight (34/9E3C puts the max HP's high byte back into the
    current HP before each of his actions: he cannot be beaten by design, as on the NES); Run works and the event goes on.
  - **The guest's sprite showed the menus' leftovers** (Desch after the nest: a pink blob with "89" from the battle numerals):
    the menus use VRAM bank 1's sprite tiles and their closes (`menu.s menu_close`, `uflush.s fld_gp` / `fld_mir`) reloaded
    the people, the party and the vehicles but not the guest's tiles $10-$1F. They call `guest.s g_tiles` now (g_gfx's
    tiles without the world map colours); the status event (`event.s`, 3B/BA5D) reloads the guest too, so an all-toad or
    all-mini party has a toad / mini guest as in FF3.
  - After Bahamut: the party lands at (90,81) on world 0, boxed in with the forest of springs (map 185) and the entrance
    at (95,96), which FF3 opens only for an all-mini party ($77, 3C/9274): job change to White Wizard, Mini taught from
    the bag (event 7C's gift), cast on all from the Magic screen; then (95,96) leads into map 43. All of it plays.
  - The tiny village (maps 43-50): an Antidote bought in the item shop (map 46, npc $E3) and given with B to the sick
    villager ($56, item select 2C/8800 + 2 * $17: event B6) opens the wall passages; Shelco's stairs (45 -> 122 / 123)
    and the hidden road (179, 183) lead out to world 0 at (86,92). In the Viking area the Nepto temple (96) sends an
    all-mini party into the statue at (7,5) (trigger $25: SW $77 on, $52 off; event 3F -> map 97); the Giant Rat (map 100,
    battle $4F) falls to item attacks (a mini party's hits do 1 damage, as in FF3); Nept's Eye ($9B), then B on the statue
    ($68, event B0): the dragon's speech, the Fang of Water. FF3's battle item list takes A twice on an item (pick, then use;
    a second item or a hand would swap), as on the NES. All of it plays.
  - The Enterprise: boarded by stepping onto it, sailed round the inner sea (towns 55-66, map 93). The channel at
    (67,32) stays shut while $6020 bit 2 (switch 2) is on (3E/C4B8, `veh.s veh_sxb`), as on the NES. The Toad sage
    (map 68 via 67 at (31,48), npc $85, event 85: spell $F6) is reachable by ship on the near side. Two pools ask for an
    all-Toad party ($76, from the statuses when the trigger is stepped on, `event.s trig_ev` -> `ev_vsw`): map 124 at
    (17,13) (trigger $2A, event 45 -> map 125) and map 90 at (5,7) (trigger $29, event 43 -> map 116). Field Toad toggles
    on each target and a toad may still cast it (3C/9971, `magic.s`); in the test the statuses were set directly.
  - Through 125-133 to the Crystal of Fire room (134): Gutsco (battle $50, npc $90, present from the start in FF3's data),
    then the crystal (npc $91, event 87: switch 2 off, the party put out on the world map): the channel opens.
    Through 116-118 to map 119: battle $51, then npc $9C (event 89) gives the Dwarf's Horn ($9A); B with it on the dwarf
    $A1 in map 86 (item select: event B1): Gutsco's theft scene, the crowd ($5A) in map 107 gone (switch $57).
    The test bot took the lake route before the horn, an order FF3's data allows (nothing gates map 124 or the sage but
    Toad). All of it plays.

### 2026-12-05, battle party window: HP not squeezed (owner: "the first set of numbers ... crunched and compressed")
- The party lines gave the name cells 10-13 and HP cells 14-18 of a 10-column window, so "9999/9999" (35 px) had 32 and
  `bv_draw` dropped the current HP's letter gaps. The party window is now (9, 0, 11, 6): its left frame lies over the left
  window's right frame (`btlui.s pw_edge` puts it back on top whenever the left window is drawn again: commands, target
  choice), the name from cell 10 and the HP right-aligned to cell 19 from cell 15, or 14 when the HP is 33 px or more
  (`bv_wid`). Both numbers now have their 1-px gaps at every HP; only a name of six wide letters ("MMMMMM", 35 px) beside a
  four-digit HP loses gaps, in the name. The left window keeps its 10 columns (monster names reach 79 px).

### 2026-12-05, playthrough sweep (continued): the Salamander to Saronia
- Played on with the scratch bot (never committed) from the Dwarf's Horn: the Salamander, the Living Forest, the Gear of
  Time, the Enterprise's flight, the descent off the floating continent (metatile $64 on world 0 -> world 2 / 3 at
  (32,222), `veh.s .air`), the flooded world's ship and Elia (item select: a Potion on npc 02, event 96), the Water Cave
  and Kraken (battle 67), the surface rising, Goldor's manor (Magic Key on the locked door: event B2; battle 68, the chain
  let go), sailing world 3, the Enterprise shot down over Saronia (trigger 11, event 25), Alus joining (map 76, event 53),
  and the castle scene with Garuda (event 9E, battle 69). Checked, not faults: the Enterprise's white / orange sprite is
  the same tiles and palette on every world (it only shows less over Saronia's white castle); disembarking onto an
  entrance does not enter it (3E/C5B5), FF3's statues on world 3 reset the game by design ($D8) when walked through early.
- Fixed: event party steps one short after a repeat. FF3 clears the buttons ($20) at the start of every event command it
  runs (3B/A067), but the frame that reads a $FE n repeat runs none (fix:D247), so the last step's direction is used once
  more there: "C3 FE 0E" walks 15 tiles, not 14. Saronia's throne scene relies on it: the 15th step lands on the tower
  door, map 23 loads mid-event and the script goes on there with map 23's people (the king appears in slot 0). With 14
  steps the party stopped below the door, the second C3 entered the tower late, and the king's walk waited forever on a
  hidden object. `event.s ev_step .exec` now clears `ev_pad` per command run (and `ev_start`), `main.s` no longer clears
  it per frame. Checked against the NES itself (cynes, `build/ff3/cave.state` with the native build's save block
  poked in, map 22 entered by a poked entrance): the party's and the king's positions match frame for frame through the
  king's room to the battle.

### 2026-12-05 (later), playthrough sweep: the Nautilus, the sea floor, Noah's Lute
- Played on from Saronia (scratch bot): the Nautilus (Doga), diving (world 3 tile $1E with switch 07), the sea-floor
  cave (maps 122-132, its locked doors opened with the Magic Key) and Noah's Lute (map 131, event 59).
- Fixed: a map cell left from the previous map (seen in map 164's first view). `main.s q_mt` counted a queue entry
  before writing it; a V-Blank between the two flushed the half-made entry and reset the count, so the finished entry
  was never sent. The entry is now written first and `q_n` set after it.
- Fixed: the Nautilus not entering sea-floor caves, and steps by vehicle not following FF3: canoe and ship steps are
  ordinary steps (entrances and battles, 3E/C52D / C545), the chocobo never enters and never fights (3E/C50B, 3D/BCB2),
  airships drop entrances (3E/C6C5) but keep the battle check of `enc_world` (3D/BCB2), and underwater the Nautilus keeps
  the entrance flag (3E/C6BD) (`veh.s veh_step`). The parked Nautilus is drawn by `$6020` bit 6 (`veh_parked`).
- Checked, not faults: FF3's map trigger types C-E are chests (blocked; opened with A), not warps; the party hidden in a
  wall passage is FF3's own tile priority ($70).
- The Invincible (event A3 in map 180, its inside): A on board is FF3's jump (3E/C2FD), B goes inside; the party gets
  off through the inside's deck exit (map 180 trigger $3D, event 5B) only with switch $5F clear. Fixed: B never set
  or cleared $5F (FF3 3E/C292: the tile below, properties 1 & $81 -> set, else clear), so the deck exit stayed shut
  after event A2 set it, and nobody could leave the Invincible (`vehx.s veh_5f`, also for boarding it from outside,
  3E/C942). Fixed: event $CE parked the Invincible at the party's position inside map 180 instead of the world tile
  (FF3 3B/A199 stores $27 / $28; here the map stack's first entry: `vehx.s veh_ceoff`). Both in the vehicle bank;
  bank 0 is full (the first version did not assemble: overlap at 00:3E40).
- The Invincible's jump rewritten from FF3 (3D/B66F, 3E/C20E, 3E/D622 / D97E, 3C/87A1): A always jumps (sound $2C;
  in place when the tile three on has properties 1 & $30), the ship rises a pixel every other frame to 16 up, takes
  three steps at the top (FF3's $AF = 2, set again as the first step starts) and comes down (landing sound $26); its
  shadow stays on the ground (y $77, every other frame). Each step skips the passability test but takes C65D's look at
  the tile: a trigger's event, an entrance's flag dropped, the battle check; properties 1 bits $C0 left (or an event
  begun) end the jump after that step. No buttons while it jumps (3E/C1EA). Before: no rise, no sound, three steps
  with no checks, nothing when the tile was blocked. `vehx.s veh_jump / inv_jmove / inv_jdraw`; `veh_jn` holds FF3's
  $A6, with the top's steps left in its count bits (bank 0 WRAM has no free byte).
- Boarding the parked Invincible is B on foot (3E/C282 -> C27F -> C942), as in FF3; A on foot boards only Cid's airship
  or the Nautilus (3E/C303 / C328). The engine boarded it with A and ignored B (`vehx.s veh_bx / veh_binv`).
- Checked, not a fault: world 3's triggers $10 / $14 at (96, 219) / (96, 218) push the party back (event $24) unless
  switch $7C - the Nautilus flag that 3C/9274 sets from the vehicle - is on: a Nautilus-only passage.
- Checked, not faults (2026-12-05 sweep): Odin (event $57, npc $CD in maps 29 / 30 / 34, one layout with three
  arrival points from map properties bytes 0-1) is optional; his room is reached only through map 34, from the world
  entrance 25 -> map 224 -> 225 -> 227 -> 228 -> 34 (entrance ids count each type's trigger tiles in layout order,
  3A/91C8). The mountain-ringed area of map 49 (35, 108) is closed to every airship (property 1 bit 4, mask $10 for
  vehicles 4-7, 3E/C6CD) and is reached by the Invincible's jump over the one-tile ridges, e.g. (53, 93) -> (53, 96):
  played in the engine. The flame passages ($5B / $5C -> +2, event $71) open as in FF3.
  The Shinobi guarding the Kiku-ichimonji near Falgabard (map 51, npc $93, event $A4: BATTLE $7E, switch $45, item
  $34) is battle $17E: FF3's battle flags are the world id ($78, 3E/C053) and init battle (2E/9E8E) sets the battle id's
  msb whenever they are not 0, so every battle after the floating continent uses the upper 256 (the engine passes
  cur_world the same way). Played: beaten, switch $45 set, the sword given. (The bot's party had kept Tozus' Mini, so
  every hit did 1, as FF3's rule says; a bot fault.)
  Doga's Village (map 242) is reached only by the Nautilus' dive: down at a world-3 tile $1E (event switch 7, set in
  the Magic Circle Cave), along the sea floor, up in Doga's lake (3E/C786); played. Doga's Manor (57-59) lies behind
  the canyon at (96, 218): its trigger ($14) runs event $29 for the Nautilus / Invincible (switch 120 on, one step in)
  and $2A on the way out, and (96, 219)'s trigger ($10) turns walkers back (event $24), as FF3; played with the
  Nautilus. The Cave of Darkness (map 137, (212, 94)) sits in a pocket of valleys north of Amur that only the
  Invincible's jumps reach (FF3 3D/B66F: a jump moves only when the tile three on has property 1 & $30 clear, its
  steps end early on an impassable tile with & $C0 or a passable one with bit 6); flown there and entered, every jump
  landing where FF3's rule puts it.
- The sweep through the Cave of Darkness, Doga's Grotto (battles $6B / $80, the Syrcus and Eureka Keys), the four
  Fang barriers (world-3 triggers $0B-$0E: events $1D / $1F / $20 / $21 on foot with their switches, $1C pushing a
  vehicle back) and the canyon trigger $14 into the Crystal Tower's basin, the tower (181-187, 148-151, 219; battle
  $6C) and Eureka (231-241: guardians $6D-$71, the hidden passages of 241) - all as FF3.
  Found there: the map stack was 16 deep and the engine wiped the screen out before refusing an entrance, so Eureka's
  teleporters (each pass two maps: the warp room 73, then the floor) left a black screen at 238's stairs. FF3 keeps
  the stack on the CPU stack (3F/E2A1: x, y and map pushed, then a recursive map main) and refuses an entrance while
  SP is below $20 (3F/E299), before any sound or wipe; from a world map's SP $FB that is 45 maps. Now: STK_MAX 45, the
  stack in WRAM 5 $D700 (bank 5's battle area ends at $D64B; Sight uses the bank only on a world map, where the stack
  is empty), a full-stack entrance ignored before the wipe; the suspend point and the Sound Test places (now $100 a
  file at $B800) keep all 45 entries. Checked: refused at 45 with the map kept, entered at 44, popped 45 -> 43, a
  suspend point with 45 entries restored whole. After Eureka the way on is the teleporter room's door (74 / 75
  (14, 20)) to 156 and up through 188-196 to 203.
- The sweep to the end: up the tower (188-196, 203), Xande (204: battles $73, $79), the World of Darkness (205, 206,
  210-212, 216; the four guardians in 220-223: battles $74-$77, the Two-Headed Dragon $75 among them), the Cloud of
  Darkness (217: battle $78), the epilogue, the credits and THE END - **the game plays from New Game to its end**.
  (The Two-Headed Dragon wiped the bot's poked party; the NES does the same with that party from the same save block,
  battle id + $100 as on world 3 (3E/C053: Y = world id, the boss half), so not an engine fault: the bot now refills
  HP and lifts FF3's instant deaths in battle. "LVA0" on the epilogue's cards is the bot's level poke: FF3 keeps the
  level minus one, 1F/BC67 shows it plus one.)
  Found there: a light-blue bar under THE END - row 20's last nine cells kept the staff page's $FF tiles (solid in
  the ending graphics). cr_put (and the reveal's column writer) wrote VRAM straight after the frame wait, and the
  V-Blank's own work left too little of it, so the row's second half landed in drawing time and was lost. Both now
  write through cs_vput (each byte outside mode 3, interrupts off for the check and the write). Checked: THE END
  page clean, the strict SameBoy checker 0 from the epilogue through the credits to THE END.

### 2026-12-06, continuous sweep: one game from New Game to THE END (owner: "without segments")
- One game played by the scratch bot from New Game to THE END on the current build (the release of 2026-12-05,
  unchanged). The run stopped only where the bot itself could not go on; each time it was fixed and the same game
  went on from its own last state, never from another game's state. The order differed from the segmented sweep:
  the Crystal Tower's basin came before Doga's Grotto, Eureka before the tower's top. Everything else matched it:
  the Mini / Toad passages, the dives to the sea-floor caves, the Invincible (Cid inside, switch $5F), Doga's Manor
  (switch $77), the Fang barriers, Unne's Adamantite rocks (map 164, switch $38), Eureka's teleporters (73 between
  floors, the stack 12 deep after the round trips), the tower (188-196, 203), Xande, the four guardians, the Cloud
  of Darkness, the epilogue, the credits and THE END.
- **No engine fault found.** What I checked on the way and found faithful: npcs wandering onto stairs (3B/B0C5); the
  epilogue's blue town (event $D2, fix:D3AF: background colours darkened to blue and back); the flyover's grey frames
  (1F/B6D1: greyscale every other frame until $B7 = 5); "LVA0" on the cast cards (the bot's level poke $63; FF3 keeps
  level - 1, 1F/BC67 shows it + 1; the poke is now $62).
- Test aids (the bot only, never in the ROM): level 99 / 9999 HP / maxed stats, HP refilled and instant deaths lifted in
  battle, No Encounters (the game's own Sound Test code option), Magic Keys, Bomb's Right Arm x99 for the Mini fights,
  Run in the long flee fights. Bot logic added for this run: casting Mini / Toad at triggers that need it, dives to
  world-4 entrances, a way out of the tower's pocket by its other doors, Cid on the Invincible, event warps as map
  links (only the warp's last map counts as its destination: 73 is a passing map).

### 2026-12-07, header title (owner)
- The cartridge header's title is "FINAL FANTASY 3" (was "FF3 NATIVE"). A Color-only header has 15 title bytes
  ($0134-$0142, the Color flag $C0 at $0143), so "FINAL FANTASY III" (17) cannot fit; the owner chose this form.
  Lot Check 13/13, strict checker 0. Release ROM sent.

### 2026-12-07, the guest, the airships, Arena / Boss Rush, chest grammar (owner's list)
- **The guest (follower).** Three faults, all ours:
  - Through walls: FF3's queue of the party's steps holds four (3D/B6DA); a step the guest has not taken by then is
    dropped and its path leaves the party's. FF3's party never outruns it; ours can, with FF1's B Dash. Now a step
    about to be dropped is made at once (`vanim.s g_catch`), and while the party dashes the guest's frame runs twice
    (`g_framex`), so it stays two to four steps behind on the party's own path, as in FF3's walk.
  - Labored world-map steps: `main.s move` waited for the guest before every step on a world map. FF3 waits only
    where its 3E/C379 is called: an entrance stepped onto on foot (3E/C1B0) and boarding the Enterprise / Nautilus
    on foot (3E/C34F). Now the party walks a step every 16 frames with the guest a step behind; on a world-map
    entrance it stops until the guest has caught up into its tile, then goes in (`act_hold` / `act_held`, `g_await`).
    An event's entrance never waits (the opening's fall into the Altar Cave).
  - The guest after a vehicle: FF3 puts it at the party's tile when the party gets off (3E/C2FA chocobo, 3E/C5C1
    ship / canoe, 3E/C84E landing); ours kept its old place, so it showed there, away from the party. Now `g_init`
    at each of those, and while the party sinks into an airship the guest sinks with it.
- **Airships.** FF3's shadow under a flying airship (3E/D9DA: every other frame, OAM 4-5, `veh.s veh_sh`); FF3's
  lift-off and landing (3E/D697-D81D, `vanim.s`): a pixel every other frame from y $6F to $5F and back, a refused
  landing dips and rises again (3E/C7F6), the Enterprise turns from the ship into the airship and back (3E/D77D,
  D789, its frames from 0B/B100), the Nautilus dives into its splash (3E/D6F2, 3D/BEB7) and rises from the sea after
  surfacing (3E/C18A); on the world maps the guest and the parked vehicle take turns in front every other frame
  (3E/D899), so a parked craft is not hidden under the guest.
- **Arena and Boss Rush** in Extras, with FF1's unlock rules (`extras.s ar_avail` / `br_avail`): the Arena with a
  good save file and a monster met; the Boss Rush with a good save file and the final boss (the Cloud of Darkness,
  monster $E5) met. Code `src/arena.s` (bank CODE15), strings and the Arena's battle table from `build.py`
  (`arena_table`: for each monster FF3's own battle with it alone, a boss battle first; BDATA_BANK $7A00).
  - Arena: a file's party (the file screen) against any monster met (the Bestiary's list, "Arena" in its header;
    monsters with no battle of their own beep). The party is the file's again before each fight; nothing is kept
    (no EXP, Gil, items or game over: no victory screen, the Invincible bosses can be hurt). Victory! / The party
    fell. / Escaped., then back to the list on the same monster.
  - Boss Rush: Xande, the four guardians and the Cloud of Darkness in a row, each on its own map's backdrop, no
    healing between, timed by the play-time clock from 0. A loss or escape ends it. Cleared: "Boss Rush cleared!",
    Time and Best (h:mm:ss), "A new record!" when it is kept. The best time is in cart RAM bank 0 $AE40 ("BR",
    hours, minutes, seconds, a check byte), read and written with cart RAM on only around the access.
  - The Extras hand stays on the row it came back from (`xm_keep`).
- **Chest messages** (owner's rules): "Inside the chest, there was a Potion! / an Elixir! / were Wooden Arrows! /
  was 500 Gil! / was Excalibur!". Every item and spell gets a class at build time (`tools/gb3n/chestgr.py`: plural
  names "were"; unique and proper names, mass nouns (... Armor / Mail / Garb) and spells "was"; else "a" or, before
  a vowel sound, "an"; "a Eureka Key"), kept in byte 30 of the name's dialogue copy (NAME_BANK) and printed by text
  code {23:00} (`text.s`). Names keep their usual casing. Every name the rules list is checked against the ROM.
- Checked in SameBoy: New Game into the Altar Cave; chests with a Potion, an Elixir, Wooden Arrows, Tyrfing, Tusk
  Shell Armor, Fira, Leather Armor and Gil; the guest walking, held at a cave entrance, boarding / flying / landing
  the Nautilus (refused over forest), coming back out at the party's tile and following; the Arena (win, back to the
  list, back to Extras); the Boss Rush (a loss to the Two-Headed Dragon; a clear with the time kept, a slower clear
  leaving it). Found on the way: the first version of the entrance hold clobbered A before `do_act`, so New Game's
  entrance ran as an exit (back to the world map); fixed before release.

### 2026-12-07 (later), one target or all (owner: "pressing left on the furthest enemy, or right on the party")
- **FF3's left / right in target selection** (32/9C34, 9C3F): in a normal battle Right is 9CDC (on past the
  monsters to a member, on a member all members) and Left is 9C80 (on a member back to the monsters, past the
  furthest monster all the monsters); a back attack swaps them. Ours had them the wrong way round on the monster
  side (patched on the member side), and FF1's free targeting (`ts_free`) kept the place when nothing lay that
  way, so the switch to all monsters never ran. Now `ts_free`, with no monster in the pressed direction, takes FF3's
  edge: towards the party a member, away from it all monsters (`ts_allm`). As in FF3, an action that does not
  allow groups ($B3 bit 0 clear: Fight, single-target spells and items) refuses the switch and keeps its target.
- **A hand on every target** when several are chosen (all monsters, all of a kind, all members): sprites 24-39 hold
  four hands, steady; five to eight monsters show FF3's halves, slots 0-3 and 4-7, on alternate frames (32/9A93; the
  sprite budget is four hands). At most 6 sprites on a line. `btlui.s ts_hands`.
- Fixed with it: `ts_input` kept the place to restore in `btl_tmp`, which `ts_free`'s `num_xy` uses, so a refused
  switch left garbage targets; it now keeps them on the stack, as FF3's PHA / PLA.
- Checked in SameBoy (a Red Mage with every spell, forced battles 0 and 3): Fira left past the last goblin to All
  and back, right to a member and to all members and back; Break and Fight refusing both; six monsters alternating.

### 2026-12-08, Minimum, a stray ship / airship, battle Magic list (owner)
- **Ship / airship shown every 16 tiles** (owner: "showing the ship or Airship every x amount of tiles"): the parked
  vehicles' screen position was taken from the tile difference times 16 in 8 bits, so a vehicle 16, 32, ... tiles
  away in either direction came round onto the screen (the airship parked at (44, 125) showed at (44, 61)). Now a
  parked ship / airship / Nautilus / Invincible is drawn only within 8 tiles of the party (`veh.s veh_near`, the
  difference taken mod 256 so the world maps' wrap is kept); the Invincible kept its own check that its anchor tile
  is on the screen. Checked in SameBoy with the vehicles poked 2 and 16 tiles from the party: the release before
  showed the ghosts, this build shows only the real ones.
- **Minimum from the map**: casting works as FF3's field magic (3C/9ABF -> 9AA5): it toggles Mini on one member or
  all, refused with "Can't change size." only on the maps whose flags byte ($53, 39/BC00 / 39/BD00) has bit 5 set
  (Tozus and its back passage among them: there the party must stay small), and never on a world map. Tested on a
  world map (one member, all, and back). **Wrong: it did not work** (see 2026-12-09); that test had MP poked into
  every level and a save whose byte $6002 happened to be small, so it missed the fault.
- **Spell icons in dialogue** (owner: "Minimum does not have the proper icon"): the lines that name a spell as a
  spell now show its icon before the name, as the menus and the chest messages do: "Got [white]Minimum from Desch.",
  "Received the magic [white]Toad!", "Got the summon magic [summon]Catastrophe!", ... (`text.py SPELL_ICONS`: 13
  strings; the icon byte is the name's own from FF3's names table; every placement counted at build time). The
  Famicom's dialogue has no icons (checked in the Japanese ROM). Bahamut / Leviathan as beings are left alone.
- **Icons in the dialogue box drawn in the menus' colours**: FF3's icon tiles $70-$75 (ring, star, summon, white,
  black) took the letters' palette DG_Q, whose colour 1 is the letters' shadow (the summon orb came out navy); a cell
  printed with an icon now takes the frame's palette (black, grey, the gradient, white), as in the menus (`text.s
  t_putc`). Found with it: the page drawer (`wipe.s`) set `win_dirty` to 1, dropping the attributes' bit, so
  attribute changes made while a page was typed never reached the screen; it now ORs.
- **Battle Magic list** (owner: "easier to swap through ... start at the highest level achieved, or if cursor memory
  is on, at the last Magic you used. Left and right should quickly jump to the next pages"): Left / Right turn the
  page (two levels), keeping the place (`btlact.s bmg_mem`, called from `btlmagm.s`; bank 110 had no room); the list
  opens on the first spell the job can cast from the highest level down (FF3's top row is the highest level with
  MP, which can hold no spells), or with Config's Cursor on Remember on the member's last spell (`bmg_last`, kept
  between battles). Found with it: the battle commands' Cursor: Remember never carried over to the next turn (it
  read FF3's $7AC3, which FF3 clears at every turn's start); it now has its own `cmd_last`. Checked in SameBoy: a
  Red Mage with only Lv1 spells opens on Fire (Lv8 empty); with every spell opens on Lv4's Break, Right to Lv2 and
  no further, Left back; Blind cast in round 1, round 2's A opens Magic on Blind; Cursor: Reset opens on Fight and
  the top spell.
- build.py: bank 0's limit noted as $3E40 (water.s's fixed block; the assembler refuses overlaps), not $3E00.

### 2026-12-08 (later), the intro's lines stay white (owner: "after the intro text fades in, it goes one color darker")
- The prophecy before the title: each line fades in to white ($30) and then, as on the Famicom (3A/87E6), dropped to
  light grey ($10) while the next line faded in. Now the shown lines keep the white (`title.s PR_INK`); A on a whole
  page steps them down light grey, grey, then gone (it went grey, then gone). Checked in SameBoy: shown lines stay
  (239, 239, 239) through the page; the page turn 156 -> 82 -> blue.

### 2026-12-09, Minimum (and every field spell) refused under Modern MP (owner)
- Owner: Minimum plays the error sound from the main menu everywhere, for a White Mage or a Red Mage with MP to spare.
  Cause (`magic.s mgx_check`): under Modern MP the cost check (`mg_mpok`) far-calls `mpf_short`, which returns with HL
  in Modern's pool ($C830 + 2 member, H = $C8); the next test, "caster dead / stone / toad / silenced", set only L
  (caster + 2) and so read $C8xx instead of $C9xx: for the first member $C802, a parked vehicle's coordinate, for the
  others other GS bytes. Any value with bits 4-7 set refused the spell with the error sound: Cure, Minimum, Exit,
  everything cast from the Magic screen. Classic and Adjusted were not affected. Fixed: H set to $C9 again after the
  check. The other calls into mpx.s use no register afterwards (all checked).
- Why it slipped through on 2026-12-08: the test poked spells and MP into a save that was on Classic MP and had 0 in
  that byte. Checked now on the release ROM from a save file loaded at the title (no state from another build): White
  Mage with Mini only and MP 5/5 3/3, as member 1 and member 3, Classic / Adjusted / Modern, vehicle byte $00 / $40 /
  $C5: 18 of 18 cast (the build before: the error sound with $40 under Modern); a town (Classic / Adjusted / Modern
  set through Config) casts too; the screen shows the target window, the member made small and the pool lower.

