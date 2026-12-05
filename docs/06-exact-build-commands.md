# Exact build command for every binary

Generated from the same flag logic as `scripts/server/my-build-icx.sh`, so these cannot drift from
what was actually built. Every arm uses the identical cmake argument list; only the four flag
variables differ. `$PROF` is the collection cell's profile directory.

Two arms are **profiling twins** and are never benchmarked — they exist only to be sampled.
Two arms are **profile-free** and are therefore built once and shared by all five cells.

## Profile-free arms (built once, shared by all cells)

### `icxbase`

Install prefix: `/opt/mysql-icx-base`  
Profiles consumed: none — this is the measured baseline

```bash
rm -rf $HOME/build-icxbase && mkdir -p $HOME/build-icxbase
cd $HOME/build-icxbase
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-base \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxbaselld`

Install prefix: `/opt/mysql-icx-base-lld`  
Profiles consumed: none — linker control arm

```bash
rm -rf $HOME/build-icxbaselld && mkdir -p $HOME/build-icxbaselld
cd $HOME/build-icxbaselld
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-base-lld \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20" \
  -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxlto`

Install prefix: `/opt/mysql-icx-lto`  
Profiles consumed: none

```bash
rm -rf $HOME/build-icxlto && mkdir -p $HOME/build-icxlto
cd $HOME/build-icxlto
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

## Profiling twins (never benchmarked)

### `icxbase-g`

Install prefix: `/opt/mysql-icx-base-g`  
Profiles consumed: none — produces freq+misp in stage 4

```bash
rm -rf $HOME/build-icxbase-g && mkdir -p $HOME/build-icxbase-g
cd $HOME/build-icxbase-g
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-base-g \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgo-g` — cell `n0c4`

Install prefix: `/opt/mysql-icx-hwpgo-g-n0c4`  
Profiles consumed: `freq.prof` + `misp.prof` — produces MIR+CG in stage 6

```bash
PROF=$HOME/hwpgo/profiles-n0c4
rm -rf $HOME/build-icxhwpgo-g-n0c4 && mkdir -p $HOME/build-icxhwpgo-g-n0c4
cd $HOME/build-icxhwpgo-g-n0c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-g-n0c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgo-g` — cell `n0c8`

Install prefix: `/opt/mysql-icx-hwpgo-g-n0c8`  
Profiles consumed: `freq.prof` + `misp.prof` — produces MIR+CG in stage 6

```bash
PROF=$HOME/hwpgo/profiles-n0c8
rm -rf $HOME/build-icxhwpgo-g-n0c8 && mkdir -p $HOME/build-icxhwpgo-g-n0c8
cd $HOME/build-icxhwpgo-g-n0c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-g-n0c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgo-g` — cell `n1c4`

Install prefix: `/opt/mysql-icx-hwpgo-g-n1c4`  
Profiles consumed: `freq.prof` + `misp.prof` — produces MIR+CG in stage 6

```bash
PROF=$HOME/hwpgo/profiles-n1c4
rm -rf $HOME/build-icxhwpgo-g-n1c4 && mkdir -p $HOME/build-icxhwpgo-g-n1c4
cd $HOME/build-icxhwpgo-g-n1c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-g-n1c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgo-g` — cell `n1c8`

Install prefix: `/opt/mysql-icx-hwpgo-g-n1c8`  
Profiles consumed: `freq.prof` + `misp.prof` — produces MIR+CG in stage 6

```bash
PROF=$HOME/hwpgo/profiles-n1c8
rm -rf $HOME/build-icxhwpgo-g-n1c8 && mkdir -p $HOME/build-icxhwpgo-g-n1c8
cd $HOME/build-icxhwpgo-g-n1c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-g-n1c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgo-g` — cell `n1full`

Install prefix: `/opt/mysql-icx-hwpgo-g-n1full`  
Profiles consumed: `freq.prof` + `misp.prof` — produces MIR+CG in stage 6

```bash
PROF=$HOME/hwpgo/profiles-n1full
rm -rf $HOME/build-icxhwpgo-g-n1full && mkdir -p $HOME/build-icxhwpgo-g-n1full
cd $HOME/build-icxhwpgo-g-n1full
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-g-n1full \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -gline-tables-only -fdebug-info-for-profiling" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

## Measured per-cell arms

---

### `icxhwpgo` — cell `n0c4`

