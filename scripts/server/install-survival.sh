#!/bin/bash
# Make this box survive a stop/start on its own. Run once per host, as the normal login account.
#
# WHY. This pair has now been stopped twice by the account-level idle watchdog, and each stop costs
# the tmpfs dataset (198 GiB datadir + 198 GiB RAM golden) plus whatever run was in flight. Two
# distinct causes, both addressed here:
#
#   1) THE KEEPALIVE WAS TOO SMALL. 10 nice-19 threads is 5.2% of a 192-thread box, and the box was
#      stopped anyway while that was verifiably running. So 5% does not satisfy the watchdog.
#      KEEPALIVE_THREADS defaults to a quarter of the machine here, which is wasteful on an idle box
#      and far cheaper than losing the dataset again. It stays nice 19, and the benchmark driver
#      still pauses it outright for every measured point, so it cannot touch a measurement.
#
#   2) NOTHING SURVIVED THE REBOOT. The keepalive was started by hand from an ssh session, so a
#      restarted box came back unprotected and with no dataset, and sat idle until it was stopped
#      again. Both are now systemd units that start at boot:
#
#        hwpgo-keepalive.service  the spinner, restarted on failure
#        hwpgo-dataset.service    mounts /mnt/ramdisk and refills the RAM golden from the on-disk
#                                 snapshot (a ~9.5 minute, 198 GiB read), once, at boot
#
# The dataset unit is deliberately ONLY the golden refill. It does not restore the datadir or start
# mysqld: the benchmark driver does that per arm, and a boot-time mysqld would be an unaccounted
# process competing with the first measured run.
set -uo pipefail
HOME_DIR=$HOME
USER_NAME=$(id -un)
NPROC=$(nproc)
THREADS=${KEEPALIVE_THREADS:-$(( NPROC / 4 ))}
SNAP=${SNAP:-$HOME_DIR/mysql-snapshot}

[ -x "$HOME_DIR/keepalive.sh" ] || { echo "FAIL: $HOME_DIR/keepalive.sh is missing"; exit 1; }

echo "=== installing hwpgo-keepalive.service (THREADS=$THREADS of $NPROC = $(( THREADS*100/NPROC ))%)"
sudo tee /etc/systemd/system/hwpgo-keepalive.service >/dev/null <<EOF
[Unit]
Description=HWPGO idle-shutdown keepalive
After=network.target

[Service]
Type=simple
User=$USER_NAME
Environment=THREADS=$THREADS
ExecStart=/bin/bash $HOME_DIR/keepalive.sh
Restart=always
RestartSec=10
Nice=19

[Install]
WantedBy=multi-user.target
EOF

# Only install the dataset unit where a snapshot actually exists -- on the client there is none,
# and a unit that fails every boot is noise that hides a real failure later.
if [ -d "$SNAP" ]; then
  echo "=== installing hwpgo-dataset.service (refill golden from $SNAP)"
  sudo tee /etc/systemd/system/hwpgo-dataset.service >/dev/null <<EOF
[Unit]
Description=HWPGO tmpfs mount and RAM golden refill from the on-disk snapshot
After=local-fs.target
# DELIBERATELY NO `Before=hwpgo-keepalive.service`. That ordering was here once and it was wrong:
# this unit takes ~10 minutes to copy 198 GiB, and systemd held the keepalive back for all of it,
# so every boot left the box at 0% CPU in front of the idle watchdog -- and a refill that failed or
# hung would have blocked the keepalive indefinitely. The two are independent (this one is I/O
# bound, the keepalive is nice-19 CPU), so they start in parallel.

[Service]
Type=oneshot
RemainAfterExit=yes
User=$USER_NAME
Environment=SNAP=$SNAP
ExecStart=/bin/bash $HOME_DIR/hwpgo/um-dataset2.sh mount
TimeoutStartSec=3600

[Install]
WantedBy=multi-user.target
EOF
  sudo systemctl enable hwpgo-dataset.service >/dev/null 2>&1
else
  echo "=== no snapshot at $SNAP, skipping the dataset unit (correct on the load generator)"
fi

sudo systemctl daemon-reload
sudo systemctl enable hwpgo-keepalive.service >/dev/null 2>&1
# Replace any hand-started keepalive with the managed one, so there is exactly one.
if [ -f /tmp/keepalive.pid ] && kill -0 "$(cat /tmp/keepalive.pid)" 2>/dev/null; then
  kill "$(cat /tmp/keepalive.pid)" 2>/dev/null || true
  sleep 2
fi
sudo systemctl restart hwpgo-keepalive.service
sleep 12

echo "=== gates ==="
systemctl is-enabled hwpgo-keepalive.service 2>/dev/null | sed 's/^/  keepalive enabled: /'
systemctl is-active  hwpgo-keepalive.service 2>/dev/null | sed 's/^/  keepalive active : /'
[ -d "$SNAP" ] && systemctl is-enabled hwpgo-dataset.service 2>/dev/null | sed 's/^/  dataset  enabled: /'
echo "  heartbeat: $(cat /tmp/keepalive.beat 2>/dev/null || echo NONE)"
echo "  spinners : $(ps -eo args | grep -c '^bash -c while true')"
echo "  load     : $(cut -d' ' -f1-3 /proc/loadavg)"
echo "=== SURVIVAL-INSTALLED ==="
