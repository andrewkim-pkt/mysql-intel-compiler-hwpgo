# Results — all 23 binaries, all 6 VU points

Mirrored **n=2**: every number below is the mean of a forward-pass and a reverse-pass measurement,
46 runs apart. NOPM = New Orders Per Minute (HammerDB TPROC-C).

## The error bar, measured not assumed

The baseline was measured twice, at opposite ends of the 46-run sequence. The gap between those two
measurements of a byte-identical binary is this campaign's noise floor:

| VU | pass A | pass B | spread |
|---|---:|---:|---:|
| 32 | 248,722 | 255,027 | +2.54% |
| 64 | 516,006 | 521,408 | +1.05% |
| **128** | 905,909 | 894,706 | **−1.24%** |
| 256 | 595,433 | 583,782 | −1.96% |
| 512 | 543,864 | 519,335 | −4.51% |
| 1024 | 545,830 | 514,696 | −5.71% |

**Read this before reading any gain.** At the 128 VU peak, differences above roughly 2% are real and
smaller ones are not. In the 512–1024 VU region the noise is 4.5–5.7%, so only large differences
mean anything there.

## Full table

| arm | 32 VU | % | 64 VU | % | **128 VU** | **%** | 256 VU | % | 512 VU | % | 1024 VU | % | mean % |
|---|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|---:|
| `icxbase` | 251,874 | — | 518,707 | — | 900,307 | — | 589,607 | — | 531,599 | — | 530,263 | — | +0.00% |
| `icxbaselld` | 254,833 | +1.17% | 526,844 | +1.57% | 903,221 | +0.32% | 576,385 | -2.24% | 527,627 | -0.75% | 527,178 | -0.58% | -0.08% |
| `icxlto` | 264,609 | +5.06% | 539,274 | +3.97% | 936,686 | +4.04% | 632,803 | +7.33% | 549,516 | +3.37% | 559,186 | +5.45% | +4.87% |
| `icxhwpgo.n0c4` | 270,090 | +7.23% | 553,588 | +6.72% | 1,010,810 | +12.27% | 707,463 | +19.99% | 625,416 | +17.65% | 617,081 | +16.37% | +13.37% |
| `icxhwpgofull.n0c4` | 276,588 | +9.81% | 565,656 | +9.05% | 981,290 | +9.00% | 683,240 | +15.88% | 610,485 | +14.84% | 603,878 | +13.88% | +12.08% |
| `icxltohwpgo.n0c4` | 282,982 | +12.35% | 579,852 | +11.79% | 1,012,977 | +12.51% | 688,643 | +16.80% | 617,786 | +16.21% | 616,660 | +16.29% | +14.33% |
| `icxltohwpgofull.n0c4` | 274,419 | +8.95% | 559,111 | +7.79% | 989,266 | +9.88% | 694,709 | +17.83% | 637,115 | +19.85% | 635,120 | +19.77% | +14.01% |
| `icxhwpgo.n0c8` | 276,769 | +9.88% | 549,124 | +5.86% | 1,025,728 | +13.93% | 732,736 | +24.28% | 660,601 | +24.27% | 662,504 | +24.94% | +17.19% |
| `icxhwpgofull.n0c8` | 268,514 | +6.61% | 549,527 | +5.94% | 963,455 | +7.01% | 666,151 | +12.98% | 602,411 | +13.32% | 608,782 | +14.81% | +10.11% |
| `icxltohwpgo.n0c8` | 281,467 | +11.75% | 577,034 | +11.24% | 978,204 | +8.65% | 661,337 | +12.17% | 582,101 | +9.50% | 581,866 | +9.73% | +10.51% |
| `icxltohwpgofull.n0c8` | 279,677 | +11.04% | 560,419 | +8.04% | 974,538 | +8.25% | 682,890 | +15.82% | 623,188 | +17.23% | 620,627 | +17.04% | +12.90% |
| `icxhwpgo.n1c4` | 276,973 | +9.96% | 571,703 | +10.22% | 1,016,403 | +12.90% | 704,551 | +19.50% | 630,192 | +18.55% | 634,359 | +19.63% | +15.12% |
| `icxhwpgofull.n1c4` | 270,500 | +7.39% | 550,572 | +6.14% | 955,354 | +6.11% | 645,725 | +9.52% | 586,454 | +10.32% | 587,089 | +10.72% | +8.37% |
| `icxltohwpgo.n1c4` | 277,225 | +10.06% | 564,599 | +8.85% | 1,026,932 | +14.06% | 701,956 | +19.05% | 625,080 | +17.58% | 634,439 | +19.65% | +14.88% |
| `icxltohwpgofull.n1c4` | 281,252 | +11.66% | 576,377 | +11.12% | 1,038,459 | +15.34% | 715,313 | +21.32% | 638,074 | +20.03% | 637,312 | +20.19% | +16.61% |
| `icxhwpgo.n1c8` | 272,995 | +8.39% | 566,106 | +9.14% | 1,021,638 | +13.48% | 748,942 | +27.02% | 696,713 | +31.06% | 695,729 | +31.20% | +20.05% |
| `icxhwpgofull.n1c8` | 272,271 | +8.10% | 569,902 | +9.87% | 979,842 | +8.83% | 670,217 | +13.67% | 603,497 | +13.52% | 596,132 | +12.42% | +11.07% |
| `icxltohwpgo.n1c8` | 286,154 | +13.61% | 578,227 | +11.47% | 1,015,403 | +12.78% | 684,386 | +16.07% | 609,450 | +14.64% | 609,096 | +14.87% | +13.91% |
| `icxltohwpgofull.n1c8` | 281,883 | +11.91% | 575,052 | +10.86% | 1,016,567 | +12.91% | 697,507 | +18.30% | 622,285 | +17.06% | 619,258 | +16.78% | +14.64% |
| `icxhwpgo.n1full` | 271,132 | +7.65% | 552,054 | +6.43% | 1,023,154 | +13.65% | 723,527 | +22.71% | 648,531 | +22.00% | 640,028 | +20.70% | +15.52% |
| `icxhwpgofull.n1full` | 269,812 | +7.12% | 547,757 | +5.60% | 974,035 | +8.19% | 699,361 | +18.61% | 597,287 | +12.36% | 618,007 | +16.55% | +11.41% |
| `icxltohwpgo.n1full` | 281,002 | +11.56% | 567,335 | +9.37% | 994,134 | +10.42% | 688,214 | +16.72% | 612,558 | +15.23% | 619,225 | +16.78% | +13.35% |
| `icxltohwpgofull.n1full` | 282,252 | +12.06% | 591,425 | +14.02% | 1,007,517 | +11.91% | 715,527 | +21.36% | 627,343 | +18.01% | 624,649 | +17.80% | +15.86% |

