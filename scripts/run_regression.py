#!/usr/bin/env python3
"""RISC8 regression runner (Icarus Verilog or ModelSim/Questa).

Runs every unit TB + the top-level TB, derives a PASS/FAIL verdict from each log and
compares it with the *expected* verdict recorded in TESTS (the "baseline lock").

  default  : exit 0 if every actual verdict == expected verdict  -> detects unintended change
  --strict : expected verdict is PASS for everything

  --sim icarus   (default) iverilog + vvp
  --sim modelsim vlib/vlog/vsim from PATH, or from the directory in env MSIM_BIN.
                 Optional env MSIM_VOPTARGS=+acc adds -voptargs=+acc to vsim.
  --sim verilator  verilator --binary --timing (Verilator 5.x). Runs every test listed in VL_OK (all 8).

Usage: python3 scripts/run_regression.py [--sim icarus|modelsim|verilator] [--strict] [--report] [--seed N] [unit|top|name ...]
"""
import argparse, os, re, shutil, subprocess, sys, time, pathlib

ROOT = pathlib.Path(__file__).resolve().parent.parent
BUILD = ROOT / "sim" / "build"
LOGS = ROOT / "sim" / "logs"
MSIM = ROOT / "sim" / "modelsim"
ALL_RTL = ["rtl/dut_arithmetic_unit.sv", "rtl/dut_logic_unit.sv", "rtl/dut_shift_unit.sv",
           "rtl/dut_mux_4x1.sv", "rtl/dut_execution_unit.sv", "rtl/dut_mux_operand2.sv",
           "rtl/dut_register_bank.sv", "rtl/dut_20bit_instruction_decoder.sv",
           "rtl/dut_top_risc8_pipelined.sv"]

# name, tb top, tb file, rtl files, pass regex, fail regex, expected baseline verdict, note
TESTS = [
 ("arithmetic", "tb_arithmetic_unit", "tb/tb_arithmetic_unit.sv", ["rtl/dut_arithmetic_unit.sv"],
  r"ARITHMETIC_UNIT_TEST_PASSED", r"ARITHMETIC_UNIT_TEST_FAILED", "PASS", "exhaustive 2^17, clock-based"),
 ("logic", "tb_logic_unit", "tb/tb_logic_unit.sv", ["rtl/dut_logic_unit.sv"],
  r"LOGIC_UNIT_TEST_PASSED", r"LOGIC_UNIT_TEST_FAILED", "PASS", "exhaustive 2^17; D-02 open: logical &&/|| modelled (+BITWISE fails)"),
 ("shift", "tb_shift_unit", "tb/tb_shift_unit.sv", ["rtl/dut_shift_unit.sv"],
  r"SHIFT_UNIT_TEST_PASSED", r"SHIFT_UNIT_TEST_FAILED", "PASS", "exhaustive 2^17, bit-serial model"),
 ("mux_op2", "tb_mux_operand2", "tb/tb_mux_operand2.sv", ["rtl/dut_mux_operand2.sv"],
  r"MUX_OPERAND2_TEST_PASSED", r"MUX_OPERAND2_TEST_FAILED", "PASS", "exhaustive 2^17"),
 ("decoder", "tb_20bit_instruction_decoder", "tb/tb_20bit_instruction_decoder.sv",
  ["rtl/dut_20bit_instruction_decoder.sv"],
  r"INSTRUCTION_DECODER_TEST_PASSED", r"INSTRUCTION_DECODER_TEST_FAILED", "PASS", "exhaustive 2^20; W_reg=1 (D-01)"),
 ("regbank", "tb_register_bank", "tb/tb_register_bank.sv", ["rtl/dut_register_bank.sv"],
  r"REGISTER_BANK_TEST_PASSED", r"REGISTER_BANK_TEST_FAILED", "PASS", "RTL-02/03 fixed: clocked RF, sync reset"),
 ("execution", "tb_execution_unit", "tb/tb_execution_unit.sv", ALL_RTL,
  r"EXECUTION_UNIT_TEST_PASSED", r"EXECUTION_UNIT_TEST_FAILED", "PASS", "exhaustive 2^19 (ALU + result mux)"),
 ("top", "tb_top_risc8_pipelined", "tb/tb_top_risc8_pipelined.sv", ALL_RTL,
  r"TB_TOP_PASSED", r"TB_TOP_FAILED", "PASS", "back-to-back, predictor + regfile + ISA checks"),
]

