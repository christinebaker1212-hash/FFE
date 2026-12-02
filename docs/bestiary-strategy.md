# Bestiary Strategy pages: everything decided (FF3, 2026-12-01 / 12-02)

The owner's decisions for the Bestiary's Strategy pages, in the order they were made, and how the FF3 port
implements them. FF1 and FF2 follow the same rules (prompt: `docs/bestiary-strategy-prompt.md`).

## Source and permission
- Source: the 攻略法 (strategy) notes of "ファイナルファンタジー3 完全攻略", cour89.com/ff3/monsters/001-197.php
  (a guide to the DS / PSP / iOS / Android remake).
- The author gave permission by e-mail (2026-12-01) to translate the site for this project, credited; the reply
  is quoted in `docs/credits.md`. The owner has the same author's permission for the FF1 and FF2 sites too
  (2026-12-02). The credit lives in `docs/credits.md` only (owner, 2026-12-02: "remove the
  credits from the game itself").
- The site's pages are never committed: they were fetched politely (plain requests, slowly), kept in the session
  scratchpad, and only our English text is in the repository.

## What the pages say (owner, 2026-12-02: "match their NES counterparts EXACTLY, without any strangeness, and
## changing fight strategies when applicable")
1. Each entry is a fight strategy for the monster **as the NES game plays it**. The translation was the
   starting point; every fact was then set to what the user's ROM says, and the advice changed with it
   (Bomb: fire is its weakness and it may self-destruct at any HP; the Gold monsters resist lightning, so leave
   lightning weapons aside; Flame Demon breathes Flame nearly every turn).
2. **Nothing only the remake has**: not its hero (Luneth), events (Mognet), commands (Darkness, Advance),
   weapons (Bronze Knuckles, Light Arrows, Behemoth Knife, Dragon Lance, Trident, Heavy Lance, Thunder Lance),
   weapon-type weaknesses, HP values, Steal's job-level rule, or "acts twice a turn".
3. **No notes.** The first version kept the translation and added "Note: here..." corrections; the owner
   asked for the entries themselves to be right instead.
4. **Lot Check wording** (owner, 2026-12-01): no text in the game names another release (Famicom, NES, DS,
   "remake"). This covers every screen, not only the Bestiary (the Game Style / Config help was reworded too).
5. **Names are the game's own**: items, spells and places as the user's ROM spells them (the remake's Flame Rod /
   Ice Rod / Light Rod are FF3's Burning / Freezing / Shining Staff; "Cave of the Magic Circle", etc.).
6. **Icons, not marks**: the site marks magic with ● / ○ and items with 「」; in the game every spell and item
   name is drawn with its in-game icon.
7. **Only what can be checked**: places and formation details the ROM cannot confirm were left out; a split
   ("divides") is named only where the monster casts Multiply.

## Facts each entry may state, and where they come from (FF3 NES, bank $30 / $10)
- Weak / resisted / absorbed elements: monster record 30/8000 + 16 id, bytes 5 / 11 (strong, minus the weak
  ones) / 13 bit 0 (absorb the strong ones). Weakness wins over resistance in FF3's damage code.
- Undead: weak to holy (FF3's own test); healing magic and items hurt them, Raise / Phoenix Tail kill them.
- What its attacks inflict: byte 10 (bit 0 set: status 2 = paralysis / sleep / confusion / gradual stone).
- What it casts and how often: the script 30/9200 + 8 x byte 14 (8 entries picked at random) and the rate,
  byte 3, a percent each turn with no HP condition. Script entry $39 is Flame (only when the rate is not 0).
- Hits per attack: the attack multiplier, first byte of stat set 30/9000 + 3 x byte 9.
- HP: bytes 1-2. Capacity: 39/B2AE + id.
- Drops: item set 10/9B80 + 8 x (byte 15 & $1F); slot chances 48/48/48/48/24/24/12/4 of 256. Steal takes the
  first four at 48/48/48/112 of 256, at any job level.
- Weapons named for an element were checked in the weapon records 30/9400 byte 0 (spears and the Air Knife:
  wind; Thunder Spear: lightning + wind; Serpent Sword: lightning; Wightslayer, Holy Lance, Holy Arrows: holy;
  Salamander Sword: fire; Freeze Blade: ice; Hell Claw, Ashura, Kotetsu, Kiku-ichimonji, Masamune, Ragnarok:
  dark). Burning / Freezing / Shining Staff cast Fire / Blizzard / Thunder when used (byte 4).

## How it is built and checked
- Text: `tools/gb3n/strategy_en.py`, one entry per monster: (site page number, FF3 monster id, text, claims).
- Every entry lists the claims its text relies on (weak:E, resist:E, absorb:E, noweak, undead, st:S, nost,
  casts:X, nocast, drop:I, steal:I, hp=N / hp<N / hp>N, hits=N). `tools/gb3n/strategy.py` checks all of them
  against the user's ROM at build time and stops the build on any mismatch; it also refuses a {Name} the ROM
  does not have and any character the font cannot draw.
- Layout at build time: the small font, lines of 144 pixels, at most 4 icons a line, pages within the menus'
  tile pool, breaks after paragraphs or sentences, no lone last line. All 193 entries fit one page each.
- Data: ROM banks 130-134 (index of 256 x 3 bytes, the element glyphs and palettes, then the pages; with the data
  pages below).
- In the game (`tools/gb3n/src/bst.s st_page`): A on a met monster's page opens its pages (now "A: Data"
  set into the picture window's frame shows it has one); Left / Right / A turn pages when there are several
  (A on the last one goes back), B back. The page counter shows only for entries of more than one page.
- Checks run: every page opened in SameBoy (Color) with the strict Lot Check checker at 0; Lot Check 13/13.

## Found on the way
- `ui.width` did not count the spell icons ($70-$7F) as the icon cells `u_text` gives them: lines with a spell
  icon ran off the window. Fixed for every screen.

## Data pages (built 2026-12-02; owner: "Black magic should be Black. White magic should be white ... Other than this, proceed.")
Pages: 1 the picture (LV, HP, EXP, Gil, as before), then the data pages, then the strategy. Every value is read from
the user's ROM at build time (`tools/gb3n/strategy.py data_pages`); spell and item names keep the game's own icons
(black magic black, white magic white, as in every other menu).
- **Elements**: a row of seven small element glyphs (our own drawings, FF3 has no element icons): fire, ice,
  lightning, wind, earth, holy, dark. In the game they are sprites (OAM 24-30: entries 0-23 are the members'
  pictures, which `ul.s` outlines), each with its own OBJ palette, so each keeps its colour. Under each: Weak
  (green), Abs (red), Res (grey) or - (white). Weakness wins over resistance, as in FF3's damage code.
- **Attack**: hits per attack and what its hits inflict, in the game's words (gradual stone is "Petrifying", the
  battle message's word). **Capacity**: 39/B2AE.
- **Uses** (owner: "there are enemies that will use far more attacks than that. Plan for that"): a monster that
  never uses a special attack shows "Fight only". Ordinary monsters: one line per attack with its chance per turn,
  rate x (its script entries / 8), then Fight (Kumkum: Breakga, Thundaga, Death 20%, Blizzaga, Firaga 10%, Fight
  20%). A monster uses its script in order only in battles whose count byte (2E/8000 + 2 id + 1) has bit 6 set
  (FF3's boss battles: 31/A866 after the flags are rotated), so `strategy.py in_order` reads the battle table: in
  order = met in such a battle and in no random encounter (the groups the world maps and dungeon maps use). Those
  get "In this order, N% of turns" and the 8 numbered steps in two columns, unless the script is one attack eight
  times (order changes nothing: plain lines as above). Ten bosses have a mixed script in order (Unne among
  them). A first version used the picture size (graphics class 6) and was wrong both ways
  (Vulcan shown in order, Unne at random); checked against the event battles (F7 xx) of the listing's event dump.
  The page is checked at build time to stay inside the window.
- **Drops**: the chance a defeated monster leaves each item, as FF3's victory code does it (35/BC7E): first a roll
  of random 0..6 (fix:FBEF, rounded) below the top three bits of record byte 15 (21 / 64 / 107 / 149 / 192 / 235 /
  256 of 256; 0 = never), then the eight slots of 10/9B80 + 8 x (byte 15 & $1F) at 48/48/48/48/24/24/12/4 of 256.
  FF3's random table is a permutation of 0..255, so these figures are exact. Under 10%: one decimal (a drop can be
  0.1%). 184 of the 231 monsters never drop anything ("None"); most others drop on 8% of defeats; the Dragon Zombie,
  Iron Claw and Terrible Dragon on every one.
- **Steal**: which item a successful Steal takes (the first four slots, 48/48/48/112 of 256; an empty slot fails).
  Whether it succeeds depends on the thief (level + job level), so it is not shown.
- The pages grow to fit: Drops and Steal share a page when they fit (the blank row between them dropped if that
  makes them fit), else Steal takes the next one. 655 pages over the 231 monsters, ROM banks 130-134.
- The strategy checker reads drops the same way: a `drop:` claim on a monster whose roll is 0 stops the build (it
  caught one entry, page 19, now rewritten; entry 18's "and bows" went too: FF3's bows carry no element).
- In the game: A from the picture page opens the data pages ("A: Data" in the picture window's frame); Left /
  Right / A turn pages (A on the last goes back), B back; the page counter in the header.
- Mock-up scripts (not in the repository): the session scratchpad's `mock/bmock.py`, `mock/bmock2.py`.

## FF1 (2026-12-02, tools/gbn)
Built from the FF1 prompt (`docs/bestiary-strategy-prompt.md`), on FF1's own data:
- Source: cour89.com/ff1/monsters/ (115 pages, numbers 1-123) and /ff1/bosses/ (the 13 boss pages, numbered in the
  monster list's gaps); matched to FF1's 128 by the ROM's Japanese names (script/ff1/monsters.json), with three
  renames confirmed by stats and place (海サソリ = うみサソリ, イビルアイ = Beholder, デスアイ = Death Beholder) and
  the boss pages by order and HP (first / second fights). No site page lacks an NES monster; the shrines' bosses
  (cour89 129+) belong to the Dawn of Souls page and are not covered.
- Text `tools/gbn/strategy_en.py`, checker and layout `tools/gbn/strategy.py`. FF1's claims: weak / resist / noresist
  (FF1's 8 element bits), cat (dragon, giant, undead, were, water, mage, regen), st (the attack's ailments), casts
  (spells and skills by name, a skill also by its effect from its magic record: Glare(stone), Glare(death),
  Glare(numb), Glare(damage), Poison Gas(stone / death / damage), ...), good:Weapon (a weapon whose element it is
  weak to or whose category it has, from the weapon records as this engine applies them), uses:Item=Spell (what an
  item casts when used), and its numbers (hp, hits, dmg, df, ev, acc, mdef, exp, gil).
- What changed from the notes: no drops, no Phoenix Down / Ether / Elixir / Echo Herbs, no Defend command (FF1 has
  none: "guard" became keeping HP topped up), no remake numbers (Chaos 2000 HP, not 20000; Tiamat 1000), no places
  or group sizes the ROM cannot confirm; the Rune Blade only where the monster has the mage bit (Lich, Ogre Mage),
  the Flame Sword for the Vampire (fire, and it hits undead).
- Data pages (FF1 has no item drops or Steal): Attack (damage x hits), Accuracy, Mag.Def, Inflict; Spells and Skills
  with their chance per turn (a spell when random 0..128 is under the magic rate: rate / 129; a skill likewise under
  its rate from what is left; else Fight) and the order they are used in (FF1 walks each list in turn); Found.
- In the game (`src/extras.s bs_detail2`): A on an entry opens its pages (data, then Strategy: "n/m" in the header);
  A / Right next, Left back, A on the last or B back to the entry. Strategy text in the battle's small font, drawn at
  run time from the laid-out text (`sg_line` / `sg_out`, glyphs `sg_glyphs` in bank 107): 6 lines a page on every
  other row, tiles $92-$FD (on the Color in VRAM bank 1, as the window cells' attribute, with the letter shadow).

