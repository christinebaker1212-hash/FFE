# Kakuge Yarou - Fighting Game Creator (PlayStation, Japan): engine notes

Source disc: `Kakuge Yarou - Fighting Game Creator (Japan).bin` + `.cue`
(one MODE2/2352 track), SHA-1 of the .bin
`412a7d7058a8685d21fd76871d7ce93a1c71e539`. Only this original Japanese disc
is used. No existing English patch is used for anything.
In-game testing needs the Japanese BIOS `scph5500.bin`.

## Disc layout (ISO9660)

| File | LBA | Size | Contents |
|---|---|---|---|
| `SYSTEM.CNF` | 0x17 | 68 | `BOOT = cdrom:\SLPS_025.95;1` |
| `SLPS_025.95` | 0x18 | 372,736 | main executable (all the text) |
| `GAME.DAT` | 0x4A1E | 10,698,752 | 283 compressed files (graphics) |
| `D.DAT` | 0xF126 | 84,010,521 | not yet examined |
| `0.XA` `1.XA` `2.XA` | | 38,436,864 each | XA audio |

## Executable

- PS-X EXE, text loads at `0x80010000` (file offset + 0x800 = RAM − 0x80010000),
  size 0x5A800, entry `0x80056A60`.
- `$gp = 0x80069D80`, verified: it is set at `0x80056ADC` (`lui gp,0x8007 / addiu gp,-0x6280`).

## Text

All on-screen text is Shift-JIS, zero-terminated, inside the executable.
`tools/kakuge/extract.py` writes it to `script/kakuge/`:

| File | Strings | RAM range | Notes |
|---|---|---|---|
| `profiles.json` | 14 | 80010038–8001016C | 7 × (description, name), pointer table |
| `moves.json` | 407 | 80010178–80012270 | per character: 26-byte slots, then 10-byte slots (padded with spaces) |
| `voices.json` | 20 | 8001250C–8001265C | battle shouts (pointer table) |
| `memcard.json` | 61 | 80012BBC–80012E7C, 80013F2C–80014504 | memory card load/save |
| `editor.json` | 77 | 80013278–80013BAC | editor prompts and help lines |
| `story.json` | 46 | 80014AC4–800155A0 | built-in story mode dialogue |
| `system.json` | 43 | 80069EA0–8006A018 | short words read through `$gp` |

Total: 668 on-screen strings. Not translated, by design:
- debug console prints (end in `\n`): `動作が壊れたので補正`, `読込エラー`,
  `★キャラ削除`, `展開 op:…` (×2), `圧縮前 %d → 圧縮後 %d`;
- the kana cycling tables at 80015738–8001589C and 8006A054–8006A0D4
  (hiragana/katakana/small/dakuten variants of one key in name entry);
- the name-entry grids (see below).

Move order by character (the profile order): L-BISS, Battery Kudo, Okuda Kei,
Shigihara Ai, Shia Chen, Kai Mitnick, Yatsuzuki Tetsu.

### Space limits

- Move names: the slots are fixed-width arrays referenced by pointer (`w` refs),
  so a longer English name means a new table elsewhere and repointing.
- The `$gp` words at `0x80069EA0`–`0x8006A0DC` are loaded with `addiu rX,gp,imm`,
  so moved text has to stay within ±32 KB of `gp` (0x80061D80–0x80071D7F) or the
  loads must be rewritten as `lui/addiu`.
- Multi-line messages are built from separately-addressed pieces
  (e.g. `メモリーカード差込口１に` + `メモリーカードが見つかりません`);
  `%16s` is the 16-byte creator name, `%10s` a 10-byte name.
- Long help lines contain runs of full-width spaces (`　`) used as a line break by
  padding to the box width. The English needs a real break, so this goes with the
  wrap patch below.

### Renderer

- Text renderer at `0x8004767C`. Bytes `0x20`–`0x5F` draw from a built-in 8×12
  font at `0x80063298` (capitals only). Every other code goes through the BIOS
  kanji font (Shift-JIS). Readable English needs lowercase glyphs and a
  proportional-width hook in this routine.
- Help-box wrapping at `0x800479D0` copies two bytes at a time (one full-width
  character), so it must be patched for single-byte English.
- Name entry letter grids: `0x800158A8` (full-width A–Z, symbols, digits, 132 bytes)
  and `0x8001592C` (hiragana, 124 bytes); `0x800159A8` is a blank grid.
  English entry needs a lowercase grid in place of the kana.

## GAME.DAT

- 283 files; the file table at `0x80061D38` holds (sector, size) pairs.
- Custom compressor, decoder at `0x80047318`: a control byte with a 2-bit command
  plus a 6-bit count; the commands are zero run, literal, byte run and back-reference.
  The decoded files are standard TIM images.
- Japanese graphics to redraw: every editor and menu frame (file 5), battle icon
  sheet (`004_11`), logo (`006_00`), title cards 開幕 / 終劇 / 警告 / 完
  (files 144–147), continue screen (152), staff credits (283), and the signs and
  banners in stage backgrounds 016, 033 and 044.
