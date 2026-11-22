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
