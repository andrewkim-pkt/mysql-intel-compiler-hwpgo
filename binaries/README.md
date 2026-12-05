# Binaries

The baseline plus every arm that is top-5 by **either** ranking criterion, gzipped.
`MANIFEST.txt` carries the **uncompressed** md5 and byte size of each, which is what `md5sum` on
the decompressed file should match.

The baseline is included deliberately: without it, none of the reported gains can be verified.

## Why eight files and not five

The best arm depends on where load sits relative to the throughput knee at ~128 VU, so there are
two defensible top-5 lists. Four arms appear in both; the union is seven arms plus the baseline.

| file | top-5 by peak (128 VU) | top-5 by mean (6 rungs) | peak NOPM | vs base | mean |
|---|:--:|:--:|---:|---:|---:|
| `mysqld-icxltohwpgofull.n1c4.gz` | **1** | 3 | **1,038,459** | **+15.34%** | +16.61% |
| `mysqld-icxltohwpgo.n1c4.gz` | 2 | — | 1,026,932 | +14.06% | +14.88% |
| `mysqld-icxhwpgo.n0c8.gz` | 3 | 2 | 1,025,728 | +13.93% | +17.19% |
| `mysqld-icxhwpgo.n1full.gz` | 4 | 5 | 1,023,154 | +13.65% | +15.52% |
| `mysqld-icxhwpgo.n1c8.gz` | 5 | **1** | 1,021,638 | +13.48% | **+20.05%** |
| `mysqld-icxltohwpgofull.n1full.gz` | — | 4 | 1,007,517 | +11.91% | +15.86% |
| `mysqld-icxhwpgo.n1c4.gz` | — | — | 1,016,403 | +12.90% | +15.12% |
| `mysqld-icxbase.gz` | baseline | baseline | 900,307 | — | — |

`icxhwpgo.n1c4` is top-5 by neither metric (rank 7 by peak, 6 by mean) and is included only
because it was packaged before the final mirrored data was in. It is a perfectly good arm, just not
a recommended one.

The error bar at 128 VU is 1.24%, so ranks 2–5 by peak span 0.58pp and are a four-way statistical
tie. Only rank 1 is separable from that group.

## Which to take

- **At or below peak load:** `icxltohwpgofull.n1c4` — highest absolute throughput measured anywhere.
- **Routinely over-subscribed:** `icxhwpgo.n1c8` — +31.06% at 512 VU (696,713 NOPM against the
  baseline's 531,599), at the cost of 1.7pp at the peak.

## Requirements

Full detail in [../docs/09-recommendations.md](../docs/09-recommendations.md#using-a-shipped-binary).
In short these need the Intel oneAPI 2026.2 runtime at its rpath
(`/opt/intel/oneapi/compiler/2026.2/lib`), a Granite Rapids CPU — they use AVX-512 and AMX and will
fault elsewhere — and a MySQL 8.4.8 installation to sit in.

```bash
gunzip -c mysqld-icxltohwpgofull.n1c4.gz > /usr/local/mysql/bin/mysqld
chmod 755 /usr/local/mysql/bin/mysqld
md5sum /usr/local/mysql/bin/mysqld          # compare against MANIFEST.txt
ldd /usr/local/mysql/bin/mysqld | grep -i 'not found'   # must print nothing
```
