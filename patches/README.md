# Patches (BPS)

Apply with any BPS patcher (Floating IPS, beat, Rom Patcher JS) or `python3 tools/bps.py apply`.
Work-in-progress builds; see the commit log for what each contains.

| Patch | Apply to (SHA-1 with iNES header) | Result (SHA-1) |
|---|---|---|
| `ff1_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy (English, MMC5) `76aa4d30f87dea57a9ccdeadeb0d9b93160d8f61` |
| `ff2_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy II (English, MMC5) `0e76a60d64c8cdd76f9b68e2f01ec8723a9a94da` |
| `ff3_en.bps` | `Final Fantasy III (Japan).nes` `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` | Final Fantasy III (English, MMC5) `4a7f1ae4c89305cf161aa3d78fd4416548663f99` |
| `dw_en.bps` | `DigimonWorld (Japan) (Rev 1).bin` (single-track MODE2/2352 image) `1d10389deee8c9849136623785c256071f2f9473` | Digimon World (English) `bdce6ddabaa86c624bdd9288222ee7ba621ca2e8` |

The results are MMC5 (mapper 5) ROMs: the FF I・II cartridge is split into two standalone
games, and FF III is moved to MMC5 for the room the English needs (1 MB). Use an emulator
with MMC5 support (Mesen, FCEUX, Nestopia, puNES...).

Digimon World (PlayStation): apply `dw_en.bps` to the .bin of the Japanese Rev 1 disc
(cue SHA-1 `4f0b12bfd10e1539c8912aac66c184e6132103b8`), then point the cue's FILE line at the
patched .bin. The image keeps its Mode 2 Form 2 movie and audio sectors, so keep it as
.bin/.cue (not .iso). Tested in Beetle PSX (Mednafen) with a real BIOS.

A raising and evolution guide for players is in `docs/dw-player-guide.md`.
