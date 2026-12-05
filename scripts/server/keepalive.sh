#!/bin/bash
# Keep this host off an idle-shutdown watchdog without touching a measurement.
#
# akim: "make sure both system shouldn't be idle for 50min, otherwise it shut down". On this pair a
# shutdown is not just lost time: the datadir and the golden copy live on tmpfs, so a stop destroys
# the whole 1536-warehouse dataset and the public IP churns on top of it. The on-disk snapshot that
# um-dataset2.sh writes is the only thing that survives, and refilling RAM from it is a 198 GiB copy.
#
# WHY A HANDFUL OF THREADS AND NOT ONE. Neither box has an on-box timer: no scheduled shutdown, no
# at job, no idle cron, no EC2 maintenance event. So the rule lives outside the instance, and the
# thing an account-level rule can actually see is CloudWatch CPUUtilization -- an average over the
# WHOLE box. One thread nudged every couple of minutes is about 0.02% of a 192-thread host, which
# would be indistinguishable from idle. THREADS is therefore sized to clear a few percent:
#   server (192 threads): THREADS=10  -> ~5.2%
#   client  (96 threads): THREADS=5   -> ~5.2%
# Set THREADS from the caller; the default below is deliberately useless as a guess.
#
# TWO RULES, because a keepalive that perturbs a benchmark is worse than a shutdown:
#
#   1) Every worker runs at `nice -n 19`, so anything doing real work preempts it outright.
#   2) It gets out of the way completely while a measured run is in flight. Touch the pause file
#      and every worker is killed within a second:
#         touch /tmp/keepalive.pause      # before a measured run
#         rm -f /tmp/keepalive.pause      # after it
#      A measured run keeps the box far from idle by itself, so pausing costs no protection. The
#      benchmark driver must do this, not a human -- see icx-bench.sh.
#
# The heartbeat file is what lets a later session prove the thing was alive rather than assume it.
#
# THE PAUSE FILE EXPIRES, AND THAT IS NOT A DETAIL -- IT IS WHY THIS PAIR WAS LOST ONCE.
# icx-bench.sh pauses the keepalive for a whole measurement phase, which can be ten hours. If that
# driver dies for any reason that skips its EXIT trap -- SIGKILL, a client reboot, the session
# going away -- the pause file outlives it and both boxes sit idle until the 50-minute watchdog
# stops them, taking the tmpfs dataset with it. That is exactly what happened on 2026-12-03: the
# screening died 27 runs in and the stale pause file finished the job. So a pause older than
# PAUSE_TTL is treated as abandoned and ignored. A live measured run keeps the box busy on its own,
# so honouring a stale pause buys nothing and risks everything.
#
# A PIDFILE, NOT pgrep, FOR LIVENESS. `pgrep -f keepaliv[e].sh` matches any command line that
# merely MENTIONS the script -- including the ssh command launching it, which contains the path
# ~/keepalive.sh. That made `pgrep ... || start` a no-op and silently left the box unprotected.
set -uo pipefail
THREADS=${THREADS:-4}
BEAT=${BEAT:-/tmp/keepalive.beat}
PAUSE=${PAUSE:-/tmp/keepalive.pause}
PIDFILE=${PIDFILE:-/tmp/keepalive.pid}
PAUSE_TTL=${PAUSE_TTL:-1200}        # seconds; a pause older than this is abandoned
echo $$ > "$PIDFILE"

pids=()
spin_up() {
  [ ${#pids[@]} -gt 0 ] && return
  local i
  for ((i=0; i<THREADS; i++)); do
    nice -n 19 bash -c 'while true; do :; done' &
    pids+=($!)
  done
}
spin_down() {
  [ ${#pids[@]} -eq 0 ] && return
  kill "${pids[@]}" 2>/dev/null
  wait "${pids[@]}" 2>/dev/null
  pids=()
}
trap 'spin_down; exit 0' TERM INT

paused_and_fresh() {
  [ -e "$PAUSE" ] || return 1
  local age now mt
  now=$(date +%s); mt=$(stat -c %Y "$PAUSE" 2>/dev/null || echo 0)
  age=$(( now - mt ))
  if [ "$age" -gt "$PAUSE_TTL" ]; then
    printf '%s IGNORING a stale pause (%ss old, ttl %ss) -- whoever set it is gone\n' \
      "$(date -Is)" "$age" "$PAUSE_TTL" > "$BEAT"
    return 1
  fi
  printf '%s PAUSED for a measured run (%ss old, threads=%s)\n' "$(date -Is)" "$age" "$THREADS" > "$BEAT"
  return 0
}

while true; do
  if paused_and_fresh; then
    spin_down
  else
    spin_up
    [ -e "$PAUSE" ] || printf '%s alive (threads=%s, nice 19)\n' "$(date -Is)" "$THREADS" > "$BEAT"
  fi
  sleep 10
done
