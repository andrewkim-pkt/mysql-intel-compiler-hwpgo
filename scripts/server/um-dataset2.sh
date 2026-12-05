#!/bin/bash
# Dataset handling, on the SERVER. Builds one pristine "golden" copy of the datadir, then restores
# it before every measured run, so each arm starts from identical bytes rather than from whatever
# the previous arm left behind.
#   um-dataset2.sh golden      datadir -> RAM golden on tmpfs + a persistent on-disk snapshot
#   um-dataset2.sh restore     wipe datadir, restore from the RAM golden (falling back to disk)
#   um-dataset2.sh restore-il  same, but the copy runs under numactl --interleave=all
#   um-dataset2.sh mount       after a reboot: mount the tmpfs and refill the RAM golden from disk
#
# Optional placement. Both are UNSET by default, which means no numactl at all and Linux
# first-touch decides -- correct on any topology, including a single-node machine:
#   DATA_NODE   the node mysqld will be pinned to (i.e. SRV_MEMNODE). Setting it puts the tmpfs
#               pages holding the datadir on mysqld's own node every time, instead of wherever an
#               unpinned cp happened to run. That matters because the placement otherwise varies
#               from restore to restore and shows up as throughput variance between arms.
#   GOLD_NODE   where the pristine copy lives. Ideally NOT DATA_NODE, so the golden does not eat
#               the memory of the node mysqld needs.
#   TMPFS_SIZE  size= for the tmpfs mount, e.g. 400G on a machine with 1 TiB. Unset leaves the
#               kernel default, half of RAM. These pages ARE RAM, so treat the value as a
#               ceiling: datadir, golden copy and buffer pool all have to fit at once.
# Both nodes are applied with --preferred, never --membind: a hard bind forbids fallback, so a
# copy can be OOM-killed with memory still free on other nodes.
set -uo pipefail
CNF=${HWPGO_HOME:-$HOME}/hwpgo/my-c.cnf
TMPFS=/mnt/ramdisk; DATADIR=$TMPFS/mysqldata; RAMGOLD=$TMPFS/golden
SNAP=${SNAP:-${HWPGO_HOME:-$HOME}/mysql-snapshot}
DATA_NODE=${DATA_NODE:-}; GOLD_NODE=${GOLD_NODE:-}
GNC=(); DNC=()
[ -n "$GOLD_NODE" ] && GNC=(numactl --cpunodebind="$GOLD_NODE" --preferred="$GOLD_NODE")
[ -n "$DATA_NODE" ] && DNC=(numactl --cpunodebind="$DATA_NODE" --preferred="$DATA_NODE")
running() { pgrep -f -- "defaults-file=$CNF" >/dev/null; }
case "${1:?golden|restore|restore-il|mount}" in
mount)
  mountpoint -q $TMPFS || { sudo mkdir -p $TMPFS
    sudo mount -t tmpfs ${TMPFS_SIZE:+-o size=$TMPFS_SIZE} tmpfs $TMPFS
    sudo chown "$(id -un):" $TMPFS; }
  df -h $TMPFS | tail -1
  if [ ! -d $RAMGOLD ] && [ -d $SNAP ]; then mkdir -p $RAMGOLD
    time ${GNC[@]+"${GNC[@]}"} cp -a $SNAP/. $RAMGOLD/; fi
  du -sh $RAMGOLD 2>/dev/null ;;
golden)
  running && { echo "FAIL: mysqld still running"; exit 1; }
  [ -d $RAMGOLD ] && { echo "FAIL: $RAMGOLD exists; refusing to overwrite a golden"; exit 1; }
  mkdir -p $RAMGOLD
  echo "[$(date -u +%T)] RAM golden <- $(du -sh $DATADIR | cut -f1)"
  time ${GNC[@]+"${GNC[@]}"} cp -a $DATADIR/. $RAMGOLD/
  mkdir -p $SNAP; time cp -a $DATADIR/. $SNAP/; sync
  du -sh $RAMGOLD $SNAP ;;
restore)
  running && { echo "FAIL: mysqld still running"; exit 1; }
  SRC=""; [ -d $RAMGOLD ] && SRC=$RAMGOLD; [ -z "$SRC" ] && [ -d $SNAP ] && SRC=$SNAP
  [ -n "$SRC" ] || { echo "FAIL: no golden at $RAMGOLD or $SNAP"; exit 1; }
  rm -rf $DATADIR; mkdir -p $DATADIR
  echo "[$(date -u +%T)] restoring from $SRC"
  time ${DNC[@]+"${DNC[@]}"} cp -a $SRC/. $DATADIR/
  echo 1 | sudo tee /proc/sys/kernel/numa_balancing >/dev/null 2>&1 || true
  du -sh $DATADIR; df -h $TMPFS | tail -1 ;;
restore-il)   # datadir tmpfs pages interleaved over ALL nodes instead of placed on DATA_NODE
  running && { echo "FAIL: mysqld still running"; exit 1; }
  SRC=""; [ -d $RAMGOLD ] && SRC=$RAMGOLD; [ -z "$SRC" ] && [ -d $SNAP ] && SRC=$SNAP
  [ -n "$SRC" ] || { echo "FAIL: no golden at $RAMGOLD or $SNAP"; exit 1; }
  rm -rf $DATADIR; mkdir -p $DATADIR
  echo "[$(date -u +%T)] restoring (interleave=all) from $SRC"
  time numactl --interleave=all cp -a $SRC/. $DATADIR/
  echo 1 | sudo tee /proc/sys/kernel/numa_balancing >/dev/null 2>&1 || true
  du -sh $DATADIR; df -h $TMPFS | tail -1 ;;
esac
