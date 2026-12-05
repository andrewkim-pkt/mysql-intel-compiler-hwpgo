#!/bin/bash
# Collect a hardware PMU profile from the running mysqld and convert it with llvm-profgen.
# Runs ON the database host, while the client is driving load. Two stages, matching the two rungs
# of the reference document's profile ladder:
#
#   icx-profgen.sh freqmisp <profdir> [seconds]   dual event -> mysql_hwpgo.freq.prof + .misp.prof
#   icx-profgen.sh mir      <profdir> [seconds]   single event -> mysqld.mir.prof + mysql.mir.cg
#
# freqmisp is recorded against the icxbase-g binary, mir against icxhwpgo-g -- the document is
# explicit that the MIR profile comes from a binary already optimised with freq+misp, and that both
# profiled binaries need line tables. Whichever mysqld is currently running is what gets profiled,
# so the caller is responsible for starting the right one; the stage gate below prints the binary
# path and its md5 so a mix-up is visible in the log rather than silently baked into a profile.
#
# WHY THE EVENTS ARE RAW ENCODINGS AND NOT THE DOCUMENT'S NAMES.
# The document asks for br_inst_retired.near_taken and br_misp_retired.all_branches. This host's
# perf is 6.1.190 (Amazon Linux 2023) and carries no event table for Granite Rapids, so BOTH
# symbolic names are rejected outright -- `perf list` knows only the generic branches/branch-misses
# aliases. The architectural EventSel/UMask pairs are stable across Intel cores since Skylake and
# are what Intel's own hwpgo-companion falls back to for exactly this case:
#
#   BR_INST_RETIRED.NEAR_TAKEN   event=0xc4 umask=0x20
#   BR_MISP_RETIRED.ALL_BRANCHES event=0xc5 umask=0x00
#
# Verified on this box with `perf stat` before being used here: 0xc5/0x00 counted 33,714,531 against
# branch-misses' 33,764,487 on the same run, i.e. the same event under a different name.
#
# THE MISP PROFILE IS INHERENTLY SPARSER AND NEEDS ITS OWN PERIOD. Taken branches outnumber
# mispredicted ones by roughly 220:1 here, so at one shared period -- which is what the document
# uses -- the misp profile is two orders of magnitude thinner than the freq profile. The companion
# tool keeps separate periods for this reason, so both are settable below. MISP_PERIOD defaults
# lower (denser) than the document's shared value; set it equal to FREQ_PERIOD for a literal
# reproduction.
set -uo pipefail

STAGE=${1:?freqmisp|mir}
PROFDIR=${2:?profile output directory}
SECS=${3:-120}

ONEAPI=${ONEAPI:-/opt/intel/oneapi/compiler/2026.2}
PROFGEN=$ONEAPI/bin/compiler/llvm-profgen
CNF=${HWPGO_HOME:-$HOME}/hwpgo/my-c.cnf
FREQ_PERIOD=${FREQ_PERIOD:-100003}      # the document's -c 100003
MISP_PERIOD=${MISP_PERIOD:-10007}       # denser: mispredicts are ~220x rarer than taken branches
PMU=cpu; [ -d /sys/devices/cpu_core ] && PMU=cpu_core

LBR_SPEC="$PMU/event=0xc4,umask=0x20,period=$FREQ_PERIOD/uppp"
MISP_SPEC="$PMU/event=0xc5,umask=0x00,period=$MISP_PERIOD/upp"
MIR_SPEC="$PMU/event=0xc4,umask=0x20,period=${MIR_PERIOD:-100003}/uppp"

[ -x "$PROFGEN" ] || { echo "FAIL: no llvm-profgen at $PROFGEN"; exit 1; }
mkdir -p "$PROFDIR" || { echo "FAIL: cannot create $PROFDIR"; exit 1; }

