# FFE — Faithful English translations of Final Fantasy I, II and III (Famicom) and of the Pocket Monsters games (Game Boy)

A from-scratch English translation of the three Famicom Final Fantasy games,
done directly from the Japanese ROM text. It does not use any existing human
translation as a source.

ROM images are **not** included and must never be committed. The patches target:

| Game | File | SHA-1 (with iNES header) |
|---|---|---|
| Final Fantasy I・II (Japan) | `Final Fantasy I, II (Japan).nes` | `4b22c2c88fc71eacf270ea51ef218944bb4c536a` |
| Final Fantasy III (Japan) | `Final Fantasy III (Japan).nes` | `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` |

The seven Japanese Pocket Monsters games are translated in the same way, each in two versions that differ only in
the names of the Pokémon and of the moves: names made from the Japanese (Hitokage, Embers), and the localized ones
(Charmander, Ember). Patches: `patches/`; names: `docs/glossary-pokemon.md`; how it works: `docs/pokemon-text-engine.md`.

| Game | SHA-1 of the Japanese ROM |
|---|---|
| Pocket Monsters Aka / Red (Rev 1) | `ef74c79cded14204ac79e77f4964d9cb25003120` |
| Pocket Monsters Midori / Green (Rev 1) | `4b97cd44aa3f0dd290bfe7b3ac17b7bd8270897b` |
| Pocket Monsters Ao / Blue | `0da501e3e5c51ab8fef55b092dcdd7e6b050e424` |
| Pocket Monsters Pikachu / Yellow (Rev 3) | `a40298a8123613ee60cd7aab204d788b8425976e` |
| Pocket Monsters Kin / Gold (Rev 1) | `a222402235d484ee8e39f3f31bae57cf13daf585` |
| Pocket Monsters Gin / Silver (Rev 1) | `a11d5ddc26eb826086593f82370b15d16404d33e` |
| Pocket Monsters Crystal Version | `95127b901bbce2407daf43cce9f45d4c27ef635d` |

## Translation rules (set by the project owner — binding)

1. **Absolute authenticity.** Translate what the Japanese says, in its tone and
   register. Do not soften, localize, modernize or "improve" the content.
2. **No censorship whatsoever.** Religious, violent, crude or sexual content
   and names stay as they are in the Japanese.
3. **Full-length names.** Enemy, item, magic, job and other name tables
   get expanded (code + ROM space) so each name is shown in full, as the
   Japanese player saw it. Do not abbreviate a name to fit an old byte budget.
4. **Identical experience.** Keep line breaks, pauses (‥‥), who-speaks
   markers and pacing as close to the original as the English allows. Every
   string in the game is translated: dialogue, menus, battle text, names,
   credits and the title/intro screens.

## Layout

- `tools/` — analysis and build tools (Python 3)
  - `dis6502.py` — 6502 disassembler; `tiles.py` — 2bpp tile viewer
  - `emu/` — patch + script to build a headless emulator (cynes) with 512KB
    MMC1 support, used to check text in-game
  - `ff3/` — FF III character table and script extractor
  - `pm/` — Pocket Monsters: extractors, text engine, builder, checks (`release.py` makes all patches)
- `docs/` — technical notes on each game's text engine
- `script/` — extracted Japanese script and English translation, one file per
  table (JSON: `id`, `ja`, `en`)

## Credits

Translation and hacking: Claude (Anthropic), for the owner of this repository, who set the rules above. The games are by
Square, and by Game Freak, Creatures and Nintendo. No credit was added to the games; their staff rolls name
the original staff.
