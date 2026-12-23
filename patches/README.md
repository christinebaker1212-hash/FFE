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

## RPG Maker 4 (PlayStation, two discs)

| Patch | Apply to (SHA-1 of the .bin) | Result (SHA-1 of the .bin) |
|---|---|---|
| `rt4_disc1_en.bps` | `RPG Tkool 4 (Japan) (Disc 1).bin` `56223104e92b6251f0e2f470bf22cbb8ba649481` | RPG Maker 4 (English), disc 1 `c1fa610c9789c89c7057b9ba1c2c3eaf7cfb393b` |
| `rt4_disc2_en.bps` | `RPG Tkool 4 (Japan) (Disc 2) (Character Tkool).bin` `499ac1c2fdac7522fe5e88bd8da258fe4a312e9b` | RPG Maker 4 (English), disc 2, Character Maker `00faaacc29c0a0a88e2e63da59cd2e8b58c047ee` |

The patches are for the `.bin` files (single track, MODE2/2352). Apply with a BPS patcher or
`python3 tools/rt4/bpsbig.py apply SOURCE.bin PATCH.bps OUT.bin`. The `.cue` has to have the same name as its `.bin`:

```
FILE "RPG Maker 4 (English) (Disc 1).bin" BINARY
  TRACK 01 MODE2/2352
    INDEX 01 00:00:00
```

Start from a memory card or a fresh boot: save states of the Japanese disc hold the old program and must not be used.
