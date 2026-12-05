#!/bin/bash
# Per-cpuN sampler (bash builtins only, so it adds no measurable load), recording every cpuN line
# rather than just the aggregate, so the pinned cell and the whole box can both be computed for the
# measured window. Line format: "<epoch> cpuN user nice sys idle iowait irq softirq steal ..."
OUT=${1:-/tmp/cpusample.txt}
: > "$OUT"
while :; do
  t=$EPOCHSECONDS; { while read -r line; do [[ $line == cpu* ]] || break; echo "$t $line"; done < /proc/stat; } >> "$OUT"
  sleep 5
done
