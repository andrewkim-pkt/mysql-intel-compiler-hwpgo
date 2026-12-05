# Test architecture, run scripts and test scripts

## The architecture

Two hosts, with a strict division of responsibility: **the client orchestrates, the server is only
ever the system under test.**

```
 ┌───────────────────────── LOAD GENERATOR (client, r8i.24xlarge, ubuntu) ─────────────────────────┐
 │                                                                                                │
 │  icx-chain.sh ──────── drives the whole profile+build ladder, resumable                        │
 │       │                                                                                        │
 │       ├─► icx-collect.sh <cell> freqmisp|mir   one cell's PMU collection                       │
 │       │        ├─ restore dataset, start the profiling twin pinned to the cell  ───────────┐   │
 │       │        ├─ run HammerDB at the cell's VU count                                      │   │
 │       │        ├─ wait for "Rampup complete", +20s                                         │   │
 │       │        └─ trigger icx-profgen.sh ON THE SERVER ─────────────────────────────────┐  │   │
 │       │                                                                                 │  │   │
 │       └─► my-build-icx.sh <arm>  (invoked over ssh) ────────────────────────────────┐   │  │   │
 │                                                                                     │   │  │   │
 │  icx-bench.sh <phase>  ── mirrored VU ladder, resumable, one server start per arm    │   │  │   │
 │       ├─ per arm: stop → restore golden → start → sweep every VU → stop             │   │  │   │
 │       └─ samples its own CPU (cpusample-loop.sh)                                    │   │  │   │
 │                                                                                     │   │  │   │
 │  icx-report.sh  ── per-point NOPM + busy%, then the summary table                    │   │  │   │
 └─────────────────────────────────────────────────────────────────────────────────────┼───┼──┼───┘
                                        ssh (private IP, client-generated key)         │   │  │
 ┌──────────────────────────── DATABASE HOST (server, r8i.metal-48xl, ec2-user) ───────┼───┼──┼───┐
 │                                                                                     ▼   ▼  ▼   │
 │  my-build-icx.sh    builds one arm, gates on profiles + consumption + clean-env start           │
 │  icx-profgen.sh     perf record (raw LBR encodings) + llvm-profgen, gates on attribution        │
 │  srv-c.sh           mysqld lifecycle, scoped by --defaults-file, numactl placement              │
 │  um-dataset2.sh     tmpfs mount, golden copy, per-arm restore, disk snapshot                    │
 │  cpusample-all.sh   per-CPU /proc/stat every 5s for the whole arm                               │
 │  keepalive.sh       idle-shutdown defence, self-pausing during measurement                      │
 └─────────────────────────────────────────────────────────────────────────────────────────────────┘
```

Three properties this buys:

- **The load generator's CPU cost is never charged to the system under test.** HammerDB runs on a
  separate machine; the server's `/proc/stat` is sampled independently.
- **Every long job is resumable.** The chain banks a marker per step, the benchmark banks a marker
  per arm. A lost host costs the step in flight, not the campaign — which mattered, because the pair
  was stopped three times mid-campaign by an idle-shutdown policy.
- **Both sides' CPU is recorded for every point**, so a result can be read together with how busy
  the server actually was. That is what revealed the throughput knee.

## Run scripts

### `icx-chain.sh` — profile and build everything

```bash
bash scripts/client/icx-chain.sh                      # all five cells
CELLS="n1c4 n1full" bash scripts/client/icx-chain.sh  # selected cells
```

Per cell, a strict seven-step sequence (each step drops `chain-state/<cell>.<step>`):

```
1. collect freqmisp     load icxbase-g       → freq.prof + misp.prof
2. build  icxhwpgo      consumes freq+misp
3. build  icxhwpgo-g    same codegen + debug info
4. collect mir          load icxhwpgo-g      → mir.prof + mir.cg
5. build  icxhwpgofull        freq+misp+MIR+CG
6. build  icxltohwpgo         ThinLTO+freq+misp
7. build  icxltohwpgofull     ThinLTO+freq+misp+MIR+CG
```

It ends with an integrity check that is the reason to trust the five-cell comparison at all:
**distinct md5 count per arm across the cells.** If two cells produced byte-identical binaries, the
five-cell question would have been answered by measuring the same thing five times. Measured
result: 5/5 distinct for each of the four profile-consuming arms.

### `icx-bench.sh` — the mirrored VU ladder

```bash
cd $HOME/hwpgo-client && source env.sh
ARMS="$ICX_ARMS_SCREEN" VUS="32 64 128 256 512 1024" bash icx-bench.sh ladder
```

**Mirrored** is the whole reason this is not just a loop. Pass A walks the arm list in order, pass B
walks it reversed, so slow drift in box state — page cache, NUMA placement after dozens of
restores, ambient temperature — lands symmetrically on both ends of the list instead of penalising
whichever arm happened to run last. The baseline therefore appears **first and last**, and the gap
between its two measurements is the campaign's own error bar.

Per arm:

```
stop mysqld → restore golden (restore-il, ~62 s) → gate datadir > 100,000 MB
→ start mysqld (CPUS=all MEMNODE=all) → gate on md5 line
→ for each VU: pause server keepalive, run one point, record result, drain connections
→ stop sampler, fetch server CPU samples, stop mysqld → bank <tag>.done
```

