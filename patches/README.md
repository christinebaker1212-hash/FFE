# Patches (BPS)

Apply with any BPS patcher (Floating IPS, beat, Rom Patcher JS) or `python3 tools/bps.py apply`.
Work-in-progress builds; see the commit log for what each contains.

| Patch | Apply to (SHA-1 with iNES header) | Result (SHA-1) |
|---|---|---|
| `ff1_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy (English, MMC5) `76aa4d30f87dea57a9ccdeadeb0d9b93160d8f61` |
| `ff2_en.bps` | `Final Fantasy I, II (Japan).nes` `4b22c2c88fc71eacf270ea51ef218944bb4c536a` | Final Fantasy II (English, MMC5) `0e76a60d64c8cdd76f9b68e2f01ec8723a9a94da` |
| `ff3_en.bps` | `Final Fantasy III (Japan).nes` `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` | Final Fantasy III (English, MMC5) `4a7f1ae4c89305cf161aa3d78fd4416548663f99` |
| `ff8_disc1_en.bps` | `Final Fantasy VIII (Japan) (Disc 1).bin` `4b34ca6e2c62c157d60ab7bf74caf32d19790087` | Final Fantasy VIII Disc 1 (English) `83184a4c9b6375fafeb180b286d3ef6b803a41fb` |
| `ff8_disc2_en.bps` | `Final Fantasy VIII (Japan) (Disc 2).bin` `1bef175c6d8ac369a7aefdfca1d1e1889907b6ea` | Final Fantasy VIII Disc 2 (English) `b7b18c24b0b09aa0b2f9f0bda810a1bc0eb7edda` |
| `ff8_disc3_en.bps` | `Final Fantasy VIII (Japan) (Disc 3).bin` `f91ca8ed852d8d095f3c3c0783262e1645a71773` | Final Fantasy VIII Disc 3 (English) `fad2a993b432f79ccd869c31b5364b582eb53bdb` |
| `ff8_disc4_en.bps` | `Final Fantasy VIII (Japan) (Disc 4).bin` `85d20f75c0b06942e67e92a00450d538b66f7d55` | Final Fantasy VIII Disc 4 (English) `560767eef8085be5b446cbf8e37ffc7d423effd4` |
| `ff9_disc1_en.bps` | `Final Fantasy IX (Japan) (Disc 1).bin` `a7300a940665e2da1398780a2a1e51c18ca39891` | Final Fantasy IX Disc 1 (English) `957aed44fd075dde626efceca3a59ee7cbd342a7` |
| `ff9_disc2_en.bps` | `Final Fantasy IX (Japan) (Disc 2).bin` `b1683bb7359b343865ce560c7ba0475e293b8ff2` | Final Fantasy IX Disc 2 (English) `62eca820ec40c0ddc4c578f163097fdfd33ed245` |
| `ff9_disc3_en.bps` | `Final Fantasy IX (Japan) (Disc 3).bin` `fc7e0fa9b3de4213d4def61ddab2939c87f500b0` | Final Fantasy IX Disc 3 (English) `86700a18a30d7138e295e89fe533d8f1f2230879` |
| `ff9_disc4_en.bps` | `Final Fantasy IX (Japan) (Disc 4).bin` `637d2c7829a9d25c94316c06a9a086ac9e4937b0` | Final Fantasy IX Disc 4 (English) `23975aa232b4b6b1dae065751328dbe7b0be0d59` |

The results are MMC5 (mapper 5) ROMs: the FF I・II cartridge is split into two standalone
games, and FF III is moved to MMC5 for the room the English needs (1 MB). Use an emulator
with MMC5 support (Mesen, FCEUX, Nestopia, puNES...).

The FF VIII patches apply to the raw MODE2/2352 `.bin` of each Japanese disc (the image
grows by about 1,640 sectors). Copy the disc's `.cue` and point its `FILE` line at the patched
`.bin`. Large images: `python3 tools/bps.py apply-files SOURCE.bin PATCH.bps OUT.bin`.
Rebuild them from the script with
`python3 tools/ff8/build.py DISC.bin OUT.bin --patch patches/ff8_discN_en.bps`.

The FF IX patches work the same way (raw `.bin` of each Japanese disc, 454 to 627 sectors longer). Rebuild with
`python3 tools/ff9/build9.py OUTDIR DISC.bin`. They change text, font, pictures and two short movie passages, not the game.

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
