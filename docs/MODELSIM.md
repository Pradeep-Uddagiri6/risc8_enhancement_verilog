# ModelSim / Questa setup

Everything ModelSim-specific lives in `sim/modelsim/` (library `work`, `transcript`, `*.wlf` stay there and are git-ignored).

| File | Purpose |
|---|---|
| `sim/modelsim/compile.do` | `vlib work` + `vlog -sv` of all RTL and all TBs (one library, no name clashes) |
| `sim/modelsim/sim_gui.do` | load one TB (`set TB <name>`), add waves, run; sim stays loaded after `$finish` |
| `sim/modelsim/wave_top.do` | wave layout for the top TB: stimulus, 4 pipeline stages, register file, checker counters |
| `sim/modelsim/run_all.do` | run all 8 TBs in sequence inside one vsim session |
| `scripts/run_regression.py --sim modelsim` | batch regression with the same PASS/FAIL table and baseline lock as Icarus (`make msim`) |

## 1. GUI (no make / python needed)
```
cd <repo>/sim/modelsim
vsim                                  # opens the GUI, no design loaded
VSIM> do compile.do
VSIM> do sim_gui.do                   # top TB, short run (+NRAND=200), waves added
```
Other testbench: `set TB tb_register_bank` then `do sim_gui.do`.
Longer top-level run: `set SIMARGS "+NRAND=100000 +SEED=1"` then `do sim_gui.do` (large waveform database; for a long run prefer the batch flow).

## 2. Batch / regression
No `make` (e.g. Git Bash on Windows)? Use `bash run.sh <target>` - identical targets (`msim`, `msim-report`, `msim-compile`, `msim-gui`); it only needs Python 3.
```
make msim                 # compile + all 8 TBs, PASS/FAIL table, exit code 0/1
make msim-report          # same + writes results/modelsim_results.md (commit this after your first run)
make msim-compile         # compile only
make msim-gui TB=tb_top_risc8_pipelined
```
`vsim`, `vlog`, `vlib` must be on `PATH`, or pass the directory: `MSIM_BIN=C:/intelFPGA/20.1/modelsim_ase/win32aloem make msim`
(without make: `python scripts/run_regression.py --sim modelsim`). Options: `--seed N`, `--strict`, test names (`top`, `unit`, `regbank` ...).
Pure Tcl alternative: `vsim -c -do "do compile.do; do run_all.do; quit -f"` from `sim/modelsim`.

## 3. What you should see
All 8 tests `PASS / PASS / ok`. The top TB is deterministic: since v0.4 its stimulus comes from a built-in xorshift32 generator
(pure arithmetic, no simulator `$random`), so ModelSim must print the **same counts as Icarus and Verilator**. Compare these lines:

Default run (`+SEED=1`, `NRAND=100000`):
```
instructions issued (1 per clock) = 202526   reset cycles = 408 (199 reset events in phase 6)
EX-result (out) checks   = 202524   errors = 0
write-back checks        = 202523   errors = 0
register-file checks     = 3240416   errors = 0
ISA-model cross-checks   = 102081   mismatches = 0
RAW exercised: distance1=9139 distance2=8366 distance3=15899
instr mix {res_sel,op}: add=25457 sub=25318 and=25426 or=25097 shr=25054 shl=25399 zero=50367
```
Quick run (`vsim ... +NRAND=2000`):
```
instructions issued (1 per clock) = 6128   reset cycles = 10 (4 reset events in phase 6)
EX-result (out) checks   = 6126   errors = 0
write-back checks        = 6125   errors = 0
register-file checks     = 98048   errors = 0
ISA-model cross-checks   = 4081   mismatches = 0
RAW exercised: distance1=206 distance2=150 distance3=359
instr mix {res_sel,op}: add=840 sub=846 and=840 or=866 shr=802 shl=889 zero=1035
```
(v0.3 used `$random(seed)` and had different numbers; use the ones above for v0.4 and later.)
If the error counters are 0 but these counts differ, tell me: that is a real simulator difference worth understanding.

## 4. Status of this flow - read this
I do not have ModelSim in my environment, so **I could not run the `.do` files and the `vsim`/`vlog` command lines in ModelSim myself** (the author reports the GUI flow works). What I did check:
- the regression runner's ModelSim path, using a stand-in `vlib/vlog/vsim` that wraps Icarus: argument order, verdict parsing, exit codes, missing-tool message;
- every signal referenced in `wave_top.do` exists in the RTL/TB;
- the RTL and all TBs compile and pass on Icarus Verilog 12 and the RTL is lint-checked with Verilator 5.
- the top TB also runs on Verilator with counts identical to Icarus (see docs/OPEN_SOURCE_TOOLS.md).

Send me the first `make msim` output (or the transcript) and I will fix anything ModelSim-specific.

## 5. Troubleshooting
- **Starter / Intel FPGA edition runs slowly or stops early**: those editions throttle large simulations. Use `+NRAND=20000` (`set TOP_ARGS "+NRAND=20000"` for `run_all.do`).
- **A hierarchical reference into the DUT is reported as not visible** (the top TB reads `dut.rb1.RB`, `dut.write_reg_q_q_q`, ... read-only): run with `MSIM_VOPTARGS=+acc make msim`.
- **`vlog -lint` is not accepted by an old version**: it is only used if you `set LINT 1` before `do compile.do`.
- **GUI asks "Are you sure you want to finish?"**: `sim_gui.do` loads with `-onfinish stop`; if you load a TB manually add the same option.
- **Wrong directory**: `compile.do` stops with a clear message unless it is run from `sim/modelsim`.

---
## Code coverage in the ModelSim GUI (added in v0.6, NOT yet run by the author - please report the first result)
```
cd sim/modelsim
vsim -c -do "do cov_run.do; quit -f"     # or: bash run.sh msim-cov   (compile with +cover=bcestf, run the 8 TBs, merge, report)
vsim -viewcov merged.ucdb                # or: bash run.sh msim-cov-gui   (coverage GUI)
```
Open the HTML report with `covhtml/index.html`, the text summary is `cov_summary.txt`.
In the GUI use View > Coverage panels: Instance Coverage (bars per instance), Missed Coverage (jump to the uncovered source line),
Details (bins), Files (per source file).  Only RTL is instrumented.  Expected result, from the Verilator run: line/statement 100 %, branch 100 %,
toggle ~99 % (the `write_reg` bit never goes low because W_reg is tied to 1, decision D-01).
Requirements: an edition with code coverage (ModelSim SE/DE, Questa).  ModelSim-Intel FPGA Starter Edition has no code coverage, so `vlog +cover` or
`vsim -coverage` will stop with a license/feature message; Questa-Intel FPGA Edition does support it.

**If vsim says "This product is not licensed for Code Coverage"** (seen on the author's edition), ModelSim cannot do code coverage there.
Use the Verilator flow instead: `bash run.sh cov` (needs `sudo apt install lcov`), then open `results/coverage_html/index.html` in a browser.
Note: lcov counts Verilator toggle points as lines, so its percentage mixes toggle with line coverage; use `results/coverage_report.md` for the
split (line / branch / toggle) and the HTML pages for browsing hit/missed lines.
