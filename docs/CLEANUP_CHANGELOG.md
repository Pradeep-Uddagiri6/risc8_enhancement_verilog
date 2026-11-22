# Baseline cleanup changelog (v0.1-baseline)

Rule: **no functional RTL change.** Behaviour, including known bugs, is intentionally preserved so
that Phase 2 fixes can be shown bug-first (failing test -> fix -> pass).

## Changes
| Area | Change | Why |
|---|---|---|
| Layout | `rtl/`, `tb/`, `sim/`, `scripts/`, `docs/`, `results/` | repo hygiene (P0-02) |
| Files | CRLF -> LF, trailing whitespace stripped, runs of blank lines collapsed | clean diffs |
| RTL-07 | `dut_arithmetic_unit_v.txt` -> `rtl/dut_arithmetic_unit.sv`; module `arithmetic_unit` -> `dut_arithmetic_unit` (TB instance updated too); typo "Airthmetic" in a comment | design did not elaborate as uploaded |
| Top | `dut_top_risc8_pipelined.v` -> `.sv` (module name unchanged) | consistent extension |
| TB-07 | Raw newlines inside string literals converted to `\n` in 5 TBs (output text identical) | illegal SV, rejected by Icarus |
| TB-07 | `$dispaly` -> `$display` in `tb_register_bank` | typo |
| Flow | `Makefile`, `scripts/run_regression.py`, `scripts/lint.sh`, `.gitignore` | one-command run (P0-04) |

## Deliberately NOT changed (tracked in docs/ROADMAP_AND_VPLAN.md)
RTL-01..06, 08..10 and TB-01..06, 08, 09, 11. The one TB edit that changes nothing at runtime but is
still pending: trailing comma in a `$display` in `tb_register_bank` (compiles on Icarus; fix in P3-01).

## Baseline (Icarus 12, Verilator 5.020)
See `results/baseline_results.md` and `results/lint_baseline.txt` (25 warnings: WIDTH x17, LATCH x3, others x5).

---
# Stabilization step (functional changes, on top of v0.1-baseline)
| Area | Change | Finding |
|---|---|---|
| Decoder | `W_reg = 1'b1`; `always @(*)`; instruction format documented in the file header | RTL-01 |
| Register file | rewritten: `clk`, sync reset, sync write, comb read, 8-bit storage | RTL-03 |
| Top | `rst` port, write-enable chain reset/flush, `wdata = result_q[7:0]`, named connections, module renamed `dut_top_risc8_pipelined` | RTL-02, RTL-07 |
| Shift | `always @(*)`; comment says logical shift | RTL-05, RTL-06 (comment) |
| TB top | rewritten: back-to-back, predictor, ISA cross-check, reset injection, hazard-window test, `+SEED`/`+NRAND` | TB-01..04 |
| TB regbank | rewritten for the clocked interface (reset, exhaustive write sweep, no-write, mid-reset, R0/R15) | |
| Flow | decoder and top expected verdicts flipped XFAIL -> PASS; `--seed`, `make seeds`; lint baseline 25 -> 15 | |

---
# ModelSim step (v0.3-modelsim)
Added `sim/modelsim/*.do`, `--sim modelsim` in `scripts/run_regression.py`, `make msim*` targets, `docs/MODELSIM.md`,
ignore rules for ModelSim artefacts. No RTL/TB changes. New findings: TB-12 (non-portable `$random(seed)` on Verilator), P0-07.

---
# Portable-simulation step (v0.4-portable-sim)
| Area | Change | Finding |
|---|---|---|
| Top TB | `$random(seed)` replaced by built-in xorshift32; reference counts regenerated (docs/MODELSIM.md) | TB-12 |
| Runner | `--sim verilator` (`bash run.sh vl`, `make vl`); legacy unit TBs reported SKIP there | TB-13 |
| Docs | `docs/OPEN_SOURCE_TOOLS.md` (support matrix, commands, Windows/WSL install) | |
No RTL change since v0.2.

---
# Unit testbench rewrite (v0.5-unit-tbs)
| Area | Change | Finding |
|---|---|---|
| Six unit TBs | arithmetic, logic, shift, mux_operand2, decoder, execution rewritten: clock-based (inputs on negedge, check on posedge, no `#0`), **exhaustive** stimulus (2^17 / 2^17 / 2^17 / 2^17 / 2^20 / 2^19), independent spec-style models, `!==`, per-unit coverage counters, `+NVEC=<n>` partial runs | TB-05, TB-06, TB-08, TB-11, TB-13 |
| Verdicts | `<UNIT>_TEST_PASSED/FAILED`; partial runs print `<UNIT>_PARTIAL_RUN_OK` and can never pass | |
| Runner | new verdict regexes, all 8 TBs run on Verilator | TB-13 |
| Mutation checker | `scripts/mutation_check.py` (`run.sh mutate`): 39 bugs injected into a temp copy; 29 unit-level bugs must be caught by the unit TB alone; 39/39 caught on Icarus | |
| D-02 demo | `+BITWISE` on logic/execution TBs flips the model to bitwise AND/OR and fails against today's RTL (128,370 mismatches) | RTL-04 |
No RTL change since v0.2. No dedicated mux_4x1 TB: it is covered through the execution TB.