## What the table says

### 1. The win is HWPGO, not the linker and not LTO

The `icxbaselld` arm is base codegen with Intel's LLD substituted for GNU ld and **nothing else
changed**. It exists to price the linker on its own, because every ThinLTO arm and every call-graph
arm necessarily switches linker too (`--call-graph-ordering-file` is LLD-only).

| step at 128 VU | cumulative | increment |
|---|---:|---|
| baseline (GNU ld) | — | |
| + Intel LLD only | +0.32% | **the linker is worth essentially nothing** |
| + ThinLTO | +4.04% | +3.72pp |
| + HWPGO (freq + misp) | +13.93% | **+9.9pp — this is the win** |
| + ThinLTO + HWPGO + MIR + CG | +15.34% | +1.41pp |

`icxbaselld` is in fact the only arm with a negative mean (−0.08%): the linker swap costs 0.6–2.2%
once the box is over-subscribed.

### 2. MIR + CG hurts unless ThinLTO is also on

Comparing `hwpgofull` against `hwpgo`, and `ltohwpgofull` against `ltohwpgo`, at 128 VU, within
each cell:

| cell | without ThinLTO | with ThinLTO |
|---|---:|---:|
| `n0c4` | −2.92% | −2.34% |
| `n0c8` | −6.07% | −0.37% |
| `n1c4` | −6.01% | +1.12% |
| `n1c8` | −4.09% | +0.11% |
| `n1full` | −4.80% | +1.35% |

**All five cells lose 2.9–6.1% when MIR+CG is added to plain HWPGO** — consistent, and far outside
the 1.24% error bar. With ThinLTO the effect is neutral (−2.3% … +1.4%). Practical rule: never add
MIR+CG to a non-LTO build.

### 3. Throughput peaks at 128 VU, and high CPU busy is a trap

| VU | base NOPM | server busy |
|---|---:|---:|
| 32 | 251,874 | 7.6% |
| 64 | 518,707 | 14.6% |
| **128** | **900,307** | 32.2% |
| 256 | 589,607 | 83.7% |
| 512 | 531,599 | 85.3% |
| 1024 | 530,263 | 85.4% |

Between 128 and 256 VU, CPU busy rises from 32% to 84% while throughput **falls 34%**. That CPU is
lock contention, not work. The naive reading — "the box is only 32% busy at peak, so add virtual
users until it saturates" — produces a *worse* operating point. We verified that by walking the
ladder instead of assuming it.

Consequently percentage gains grow with VU (+6–12% at 32/64, +12–15% at the peak, +15–31% past the
knee), because a better binary contends less. But absolute throughput past the knee is far lower:
`icxhwpgo.n1c8` at +31.06% on 512 VU delivers 696,713 NOPM, well under the 1,038,459 the peak arm
delivers at 128 VU. **Quote the peak.**

### 4. The collection cell matters, modestly

Mean of each cell's four arms at 128 VU:

| cell | mean NOPM | vs base |
|---|---:|---:|
| `n1c4` — 4 cores + siblings, node 1 | 1,009,287 | **+12.10%** |
| `n1c8` — 8 cores + siblings, node 1 | 1,008,362 | +12.00% |
| `n1full` — all of node 1 | 999,710 | +11.04% |
| `n0c4` — 4 cores + siblings, node 0 | 998,585 | +10.92% |
| `n0c8` — 8 cores + siblings, node 0 | 985,481 | +9.46% |

Spread is 2.6pp — real but modest. Node-1 cells beat node-0 cells, small cells beat the whole node,
and `n1c4`/`n1c8` are tied with each other. Collecting on 16 cores of node 0 is the worst choice
tested. All five cells produced byte-distinct binaries (verified by md5), so this is a genuine
comparison and not the same binary measured five times.

## Caveats

- **One point was discarded.** `icxhwpgofull.n1full` at 512 VU read 321,114 NOPM (−40.96%) with a
  CPU-per-transaction figure implying −53%, i.e. its CPU sample file is unusable. It is excluded
  rather than averaged in.
- **The server is never fully CPU-bound at the peak.** 32% busy at 128 VU is a property of a
  latency-bound workload at 0.67 ms RTT. Gains here are therefore likely *understated* relative to a
  setup where the server is the bottleneck.
- **46 runs spanned five boot sessions**, because an account-level idle policy stopped the hosts
  three times. Memory placement is re-rolled on each boot. That sits within the measured error bar
  rather than being a separate problem, but it is a reason to trust the mirrored pair-average rather
  than any single run.
- **These absolutes are not comparable across machines or compiler versions.** Only a baseline built
  on the same host from the same source tree is a valid reference.
