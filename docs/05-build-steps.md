# Build steps — every stage, step by step

Every command below is the command that was actually run, taken from the scripts in this
repository. Paths are the ones used on the measured systems; `$HOME` is `/home/ec2-user` on the
database host and `/home/ubuntu` on the load generator.

Shared definitions used throughout:

```bash
ONEAPI=/opt/intel/oneapi/compiler/2026.2
CC=$ONEAPI/bin/icx
CXX=$ONEAPI/bin/icpx
LLD=$ONEAPI/bin/compiler/ld.lld            # Intel's bundled LLD, NOT the system lld
PROFGEN=$ONEAPI/bin/compiler/llvm-profgen  # Intel's bundled llvm-profgen (23.1.1)
SRC=$HOME/mysql-8.4.8
PROF=$HOME/hwpgo/profiles-<cell>           # one directory per collection cell
```

## The dependency ladder

The stages are a strict sequence, because each profile is collected from a binary produced by the
previous stage. Nothing here can be parallelised across stages:

```
 Stage 2  build base            ──► the measured baseline
 Stage 2  build base-g          ──► profiling twin (debug info, same codegen)
                                      │
 Stage 4  HW LBR collect  ◄───────────┘  load base-g, dual-event perf record
            │
            ├──► mysql_hwpgo.freq.prof     (frequency / layout)
            └──► mysql_hwpgo.misp.prof     (branch misprediction hints)
                                      │
 Stage 5  build hwpgo    ◄────────────┤   consumes freq + misp
 Stage 5  build hwpgo-g  ◄────────────┘   same + debug info
                                      │
 Stage 6  HW LBR collect ◄────────────┘   load hwpgo-g, single-event perf record
            │
            ├──► mysqld.mir.prof           (machine-IR level profile)
            └──► mysql.mir.cg              (linker call-graph ordering file)
                                      │
 Stage 7  build hwpgofull, ltohwpgo, ltohwpgofull  ◄── consume all four
```

A build that is handed a missing or stale profile silently becomes its own parent. Every
profile-consuming arm in `scripts/server/my-build-icx.sh` therefore gates on each file existing
and being non-empty, and refuses to build otherwise.

---

## Stage 0 — prerequisites (database host)

A stock Amazon Linux 2023 image has no compiler, no cmake, no git and no perf.

```bash
sudo dnf install -y gcc gcc-c++ make cmake ninja-build git bzip2 xz diffutils patch texinfo \
  zlib-devel bison flex ncurses-devel openssl-devel libtirpc-devel rpcgen \
  pkgconf-pkg-config numactl-devel libaio-devel elfutils-libelf-devel \
  protobuf-devel protobuf-compiler python3 perf numactl wget tar
```

Intel oneAPI from Intel's own repository:

```bash
sudo rpm --import https://yum.repos.intel.com/intel-gpg-keys/GPG-PUB-KEY-INTEL-SW-PRODUCTS.PUB
sudo tee /etc/yum.repos.d/oneAPI.repo >/dev/null <<'EOF'
[oneAPI]
name=Intel oneAPI repository
baseurl=https://yum.repos.intel.com/oneapi
enabled=1
gpgcheck=1
repo_gpgcheck=1
gpgkey=https://yum.repos.intel.com/intel-gpg-keys/GPG-PUB-KEY-INTEL-SW-PRODUCTS.PUB
EOF
sudo dnf install -y intel-oneapi-compiler-dpcpp-cpp      # 2026.2.1 at time of writing
```

**Verify the proprietary flags exist before relying on them.** `icx -mllvm -help-hidden` does *not*
list them (it prints four lines), so a help probe gives a false negative. Compile-test instead:

```bash
printf 'int main(){return 0;}\n' > /tmp/t.c; : > /tmp/empty.prof
for f in "-mllvm -unpredictable-hints-file=/tmp/empty.prof" \
         "-mllvm -machine-pseudo-probe-for-profiling=pre-ra" \
         "-mllvm -machine-sample-profile-file=/tmp/empty.prof"; do
  $CC -O3 $f -c /tmp/t.c -o /tmp/t.o && echo "ACCEPTED: $f"
done
```

