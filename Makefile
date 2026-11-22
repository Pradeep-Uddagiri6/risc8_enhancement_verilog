# RISC8 - single-command flow (Icarus Verilog + Verilator)
PY ?= python3

.PHONY: all regress strict unit top seeds lint lint-record report clean help
all: regress lint            ## baseline-lock regression + lint ratchet

regress:                     ## run all TBs; fail on any change from the locked baseline
	$(PY) scripts/run_regression.py
strict:                      ## every test must PASS (fails until Phase 2 fixes land)
	$(PY) scripts/run_regression.py --strict
unit:                        ## unit TBs only
	$(PY) scripts/run_regression.py unit
top:                         ## top-level TB only
	$(PY) scripts/run_regression.py top
seeds:                       ## top-level TB over 5 random seeds
	for s in 2 3 5 7 11; do $(PY) scripts/run_regression.py --seed $$s top | grep -E 'top |REGRESSION' || exit 1; done
lint:                        ## Verilator lint; fail if warnings increase vs baseline
	bash scripts/lint.sh
lint-record:                 ## re-record lint baseline (only after intentional cleanup)
	bash scripts/lint.sh --record
report:                      ## regenerate results/baseline_results.md
	$(PY) scripts/run_regression.py --report
clean:
	rm -rf sim/build sim/logs *.vcd
help:
	@grep -E '^[a-z-]+:.*##' Makefile | sed 's/:.*##/ -/'
