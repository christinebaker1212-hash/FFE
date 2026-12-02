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
- Data: ROM banks 130-131 (index of 256 x 3 bytes, then the entries).
- In the game (`tools/gb3n/src/bst.s st_page`): A on a met monster's page opens its Strategy page ("A: Strategy"
  set into the picture window's frame shows it has one); Left / Right / A turn pages when there are several
  (A on the last one goes back), B back. The page counter shows only for entries of more than one page.
- Checks run: every page opened in SameBoy (Color) with the strict Lot Check checker at 0; Lot Check 13/13.

## Found on the way
- `ui.width` did not count the spell icons ($70-$7F) as the icon cells `u_text` gives them: lines with a spell
  icon ran off the window. Fixed for every screen.

## Data pages (proposed 2026-12-02; mock-ups sent, waiting for the owner)
Pages: 1 the picture (LV, HP, EXP, Gil, as now), then the data pages, then the strategy. All values from the ROM.
- Elements: the seven elements as a grid of our own small element glyphs (FF3 has no element icons), each
  marked Weak (green) / Res (grey) / Abs (red) / -. In the game the glyphs would be sprites, each with its own
  OBJ palette, so each element keeps its colour.
- Attack: hits per attack and the ailments its hits cause.
- Uses (owner: "there are enemies that will use far more attacks than that. Plan for that"): the script holds 8
  entries, up to 6 different ones in FF3 (the final bosses; Kumkum, Hellcan Mage, Pygman 5).
  - Ordinary monsters pick one of the 8 at random on a special-attack turn: each attack gets a line with its own
    chance per turn, rate x (its entries / 8), and Fight the rest (Kumkum: Death 20%, Breakga 20%, Thundaga
    20%, Fight 20%, Blizzaga 10%, Firaga 10%).
  - Bosses use the script in order: the 8 steps numbered, in two columns, with the special-attack rate.
  - The data pages are laid out at build time and grow to fit: elements, attack and uses on one page; drops (every
    item with its chance from the 8 slots), Steal (every item with its chance from the 4) and Capacity on the next.
- Mock-up scripts: the session scratchpad's `mock/bmock.py`, `mock/bmock2.py` (not in the repository).
