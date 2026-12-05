# MySQL 8.4.8 + Intel oneAPI HWPGO on Granite Rapids

Hardware-sampled profile-guided optimisation (**HWPGO**) applied to MySQL 8.4.8 with the Intel
oneAPI DPC++/C++ compiler, measured under HammerDB TPROC-C on a single-socket Xeon 6975P-C
(Granite Rapids, SNC3, 192 threads).

Everything here is reproducible from this repository: the build scripts, the profile-collection
scripts, the benchmark harness, the collected profiles, the measured results, and the binaries.

---

## Headline result

**The best binary is `ICX + ThinLTO + HWPGO full`, profiled on the `n1c4` cell: 1,038,459 NOPM at
128 virtual users, +15.34% over an otherwise identical `-O3 -march=native` baseline.**

| | NOPM @128 VU | vs base |
|---|---:|---:|
| baseline (`-O3 -march=native`, GNU ld) | 900,307 | — |
| + Intel LLD only | 903,221 | +0.32% |
| + ThinLTO | 936,686 | +4.04% |
| + HWPGO (freq + misp) | 1,025,728 | +13.93% |
| **+ ThinLTO + HWPGO + MIR + CG** | **1,038,459** | **+15.34%** |

Measurement error bar, from the baseline measured twice at opposite ends of a 46-run mirrored
sequence: **1.24% at 128 VU**. Differences above roughly 2% at that rung are real; smaller ones
are not.

## Three findings worth reading before you use this

**1. The win is HWPGO, not the linker and not LTO.** Switching from GNU ld to Intel's bundled LLD,
changing nothing else, is worth **+0.32%** at peak and is slightly *negative* under
over-subscription. ThinLTO on top of it adds +3.7pp. HWPGO adds a further ~+10pp. If you only do
one thing, collect a profile.

**2. MIR + CG *hurts* unless ThinLTO is also on.** Adding the MIR profile and linker call-graph
ordering to plain HWPGO cost 2.9–6.1% at peak in **all five** collection cells tested — a
consistent result well outside the error bar. Combined with ThinLTO it is neutral to mildly
positive (−2.3% … +1.4%). Do not add MIR+CG to a non-LTO build.

**3. Throughput peaks at 128 VU and collapses past it.** Every arm loses 30–35% of absolute
throughput between 128 and 256 VU while CPU busy rises from ~32% to ~84%. That extra CPU is lock
contention, not work. Percentage gains look *larger* past the knee (+15–31%) precisely because a
better binary contends less — but absolute throughput there is far lower. Quote the peak.

## Which binary to pick

See [docs/09-recommendations.md](docs/09-recommendations.md). Short version: the winner depends on
where your load sits relative to the knee.

- At or below peak load → `icxltohwpgofull.n1c4`
- Routinely over-subscribed → `icxhwpgo.n1c8` (+31.2% at 512 VU, 696,713 NOPM vs base 531,599)

## Repository map

| path | contents |
|---|---|
| [docs/01-mysql.md](docs/01-mysql.md) | the database under test, and how it was built |
| [docs/02-hammerdb.md](docs/02-hammerdb.md) | the TPROC-C workload, dataset and driver settings |
| [docs/03-systems.md](docs/03-systems.md) | server and client system information, as collected |
| [docs/04-configs.md](docs/04-configs.md) | server and client workload configuration, annotated |
| [docs/05-build-steps.md](docs/05-build-steps.md) | **every stage step by step** — all compiler/linker flags, HW LBR collection commands, input and output profiles, and the BOLT sequence |
| [docs/06-exact-build-commands.md](docs/06-exact-build-commands.md) | **the exact cmake + make command for each of the 29 binaries**, fully expanded |
| [docs/07-test-architecture.md](docs/07-test-architecture.md) | run and test scripts, and the test architecture |
| [docs/08-results.md](docs/08-results.md) | **full NOPM table, all 23 binaries x 6 VU points, with % vs base** |
| [docs/09-recommendations.md](docs/09-recommendations.md) | the five best arms and when to use each |
| `binaries/` | the five best `mysqld` binaries plus the baseline, gzipped, with md5s |
| `profiles/` | the four collected profiles for each winning cell, so arms can be rebuilt without re-collecting |
| `scripts/server/` | runs on the database host: build, profile generation, server control, dataset |
| `scripts/client/` | runs on the load generator: collection, build chain, benchmark, report |
| `cfg/my-c.cnf` | the MySQL configuration, byte-identical across every arm |
| `results/` | raw per-point measurements and the generated report |

## What this is NOT

This pipeline is **sample-based HWPGO only**. It deliberately contains:

- **no instrumented PGO** — no `-fprofile-generate` / `-fprofile-use` arm
- **no AutoFDO** — that is a GCC feature (`-fauto-profile`, `create_gcov`)
- **no BOLT** — no post-link binary rewriting

Those three belong to the GCC pipeline for the same workload, which is a separate effort. The
reasoning, and where BOLT would fit if added, is in
[docs/05-build-steps.md](docs/05-build-steps.md#what-is-deliberately-absent).

## Toolchain

| component | version |
|---|---|
| Intel oneAPI DPC++/C++ (`icx` / `icpx`) | **2026.2.1** (2026.2.1.20261118) |
| Intel bundled `ld.lld` | LLD 23.1.1 |
| Intel bundled `llvm-profgen` | 23.1.1 |
| MySQL | 8.4.8 from source |
| HammerDB | 4.7 |
| OS (server / client) | Amazon Linux 2023.12 / Ubuntu 26.04.1 |
