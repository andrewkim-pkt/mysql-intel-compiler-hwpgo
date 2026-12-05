#!/bin/bash
# Server-side control for the MySQL HWPGO pipeline. Runs ON the database host.
# Memory is placed with numactl --preferred, never --membind: a hard bind to one node can get
# mysqld OOM-killed while the other nodes still have free memory.
#   srv-c.sh init  <basedir>   fresh datadir on the private tmpfs + root account
#   srv-c.sh start <basedir>   start mysqld placed per CPUS / MEMNODE (see below)
#   srv-c.sh stop              clean shutdown of THIS instance only
#   srv-c.sh status
#
# Every process operation is scoped by the unique --defaults-file path, never by
# `pgrep -x mysqld`, so an unrelated mysqld on the same host is never touched.
set -uo pipefail

DIR=${HWPGO_HOME:-$HOME}/hwpgo
CNF=$DIR/my-c.cnf
DATADIR=/mnt/ramdisk/mysqldata
SOCK=/tmp/mysql.sock
# CPUS    a CPU list for numactl --physcpubind, or `all` for no CPU pinning.
# MEMNODE a NUMA node id for numactl --preferred, `all` to interleave, or `default` for no
#         memory policy at all (Linux first-touch, which is what an unpinned instance does).
# The defaults are deliberately the non-committal ones. A cell inherited from another machine
# is out of range on a smaller box and names a node that may not exist on a single-node one,
# and numactl fails late enough to look like a MySQL problem. Callers are explicit instead:
# the dataset build passes CPUS=all MEMNODE=all, the training and benchmark drivers pass
# SRV_CPUS / SRV_MEMNODE, and the BOLT profiling run passes CPUS only -- it wants first-touch.
# Overriding CPUS also lets one host emulate a smaller instance size.
CPUS=${CPUS:-all}
MEMNODE=${MEMNODE:-default}
PASS=mysql
MYPAT="defaults-file=$CNF"

# Resolve CPUS / MEMNODE into the numactl prefix once. If neither asks for anything, mysqld is
# exec'd with no numactl at all -- `numactl` with no policy option is an error, not a no-op.
PIN=(); MEM=()
[ "$CPUS" = all ] || PIN=(--physcpubind="$CPUS")
case "$MEMNODE" in
  default) ;;
  all)     MEM=(--interleave=all) ;;
  *)       MEM=(--preferred="$MEMNODE") ;;
esac
if [ ${#PIN[@]} -eq 0 ] && [ ${#MEM[@]} -eq 0 ]; then
  NUMA=()
else
  NUMA=(numactl ${PIN[@]+"${PIN[@]}"} ${MEM[@]+"${MEM[@]}"})
fi

log() { echo "[$(date -u +%T)] $*"; }
mypid() { pgrep -f -- "$MYPAT" | head -1; }

wait_ready() {   # $1 = basedir, $2 = timeout seconds
  local b=$1 t=${2:-900} i=0
  while [ "$i" -lt "$t" ]; do
    if "$b/bin/mysqladmin" -S "$SOCK" -uroot -p"$PASS" ping 2>/dev/null | grep -q alive; then
      log "mysqld ready after ${i}s"; return 0
    fi
    if [ -z "$(mypid)" ]; then
      log "FAIL: my mysqld exited during startup"; tail -20 "$DIR/mysqld-error.log"; return 1
    fi
    sleep 2; i=$((i+2))
  done
  log "FAIL: readiness timeout after ${t}s"; tail -20 "$DIR/mysqld-error.log"; return 1
}

stop_server() {
  local b p
  b=$(cat "$DIR/.current-basedir" 2>/dev/null || echo /opt/mysql-gcc15-base)
  p=$(mypid)
  if [ -n "$p" ]; then
    log "clean shutdown of pid $p"
    "$b/bin/mysqladmin" -S "$SOCK" -uroot -p"$PASS" shutdown 2>/dev/null
    for _ in $(seq 1 120); do [ -z "$(mypid)" ] && break; sleep 1; done
    p=$(mypid); [ -n "$p" ] && { log "still up, SIGTERM $p"; kill "$p"; sleep 10; }
  fi
  log "stopped"
}

start_pinned() {  # $1 = basedir
  setsid nohup ${NUMA[@]+"${NUMA[@]}"} \
      "$1/bin/mysqld" --defaults-file="$CNF" --basedir="$1" --log-error="$DIR/mysqld-error.log" \
      >/dev/null 2>&1 </dev/null &
}

case "${1:-}" in
init)
  BASE=${2:?basedir}; stop_server
  log "wiping $DATADIR"
  rm -rf "$DATADIR"; mkdir -p "$DATADIR"
  ${NUMA[@]+"${NUMA[@]}"} "$BASE/bin/mysqld" \
      --defaults-file="$CNF" --basedir="$BASE" --log-error="$DIR/mysqld-error.log" \
      --initialize-insecure >/dev/null 2>&1 || {
      log "initialize failed"; tail -20 "$DIR/mysqld-error.log"; exit 1; }
  log "initialized; starting pinned to set up the account"
  echo "$BASE" > "$DIR/.current-basedir"
  start_pinned "$BASE"
  sleep 5
  for _ in $(seq 1 150); do "$BASE/bin/mysqladmin" -S "$SOCK" -uroot ping 2>/dev/null | grep -q alive && break; sleep 2; done
  "$BASE/bin/mysql" -S "$SOCK" -uroot <<SQL
ALTER USER 'root'@'localhost' IDENTIFIED WITH mysql_native_password BY '$PASS';
CREATE USER IF NOT EXISTS 'root'@'%' IDENTIFIED WITH mysql_native_password BY '$PASS';
GRANT ALL PRIVILEGES ON *.* TO 'root'@'%' WITH GRANT OPTION;
FLUSH PRIVILEGES;
SQL
  log "account ready"; "$BASE/bin/mysql" -S "$SOCK" -uroot -p"$PASS" -e "SELECT VERSION()" 2>/dev/null
  ;;
start)
  BASE=${2:?basedir}; stop_server
  echo "$BASE" > "$DIR/.current-basedir"
  : > "$DIR/mysqld-error.log"
  log "starting with ${NUMA[*]:-no numactl (unpinned, first-touch)}: $BASE"
  start_pinned "$BASE"
  sleep 3; wait_ready "$BASE" 900 || exit 1
  PID=$(mypid)
  log "pid=$PID exe=$(readlink -f /proc/$PID/exe) md5=$(md5sum "$BASE/bin/mysqld" | cut -c1-12)"
  log "Cpus_allowed_list=$(awk '/Cpus_allowed_list/{print $2}' /proc/$PID/status)"
  grep -o 'bind:[0-9,-]*' /proc/$PID/numa_maps 2>/dev/null | sort -u | head -3 | tr '\n' ' '; echo
  echo "$PID" > "$DIR/.mysqld.pid"
  ;;
stop)   stop_server ;;
status)
  PID=$(mypid)
  if [ -n "$PID" ]; then
    echo "up pid=$PID exe=$(readlink -f /proc/$PID/exe)"
    echo "cpus=$(awk '/Cpus_allowed_list/{print $2}' /proc/$PID/status)"
    du -sh "$DATADIR" 2>/dev/null
  else echo "down"; fi
  ;;
*) echo "usage: srv-c.sh {init|start|stop|status} [basedir]"; exit 2 ;;
esac
