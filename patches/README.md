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

| Patch | Apply to (SHA-1) | Result (SHA-1) |
|---|---|---|
| `ladx_en.bps` | `Zelda no Densetsu - Yume o Miru Shima DX (Japan) (Rev 2) (SGB Enhanced) (GB Compatible).gbc` `5fdffae3caef63a9fb295bcbd38f923190254e01` | The Legend of Zelda: Dreaming Island DX (English, 2 MB) `3a16e8118bdbddb907459f39821d1a320589a18b` |
| `ladx_ex_en.bps` | the same Japanese ROM `5fdffae3caef63a9fb295bcbd38f923190254e01` | The Legend of Zelda: Dreaming Island EX (English, Game Boy Color only, 2 MB) `a87cc9448fd31ad991921d1d79ca7d5559af3a8b` |
| `oracle_ages_koholint.bps` | this project's English Oracle of Ages `b45574733c79003705b3b70efd773921a58a850d` | the same with Pegasus Boots and Magic Rod from an island secret `c2215757afbe21855491349e6aa277a60ddb9b05` |
| `oracle_seasons_koholint.bps` | this project's English Oracle of Seasons `8862efcc3656def279e8a710698d8e79248b4cbb` | the same with Pegasus Boots and Magic Rod from an island secret `239ef43f9e08f1209e1d96de61ddc0762347252e` |

`ladx_ex_en.bps` holds scenery of the two Oracle games, so it needs no other ROM. The two Oracle patches are optional: the
unpatched games take the rings of an island secret too, only not the equipment.
