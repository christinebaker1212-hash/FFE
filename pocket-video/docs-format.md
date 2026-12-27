# The .pkv format

All numbers are big endian. Everything is aligned to 512-byte sectors.

**Sector 0, header**

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | `PKV1` |
| 4, 6 | 2, 2 | width, height (multiples of 16, at most 76800 pixels) |
| 8 | 1 | scaler slot, an index into `video.json` |
| 9 | 1 | screen refreshes per frame |
| 12 | 4 | clocks per refresh, at 12.288 MHz |
| 16 | 4 | number of frames |
| 20 | 4 | number of index entries |
| 24 | 4 | first index sector |
| 28 | 4 | first packet sector |
| 32 | 4 | file length in sectors |
| 64 | | original file name (information only) |

**Index**: one 4-byte sector number per seek point, about one per second.

**Packets**, one per frame, each starting on a sector:

| Offset | Size | Field |
|---|---|---|
| 0 | 4 | `PKVF` |
| 4 | 4 | frame number |
| 8 | 2 | stereo samples in this packet |
| 10 | 2 | bit 0: this packet is a seek point |
| 12 | 4 | JPEG length |
| 16 | | 48 kHz 16-bit stereo PCM, then the JPEG, then zero padding |

The JPEG is baseline 4:2:0. The audio clock and pixel clock are the same clock, so a frame
lasts exactly `refreshes * clocks / 256` samples and the two never drift.
