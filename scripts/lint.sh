#!/usr/bin/env bash
# Verilator lint ratchet: fails only if the warning count rises above the locked baseline.
set -u
cd "$(dirname "$0")/.."
BASE_FILE=results/lint_baseline_count
mkdir -p sim/logs results
command -v verilator >/dev/null 2>&1 || { echo "verilator not installed - lint skipped (optional tool)"; exit 2; }
verilator --lint-only -Wall --top-module dut_top_risc8_pipelined \
  rtl/dut_arithmetic_unit.sv rtl/dut_logic_unit.sv rtl/dut_shift_unit.sv rtl/dut_mux_4x1.sv \
  rtl/dut_execution_unit.sv rtl/dut_mux_operand2.sv rtl/dut_register_bank.sv \
  rtl/dut_20bit_instruction_decoder.sv rtl/dut_top_risc8_pipelined.sv > sim/logs/lint.log 2>&1
n=$(grep -c '^%Warning' sim/logs/lint.log)
echo "verilator warnings: $n"
grep -oE '^%Warning-[A-Z0-9_]+' sim/logs/lint.log | sort | uniq -c | sort -rn
if [ "${1:-}" = "--record" ]; then
  echo "$n" > "$BASE_FILE"; cp sim/logs/lint.log results/lint_baseline.txt
  echo "baseline recorded: $n"; exit 0
fi
base=$(cat "$BASE_FILE" 2>/dev/null || echo 0)
if [ "$n" -gt "$base" ]; then echo "LINT FAILED: $n > baseline $base"; exit 1; fi
echo "LINT OK (baseline $base; goal 0)"
