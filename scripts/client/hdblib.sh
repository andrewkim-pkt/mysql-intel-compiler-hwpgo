#!/bin/bash
# Stage 0, ON THE CLIENT: make HammerDB able to talk to MySQL at all.
#
# HammerDB 4.7 ships a prebuilt mysqltcl that is linked against libmysqlclient.so.21 -- the
# MySQL 8.0 client library -- and it bundles no copy of it. On a client that does not already
# have that exact soname, every HammerDB run dies at load time with:
#
#   couldn't load file ".../libmysqltcl3.052.so": libmysqlclient.so.21:
#   cannot open shared object file: No such file or directory
#
# A newer client library is NOT a substitute, and this is worth stating plainly because the
# substitution looks reasonable and fails late: Ubuntu 26.04 ships libmysqlclient.so.24 (MySQL
# 8.4), and presenting it as .so.21 through a symlink gets you
#
#   version `libmysqlclient_21.0' not found (required by .../libmysqltcl3.052.so)
#
# because the symbols are version-tagged. The DUT's own 8.4 build has soname 24 as well, so it
# cannot supply this either. Only a real soname-21 library works.
#
# This script puts one in $HWPGO_HOME/hdblib, which is the directory cfg/env.sh already places on
# LD_LIBRARY_PATH. Nothing is installed system-wide and the DUT is untouched.
set -uo pipefail
: "${HWPGO_HOME:=$HOME}"
HDBLIB=$HWPGO_HOME/hdblib
HAMMERDB=${HAMMERDB:-$HWPGO_HOME/HammerDB-4.7}
mkdir -p "$HDBLIB"

probe() {  # does HammerDB's MySQL driver load?
  [ -x "$HAMMERDB/hammerdbcli" ] || return 2
  echo 'puts "PROBE [catch {package require mysqltcl} r] $r"' > /tmp/hdblib-probe.tcl
  ( cd "$HAMMERDB" && LD_LIBRARY_PATH=$HDBLIB${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH} \
      ./hammerdbcli auto /tmp/hdblib-probe.tcl 2>&1 ) | grep -q 'PROBE 0'
}

if probe; then echo "  mysqltcl already loads -- nothing to do"; echo HDBLIB-DONE; exit 0; fi

# 1. already on the system under the right soname?
SYS=$(ldconfig -p 2>/dev/null | awk '/libmysqlclient\.so\.21/{print $NF; exit}')
if [ -n "$SYS" ] && [ -e "$SYS" ]; then
  echo "  found a system copy: $SYS"
  ln -sf "$SYS" "$HDBLIB/libmysqlclient.so.21"
else
  # 2. fetch the MySQL 8.0 client package from MySQL's own apt pool and unpack just the library.
  #    The version is discovered rather than pinned, so this does not rot when they publish a new
  #    8.0.x; any 8.0 release carries soname 21.
  command -v dpkg-deb >/dev/null || {
    echo "FAIL: no libmysqlclient.so.21 here and no dpkg-deb to unpack one."
    echo "      On an RPM client, 'mysql-community-libs' from the MySQL 8.0 yum repository"
    echo "      carries the same soname; extract libmysqlclient.so.21* into $HDBLIB."
    exit 1; }
  got=
  for rel in noble jammy focal; do
    idx="https://repo.mysql.com/apt/ubuntu/dists/$rel/mysql-8.0/binary-amd64/Packages.gz"
    curl -sf "$idx" -o /tmp/hdblib-P.gz || continue
    f=$(zcat /tmp/hdblib-P.gz | awk '/^Package: libmysqlclient21$/{p=1} p&&/^Filename:/{print $2; exit}')
    v=$(zcat /tmp/hdblib-P.gz | awk '/^Package: libmysqlclient21$/{p=1} p&&/^Version:/{print $2; exit}')
    [ -n "$f" ] || continue
    echo "  fetching libmysqlclient21 $v (from the $rel pool)"
    curl -sf "https://repo.mysql.com/apt/ubuntu/$f" -o /tmp/hdblib.deb || continue
    rm -rf /tmp/hdblib-x && mkdir -p /tmp/hdblib-x
    dpkg-deb -x /tmp/hdblib.deb /tmp/hdblib-x || continue
    find /tmp/hdblib-x -name 'libmysqlclient.so.21*' -exec cp -a {} "$HDBLIB"/ \;
    got=1; break
  done
  [ -n "$got" ] || { echo "FAIL: could not retrieve a soname-21 client library"; exit 1; }
fi

echo "  $HDBLIB now holds:"
ls -l "$HDBLIB" | tail -n +2 | sed 's/^/    /'

echo
if probe; then
  echo "  gate passed: HammerDB's mysqltcl loads"
  echo "  (cfg/env.sh already exports LD_LIBRARY_PATH=\$HWPGO_HOME/hdblib, so every stage picks it up)"
  echo HDBLIB-DONE
else
  echo "FAIL: the library is in place but mysqltcl still will not load. Run this to see why:"
  echo "      cd $HAMMERDB && LD_LIBRARY_PATH=$HDBLIB ldd lib/mysqltcl*/libmysqltcl*.so"
  exit 1
fi
