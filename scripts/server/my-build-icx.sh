#!/bin/bash
# Build one MySQL 8.4.8 ICX HWPGO arm. Runs ON the database host (AL2023, oneAPI 2026.2.1).
#
# Recipe source: MYSQL_HWPGO_Build_Commands_Reference_V3.docx, the ICX half. Flags are kept
# verbatim from that document except where noted under DELIBERATE DEVIATIONS below.
#
#   SIX MEASURED ARMS                                     doc's reference NOPM (2025.3, other box)
#     icxbase           -O3 -march=native                        149,982   --
#     icxlto            + ThinLTO                                151,093   +0.7%
#     icxhwpgo          + freq + misp                            179,379   +19.6%
#     icxhwpgofull      + freq + misp + MIR + CG                 182,005   +21.3%
#     icxltohwpgo       + ThinLTO + freq + misp                  186,801   +24.5%
#     icxltohwpgofull   + ThinLTO + freq + misp + MIR + CG       187,547   +25.0%
#
#   TWO PROFILING TWINS, never benchmarked
#     icxbase-g         icxbase   + -gline-tables-only   -> input for freq.prof + misp.prof
#     icxhwpgo-g        icxhwpgo  + -gline-tables-only   -> input for mir.prof + mir.cg
#
# WHY THE TWINS EXIST. llvm-profgen needs debug info to attribute samples to source, and the doc
# says so twice ("requires -gline-tables-only for profiling binary"). Rather than put debug info
# on the measured arms, each profiled stage gets its own twin at the same codegen. Debug info does
# not change code generation, so the twin is a valid stand-in for its parent -- and the measured arm
# stays exactly what the doc describes. This mirrors the baseline-g/pgoltoq split in the gcc
# pipeline next door.
#
# -gline-tables-only IS NOT ENOUGH, AND ITS FAILURE IS SILENT. Measured on this box with oneAPI
# 2026.2.1, a profile generated from a -gline-tables-only binary attributes NOTHING:
#
#   flags on the profiled binary                     funcs  samples in no function
#   -gline-tables-only              (the doc)          21        100.00%
#   -gline-tables-only -fdebug-info-for-profiling      27          0%
#   -g                                                 21          0%
#   -gline-tables-only + pseudo probes                 47          0%
#
# llvm-profgen still exits 0 and still writes a file of a plausible size, so the whole campaign
# would have run on profiles describing nothing and reported the result as a null. Intel's own
# hwpgo-companion emits -gline-tables-only and -fdebug-info-for-profiling together, which is what
# the twins do below. Pseudo probes attribute even more functions, but they are deliberately NOT
# used here: they change codegen and the consuming build would have to opt in too, which is not the
# recipe the document specifies for freq/misp.
#
# THE PROFILE CHAIN IS A LADDER, NOT A SET. Each rung needs the one below it:
#   icxbase-g  --load--> perf (dual event) --> freq.prof + misp.prof
#   icxhwpgo-g --load--> perf (NEAR_TAKEN)  --> mir.prof + mir.cg
# so the arms cannot be built in parallel, and an arm built against a missing or stale profile is
# silently just its parent. Every profile-consuming arm below gates on file existence AND on the
# compiler having reported the profile as read.
#
# DELIBERATE DEVIATIONS from the document, all of them for comparability or for this box:
#
#   1) -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF on EVERY arm. The doc sets these only on the LTO arms
#      (where NDB fails to compile). Setting them on some arms and not others would make the arm
#      comparison a configuration comparison, which is the one thing that cannot be allowed. Off
#      everywhere; NDB is not in the measured path either way.
#
#   2) rpath to the oneAPI runtime on EVERY arm. The doc sets CMAKE_INSTALL_RPATH only on the two
#      "full" arms. But icx links libsvml/libirc/libimf dynamically, so without rpath a binary only
#      starts in a shell that has sourced setvars.sh -- and the benchmark starts mysqld over ssh,
#      where it would not. Same reasoning as 1): identical on all arms or it is not a comparison.
#
#   3) -Wl,--call-graph-ordering-file goes in the LINKER flags, not in CMAKE_C_FLAGS. The doc puts
#      it in the compile flags, where the driver passes it through to the link but also warns
#      "argument unused during compilation" on every one of ~2000 translation units. Same flag
#      reaches the same linker; only the log noise differs.
#
#   4) -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF, which the doc does not mention. Neither is in the
#      measured path and together they are a large share of build time.
#
#   6) -DWITH_ZLIB=bundled, where the doc says system. Not a choice: Amazon Linux 2023 ships zlib
#      1.2.11 and MySQL 8.4.8's cmake/zlib.cmake hard-errors below 1.2.13, telling you to use the
#      bundled copy. Checked the rest of the same family rather than discovering them one build at
#      a time -- zstd 1.5.5 and OpenSSL 3.5.8 both clear their minimums, so they stay on system,
#      and lz4/ICU were never installed so MySQL was always going to bundle those.
#
#   5) The compiler is 2026.2.1, not the doc's 2025.3 (akim: "download latest intel compiler").
#      All three Intel-proprietary -mllvm flags were compile-tested as ACCEPTED on 2026.2.1 before
#      this script was written. Consequence, stated plainly: our absolute NOPM is NOT comparable to
#      the doc's column. Only our own icxbase is a valid reference for our own arms.
set -uo pipefail

