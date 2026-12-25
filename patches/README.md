# Patches (BPS)

Apply with any BPS patcher (Floating IPS, beat, Rom Patcher JS) or `python3 tools/bps.py apply`.
Work-in-progress builds; see the commit log for what each contains.

| Patch | Apply to (SHA-1 with iNES header) | Result (SHA-1) |
|---|---|---|
| `ff1_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy (English, MMC5) `76aa4d30f87dea57a9ccdeadeb0d9b93160d8f61` |
| `ff2_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy II (English, MMC5) `0e76a60d64c8cdd76f9b68e2f01ec8723a9a94da` |
| `ff3_en.bps` | `Final Fantasy III (Japan).nes` `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` | Final Fantasy III (English, MMC5) `4a7f1ae4c89305cf161aa3d78fd4416548663f99` |
| `kakuge_en.bps` | `Kakuge Yarou - Fighting Game Creator (Japan).bin` `412a7d7058a8685d21fd76871d7ce93a1c71e539` | Kakuge Yarou - Fighting Game Creator (English) `b2114af73bb4476177c07fdd87375941f72fe64c` |

The results are MMC5 (mapper 5) ROMs: the FF I・II cartridge is split into two standalone
games, and FF III is moved to MMC5 for the room the English needs (1 MB). Use an emulator
with MMC5 support (Mesen, FCEUX, Nestopia, puNES...).

`kakuge_en.bps` patches the .bin of the original Japanese PlayStation disc (one
MODE2/2352 track); the .cue is unchanged. It can also be rebuilt from source with
`python3 tools/kakuge/build.py ORIGINAL.bin OUTPUT.bin`. In-game play needs a
Japanese BIOS (SCPH-5500). Besides the translation it adds a Turbo option, a training mode,
direct text entry and more move slots for created characters (see
`docs/kakuge-engine-notes.md`). Save data of the original game still loads.
