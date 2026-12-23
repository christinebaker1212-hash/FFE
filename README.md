# FFE — Faithful English translations of Final Fantasy I, II and III (Famicom)

A from-scratch English translation of the three Famicom Final Fantasy games,
done directly from the Japanese ROM text. It does not use any existing human
translation as a source.

ROM images are **not** included and must never be committed. The patches target:

| Game | File | SHA-1 (with iNES header) |
|---|---|---|
| Final Fantasy I・II (Japan) | `Final Fantasy I, II (Japan).nes` | `4b22c2c88fc71eacf270ea51ef218944bb4c536a` |
| Final Fantasy III (Japan) | `Final Fantasy III (Japan).nes` | `c4443fc24625e3c2bb859525eb44b6b3a80e7c35` |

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
- `docs/` — technical notes on each game's text engine
- `script/` — extracted Japanese script and English translation, one file per
  table (JSON: `id`, `ja`, `en`)

## RPG Maker 4 (PlayStation)

The repository also holds an English translation of RPGツクール4 (RPG Tkool 4, Enterbrain 2000), made the same way and
under the same rules: directly from the Japanese on the discs, without looking at any existing translation.

| Disc image (Japan) | SHA-1 |
|---|---|
| `RPG Tkool 4 (Japan) (Disc 1).bin` | `56223104e92b6251f0e2f470bf22cbb8ba649481` |
| `RPG Tkool 4 (Japan) (Disc 2) (Character Tkool).bin` | `499ac1c2fdac7522fe5e88bd8da258fe4a312e9b` |

- `patches/rt4_disc1_en.bps`, `patches/rt4_disc2_en.bps` — the patches, see `patches/README.md`
- `script/rt4/` — text; `tools/rt4/` — extraction, engine, build and checks
- `docs/rt4-text-engine.md`, `docs/glossary-rt4.md` — technical notes, names and translation notes

**Credits.** The original game is by Enterbrain, argent and SPLINE; its staff roll is translated in full and nothing was added to
it. The English translation, engine changes and tools were made for this repository with Claude Code, for the owner of the
repository. These credits stand here only; the game itself carries none.