Install prefix: `/opt/mysql-icx-hwpgo-n0c4`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n0c4
rm -rf $HOME/build-icxhwpgo-n0c4 && mkdir -p $HOME/build-icxhwpgo-n0c4
cd $HOME/build-icxhwpgo-n0c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-n0c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgofull` — cell `n0c4`

Install prefix: `/opt/mysql-icx-hwpgo-full-n0c4`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n0c4
rm -rf $HOME/build-icxhwpgofull-n0c4 && mkdir -p $HOME/build-icxhwpgofull-n0c4
cd $HOME/build-icxhwpgofull-n0c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-full-n0c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgo` — cell `n0c4`

Install prefix: `/opt/mysql-icx-lto-hwpgo-n0c4`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n0c4
rm -rf $HOME/build-icxltohwpgo-n0c4 && mkdir -p $HOME/build-icxltohwpgo-n0c4
cd $HOME/build-icxltohwpgo-n0c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-n0c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgofull` — cell `n0c4`

Install prefix: `/opt/mysql-icx-lto-hwpgo-full-n0c4`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n0c4
rm -rf $HOME/build-icxltohwpgofull-n0c4 && mkdir -p $HOME/build-icxltohwpgofull-n0c4
cd $HOME/build-icxltohwpgofull-n0c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-full-n0c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

---

### `icxhwpgo` — cell `n0c8`

Install prefix: `/opt/mysql-icx-hwpgo-n0c8`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n0c8
rm -rf $HOME/build-icxhwpgo-n0c8 && mkdir -p $HOME/build-icxhwpgo-n0c8
cd $HOME/build-icxhwpgo-n0c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-n0c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgofull` — cell `n0c8`

Install prefix: `/opt/mysql-icx-hwpgo-full-n0c8`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n0c8
rm -rf $HOME/build-icxhwpgofull-n0c8 && mkdir -p $HOME/build-icxhwpgofull-n0c8
cd $HOME/build-icxhwpgofull-n0c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-full-n0c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgo` — cell `n0c8`

Install prefix: `/opt/mysql-icx-lto-hwpgo-n0c8`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n0c8
rm -rf $HOME/build-icxltohwpgo-n0c8 && mkdir -p $HOME/build-icxltohwpgo-n0c8
cd $HOME/build-icxltohwpgo-n0c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-n0c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgofull` — cell `n0c8`

Install prefix: `/opt/mysql-icx-lto-hwpgo-full-n0c8`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n0c8
rm -rf $HOME/build-icxltohwpgofull-n0c8 && mkdir -p $HOME/build-icxltohwpgofull-n0c8
cd $HOME/build-icxltohwpgofull-n0c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-full-n0c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

---

### `icxhwpgo` — cell `n1c4`

Install prefix: `/opt/mysql-icx-hwpgo-n1c4`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n1c4
rm -rf $HOME/build-icxhwpgo-n1c4 && mkdir -p $HOME/build-icxhwpgo-n1c4
cd $HOME/build-icxhwpgo-n1c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-n1c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgofull` — cell `n1c4`

Install prefix: `/opt/mysql-icx-hwpgo-full-n1c4`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n1c4
rm -rf $HOME/build-icxhwpgofull-n1c4 && mkdir -p $HOME/build-icxhwpgofull-n1c4
cd $HOME/build-icxhwpgofull-n1c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-full-n1c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgo` — cell `n1c4`

Install prefix: `/opt/mysql-icx-lto-hwpgo-n1c4`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n1c4
rm -rf $HOME/build-icxltohwpgo-n1c4 && mkdir -p $HOME/build-icxltohwpgo-n1c4
cd $HOME/build-icxltohwpgo-n1c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-n1c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgofull` — cell `n1c4`

Install prefix: `/opt/mysql-icx-lto-hwpgo-full-n1c4`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n1c4
rm -rf $HOME/build-icxltohwpgofull-n1c4 && mkdir -p $HOME/build-icxltohwpgofull-n1c4
cd $HOME/build-icxltohwpgofull-n1c4
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-full-n1c4 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

---

### `icxhwpgo` — cell `n1c8`

Install prefix: `/opt/mysql-icx-hwpgo-n1c8`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n1c8
rm -rf $HOME/build-icxhwpgo-n1c8 && mkdir -p $HOME/build-icxhwpgo-n1c8
cd $HOME/build-icxhwpgo-n1c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-n1c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgofull` — cell `n1c8`

Install prefix: `/opt/mysql-icx-hwpgo-full-n1c8`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n1c8
rm -rf $HOME/build-icxhwpgofull-n1c8 && mkdir -p $HOME/build-icxhwpgofull-n1c8
cd $HOME/build-icxhwpgofull-n1c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-full-n1c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgo` — cell `n1c8`

Install prefix: `/opt/mysql-icx-lto-hwpgo-n1c8`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n1c8
rm -rf $HOME/build-icxltohwpgo-n1c8 && mkdir -p $HOME/build-icxltohwpgo-n1c8
cd $HOME/build-icxltohwpgo-n1c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-n1c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgofull` — cell `n1c8`

