// SPDX-License-Identifier: GPL-2.0-or-later
//
// The archive reader of the game-card page (web/cards.html), built to
// WebAssembly by build.sh as web/arc.wasm. It reads what N-Gage games are
// passed around in besides zip: RAR (dmc_unrar.c: versions 1.5 to 5, solid
// archives too) and 7z (the LZMA SDK's decoder in lzma/), and it decodes the
// raw LZMA blocks of an Aaru dump. The page copies a whole archive into this
// module's memory, asks for the list of files and takes them out one at a
// time, in order. Nothing here reads or writes anything but that memory.

#include <stdint.h>
#include <stddef.h>
#include <stdlib.h>
#include <string.h>

#define DMC_UNRAR_HEADER_FILE_ONLY
#include "dmc_unrar.c"

#include "lzma/7z.h"
#include "lzma/7zAlloc.h"
#include "lzma/7zCrc.h"
#include "lzma/LzmaDec.h"

#define EXPORT __attribute__((used, visibility("default")))

enum { KIND_NONE = 0, KIND_RAR = 1, KIND_7Z = 2 };
// what a failed call was: the archive is damaged, or it is made in a way
// this does not read (encrypted, split in volumes, an unknown method)
enum { ARC_OK = 0, ARC_DAMAGED = 1, ARC_UNSUPPORTED = 2, ARC_NOT_ARCHIVE = 3, ARC_MEMORY = 4 };

static int g_kind = KIND_NONE;
static char g_error[160];
static char *g_name;
static size_t g_name_cap;

static int fail(int code, const char *what) {
	strncpy(g_error, what, sizeof g_error - 1);
	g_error[sizeof g_error - 1] = 0;
	return code;
}

static char *name_room(size_t n) {
	if (n > g_name_cap) {
		char *p = (char *)realloc(g_name, n);
		if (!p) return NULL;
		g_name = p;
		g_name_cap = n;
	}
	return g_name;
}

// ---------------------------------------------------------------- RAR

static dmc_unrar_archive g_rar;

static int rar_code(dmc_unrar_return r) {
	switch (r) {
	case DMC_UNRAR_OK:
		return ARC_OK;
	case DMC_UNRAR_NO_ALLOC:
	case DMC_UNRAR_ALLOC_FAIL:
		return fail(ARC_MEMORY, dmc_unrar_strerror(r));
	case DMC_UNRAR_ARCHIVE_UNSUPPORTED_ANCIENT:
	case DMC_UNRAR_ARCHIVE_UNSUPPORTED_VOLUMES:
	case DMC_UNRAR_ARCHIVE_UNSUPPORTED_ENCRYPTED:
	case DMC_UNRAR_FILE_UNSUPPORTED_VERSION:
	case DMC_UNRAR_FILE_UNSUPPORTED_METHOD:
	case DMC_UNRAR_FILE_UNSUPPORTED_ENCRYPTED:
	case DMC_UNRAR_FILE_UNSUPPORTED_SPLIT:
	case DMC_UNRAR_FILE_UNSUPPORTED_LINK:
	case DMC_UNRAR_FILE_UNSUPPORTED_LARGE:
	case DMC_UNRAR_FILTERS_UNKNOWN:
		return fail(ARC_UNSUPPORTED, dmc_unrar_strerror(r));
	default:
		return fail(ARC_DAMAGED, dmc_unrar_strerror(r));
	}
}

// ---------------------------------------------------------------- 7z

typedef struct {
	ISeekInStream vt;
	const Byte *data;
	size_t size, pos;
} MemIn;

static SRes MemIn_Read(ISeekInStreamPtr pp, void *buf, size_t *size) {
	MemIn *p = Z7_CONTAINER_FROM_VTBL(pp, MemIn, vt);
	size_t n = p->size - p->pos;
	if (n > *size) n = *size;
	memcpy(buf, p->data + p->pos, n);
	p->pos += n;
	*size = n;
	return SZ_OK;
}

static SRes MemIn_Seek(ISeekInStreamPtr pp, Int64 *pos, ESzSeek origin) {
	MemIn *p = Z7_CONTAINER_FROM_VTBL(pp, MemIn, vt);
	Int64 n = *pos + (origin == SZ_SEEK_SET ? 0 : origin == SZ_SEEK_CUR ? (Int64)p->pos : (Int64)p->size);
	if (n < 0 || (UInt64)n > p->size) return SZ_ERROR_READ;
	p->pos = (size_t)n;
	*pos = n;
	return SZ_OK;
}

#define LOOK_SIZE ((size_t)1 << 18)
static const ISzAlloc g_alloc = { SzAlloc, SzFree };
static MemIn g_in;
static CLookToRead2 g_look;
static CSzArEx g_db;
static int g_db_open;
static Byte *g_out;             // the solid block the last file came from
static size_t g_out_size;
static UInt32 g_block;

