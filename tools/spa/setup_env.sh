#!/bin/bash
# Sonic Pocket Adventure (GBC port): set a fresh work session up. Nothing here is game content; it
# fetches / builds the references and test tools into build/ (git-ignored).
#
#   tools/spa/setup_env.sh [ROM.zip|ROM.ngc] [BIOS.rom] [SonicPocketAdventure_disasm_tools.7z]
#
# Needs (the owner's files, never committed): the cartridge dump (roms/spa.ngc, SHA-1
# 5a881d8124d902b4a98d76362ad62566a86f0aba), for the decompiled C the NGPC BIOS (roms/ngpcbios.rom,
# CRC32 6EEB6F40), and Valley Bell's disassembly archive (build/ref/spa).
# Steps (each skipped when its result is there):
#   1. the ROM / BIOS / disassembly archive into place (7z: apt-get install p7zip-full)
#   2. SameBoy's libretro core with tools/gb/sameboy/sameboy-ffe.patch (the VRAM/OAM checker) and the
#      runner build/sbsh3 (RGBDS v0.9.1 for SameBoy's boot ROMs; apt: retroarch-dev libpng-dev bison)
#   3. spa-decomp (github.com/cheviman/spa-decomp, with submodules) in build/ref/spa-decomp
#   4. AS 1.42 Bld 110 (the nearest to the Bld 109 the disassembly's patch was written for) with the
#      disassembly's as_TLCS-900_no-0ofs-optimization.diff; its listing of the disassembly
#      (build/ref/spa-decomp/build/asm/Main.lst: byte-identical addresses, the layout the decomp's
#      tools read); then the decomp's listing_map.py and decompile_program.py (about 15 minutes) ->
#      build/ref/spa-decomp/build/decompiled/
set -e
ROOT=$(cd "$(dirname "$0")/../.." && pwd)
cd "$ROOT"
mkdir -p roms build/ref build/ext

if [ -n "$1" ] && [ ! -f roms/spa.ngc ]; then
	case "$1" in
	*.zip) T=$(mktemp -d); unzip -o -q "$1" -d "$T"; cp "$T"/*.ngc roms/spa.ngc; rm -rf "$T";;
	*) cp "$1" roms/spa.ngc;;
	esac
fi
[ -n "$2" ] && [ ! -f roms/ngpcbios.rom ] && cp "$2" roms/ngpcbios.rom
[ -f roms/spa.ngc ] && echo "5a881d8124d902b4a98d76362ad62566a86f0aba  roms/spa.ngc" | sha1sum -c -
if [ -n "$3" ] && [ ! -d build/ref/spa/disassembly ]; then
	which 7z >/dev/null || (apt-get update -q && apt-get install -y -q p7zip-full)
	mkdir -p build/ref/spa && 7z x -y -obuild/ref/spa "$3" >/dev/null
fi

if [ ! -f build/sameboy_libretro.so ]; then
	[ -f /usr/include/libretro-common/libretro.h ] || (apt-get update -q; apt-get install -y -q retroarch-dev libpng-dev bison)
	cd build/ext
	[ -d rgbds ] || git clone -q --branch v0.9.1 --depth 1 https://github.com/gbdev/rgbds
	(cd rgbds && make -j8 rgbasm rgblink rgbfix rgbgfx >/dev/null 2>&1)
	[ -d SameBoy ] || (git clone -q https://github.com/LIJI32/SameBoy && cd SameBoy && git checkout -q ea667ad \
		&& git apply "$ROOT/tools/gb/sameboy/sameboy-ffe.patch")
	mkdir -p bin
	if ! which hexdump >/dev/null; then
		printf '%s\n' '#!/usr/bin/env python3' 'import sys' \
			'sys.stdout.write("".join("0x%02x, " % b for b in open(sys.argv[-1], "rb").read()))' > bin/hexdump
		chmod +x bin/hexdump
	fi
	(cd SameBoy && PATH="$ROOT/build/ext/bin:$ROOT/build/ext/rgbds:$PATH" && make -j8 bootroms >/dev/null 2>&1 \
		&& make -j8 libretro >/dev/null 2>&1)
	cd "$ROOT"
	cp build/ext/SameBoy/build/bin/sameboy_libretro.so build/
fi
[ -f build/sbsh3 ] || gcc -O2 -I/usr/include/libretro-common tools/gb/sameboy/sbsh3.c -ldl -o build/sbsh3

[ -d build/ref/spa-decomp ] || git clone -q --recursive https://github.com/cheviman/spa-decomp build/ref/spa-decomp
if [ -d build/ref/spa/disassembly ] && [ ! -f build/ref/spa-decomp/build/asm/Main.lst ]; then
	cd build/ext
	[ -d asl-releases ] || git clone -q https://github.com/Macroassembler-AS/asl-releases
	if [ ! -x asl110/asl ]; then
		(cd asl-releases && git fetch -q origin upstream && git worktree add -f -q ../asl110 04f1284)
		(cd asl110 && patch -p1 -i "$ROOT/build/ref/spa/as_tlcs900/as_TLCS-900_no-0ofs-optimization.diff" >/dev/null \
			&& cp Makefile.def-samples/Makefile.def-k8-unknown-linux Makefile.def \
			&& sed -i 's/-march=[a-z0-9]*//' Makefile.def && make -j8 >/dev/null 2>&1)
	fi
	cd "$ROOT/build/ref/spa-decomp"
	mkdir -p build rom && rm -rf build/asm && cp -r ../spa/disassembly build/asm
	cp "$ROOT/roms/spa.ngc" rom/ && { [ -f "$ROOT/roms/ngpcbios.rom" ] && cp "$ROOT/roms/ngpcbios.rom" rom/ || true; }
	(cd build/asm && AS_MSGPATH="$ROOT/build/ext/asl110" USEANSI=n "$ROOT/build/ext/asl110/asl" -i . -xx -c -A -L \
		-E error.log Main.asm >/dev/null)
	python3 tools/listing_map.py >/dev/null
	cd "$ROOT"
fi
if [ -f build/ref/spa-decomp/build/asm/Main.lst ] && [ ! -d build/ref/spa-decomp/build/decompiled ]; then
	(cd build/ref/spa-decomp && python3 tools/decompile_program.py --out build/decompiled > build/decomp.log 2>&1)
fi
echo "ready: python3 tools/spa/build.py"
