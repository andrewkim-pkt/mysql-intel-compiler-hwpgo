#!/bin/bash
# Benchmark driver for the ICX HWPGO campaign, CLIENT side. An adaptation of the gcc pipeline's
# bench-cli.sh: same mirrored structure, same resumability, same CPU sampling on both hosts; the
# arm list, the prefix mapping and the VU ladder are parameters instead of being hardcoded, and the
# idle-shutdown keepalive is suspended for the duration.
#
#   ARMS="icxbase icxlto ..." VUS="64 128" icx-bench.sh <phase-name>
#
# MIRRORED, which is the whole reason this is not just a loop. Pass A walks the arm list in order,
# pass B walks it reversed, so slow drift in box state -- page cache, NUMA placement after dozens
# of restores, ambient temperature -- lands symmetrically on both ends of the list instead of
# penalising whichever arm happened to run last. The baseline therefore appears FIRST and LAST, and
# the gap between its two measurements is the campaign's own error bar: if base-vs-base differs by
# more than the smallest arm delta being claimed, the ranking is noise and must not be reported.
#
# RESUMABLE. Each completed arm leaves <tag>.done, so a re-run skips it and a partial arm restarts
# from its own dataset restore. That matters on a pair that shuts down when idle for 50 minutes: a
# lost box costs the arm in flight, not the campaign.
#
# ONE SERVER START PER ARM, ALL VU POINTS INSIDE IT. A restore of the 1536-warehouse golden copy is
# a 198 GiB tmpfs-to-tmpfs copy, so doing one per VU point would add hours of pure copying and, worse,
# would re-roll NUMA page placement between points of the same arm -- turning a VU ladder into a
# ladder plus a placement lottery. The dataset is restored once per arm and every point of that arm
# sees identical bytes.
set -uo pipefail
source ${ENVSH:-$HOME/hwpgo-client/env.sh}
G=$HOME/hwpgo-client
PHASE=${1:?phase name, e.g. screen or ladder}
B=$G/bench-$PHASE; mkdir -p "$B"

# Defaults are the screening phase akim asked for first: "choose best nopm score with 64vu and
# 128vu data point for all binaries compare to base".
ARMS_IN=${ARMS:-"icxbase icxlto"}
VUS=${VUS:-"64 128"}
RU=${RAMPUP:-2}; DU=${DURATION:-3}; TOUT=$(( (RU + DU + 3) * 60 ))

# The mirrored order: the list, then the list reversed. The baseline must be first in ARMS so that
# it bookends the whole run.
REV=$(echo $ARMS_IN | tr ' ' '\n' | tac | tr '\n' ' ')
ARMS="$ARMS_IN $REV"

MY="/opt/mysql-icx-base/bin/mysql -S $SRV_SOCK -uroot -p$MYSQL_PASS -N -B"
ulimit -n 65536 2>/dev/null
exec 9>"$B/.lock"; flock -n 9 || { echo "another icx-bench is already running"; exit 1; }

ssh_srv "mkdir -p $SRV_DIR/bench" || { echo "FAIL: cannot create $SRV_DIR/bench"; exit 1; }

# Suspend the keepalive for the whole phase. A measured run keeps the box far from idle by itself,
# and the keepalive's unpinned spinners would otherwise steal time from the measurement. Resumed on
# EVERY exit path so a crash cannot leave the pair exposed to the 50-minute shutdown.
cleanup() {
  ssh_srv "rm -f /tmp/keepalive.pause" >/dev/null 2>&1 || true
  rm -f /tmp/keepalive.pause 2>/dev/null || true
  ssh_srv "pkill -f 'cpusample-al[l]' ; true" >/dev/null 2>&1 || true
  pkill -f 'cpusample-loo[p]' 2>/dev/null || true
}
trap cleanup EXIT
ssh_srv "touch /tmp/keepalive.pause"; touch /tmp/keepalive.pause

echo "=== icx-bench phase=$PHASE $(date -u +%FT%TZ)"
echo "    arms  : $ARMS_IN"
echo "    order : mirrored ($(echo $ARMS | wc -w) runs)"
echo "    VU    : $VUS      rampup=${RU}m duration=${DU}m"
echo "    cell  : CPUS=$SRV_CPUS MEMNODE=$SRV_MEMNODE"
echo "    out   : $B"

drain() { local i n; for i in $(seq 1 60); do
    n=$(ssh_srv "$MY -e 'select count(*) from information_schema.processlist' 2>/dev/null" | tr -d '\r')
    [ -z "$n" ] && return 0; [ "$n" -le 20 ] && return 0; sleep 5; done; echo "  WARNING: still $n conns"; }