Install prefix: `/opt/mysql-icx-lto-hwpgo-full-n1c8`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n1c8
rm -rf $HOME/build-icxltohwpgofull-n1c8 && mkdir -p $HOME/build-icxltohwpgofull-n1c8
cd $HOME/build-icxltohwpgofull-n1c8
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-full-n1c8 \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

---

### `icxhwpgo` — cell `n1full`

Install prefix: `/opt/mysql-icx-hwpgo-n1full`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n1full
rm -rf $HOME/build-icxhwpgo-n1full && mkdir -p $HOME/build-icxhwpgo-n1full
cd $HOME/build-icxhwpgo-n1full
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-n1full \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxhwpgofull` — cell `n1full`

Install prefix: `/opt/mysql-icx-hwpgo-full-n1full`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n1full
rm -rf $HOME/build-icxhwpgofull-n1full && mkdir -p $HOME/build-icxhwpgofull-n1full
cd $HOME/build-icxhwpgofull-n1full
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-hwpgo-full-n1full \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgo` — cell `n1full`

Install prefix: `/opt/mysql-icx-lto-hwpgo-n1full`  
Profiles consumed: `freq.prof` + `misp.prof`

```bash
PROF=$HOME/hwpgo/profiles-n1full
rm -rf $HOME/build-icxltohwpgo-n1full && mkdir -p $HOME/build-icxltohwpgo-n1full
cd $HOME/build-icxltohwpgo-n1full
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-n1full \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

### `icxltohwpgofull` — cell `n1full`

Install prefix: `/opt/mysql-icx-lto-hwpgo-full-n1full`  
Profiles consumed: `freq.prof` + `misp.prof` + `mysqld.mir.prof` + `mysql.mir.cg`

```bash
PROF=$HOME/hwpgo/profiles-n1full
rm -rf $HOME/build-icxltohwpgofull-n1full && mkdir -p $HOME/build-icxltohwpgofull-n1full
cd $HOME/build-icxltohwpgofull-n1full
cmake $HOME/mysql-8.4.8 \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_INSTALL_PREFIX=/opt/mysql-icx-lto-hwpgo-full-n1full \
  -DCMAKE_C_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icx \
  -DCMAKE_CXX_COMPILER=/opt/intel/oneapi/compiler/2026.2/bin/icpx \
  -DCMAKE_C_FLAGS="-O3 -march=native -mtune=native -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_CXX_FLAGS="-O3 -march=native -mtune=native -std=gnu++20 -flto=thin -fprofile-sample-use=$PROF/mysql_hwpgo.freq.prof -mllvm -unpredictable-hints-file=$PROF/mysql_hwpgo.misp.prof -mllvm -machine-pseudo-probe-for-profiling=pre-ra -mllvm -machine-sample-profile-file=$PROF/mysqld.mir.prof -ffunction-sections" \
  -DCMAKE_EXE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,--export-dynamic -Wl,--call-graph-ordering-file=$PROF/mysql.mir.cg -Wl,--no-warn-symbol-ordering -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_SHARED_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_MODULE_LINKER_FLAGS="-flto=thin -fuse-ld=/opt/intel/oneapi/compiler/2026.2/bin/compiler/ld.lld -Wl,-rpath,/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_INSTALL_RPATH="/opt/intel/oneapi/compiler/2026.2/lib" \
  -DCMAKE_BUILD_RPATH_USE_ORIGIN=ON \
  -DFORCE_UNSUPPORTED_COMPILER=ON \
  -DCMAKE_CXX_STANDARD=20 -DCMAKE_CXX_STANDARD_REQUIRED=ON \
  -DSYSCONFDIR=/etc/mysql \
  -DWITH_SSL=system -DWITH_ZLIB=bundled \
  -DWITH_NUMA=ON -DENABLED_LOCAL_INFILE=ON \
  -DWITH_NDB=OFF -DWITH_NDBCLUSTER=OFF \
  -DWITH_UNIT_TESTS=OFF -DWITH_ROUTER=OFF \
  -DWITH_BOOST=$HOME/mysql-8.4.8/extra/boost/boost_1_84_0 \
  -DFORCE_INSOURCE_BUILD=OFF
make -j$(nproc)
sudo make install
```

