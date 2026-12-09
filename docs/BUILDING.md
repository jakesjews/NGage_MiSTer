# Building and testing

Everything on this page was last run on 2026-11-10 (macOS on Apple silicon,
Quartus 17.0.2 Lite on a Linux server), the tests and the core build also
from a fresh clone. No firmware is needed unless a section says so: the firmware is Nokia's
and is never in the repository.

## Tests

- `make lint`: Verilator lint of the RTL (Verilator 5; 5.054 was used).
- `make test`: the 18 benches of the board devices, the memory system and the
  whole core, about seven minutes (Verilator and a C++17 compiler). Some
  benches also replay recordings from `model/.out` when they are there and
  skip that part when they are not.
- `make -C sim flashcopy hps-read-test`: two more checks on the whole core, a
  flash-to-RAM copy by the CPU and the bench's disk adapter (arm-none-eabi
  binutils).
- `make -C sim dfill`: not a check but a measurement on the whole core: what
  a data line fill costs in clocks, from loops of loads timed with a UPP
  timer (`sim/harness/dfill.S`; arm-none-eabi binutils).
- `make -C sim/cpu bins model run`: the CPU's directed and random tests on
  the RTL, each at three bus latencies (arm-none-eabi binutils).
  `make -C sim/cpu qemu diff` compares them with QEMU (qemu-system-arm and
  arm-none-eabi-gdb). `make -C sim/cpu units` runs the unit benches of the
  pipeline's parts and the proofs (yosys and sv2v for some).
- `make cpu-gen-check`: `rtl/cpu/arm925t_gen.v`, the netlist Quartus compiles,
  matches its sources (sv2v 0.0.13). `make cpu-gen` regenerates it.
- `make scramble-check`: the flash scrambler's three copies agree
  (`tools/nos_scramble.py`, `model/hw/ngage_scramble.h`; the core's copy in
  `rtl/mem/ddram_flash.sv` is checked against the header by the `ddrflash`
  bench).
- `make pmm-check`: `releases/boot2.vhd` is the image `tools/mkpmm.py` writes.

`make help` lists the single benches.

## The core

The project is an ordinary MiSTer one. Open `NGage.qpf` in Quartus Prime
17.0.2 (the Lite edition is enough) and compile it, or run
`quartus_sh --flow compile NGage` in the repository root. The core is
`output_files/NGage.rbf`. Nothing else is needed: a fresh clone compiled this
way gives the released file bit for bit, on any day (see below).

- **The core does not meet its 104 MHz constraint yet.** Quartus finishes the
  compile without errors and with the critical warning "Timing requirements
  not met". The released build of 2026-12-08 has a worst setup slack of
  -1.22 ns with the fitter seed in `NGage.qsf` (`SEED`), the best of a
  pull request's ten seeds, which gave -1.2 to -2.2 ns. The released core
  runs on the board.
- A build is reproducible: the same source and seed give the same RBF on
  any day. The menu's version string is the release's date in
  `rtl/version.vh`, set by hand when a release's seeds are swept, and not
  the day of the build. It is part of the logic: a core that took the
  build's date fitted differently from one day to the next (a release
  built again a day later with its own seed went from -1.48 to -1.65 ns).
  The release of 2026-12-08 keeps the string of the release before it,
  261202: its core is the pull request's own build, and a new string
  would have been another fit.
  The framework still writes `build_id.v` before each compile; nothing
  reads it.
- `./build.sh` is optional, for a build server: it copies the tree to a Linux
  machine over ssh, runs the same compile there in Docker (image
  `theypsilon/quartus-lite-c5:17.0.2.docker0`) and fetches the core and the
  reports of `tools/report_timing.tcl` into `build/`:
  `BUILD_HOST=myserver BUILD_DIR=some/dir ./build.sh`. It needs zsh, ssh and
  rsync here and Docker on the server, and exits with status 2 while timing
  is not met.
- Start a GitHub build from **Actions → CI Build → Run workflow**.
  Choose the branch and enter the Quartus fitter seed. Leaving the field
  blank uses the seed in the selected branch's `NGage.qsf`.
  A negative setup slack is a warning on the run's page, not a failed job,
  while the core does not meet 104 MHz. Negative hold, recovery or removal
  slack at any analyzed corner fails the job, as a build error does. The
  RBF and available Quartus outputs and reports are uploaded either way.
