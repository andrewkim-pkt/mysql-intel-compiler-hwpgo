#!/bin/bash
# Stage 0 on the load generator (Ubuntu 26.04, bare): tools + HammerDB 4.7.
set -uo pipefail
LOG=/tmp/cli-provision.log
exec > >(tee -a $LOG) 2>&1
echo "=== $(date -Is) start ==="

echo "=== apt prereqs ==="
sudo DEBIAN_FRONTEND=noninteractive apt-get -qq update || { echo "FAIL: apt update"; exit 1; }
sudo DEBIAN_FRONTEND=noninteractive apt-get -qq install -y \
  curl wget tcl tcl-dev numactl bc gzip xz-utils zstd sysstat \
  || { echo "FAIL: apt install"; exit 1; }

echo "=== HammerDB 4.7 ==="
cd $HOME
if [ ! -x $HOME/HammerDB-4.7/hammerdbcli ]; then
  wget -q -O /tmp/hdb47.tar.gz \
    https://github.com/TPC-Council/HammerDB/releases/download/v4.7/HammerDB-4.7-Linux.tar.gz \
    || { echo "FAIL: HammerDB download"; exit 1; }
  tar xzf /tmp/hdb47.tar.gz -C $HOME || { echo "FAIL: untar"; exit 1; }
fi
[ -x $HOME/HammerDB-4.7/hammerdbcli ] || { echo "FAIL: hammerdbcli missing after unpack"; exit 1; }
echo "  $HOME/HammerDB-4.7 ok"

echo "=== client keypair for reaching the database host ==="
# Generated HERE so that no private key is ever copied between machines. Only the public half
# travels, and it goes to the server's authorized_keys.
if [ ! -f $HOME/.ssh/id_hwpgo ]; then
  mkdir -p $HOME/.ssh && chmod 700 $HOME/.ssh
  ssh-keygen -q -t ed25519 -N '' -C "hwpgo-icx client $(hostname)" -f $HOME/.ssh/id_hwpgo \
    || { echo "FAIL: ssh-keygen"; exit 1; }
fi
echo "PUBKEY: $(cat $HOME/.ssh/id_hwpgo.pub)"

echo "=== versions ==="
for t in tclsh perf numactl curl wget dpkg-deb ssh; do
  printf '  %-10s %s\n' "$t" "$(command -v $t || echo MISSING)"
done
perf --version 2>&1 | head -1 | sed 's/^/  /'
echo "=== $(date -Is) CLI-PROVISION-DONE ==="
