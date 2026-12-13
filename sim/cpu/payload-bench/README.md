# Original payload CPU benchmarks

Use [QDBench](../../../tools/phonebench/build.sh) on MiSTer to measure the
15 kernels under Symbian. Run the same app on the QD for a direct phone
comparison. Use the simulator for correctness and pipeline diagnostics.
It checks 14 kernels against guest results and an independent Unicorn run.

| Group | Workloads |
| --- | --- |
| SPMark04 | 16 Matrix4 products |
| GLES | 16 triangle edge setups, 176×208 16-bit fill, 1,023-pixel 16-bit tail, 2,051-byte 8-bit tail |
| Super Monkey Ball | Forward and reverse texture loops |
| Sega Rally | Span, fill, and full 176×208 scan with the original FbsCli helpers |
| Asphalt Urban GT | Table, double lookup, and single lookup loops |
| JPEG | Original Thumb 8×8 error diffusion block |

## Cache effects

Only QDBench runs `transpose4`. In the simulator the caller and the
function map to the same section TLB slot. Every call and return can
cause another page-table walk. This made a [correctness fix](../../../docs/PROGRESS-LOG.md#2026-12-08-the-payload-bench-run-here-what-its-transpose-case-measures-its-kernels-as-a-program-for-the-phone)
look like a large slowdown. On MiSTer the same 32 transposes took 963
clocks before and after the fix. Keep the speculative instruction walk
guard and the `arm9_itlb_spec_rtl` regression.

The bench runs the core's cache RTL and checks that the MMU and both
caches are enabled. It uses synthetic memory waits. The release defaults
are 32 KiB for instructions and 32 KiB for data, even though CP15 reports
the phone's 16 KiB and 8 KiB. Changing `--profile` only changes waits.

In the [historical December 12 baseline](../../../docs/PROGRESS-LOG.md#application-code-in-simulation),
13 of 15 workloads had zero line fills in all five measured windows at
both wait settings. Check `rows[].windows[].lines` after the two warmups.
At `2:9`, `matrix4` took 18,212 clocks with zero fills. Changing only the
`arm925t` instance in `tb.v` to `.ICACHE_SIZE(16384)` and `.DCACHE_SIZE(8192)`
raised that to 35,875 clocks and 694 fills per window. Both are simulations.
Use matching cache sizes for CPU comparisons and board runs for claims
about game speed or performance relative to the phone.

## Run

Use Python 3 with Unicorn and Pillow 12.1 or later, the GNU ARM cross toolchain
(`arm-none-eabi-gcc`, `ld`, `objcopy`, and `nm`), and Docker. The runner
uses the Verilator project's image (`verilator/verilator:v5.054`, published
for x86 and ARM hosts) and fetches it on first use. The container runs offline
with the selected RTL and testbench copied to the run directory. Proprietary
inputs are supplied from local dumps and stay out of Git.

Point `--rom` at the decoded NEM-4 factory `core.bin`. The SPMark directory
contains `3DTEST.DLL`, `libGLES_CM.dll`, and `TEST.JPG`. The game fixtures
root uses the layout below, which also matches the original project's
`tests/cpu` directory. The runner checks each file it uses against the
previously qualified content hash.

```text
super_monkey_ball/local/SuperMonkeyBall.app
sega_rally/local/6R12.app
asphalt_urban_gt/local/6R67.app
```

From the repository root:

```sh
python3 sim/cpu/payload-bench/run.py --list
python3 sim/cpu/payload-bench/run.py --name baseline \
  --rom /path/to/core.bin --spmark-dir /path/to/SPMark --fixtures /path/to/games
```

The default is all 14 workloads at `0:0` and `2:9` code:data extra waits.
Repeat `--case` and `--profile` to select a subset. For example, use
`--case fill16_tail --profile 0:0` with the ROM and SPMark directory.

Before measuring an SV change, update the generated CPU with
`make cpu-gen`. The runner measures the generated source selected by the
FPGA project. Each run builds the model once and reuses it across cases.

## Read and compare

Results go to `build/cpu-payload/NAME/result.json`. Use a new name for each
run. The receipt includes input and harness hashes, seven raw windows per
workload and profile, medians across the last five windows, and result
checks. Each result must repeat exactly, and a deliberately wrong output must
fail at the guest result mailbox. The first two windows warm the caches.
The JPEG check also matches the original instruction histogram with explicit
Thumb BL suffix accounting.

Repeat the command with a new name and add
`--baseline build/cpu-payload/baseline/result.json` to print per-workload
cycle and throughput changes. The two runs must use the same testbench,
tool image, guest bytes, reference outputs, and wait profiles. Workloads use the existing synthetic contract where scalar beats
have independent waits and read bursts transfer two halfwords per word.
Cycle counts are for bounded CPU/cache workloads and depend on that
contract. Measurements of physical SDRAM, device contention, or whole
applications require their respective system benchmarks.
