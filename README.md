# [N-Gage QD](https://en.wikipedia.org/wiki/N-Gage) for MiSTer

# This is now an official MiSTer core. The main repo is relocated to https://github.com/MiSTer-devel/NGage_MiSTer

**This core was developed using AI.**

The Nokia N-Gage QD as a MiSTer core.

## What you need

- A MiSTer with an SDRAM module (32 MB or larger).
- The N-Gage QD firmware
  - Version 4.10 (model RH-29)
  - Search the Internet Archive for "Nokia DCT4 firmwares".
  - `N-GageQD RH-29.zip` (811,528,203 bytes) SHA-256: `8cbfc6e54b9e59b4c8cb72712297629359db443af78505d9f7188eda8f38732b`
- Game cards as `.mmc` images (see [Game cards](#game-cards)).

## Building master

Use **fitter seed 146** (the default in `NGage.qsf`) with Quartus Prime
17.0.2. The [seed 146 build](https://github.com/jakesjews/NGage_MiSTer/actions/runs/49287551230/job/151646218305)
met 104 MHz at all four timing corners. See the [build instructions](docs/BUILDING.md#the-core)
to reproduce the fit.

## Setup

These instructions are for builds with remembered MMC cards.
The [December 14 RBF](releases/NGage_20261214.rbf) still uses
`boot2.vhd` for PMM and the launchers from that release.

1. Copy the new `.rbf` to `/media/fat/_Console/`.
2. Drop the firmware zip on the [firmware unpacker](https://ngage-mister.vercel.app/).
   Save `boot0.rom` and `boot1.rom` in `/media/fat/games/NGage/`.
3. **First install only** — click [Create C: and settings](https://ngage-mister.vercel.app/#drives).
   Extract `boot0.vhd` and `boot1.vhd` from `NGage-drives.zip` into the same
   folder. Leave both files writable.
4. Copy your `.mmc` images into that folder. Start **NGage** from the
   Console menu. Allow about two minutes for the phone to format C: on
   first boot. Press Enter at the time and date prompts.
5. Open the OSD, choose **Mount MMC card** and pick a game.

**Upgrading from the December 14 build or earlier?** Before starting the
new core, keep `boot0.vhd` and move any game card named `boot1.vhd` to a
free name such as `Games.mmc`. Then rename your 64 KiB `boot2.vhd` to
`boot1.vhd`. Keep the pair together. Fresh settings can erase an existing
C: drive. If you use launchers, update the [MGL files](docs/launchers)
and keep your existing `c.vhd` and `pmm.vhd`.

## Controls

- Rocker: arrow keys, or the D-pad
- 5 and 7 (the game keys): Z and X, or A and B on a gamepad
- OK: Enter or Space, or X
- Left and right soft key: F1 and F2, or L and R
- Menu: F5 or Home, or Start
- Call and End: F3 and F4 (Select is Call)
- 0 to 9: the number keys (0 is Y on a gamepad)
- \* and #: keypad \* and keypad /
- Clear: Backspace
- Edit: left Shift
- Power: F8

The other phone keys can be given to gamepad buttons in MiSTer's button
mapping.

## Game cards

The core mounts game cards as `.mmc` images. The
[game card maker](https://ngage-mister.vercel.app/cards) makes them in your
browser:

- Drop a game on it as it came: a `.zip`, `.rar` or `.7z` archive, the
  game's folder, or an [Aaru](https://www.aaru.app) dump of its card.
- Drop several games and they go on one card (up to 1 GB), or choose a card
  for each.

Only the `.mmc` file goes on the MiSTer. `tools/mkcard.py` makes the same
cards from the command line
([docs/BUILDING.md](docs/BUILDING.md)).

## Good to know

- If you have the firmware as `RH2941.0C1` and one of its language packs
(`RH2941.021`, or another for 4.10), drop those two on the unpacker instead
of the firmware zip.
- MiSTer remembers the last card you mount and inserts it at the next
  start. To forget the card, open **Mount MMC card** and press Backspace
  with the search field empty. The firmware launchers share this setting.
- **C: and PMM save automatically** to writable `boot0.vhd` and `boot1.vhd`
  files, even with the OSD closed. The core starts saving after 100 ms
  without a change or after two seconds of continuous writes. If you're
  switching off right after a save, choose **Save C: and PMM now** in the
  OSD and wait for confirmation.
- The phone takes its date and time from the MiSTer at every start. What
  you enter at the first start lasts until the next one.
- **Optional for the QD** — if games pause on a card with many files,
  [Add FixQD](https://ngage-mister.vercel.app/cards#about-fixqd) in the
  card maker, mount the card and reload the core. [FixQD by zg](web/fixqd/)
  stops the background game scan until power off. The option is off by
  default. Start with an unpatched card to play without it.
- The original N-Gage (4.03) uses the same blank files. Each firmware needs
  its own pair once initialized. See [using 4.03](docs/BUILDING.md#startup-files)
  for the ROMs and optional launcher. Leave FixQD off for 4.03.
- Five minutes after the last key press the phone shows its screen saver,
  over a game too: a bar with the date and time on a black screen. Any key
  brings the picture back.
- Sonic N comes back muted, with a crossed-out speaker at the top right, when
  the screen saver or the phone's menu takes over outside play. Press 0 (Y)
  a few times to step its volume back up.
- Leave a game before changing cards: exit to the phone's menu, then mount
  the next card.
- Bluetooth switches on and searches for devices, and never finds one: the
  core's Bluetooth module has no radio, so games cannot be played over it.
- **Aspect ratio** set to *Original* keeps the screen's own 176:208 shape,
  and **Rotate** turns the picture for a rotated display.
- The **Firmware** page of the OSD loads the same four files by hand.

## Troubleshooting

- Black screen: the phone starts only when `boot0.rom` and `boot1.rom` are in
  `games/NGage/` under exactly those names.
- **Firmware files not valid: see the README**: `boot0.rom` and `boot1.rom`
  for the QD must be the 16 MiB and 8 MiB files the unpacker makes.
  Run the unpacker again if needed.
- The Nokia logo stays for more than five minutes on the first start:
  check for both writable `.vhd` files from the same setup. Back up both
  before starting over.
- The Nokia logo stays for a long time on a later start: the phone is
  repairing C: after power was cut during a save. Leave it running.
- **C: save file must be 4 or 8 MB**, **PMM save must be 64 KiB**.
  Check the sizes of the extracted files. Keep the ZIP off the MiSTer.
- **C: read-only: no saves**, **PMM read-only**: the file is write-protected.

## More

- [docs/BUILDING.md](docs/BUILDING.md): building the core and running its tests.
- [docs/UPP_WD2.md](docs/UPP_WD2.md) describes the hardware as reconstructed,
  [docs/CPU.md](docs/CPU.md) the processor,
  [docs/BLUETOOTH.md](docs/BLUETOOTH.md) the Bluetooth module,
  [docs/FIRMWARE-PROFILES.md](docs/FIRMWARE-PROFILES.md) how the unmodified
  firmware was brought up and
  [docs/NOS_STANDIN.md](docs/NOS_STANDIN.md) the stand-in for the phone's
  cellular software that earlier releases ran.
  [docs/PROGRESS-LOG.md](docs/PROGRESS-LOG.md) is the development record.
- [docs/RETROTINK4K.md](docs/RETROTINK4K.md) is a RetroTINK 4K profile shaped
  like the QD's screen.

This project's own files are GPL-2.0-or-later ([LICENSE](LICENSE)), except
the CPU in [rtl/cpu](rtl/cpu), which is GPL-3.0-or-later
([rtl/cpu/LICENSE](rtl/cpu/LICENSE)): its caches, MMU, register file and
writeback are derived from the ZAP processor by Revanth Kamaraj
([rtl/cpu/NOTICE](rtl/cpu/NOTICE)). The core as a whole is therefore
distributed under the GPL version 3.
