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
make strict     # every TB must PASS (passes since the stabilization step)
make seeds      # top-level TB over 5 random seeds
make lint       # fails if Verilator warnings exceed the recorded 15
make report     # regenerate results/baseline_results.md
make msim       # same regression in ModelSim/Questa
make vl         # regbank + top TB on Verilator (6 legacy unit TBs skipped, TB-13)
```
`make` exits 0 when every test matches its **locked baseline verdict** (all 8 are PASS now).

## No `make`? (Windows / Git Bash)
`bash run.sh <target>` does the same as `make <target>` and needs only Python 3 (`bash run.sh` lists the targets), e.g.
`bash run.sh msim` (ModelSim) or `bash run.sh regress` (Icarus). Or call `python scripts/run_regression.py [--sim modelsim]` directly.

## Icarus / Verilator
`bash run.sh regress` (Icarus, all 8 TBs) and `bash run.sh vl` (Verilator: register bank + the full top TB; identical results to Icarus).
Install notes for Windows/WSL, support matrix and why six unit TBs are skipped on Verilator: [docs/OPEN_SOURCE_TOOLS.md](docs/OPEN_SOURCE_TOOLS.md).

## ModelSim / Questa
`make msim` (or `python scripts/run_regression.py --sim modelsim`) runs the same 8-test regression in ModelSim;
`make msim-gui` opens the GUI with waves for the top testbench. Details, expected numbers and troubleshooting:
[docs/MODELSIM.md](docs/MODELSIM.md). (Flow is written but still to be confirmed on a real ModelSim install.)

## Architecture (stabilized)
`instruction[19:0]` = `{res_sel[1:0], op, op2_sel, waddr[3:0], raddr1[3:0], imm/raddr2[7:0]}`
- `res_sel` 00 add/sub, 01 and/or (logical operators, D-02 open), 10 shift (>> / <<, value = operand2, amount = operand1[2:0]), 11 write 0
- `op2_sel` 0 = immediate, 1 = register `raddr2`; every instruction writes back (`W_reg = 1`)
- `rst`: synchronous, active high; clears the register file and flushes in-flight writes
- Timing (instruction presented before edge P0): `out` = EX result valid after P1, register write commits at P3
- No forwarding: a dependent instruction must be >= 3 issues after the writer (distance 1 and 2 read the old value)

## Verification status
`tb_top_risc8_pipelined` issues one instruction per clock and checks, every cycle, the EX result, the write-back
stage and the whole register file against a cycle-accurate predictor; hazard-free random phases are also cross-checked
by a sequential ISA model; resets are injected into the running pipeline. 16 RTL mutations are all caught.

## Known issues / open decisions (full list in docs/ROADMAP_AND_VPLAN.md)
- Logic unit uses `&&`/`||` instead of bitwise ops; the reference models copy it (D-02)
- Shift semantics (value=operand2, amount=operand1[2:0], logical) unchanged (D-05)
- No hazard interlock/forwarding (D-03); no true NOP encoding (D-01)
- `tb_execution_unit` is still weak (TB-06); unit TBs skip a few vectors (TB-11); no coverage/SVA yet