ARM=${1:?icxbase|icxbase-g|icxbaselld|icxlto|icxhwpgo|icxhwpgo-g|icxhwpgofull|icxltohwpgo|icxltohwpgofull}

# TAG names the PMU-profile collection cell an arm's profiles came from, and is appended to both the
# install prefix and the default profile directory. Five cells are measured in this campaign -- 8 and
# 16 CPUs on node 0, 8/16/64 on node 1 -- and the same arm built against two of them is two different
# binaries that must not overwrite each other. Empty TAG means the profile-free arms, which have no
# cell: icxbase, icxbase-g and icxlto are built once and shared by every group.
#
#   TAG=n0c4 my-build-icx.sh icxhwpgo   -> /opt/mysql-icx-hwpgo-n0c4, profiles from profiles-n0c4/
#
# ICX + ThinLTO IS DELIBERATELY NOT PER-CELL. It consumes no profile, so building it once per cell
# would produce five identical binaries and five identical measurements. It is built once as icxlto.
TAG=${TAG:-}
ONEAPI=${ONEAPI:-/opt/intel/oneapi/compiler/2026.2}
CC=$ONEAPI/bin/icx
CXX=$ONEAPI/bin/icpx
LLD=$ONEAPI/bin/compiler/ld.lld
SRC=${HWPGO_HOME:-$HOME}/mysql-8.4.8
DIR=${HWPGO_HOME:-$HOME}/hwpgo-icx
# Profiles live beside the SERVER scripts in ~/hwpgo, NOT under this script's own ~/hwpgo-icx
# build/log directory. icx-collect.sh writes them to $SRV_DIR/profiles-<cell> (= ~/hwpgo/profiles-*),
# and when these two defaults disagreed the build gate correctly refused to build -- which is the
# good outcome, but it cost a chain restart. One default, matching the collector.
PROF_DIR=${PROF_DIR:-${HWPGO_HOME:-$HOME}/hwpgo/profiles${TAG:+-$TAG}}
BLD=${HWPGO_HOME:-$HOME}/build-icx-$ARM${TAG:+-$TAG}
JOBS=${JOBS:-$(nproc)}

FREQ=$PROF_DIR/mysql_hwpgo.freq.prof
MISP=$PROF_DIR/mysql_hwpgo.misp.prof
MIR=$PROF_DIR/mysqld.mir.prof
CG=$PROF_DIR/mysql.mir.cg

mkdir -p "$DIR" "$PROF_DIR"

for t in "$CC" "$CXX" "$LLD"; do
  [ -x "$t" ] || { echo "FAIL: $t is missing. Is oneAPI installed at $ONEAPI?"; exit 1; }
done
[ -d "$SRC" ] || { echo "FAIL: no MySQL source at $SRC"; exit 1; }

# A profile that does not exist, or is empty, must stop the build rather than produce a mislabelled
# arm that is really just its parent.
need() {
  for f in "$@"; do
    [ -s "$f" ] || { echo "FAIL: arm $ARM needs $f, which is missing or empty."; \
                     echo "      Collect it first -- see the stage table in README.md."; exit 1; }
    printf '    profile %-34s %s\n' "$(basename "$f")" "$(du -h "$f" | cut -f1)"
  done
}

# The baseline recipe, identical for every arm. Anything added below is the arm's definition.
BASE_C="-O3 -march=native -mtune=native"
BASE_CXX="-O3 -march=native -mtune=native -std=gnu++20"
# The debug recipe for the two profiling twins. Both flags, for the reason measured in the header:
# line tables alone produce a profile in which 100% of samples belong to no function.
PROFDBG="-gline-tables-only -fdebug-info-for-profiling"
HWPGO2="-fprofile-sample-use=$FREQ -mllvm -unpredictable-hints-file=$MISP"
HWPGO4="$HWPGO2 -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$MIR -ffunction-sections"
CGLD="-Wl,--call-graph-ordering-file=$CG -Wl,--no-warn-symbol-ordering"
# Deviation 2: every arm, not just the "full" ones.
# Verified on this box: libsvml / libirc / libimf / libintlc / libiomp5 all live directly in
# $ONEAPI/lib. The clang resource directory ($ONEAPI/lib/clang/23/lib/...) holds only the sanitizer
# and builtins archives, which an -O3 build does not load at runtime, so it is deliberately not here.
RPATH="-Wl,-rpath,$ONEAPI/lib"
LTOC="-flto=thin"
LTOLD="-flto=thin -fuse-ld=$LLD -Wl,--export-dynamic"

