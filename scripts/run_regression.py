#!/usr/bin/env python3
"""RISC8 regression runner (Icarus Verilog).

Runs every unit TB + the top-level TB, derives a PASS/FAIL verdict from each log and
compares it with the *expected* verdict recorded in TESTS (the "baseline lock").

  default  : exit 0 if every actual verdict == expected verdict  -> detects unintended change
  --strict : expected verdict is PASS for everything             -> real design health (fails today)

Usage: python3 scripts/run_regression.py [--strict] [--report] [--seed N] [unit|top|name ...]
"""
import argparse, re, subprocess, sys, time, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUILD = ROOT / "sim" / "build"
LOGS = ROOT / "sim" / "logs"
ALL_RTL = ["rtl/dut_arithmetic_unit.sv", "rtl/dut_logic_unit.sv", "rtl/dut_shift_unit.sv",
           "rtl/dut_mux_4x1.sv", "rtl/dut_execution_unit.sv", "rtl/dut_mux_operand2.sv",
           "rtl/dut_register_bank.sv", "rtl/dut_20bit_instruction_decoder.sv",
           "rtl/dut_top_risc8_pipelined.sv"]

# name, tb top, tb file, rtl files, pass regex, fail regex, expected baseline verdict, note
TESTS = [
 ("arithmetic", "tb_arithmetic_unit", "tb/tb_arithmetic_unit.sv", ["rtl/dut_arithmetic_unit.sv"],
  r"ARITHMETIC_UNIT_TEST_PASSED", r"ARITHMETIC_UNIT_TEST_FAILED", "PASS", "clean"),
 ("logic", "tb_logic_unit", "tb/tb_logic_unit.sv", ["rtl/dut_logic_unit.sv"],
  r"Logic Unit Tests passed", r"Logic Unit Tests failed", "PASS", "RTL-04/D-02 open: model copies && / ||"),
 ("shift", "tb_shift_unit", "tb/tb_shift_unit.sv", ["rtl/dut_shift_unit.sv"],
  r"Logic Unit Tests passed", r"Logic Unit Tests failed", "PASS", "label typo; skips 2 vectors (TB-11)"),
 ("mux_op2", "tb_mux_operand2", "tb/tb_mux_operand2.sv", ["rtl/dut_mux_operand2.sv"],
  r"Mux_Op2_sel Test Passed", r"Mux_Op2_sel Test Failed", "PASS", "skips last vector (TB-11)"),
 ("decoder", "tb_20bit_instruction_decoder", "tb/tb_20bit_instruction_decoder.sv",
  ["rtl/dut_20bit_instruction_decoder.sv"],
  r"INSTRUCTION_DECODER_TEST_PASSED", r"INSTRUCTION_DECODER_TEST_FAILED", "PASS", "RTL-01 fixed (W_reg=1)"),
 ("regbank", "tb_register_bank", "tb/tb_register_bank.sv", ["rtl/dut_register_bank.sv"],
  r"REGISTER_BANK_TEST_PASSED", r"REGISTER_BANK_TEST_FAILED", "PASS", "RTL-02/03 fixed: clocked RF, sync reset"),
 ("execution", "tb_execution_unit", "tb/tb_execution_unit.sv", ALL_RTL,
  r"\[execution Unit Test Pass\]", r"\[execution Unit Test Fail\]", "PASS", "vacuous pass (TB-06)"),
 ("top", "tb_top_risc8_pipelined", "tb/tb_top_risc8_pipelined.sv", ALL_RTL,
  r"TB_TOP_PASSED", r"TB_TOP_FAILED", "PASS", "back-to-back, predictor + regfile + ISA checks"),
]


def run(cmd, cwd, log):
    t = time.time()
    p = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=900)
    log.write(p.stdout)
    return p.returncode, p.stdout, time.time() - t


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--strict", action="store_true")
    ap.add_argument("--seed", type=int, default=None, help="pass +SEED=<n> to the random testbenches")
    ap.add_argument("--report", action="store_true", help="write results/baseline_results.md")
    a = ap.parse_args()
    BUILD.mkdir(parents=True, exist_ok=True)
    LOGS.mkdir(parents=True, exist_ok=True)
    sel = [t for t in TESTS if not a.names or t[0] in a.names or (a.names == ["unit"] and t[0] != "top")]
    rows, bad = [], 0
    for name, top, tb, rtl, pas, fail, exp, note in sel:
        exp = "PASS" if a.strict else exp
        vvp = BUILD / f"{top}.vvp"
        vvp.unlink(missing_ok=True)
        with open(LOGS / f"{name}.log", "w") as log:
            rc, out, _ = run(["iverilog", "-g2012", "-Wall", "-s", top, "-o", str(vvp), str(ROOT / tb)] +
                             [str(ROOT / r) for r in rtl], ROOT, log)
            if rc != 0 or not vvp.exists():
                actual, secs = "ERROR", 0.0
            else:
                rc, out, secs = run(["vvp", str(vvp)] + ([f"+SEED={a.seed}"] if a.seed is not None else []), BUILD, log)
                if re.search(fail, out):
                    actual = "FAIL"
                elif re.search(pas, out):
                    actual = "PASS"
                else:
                    actual = "ERROR"
        ok = actual == exp
        bad += (not ok)
        rows.append((name, exp, actual, "ok" if ok else "MISMATCH", f"{secs:.1f}s", note))
    w = max(len(r[0]) for r in rows)
    print(f"{'test':<{w}}  expected  actual  result    time   note")
    for r in rows:
        print(f"{r[0]:<{w}}  {r[1]:<8}  {r[2]:<6}  {r[3]:<8}  {r[4]:>5}  {r[5]}")
    mode = "STRICT (all must PASS)" if a.strict else "BASELINE LOCK (actual must equal expected)"
    print(f"\nmode: {mode}\n{'REGRESSION OK' if not bad else f'REGRESSION FAILED: {bad} mismatch(es)'}")
    if a.report:
        (ROOT / "results").mkdir(exist_ok=True)
        d = ROOT / "results" / "baseline_results.md"
        with open(d, "w") as f:
            f.write("# Baseline regression results (auto-generated by `make report`)\n\n")
            f.write("Simulator: Icarus Verilog (`iverilog -g2012`). Expected = locked baseline verdict.\n\n")
            f.write("| test | expected | actual | result | note |\n|---|---|---|---|---|\n")
            for r in rows:
                f.write(f"| {r[0]} | {r[1]} | {r[2]} | {r[3]} | {r[5]} |\n")
        print(f"wrote {d.relative_to(ROOT)}")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