# REUSE_DATA=1 converts a recording that already exists instead of taking a new one. A perf.data
# from a loaded run costs ~15 minutes of benchmark time and several GB, so when only the CONVERSION
# needs redoing -- a broken gate, different llvm-profgen options, an extra output -- throwing the
# recording away is pure waste. The profiled binary can no longer be inferred from a running mysqld
# in that case, so PROF_BIN must name it, and it must be the SAME binary the recording was taken
# against: llvm-profgen maps sample addresses through this ELF, and a different one silently
# produces a profile full of nonsense rather than an error.
REUSE=${REUSE_DATA:-0}
if [ "$REUSE" = 1 ]; then
  PID=""
  BIN=${PROF_BIN:?REUSE_DATA=1 needs PROF_BIN=/path/to/the/mysqld the recording was taken against}
  [ -x "$BIN" ] || { echo "FAIL: PROF_BIN=$BIN is not executable"; exit 1; }
else
  PID=$(pgrep -f -- "defaults-file=$CNF" | head -1)
  [ -n "$PID" ] || { echo "FAIL: no mysqld running under $CNF -- start the profiling binary first"; exit 1; }
  BIN=$(readlink -f /proc/$PID/exe)
fi
echo "=== icx-profgen $STAGE $(date -u +%FT%TZ)${REUSE:+${REUSE/0/}}"
[ "$REUSE" = 1 ] && echo "    MODE       = reusing an existing recording (no new perf record)"
echo "    mysqld pid = ${PID:-n/a (reuse mode)}"
echo "    binary     = $BIN"
echo "    md5        = $(md5sum "$BIN" | cut -d' ' -f1)"
echo "    profdir    = $PROFDIR"
# A binary with no line table cannot be attributed to source, and llvm-profgen's failure mode is a
# profile that looks fine and is nearly empty. Refuse up front instead.
# NOT `readelf ... | grep -q`. This script runs under `set -o pipefail`, and `grep -q` exits the
# moment it matches, which closes the pipe and kills readelf with SIGPIPE (141). pipefail then
# reports the whole pipeline as failed EVEN THOUGH THE MATCH SUCCEEDED, so the gate rejected a
# binary carrying 39 MB of .debug_line and the first cell died 4 minutes into its load. `grep -c`
# reads to EOF, so the producer never sees SIGPIPE.
if [ "$(readelf -SW "$BIN" | grep -c '\.debug_line')" -eq 0 ]; then
  echo "FAIL: $BIN has no .debug_line. Both profiled binaries must be built -gline-tables-only"
  echo "      (the -g twins: icxbase-g for freqmisp, icxhwpgo-g for mir)."
  exit 1
fi

# Busy share while recording. This is the number that decides whether a profile is worth anything:
# a cell that is idle because the load is too light records lock-waiting rather than work, and a
# cell pinned past saturation records spin paths. CELL_CPUS restricts the sum to the cell's own
# CPUs -- essential here, because a 8-CPU cell on a 192-thread box cannot move the whole-box figure
# off the floor, so whole-box busy would read as "idle" for every cell profile and tell us nothing.
cpu_snapshot() {   # prints "total idle" summed over CELL_CPUS, or over the whole box if unset
  local list=${CELL_CPUS:-}
  if [ -z "$list" ]; then
    awk '/^cpu /{i=$5; t=0; for(f=2;f<=NF;f++)t+=$f; print t" "i}' /proc/stat
    return
  fi
  # expand "0-3,96-99" into the set of cpuN names awk should match
  local want
  want=$(echo "$list" | tr ',' '\n' | while read -r r; do
           case "$r" in *-*) seq "${r%-*}" "${r#*-}" ;; *) echo "$r" ;; esac
         done | sed 's/^/cpu/' | paste -sd'|')
  awk -v want="^($want)$" '$1 ~ /^cpu[0-9]+$/ && $1 ~ want {
      i+=$5; for(f=2;f<=NF;f++) t+=$f } END { print t" "i }' /proc/stat
}
busy_before=$(cpu_snapshot)

case "$STAGE" in
  freqmisp) DATA=$PROFDIR/perf_hwpgo.data ;;
  mir)      DATA=$PROFDIR/mysql_mir.perf.data ;;
  *) echo "FAIL: unknown stage $STAGE"; exit 1 ;;
esac

