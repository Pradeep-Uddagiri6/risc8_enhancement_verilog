#!/usr/bin/env bash
# run.sh - make-free launcher (Git Bash on Windows, Linux, macOS). Same targets as the Makefile.
#   bash run.sh <target> [extra args]        e.g.  bash run.sh msim      bash run.sh regress
# Needs Python 3.  Icarus targets need iverilog; msim targets need ModelSim/Questa (vsim on PATH or MSIM_BIN=<dir>).
set -u
cd "$(dirname "$0")"

PY=${PY:-}
if [ -z "$PY" ]; then
  for c in python3 python py; do
    if command -v "$c" >/dev/null 2>&1 && "$c" -c 'import sys; sys.exit(0 if sys.version_info[0] >= 3 else 1)' >/dev/null 2>&1; then
      PY=$c; break
    fi
  done
fi
if [ -z "$PY" ]; then
  echo "Python 3 not found. Install it from python.org (tick 'Add python.exe to PATH') and reopen the terminal."
  exit 2
fi
R="$PY scripts/run_regression.py"

vsim_bin() { if [ -n "${MSIM_BIN:-}" ]; then echo "$MSIM_BIN/vsim"; else echo vsim; fi; }

usage() {
cat <<'EOF'
targets:
  regress       all 8 TBs on Icarus, baseline lock            (needs iverilog)
  strict        every TB must PASS                            (needs iverilog)
  unit | top    unit TBs only | top-level TB only             (needs iverilog)
  seeds         top TB over 5 random seeds                    (needs iverilog)
  vl            regbank + top TB simulated on Verilator       (needs verilator 5.x)
  cov           code coverage (Verilator line/branch/toggle) + waveform toggle check -> results/*_report.md, results/coverage_html/index.html (needs: sudo apt install lcov)
  msim-cov      ModelSim code coverage run -> sim/modelsim/merged.ucdb + covhtml/ (needs a coverage-enabled edition)
  msim-cov-gui  open merged.ucdb in the ModelSim coverage GUI
  synth         Yosys synthesis (generic + sky130 area), gate-level sim, equivalence proof  (needs yosys, iverilog)
  mutate        inject 39 known bugs into a temp copy, confirm each is caught  (add --sim verilator)
  lint          Verilator lint ratchet                        (needs verilator, optional)
  all           regress + lint (lint skipped if verilator is missing)
  report        regenerate results/baseline_results.md
  msim          all 8 TBs in ModelSim/Questa                  (needs vsim, vlog, vlib)
  msim-report   same, writes results/modelsim_results.md
  msim-compile  compile only (sim/modelsim/work)
  msim-gui      GUI with waves; TB=<name> to pick a testbench (default tb_top_risc8_pipelined)
  clean         remove build/log/ModelSim artefacts
Extra arguments are passed to scripts/run_regression.py, e.g.  bash run.sh msim --seed 3
EOF
}

cmd=${1:-help}
[ $# -gt 0 ] && shift

case "$cmd" in
  regress)      $R "$@" ;;
  strict)       $R --strict "$@" ;;
  unit)         $R unit "$@" ;;
  top)          $R top "$@" ;;
  seeds)        for s in 2 3 5 7 11; do
                  $R --seed "$s" top | grep -E "^top|REGRESSION"
                  [ "${PIPESTATUS[0]}" -eq 0 ] || exit 1
                done ;;
  vl)           $R --sim verilator "$@" ;;
  synth)        bash scripts/synth.sh ;;
  mutate)       python3 scripts/mutation_check.py "$@" ;;
  cov)          python3 scripts/coverage.py --html "$@" && python3 scripts/toggle_check.py ;;
  lint)         bash scripts/lint.sh "$@" ;;
  all)          $R "$@" || exit 1
                if command -v verilator >/dev/null 2>&1; then bash scripts/lint.sh; else echo "verilator not installed - lint skipped"; fi ;;
  report)       $R --report ;;
  msim)         $R --sim modelsim "$@" ;;
  msim-report)  $R --sim modelsim --report "$@" ;;
  msim-compile) (cd sim/modelsim && "$(vsim_bin)" -c -do "do compile.do; quit -f") ;;
  msim-cov)     (cd sim/modelsim && "$(vsim_bin)" -c -do "do cov_run.do; quit -f") ;;
  msim-cov-gui) (cd sim/modelsim && "$(vsim_bin)" -viewcov merged.ucdb) ;;
  msim-gui)     (cd sim/modelsim && "$(vsim_bin)" -do "do compile.do; set TB ${TB:-tb_top_risc8_pipelined}; do sim_gui.do") ;;
  clean)        rm -rf sim/build sim/logs sim/cov sim/modelsim/work sim/modelsim/transcript sim/modelsim/modelsim.ini sim/modelsim/*.wlf ./*.vcd ;;
  help|-h|--help) usage ;;
  *)            echo "unknown target: $cmd"; usage; exit 2 ;;
esac
