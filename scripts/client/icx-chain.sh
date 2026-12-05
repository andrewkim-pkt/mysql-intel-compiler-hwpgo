#!/bin/bash
# Build every profile-consuming arm for every PMU collection cell, end to end, from the CLIENT.
# Resumable: each finished step drops a marker in $STATE, so a re-run picks up where it stopped.
#
#   bash icx-chain.sh                 all five cells
#   CELLS="n0c4 n1full" icx-chain.sh  just those
#
# THE LADDER PER CELL, and why the order cannot be rearranged:
#
#   1. collect freqmisp   load icxbase-g pinned to the cell -> freq.prof + misp.prof
#   2. build  icxhwpgo    consumes freq + misp
#   3. build  icxhwpgo-g  same codegen + line tables; exists only to be profiled in step 4
#   4. collect mir        load icxhwpgo-g pinned to the cell -> mir.prof + mir.cg
#   5. build  icxhwpgofull       freq + misp + MIR + CG
#   6. build  icxltohwpgo        ThinLTO + freq + misp
#   7. build  icxltohwpgofull    ThinLTO + freq + misp + MIR + CG
#
# Step 4 needs step 3's binary and steps 5-7 need step 4's profiles, so the cell is a strict
# sequence -- the reference document is explicit that the MIR profile comes from a binary already
# optimised with freq+misp. Cells are independent of each other, but they share one database host,
# so they run one after another too.
#
# icxbase, icxbase-g and icxlto are NOT built here: they consume no profile, belong to no cell, and
# are built once up front. ICX+ThinLTO in particular would be five identical binaries.
set -uo pipefail
source ${ENVSH:-$HOME/hwpgo-client/env.sh}
G=$HOME/hwpgo-client
STATE=$G/chain-state; mkdir -p "$STATE"
CELLS=${CELLS:-"n0c4 n0c8 n1c4 n1c8 n1full"}
LOG=$RESULTS/chain-$(date -u +%Y%m%d-%H%M%S).log
exec > >(tee -a "$LOG") 2>&1

exec 9>"$STATE/.lock"; flock -n 9 || { echo "another icx-chain is already running"; exit 1; }

echo "=== icx-chain $(date -u +%FT%TZ)"
echo "    cells : $CELLS"
echo "    state : $STATE  (delete a marker to force that step to re-run)"

# Everything below depends on the dataset and on the three profile-free arms. Check once, loudly,
# rather than failing per cell: a missing golden would otherwise produce five cells of garbage.
for p in /opt/mysql-icx-base /opt/mysql-icx-base-g; do
  ssh_srv "test -x $p/bin/mysqld" || { echo "FAIL: $p is not built. Build the profile-free arms first:"; \
    echo "      ssh server 'bash ~/my-build-icx.sh icxbase && bash ~/my-build-icx.sh icxbase-g'"; exit 1; }
done
ssh_srv "test -d /mnt/ramdisk/golden" || { echo "FAIL: no golden dataset at /mnt/ramdisk/golden."; \
  echo "      Run ds-build.sh first, or um-dataset2.sh mount after a reboot."; exit 1; }

step() {   # step <marker> <description> <command...>
  local marker=$1 desc=$2; shift 2
  if [ -f "$STATE/$marker" ]; then
    echo "--- SKIP  $desc (already done)"
    return 0
  fi
  echo "--- START $desc  $(date -u +%FT%TZ)"
  if "$@"; then
    touch "$STATE/$marker"
    echo "--- OK    $desc  $(date -u +%FT%TZ)"
    return 0
  fi
  echo "--- FAIL  $desc  $(date -u +%FT%TZ)"
  return 1
}

build_remote() {  # build_remote <arm> <cell>
  local arm=$1 cell=$2
  # PROF_DIR is passed EXPLICITLY rather than relying on the build script's default agreeing with
  # the collector's output path. They disagreed once (~/hwpgo-icx/profiles-* vs ~/hwpgo/profiles-*)
  # and every build failed its profile gate; stating the contract here makes that impossible to
  # reintroduce by editing either script alone.
  ssh_srv "TAG=$cell PROF_DIR=$SRV_DIR/profiles-$cell bash \$HOME/my-build-icx.sh $arm" 2>&1 \
    | grep -E 'my-build-icx|prefix|compiler|cmake rc|built in|profile |version |md5 |\.text|func sects|FAIL|COMPLETE|WARNING'
  # ssh_srv's exit status is the remote script's, but the pipe above replaces it -- take it from
  # PIPESTATUS or a failed build would be marked done and silently measured as its parent.
  return "${PIPESTATUS[0]}"
}

failed=""
for cell in $CELLS; do
  echo
  echo "##### cell $cell #####"
  ok=1
  step "$cell.freqmisp" "collect freq+misp on $cell" \
       bash "$G/icx-collect.sh" "$cell" freqmisp || ok=0
  [ $ok = 1 ] && { step "$cell.icxhwpgo"   "build icxhwpgo $cell"   build_remote icxhwpgo   "$cell" || ok=0; }
  [ $ok = 1 ] && { step "$cell.icxhwpgo-g" "build icxhwpgo-g $cell" build_remote icxhwpgo-g "$cell" || ok=0; }
  [ $ok = 1 ] && { step "$cell.mir"        "collect MIR+CG on $cell" \
       bash "$G/icx-collect.sh" "$cell" mir || ok=0; }
  [ $ok = 1 ] && { step "$cell.icxhwpgofull"    "build icxhwpgofull $cell"    build_remote icxhwpgofull    "$cell" || ok=0; }
  [ $ok = 1 ] && { step "$cell.icxltohwpgo"     "build icxltohwpgo $cell"     build_remote icxltohwpgo     "$cell" || ok=0; }
  [ $ok = 1 ] && { step "$cell.icxltohwpgofull" "build icxltohwpgofull $cell" build_remote icxltohwpgofull "$cell" || ok=0; }
  if [ $ok = 1 ]; then echo "##### cell $cell COMPLETE"; else failed="$failed $cell"; echo "##### cell $cell INCOMPLETE -- later cells still attempted"; fi
done

echo
echo "=== built binaries ==="
ssh_srv 'ls -d /opt/mysql-icx-* 2>/dev/null | while read d; do printf "  %-40s %s\n" "$(basename $d)" "$(md5sum $d/bin/mysqld 2>/dev/null | cut -c1-12)"; done'
# Two arms built from different cells MUST differ. Identical md5s across cells would mean the
# profiles were identical or ignored, and the whole five-cell question would be answered with the
# same binary measured five times.
echo "=== distinct md5s among the per-cell arms (expect one per cell per arm) ==="
ssh_srv 'for a in hwpgo hwpgo-full lto-hwpgo lto-hwpgo-full; do
   n=$(ls -d /opt/mysql-icx-$a-* 2>/dev/null | while read d; do md5sum $d/bin/mysqld 2>/dev/null | cut -d" " -f1; done | sort -u | wc -l)
   c=$(ls -d /opt/mysql-icx-$a-* 2>/dev/null | wc -l)
   printf "  %-16s %s distinct md5 across %s cells\n" "$a" "$n" "$c"
 done'
[ -z "$failed" ] || { echo "=== CHAIN-INCOMPLETE, cells failed:$failed"; exit 1; }
echo "=== CHAIN-DONE $(date -u +%FT%TZ)"