# testbenches that run on Verilator (all of them; kept as a set so a future TB can be excluded explicitly)
VL_OK = {t[0] for t in TESTS}        # since v0.5 every testbench is race-free and runs on Verilator (TB-13 fixed)


def run(cmd, cwd, log):
    t = time.time()
    try:
        p = subprocess.run(cmd, cwd=cwd, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=1800)
    except FileNotFoundError as e:
        log.write(f"tool not found: {e}\n")
        return 127, f"tool not found: {e}", 0.0
    log.write(p.stdout)
    return p.returncode, p.stdout, time.time() - t


def msim_tool(name):
    d = os.environ.get("MSIM_BIN", "")
    return os.path.join(d, name) if d else name


def msim_compile(log):
    """compile every RTL + TB file once into sim/modelsim/work"""
    shutil.rmtree(MSIM / "work", ignore_errors=True)
    MSIM.mkdir(parents=True, exist_ok=True)
    rc, out, _ = run([msim_tool("vlib"), "work"], MSIM, log)
    if rc != 0:
        return False
    files = list(dict.fromkeys(ALL_RTL + [t[2] for t in TESTS]))
    rc, out, _ = run([msim_tool("vlog"), "-sv", "-work", "work"] + [str(ROOT / f) for f in files], MSIM, log)
    return rc == 0 and "** Error" not in out


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("names", nargs="*")
    ap.add_argument("--sim", choices=["icarus", "modelsim", "verilator"], default="icarus")
    ap.add_argument("--strict", action="store_true")
    ap.add_argument("--seed", type=int, default=None, help="pass +SEED=<n> to the random testbenches")
    ap.add_argument("--report", action="store_true", help="write results/baseline_results.md (icarus) or modelsim_results.md")
    a = ap.parse_args()
    BUILD.mkdir(parents=True, exist_ok=True)
    LOGS.mkdir(parents=True, exist_ok=True)
    sel = [t for t in TESTS if not a.names or t[0] in a.names or (a.names == ["unit"] and t[0] != "top")]
    seedargs = [f"+SEED={a.seed}"] if a.seed is not None else []

    if a.sim == "icarus" and (shutil.which("iverilog") is None or shutil.which("vvp") is None):
        print("iverilog/vvp not found. Install Icarus Verilog, or run the ModelSim flow instead:  --sim modelsim")
        sys.exit(2)
    vl = None
    if a.sim == "verilator":
        vl = shutil.which("verilator")
        if vl is None:
            print("verilator not found (need Verilator 5.x with --binary/--timing). See docs/OPEN_SOURCE_TOOLS.md")
            sys.exit(2)
    msim_ok = True
    if a.sim == "modelsim":
        if shutil.which(msim_tool("vsim")) is None or shutil.which(msim_tool("vlog")) is None:
            print("vsim/vlog not found: put the ModelSim bin directory on PATH or set MSIM_BIN=<dir>")
            sys.exit(2)
        with open(LOGS / "modelsim_compile.log", "w") as clog:
            msim_ok = msim_compile(clog)
        print("ModelSim compile:", "OK" if msim_ok else "FAILED (see sim/logs/modelsim_compile.log)")

    rows, bad = [], 0
    for name, top, tb, rtl, pas, fail, exp, note in sel:
        exp = "PASS" if a.strict else exp
        actual, secs = "ERROR", 0.0
        if a.sim == "icarus":
            vvp = BUILD / f"{top}.vvp"
            vvp.unlink(missing_ok=True)
            with open(LOGS / f"{name}.log", "w") as log:
                rc, out, _ = run(["iverilog", "-g2012", "-Wall", "-s", top, "-o", str(vvp), str(ROOT / tb)] +
                                 [str(ROOT / r) for r in rtl], ROOT, log)
                if rc == 0 and vvp.exists():
                    rc, out, secs = run(["vvp", str(vvp)] + seedargs, BUILD, log)
                else:
                    out = None
        elif a.sim == "verilator":
            if name not in VL_OK:
                rows.append((name, exp, "SKIP", "skip", "-", "event-driven TB: not Verilator-compatible (TB-13)"))
                continue
            mdir = BUILD / f"vl_{top}"
            shutil.rmtree(mdir, ignore_errors=True)
            exe = f"sim_{top}"
            with open(LOGS / f"{name}.vl.log", "w") as log:
                rc, out, _ = run([vl, "--binary", "--timing", "-Wno-fatal", "-Wno-lint", "-Wno-style",
                                  "--top-module", top, "-Mdir", str(mdir), "-o", exe] +
                                 [str(ROOT / r) for r in rtl] + [str(ROOT / tb)], ROOT, log)
                exe_path = next((p for p in (mdir / exe, mdir / (exe + ".exe")) if p.exists()), None)
                if rc == 0 and exe_path:
                    rc, out, secs = run([str(exe_path)] + seedargs, BUILD, log)
                else:
                    out = None
        elif a.sim == "modelsim" and msim_ok:
            vopt = os.environ.get("MSIM_VOPTARGS")
            cmd = ([msim_tool("vsim"), "-c", "-quiet"] + ([f"-voptargs={vopt}"] if vopt else []) + seedargs +
                   ["-do", "run -all; quit -f", f"work.{top}"])
            with open(LOGS / f"{name}.msim.log", "w") as log:
                rc, out, secs = run(cmd, MSIM, log)
        else:
            out = None
        if out is not None:
            if re.search(fail, out):
                actual = "FAIL"
            elif re.search(pas, out):
                actual = "PASS"
        ok = actual == exp
        bad += (not ok)
        rows.append((name, exp, actual, "ok" if ok else "MISMATCH", f"{secs:.1f}s", note))
    w = max(len(r[0]) for r in rows)
    print(f"{'test':<{w}}  expected  actual  result    time   note")
    for r in rows:
        print(f"{r[0]:<{w}}  {r[1]:<8}  {r[2]:<6}  {r[3]:<8}  {r[4]:>5}  {r[5]}")
    skipped = sum(1 for r in rows if r[2] == "SKIP")
    mode = "STRICT (all must PASS)" if a.strict else "BASELINE LOCK (actual must equal expected)"
    print(f"\nsimulator: {a.sim}   mode: {mode}\n{'REGRESSION OK' if not bad else f'REGRESSION FAILED: {bad} mismatch(es)'}" +
          (f"  ({skipped} skipped)" if skipped else ""))
    if a.report:
        (ROOT / "results").mkdir(exist_ok=True)
        d = ROOT / "results" / {"icarus": "baseline_results.md", "modelsim": "modelsim_results.md", "verilator": "verilator_results.md"}[a.sim]
        simname = {"icarus": "Icarus Verilog (`iverilog -g2012`)", "modelsim": "ModelSim/Questa (`vsim -c`)", "verilator": "Verilator (`--binary --timing`)"}[a.sim]
        with open(d, "w") as f:
            f.write("# Regression results (auto-generated by `make report` / `make msim-report`)\n\n")
            f.write(f"Simulator: {simname}. Expected = locked baseline verdict.\n\n")
            f.write("| test | expected | actual | result | note |\n|---|---|---|---|---|\n")
            for r in rows:
                f.write(f"| {r[0]} | {r[1]} | {r[2]} | {r[3]} | {r[5]} |\n")
        print(f"wrote {d.relative_to(ROOT)}")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
