# Patches (BPS)

Apply with any BPS patcher (Floating IPS, beat, Rom Patcher JS) or `python3 tools/bps.py apply`.
Work-in-progress builds; see the commit log for what each contains.

| Patch | Apply to (SHA-1 with iNES header) | Result (SHA-1) |
|---|---|---|
| `ff1_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy (English, MMC5) `76aa4d30f87dea57a9ccdeadeb0d9b93160d8f61` |
| `ff2_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy II (English, MMC5) `0e76a60d64c8cdd76f9b68e2f01ec8723a9a94da` |
| `ff3_en.bps` | `Final Fantasy III (Japan).nes` `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` | Final Fantasy III (English, MMC5) `4a7f1ae4c89305cf161aa3d78fd4416548663f99` |
| `puyobox_en.bps` | `Puyo Puyo Box (Japan).bin` (raw MODE2/2352) `ca01a98ccc5ca796df082782a6dd1adee856c064` | Puyo Puyo Box (English) `f7e44636549fde439e918218d3d392a096a7fc5e` |

The Famicom results are MMC5 (mapper 5) ROMs: the FF I・II cartridge is split into two standalone
games, and FF III is moved to MMC5 for the room the English needs (1 MB). Use an emulator
with MMC5 support (Mesen, FCEUX, Nestopia, puNES...).

The Puyo Puyo Box patch applies to the raw `.bin` of the Japanese disc; the image keeps its size. Name the result
`Puyo Puyo Box (English).bin` and use a `.cue` of the same name:

```
FILE "Puyo Puyo Box (English).bin" BINARY
  TRACK 01 MODE2/2352
    INDEX 01 00:00:00
```

It changes text, lettering in pictures and the code that draws letters, not the game. Tested in DuckStation. The part that
runs on a PocketStation is translated but could not be run, since DuckStation does not emulate that device. Rebuild with
`python3 tools/puyobox/build.py`, check with `python3 tools/puyobox/verify.py` (see `docs/puyobox-text-engine.md`).
