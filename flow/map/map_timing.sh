#!/usr/bin/env bash
# Local timing estimate: Yosys with LibreLane's AREA 0 ABC script (CLOCK_PERIOD 20.83) on the slow
# corner library, then flow/map/lpath.py for the longest flop-to-flop paths in cells.
# usage: [CORNER=typ|slow] flow/map/map_timing.sh IN.v TOP OUTDIR [N]   (typ: area only)
# Calibration (estimate, one point): the routed skeleton of run 44777903562 has a 101-cell path by
# this measure and 39.06 ns in post-route slow-corner STA, about 0.39 ns per cell.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/../.." && pwd)"
PDK="$ROOT/.toolchain/pdk/ihp-sg13cmos5l"
CORNER="${CORNER:-slow}"
case "$CORNER" in
  typ) LIB="$PDK/libs.ref/sg13cmos5l_stdcell/lib/sg13cmos5l_stdcell_typ_1p20V_25C.lib" ;;
  *) LIB="$PDK/libs.ref/sg13cmos5l_stdcell/lib/sg13cmos5l_stdcell_slow_1p08V_125C.lib" ;;
esac
LT="$PDK/libs.tech/librelane/sg13cmos5l_stdcell"
DU=""; for c in $(cat "$LT/synth_exclude.cells"); do DU="$DU -dont_use $c"; done
OUT="$3"; mkdir -p "$OUT"
cat > "$OUT/map.ys" <<YS
read_liberty -lib $LIB
read_verilog $1
hierarchy -check -top $2
synth -top $2 -flatten -nofsm
techmap -map $LT/mux4_map.v
techmap -map $LT/mux2_map.v
techmap -map $LT/latch_map.v
simplemap
dfflibmap -liberty $LIB $DU
abc -liberty $LIB -D 20830 -script $ROOT/flow/map/abc_area0_stime.scr $DU
opt_clean
tee -o $OUT/stat.txt stat -liberty $LIB
write_verilog -noattr $OUT/mapped.v
YS
yosys -l "$OUT/yosys.log" -s "$OUT/map.ys" >/dev/null
grep 'Chip area' "$OUT/stat.txt"
grep -E 'Delay *=' "$OUT/yosys.log" | tail -1 | grep -o 'Delay = [0-9.]* ps' | sed 's/^/ABC /'
grep -c dfrbpq "$OUT/mapped.v" | sed "s/^/flip-flops /"
[ "$CORNER" = typ ] || python3 "$ROOT/flow/map/lpath.py" "$LIB" "$OUT/mapped.v" "${4:-10}"
