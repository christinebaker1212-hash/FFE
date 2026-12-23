# Patches (BPS)

Apply with any BPS patcher (Floating IPS, beat, Rom Patcher JS) or `python3 tools/bps.py apply`.
Work-in-progress builds; see the commit log for what each contains.

| Patch | Apply to (SHA-1 with iNES header) | Result (SHA-1) |
|---|---|---|
| `ff1_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy (English, MMC5) `76aa4d30f87dea57a9ccdeadeb0d9b93160d8f61` |
| `ff2_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy II (English, MMC5) `0e76a60d64c8cdd76f9b68e2f01ec8723a9a94da` |
| `ff3_en.bps` | `Final Fantasy III (Japan).nes` `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` | Final Fantasy III (English, MMC5) `4a7f1ae4c89305cf161aa3d78fd4416548663f99` |
| `zelda_ages_en.bps` | Zelda no Densetsu – Fushigi no Kinomi – Jikuu no Shou (Japan), `.gbc` `596aa066ccee9fae71643576f7526baa22d26d6d` | The Mysterious Fruit: Chapter of Time and Space (English) `ea8357ee363dc57458664a425ca818454bb5c9df` |
| `zelda_seasons_en.bps` | Zelda no Densetsu – Fushigi no Kinomi – Daichi no Shou (Japan), `.gbc` `08bf49d7e225c695f64d38131cb720decb84b663` | The Mysterious Fruit: Chapter of the Earth (English) `8e8bfebfd95c851858f3c30c4b882459f3507906` |

The Famicom results are MMC5 (mapper 5) ROMs: the FF I・II cartridge is split into two standalone
games, and FF III is moved to MMC5 for the room the English needs (1 MB). Use an emulator
with MMC5 support (Mesen, FCEUX, Nestopia, puNES...).

The Zelda results are 2 MB Game Boy Color images (MBC5). Patch both games: secret words and the link cable work
between the two English games. Secret words written down from the Japanese games cannot be typed in.