if [ "$REUSE" = 1 ]; then
  [ -s "$DATA" ] || { echo "FAIL: REUSE_DATA=1 but there is no recording at $DATA"; exit 1; }
  echo "--- reusing $DATA ($(du -h "$DATA" | cut -f1)), recorded $(date -r "$DATA" -u +%FT%TZ)"
else
  case "$STAGE" in
  freqmisp)
    echo "--- perf record ${SECS}s, dual event"
    echo "      $LBR_SPEC"
    echo "      $MISP_SPEC"
    sudo perf record -b -o "$DATA" -e "$LBR_SPEC" -e "$MISP_SPEC" -p "$PID" -- sleep "$SECS" 2>&1 | tail -2
    ;;
  mir)
    echo "--- perf record ${SECS}s, single event"
    echo "      $MIR_SPEC"
    sudo perf record -b -o "$DATA" -e "$MIR_SPEC" -p "$PID" -- sleep "$SECS" 2>&1 | tail -2
    ;;
  esac
  # Hand the recording to this account: llvm-profgen runs perf script as US, not as root.
  sudo chown "$(id -un):" "$DATA" 2>/dev/null
fi

if [ "$REUSE" = 1 ]; then
  # Busy% belongs to the run that produced the recording, so report the stored value rather than
  # measuring an idle box now and filing it as if it described the profile.
  BUSY=$(cat "$PROFDIR/busy-$STAGE.txt" 2>/dev/null || echo "")
  echo "--- ${CELL_CPUS:+cell ($CELL_CPUS) }busy during the ORIGINAL record: ${BUSY:-unknown}%"
else
  busy_after=$(cpu_snapshot)
  BUSY=$(awk -v b="$busy_before" -v a="$busy_after" 'BEGIN{
    split(b,x," "); split(a,y," "); dt=y[1]-x[1]; di=y[2]-x[2];
    if (dt>0) printf "%.1f", 100*(1-di/dt); else print "0" }')
  echo "--- ${CELL_CPUS:+cell ($CELL_CPUS) }busy during record: ${BUSY}%"
  echo "$BUSY" > "$PROFDIR/busy-$STAGE.txt"
fi
BUSY=${BUSY:-0}
# Not fatal -- a thin profile is still worth keeping and comparing -- but it has to be shouted,
# because this is the single most common reason an FDO campaign comes back a null.
awk -v b="$BUSY" 'BEGIN{ if (b+0 < 50) print "    WARNING: under 50% busy. The profile will be"\
  " weighted towards waiting rather than work; raise VU for this cell before trusting its arms." }'
awk -v b="$BUSY" 'BEGIN{ if (b+0 > 95) print "    WARNING: over 95% busy -- at or past saturation."\
  " Past the peak a profile fills with lock-spin paths and costs the optimiser much of its gain." }'

[ -s "$DATA" ] || { echo "FAIL: perf wrote no data"; exit 1; }
echo "--- perf data: $(du -h "$DATA" | cut -f1)"

# NO sudo ON perf script, AND NO 2>/dev/null. Both mattered, and together they cost a 15-minute
# loaded run: the recording above is made by `sudo perf record` (which needs privileges) and then
# chowned to this account so llvm-profgen can read it. perf then REFUSES to read it back as root --
# "File ... not owned by current user or root (use -f to override)" -- so every verification below
# produced nothing, and with stderr discarded that was indistinguishable from "LBR did not engage".
# The recording had been perfect: 3.5M freq samples, 838k misp samples, full branch stacks.
# Read it as the owner, and let errors be seen.
SCRIPTERR=$PROFDIR/perf-script-$STAGE.err
echo "--- samples per event:"
perf script -i "$DATA" -F event 2>"$SCRIPTERR" | sort | uniq -c | sort -rn | head -6 | sed 's/^/      /'
grep -iE 'error|not owned|failed' "$SCRIPTERR" | head -3 | sed 's/^/      perf script: /'
BRSTACK=$(perf script -i "$DATA" -F brstack 2>/dev/null | head -2000 | grep -c .)
echo "--- brstack lines in first 2000 records: $BRSTACK"
if [ "$BRSTACK" -eq 0 ]; then
  echo "FAIL: no branch stacks in the recording, so llvm-profgen has nothing to work from."
  echo "      Before blaming LBR, check that perf can read the file AT ALL -- stderr was:"
  tail -5 "$SCRIPTERR" | sed 's/^/        /'
  exit 1
