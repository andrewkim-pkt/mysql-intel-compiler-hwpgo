#!/bin/bash
# Stage 0, ON THE SERVER: install everything the rest of the pipeline assumes is already there.
#
# A freshly launched Amazon Linux 2023 instance has no compiler, no make, no cmake, no git and no
# perf. Without this step the very first script dies in gcc's configure with "no acceptable C
# compiler found in $PATH" -- gcc 15.2.0 is built FROM SOURCE here, and that needs a bootstrap
# compiler, which on AL2023 is gcc 11.5.
#
# What each group is for:
#   gcc gcc-c++ make        bootstrap compiler for building gcc 15.2.0
#   bzip2 xz diffutils patch texinfo zlib-devel
#                           gcc's contrib/download_prerequisites (gmp, mpfr, mpc, isl) and configure
#   cmake ninja-build git python3
#                           llvm/BOLT 18.1.3 and google/autofdo both build with cmake + ninja and
#                           are cloned with git; LLVM 18 needs cmake >= 3.20
#   elfutils-libelf-devel protobuf-devel protobuf-compiler
#                           autofdo reads ELF, and its perf_data_converter is generated from
#                           protobuf definitions -- without protobuf its cmake stops at
#                           "Could NOT find Protobuf" before a single file is compiled
#   bison ncurses-devel openssl-devel libtirpc-devel rpcgen pkgconf-pkg-config
#   numactl-devel libaio-devel
#                           MySQL 8.4.8's own build requirements. numactl-devel is the easy one to
#                           miss: having the numactl BINARY is not enough, MySQL's cmake wants
#                           numa.h and stops with "Could not find numa headers/libraries"
#   perf                    the LBR branch sampling that AutoFDO and BOLT consume. Without it
#                           there is no profile to convert, and only the instrumented PGO arms work
#   numactl                 placement for the training, profiling and measured runs
#
# This is written for dnf (AL2023, RHEL, Fedora). On a Debian or Ubuntu server the equivalents are
# build-essential, cmake, ninja-build, git, libtirpc-dev, libncurses-dev, libssl-dev, bison,
# pkg-config, libprotobuf-dev, protobuf-compiler, libnuma-dev, libaio-dev, linux-tools-generic and numactl -- the rest of
# the pipeline does not care which.
set -uo pipefail

PKGS="gcc gcc-c++ make cmake ninja-build git bzip2 xz diffutils patch texinfo zlib-devel
      bison flex ncurses-devel openssl-devel libtirpc-devel rpcgen pkgconf-pkg-config
      numactl-devel libaio-devel
      elfutils-libelf-devel protobuf-devel protobuf-compiler python3 perf numactl"

command -v dnf >/dev/null || {
  echo "FAIL: no dnf on this host. Install the equivalents for your distribution -- see the"
  echo "      header of this script for what each package is needed for."
  exit 1; }

echo "=== installing $(echo $PKGS | wc -w) packages ==="
sudo dnf install -y -q $PKGS > /tmp/prereqs-dnf.log 2>&1 || {
  echo "FAIL: dnf install -- last lines of /tmp/prereqs-dnf.log:"; tail -15 /tmp/prereqs-dnf.log; exit 1; }
grep -iE 'no match for argument|unable to find a match' /tmp/prereqs-dnf.log | sed 's/^/  WARN: /'

echo
echo "=== gate: every tool the pipeline calls ==="
missing=0
for c in gcc g++ make cmake ninja git wget tar xz bzip2 bison flex perf numactl python3 pkg-config; do
  if command -v "$c" >/dev/null; then
    # numactl has no --version; asking for one prints an error that reads like a failure
    case "$c" in
      numactl) v="present, $(numactl -H | head -1)" ;;
      *)       v=$("$c" --version 2>&1 | head -1) ;;
    esac
    printf "  %-11s %s\n" "$c" "$(echo "$v" | cut -c1-60)"
  else
    printf "  %-11s MISSING\n" "$c"; missing=$((missing+1))
  fi
done
[ "$missing" -eq 0 ] || { echo "FAIL: $missing tool(s) still missing"; exit 1; }

echo
echo "=== gate: LBR branch sampling, which AutoFDO and BOLT depend on ==="
if sudo perf record -e cycles:u -j any,u -o /tmp/lbr-probe.data -- true >/dev/null 2>&1; then
  echo "  supported -- the afdo* and *b (BOLT) arms are available on this host"
else
  echo "  NOT supported on this instance type. Only the instrumented pgo* arms will work:"
  echo "  create_gcov and perf2bolt both need hardware from->to branch records as input."
fi
sudo rm -f /tmp/lbr-probe.data

echo
echo "=== bootstrap compiler (gcc 15.2.0 is built with this) ==="
gcc --version | head -1 | sed 's/^/  /'
echo PREREQS-DONE
