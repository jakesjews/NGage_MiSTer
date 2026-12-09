# [N-Gage QD](https://en.wikipedia.org/wiki/N-Gage) for MiSTer

**This core was developed using AI.**

The Nokia N-Gage QD as a MiSTer core.

## What you need

- A MiSTer with an SDRAM module (32 MB or larger).
- The N-Gage QD firmware
  - Version 4.10 (model RH-29)
  - Search the Internet Archive for "Nokia DCT4 firmwares".
  - `N-GageQD RH-29.zip` (811,528,203 bytes) SHA-256: `8cbfc6e54b9e59b4c8cb72712297629359db443af78505d9f7188eda8f38732b`
- Game cards as `.mmc` images (see [Game cards](#game-cards)).

## Setup

1. Copy the `.rbf` from [releases/](releases/) to `/media/fat/_Console/`.
2. Create the folder `/media/fat/games/NGage/` and copy
   [boot0.vhd](releases/boot0.vhd) and [boot2.vhd](releases/boot2.vhd) into
   it.
3. Drop the firmware zip on the [firmware unpacker](https://ngage-mister.vercel.app/)
   and save `boot0.rom` and `boot1.rom` into the folder.
4. Copy your `.mmc` images into the folder.
5. Start **NGage** from the Console menu. The first start formats C:, which
   keeps the Nokia logo on screen for about two minutes, and then asks for
   the time and date: press Enter for each.
6. Open the OSD, choose **Mount MMC card** and pick a game.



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
- To have a card in the slot at every start, name a copy of its image
`boot1.vhd`. The game is then in the phone's menu from the start.
- **Saves reach `boot0.vhd` a few seconds after the phone writes them.**
  Choose **Save C: and PMM now** in the OSD before switching off right after
  a save.
- The phone takes its date and time from the MiSTer at every start. What
  you enter at the first start lasts until the next one.
- `boot0.vhd` and `boot2.vhd` are one phone: keep them together. Replacing
  both with the files from releases/ starts a new phone. Replacing only one
  does not work: a new `boot2.vhd` erases the C: beside it at the next start,
  and a new `boot0.vhd` beside a used `boot2.vhd` is never formatted.
- Coming from `NGage_20261120` or an earlier release: replace every file in
  the folder but your cards. The firmware files of those releases are
  refused, and the new `boot2.vhd` erases an old `boot0.vhd`.
  [docs/BUILDING.md](docs/BUILDING.md#on-the-mister) has the way to keep
  an old C:.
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
  are not the two files the unpacker makes (step 3 has their sizes). The
  firmware files of earlier releases get this message: make them again.
- The Nokia logo stays for more than five minutes on the first start:
  `boot2.vhd` is missing, or it is not the file from releases/. Start again
  from both files of step 2.
- The Nokia logo stays for a long time on a later start: the phone is
  repairing C: after power was cut during a save. Leave it running.
- **C: save file must be 4 or 8 MB**, **PMM save must be 64 KiB**: start
  again from the files of step 2.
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

[tools/webarc](tools/webarc) holds two works of others, from which the game
card maker's archive reader is built: dmc_unrar by Sven Hesse
(GPL-2.0-or-later) and decoders from Igor Pavlov's LZMA SDK (public domain).
