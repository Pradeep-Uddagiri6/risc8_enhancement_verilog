#!/usr/bin/env bash
# Synthesis flow: generic netlist -> gate-level sim -> equivalence proof -> sky130 area.  Run from anywhere.
set -eu
cd "$(dirname "$0")/.."
command -v yosys >/dev/null || { echo "yosys not found: sudo apt install yosys"; exit 2; }
mkdir -p results sim/build
echo "== 1. generic synthesis";  yosys -q -s synth/synth.ys >/dev/null
grep -E "Number of cells|DFF|latch|LATCH" results/synth_stat.txt || true
if grep -qi "latch" results/synth_stat.txt; then echo "LATCH inferred - FAIL"; exit 1; fi
echo "== 2. gate-level simulation (top TB on the netlist)"; python3 scripts/gls.py
echo "== 3. equivalence RTL vs netlist"; yosys -s synth/equiv.ys 2>&1 | grep -E "Equivalence successfully|unproven|ERROR" | tail -3
LIB=synth/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
if [ -f "$LIB" ]; then
  echo "== 4. sky130 mapping"; yosys -q -s synth/synth_sky130.ys >/dev/null 2>&1; grep -E "Number of cells|Chip area" results/synth_sky130_stat.txt
else
  echo "== 4. skipped: $LIB missing (download command in docs/SYNTHESIS.md)"
fi
