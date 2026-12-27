# Pocket Video

A video player for the Analogue Pocket (openFPGA).

**Status: works in simulation, not yet run on a Pocket.** There is no bitstream yet; see
"Building the core". This folder is independent of the translation project around it.

## How it works

The Pocket cannot decode `.mp4` and similar files itself: a core gets a mid-size FPGA with no
processor and no video decoder chip. So playback has two halves:

1. `convert/pkvconv.py` runs on a computer and turns anything ffmpeg can read (.mp4, .mkv,
   .avi, .mov, .webm, .wmv, .mpg, ...) into a `.pkv` file.
2. The core streams the `.pkv` from the SD card and decodes it in hardware.

## Converting

Needs Python 3 and [ffmpeg](https://ffmpeg.org).

```bash
python3 convert/pkvconv.py movie.mp4
```

A folder works too, and `-o` chooses where the results go. Put them on the SD card in
`Assets/pocketvideo/common/`. Options: `--video-kbps` (default 3000), `--audio N` for another
audio track, `--high-fps` to keep 50/60 fps, `--start` and `--duration` for a clip.

- About 2 GB per hour. Files over 4 GB need an exFAT card.
- The picture is 368x208 for 16:9 and 320x240 for 4:3, scaled up by the Pocket. It is limited
  by the FPGA's internal memory; using the external RAM instead would allow more.
- Subtitles are not supported yet.

## Buttons

| | |
|---|---|
| A or Start | play / pause |
| Left / Right | 10 seconds |
| Down / Up | 1 minute |
| L / R | 5 minutes |
| B | show position |

A dark red screen means the file is not a valid `.pkv`.

## Building the core

Needs Quartus Prime Lite and Analogue's core template (neither is included here).

1. Copy the template, add `rtl/pkv_*.sv` and `rtl/pocket_video.sdc`.
2. Connect the player as described in `rtl/core_top_wiring.sv`.
3. Compile, then make the SD card zip:

```bash
python3 package.py path/to/ap_core.rbf
```

Estimated use (Yosys, not Quartus): about 5,000 look-up tables and roughly 250 of 308 memory blocks.

## Testing

Needs Verilator, ffmpeg and numpy.

```bash
sim/build.sh
```

```bash
python3 sim/test.py
```

The tests convert generated videos in many formats, play them on the simulated core and
compare the screen and sound with an independent decode. The simulated Pocket follows
Analogue's published documentation. **Real SD card speed, the SRAM timing on the board and
Quartus timing closure are the things simulation cannot confirm.**

## Files

- `rtl/pkv_player.sv` control, buttons; `pkv_stream.sv` SD streaming; `pkv_jpeg.sv` decoder;
  `pkv_output.sv` video and audio out; `pkv_bridge.sv` Pocket commands; `pkv_mem.sv` memories
- `docs-format.md` file format
- `dist/` files for the SD card
