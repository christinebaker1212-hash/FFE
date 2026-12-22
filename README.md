# FFE — Faithful English translations of Final Fantasy I, II and III (Famicom), VIII and IX (PlayStation)

A from-scratch English translation of the three Famicom Final Fantasy games,
done directly from the Japanese ROM text. It does not use any existing human
translation as a source.

ROM images are **not** included and must never be committed. The patches target:

| Game | File | SHA-1 (with iNES header) |
|---|---|---|
| Final Fantasy I・II (Japan) | `Final Fantasy I, II (Japan).nes` | `4b22c2c88fc71eacf270ea51ef218944bb4c536a` |
| Final Fantasy III (Japan) | `Final Fantasy III (Japan).nes` | `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` |

| Game | Disc image (raw MODE2/2352 `.bin`) | SHA-1 |
|---|---|---|
| Final Fantasy VIII (Japan) | `Final Fantasy VIII (Japan) (Disc 1).bin` | `4b34ca6e2c62c157d60ab7bf74caf32d19790087` |
| | `Final Fantasy VIII (Japan) (Disc 2).bin` | `1bef175c6d8ac369a7aefdfca1d1e1889907b6ea` |
| | `Final Fantasy VIII (Japan) (Disc 3).bin` | `f91ca8ed852d8d095f3c3c0783262e1645a71773` |
| | `Final Fantasy VIII (Japan) (Disc 4).bin` | `85d20f75c0b06942e67e92a00450d538b66f7d55` |
| Final Fantasy IX (Japan) | `Final Fantasy IX (Japan) (Disc 1).bin` | `a7300a940665e2da1398780a2a1e51c18ca39891` |
| | `Final Fantasy IX (Japan) (Disc 2).bin` | `b1683bb7359b343865ce560c7ba0475e293b8ff2` |
| | `Final Fantasy IX (Japan) (Disc 3).bin` | `fc7e0fa9b3de4213d4def61ddab2939c87f500b0` |
| | `Final Fantasy IX (Japan) (Disc 4).bin` | `637d2c7829a9d25c94316c06a9a086ac9e4937b0` |

Disc images are not included either and must never be committed.

## Translation rules (set by the project owner — binding)

1. **Absolute authenticity.** Translate what the Japanese says, in its tone and
   register. Do not soften, localize, modernize or "improve" the content.
2. **No censorship whatsoever.** Religious, violent, crude or sexual content
   and names stay as they are in the Japanese.
3. **Full-length names.** Enemy, item, magic, job and other name tables
   get expanded (code + ROM space) so each name is shown in full, as the
   Japanese player saw it. Do not abbreviate a name to fit an old byte budget.
4. **Identical experience.** Keep line breaks, pauses (‥‥), who-speaks
   markers and pacing as close to the original as the English allows. Every
   string in the game is translated: dialogue, menus, battle text, names,
   credits and the title/intro screens.

## Layout

- `tools/` — analysis and build tools (Python 3)
  - `dis6502.py` — 6502 disassembler; `tiles.py` — 2bpp tile viewer
  - `emu/` — patch + script to build a headless emulator (cynes) with 512KB
    MMC1 support, used to check text in-game
  - `ff3/` — FF III character table and script extractor
  - `ff8/` — FF VIII (PlayStation): ISO/IMG reader, LZS, TIM, MIPS disassembler,
    character table and field-text extractor
  - `ff9/` — FF IX (PlayStation): `build9.py` builds the English discs; extractors, encoder, fonts,
    pictures, movies, and `duck.py`/`duckd.py`, which drive DuckStation for tests
- `docs/` — technical notes on each game's text engine
- `script/` — extracted Japanese script and English translation, one file per
  table (JSON: `id`, `ja`, `en`)