static int sz_code(SRes r) {
	switch (r) {
	case SZ_OK: return ARC_OK;
	case SZ_ERROR_MEM: return fail(ARC_MEMORY, "out of memory");
	case SZ_ERROR_UNSUPPORTED: return fail(ARC_UNSUPPORTED, "a method this does not read, or an encrypted archive");
	case SZ_ERROR_CRC: return fail(ARC_DAMAGED, "a checksum does not match");
	default: return fail(ARC_DAMAGED, "the archive's data is not in order");
	}
}

// UTF-16 (n units, no terminator) to UTF-8 in g_name; unpaired surrogates become U+FFFD
static char *utf8_from_utf16(const UInt16 *s, size_t n) {
	char *out = name_room(n * 3 + 1), *q = out;
	if (!out) return NULL;
	for (size_t i = 0; i < n; i++) {
		uint32_t c = s[i];
		if (c >= 0xD800 && c < 0xDC00 && i + 1 < n && s[i + 1] >= 0xDC00 && s[i + 1] < 0xE000)
			c = 0x10000 + ((c - 0xD800) << 10) + (s[++i] - 0xDC00);
		else if (c >= 0xD800 && c < 0xE000)
			c = 0xFFFD;
		if (c < 0x80) *q++ = (char)c;
		else if (c < 0x800) { *q++ = (char)(0xC0 | (c >> 6)); *q++ = (char)(0x80 | (c & 0x3F)); }
		else if (c < 0x10000) { *q++ = (char)(0xE0 | (c >> 12)); *q++ = (char)(0x80 | ((c >> 6) & 0x3F)); *q++ = (char)(0x80 | (c & 0x3F)); }
		else { *q++ = (char)(0xF0 | (c >> 18)); *q++ = (char)(0x80 | ((c >> 12) & 0x3F)); *q++ = (char)(0x80 | ((c >> 6) & 0x3F)); *q++ = (char)(0x80 | (c & 0x3F)); }
	}
	*q = 0;
	return out;
}

// ---------------------------------------------------------------- the page's calls

EXPORT void arc_close(void) {
	if (g_kind == KIND_RAR) dmc_unrar_archive_close(&g_rar);
	if (g_db_open) {
		ISzAlloc_Free(&g_alloc, g_out);
		g_out = NULL;
		SzArEx_Free(&g_db, &g_alloc);
		ISzAlloc_Free(&g_alloc, g_look.buf);
		g_look.buf = NULL;
		g_db_open = 0;
	}
	g_kind = KIND_NONE;
}

// Opens the archive in data[0, size), which must stay where it is until
// arc_close(). Returns 0, or why not (arc_error() has the words).
EXPORT int arc_open(const uint8_t *data, size_t size) {
	static const uint8_t SEVEN[6] = { '7', 'z', 0xBC, 0xAF, 0x27, 0x1C };
	arc_close();
	g_error[0] = 0;
	if (size >= 6 && !memcmp(data, SEVEN, 6)) {
		g_in.vt.Read = MemIn_Read;
		g_in.vt.Seek = MemIn_Seek;
		g_in.data = data;
		g_in.size = size;
		g_in.pos = 0;
		LookToRead2_CreateVTable(&g_look, False);
		g_look.buf = (Byte *)ISzAlloc_Alloc(&g_alloc, LOOK_SIZE);
		if (!g_look.buf) return fail(ARC_MEMORY, "out of memory");
		g_look.bufSize = LOOK_SIZE;
		g_look.realStream = &g_in.vt;
		LookToRead2_INIT(&g_look)
		CrcGenerateTable();
		SzArEx_Init(&g_db);
		g_db_open = 1;
		g_out = NULL;
		g_out_size = 0;
		g_block = 0xFFFFFFFF;
		SRes r = SzArEx_Open(&g_db, &g_look.vt, &g_alloc, &g_alloc);
		if (r != SZ_OK) {
			arc_close();
			return sz_code(r);
		}
		g_kind = KIND_7Z;
		return ARC_OK;
	}
	if (dmc_unrar_is_rar_mem(data, size)) {
		dmc_unrar_return r = dmc_unrar_archive_init(&g_rar);
		if (r == DMC_UNRAR_OK) r = dmc_unrar_archive_open_mem(&g_rar, data, size);
		if (r != DMC_UNRAR_OK) return rar_code(r);
		g_kind = KIND_RAR;
		return ARC_OK;
	}
	return fail(ARC_NOT_ARCHIVE, "neither RAR nor 7z");
}

EXPORT int arc_kind(void) { return g_kind; }
EXPORT const char *arc_error(void) { return g_error; }

