# Binaries

Five best `mysqld` binaries plus the baseline, gzipped. `MANIFEST.txt` carries the **uncompressed**
md5 and byte size of each, which is what `md5sum` on the decompressed file should match.

The baseline is included deliberately: without it, none of the reported gains can be verified.

Requirements before these will run, and why, are in
[../docs/09-recommendations.md](../docs/09-recommendations.md#using-a-shipped-binary) — in short,
they need the Intel oneAPI 2026.2 runtime at its rpath, a Granite Rapids CPU (they use AVX-512 and
AMX), and a MySQL 8.4.8 installation to sit in.
