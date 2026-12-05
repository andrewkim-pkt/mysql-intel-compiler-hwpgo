#!/bin/bash
# Build the golden dataset ($WAREHOUSES warehouses), driven from the CLIENT. Initialises and starts
# the BASE arm on the server across the whole box: the loader is throughput-bound, and the pinned
# cell only matters when measuring. Nothing here may assume a core count -- CPUS=all means
# "no --physcpubind", which is correct on any topology.
set -uo pipefail
source ${HWPGO_HOME:-$HOME}/hwpgo-client/env.sh
LOG=$RESULTS/dsbuild-$(date -u +%Y%m%d-%H%M%S).log; exec > >(tee -a "$LOG") 2>&1
BASE=${BASE_PREFIX:-/opt/mysql-gcc15-base}
echo "=== $WAREHOUSES WH dataset build $(date -u +%FT%TZ)"
ssh_srv "cd $SRV_DIR && CPUS=all MEMNODE=all bash srv-c.sh init $BASE" 2>&1 | tail -4
ssh_srv "cd $SRV_DIR && CPUS=all MEMNODE=all bash srv-c.sh start $BASE" 2>&1 | tail -3
TCL=$WORK/schema-$WAREHOUSES.tcl
sed -e "s/@HOST@/$SRV_HOST/" -e "s/@WH@/$WAREHOUSES/" -e "s/@BUILDVU@/$BUILD_VU/" ${HWPGO_HOME:-$HOME}/hwpgo-client/schema.tcl.in > $TCL
grep -nE "@[A-Z_]+@|<[a-z-]+>" "$TCL" && { echo "!!! unsubstituted placeholder in $TCL (above)"; exit 1; }
echo "--- schema build start $(date -u +%T)"
time ( cd "$HAMMERDB" && ./hammerdbcli auto "$TCL" < /dev/null ) 2>&1 | grep -viE "^Vuser[0-9]+:(Loading|Elapsed|\.\.\.)" | tail -8
echo "--- row counts $(date -u +%T)"
ssh_srv "$BASE/bin/mysql -S $SRV_SOCK -uroot -p$MYSQL_PASS -N -B -e 'SELECT (SELECT COUNT(*) FROM tpcc.warehouse) w, (SELECT COUNT(*) FROM tpcc.district) d, (SELECT COUNT(*) FROM tpcc.order_line) ol, (SELECT COUNT(*) FROM tpcc.customer) c' 2>/dev/null"
ssh_srv "du -sh $SRV_DATADIR"
ssh_srv "cd $SRV_DIR && bash srv-c.sh stop" 2>&1 | tail -1
# Keep the RAM golden off the node the measurement will use. Left to first-touch its copy lands
# wherever cp happened to run -- on this hardware that filled one node to within 43 GB, and since
# innodb_numa_interleave defaults to ON, InnoDB then wants an even share of the buffer pool on
# that same node. Pick the emptiest node that is not SRV_MEMNODE; on a single-node machine there
# is none, GOLD_NODE stays empty and first-touch applies, which is correct there.
GOLD_NODE=${GOLD_NODE:-$(ssh_srv "numactl -H | awk -v skip=$SRV_MEMNODE '
  /^node [0-9]+ free:/ { if (\$2+0 != skip && \$4+0 > best) { best=\$4+0; pick=\$2+0 } }
  END { if (best > 0) print pick }'" | tr -d '\r ')}
echo "--- golden copy placed on node ${GOLD_NODE:-<first-touch>} (measurement node is $SRV_MEMNODE)"
ssh_srv "cd $SRV_DIR && GOLD_NODE=$GOLD_NODE bash um-dataset2.sh golden" 2>&1 | grep -E 'real|golden|G'
echo "=== DSBUILD-DONE $(date -u +%FT%TZ)"
