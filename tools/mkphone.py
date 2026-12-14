#!/usr/bin/env python3
# SPDX-License-Identifier: GPL-2.0-or-later
"""Make the two writable images of a fresh N-Gage.

By default the QD's boot0.vhd is a minimal Symbian 6.1 Logging Flash File System (LFFS).
The only file is C:\\System\\Recogs\\FixQD.mdl. The firmware creates its
own databases, settings and other files. No phone snapshot is used here.
boot2.vhd tells EStart to keep that volume on the first boot.

--stock reproduces the erased C: and format-on-start PMM for an unmodified
QD. --original makes c.vhd and pmm.vhd for the 4.03 launcher instead.
A pair is for a new installation only. Never mix files between pairs.
"""
import argparse
import hashlib
import sys
from pathlib import Path
from struct import pack
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo
from zlib import crc32

sys.path.insert(0, str(Path(__file__).resolve().parent))
import mkpmm

SECTOR = 65536
SECTORS = 64
MODULE = Path(__file__).resolve().parent / "fixqd" / "FixQD.mdl"
MODULE_SHA256 = "079beeb7045c468b475354f2e318e07d5eabacbd73864f5afc93272f095d3ef8"


def crc(data):
    # LFFS stores the running CRC-32 before the final XOR.
    return pack("<I", crc32(data) ^ 0xffffffff)


def descriptor(body):
    # The first byte changes as a record is committed or superseded.
    # CRC covers its initial value (zero for all records we emit).
    return b"\x8c" + body[1:] + crc(body)


def entry(name, child):
    """One directory entry, followed by the backwards length and end marker."""
    text = name.encode("utf-16le")
    size = (12 + len(text) + 3) & ~3
    item = pack("<III", size, child, 0) + text
    return item.ljust(size, b"\0") + pack("<iI", -size, 0)


def drive():
    module = MODULE.read_bytes()
    if hashlib.sha256(module).hexdigest() != MODULE_SHA256:
        raise ValueError("expected the original FixQD 0.666 module")

    image = bytearray(b"\xff" * (SECTOR * SECTORS))
    # The geometry and format words are those written by RH-29 4.10.
    # Each erase block has a 48-byte header. The last one stays spare.
    for number in range(SECTORS):
        base = number * SECTOR
        header = pack("<11I", number, 0x503aeae0, number + 1, number, SECTOR, SECTORS,
                      0x001c0002, 0x0a0e0040, 0x02000080, 0x6400c810, 0x0004000c)
        image[base:base + 48] = header + crc(header)
        if number < SECTORS - 1:
            mark = pack("<6I", 0x200, 0x80000001, number + 1, number, number, 0)
            image[base + 48:base + 76] = descriptor(mark)

    # All the records fit in the first sector. After the two reserved slots,
    # 28-byte descriptors grow up, and halfword-aligned contents grow down.
    # References are one-based slot numbers. These are complete records,
    # so no pending writes or directory edits have to be replayed at boot.
    slot, end = 3, SECTOR

    def record(kind, obj, page, data):
        nonlocal slot, end
        at = 48 + 28 * (slot - 1)
        end -= (len(data) + 1) & ~1
        if at + 28 > end:
            raise ValueError("initial volume exceeds the first erase block")
        image[end:end + len(data)] = data
        seq = 1 if slot == 3 else slot - 1
        fields = pack("<BBHIIIHH", 0, kind, int(kind != 1), 0x80000000 | seq,
                      obj, page, end // 2 if data else 0, len(data))
        image[at:at + 28] = descriptor(fields + (crc(data) if data else bytes(4)))
        slot += 1
        return slot - 1

    def node(obj, kind, data):
        # File, directory and internal objects each have a 64-byte header.
        # LFFS stores the high half of the Symbian time first. Use a fixed
        # epoch in 2004 for the file and directories, like the card tool.
        size = 64 if kind == 3 else 512
        attr = {1: 0x20, 2: 0x10, 3: 0}[kind]
        header = pack("<IHHIIIII", obj, 1, kind, len(data), size, attr, 0xe0ad8b if attr else 0, 0)
        for i, start in enumerate(range(0, len(data), size)):
            header += pack("<H", record(0x84, obj, i, data[start:start + size]))
        if len(header) > 64:
            raise ValueError("initial file needs indirect pages")
        return record(0x81, obj, 0, header.ljust(64, b"\0"))

    # Start with the empty index that the formatter writes, then retire it
    # once all the objects are in place. Object 4 is reserved.
    node(1, 3, b"")
    image[104] = 0x80
    volume = node(3, 3, pack("<I", 0x51444653) + bytes(32))
    root = node(2, 3, entry("System", 5))
    system = node(5, 2, entry("Recogs", 6))
    recogs = node(6, 2, entry("FixQD.mdl", 7))
    module_file = node(7, 1, module)
    table = pack("<6H", root, volume, 0, system, recogs, module_file)
    index = node(1, 3, table.ljust(64, b"\0"))
    record(1, index - 1, index, b"")  # checkpoint the index page and its header
    return bytes(image)


def sources():
    # The website deploys from web/ alone. Include the source and license
    # in the same download as the module.
    for name in ("COPYING", "README.md", "common/inc/CommonEngine.hpp", "common/inc/SharedData.hpp",
                 "common/inc/SysUtilEx.hpp", "fixqd/group/bld.inf", "fixqd/group/fixqd.mmp",
                 "fixqd/group/runme.cmd", "fixqd/inc/FixQD.hpp", "fixqd/src/FixQD.cpp"):
        yield "FixQD-source/" + name, (MODULE.parent / name).read_bytes()


def bundle(path, files, check):
    with ZipFile(path, "r" if check else "x") as archive:
        if check:
            if (sorted(archive.namelist()) != sorted(files) or
                    any(archive.read(name) != data for name, data in files.items())):
                sys.exit(f"{path} differs from the generated startup files")
        else:
            for name, data in files.items():
                item = ZipInfo(name, (2004, 1, 1, 0, 0, 0))
                item.external_attr = 0o100644 << 16
                archive.writestr(item, data, compress_type=ZIP_DEFLATED)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("path", type=Path, help="output directory or, with --zip, archive name")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--stock", action="store_true", help="QD without FixQD, format C: on first boot")
    mode.add_argument("--original", action="store_true", help="original N-Gage 4.03, format C: on first boot")
    parser.add_argument("--zip", action="store_true", help="package both images in one download")
    parser.add_argument("--check", action="store_true", help="compare the files without writing")
    args = parser.parse_args()
    c, pm = ("c.vhd", "pmm.vhd") if args.original else ("boot0.vhd", "boot2.vhd")
    blank = args.stock or args.original
    images = {c: b"\xff" * (SECTORS * SECTOR) if blank else drive(),
              pm: mkpmm.image(format_c=blank, nem4=args.original)}
    if args.zip:
        if not blank:
            images.update(sources())
        bundle(args.path, images, args.check)
        return
    if args.check:
        for name, data in images.items():
            path = args.path / name
            if path.read_bytes() != data:
                parser.error(f"{path} differs from the generated image")
        return
    args.path.mkdir(parents=True, exist_ok=True)
    if any((args.path / name).exists() for name in images):
        parser.error("choose a new directory to avoid overwriting phone saves")
    for name, data in images.items():
        with (args.path / name).open("xb") as out:
            out.write(data)


if __name__ == "__main__":
    main()
