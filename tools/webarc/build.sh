#!/bin/sh
# SPDX-License-Identifier: GPL-2.0-or-later
#
# Builds web/arc.wasm, the archive reader of the game-card page
# (web/cards.html), with Emscripten: tools/webarc/build.sh
#
# Sources, all in this folder:
#   arc.c         the page's calls (this project's, GPL-2.0-or-later)
#   dmc_unrar.c   dmc_unrar 1.8.0 by Sven Hesse, GPL-2.0-or-later, unchanged:
#                 https://github.com/DrMcCoy/dmc_unrar (sha256 317b1f81...)
#   lzma/         the 7z and LZMA decoders of the LZMA SDK by Igor Pavlov,
#                 public domain, unchanged: the C/ folder of
#                 https://github.com/ip7z/7zip at tag 26.06
# The module is standalone WebAssembly. Its only imports are four calls
# Emscripten's C library keeps (a notice when its memory grows and three
# WASI file calls behind assert's message), for which web/card.js gives it
# stubs: it has no access to anything but its own memory. web/arc.wasm in
# the repository was built with Emscripten 7.0.2.
set -eu
cd "$(dirname "$0")"

exports=_malloc,_free,_arc_open,_arc_close,_arc_kind,_arc_error,_arc_count,_arc_name,_arc_is_dir,_arc_size,_arc_time,_arc_extract,_lzma_raw

emcc -O2 -std=gnu11 -w \
	-DDMC_UNRAR_DISABLE_STDIO=1 -DZ7_PPMD_SUPPORT -DZ7_EXTRACT_ONLY -DZ7_ST \
	arc.c dmc_unrar.c \
	lzma/7zAlloc.c lzma/7zArcIn.c lzma/7zBuf.c lzma/7zCrc.c lzma/7zCrcOpt.c lzma/7zDec.c lzma/7zStream.c \
	lzma/Bcj2.c lzma/Bra.c lzma/Bra86.c lzma/BraIA64.c lzma/CpuArch.c lzma/Delta.c \
	lzma/Lzma2Dec.c lzma/LzmaDec.c lzma/Ppmd7.c lzma/Ppmd7Dec.c \
	--no-entry -sSTANDALONE_WASM=1 -sALLOW_MEMORY_GROWTH=1 \
	-sINITIAL_MEMORY=16777216 -sMAXIMUM_MEMORY=2147483648 -sSTACK_SIZE=1048576 \
	-sEXPORTED_FUNCTIONS="$exports" \
	-o ../../web/arc.wasm
ls -l ../../web/arc.wasm