Confirm the branch events can be sampled at all (see Stage 4 for why the names are raw encodings):

```bash
sudo perf stat -e cycles,branches,branch-misses,cpu/event=0xc4,umask=0x20/u,cpu/event=0xc5,umask=0x00/u \
  -- openssl speed -seconds 2 rsa2048
```

`cpu/event=0xc5,umask=0x00/u` must track `branch-misses` closely; on the measured system it
reported 33,714,531 against 33,764,487.

## Stage 1 — MySQL source

```bash
cd $HOME
wget -O mysql-8.4.8.tar.gz https://dev.mysql.com/get/Downloads/MySQL-8.4/mysql-8.4.8.tar.gz
tar xzf mysql-8.4.8.tar.gz
ls -d mysql-8.4.8/extra/boost/boost_1_84_0      # bundled Boost the build needs
```

## Stage 2 — baseline and its profiling twin

Common cmake arguments, identical for **every** arm. Anything that differs between arms is only
the compile/link flags listed per-arm below; otherwise the comparison would measure configuration
rather than codegen.

```bash
cmake $SRC \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=<prefix> \
  -DCMAKE_C_COMPILER=$CC \
  -DCMAKE_CXX_COMPILER=$CXX \
  -DCMAKE_C_FLAGS="<C flags>" \
  -DCMAKE_CXX_FLAGS="<CXX flags>" \
  -DCMAKE_EXE_LINKER_FLAGS="<exe link flags>" \
  -DCMAKE_SHARED_LINKER_FLAGS="<shared link flags>" \
  -DCMAKE_MODULE_LINKER_FLAGS="<shared link flags>" \
  -DCMAKE_INSTALL_RPATH="$ONEAPI/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$SRC/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc) && sudo make install
```

Four of those deserve explanation:

- `-DFORCE_UNSUPPORTED_COMPILER=ON` — MySQL's cmake does not recognise `IntelLLVM` and stops without it.
- `-DWITH_ZLIB=bundled` — **not optional on AL2023.** The distribution ships zlib 1.2.11 and
  `cmake/zlib.cmake` hard-errors below 1.2.13. zstd 1.5.5 and OpenSSL 3.5.8 clear their minimums, so
  they stay on `system`.
- `-DCMAKE_INSTALL_RPATH=$ONEAPI/lib` — `icx` links `libsvml`/`libirc`/`libimf`/`libintlc`
  dynamically. Without the rpath, `mysqld` only starts in a shell that has sourced `setvars.sh`;
  the benchmark starts it over ssh, where it would not. Applied to **every** arm, not just some.
- `-DWITH_NDB=OFF` on every arm — NDB fails to compile under ThinLTO. Setting it on some arms only
  would turn the arm comparison into a configuration comparison.

### base (the measured baseline)

```bash
PREFIX=/opt/mysql-icx-base
C_FLAGS="-O3 -march=native -mtune=native"
CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20"
EXE_LINK="-Wl,-rpath,$ONEAPI/lib"
```

### base-g (profiling twin — never benchmarked)

```bash
PREFIX=/opt/mysql-icx-base-g
C_FLAGS="-O3 -march=native -mtune=native -gline-tables-only -fdebug-info-for-profiling"
CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -gline-tables-only -fdebug-info-for-profiling"
EXE_LINK="-Wl,-rpath,$ONEAPI/lib"
```

**`-gline-tables-only` ALONE IS NOT ENOUGH, and its failure is silent.** Measured on this system
with oneAPI 2026.2.1:

| flags on the profiled binary | functions in profile | samples in no function |
|---|---:|---:|
| `-gline-tables-only` | 21 | **100.00%** |
| `-gline-tables-only -fdebug-info-for-profiling` | 27 | 0% |
| `-g` | 21 | 0% |
| `-gline-tables-only` + pseudo probes | 47 | 0% |

