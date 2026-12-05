# System information

Two hosts: a database server (the system under test) and a separate load generator. Both are
AWS EC2 instances on Intel Xeon 6975P-C (Granite Rapids), in the same availability zone and subnet.

## Database host — the system under test

| | value |
|---|---|
| instance type | **`r8i.metal-48xl`** (bare metal) |
| CPU | **Intel(R) Xeon(R) 6975P-C** |
| sockets / cores / threads | **1 / 96 / 192** (2 threads per core) |
| max frequency | 3900 MHz |
| **NUMA nodes** | **3** — sub-NUMA clustering (SNC3) enabled on a single socket |
| L3 cache | **480 MiB, reported as 1 instance** (not per-SNC-node) |
| memory | **1511 GiB** total, ~516 GiB per NUMA node |
| OS | Amazon Linux 2023.12.20261127 |
| kernel | 6.18.62-127.181.amzn2023.x86_64 |
| microcode | `0x1000434` |
| frequency driver / governor | `intel_pstate` / **performance** |
| transparent hugepages | `madvise` |
| `numa_balancing` | 1 |
| root volume | 1.3 TB NVMe |
| datadir | **tmpfs**, 756 GiB at `/mnt/ramdisk` |
| login account | `ec2-user` |

### NUMA topology

This layout is what the five profile-collection cells are carved out of. HyperThread siblings are
**cpu N and cpu N+96** — verified from `/sys/devices/system/cpu/cpuN/topology/thread_siblings_list`,
not assumed.

```
node 0 cpus: 0-31,96-127      size 515831 MB
node 1 cpus: 32-63,128-159    size 516036 MB
node 2 cpus: 64-95,160-191    size 516061 MB
```

### CPU features relevant to this work

`avx512f avx512dq avx512bw avx512vl avx512vnni avx512_bf16 avx512_fp16 avx512vbmi avx512vbmi2`,
`amx_tile amx_bf16 amx_int8`, `arch_lbr` (**architectural LBR — this is what makes hardware
sampling possible**), `intel_pt`, `cat_l3 cat_l2 cdp_l3 cdp_l2 mba rdt_a` (RDT), `ibt`, `hwp`.

Notably **absent**: `rtm` (no TSX).

### Toolchain on the database host

| component | version | path |
|---|---|---|
| Intel oneAPI DPC++/C++ | **2026.2.1** (2026.2.1.20261118) | `/opt/intel/oneapi/compiler/2026.2/bin/icx`, `icpx` |
| Intel bundled LLD | **LLD 23.1.1** | `.../bin/compiler/ld.lld` |
| Intel bundled llvm-profgen | **23.1.1** | `.../bin/compiler/llvm-profgen` |
| llvm-objcopy, llvm-profdata | 23.1.1 | `.../bin/compiler/` |
| `llvm-bolt`, `perf2bolt`, `merge-fdata` | **NOT SHIPPED** by oneAPI, and not present on the system | — |
| perf | 6.1.190-237.446.amzn2023 | `/usr/bin/perf` |
| gcc (bootstrap only) | 11.5.0 | `/usr/bin/gcc` |

The perf version matters: 6.1's event tables predate Granite Rapids, so the symbolic branch-event
names are rejected and raw EventSel/UMask encodings are required. See
[05-build-steps.md](05-build-steps.md#stage-4--hw-lbr-profile-collection-round-1-freq--misp).

## Load generator — the client

| | value |
|---|---|
| instance type | **`r8i.24xlarge`** |
| CPU | Intel(R) Xeon(R) 6975P-C |
| sockets / cores / threads | 1 / 48 / **96** |
| NUMA nodes | 2 |
| memory | 743 GiB |
| OS | Ubuntu 26.04.1 LTS |
| kernel | 7.0.0-1018-aws |
| perf | 7.0.14 |
| Tcl | 8.6.17 |
| HammerDB | **4.7** |
| `libmysqlclient` for `mysqltcl` | **21.2.46** (soname 21 = MySQL 8.0, *not* the 8.4 the server runs) |
| login account | `ubuntu` |

The client is deliberately a separate machine so that the load generator's CPU cost is not charged
to the system under test.

## Network between them

Same availability zone, same subnet, private addressing.

```
rtt min/avg/max/mdev = 0.636/0.672/0.705/0.017 ms   (10 pings)
```

**Treat that as a warning, not a specification.** Same-AZ placement is not enough to saturate this
server: at the throughput peak (128 VU) the database host runs only ~32% busy because it is waiting
on the client. Driving more virtual users raises CPU to ~85% but *reduces* throughput, because the
additional CPU is lock contention rather than work. This is a property of the workload and the
round-trip time, not a misconfiguration — but it means every gain reported here is measured on a
partly idle server and is likely understated relative to a fully CPU-bound setup.

Client CPU during measurement is only 1–3.5%, so the load generator is never the bottleneck.

## Instance-lifecycle caveat for anyone reproducing this

The pair used here was subject to an account-level idle-shutdown policy that stops instances after
~50 minutes of low CPU. Three stops occurred during the campaign. Consequences worth knowing:

- **Public IPs churn on every stop/start** (five different server addresses over the campaign).
  Private addresses never change, so drive everything from the private IP.
- **A stop destroys tmpfs**, taking the 198 GiB datadir and golden copy with it. The on-disk
  snapshot is the only survivor; refilling RAM from it takes ~9.5 minutes.
- `scripts/server/install-survival.sh` installs two systemd units that make a host self-recover:
  `hwpgo-keepalive.service` (holds the box at ~25% CPU with `nice 19` workers, and *pauses itself*
  during measured runs via a flag file with a 20-minute staleness TTL) and `hwpgo-dataset.service`
  (remounts tmpfs and refills the golden from the snapshot at boot).
- All measured results survived every stop, because binaries, profiles and per-arm results live on
  the EBS root and the benchmark driver banks a completion marker per arm.