- A pull request that changes the design, the timing scripts or the
  workflow is built by itself with ten seeds (5, 6, 7, 9, 13, 20, 30, 40,
  50 and 80; 50 is the release's). Their
  figures come as one table (`tools/ci_summary.py`) in a comment in the
  pull request and on the run's summary page, each seed with links to its
  timing reports and its core. A newer push stops the builds of the push
  before it. A pull request from a fork gets the summary page only.
- `./deploy.sh [host]` copies `output_files/NGage.rbf` to a MiSTer (default
  `root@mister`) and loads it.

### The measurement core

Uncommenting `VERILOG_MACRO "NGAGE_DEBUG=1"` in `NGage.qsf` adds the debug
overlay, its per-second counters and the trace triggers (about 1,700 ALMs).
The OSD then has **Debug overlay**, and `tools/mister_dbg.py` decodes a
screenshot of it. Every build without the macro is the plain core.

## With your own firmware

- `tools/mkimage.py phoenix RH2941.0C1 RH2941.021 -o build/coreboot` makes the
  flat flash images `cs0.bin` and `cs1.bin`: the core's `boot0.rom` and
  `boot1.rom` (the unpacker page makes the same two files), and the input of
  the firmware bench and the reference model. They are flash as the chips
  store it: CS0 `0xA000`-`0x2ACFFF` is scrambled and the core decodes it on
  reads. Nothing in the firmware is changed. `--plain` writes CS0 decoded
  for a disassembler.
- Use the reference pair for bring-up. `mkimage.py` requires `--force` to
  try language packs other than `RH2941.021`.
- `tools/mkpmm.py OUT` writes the PMM of a phone before its first start
  (`releases/boot2.vhd`); its header says what is in it and why.
  `--list FILE` prints the records of a PMM image.
- `make -C sim coreboot` boots the firmware on the whole core in Verilator.
  It runs for hours.
- `model/build.sh` builds the reference model: QEMU 11.1.2 with the `ngage-qd`
  machine in `model/hw` (QEMU's build requirements and arm-none-eabi-gcc).
  `model/run.sh` runs the same flash images as the core, with the phone's
  C: and PMM in the core's own files (`NGAGE_C`, `NGAGE_PMM`: a `boot0.vhd`
  and a `boot2.vhd`, so a phone's state can be taken from the MiSTer and
  back); without them it starts from the two files in releases/, a phone's
  first start. Its header lists the logs it writes and what else it takes
  (a card, a key script, the clock).
- `tools/mkcard.py` makes card images, for the core (`.mmc`) and for the
  model: `tools/mkcard.py SonicN.aaruf sonicn` from an Aaru dump of a card,
  `tools/mkcard.py --folder game.zip game` from a game's folder or an
  archive of it (this needs mtools, and unar for archives). Its header has
  the rest. The [game card page](#the-game-card-page) makes the same cards
  in a browser, and cards with several games.

## On the MiSTer

The core takes its files from `/media/fat/games/NGage/` as the
[README](../README.md) describes. When the core starts, MiSTer sends
`boot0.rom` and `boot1.rom` (the two flash images) and mounts `boot0.vhd`
(C:), `boot1.vhd` (a card, if there is one) and `boot2.vhd` (PMM). The CPU
starts once both images are in and their sizes agree.

- File indexes: 3 is CS0 and 4 is CS1 (**Load boot0.rom** and **Load
  boot1.rom** on the OSD's Firmware page). Image slots: 0 is C:, 1 the card,
  2 PMM.
- C: is the upper half of CS1 and PMM the top 64 KiB of CS0. A mounted file
  takes the place of that part of the image and gets the firmware's writes;
  without one the phone runs on what the image holds and nothing is kept.
  A flash image loaded later leaves a mounted C: and PMM as they are.
- The date: before every start of the phone, with a PMM file mounted and
  MiSTer's time in, the core writes today's date into the two date records
  of the PMM copy (`rtl/mister/pmm_date.sv`; the file is not written for
  it). The phone's time of day is MiSTer's through the UEMK's clock.
- A launcher can name every file itself, with no boot files in the folder:

```xml
<mistergamedescription>
    <rbf>_Console/NGage</rbf>
    <file delay="2" type="s" index="0" path="my-c-drive.vhd"/>
    <file delay="1" type="s" index="2" path="my-pmm.vhd"/>
    <file delay="1" type="f" index="3" path="cs0.bin"/>
    <file delay="1" type="f" index="4" path="cs1.bin"/>
    <file delay="1" type="s" index="1" path="sonicn.mmc"/>
</mistergamedescription>
```

- **Keeping a C: from an earlier release** (up to `NGage_20261120`): mount it
  with an erased PMM, `tools/mkpmm.py --erased boot2.vhd`, and not with
  `releases/boot2.vhd`, whose first start formats C:. The firmware fills the
  erased PMM in and asks for the time and date once more.
- Other firmware versions: the launchers in [docs/launchers](launchers) load
  a version's four files from a folder of its own (`games/NGage/410/`,
  `403/` and so on, as `boot0.rom`, `boot1.rom`, `c.vhd` and `pmm.vhd`). The
  original N-Gage's 4.03 is an 8 MiB `boot0.rom` and a 16 MiB `boot1.rom`
  (CS1 followed by CS2); the core picks the phone from the two sizes.
  [FIRMWARE-PROFILES.md](FIRMWARE-PROFILES.md) has the state of that work:
  4.03 has not been run through on a MiSTer.

## The firmware unpacker page

[web/](../web) is the page the README links to
(<https://ngage-mister.vercel.app/>): static files, no build step.
`web/unpack.js` takes `N-GageQD RH-29.zip` (the archive of the phone's data
packages, read in pieces: the package for 4.10 is picked out of it), that
package by itself (a Microsoft cabinet that holds an InstallShield cabinet),
or the two flash files. From the firmware file (held to its SHA-256) and a
language pack for 4.10 (record checksums checked) it makes `boot0.rom` and
`boot1.rom`, the two flash images, as `tools/mkimage.py phoenix` does. Made
with `RH2941.021`, they are held to the hashes of that tool's output.

- Of the eleven packages in the zip named for 4.10, two have both files:
  `RH-29_dp_emea_v_3_0_mcusw4_10-Oct19-151031.exe` (56 packs; the page takes
  `RH2941.021` from it) and `RH-29_dp_apac_v_3_0_MCUSW4_10.exe` (the same
  firmware file; the page takes `RH2941.067`). The other nine hold language
  packs alone or the 4.60 firmware file.
- `node web/test.mjs PACKAGE.exe ["N-GageQD RH-29.zip"] [other packages]
  [flash files]` checks it against the real files: the package and the zip
  must give the two files and the reference images, everything else must be
  refused.
- `vercel deploy --prod` in `web/` publishes it (project `ngage-mister`).
  The page and the released core change together: it makes the files the
  `.rbf` in releases/ takes. `python3 -m http.server -d web` serves it on
  localhost (the game card page needs the built site, see below).
- `web/vercel.json` sends a content security policy that allows no
  connections: the page cannot send a file anywhere.

## The game card page

[web/cards.html](../web/cards.html) (<https://ngage-mister.vercel.app/cards>)
makes `.mmc` card images from games as they are passed around; the README
links to it. `web/card.js` is the library, `web/cards.js` the page around
it.

- It takes a game's files as a folder or an archive (zip, RAR, 7z; one game
  or several in it), an Aaru dump (`.aaruf`, or the zip it came in), an
  `.mmc` or a raw card image. A folder or archive becomes a FAT card laid
  out as `tools/mkcard.py` lays it out (partition at sector 32, FAT12 at
  16 MB, FAT16 above), in the sizes 16, 32, 64, 128, 256 and 512 MB and
  1 GB, the smallest that leaves 128 KB free. A dump or an image by itself
  comes out as it was read, with its own registers.
- Several games go on one card the way the 48-game card of 2026-11-20 was
  made: games bring differing builds of the phone's libraries in
  `System/Libs`; the newest build is shared, and a game whose programs
  import another build gets that one as a copy beside the importing program
  (the loader looks there first). The files of a card's root are left out
  (one game's copy-protection files stop another from starting). Two games
  with the same `System/Apps` folder, or with differing files of the same
  name elsewhere, are refused.
- RAR and 7z archives are read by 7-Zip itself: the npm package
  [7z-wasm](https://www.npmjs.com/package/7z-wasm) (7-Zip 24.09 compiled to
  WebAssembly, under 7-Zip's licence: LGPL with the unRAR restriction), the
  site's one dependency (`web/package.json`). `npm install` in `web/`
  fetches it, and `npm run build` (`web/build.mjs`) puts the site together
  in `web/public/`: the pages' files, and the package's two files as
  `vendor/`. Vercel runs both at every deployment and serves that folder;
  neither it nor `node_modules` is in the repository. Zip is read by the
  page's own inflate (`web/unpack.js`). An archive is unpacked in memory,
  so one larger than 512 MB is refused.
- File times on a card are an archive's own: a time stored as wall clock
  (zip, RAR 4) is kept, one stored as a moment (RAR 5, 7z) is taken as UTC,
  so an archive gives the same card on every computer. A dropped folder's
  times are this computer's local times, as mtools writes them.
- `node web/test-cards.mjs [GAME...]` (after `npm install` in `web/`) checks
  the library: cards made from files of its own are read back file by file,
  checked with `fsck.fat` and listed with mtools where those are installed,
  and what must be refused is refused; each GAME (an archive, a folder, a
  dump) is made into a card and read back the same way.
- The page's content security policy (`web/vercel.json`) allows it to run
  WebAssembly and to load from its own address, and nothing else.
- `python3 -m http.server -d web/public` serves both pages on localhost,
  after `npm install` and `npm run build` in `web/`.