`llvm-profgen` still exits 0 and writes a plausibly-sized file, so without the second flag the
whole campaign would run on profiles describing nothing. `scripts/server/icx-profgen.sh` hard-fails
if unattributed samples exceed 20%.

Debug info does not change code generation, so the twin is a valid stand-in for its parent while
the measured arm stays exactly what it claims to be.

## Stage 3 — dataset

Driven from the client; builds a 1536-warehouse TPROC-C schema, then makes a pristine "golden"
copy plus an on-disk snapshot. See [02-hammerdb.md](02-hammerdb.md).

```bash
# on the server: tmpfs for the datadir, so storage is not a variable
bash scripts/server/um-dataset2.sh mount
# on the client
BASE_PREFIX=/opt/mysql-icx-base bash scripts/client/ds-build.sh
```

Gate on row counts, not on HammerDB's "complete" message:

```
warehouse=1536  district=15360  order_line=460792093  customer=46080000
```

---

## Stage 4 — HW LBR profile collection, round 1 (freq + misp)

Start the profiling twin pinned to the collection cell, drive load from the client, and record in
steady state. Script: `scripts/client/icx-collect.sh <cell> freqmisp`, which calls
`scripts/server/icx-profgen.sh freqmisp` on the server.

```bash
# server: restore the dataset and start the twin pinned to the cell (example: n1c4)
bash scripts/server/um-dataset2.sh restore                 # DATA_NODE=1
CPUS=32-35,128-131 bash scripts/server/srv-c.sh start /opt/mysql-icx-base-g
```

```bash
# client: drive TPROC-C at a VU count matched to the cell (~2.5 VU per vCPU)
cd $HOME/HammerDB-4.7 && ./hammerdbcli auto <generated .tcl>   # 20 VU for an 8-CPU cell
```

Once HammerDB prints `Rampup complete`, wait ~20 s for steady state, then record **both events in
one session**:

```bash
PID=$(pgrep -f -- "defaults-file=$HOME/hwpgo/my-c.cnf" | head -1)
PMU=cpu    # 'cpu_core' on a hybrid part

LBR_SPEC="$PMU/event=0xc4,umask=0x20,period=100003/uppp"   # BR_INST_RETIRED.NEAR_TAKEN
MISP_SPEC="$PMU/event=0xc5,umask=0x00,period=10007/upp"    # BR_MISP_RETIRED.ALL_BRANCHES

sudo perf record -b \
     -o $PROF/perf_hwpgo.data \
     -e "$LBR_SPEC" \
     -e "$MISP_SPEC" \
     -p "$PID" -- sleep 120

sudo chown "$(id -un):" $PROF/perf_hwpgo.data    # llvm-profgen runs perf script as YOU, not root
```

**Why raw encodings and not the symbolic names.** This host's perf is 6.1.190 (Amazon Linux 2023)
and carries no event table for Granite Rapids, so both `br_inst_retired.near_taken` and
`br_misp_retired.all_branches` are rejected outright — `perf list` knows only the generic
`branches` / `branch-misses` aliases. The architectural EventSel/UMask pairs have been stable
across Intel cores since Skylake:

| event | EventSel | UMask |
|---|---|---|
| `BR_INST_RETIRED.NEAR_TAKEN` | `0xc4` | `0x20` |
| `BR_MISP_RETIRED.ALL_BRANCHES` | `0xc5` | `0x00` |

**The two periods differ deliberately.** Taken branches outnumber mispredicted ones by roughly
220:1 here, so at one shared period the misp profile is two orders of magnitude thinner than the
frequency profile. At `period=10007` the misp profile captured 837,969 samples where a shared
`100003` would have yielded about 84,000. Set `MISP_PERIOD=100003` for a literal single-period
reproduction.

Verify the recording before converting — **without `sudo`**, because perf refuses to read a file it
does not own, and `2>/dev/null` would hide that as "LBR did not engage":