**One server start per arm, all VU points inside it.** A restore is a 198 GiB tmpfs-to-tmpfs copy,
so doing one per point would add hours of pure copying and — worse — re-roll NUMA page placement
between points of the same arm, turning a VU ladder into a ladder plus a placement lottery.

### `icx-collect.sh` — one cell's PMU collection

```bash
bash scripts/client/icx-collect.sh n1c4 freqmisp
bash scripts/client/icx-collect.sh n1c4 mir
```

The five cells, with HyperThread siblings paired as cpu N / cpu N+96:

| cell | CPUs | node | physical cores | collection VU |
|---|---|---:|---:|---:|
| `n0c4` | `0-3,96-99` | 0 | 4 | 20 |
| `n0c8` | `0-7,96-103` | 0 | 8 | 40 |
| `n1c4` | `32-35,128-131` | 1 | 4 | 20 |
| `n1c8` | `32-39,128-135` | 1 | 8 | 40 |
| `n1full` | `32-63,128-159` | 1 | 32 | 160 |

## Test / verification scripts and their gates

The gates matter more than the scripts, because in this pipeline **nearly every failure mode is
silent** — a wrong result rather than an error. Each of these was added in response to a real
failure observed during the campaign.

| gate | lives in | catches |
|---|---|---|
| profile exists and is non-empty | `my-build-icx.sh` | an arm silently built as its own parent |
| zero profile complaints in the build log | `my-build-icx.sh` | `icx` warning about a bad profile and ignoring it — it is a warning, not an error |
| `.text` size differs from base | `my-build-icx.sh` | a profile that was accepted but changed nothing |
| clean-environment `mysqld --version` | `my-build-icx.sh` | a missing oneAPI rpath, which only shows up when the benchmark starts mysqld over ssh |
| cell tag refused on profile-free arms | `my-build-icx.sh` | building ThinLTO five times and reporting the spread as a cell effect |
| `.debug_line` present on the profiled binary | `icx-profgen.sh` | sampling a binary `llvm-profgen` cannot attribute |
| **unattributed samples < 20%** | `icx-profgen.sh` | the `-gline-tables-only`-alone trap: a plausible 362-byte profile describing *nothing*, written with exit code 0 |
| both events present in the recording | `icx-profgen.sh` | a dual-event record that silently captured one |
| branch stacks non-empty | `icx-profgen.sh` | LBR not engaging |
| cell busy% reported, warn <50% / >95% | `icx-profgen.sh` | a profile weighted to waiting, or to lock-spin |
| call graph non-empty | `icx-profgen.sh` | both "full" arms silently identical to their non-full twins |
| datadir > 100,000 MB after restore | `icx-bench.sh`, `icx-collect.sh` | `numactl --preferred=all` rejecting the command line *after* the datadir was wiped, leaving an empty database measured at impressive speed |
| row counts after schema build | `ds-build.sh` | a short dataset |
| `mysqltcl` actually loads | `hdblib.sh` | the soname-21 client-library trap |
| distinct md5 per arm per cell | `icx-chain.sh` | five cells that produced the same binary |
| **base-vs-base spread** | `icx-report.sh` | claiming a ranking finer than the measurement noise |

### `icx-report.sh` — turning points into a table

```bash
BASEARM=icxbase bash scripts/client/icx-report.sh $HOME/hwpgo-client/bench-ladder
```

For each point it computes NOPM and the busy share **over the measured window only** — between
HammerDB's `Rampup complete` and `System achieved` — from the 5-second `/proc/stat` samples on both
hosts, so ramp-up and teardown are excluded. Arms and VU points are derived from the run rather
than hardcoded, and it prints a warning naming how many points ran under 60% busy, because an idle
server understates every gain.

## Reproducing from scratch

```bash
# 0. server prerequisites and oneAPI
bash scripts/server/prereqs.sh
# ... oneAPI install, see docs/05-build-steps.md stage 0

# 1. client prerequisites: HammerDB 4.7 + the soname-21 client library
bash scripts/client/hdblib.sh

# 2. idle-shutdown protection on both hosts (optional but recommended)
bash scripts/server/install-survival.sh

# 3. baseline, its profiling twin, and the profile-free arms
bash scripts/server/my-build-icx.sh icxbase
bash scripts/server/my-build-icx.sh icxbase-g
bash scripts/server/my-build-icx.sh icxbaselld
bash scripts/server/my-build-icx.sh icxlto

# 4. dataset
bash scripts/server/um-dataset2.sh mount
BASE_PREFIX=/opt/mysql-icx-base bash scripts/client/ds-build.sh

# 5. all five cells: collect profiles, build the 20 per-cell arms
bash scripts/client/icx-chain.sh

# 6. measure
cd $HOME/hwpgo-client && source env.sh
ARMS="$ICX_ARMS_SCREEN" VUS="32 64 128 256 512 1024" bash icx-bench.sh ladder

# 7. report
BASEARM=icxbase bash icx-report.sh $HOME/hwpgo-client/bench-ladder
```

Expect roughly 3.5 hours for step 5 and 29 hours for step 6 at 46 mirrored runs.