fi

# llvm-profgen reports a too-thin profile as a WARNING and still writes a file, so the warning is
# captured and echoed rather than dropped: it is the only signal that a profile is undersampled.
run_profgen() {  # $1 = output, $2.. = extra args
  local out=$1; shift
  local log=$PROFDIR/$(basename "$out").profgen.log
  "$PROFGEN" --binary="$BIN" --perfdata="$DATA" --output="$out" "$@" > "$log" 2>&1
  local rc=$?
  if [ $rc -ne 0 ]; then
    echo "  FAIL: llvm-profgen rc=$rc for $(basename "$out"):"; tail -8 "$log" | sed 's/^/        /'
    return 1
  fi
  [ -s "$out" ] || { echo "  FAIL: llvm-profgen wrote an empty $(basename "$out")"; return 1; }
  printf '  %-26s %-7s funcs=%s\n' "$(basename "$out")" "$(du -h "$out" | cut -f1)" \
         "$(grep -c '^[^ \t]' "$out" 2>/dev/null || echo '?')"
  grep -iE 'warning|recommend|too few|no samples' "$log" | sort -u | head -4 | sed 's/^/        NOTE: /'

  # THE GATE THAT MATTERS. llvm-profgen exits 0 and writes a plausibly-sized file even when it could
  # not map a single sample to a function -- which is exactly what a binary built with
  # -gline-tables-only but WITHOUT -fdebug-info-for-profiling produces here: "100.00% of samples are
  # from ranges that do not belong to any functions". Measured on this box, that combination yields a
  # 362-byte profile that looks fine, describes nothing, and would be consumed silently by the next
  # build. Anything above a few percent means the profiled binary's debug info is wrong, so fail.
  local bad
  bad=$(grep -oE '[0-9.]+%\([0-9]+/[0-9]+\) of samples are from ranges that do not belong' "$log" \
        | grep -oE '^[0-9.]+' | head -1)
  bad=${bad:-0}
  if awk -v b="$bad" 'BEGIN{exit !(b+0 > 20)}'; then
    echo "        FAIL: ${bad}% of samples belong to no function -- this profile describes nothing."
    echo "              The profiled binary needs -gline-tables-only AND -fdebug-info-for-profiling."
    return 1
  fi
  [ "${bad%.*}" -gt 0 ] 2>/dev/null && echo "        (${bad}% of samples unattributed, within tolerance)"
  return 0
}

echo "--- llvm-profgen ($("$PROFGEN" --version 2>&1 | awk '/LLVM version/{print $3}'))"
rc=0
case "$STAGE" in
freqmisp)
  run_profgen "$PROFDIR/mysql_hwpgo.freq.prof" --perf-event="$LBR_SPEC"  || rc=1
  run_profgen "$PROFDIR/mysql_hwpgo.misp.prof" --perf-event="$MISP_SPEC" || rc=1
  ;;
mir)
  # --format text and --call-graph-output are what make this rung different: the text profile feeds
  # -machine-sample-profile-file, and the call graph feeds the linker's --call-graph-ordering-file.
  run_profgen "$PROFDIR/mysqld.mir.prof" --format text --perf-event="$MIR_SPEC" \
              --call-graph-output="$PROFDIR/mysql.mir.cg" || rc=1
  if [ -s "$PROFDIR/mysql.mir.cg" ]; then
    printf '  %-26s %-7s edges=%s\n' "mysql.mir.cg" "$(du -h "$PROFDIR/mysql.mir.cg" | cut -f1)" \
           "$(grep -c . "$PROFDIR/mysql.mir.cg")"
  else
    echo "  FAIL: no call graph written -- the CG arms cannot be built"; rc=1
  fi
  ;;
esac

[ $rc -eq 0 ] || { echo "=== PROFGEN-FAILED $STAGE"; exit 1; }
echo "=== PROFGEN-DONE $STAGE $(date -u +%FT%TZ)"