```bash
perf script -i $PROF/perf_hwpgo.data -F event | sort | uniq -c    # expect BOTH events
perf script -i $PROF/perf_hwpgo.data -F brstack | head -1          # expect branch records
```

Measured on cell `n1c4`: 3,539,458 samples on `0xc4` and 837,969 on `0xc5`, with full branch
stacks (`COND`, `IND_CALL`, `RET` and prediction flags).

Convert, once per event — the `--perf-event` filter is what splits the dual-event recording:

```bash
$PROFGEN --binary=/opt/mysql-icx-base-g/bin/mysqld \
         --perfdata=$PROF/perf_hwpgo.data \
         --perf-event="$LBR_SPEC" \
         --output=$PROF/mysql_hwpgo.freq.prof

$PROFGEN --binary=/opt/mysql-icx-base-g/bin/mysqld \
         --perfdata=$PROF/perf_hwpgo.data \
         --perf-event="$MISP_SPEC" \
         --output=$PROF/mysql_hwpgo.misp.prof
```

**Outputs of stage 4** (measured sizes, cell `n1c4`, 89.1% cell busy during the window):

| profile | size | functions | unattributed samples |
|---|---:|---:|---:|
| `mysql_hwpgo.freq.prof` | 1.9 MB | 163,551 | 2.48% |
| `mysql_hwpgo.misp.prof` | 1.8 MB | 163,123 | 3.77% |

## Stage 5 — build the HWPGO arms and the MIR twin

### hwpgo — `ICX + HWPGO (freq + misp)`

```bash
PREFIX=/opt/mysql-icx-hwpgo-<cell>
HWPGO2="-fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof \
        -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof"

C_FLAGS="-O3 -march=native -mtune=native $HWPGO2"
CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 $HWPGO2"
EXE_LINK="-Wl,-rpath,$ONEAPI/lib"
```

`-mllvm -unpredictable-hints-file` is Intel-proprietary; it is not available in upstream Clang.

### hwpgo-g — twin for the MIR collection (never benchmarked)

```bash
PREFIX=/opt/mysql-icx-hwpgo-g-<cell>
C_FLAGS="-O3 -march=native -mtune=native $HWPGO2 -gline-tables-only -fdebug-info-for-profiling"
CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 $HWPGO2 -gline-tables-only -fdebug-info-for-profiling"
```

The MIR profile must come from a binary **already optimised with freq+misp**, which is why this
twin exists rather than reusing `base-g`.

Verify the profile was actually consumed, not warned about and ignored — `icx` treats a bad sample
profile as a warning:

```bash
grep -c -iE 'could not open profile|no profile data available|invalid profile|profile data may be out of date' build.log   # expect 0
readelf -SW /opt/mysql-icx-hwpgo-<cell>/bin/mysqld | awk '$2==".text"{print strtonum("0x" $6)}'
```

`.text` must move relative to base (32,393,977 → 33,998,041 for `n0c4`, +4.95%). A byte-identical
`.text` means the profile did nothing regardless of what the log says.

## Stage 6 — HW LBR profile collection, round 2 (MIR + CG)

Same procedure, now against the `hwpgo-g` twin, single event, and asking `llvm-profgen` for a
machine-IR profile plus a call graph. Script: `icx-collect.sh <cell> mir`.

```bash
CPUS=32-35,128-131 bash scripts/server/srv-c.sh start /opt/mysql-icx-hwpgo-g-<cell>
# ... drive load, wait for Rampup complete ...

MIR_SPEC="$PMU/event=0xc4,umask=0x20,period=100003/uppp"

sudo perf record -b -o $PROF/mysql_mir.perf.data -e "$MIR_SPEC" -p "$PID" -- sleep 120
sudo chown "$(id -un):" $PROF/mysql_mir.perf.data

$PROFGEN --binary=/opt/mysql-icx-hwpgo-g-<cell>/bin/mysqld \
         --perfdata=$PROF/mysql_mir.perf.data \
         --perf-event="$MIR_SPEC" \
         --format text \
         --output=$PROF/mysqld.mir.prof \
         --call-graph-output=$PROF/mysql.mir.cg
```

