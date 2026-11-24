# Synthesis, gate-level simulation and equivalence (P5-06)

Run: `sudo apt install -y yosys` then `bash run.sh synth`  (Yosys 0.33 tested).

| step | what | result on v0.5 RTL |
|---|---|---|
| 1 | `synth/synth.ys`: generic synthesis (AND/NAND/OR/NOR/XOR/XNOR/MUX gates), latch check | 839 cells, 184 flops (128 = 16x8 register file with enable, 56 pipeline regs), **no latches** |
| 2 | `scripts/gls.py`: top TB (random + predictor + ISA cross-check, 20000 instrs) run on the netlist | **PASS** |
| 3 | `synth/equiv.ys`: formal equivalence RTL vs netlist (equiv_simple + induction) | **459/459 proven** |
| 4 | `synth/synth_sky130.ys`: map to SkyWater sky130 HD (tt, 1.8 V) | 611 cells, 186 flops, **7842.5 um^2** |

Step 4 needs the liberty file (12.8 MB, not committed):
```
mkdir -p synth/lib && curl -L -o synth/lib/sky130_fd_sc_hd__tt_025C_1v80.lib \
 https://raw.githubusercontent.com/The-OpenROAD-Project/OpenROAD-flow-scripts/master/flow/platforms/sky130hd/lib/sky130_fd_sc_hd__tt_025C_1v80.lib
```
Notes
* Raw outputs: `results/synth_stat.txt`, `results/synth_sky130_stat.txt`, `results/netlist_generic.v`, `results/netlist_sky130.v`.
* Area is dominated by the register file (128 a22o enable-muxes + 77 mux4 read ports + 128 flops).
* **Not done yet**: static timing (needs an SDC and OpenSTA/OpenLane, P5-07) and gate-level sim of the sky130 netlist (needs cell models, P5-08). Area is pre-placement, no clock tree.
* Re-run after D-01/D-02 RTL changes (bitwise logic ops will change the logic-unit gates; D-01 changes the write-enable path).
* The GLS copy of the TB rewrites `dut.rb1.RB[k]` peeks to the flattened flop names; the source TB is unchanged.
