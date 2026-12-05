#!/bin/bash
# Collect one cell's PMU profile, driven from the CLIENT.
#
#   icx-collect.sh <cell> freqmisp     profile icxbase-g   -> freq.prof + misp.prof
#   icx-collect.sh <cell> mir          profile icxhwpgo-g  -> mir.prof + mir.cg
#
# akim asked for five collection cells, so that the campaign can answer "which cell should a PMU
# profile be collected on?" rather than assuming. Physical cores and their HyperThread siblings are
# paired as cpu N / cpu N+96 on this box -- verified in /sys topology, not assumed -- so a "4 core"
# cell is 8 CPUs:
#
#   cell    CPUs                 node  phys cores  what it is
#   n0c4    0-3,96-99            0      4          4 physical + their 4 siblings, node 0
#   n0c8    0-7,96-103           0      8          8 physical + their 8 siblings, node 0
#   n1c4    32-35,128-131        1      4          same shape as n0c4, other node
#   n1c8    32-39,128-135        1      8          same shape as n0c8, other node
#   n1full  32-63,128-159        1     32          the whole of node 1
#
# VU SCALES WITH THE CELL, and that is the point of the exercise rather than a detail. A profile is
# only worth consuming if it was taken near the binary's own throughput peak: driven too light it
# records waiting, driven past saturation it records lock-spin. The gcc campaign next door used
# 160 VU for a 64-CPU cell, so the default here is that same ~2.5 VU per vCPU, and the per-cell
# busy% is printed and stored so an under- or over-driven cell is visible afterwards rather than
# silently baked into an arm.
#
# MEMORY POLICY IS DELIBERATELY NOT SET. CPUs are pinned; memory is left to Linux first-touch,
# exactly as the gcc pipeline's profiling run does. A hard --membind onto one node forbids fallback
# and gets mysqld OOM-killed with memory free elsewhere, and this box has a 200G buffer pool.
set -uo pipefail
source ${ENVSH:-$HOME/hwpgo-client/env.sh}
DIR=$HOME/hwpgo-client

CELL=${1:?n0c4|n0c8|n1c4|n1c8|n1full}
STAGE=${2:?freqmisp|mir}

case "$CELL" in
  n0c4)   CPUS=0-3,96-99;       NODE=0; DEFVU=20  ;;
  n0c8)   CPUS=0-7,96-103;      NODE=0; DEFVU=40  ;;
  n1c4)   CPUS=32-35,128-131;   NODE=1; DEFVU=20  ;;
  n1c8)   CPUS=32-39,128-135;   NODE=1; DEFVU=40  ;;
  n1full) CPUS=32-63,128-159;   NODE=1; DEFVU=160 ;;
  *) echo "FAIL: unknown cell $CELL"; exit 1 ;;
esac
case "$STAGE" in
  freqmisp) PREFIX=/opt/mysql-icx-base-g ;;
  mir)      PREFIX=/opt/mysql-icx-hwpgo-g-$CELL ;;   # built from THIS cell's freq+misp
  *) echo "FAIL: unknown stage $STAGE"; exit 1 ;;
esac

VCPU=$(awk -F, '{n=0; for(i=1;i<=NF;i++){ np=split($i,r,"-"); n += (np>1 ? r[2]-r[1]+1 : 1) } print n}' <<<"$CPUS")
VU=${PROF_VU:-$DEFVU}
PROF_RAMPUP=${PROF_RAMPUP:-3}
PROF_DURATION=${PROF_DURATION:-6}
PERFSECS=${PERFSECS:-120}
TIMEOUT=$(( (PROF_RAMPUP + PROF_DURATION + 5) * 60 ))
PROFDIR=$SRV_DIR/profiles-$CELL

STAMP=$(date -u +%Y%m%d-%H%M%S)
LOG=$RESULTS/collect-$CELL-$STAGE-$STAMP.log
OUTF=$RESULTS/collect-$CELL-$STAGE-$STAMP.txt
exec > >(tee -a "$LOG") 2>&1

echo "=== icx-collect cell=$CELL stage=$STAGE $(date -u +%FT%TZ)"
echo "    profiling : $PREFIX"
echo "    cell      : $VCPU vCPU ($CPUS) on node $NODE, memory = first-touch"
echo "    load      : $VU VU, rampup ${PROF_RAMPUP}m, duration ${PROF_DURATION}m"
echo "    perf      : ${PERFSECS}s anchored on rampup completion"
echo "    profiles  -> $PROFDIR"

