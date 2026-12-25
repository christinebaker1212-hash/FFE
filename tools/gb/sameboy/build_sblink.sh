#!/bin/sh
# two linked SameBoy consoles -> build/sblink (from build/ext/SameBoy, see docs/gb-lessons.md)
cd "$(dirname "$0")/../../.." || exit 1
gcc -O2 -w -D_GNU_SOURCE -DGB_INTERNAL -DGB_VERSION='"x"' -DGB_COPYRIGHT_YEAR='"x"' -DGB_DISABLE_DEBUGGER -DGB_DISABLE_CHEAT_SEARCH \
  -Ibuild/ext/SameBoy/Core tools/gb/sameboy/sblink.c $(ls build/ext/SameBoy/Core/*.c | grep -v 'cheat_search\|debugger\|disassembler\|symbol_hash\|expression') \
  -lm -o build/sblink