EXPORT int arc_count(void) {
	if (g_kind == KIND_RAR) return (int)dmc_unrar_get_file_count(&g_rar);
	if (g_kind == KIND_7Z) return (int)g_db.NumFiles;
	return 0;
}

// The file's path in UTF-8, or NULL. Valid until the next call.
EXPORT const char *arc_name(int i) {
	if (g_kind == KIND_RAR) {
		size_t n = dmc_unrar_get_filename(&g_rar, (dmc_unrar_size_t)i, NULL, 0);
		char *out = name_room(n + 1);
		if (!n || !out) return NULL;
		dmc_unrar_get_filename(&g_rar, (dmc_unrar_size_t)i, out, n);
		out[n] = 0;
		dmc_unrar_unicode_make_valid_utf8(out);
		return out;
	}
	if (g_kind == KIND_7Z) {
		size_t n = SzArEx_GetFileNameUtf16(&g_db, (size_t)i, NULL);     // units, with the terminator
		UInt16 *w = (UInt16 *)malloc((n ? n : 1) * sizeof(UInt16));
		char *out;
		if (!w) return NULL;
		SzArEx_GetFileNameUtf16(&g_db, (size_t)i, w);
		out = utf8_from_utf16(w, n ? n - 1 : 0);
		free(w);
		return out;
	}
	return NULL;
}

EXPORT int arc_is_dir(int i) {
	if (g_kind == KIND_RAR) return dmc_unrar_file_is_directory(&g_rar, (dmc_unrar_size_t)i) ? 1 : 0;
	if (g_kind == KIND_7Z) return SzArEx_IsDir(&g_db, (size_t)i) ? 1 : 0;
	return 0;
}

EXPORT double arc_size(int i) {
	if (g_kind == KIND_RAR) {
		const dmc_unrar_file *f = dmc_unrar_get_file_stat(&g_rar, (dmc_unrar_size_t)i);
		return f ? (double)f->uncompressed_size : 0;
	}
	if (g_kind == KIND_7Z) return (double)SzArEx_GetFileSize(&g_db, (size_t)i);
	return 0;
}

// The file's modification time in seconds since 1970, or -1 when the archive has none.
EXPORT double arc_time(int i) {
	if (g_kind == KIND_RAR) {
		const dmc_unrar_file *f = dmc_unrar_get_file_stat(&g_rar, (dmc_unrar_size_t)i);
		return f && f->unix_time ? (double)f->unix_time : -1;
	}
	if (g_kind == KIND_7Z && SzBitWithVals_Check(&g_db.MTime, i)) {
		const CNtfsFileTime *t = &g_db.MTime.Vals[i];
		return (t->High * 4294967296.0 + t->Low) / 1e7 - 11644473600.0;
	}
	return -1;
}

// Unpacks file i into out[0, cap); cap must be arc_size(i). Checksums are checked.
EXPORT int arc_extract(int i, uint8_t *out, size_t cap) {
	g_error[0] = 0;
	if (g_kind == KIND_RAR) {
		dmc_unrar_size_t got = 0;
		dmc_unrar_return r = dmc_unrar_file_is_supported(&g_rar, (dmc_unrar_size_t)i);
		if (r == DMC_UNRAR_OK) r = dmc_unrar_extract_file_to_mem(&g_rar, (dmc_unrar_size_t)i, out, cap, &got, true);
		if (r != DMC_UNRAR_OK) return rar_code(r);
		return got == cap ? ARC_OK : fail(ARC_DAMAGED, "a file is shorter than its header says");
	}
	if (g_kind == KIND_7Z) {
		size_t offset = 0, done = 0;
		SRes r = SzArEx_Extract(&g_db, &g_look.vt, (UInt32)i, &g_block, &g_out, &g_out_size, &offset, &done, &g_alloc, &g_alloc);
		if (r != SZ_OK) return sz_code(r);
		if (done != cap) return fail(ARC_DAMAGED, "a file is shorter than its header says");
		memcpy(out, g_out + offset, done);
		return ARC_OK;
	}
	return fail(ARC_NOT_ARCHIVE, "no archive is open");
}

// A raw LZMA1 stream (Aaru's block compression): props is the five property
// bytes, the stream follows them in the file. Returns 0 when exactly dst_len
// bytes came out.
EXPORT int lzma_raw(const uint8_t *props, const uint8_t *src, size_t src_len, uint8_t *dst, size_t dst_len) {
	SizeT d = dst_len, s = src_len;
	ELzmaStatus status;
	SRes r = LzmaDecode(dst, &d, src, &s, props, LZMA_PROPS_SIZE, LZMA_FINISH_ANY, &status, &g_alloc);
	return r == SZ_OK && d == dst_len ? 0 : 1;
}