i=0
for arm in $ARMS; do
  i=$((i+1)); tag=$(printf %02d $i)-$arm
  P=$(prefix_for "$arm")
  case "$P" in UNKNOWN-ARM-*) echo "FAIL: no prefix known for arm '$arm'"; exit 1 ;; esac
  [ -f "$B/$tag.done" ] && { echo "=== $tag already done, skipping"; continue; }

  # A box that shut down takes its tmpfs dataset with it, so wait rather than charge ahead and
  # record zeros for every remaining arm.
  until ssh_srv true 2>/dev/null; do echo "[$(date -u +%T)] server unreachable, waiting 2m"; sleep 120; done
  ssh_srv "test -x $P/bin/mysqld" || { echo "FAIL: no mysqld at $P -- arm not built"; exit 1; }

  echo "=== $tag $P $(date -u +%FT%TZ)"
  ssh_srv "bash $SRV_DIR/srv-c.sh stop" >/dev/null 2>&1
  # WHICH RESTORE MODE, and why this is not cosmetic. um-dataset2.sh builds its placement prefix as
  # `numactl --cpunodebind=$DATA_NODE --preferred=$DATA_NODE`, and --preferred takes ONE node: with
  # SRV_MEMNODE=all (this campaign measures the whole box) numactl rejects the command line outright.
  # The script has already done `rm -rf $DATADIR` by then and does not check the copy's status, so it
  # would exit 0 having left the datadir EMPTY -- and every arm after it would have measured an empty
  # database at full speed. restore-il is the mode written for this case: `numactl --interleave=all`,
  # which is also the placement the measured runs use.
  if [ "$SRV_MEMNODE" = all ]; then
    ssh_srv "bash $SRV_DIR/um-dataset2.sh restore-il" 2>&1 | grep -E 'real|FAIL|restoring' | tr '\n' ' '; echo
  else
    ssh_srv "DATA_NODE=$SRV_MEMNODE bash $SRV_DIR/um-dataset2.sh restore" 2>&1 | grep -E 'real|FAIL|restoring' | tr '\n' ' '; echo
  fi
  # Defence in depth: prove the bytes are actually there before starting a server on them.
  dsz=$(ssh_srv "du -sm $SRV_DATADIR 2>/dev/null | cut -f1" | tr -d '\r ')
  if [ -z "$dsz" ] || [ "$dsz" -lt 100000 ]; then
    echo "  FAIL: datadir is only ${dsz:-0} MB after the restore -- expected ~200000 MB."
    echo "        Refusing to measure $tag on a short or empty dataset."
    exit 1
  fi
  echo "  datadir restored: ${dsz} MB"
  ssh_srv "CPUS=$SRV_CPUS MEMNODE=$SRV_MEMNODE bash $SRV_DIR/srv-c.sh start $P" 2>&1 | tail -4 > "$B/$tag.start"
  cat "$B/$tag.start"
  grep -q 'md5=' "$B/$tag.start" || { echo "  START FAILED for $tag, moving on"; sleep 30; continue; }

  ssh_srv "$MY -e 'select @@innodb_buffer_pool_size/1073741824, @@innodb_redo_log_capacity/1073741824, @@max_connections' 2>/dev/null" | sed 's/^/  pool,redo,maxconn: /'
  ssh_srv "md5sum $P/bin/mysqld" | sed 's/^/  md5: /'
  ssh_srv "pkill -f 'cpusample-al[l]' ; true"
  ssh_srv "setsid nohup bash $SRV_DIR/cpusample-all.sh $SRV_DIR/bench/$tag.cpu >/dev/null 2>&1 < /dev/null &"
  pkill -f 'cpusample-loo[p]' 2>/dev/null
  setsid nohup bash "$G/cpusample-loop.sh" "$B/$tag.clicpu" >/dev/null 2>&1 < /dev/null &

  ok=1
  for vu in $VUS; do
    # Refresh the pause before every point. The keepalive now ABANDONS a pause older than its TTL,
    # so that a driver which dies without running its EXIT trap cannot leave the box idle until the
    # 50-minute watchdog stops it -- which is how this pair was lost once. Refreshing is the other
    # half of that contract: a live driver keeps saying so, a dead one stops.
    # SERVER ONLY. The client's keepalive must never be paused: this box drives the load, it is not
    # the thing being measured, and HammerDB costs it only 1-3.5% CPU -- so pausing here leaves the
    # load generator indistinguishable from idle for the whole run, which is how this pair was
    # stopped twice. Its nice-19 spinners cannot affect the server's numbers, and the client has
    # 96 cores against HammerDB's ~2.5, so they cannot starve the driver either.
    ssh_srv "touch /tmp/keepalive.pause" >/dev/null 2>&1 || true
    TCL=/tmp/icx-point-$tag-$vu.tcl
    sed -e "s/@HOST@/$SRV_HOST/" -e "s/@RAMPUP@/$RU/" -e "s/@DURATION@/$DU/" \
        -e "s/@TIMEOUT@/$TOUT/" -e "s/@VU@/$vu/" "$G/point.tcl.in" > "$TCL"
    grep -qE '@[A-Z_]+@' "$TCL" && { echo "FAIL: unsubstituted placeholder in $TCL"; exit 1; }
    ( cd "$HAMMERDB" && timeout $((TOUT + 300)) ./hammerdbcli auto "$TCL" 2>&1 < /dev/null ) \
      | awk '{print strftime("%Y-%m-%dT%H:%M:%SZ", systime(), 1), $0; fflush()}' > "$B/$tag-$vu.txt"
    r=$(grep -a 'System achieved' "$B/$tag-$vu.txt" | tr -d '\r' | sed 's/.*System achieved/System achieved/')
    echo "  $tag $vu VU: ${r:-NO RESULT}"
    [ -n "$r" ] || ok=0
    drain
  done

  ssh_srv "pkill -f 'cpusample-al[l]' ; true"; pkill -f 'cpusample-loo[p]' 2>/dev/null
  scp_from "$SRV_DIR/bench/$tag.cpu" "$B/$tag.cpu" 2>/dev/null
  ssh_srv "bash $SRV_DIR/srv-c.sh stop" 2>&1 | tail -1
  if [ $ok = 1 ]; then touch "$B/$tag.done"; else echo "  $tag INCOMPLETE, will retry on re-run"; fi
done
echo "=== ICX-BENCH-DONE phase=$PHASE $(date -u +%FT%TZ)"
