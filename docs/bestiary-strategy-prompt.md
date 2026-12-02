# Prompt: Bestiary Strategy pages for Final Fantasy I and Final Fantasy II

Copy the section for the game into that game's session. Both follow the decisions in
`docs/bestiary-strategy.md` (made for FF3, binding for all three).

---

## FF1 (native build, `tools/gbn/`)

Add Strategy pages to FF1's Bestiary, as FF3 has them (`docs/bestiary-strategy.md`: read it first, all of it).

1. Source: the monster strategy notes of cour89.com's FF1 guide (the "完全攻略" series; find the monster pages
   under cour89.com/ff1/, as FF3's are at cour89.com/ff3/monsters/001-197.php). Fetch them slowly with plain
   requests, keep them in your scratchpad, never commit them. The author's permission covers the FF1 site
   (`docs/credits.md`, 2026-12-02). The credit stays in `docs/credits.md`; no credit line in the game.
2. Match each site entry to FF1's monster by its Japanese name (check every match against the ROM's names; list
   the site pages that have no NES monster: remake-only monsters).
3. Write each entry as a fight strategy for the monster as the NES game plays it: translate the note, then set
   every fact to what the user's ROM says and change the advice with it. No notes, nothing only a remake has
   (its events, commands, items, weapon types, HP or rules), no place or formation detail you cannot confirm.
   No text names another release (Famicom, NES, GBA, PSP, remake).
4. Facts come from FF1's own data, read at build time from the user's ROM (the disassembly,
   github.com/Entroper/FF1Disassembly in `build/ref/`, says where): enemy stats (HP, attack, hits, defense,
   evasion, magic defense), weaknesses and resistances (elements), the category bits (undead, dragon, ...),
   what its attacks inflict, its magic and skill scripts and their rates, gold and experience. Weapons named
   for an element or a category must have it in their data.
5. Names and icons as FF1's English translation spells them; spell and item names drawn with the icons FF1's
   native build already uses (taken from the user's FF3 ROM at build time).
6. Build step as FF3's: a text file (page, monster, text, claims), a checker that tests every claim against the
   ROM and stops the build on a mismatch, refuses unknown names and characters the font lacks, and lays the
   pages out for the small font. A on a met monster's page opens it; Left / Right / A turn pages; B back.
7. Plan for the data pages too (`docs/bestiary-strategy.md`, "Data pages"): monsters with many attacks get one
   line per attack with its chance, bosses with fixed patterns their order, and the pages grow to fit. Work drop
   chances out from the game's own victory code, not the item table alone (FF3 first rolls whether anything drops
   at all; most of its monsters never drop), and make the strategy checker read drops the same way.
8. Check every page in SameBoy with the strict checker at 0 on Color, DMG and SGB; log the work in
   `docs/ff1-native.md`; commit and push; send me a release ROM.

---

## FF2 (the FF2 session's engine)

Add a Bestiary with Strategy pages to FF2, as FF3 has them (`docs/bestiary-strategy.md`: read it first, all of
it). If FF2 has no Bestiary yet, build FF1's (`tools/gbn` Extras) first, adapted to FF2's style.

1. Source: the monster strategy notes of cour89.com's FF2 guide (the "完全攻略" series; find the monster pages
   under cour89.com/ff2/). Fetch slowly with plain requests, keep them in your scratchpad, never commit them.
   The author's permission covers the FF2 site (`docs/credits.md`, 2026-12-02). The credit stays in
   `docs/credits.md`; no credit line in the game.
2. Match each site entry to FF2's monster by its Japanese name; check every match against the ROM's names and
   list the site pages with no NES monster.
3. Write each entry as a fight strategy for the monster as the NES game plays it: translate, then set every fact
   to the user's ROM and change the advice with it. No notes, nothing only a remake has, no unconfirmed place or
   formation detail, no other release named. Use this project's FF2 names (`docs/glossary-ff2.md` and the
   translation as inserted).
4. Facts from FF2's own data at build time (the everything8215/ff2 listing in `build/ref/` says where): HP, MP,
   attack, hits, defense, evasion, magic defense, weaknesses / resistances, what its attacks inflict, its spells
   and their levels, drops, gil. FF2's growth rules (skills levelling by use) can shape the advice where the
   data supports it.
5. Spell and item names drawn with their in-game icons.
6. Build step and checks as FF3's (`tools/gb3n/strategy.py` is the model): claims checked against the ROM at
   build time, unknown names refused, pages laid out for the small font; A / Left / Right / B as FF3.
7. Plan for the data pages too (`docs/bestiary-strategy.md`, "Data pages"): monsters with many attacks get one
   line per attack with its chance, bosses with fixed patterns their order, and the pages grow to fit. Drop chances
   from the game's own victory code, not the item table alone, and the strategy checker reading drops the same way.
8. Strict checker at 0 on every system FF2 runs on; log the work in FF2's status doc; commit and push; send me a
   release ROM.
