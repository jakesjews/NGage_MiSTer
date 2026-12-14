# FixQD 0.666

FixQD by zg (2006) is licensed under the [GNU GPL version 2 or later](COPYING).
The accompanying headers are by zg (2005) under the same license.

The [original package](https://sourceforge.net/projects/almalert/files/fixqd/0.666/)
installs a Symbian startup recognizer. The N-Gage QD startup image contains
the original 2,728-byte `FixQD.mdl` at `C:\System\Recogs\FixQD.mdl`.
It runs silently at boot. It keeps the firmware's game detection engine
from walking the applications on the card during play. The change lasts
until power off. It leaves the ROMs, game files and CPU clock alone.

The installer and the file it installs have these SHA-256 digests.

| File | SHA-256 |
|---|---|
| fixqd.sis | `757a31eede57d85bd372977c5afbf19a5779d34769770e8b0b34404c0e3b07fd` |
| FixQD.mdl | `079beeb7045c468b475354f2e318e07d5eabacbd73864f5afc93272f095d3ef8` |

## Source

The [author's Subversion tree](https://svn.code.sf.net/p/almalert/code/trunk/)
at revision 168, dated 2006-01-25, supplies `fixqd/` and the three headers
it uses in `common/inc/`. The two identical license files are together
here as `COPYING`. One trailing space in `fixqd.mmp` was removed.

To build with the Symbian S60 1st Edition SDK, keep the two directories
beside each other, set EPOCROOT to the SDK on that drive and run
`runme.cmd` in `fixqd/group/`. It builds the Thumb release target.
The shipped module was extracted from the author's SIS.

The offsets in this version of the recognizer are specific to the QD.