EXTRA_C=""; EXTRA_CXX=""; EXTRA_LD=""; EXTRA_SHLD=""
MEASURED=yes

case "$ARM" in
  icxbase)
    PREFIX=/opt/mysql-icx-base
    ;;
  icxbase-g)
    PREFIX=/opt/mysql-icx-base-g; MEASURED=no
    EXTRA_C="$PROFDBG"; EXTRA_CXX="$PROFDBG"
    ;;
  icxbaselld)
    # CONTROL ARM, not in the reference document. The document's arms change TWO things at once:
    # every ThinLTO arm and every CG arm also switches from GNU ld to Intel's bundled lld, because
    # --call-graph-ordering-file is an lld-only feature and ThinLTO needs lld here as well. So a
    # "ThinLTO +0.7%" or a "full vs non-full +1.7pp" is really "LTO and a linker change" or
    # "MIR+CG and a linker change". This arm is icxbase with NOTHING changed but the linker, which
    # is the only way to price the linker on its own and subtract it from the others.
    PREFIX=/opt/mysql-icx-base-lld
    EXTRA_LD="-fuse-ld=$LLD"; EXTRA_SHLD="-fuse-ld=$LLD"
    ;;
  icxlto)
    PREFIX=/opt/mysql-icx-lto
    EXTRA_C="$LTOC"; EXTRA_CXX="$LTOC"
    EXTRA_LD="$LTOLD"; EXTRA_SHLD="-flto=thin -fuse-ld=$LLD"
    ;;
  icxhwpgo)
    PREFIX=/opt/mysql-icx-hwpgo
    need "$FREQ" "$MISP"
    EXTRA_C="$HWPGO2"; EXTRA_CXX="$HWPGO2"
    ;;
  icxhwpgo-g)
    PREFIX=/opt/mysql-icx-hwpgo-g; MEASURED=no
    need "$FREQ" "$MISP"
    EXTRA_C="$HWPGO2 $PROFDBG"; EXTRA_CXX="$HWPGO2 $PROFDBG"
    ;;
  icxhwpgofull)
    PREFIX=/opt/mysql-icx-hwpgo-full
    need "$FREQ" "$MISP" "$MIR" "$CG"
    EXTRA_C="$HWPGO4"; EXTRA_CXX="$HWPGO4"
    EXTRA_LD="-fuse-ld=$LLD $CGLD"; EXTRA_SHLD="-fuse-ld=$LLD"
    ;;
  icxltohwpgo)
    PREFIX=/opt/mysql-icx-lto-hwpgo
    need "$FREQ" "$MISP"
    EXTRA_C="$LTOC $HWPGO2"; EXTRA_CXX="$LTOC $HWPGO2"
    EXTRA_LD="$LTOLD"; EXTRA_SHLD="-flto=thin -fuse-ld=$LLD"
    ;;
  icxltohwpgofull)
    PREFIX=/opt/mysql-icx-lto-hwpgo-full
    need "$FREQ" "$MISP" "$MIR" "$CG"
    EXTRA_C="$LTOC $HWPGO4"; EXTRA_CXX="$LTOC $HWPGO4"
    EXTRA_LD="$LTOLD $CGLD"; EXTRA_SHLD="-flto=thin -fuse-ld=$LLD"
    ;;
  *) echo "FAIL: unknown arm $ARM"; exit 1 ;;
esac

# A TAG is required exactly where a profile is, and refused where there is none. Without this guard
# `TAG=n0c4 ... icxlto` would quietly install a second, byte-identical ThinLTO binary under a
# cell-suffixed prefix, and the campaign would go on to measure the same thing five times and report
# the spread as if it meant something.
case "$ARM" in
  icxbase|icxbase-g|icxbaselld|icxlto)
    [ -z "$TAG" ] || { echo "FAIL: arm $ARM consumes no profile, so TAG=$TAG has no meaning."; \
                       echo "      Build it once with no TAG; every cell group shares it."; exit 1; } ;;
  *)
    [ -n "$TAG" ] || { echo "FAIL: arm $ARM consumes a profile, so TAG must name the collection cell"; \
                       echo "      (n0c4 n0c8 n1c4 n1c8 n1full)."; exit 1; } ;;
esac
PREFIX=$PREFIX${TAG:+-$TAG}

