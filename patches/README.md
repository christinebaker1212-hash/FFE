# Patches (BPS)

Apply with any BPS patcher (Floating IPS, beat, Rom Patcher JS) or `python3 tools/bps.py apply`.
Work-in-progress builds; see the commit log for what each contains.

| Patch | Apply to (SHA-1 with iNES header) | Result (SHA-1) |
|---|---|---|
| `ff1_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy (English, MMC5) `76aa4d30f87dea57a9ccdeadeb0d9b93160d8f61` |
| `ff2_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy II (English, MMC5) `0e76a60d64c8cdd76f9b68e2f01ec8723a9a94da` |
| `ff3_en.bps` | `Final Fantasy III (Japan).nes` `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` | Final Fantasy III (English, MMC5) `4a7f1ae4c89305cf161aa3d78fd4416548663f99` |
| `ff8_disc1_en.bps` | `Final Fantasy VIII (Japan) (Disc 1).bin` `4b34ca6e2c62c157d60ab7bf74caf32d19790087` | Final Fantasy VIII Disc 1 (English) `619c1c9357e0db258b0f7976e86540c729fde1e5` |
| `ff8_disc2_en.bps` | `Final Fantasy VIII (Japan) (Disc 2).bin` `1bef175c6d8ac369a7aefdfca1d1e1889907b6ea` | Final Fantasy VIII Disc 2 (English) `a358dbb1bded1ff5a7cdf08505de969dd33483a0` |
| `ff8_disc3_en.bps` | `Final Fantasy VIII (Japan) (Disc 3).bin` `f91ca8ed852d8d095f3c3c0783262e1645a71773` | Final Fantasy VIII Disc 3 (English) `311bc8afa810a0c09a8116612fd8df6f7c3febdf` |
| `ff8_disc4_en.bps` | `Final Fantasy VIII (Japan) (Disc 4).bin` `85d20f75c0b06942e67e92a00450d538b66f7d55` | Final Fantasy VIII Disc 4 (English) `3bc50e7bad760eb0ea9a7b4802de453196a19d0b` |

The results are MMC5 (mapper 5) ROMs: the FF I・II cartridge is split into two standalone
games, and FF III is moved to MMC5 for the room the English needs (1 MB). Use an emulator
with MMC5 support (Mesen, FCEUX, Nestopia, puNES...).

The FF VIII patches apply to the raw MODE2/2352 `.bin` of each Japanese disc (the image
grows by about 1,640 sectors). Copy the disc's `.cue` and point its `FILE` line at the patched
`.bin`. Large images: `python3 tools/bps.py apply-files SOURCE.bin PATCH.bps OUT.bin`.
Rebuild them from the script with
`python3 tools/ff8/build.py DISC.bin OUT.bin --patch patches/ff8_discN_en.bps`.
