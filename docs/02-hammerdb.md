# The workload — HammerDB 4.7 TPROC-C

## What TPROC-C is

**TPROC-C** is HammerDB's OLTP workload, derived from the TPC-C specification. It is *TPC-C-like*
but **not** an audited, publishable TPC-C result — HammerDB uses the name TPROC-C precisely to make
that distinction. Nothing here is a TPC benchmark result and must not be presented as one.

It models a wholesale supplier: a set of warehouses, each with 10 districts and 3,000 customers per
district, and five transaction types mixed to a fixed ratio:

| transaction | share | character |
|---|---:|---|
| New-Order | 45% | read-write, the throughput-defining transaction |
| Payment | 43% | read-write, short |
| Order-Status | 4% | read-only |
| Delivery | 4% | read-write, batch |
| Stock-Level | 4% | read-only, heavier scan |

**NOPM** = New Orders Per Minute, the headline metric — it counts only the New-Order transactions.
HammerDB also reports TPM (all transactions per minute); NOPM is the figure used throughout this
repository.

## Why this workload for compiler work

TPROC-C is a good HWPGO target and a poor I/O benchmark, which is exactly what we want here:

- The transaction mix is **fixed and repeatable**, so a profile collected on one run describes the
  next run. Sample-based FDO depends on that stability.
- It is **branch- and call-heavy** rather than compute-heavy: no meaningful vectorisation
  opportunity, so gains come from layout, inlining and branch prediction — the things HWPGO affects.
- With the dataset in tmpfs and the buffer pool sized to hold it, **storage is removed from the
  measurement**, so throughput differences are attributable to code.

Its main limitation on this system is that it is **latency-bound before it is CPU-bound**: at the
throughput peak the server is only ~32% busy, waiting on the client across a 0.67 ms network. See
[08-results.md](08-results.md) for what that does to the numbers.

## Dataset

| | value |
|---|---|
| warehouses | **1536** |
| datadir size | ~198 GiB (202,404 MB measured) |
| location | tmpfs at `/mnt/ramdisk/mysqldata` |
| golden copy | second 198 GiB copy on tmpfs, restored before every arm |
| disk snapshot | 198 GiB on the EBS root — the only copy that survives a host stop |

Row counts, which are the gate that the build actually succeeded (HammerDB's "complete" message is
not sufficient):

```
warehouse  = 1,536
district   = 15,360          (10 per warehouse)
order_line = 460,792,093
customer   = 46,080,000      (30,000 per warehouse)
```

Build it with:

```bash
bash scripts/server/um-dataset2.sh mount                       # server: tmpfs
BASE_PREFIX=/opt/mysql-icx-base bash scripts/client/ds-build.sh  # client: schema + golden + snapshot
```

The loader runs with `CPUS=all MEMNODE=all` deliberately — it is throughput-bound, and placement
only matters when measuring.

### Why the golden copy exists

Every measured arm starts from **byte-identical data**. Before each arm the datadir is wiped and
restored from the golden copy:

```bash
bash scripts/server/um-dataset2.sh restore-il    # numactl --interleave=all, ~62 s for 198 GiB
```

`restore-il` (interleaved) is the correct mode for a whole-box measurement. The single-node
`restore` mode builds `numactl --cpunodebind=$N --preferred=$N`, and `--preferred` accepts only one
node — so passing `all` makes numactl reject the command line *after* the datadir has been wiped,
and the script exits 0 with an **empty datadir**. Every arm would then measure an empty database at
impressive speed. `scripts/client/icx-bench.sh` selects the mode correctly and additionally gates
on the restored datadir exceeding 100,000 MB.

## Driver settings

HammerDB 4.7 runs on the client. Templates are in `scripts/client/*.tcl.in`, filled in per run.

```tcl
dbset db mysql
dbset bm TPC-C
diset connection mysql_host <server private IP>
diset connection mysql_port 3306
diset tpcc mysql_user root
diset tpcc mysql_pass mysql
diset tpcc mysql_dbase tpcc
diset tpcc mysql_driver timed
diset tpcc mysql_rampup 2            # minutes
diset tpcc mysql_duration 3          # minutes
diset tpcc mysql_allwarehouse true
diset tpcc mysql_timeprofile true
diset tpcc mysql_keyandthink false   # no think time: drive the server as hard as the VUs allow
vuset logtotemp 1
vuset unique 1
```

`mysql_keyandthink false` matters: with think time enabled, each virtual user idles between
transactions and the VU count stops being a measure of offered load.

Schema build uses `mysql_count_ware 1536`, `mysql_num_vu 64`, `mysql_storage_engine innodb`,
`mysql_partition false`.

### One virtual-user point per process

`point.tcl.in` runs exactly one VU count per `hammerdbcli` invocation, rather than looping inside
one process. Two measured reasons:

1. `mysql_rampup` is baked into the driver script at `loadscript` time, so a per-point rampup needs
   a per-point load — cleanest as a per-point process.
2. `vudestroy` of ~1000 virtual users costs many minutes of idle wall clock and can hang long after
   every result is already on disk. Ending the process drops all connections at once, and the
   result line is printed before teardown, so teardown cannot affect the measurement.

## The HammerDB 4.7 client-library trap

HammerDB 4.7 ships a prebuilt `mysqltcl` linked against **`libmysqlclient.so.21`** (the MySQL 8.0
client library) and bundles no copy of it. Every run dies at load time with:

```
couldn't load file ".../libmysqltcl3.052.so": libmysqlclient.so.21:
cannot open shared object file: No such file or directory
```

A newer library is **not** a substitute, and this is worth stating because the substitution looks
reasonable and fails late. Ubuntu 26.04 ships `libmysqlclient.so.24` (MySQL 8.4); presenting it as
`.so.21` through a symlink gets you:

```
version `libmysqlclient_21.0' not found (required by .../libmysqltcl3.052.so)
```

because the symbols are version-tagged. The server's own 8.4 build has soname 24 as well, so it
cannot supply this either. **Only a real soname-21 library works.**

`scripts/client/hdblib.sh` fetches one from MySQL's own apt pool into `$HOME/hdblib` (which
`env.sh` places on `LD_LIBRARY_PATH`), installs nothing system-wide, touches nothing on the
database host, and gates by actually loading `mysqltcl`:

```bash
bash scripts/client/hdblib.sh
#   fetching libmysqlclient21 8.0.46-1ubuntu24.04 (from the noble pool)
#   gate passed: HammerDB's mysqltcl loads
```
