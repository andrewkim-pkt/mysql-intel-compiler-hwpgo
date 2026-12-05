# Environment for the ICX HWPGO campaign on the us-west-2 pair. Sourced by every client script.
# Derived from cfg/env.sh.example in the gcc pipeline; only the values below differ.
SRV_HOST=${SRV_HOST:-172.31.61.177}          # private IP: stable across stop/start, unlike the public one
SRV_USER=${SRV_USER:-ec2-user}
SRV_KEY=$HOME/.ssh/id_hwpgo                   # generated ON this client; its public half is in the server's authorized_keys
SRV_HOME=/home/ec2-user
SRV_DIR=$SRV_HOME/hwpgo
# WHOLE BOX, memory interleaved over the three SNC nodes. akim chose the tmpfs + VU-ladder
# measurement over a single-node cell, and `all`/`all` is also the closest this 1-socket/192-thread
# box can get to the reference document's `numactl -C 0-95,192-287 -m 0,1,2` on its 2-socket host.
SRV_CPUS=${SRV_CPUS:-all}
SRV_MEMNODE=${SRV_MEMNODE:-all}
SRV_PORT=3306
SRV_SOCK=/tmp/mysql.sock
SRV_DATADIR=/mnt/ramdisk/mysqldata
SRV_CNF=$SRV_DIR/my-c.cnf
HAMMERDB=${HAMMERDB:-$HOME/HammerDB-4.7}
RESULTS=$HOME/hwpgo-client/results
WORK=$HOME/hwpgo-client/work
export LD_LIBRARY_PATH=$HOME/hdblib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}   # real libmysqlclient.so.21 for mysqltcl
WAREHOUSES=${WAREHOUSES:-1536}   # same scale as the gcc campaign's reference platform, so the two are comparable
BUILD_VU=${BUILD_VU:-64}
RAMPUP=${RAMPUP:-2}
DURATION=${DURATION:-3}
MYSQL_USER=root
MYSQL_PASS=mysql

# The six measured arms, in the order the reference document lists them, and their install prefixes.
# The two -g twins are profiling inputs and are deliberately absent: they are never benchmarked.
# The 23 MEASURED binaries: 2 profile-free + the linker control + 4 arms x 5 collection cells.
# icxbase is FIRST so the mirrored pass puts the baseline at both ends of the run.
ICX_ARMS_SCREEN="icxbase icxbaselld icxlto"
for c in n0c4 n0c8 n1c4 n1c8 n1full; do
  for a in icxhwpgo icxhwpgofull icxltohwpgo icxltohwpgofull; do
    ICX_ARMS_SCREEN="$ICX_ARMS_SCREEN $a.$c"
  done
done
prefix_for() {
  # A per-cell arm is written arm.cell (e.g. icxhwpgofull.n1c8) so one token carries both, and the
  # cell suffix maps onto the install prefix the build script created.
  local arm=${1%%.*} cell=""
  case "$1" in *.*) cell="-${1#*.}" ;; esac
  case "$arm" in
    icxbase)         echo /opt/mysql-icx-base ;;
    icxbase-g)       echo /opt/mysql-icx-base-g ;;
    icxbaselld)      echo /opt/mysql-icx-base-lld ;;
    icxlto)          echo /opt/mysql-icx-lto ;;
    icxhwpgo)        echo "/opt/mysql-icx-hwpgo$cell" ;;
    icxhwpgofull)    echo "/opt/mysql-icx-hwpgo-full$cell" ;;
    icxltohwpgo)     echo "/opt/mysql-icx-lto-hwpgo$cell" ;;
    icxltohwpgofull) echo "/opt/mysql-icx-lto-hwpgo-full$cell" ;;
    *) echo "UNKNOWN-ARM-$1" ;;
  esac
}
mkdir -p "$RESULTS" "$WORK"
ssh_srv() { ssh -n -i "$SRV_KEY" -o BatchMode=yes -o StrictHostKeyChecking=no \
                -o ServerAliveInterval=15 -o ServerAliveCountMax=80 \
                "$SRV_USER@$SRV_HOST" "$@"; }
ssh_srv_in() { ssh -i "$SRV_KEY" -o BatchMode=yes -o StrictHostKeyChecking=no "$SRV_USER@$SRV_HOST" "$@"; }
scp_to()  { scp -q -i "$SRV_KEY" -o StrictHostKeyChecking=no "$@" "$SRV_USER@$SRV_HOST:$SRV_DIR/"; }
scp_from() { scp -q -i "$SRV_KEY" -o StrictHostKeyChecking=no "$SRV_USER@$SRV_HOST:$1" "$2"; }
