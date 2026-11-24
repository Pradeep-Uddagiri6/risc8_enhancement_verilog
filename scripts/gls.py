#!/usr/bin/env python3
"""Gate-level simulation: run the top-level TB (random + predictor + ISA cross-check) against the Yosys netlist.

  python3 scripts/gls.py [--nrand N] [--netlist results/netlist_generic.v]

The top TB peeks at dut.rb1.RB[k]; in the flattened netlist those flops are named \\rb1.RB[k] , so a copy of the TB is
generated in sim/build/ with the peeks rewritten (the source TB is untouched).  Needs Icarus.  Exit 0 only on TB_TOP_PASSED.
"""
import argparse, pathlib, re, subprocess, sys
ROOT = pathlib.Path(__file__).resolve().parent.parent
ap = argparse.ArgumentParser()
ap.add_argument("--nrand", type=int, default=20000)
ap.add_argument("--netlist", default="results/netlist_generic.v")
a = ap.parse_args()
src = (ROOT / "tb/tb_top_risc8_pipelined.sv").read_text()
getter = "\n  function [7:0] rf_get; input integer k; begin case (k)\n" + \
    "".join(f"    {i}: rf_get = dut.\\rb1.RB[{i}] ;\n" for i in range(16)) + \
    "    default: rf_get = 8'bx; endcase end endfunction\n"
src = re.sub(r"dut\.rb1\.RB\[(\w+)\]", lambda m: f"rf_get({m.group(1)})", src)
src = src.replace("task report_err;", getter + "\n  task report_err;", 1)
out = ROOT / "sim/build"; out.mkdir(parents=True, exist_ok=True)
(out / "tb_top_gls.sv").write_text(src)
r = subprocess.run(["iverilog", "-g2012", "-o", str(out / "gls.out"), "-s", "tb_top_risc8_pipelined",
                    str(ROOT / a.netlist), str(out / "tb_top_gls.sv")], capture_output=True, text=True)
if r.returncode: print(r.stderr); sys.exit(2)
r = subprocess.run(["vvp", "-n", str(out / "gls.out"), f"+NRAND={a.nrand}"], capture_output=True, text=True)
print("\n".join(r.stdout.splitlines()[-6:]))
ok = "TB_TOP_PASSED" in r.stdout
print("GLS:", "PASS" if ok else "FAIL")
sys.exit(0 if ok else 1)
