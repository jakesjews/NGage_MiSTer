# CPU performance comparisons

Use `sim/cpu` cycle counts to check pipeline changes. `NGage_20261208.rbf`
and the default benches use 32 KiB each for instructions and data. The
N-Gage QD has 16 KiB for instructions and 8 KiB for data. Report cache
sizes and memory waits with simulated results. [Warmed loops can hide
cache misses](sim/cpu/payload-bench/README.md#cache-effects).

Before claiming a change keeps up with the phone, compare the candidate
RBF on MiSTer with the same workloads on the QD. Use
[SPMark04](docs/PROGRESS-LOG.md#2026-12-08-the-branchs-speed-beside-masters-on-the-board-and-in-simulation)
for application throughput and
[QDProbe](docs/PROGRESS-LOG.md#mister-and-n-gage-qd) for individual loops.
