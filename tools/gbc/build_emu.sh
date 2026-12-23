#!/bin/bash
# Build the scriptable headless Game Boy Color used to test the Zelda patches: SameBoy's
# core, its own open-source boot ROM and tools/gbc/shim.c. Needs clang, make, bison, g++.
# Usage: build_emu.sh OUTDIR    then: GBEMU=OUTDIR python3 ...  (see tools/gbc/gbemu.py)
set -e
OUT=$(realpath -m "${1:-build/gbemu}"); HERE=$(dirname "$(realpath "$0")")
mkdir -p "$OUT"; TMP=$(mktemp -d)
mkdir "$TMP/sb" "$TMP/rgbds"
curl -sL https://codeload.github.com/LIJI32/SameBoy/tar.gz/refs/tags/v1.0.2 | tar xz -C "$TMP/sb" --strip 1
curl -sL https://codeload.github.com/gbdev/rgbds/tar.gz/refs/tags/v0.9.4 | tar xz -C "$TMP/rgbds" --strip 1
(cd "$TMP/rgbds" && make -j"$(nproc)" rgbasm rgblink rgbgfx rgbfix)
cp "$TMP"/rgbds/{rgbasm,rgblink,rgbgfx,rgbfix} "$OUT/"
export PATH="$OUT:$PATH"
(cd "$TMP/sb" && make -j"$(nproc)" lib build/bin/BootROMs/cgb_boot.bin CONF=release)
cp "$TMP/sb/build/bin/BootROMs/cgb_boot.bin" "$OUT/"
cd "$TMP/sb" && clang -O3 -ffast-math -DNDEBUG -shared -fPIC -std=gnu11 -D_GNU_SOURCE -DGB_INTERNAL -D_USE_MATH_DEFINES -w -DGB_VERSION='"1.0.2"' -DGB_COPYRIGHT_YEAR='"2025"' \
  -I. "$HERE/shim.c" Core/*.c -lm -o "$OUT/libgbemu.so"
echo "built: $OUT"
