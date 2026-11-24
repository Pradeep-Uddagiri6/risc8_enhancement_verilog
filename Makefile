# RISC8 - single-command flow (Icarus Verilog + Verilator)
PY ?= python3

.PHONY: synth msim-cov msim-cov-gui cov mutate vl all regress strict unit top seeds lint lint-record report clean help msim msim-compile msim-gui msim-report
all: regress lint            ## baseline-lock regression + lint ratchet

regress:                     ## run all TBs; fail on any change from the locked baseline
	$(PY) scripts/run_regression.py
strict:                      ## every test must PASS (fails until Phase 2 fixes land)
	$(PY) scripts/run_regression.py --strict
unit:                        ## unit TBs only
	$(PY) scripts/run_regression.py unit
top:                         ## top-level TB only
	$(PY) scripts/run_regression.py top
vl:                          ## regbank + top TB on Verilator (other unit TBs are skipped, see docs/OPEN_SOURCE_TOOLS.md)
	$(PY) scripts/run_regression.py --sim verilator
seeds:                       ## top-level TB over 5 random seeds
	for s in 2 3 5 7 11; do $(PY) scripts/run_regression.py --seed $$s top | grep -E 'top |REGRESSION' || exit 1; done
cov:                         ## code coverage report (needs Verilator 5 + Icarus)
	bash run.sh cov
synth:                       ## Yosys synthesis + gate-level sim + equivalence (needs yosys)
	bash scripts/synth.sh
mutate:                      ## 39 injected RTL bugs must all be caught by the TBs
	$(PY) scripts/mutation_check.py
lint:                        ## Verilator lint; fail if warnings increase vs baseline
	bash scripts/lint.sh
lint-record:                 ## re-record lint baseline (only after intentional cleanup)
	bash scripts/lint.sh --record
report:                      ## regenerate results/baseline_results.md
	$(PY) scripts/run_regression.py --report
# ---- ModelSim / Questa (vsim, vlog, vlib on PATH, or MSIM_BIN=<bin dir>) -----------------
TB ?= tb_top_risc8_pipelined
MSIM_PFX = $(if $(MSIM_BIN),$(MSIM_BIN)/)
msim:                        ## full regression in ModelSim/Questa (same baseline lock as Icarus)
	$(PY) scripts/run_regression.py --sim modelsim
msim-report:                 ## same, writes results/modelsim_results.md
	$(PY) scripts/run_regression.py --sim modelsim --report
msim-compile:                ## compile only (library sim/modelsim/work)
	cd sim/modelsim && $(MSIM_PFX)vsim -c -do "do compile.do; quit -f"
msim-gui:                    ## GUI: compile, load TB=<name> (default top), add waves, run
	cd sim/modelsim && $(MSIM_PFX)vsim -do "do compile.do; set TB $(TB); do sim_gui.do"
clean:
	rm -rf sim/build sim/logs sim/modelsim/work sim/modelsim/transcript sim/modelsim/*.wlf sim/modelsim/modelsim.ini *.vcd
help:
	@grep -E '^[a-z-]+:.*##' Makefile | sed 's/:.*##/ -/'

msim-cov:                    ## ModelSim/Questa code coverage -> sim/modelsim/merged.ucdb, covhtml/
	bash run.sh msim-cov
msim-cov-gui:                ## open the merged coverage database in the GUI
	bash run.sh msim-cov-gui
