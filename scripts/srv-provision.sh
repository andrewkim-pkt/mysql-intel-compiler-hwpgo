#!/bin/bash
# Stage 0 on the database host (AL2023, bare): base prereqs + latest Intel oneAPI compiler.
set -uo pipefail
LOG=/tmp/srv-provision.log
exec > >(tee -a $LOG) 2>&1
echo "=== $(date -Is) start ==="

PKGS="gcc gcc-c++ make cmake ninja-build git bzip2 xz diffutils patch texinfo zlib-devel
      bison flex ncurses-devel openssl-devel libtirpc-devel rpcgen pkgconf-pkg-config
      numactl-devel libaio-devel elfutils-libelf-devel protobuf-devel protobuf-compiler
      python3 perf numactl wget tar"
echo "=== base prereqs ($(echo $PKGS|wc -w) packages) ==="
sudo dnf install -y -q $PKGS || { echo "FAIL: base prereqs"; exit 1; }

echo "=== intel oneapi compiler (latest) ==="
sudo dnf install -y -q intel-oneapi-compiler-dpcpp-cpp || { echo "FAIL: oneapi install"; exit 1; }

echo "=== versions ==="
source /opt/intel/oneapi/setvars.sh >/dev/null 2>&1
for t in icx icpx llvm-profgen llvm-profdata lld ld.lld llvm-objcopy; do
  p=$(command -v $t 2>/dev/null)
  printf '  %-14s %s\n' "$t" "${p:-MISSING}"
done
echo "--- icx ---"; icx --version 2>&1 | head -3
echo "--- icpx ---"; icpx --version 2>&1 | head -2
echo "--- llvm-profgen ---"; llvm-profgen --version 2>&1 | head -3
echo "--- bootstrap gcc ---"; gcc --version | head -1
echo "=== LBR gate ==="
if sudo perf record -e cycles:u -j any,u -o /tmp/lbr-probe.data -- true >/dev/null 2>&1; then
  echo "  LBR supported: sample-PGO and BOLT arms available"
else
  echo "  LBR NOT supported"
fi
sudo rm -f /tmp/lbr-probe.data
echo "=== $(date -Is) SRV-PROVISION-DONE ==="
