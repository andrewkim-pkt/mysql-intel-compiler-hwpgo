#!/bin/bash
# Per-point NOPM + busy% over the MEASURED window (HammerDB "Rampup complete" .. "System achieved"):
# the pinned cell and the whole box from the server sampler, plus the client aggregate; then the
# summary table. The cell, the arm list and the VU points are all derived from the run, so this
# report is not tied to one topology or one set of arms.
B=${1:-${HWPGO_HOME:-$HOME}/hwpgo-client/bench}
ENVSH=${ENVSH:-${HWPGO_HOME:-$HOME}/hwpgo-client/env.sh}
[ -f "$ENVSH" ] && source "$ENVSH"
# The ICX campaign measures the WHOLE box, so SRV_CPUS is the literal string "all" rather than a CPU
# list. Fed to the cell-set parser that would expand to a single bogus cpu id and the cell% column
# would print a confident wrong number, so collapse it to empty: cell% then prints -1 and box% is
# the figure to read. A real CPU list still works, for a future per-cell measurement.
CELL=${SRV_CPUS:-}
[ "$CELL" = all ] && CELL=
# Which arm everything is compared against. The gcc pipeline's arm was literally named "base";
# ours is "icxbase", and a hardcoded name silently prints "-" in every vs-base column.
BASEARM=${BASEARM:-icxbase}
busy() { # file s e mode(cell|all|agg)
  awk -v s=$2 -v e=$3 -v m=$4 -v cell="$CELL" '
   BEGIN{ if(cell!=""){ nr=split(cell,R,","); for(i=1;i<=nr;i++){ np=split(R[i],P,"-");
            lo=P[1]+0; hi=(np>1?P[2]+0:lo); for(j=lo;j<=hi;j++) CELLSET[j]=1 } } }
   function inset(c){ if(m=="all"||m=="agg") return c=="cpu"; if(c=="cpu") return 0;
                      return ((substr(c,4)+0) in CELLSET) }
   { t=$1; if(t<s||t>e) next; if(!inset($2)) next
     tot=$3+$4+$5+$6+$7+$8+$9+$10; idl=$6+$7
     if(!(t in T)){ T[t]=0; I[t]=0; ts[++k]=t }
     T[t]+=tot; I[t]+=idl }
   END{ if(k<2){print "-1";exit}; a=ts[1]; b=ts[k]; dt=T[b]-T[a]; di=I[b]-I[a]; printf "%.1f", 100*(dt-di)/dt }' $1; }
printf "%-12s %4s %10s %8s %8s %8s\n" tag VU NOPM cell% box% cli%
for f in $(ls $B/[0-9][0-9]-*-*.txt 2>/dev/null | sort); do
  base=$(basename $f .txt); vu=${base##*-}; tag=${base%-*}
  st=$(tr -d '\r' < $f | grep -a -m1 'Rampup complete' | awk '{print $1}')
  en=$(tr -d '\r' < $f | grep -a -m1 'System achieved' | awk '{print $1}')
  nopm=$(tr -d '\r' < $f | grep -a -m1 'System achieved' | grep -oE 'achieved [0-9]+' | awk '{print $2}')
  [ -n "$st" ] && [ -n "$en" ] || { printf "%-12s %4s %10s\n" "$tag" "$vu" "INCOMPLETE"; continue; }
  s=$(date -u -d "$st" +%s); e=$(date -u -d "$en" +%s)
  n1=$(busy $B/$tag.cpu $s $e cell); al=$(busy $B/$tag.cpu $s $e all); cl=$(busy $B/$tag.clicpu $s $e agg)
  # Quote every field. Unquoted empties collapse, which silently shifts a later value into an
  # earlier column -- that is how a client busy figure came to be printed under cell%.
  printf "%-12s %4s %10s %8s %8s %8s\n" "$tag" "$vu" "${nopm:--}" "${n1:--}" "${al:--}" "${cl:--}"
done | tee $B/points.txt
echo
# Arms are taken in first-seen order (pass A order, so base comes first) and VU points are
# sorted numerically, both from the points file. Editing ARMS or VUS in bench-cli.sh therefore
# needs no change here -- a hardcoded arm count is the classic way one of these reports starts
# silently dropping a column.
awk -v basearm="$BASEARM" '$1 ~ /^[0-9]/ && $3!="FAILED" {
      split($1,x,"-"); arm=x[2]; vu=$2+0; k=arm SUBSEP vu
      if(!(arm in seenarm)){ seenarm[arm]=1; ARM[++na]=arm }
      if(!(vu in seenvu)){ seenvu[vu]=1; VU[++nv]=vu }
      N[k]+=$3; C[k]++; U[k]+=$4 }
 END{
  for(i=2;i<=nv;i++){ v=VU[i]; for(j=i-1;j>=1 && VU[j]>v;j--) VU[j+1]=VU[j]; VU[j+1]=v }
  hdr="| arm"; sep="|---"
  for(i=1;i<=nv;i++){ hdr=hdr sprintf(" | %d VU nopm | vs base", VU[i]); sep=sep "|---:|---:" }
  print hdr " | mean gain | CPU/txn |"; print sep "|---:|---:|"
  for(a=1;a<=na;a++){ arm=ARM[a]; line="| " arm; g=0; ng=0; ct=""
    for(i=1;i<=nv;i++){ vu=VU[i]; k=arm SUBSEP vu; kb=basearm SUBSEP vu
      if(!C[k]||!C[kb]){ line=line " | - | -"; ct=ct (i==1?"":" / ") "-"; continue }
      n=N[k]/C[k]; nb=N[kb]/C[kb]; d=(n-nb)*100/nb; g+=d; ng++
      cpt=(U[k]/C[k])/n; cptb=(U[kb]/C[kb])/nb
      line=line sprintf(" | %d | %+.2f%%", n, d)
      ct=ct (i==1?"":" / ") sprintf("%+.1f%%",(cpt-cptb)*100/cptb) }
    print line sprintf(" | %+.2f%% | %s |", (ng?g/ng:0), ct) } }' $B/points.txt

# A low cell% means the server was idle waiting on the client, not that the binaries are slow. The
# deltas above are then all compressed toward zero, so say it here rather than leaving it to be
# noticed in a column. 60% is a floor, not a target.
# Which column carries the server's busy figure: cell% (4) when a cell was pinned, box% (5) when the
# whole box was measured and cell% is the -1 placeholder. Checking column 4 unconditionally is how
# this warning would quietly never fire on a whole-box campaign -- and it is the single most
# important line in the report, because an idle server understates every gain.
BUSYCOL=4; [ -z "$CELL" ] && BUSYCOL=5
awk -v c="$BUSYCOL" -v what="$([ -z "$CELL" ] && echo box || echo cell)" \
 '$c ~ /^[0-9.]+$/ && $c+0 < 60 { n++; if($c+0<lo || lo==0) lo=$c+0 }
 END{ if(n) { printf "\nNOTE: %d of the points ran with the %s under 60%% busy (lowest %.1f%%).\n", n, what, lo
   print "      The server was waiting on the client there, so those gains are understated."
   print "      Add virtual users until busy% is high, and compare loaded points only." } }' $B/points.txt
