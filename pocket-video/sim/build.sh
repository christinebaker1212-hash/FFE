#!/bin/sh
# Builds the simulator into sim/build (needs verilator and a C++ compiler).
cd "$(dirname "$0")" && verilator --cc --exe --build -j 4 -O3 -CFLAGS -O2 --x-assign unique \
  -Wall -Wno-WIDTH -Wno-UNUSED -Wno-DECLFILENAME -Wno-GENUNNAMED -Wno-VARHIDDEN -Wno-PINCONNECTEMPTY \
  -Wno-BLKSEQ -Wno-INITIALDLY -Wno-IMPORTSTAR -Wno-BLKANDNBLK \
  --Mdir build --top-module pkv_player ../rtl/pkv_*.sv tb.cpp
