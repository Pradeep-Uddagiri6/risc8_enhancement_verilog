# Icarus Verilog and Verilator

Tested versions: **Icarus Verilog 12.0**, **Verilator 5.020**, Python 3. Verilator must be **5.x** (`--binary --timing`); 4.x cannot run these testbenches.

## What runs where
| Test | Icarus | Verilator (simulate) | ModelSim |
|---|---|---|---|
| `top` (back-to-back pipeline, 200k+ instrs, predictor, reset injection) | PASS | PASS (identical counts) | PASS expected |
| `regbank` | PASS | PASS | PASS expected |
| `arithmetic`, `logic`, `shift`, `mux_op2`, `decoder`, `execution` | PASS | **skipped** (TB-13) | PASS expected |
| RTL lint (`lint`) | - | 15 warnings (locked, goal 0) | - |

Why six unit TBs are skipped on Verilator (finding TB-13): they were written with `#0` zero-delay ordering (`always @(inputs) #0 check`).
That is legal and works on event-driven simulators (Icarus, ModelSim, VCS, Xcelium) but races on Verilator: `arithmetic` and `decoder`
show 0 DUT mismatches but report FAILED because the last vector is not checked, `mux_op2` shows race mismatches, and `logic`, `shift`,
`execution` crash. They are not DUT failures. The fix (clock-based checking, roadmap item P3-13) is part of the planned testbench modernisation.
The top TB and the register-bank TB are written without that dependence and run on all three tools.

## Commands (from the repo root)
```
bash run.sh regress     # Icarus, all 8 TBs, baseline lock          (make regress)
bash run.sh strict      # Icarus, every TB must PASS                (make strict)
bash run.sh vl          # Verilator: regbank + top, 6 skipped       (make vl)
bash run.sh vl --seed 7 # other random stream (also works for regress/top)
bash run.sh lint        # Verilator lint ratchet                    (make lint)
bash run.sh seeds       # top TB over 5 seeds on Icarus
```
Without Python: `iverilog -g2012 -s tb_top_risc8_pipelined -o top.vvp tb/tb_top_risc8_pipelined.sv rtl/*.sv && vvp top.vvp`, and
`verilator --binary --timing -Wno-fatal -Wno-lint -Wno-style --top-module tb_top_risc8_pipelined -Mdir vl_top -o simtop rtl/*.sv tb/tb_top_risc8_pipelined.sv && ./vl_top/simtop`.
Compare the printed counts with the reference lines in `docs/MODELSIM.md` section 3 (identical on every simulator).

## Installing on Windows
1. **WSL2 + Ubuntu (recommended).** In PowerShell: `wsl --install -d Ubuntu`, then in the Ubuntu shell:
   `sudo apt update && sudo apt install -y make python3 iverilog verilator`, and check `verilator --version` prints 5.x
   (if apt gives 4.x, install a newer Verilator as described in the [Verilator install guide](https://verilator.org/install) or use the OSS CAD Suite Linux build).
   Keep the repo inside the Linux home (`~/risc8`), not under `/mnt/c`, for speed. Everything including `make` then works as documented.
2. **OSS CAD Suite for native Windows.** The [OSS CAD Suite](https://github.com/YosysHQ/oss-cad-suite-build) lists both Icarus Verilog and Verilator and has a windows-x64 build;
   it is activated with `environment.bat` (CMD) or `environment.ps1` (PowerShell), not by editing PATH, and its README itself recommends WSL for the best Windows experience.
   I have not verified Verilator `--binary` builds on native Windows; if `bash run.sh vl` fails to build there, use WSL.
3. **Icarus only:** the Windows installer from the [Icarus Verilog installation guide](https://steveicarus.github.io/iverilog/usage/installation.html) is enough for `bash run.sh regress`; tick the option that adds it to PATH.