EXTRA_LD="$EXTRA_LD $RPATH"
EXTRA_SHLD="$EXTRA_SHLD $RPATH"

echo "=== my-build-icx $ARM $(date -u +%FT%TZ)"
echo "    prefix   = $PREFIX    measured=$MEASURED"
echo "    build    = $BLD   jobs=$JOBS"
"$CC" --version | head -1 | sed 's/^/    compiler = /'
echo "    C   += $EXTRA_C"
echo "    CXX += $EXTRA_CXX"
echo "    LD  += $EXTRA_LD"

rm -rf "$BLD"; mkdir -p "$BLD"; cd "$BLD" || exit 1

cmake "$SRC" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX="$PREFIX" \
  -DCMAKE_C_COMPILER="$CC" \
  -DCMAKE_CXX_COMPILER="$CXX" \
  -DCMAKE_C_FLAGS="$BASE_C $EXTRA_C" \
  -DCMAKE_CXX_FLAGS="$BASE_CXX $EXTRA_CXX" \
  -DCMAKE_EXE_LINKER_FLAGS="$EXTRA_LD" \
  -DCMAKE_SHARED_LINKER_FLAGS="$EXTRA_SHLD" \
  -DCMAKE_MODULE_LINKER_FLAGS="$EXTRA_SHLD" \
  -DCMAKE_INSTALL_RPATH="$ONEAPI/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST="$SRC/extra/boost/boost_1_84_0" \
  -DFORCE_INSOURCE_BUILD=OFF \
  > "$DIR/cmake-$ARM.log" 2>&1
rc=$?
echo "--- cmake rc=$rc"
[ $rc -eq 0 ] || { echo "FAIL: cmake. Last 30 lines of $DIR/cmake-$ARM.log:"; tail -30 "$DIR/cmake-$ARM.log"; exit 1; }
grep -E '^CMAKE_(C|CXX)_FLAGS:|^CMAKE_EXE_LINKER_FLAGS:' CMakeCache.txt | sed 's/^/      /'

echo "=== building -j$JOBS  $(date -u +%FT%TZ)"
BUILD_LOG=$DIR/build-$ARM.log
SECONDS=0
if ! make -j"$JOBS" > "$BUILD_LOG" 2>&1; then
  echo "FAIL: build. Last 60 lines of $BUILD_LOG:"; tail -60 "$BUILD_LOG"; exit 1
fi
echo "=== built in $((SECONDS/60))m$((SECONDS%60))s; installing"
sudo make install > "$DIR/install-$ARM.log" 2>&1 || {
  echo "FAIL: make install"; tail -20 "$DIR/install-$ARM.log"; exit 1; }

BIN=$PREFIX/bin/mysqld
[ -x "$BIN" ] || { echo "FAIL: no mysqld at $BIN"; exit 1; }

echo "--- gates ---"
# 1. Does it run AT ALL without a sourced oneAPI environment? This is what deviation 2 buys, and
#    it is the gate that catches a missing rpath before the benchmark does.
if env -u LD_LIBRARY_PATH "$BIN" --version > /tmp/ver-$ARM.out 2>&1; then
  sed 's/^/  version    : /' /tmp/ver-$ARM.out
else
  echo "  FAIL: mysqld will not start in a clean environment -- rpath is wrong:"
  env -u LD_LIBRARY_PATH ldd "$BIN" 2>&1 | grep -i 'not found' | sed 's/^/      /'
  exit 1
fi
# 2. Did the compiler actually CONSUME each profile this arm claims? A sample profile that does not
#    match the binary is a warning, not an error, so a silently-ignored profile would otherwise ship
#    as a labelled arm. Count the real complaints.
warn_profile=$(grep -c -iE 'could not open profile|no profile data available|invalid profile|profile data may be out of date' "$BUILD_LOG")
echo "  profile complaints in build log: $warn_profile"
[ "$warn_profile" -eq 0 ] || { echo "  FAIL: the compiler could not use a profile this arm requires:"; \
  grep -m5 -iE 'could not open profile|no profile data available|invalid profile|profile data may be out of date' "$BUILD_LOG" | sed 's/^/      /'; exit 1; }
# 3. Section-level evidence of the layout options, for the arms that ask for them.
echo "  .text size : $(readelf -SW "$BIN" | awk '$2==".text"{print strtonum("0x" $6)}')"
echo "  func sects : $(readelf -SW "$BIN" | grep -c '\.text\.')"
echo "  debug_line : $(readelf -SW "$BIN" | grep -c '\.debug_line')"
md5sum "$BIN" | sed 's/^/  md5        : /'
echo "=== ARM $ARM COMPLETE $(date -u +%FT%TZ)"
