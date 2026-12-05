# Recommendations — the five best arms

Ranked from all 23 measured binaries. The five shipped in [`binaries/`](../binaries/), plus the
baseline so that any claim here can be checked rather than taken on trust.

## The five

| rank | arm | 128 VU NOPM | vs base @128 | mean across 6 rungs | pick it when |
|---:|---|---:|---:|---:|---|
| **1** | `icxltohwpgofull.n1c4` | **1,038,459** | **+15.34%** | +16.61% | **general default** — best at the throughput peak |
| **2** | `icxhwpgo.n1c8` | 1,021,638 | +13.48% | **+20.05%** | load routinely **past the knee** — +31.06% at 512 VU |
| **3** | `icxhwpgo.n0c8` | 1,025,728 | +13.93% | +17.19% | second-best over-subscribed behaviour (+24.9% at 1024 VU) |
| **4** | `icxltohwpgofull.n1full` | 1,007,517 | +11.91% | +15.86% | you want a whole-node profile, which is easier to collect in production |
| **5** | `icxhwpgo.n1c4` | 1,016,403 | +12.90% | +15.12% | you want **no ThinLTO** — shortest build, simplest flags |

Error bar at 128 VU is **1.24%**. Ranks 1 and 2 differ by 1.12% at the peak, so at that rung they
are a statistical tie; rank 1 is separable from rank 3 downward. Across the whole ladder rank 2 is
clearly ahead, which is why the ordering depends on your operating point.

## Which one should you actually use

**If you have one choice and a normal operating point: `icxltohwpgofull.n1c4`.** It is the highest
absolute throughput measured anywhere in the campaign, it is at or near the top at every rung
(+11.1% to +21.3%), and it never loses to base.

```
binaries/mysqld-icxltohwpgofull.n1c4.gz
build: ICX + ThinLTO + HWPGO full (freq + misp + MIR + CG), profile collected on
       4 physical cores + their HT siblings on NUMA node 1 (cpus 32-35,128-131)
md5 (uncompressed): 3b92104ad164b8d5ab281f5059bd3ba7
```

**If your server runs over-subscribed, `icxhwpgo.n1c8` instead.** At 512 VU it delivers 696,713
NOPM against the baseline's 531,599 — **+31.06%**, the largest gain anywhere in the campaign — and
it tops the mean column at +20.05%. It gives up 1.7pp at the peak to do it.

```
binaries/mysqld-icxhwpgo.n1c8.gz
build: ICX + HWPGO (freq + misp), no ThinLTO, profile collected on
       8 physical cores + their HT siblings on NUMA node 1 (cpus 32-39,128-135)
md5 (uncompressed): f11f4223a124598efeaa0579fbf410fa
```

## Build recipes worth adopting, independent of which binary you take

1. **Always collect a profile.** HWPGO contributes ~+10pp of the ~+15pp total. The linker
   contributes +0.32% and ThinLTO +3.7pp. If you do one thing, do the profile.
2. **Do not add MIR + CG to a non-LTO build.** It cost 2.9–6.1% in all five cells. Either pair it
   with ThinLTO (where it is neutral to +1.4%) or leave it out.
3. **Collect on a small cell on a middle NUMA node.** `n1c4` (4 cores + siblings, node 1) produced
   the best single binary and the best cell mean. A whole-node profile was 1.1pp worse, and node 0
   was consistently worse than node 1.
4. **Drive the collection run to 80–90% busy *on the cell*.** Ours were 89.1% (freq/misp) and 83.7%
   (MIR). Roughly 2.5 virtual users per vCPU achieves that. Too light records waiting; past
   saturation records lock-spin.
5. **Sample mispredictions at a denser period than frequency.** Taken branches outnumber mispredicts
   ~220:1, so a single shared period under-samples the misp profile by two orders of magnitude. We
   used `period=100003` for frequency and `period=10007` for mispredicts.
6. **Build the profiling binary with `-gline-tables-only -fdebug-info-for-profiling`.** Line tables
   alone yield a profile where 100% of samples belong to no function, and `llvm-profgen` reports
   success anyway.

## Arms to avoid

| arm | why |
|---|---|
| `icxbaselld` | the only negative mean (−0.08%). The linker alone buys nothing and costs 0.6–2.2% past the knee. |
| `icxhwpgofull.n1c4` | +6.11% at peak — the **worst** HWPGO arm, and the clearest case of MIR+CG hurting a non-LTO build. |
| `icxhwpgofull.n0c8` | +7.01% at peak, same reason. |
| `icxltohwpgo.n0c8` | +8.65% at peak; the node-0 16-core cell is the weakest collection cell overall. |

Note that `icxlto` (+4.04%) is not "bad" — it is simply what you get without a profile, and it is
the right reference for judging whether profile collection is worth the operational effort. On this
workload it is worth roughly 10 additional percentage points, so yes.

## Using a shipped binary

```bash
gunzip -c binaries/mysqld-icxltohwpgofull.n1c4.gz > /usr/local/mysql/bin/mysqld
chmod 755 /usr/local/mysql/bin/mysqld
md5sum /usr/local/mysql/bin/mysqld     # compare against binaries/MANIFEST.txt
```

Three requirements before it will run:

- **Intel oneAPI runtime libraries.** These binaries are linked against `libsvml`, `libirc`,
  `libimf` and `libintlc` with an rpath of `/opt/intel/oneapi/compiler/2026.2/lib`. Either install
  oneAPI 2026.2 at that path, or set `LD_LIBRARY_PATH`. Verify with
  `ldd mysqld | grep -i 'not found'` — it should print nothing.
- **`-march=native` on Xeon 6975P-C (Granite Rapids).** These use AVX-512 and AMX instructions and
  will fault on an older or non-Intel CPU. Rebuild from source for a different target.
- **MySQL 8.4.8 support files.** The binary is `mysqld` only; pair it with an 8.4.8 installation.

To rebuild any arm instead of using the shipped binary, the collected profiles are in
[`profiles/`](../profiles/) — one tarball per winning cell containing all four files, so the arm can
be rebuilt **without repeating the collection runs**. See
[06-exact-build-commands.md](06-exact-build-commands.md) for the exact command per arm.