`--format text` and `--call-graph-output` are what make this rung different from stage 4: the text
profile feeds `-machine-sample-profile-file`, and the call graph feeds the linker's
`--call-graph-ordering-file`.

**Outputs of stage 6** (cell `n1c4`, 83.7% cell busy, 6.96% unattributed):

| artifact | size | contents |
|---|---:|---|
| `mysqld.mir.prof` | 4.4 MB | machine-IR level sample profile |
| `mysql.mir.cg` | 583 KB | **5,729 weighted call-graph edges** |

An empty call graph would make both "full" arms silently identical to their non-full twins, so the
collector fails hard if none is written.

> Note on sampling density: the reference document this work follows used `-c 1000003` for the MIR
> round and recorded that `llvm-profgen` asked for 18.8x more samples. At `period=100003` — ten
> times denser — the MIR profile is 4.4 MB against that document's 387 KB, i.e. this is the denser
> profile the tool was asking for.

## Stage 7 — build the remaining arms

### hwpgofull — `ICX + HWPGO full (freq + misp + MIR + CG)`

```bash
PREFIX=/opt/mysql-icx-hwpgo-full-<cell>
HWPGO4="$HWPGO2 \
        -mllvm -machine-pseudo-probe-for-profiling=pre-ra \
        -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof \
        -ffunction-sections"
CGLD="-Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering"

C_FLAGS="-O3 -march=native -mtune=native $HWPGO4"
CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 $HWPGO4"
EXE_LINK="-fuse-ld=$LLD $CGLD -Wl,-rpath,$ONEAPI/lib"
SHARED_LINK="-fuse-ld=$LLD -Wl,-rpath,$ONEAPI/lib"
```

`--call-graph-ordering-file` is an **LLD-only** feature, so this arm necessarily changes linker as
well as adding MIR+CG. That is why `icxbaselld` exists as a control (see
[07-results.md](07-results.md)): it prices the linker on its own.

### ltohwpgo — `ICX + LTO + HWPGO (freq + misp)`

```bash
PREFIX=/opt/mysql-icx-lto-hwpgo-<cell>
C_FLAGS="-O3 -march=native -mtune=native -flto=thin $HWPGO2"
CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin $HWPGO2"
EXE_LINK="-flto=thin -fuse-ld=$LLD -Wl,--export-dynamic -Wl,-rpath,$ONEAPI/lib"
SHARED_LINK="-flto=thin -fuse-ld=$LLD -Wl,-rpath,$ONEAPI/lib"
```

`-Wl,--export-dynamic` is required for MySQL plugin symbol resolution under LTO.

### ltohwpgofull — `ICX + LTO + HWPGO full` (the winner)

```bash
PREFIX=/opt/mysql-icx-lto-hwpgo-full-<cell>
C_FLAGS="-O3 -march=native -mtune=native -flto=thin $HWPGO4"
CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin $HWPGO4"
EXE_LINK="-flto=thin -fuse-ld=$LLD -Wl,--export-dynamic $CGLD -Wl,-rpath,$ONEAPI/lib"
SHARED_LINK="-flto=thin -fuse-ld=$LLD -Wl,-rpath,$ONEAPI/lib"
```

### ThinLTO without any profile, and the linker control

```bash
# icxlto — ICX + ThinLTO
C_FLAGS="-O3 -march=native -mtune=native -flto=thin"
EXE_LINK="-flto=thin -fuse-ld=$LLD -Wl,--export-dynamic -Wl,-rpath,$ONEAPI/lib"

# icxbaselld — control: base codegen, Intel LLD, nothing else
C_FLAGS="-O3 -march=native -mtune=native"
EXE_LINK="-fuse-ld=$LLD -Wl,-rpath,$ONEAPI/lib"
```

