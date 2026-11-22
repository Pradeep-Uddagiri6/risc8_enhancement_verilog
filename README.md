# RISC8 processor - design and verification (Verilog / SystemVerilog)

8-bit, 3-stage pipelined datapath fed by a 20-bit instruction port: decoder -> register file ->
operand-2 mux -> execution unit (arithmetic / logic / shift) -> write-back.

## Layout
| Dir | Content |
|---|---|
| `rtl/` | DUT sources (`dut_*.sv`); top module is `dut_top_risc_pipelined` |
| `tb/` | self-checking testbenches, one per unit + top |
| `scripts/` | `run_regression.py`, `lint.sh` |
| `docs/` | `ROADMAP_AND_VPLAN.md` (findings, verification plan, tracker), `CLEANUP_CHANGELOG.md` |
| `results/` | locked baseline results and lint baseline |

## Run
Needs Icarus Verilog (`iverilog`, `vvp`), Verilator (lint) and Python 3.
```
make            # baseline-lock regression + lint ratchet
make unit       # unit TBs only        make top   # top-level only
make strict     # every TB must PASS   (fails today: see Known issues)
make lint       # fails if Verilator warnings exceed the recorded 25
make report     # regenerate results/baseline_results.md
```
`make` exits 0 when every test matches its **locked baseline verdict**. Two tests are expected-FAIL
(`decoder`, `top`) because they expose real bugs that Phase 2 will fix; when a fix lands, the lock
flags a MISMATCH and the expected verdict is updated in `scripts/run_regression.py`.

## Known issues (full list in docs/ROADMAP_AND_VPLAN.md)
- Decoder drives `W_reg = 0`, so the register file is never written (RTL-01)
- Shift unit sensitivity list misses `Operand2` -> 18,550 top-level mismatches (RTL-05)
- Logic unit uses `&&`/`||` instead of bitwise ops; TB models copy it (RTL-04)
- No `rst` port on the top; latch-style register file (RTL-02/03)
- Pipeline TB feeds one instruction at a time with operand1 always 0 (TB-01/02)
