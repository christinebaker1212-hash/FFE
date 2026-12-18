# Patches (BPS)

Apply with any BPS patcher (Floating IPS, beat, Rom Patcher JS) or `python3 tools/bps.py apply`.
Work-in-progress builds; see the commit log for what each contains.

| Patch | Apply to (SHA-1 with iNES header) | Result (SHA-1) |
|---|---|---|
| `ff1_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy (English, MMC5) `76aa4d30f87dea57a9ccdeadeb0d9b93160d8f61` |
| `ff2_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy II (English, MMC5) `0e76a60d64c8cdd76f9b68e2f01ec8723a9a94da` |
| `ff3_en.bps` | `Final Fantasy III (Japan).nes` `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` | Final Fantasy III (English, MMC5) `4a7f1ae4c89305cf161aa3d78fd4416548663f99` |
| `ff8_disc1_en.bps` | `Final Fantasy VIII (Japan) (Disc 1).bin` `4b34ca6e2c62c157d60ab7bf74caf32d19790087` | Final Fantasy VIII Disc 1 (English) `0d61930a2e3fead90d96c3f139852a9aada2d91f` |
| `ff8_disc2_en.bps` | `Final Fantasy VIII (Japan) (Disc 2).bin` `1bef175c6d8ac369a7aefdfca1d1e1889907b6ea` | Final Fantasy VIII Disc 2 (English) `4bf4b309fc69feb59d260f44a71c7d54a4b184ad` |
| `ff8_disc3_en.bps` | `Final Fantasy VIII (Japan) (Disc 3).bin` `f91ca8ed852d8d095f3c3c0783262e1645a71773` | Final Fantasy VIII Disc 3 (English) `ec66a05de74383fdfcb0293e918a510c243e3db4` |
| `ff8_disc4_en.bps` | `Final Fantasy VIII (Japan) (Disc 4).bin` `85d20f75c0b06942e67e92a00450d538b66f7d55` | Final Fantasy VIII Disc 4 (English) `7a0aa21fe37fae3fd0d259951e4ceefa7bc32bae` |

The results are MMC5 (mapper 5) ROMs: the FF I・II cartridge is split into two standalone
games, and FF III is moved to MMC5 for the room the English needs (1 MB). Use an emulator
with MMC5 support (Mesen, FCEUX, Nestopia, puNES...).

The FF VIII patches apply to the raw MODE2/2352 `.bin` of each Japanese disc (the image
grows by about 1,640 sectors). Copy the disc's `.cue` and point its `FILE` line at the patched
`.bin`. Large images: `python3 tools/bps.py apply-files SOURCE.bin PATCH.bps OUT.bin`.
Rebuild them from the script with
`python3 tools/ff8/build.py DISC.bin OUT.bin --patch patches/ff8_discN_en.bps`.

### FF VIII: changes from the Japanese release (on request)

Besides the translation, the FF VIII patches add these conveniences and fixes (code in
`tools/ff8/features.py`, item data in `tools/ff8/kernel.py`):

- **Switch: Junction Exchange.** Pick a character with ○, then press □ on another one: their
  G.F., stocked magic, commands, abilities and junctions are exchanged. On the same side of the
  screen only the junctions move; across sides the two also change places, following the usual
  rules for who may join or leave the party. HP above the new maximum is lowered to it.
- **Magic > Battle: sort by type.** △ sorts the character's magic by type (attack, recovery,
  support, status, other: the order of the game's own magic list); empty slots go last.
- **Magic discard prompt in Laguna's dreams** names the dream character (Laguna, Kiros, Ward)
  shown on screen, not the party member whose data they use.
- **Invincibility items** (Hero Drug 英雄の薬, Crusade Drug 聖戦の薬 and their Beta versions)
  always work: their status hit value is 255, which the battle code applies without a roll
  (it was 200, and 150 for the Beta versions, rolled against the target).