ssh_srv "test -x $PREFIX/bin/mysqld" || { echo "FAIL: no mysqld at $PREFIX on the server"; exit 1; }

# The keepalive burns ~5% of the box to defeat the idle-shutdown watchdog. Its workers are
# unpinned, so some of them would land on this cell's CPUs and steal exactly the time we are trying
# to profile. The load itself keeps the box far from idle, so pausing is free protection.
# RESUMED BY THE TRAP BELOW on every exit path, including a failure or a Ctrl-C.
resume_keepalive() { ssh_srv "rm -f /tmp/keepalive.pause" >/dev/null 2>&1 || true; }
trap resume_keepalive EXIT
ssh_srv "touch /tmp/keepalive.pause"
echo "--- keepalive paused on the server for the duration of this collection"

echo "--- restoring dataset and starting the profiling binary"
ssh_srv "cd $SRV_DIR && bash srv-c.sh stop" >/dev/null 2>&1
# DATA_NODE is a single node id here (0 or 1), which is what um-dataset2.sh's --preferred requires.
# Do NOT pass "all": numactl rejects --preferred=all, and the script would exit 0 having already
# emptied the datadir, so the profile would describe a server running on no data.
ssh_srv "cd $SRV_DIR && DATA_NODE=$NODE bash um-dataset2.sh restore" 2>&1 | grep -E 'real|restoring|FAIL'
dsz=$(ssh_srv "du -sm $SRV_DATADIR 2>/dev/null | cut -f1" | tr -d '\r ')
if [ -z "$dsz" ] || [ "$dsz" -lt 100000 ]; then
  echo "FAIL: datadir is only ${dsz:-0} MB after the restore -- expected ~200000 MB."
  echo "      A profile taken against a short dataset is worthless; refusing to collect."
  exit 1
fi
echo "    datadir restored: ${dsz} MB"
ssh_srv "cd $SRV_DIR && CPUS=$CPUS bash srv-c.sh start $PREFIX" 2>&1 | tail -5 \
  || { echo "FAIL: server would not start"; exit 1; }

TCL=$WORK/collect-$CELL-$STAGE-$STAMP.tcl
sed -e "s/@HOST@/$SRV_HOST/" -e "s/@RAMPUP@/$PROF_RAMPUP/" -e "s/@DURATION@/$PROF_DURATION/" \
    -e "s/@TIMEOUT@/$TIMEOUT/" -e "s/@VULIST@/$VU/" -e "s/@VU@/$VU/" "$DIR/run-sweep-c.tcl.in" > "$TCL"
grep -nE "@[A-Z_]+@" "$TCL" && { echo "FAIL: unsubstituted placeholder in $TCL (above)"; exit 1; }

( cd "$HAMMERDB" && ./hammerdbcli auto "$TCL" 2>&1 ) \
  | awk '{print strftime("%Y-%m-%dT%H:%M:%SZ"), $0; fflush()}' > "$OUTF" &
HDB=$!

# Anchor on the rampup marker rather than a fixed sleep: VUs attach at only a couple per second
# under load, so a fixed offset would record the ramp instead of steady state.
RAMPED=0
for i in $(seq 1 240); do
  grep -qa 'Rampup complete' "$OUTF" 2>/dev/null && { RAMPED=1; break; }
  kill -0 "$HDB" 2>/dev/null || break
  sleep 5
done
if [ "$RAMPED" = 1 ]; then
  sleep 20   # let steady state settle before the window opens
  echo "--- [$(date -u +%T)Z] perf window opens"
  ssh_srv "cd $SRV_DIR && CELL_CPUS=$CPUS bash icx-profgen.sh $STAGE $PROFDIR $PERFSECS" 2>&1 | tail -30
  PROFRC=${PIPESTATUS[0]}
else
  echo "FAIL: rampup marker never appeared -- no profile collected. HammerDB output:"
  tail -15 "$OUTF" | sed 's/^/      /'
  PROFRC=1
fi

wait "$HDB" 2>/dev/null
grep -a 'System achieved' "$OUTF" | tr -d '\r' | sed 's/^/    /'
ssh_srv "cd $SRV_DIR && bash srv-c.sh stop" >/dev/null 2>&1

echo "--- profiles now on the server:"
ssh_srv "ls -lh $PROFDIR/ 2>/dev/null | tail -n +2" | sed 's/^/      /'
[ "${PROFRC:-1}" -eq 0 ] || { echo "=== COLLECT-FAILED $CELL/$STAGE"; exit 1; }
echo "=== COLLECT-DONE $CELL/$STAGE $(date -u +%FT%TZ)"
