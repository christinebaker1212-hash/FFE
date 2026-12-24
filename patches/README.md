# Patches (BPS)

Apply with any BPS patcher (Floating IPS, beat, Rom Patcher JS) or `python3 tools/bps.py apply`.
Work-in-progress builds; see the commit log for what each contains.

| Patch | Apply to (SHA-1 with iNES header) | Result (SHA-1) |
|---|---|---|
| `ff1_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy (English, MMC5) `76aa4d30f87dea57a9ccdeadeb0d9b93160d8f61` |
| `ff2_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy II (English, MMC5) `0e76a60d64c8cdd76f9b68e2f01ec8723a9a94da` |
| `ff3_en.bps` | `Final Fantasy III (Japan).nes` `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` | Final Fantasy III (English, MMC5) `4a7f1ae4c89305cf161aa3d78fd4416548663f99` |

The results are MMC5 (mapper 5) ROMs: the FF I・II cartridge is split into two standalone
games, and FF III is moved to MMC5 for the room the English needs (1 MB). Use an emulator
with MMC5 support (Mesen, FCEUX, Nestopia, puNES...).

## Pocket Monsters (Game Boy)

Two versions of each game: `_en` has the names of the Pokémon and of the moves from the Japanese, `_en_localized` the localized ones.
Everything else is the same. Checked with PyBoy.

| Patch | Apply to (SHA-1) | Result (SHA-1) |
|---|---|---|
| `pokemon_red_en.bps` | Red (Aka) Rev 1 `ef74c79cded14204ac79e77f4964d9cb25003120` | `ff8867e0554916ccf64e3f4e42d79b36d7cdf670` |
| `pokemon_red_en_localized.bps` | Red (Aka) Rev 1 `ef74c79cded14204ac79e77f4964d9cb25003120` | `f3a1a9b6b86ea317e392ea7ea7dc8a14a091dafd` |
| `pokemon_green_en.bps` | Green (Midori) Rev 1 `4b97cd44aa3f0dd290bfe7b3ac17b7bd8270897b` | `0a8303ba75f9d11a698e9b3210d97c54104bbcca` |
| `pokemon_green_en_localized.bps` | Green (Midori) Rev 1 `4b97cd44aa3f0dd290bfe7b3ac17b7bd8270897b` | `8048778357a285532ffed0aeb0d9e7521c909e3c` |
| `pokemon_blue_en.bps` | Blue (Ao) `0da501e3e5c51ab8fef55b092dcdd7e6b050e424` | `6d8d19f13414fa50c36bdf4cc0872d1455e0aed7` |
| `pokemon_blue_en_localized.bps` | Blue (Ao) `0da501e3e5c51ab8fef55b092dcdd7e6b050e424` | `deaad68ff9e045d5f55766d17bb1e7087bc8b0f9` |
| `pokemon_yellow_en.bps` | Pikachu (Yellow) Rev 3 `a40298a8123613ee60cd7aab204d788b8425976e` | `e705ae5a9611f2b1596ef72a93f0b381cd5032f3` |
| `pokemon_yellow_en_localized.bps` | Pikachu (Yellow) Rev 3 `a40298a8123613ee60cd7aab204d788b8425976e` | `bbc3fdb071f853dfecd6c5643d62d795c80027b8` |
| `pokemon_gold_en.bps` | Gold (Kin) Rev 1 `a222402235d484ee8e39f3f31bae57cf13daf585` | `a2d95faa43fdd8bc5a52adc5c726df8bb02f6936` |
| `pokemon_gold_en_localized.bps` | Gold (Kin) Rev 1 `a222402235d484ee8e39f3f31bae57cf13daf585` | `c45041fc829462f8201e620b4fe2684c10d43055` |
| `pokemon_silver_en.bps` | Silver (Gin) Rev 1 `a11d5ddc26eb826086593f82370b15d16404d33e` | `ac833978427c90fbce1b09c9b0f35ca85547a16c` |
| `pokemon_silver_en_localized.bps` | Silver (Gin) Rev 1 `a11d5ddc26eb826086593f82370b15d16404d33e` | `1c3cf28fdd3e4f798f4eb6fb8288563cfcd99c74` |
| `pokemon_crystal_en.bps` | Crystal `95127b901bbce2407daf43cce9f45d4c27ef635d` | `62ba37e76d6590e3de3ded1070cd96aaaaf9c464` |
| `pokemon_crystal_en_localized.bps` | Crystal `95127b901bbce2407daf43cce9f45d4c27ef635d` | `2ec93dc23cd25013144e163434a0b55c089d8122` |

Start a new game: a save file from the Japanese game has names in Japanese letters, which the English font does not have.
All results are 1 MB (Red, Green, Blue) or 2 MB ROMs. `tools/pm/release.py` makes and checks the patches.
