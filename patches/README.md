# Patches (BPS)

Apply with any BPS patcher (Floating IPS, beat, Rom Patcher JS) or `python3 tools/bps.py apply`.
Work-in-progress builds; see the commit log for what each contains.

| Patch | Apply to (SHA-1 with iNES header) | Result (SHA-1) |
|---|---|---|
| `ff1_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy (English, MMC5) `76aa4d30f87dea57a9ccdeadeb0d9b93160d8f61` |
| `ff2_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy II (English, MMC5) `0e76a60d64c8cdd76f9b68e2f01ec8723a9a94da` |
| `ff3_en.bps` | `Final Fantasy III (Japan).nes` `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` | Final Fantasy III (English, MMC5) `4a7f1ae4c89305cf161aa3d78fd4416548663f99` |
| `ff8_disc1_en.bps` | `Final Fantasy VIII (Japan) (Disc 1).bin` `4b34ca6e2c62c157d60ab7bf74caf32d19790087` | Final Fantasy VIII Disc 1 (English) `655184db187301cb38fef0fdd015b9ed25997863` |
| `ff8_disc2_en.bps` | `Final Fantasy VIII (Japan) (Disc 2).bin` `1bef175c6d8ac369a7aefdfca1d1e1889907b6ea` | Final Fantasy VIII Disc 2 (English) `83a4a59117182ff3d3ab8b2ad310f9b15e8fa4d6` |
| `ff8_disc3_en.bps` | `Final Fantasy VIII (Japan) (Disc 3).bin` `f91ca8ed852d8d095f3c3c0783262e1645a71773` | Final Fantasy VIII Disc 3 (English) `03db44791744bbb4fd304fca6bc028a91d16419e` |
| `ff8_disc4_en.bps` | `Final Fantasy VIII (Japan) (Disc 4).bin` `85d20f75c0b06942e67e92a00450d538b66f7d55` | Final Fantasy VIII Disc 4 (English) `c16475ed9fe1edc2a620c2e80e892e1cf9c8e04f` |

The results are MMC5 (mapper 5) ROMs: the FF I・II cartridge is split into two standalone
games, and FF III is moved to MMC5 for the room the English needs (1 MB). Use an emulator
with MMC5 support (Mesen, FCEUX, Nestopia, puNES...).

The FF VIII patches apply to the raw MODE2/2352 `.bin` of each Japanese disc (the image
grows by about 1,640 sectors). Copy the disc's `.cue` and point its `FILE` line at the patched
`.bin`. Large images: `python3 tools/bps.py apply-files SOURCE.bin PATCH.bps OUT.bin`.
Rebuild them from the script with
`python3 tools/ff8/build.py DISC.bin OUT.bin --patch patches/ff8_discN_en.bps`.