**`ICX + ThinLTO` consumes no profile, so it is built once and shared by all five cells.** Building
it per-cell would produce five byte-identical binaries; reporting their spread would be reporting
noise. The build script refuses a cell tag on the profile-free arms for exactly this reason.

### Driving all of it

```bash
# one arm
TAG=n1c4 PROF_DIR=$HOME/hwpgo/profiles-n1c4 bash scripts/server/my-build-icx.sh icxltohwpgofull
# all five cells end to end, resumable
bash scripts/client/icx-chain.sh
```

---

## What is deliberately absent

### Instrumented PGO

Not built. `icx` supports `-fprofile-generate` / `-fprofile-use`, but MySQL's own supported PGO
path (`cmake/fprofile.cmake`) is GCC-specific — it adds `-fprofile-correction` and
`-fprofile-partial-training`, neither of which exists in `icx` — so an instrumented arm would have
to be hand-rolled and would not be comparable to the GCC pipeline's PGO arm anyway. The sampled
path also needs no instrumented server run, so profiles can be taken from production traffic.

### AutoFDO

Not applicable. AutoFDO is the GCC mechanism (`-fauto-profile` plus `create_gcov`). Its `icx`
counterpart *is* `-fprofile-sample-use`, which is what every HWPGO arm here uses. There is no
separate AutoFDO arm to build.

### BOLT

**Not run, because the tools are not present.** oneAPI 2026.2.1 ships `llvm-objcopy` and
`llvm-profdata` under `$ONEAPI/bin/compiler/`, but **no `llvm-bolt`, no `perf2bolt`, and no
`merge-fdata`**, and none exist elsewhere on the system. Adding BOLT therefore means building
upstream LLVM first. For completeness, the full sequence it would require:

```bash
# 1. Build the BOLT tools from upstream LLVM (not shipped with oneAPI)
git clone --depth 1 -b llvmorg-18.1.3 https://github.com/llvm/llvm-project.git
cmake -G Ninja -S llvm-project/llvm -B build \
      -DLLVM_ENABLE_PROJECTS=bolt -DLLVM_TARGETS_TO_BUILD=X86 \
      -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX=/opt/llvm-bolt-18.1.3
ninja -C build bolt && sudo ninja -C build install-bolt
# installs llvm-bolt, perf2bolt and merge-fdata (one binary under three names)

# 2. Rebuild the arm you intend to rewrite WITH relocations retained.
#    llvm-bolt rejects any input lacking .rela.text, and perf2bolt binds a profile to the exact
#    ELF it was recorded against -- so this must be its own prefix, never the measured arm.
EXE_LINK="... -g -Wl,-q"            # -Wl,-q retains relocations; -g does not change codegen
readelf -SW mysqld | grep -c '\.rela\.text'     # must be >= 1

# 3. Record LBR against THAT binary, under load, exactly as in Stage 4
sudo perf record -b -o bolt.data -e "$LBR_SPEC" -p "$PID" -- sleep 120

# 4. Convert perf.data to BOLT's format
/opt/llvm-bolt-18.1.3/bin/perf2bolt -p bolt.data -o mysqld.fdata /path/to/mysqld-q

# 5. Rewrite
/opt/llvm-bolt-18.1.3/bin/llvm-bolt /path/to/mysqld-q -o mysqld.bolt \
    -data=mysqld.fdata \
    -reorder-blocks=ext-tsp -reorder-functions=hfsort+ -split-functions -split-all-cold \
    -icf=1 -dyno-stats
readelf -SW mysqld.bolt | grep -c '\.note\.bolt_info'   # sanity: a rewritten binary is marked
```

Two cautions if you do add it. BOLT and the `MIR + CG` arms are **competing** mechanisms — both
reorder code using a hardware profile, one at link time via the linker's call-graph ordering and
one after link by rewriting — so stacking them is not additive and should be measured, not assumed.
And in the companion GCC campaign for this workload, BOLT on top of PGO+LTO was neutral to
negative depending on the machine, so it should not be treated as free upside.
