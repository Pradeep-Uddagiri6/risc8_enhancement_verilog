#!/usr/bin/env python3
"""Mutation check: inject known bugs into a TEMPORARY COPY of rtl/, run the relevant testbench(es) through
scripts/run_regression.py and confirm each bug is CAUGHT (the targeted test reports FAIL).
Your working tree is never modified.

  U.. = unit-level bugs, run against the unit testbench ALONE (the bench must catch it without help from the top TB)
  T.. = pipeline-level bugs, run against the top-level testbench (plus the register-bank TB where relevant)

A mutation counts as CAUGHT only if a targeted test returns FAIL. NOT-APPLIED (the RTL text no longer matches)
and BROKEN (mutated RTL does not compile) are reported separately and make the run fail, so a stale entry
can never look like a success.

Usage: python scripts/mutation_check.py [--sim icarus|verilator|modelsim] [--only U01,T03] [--jobs N] [--list]
Exit code 0 = baseline green and every mutation caught.
"""
import argparse, concurrent.futures as cf, os, pathlib, shutil, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent

# id, description, rtl file, [(old, new), ...], tests to run
M = [
 ("U01", "arithmetic: subtract performs an add", "dut_arithmetic_unit.sv",
  [("result=operand1-operand2;", "result=operand1+operand2;")], ["arithmetic"]),
 ("U02", "arithmetic: add loses the carry (8-bit result)", "dut_arithmetic_unit.sv",
  [("result=operand1+operand2;", "result=(operand1+operand2)&10'h0FF;")], ["arithmetic"]),
 ("U03", "arithmetic: subtract result truncated to 9 bits", "dut_arithmetic_unit.sv",
  [("result=operand1-operand2;", "result=(operand1-operand2)&10'h1FF;")], ["arithmetic"]),
 ("U04", "arithmetic: operation polarity swapped", "dut_arithmetic_unit.sv",
  [("if(operation==1'b0) begin", "if(operation==1'b1) begin")], ["arithmetic"]),
 ("U05", "arithmetic: sensitivity list misses operand2", "dut_arithmetic_unit.sv",
  [("always@(operand1,operand2,operation)", "always@(operand1,operation)")], ["arithmetic"]),
 ("U06", "logic: AND replaced by OR", "dut_logic_unit.sv",
  [("Result=Operand1&&Operand2;", "Result=Operand1||Operand2;")], ["logic"]),
 ("U07", "logic: AND made bitwise (a D-02 change must be noticed)", "dut_logic_unit.sv",
  [("Result=Operand1&&Operand2;", "Result=Operand1&Operand2;")], ["logic"]),
 ("U08", "logic: OR replaced by XOR", "dut_logic_unit.sv",
  [("Result=Operand1||Operand2;", "Result=(Operand1!=8'd0)^(Operand2!=8'd0);")], ["logic"]),
 ("U09", "logic: sensitivity list misses Operand2", "dut_logic_unit.sv",
  [("always@(Operand2,Operand1,Operation)begin", "always@(Operand1,Operation)begin")], ["logic"]),
 ("U10", "shift: right shift performs a left shift", "dut_shift_unit.sv",
  [("Result=Operand2>>Operand1[2:0];", "Result=Operand2<<Operand1[2:0];")], ["shift"]),
 ("U11", "shift: amount uses 4 bits instead of 3", "dut_shift_unit.sv",
  [("Operand1[2:0]", "Operand1[3:0]")], ["shift"]),
 ("U12", "shift: sensitivity list misses Operand2 (original RTL-05)", "dut_shift_unit.sv",
  [("always@(*)begin", "always@(Operation,Operand1,Operand1)begin")], ["shift"]),
 ("U13", "shift: arithmetic (sign-filling) right shift", "dut_shift_unit.sv",
  [("Result=Operand2>>Operand1[2:0];", "Result=$signed(Operand2)>>>Operand1[2:0];")], ["shift"]),
 ("U14", "shift: value and amount operands swapped", "dut_shift_unit.sv",
  [("Result=Operand2>>Operand1[2:0];", "Result=Operand1>>Operand2[2:0];")], ["shift"]),
 ("U15", "operand2 mux: select polarity swapped", "dut_mux_operand2.sv",
  [("1'b0:Operand2=Imm_Data;", "1'b1:Operand2=Imm_Data;"), ("1'b1:Operand2=R_data2;", "1'b0:Operand2=R_data2;")], ["mux_op2"]),
 ("U16", "operand2 mux: register path stuck at immediate", "dut_mux_operand2.sv",
  [("1'b1:Operand2=R_data2;", "1'b1:Operand2=Imm_Data;")], ["mux_op2"]),
 ("U17", "operand2 mux: register data loses its upper nibble", "dut_mux_operand2.sv",
  [("1'b1:Operand2=R_data2;", "1'b1:Operand2={4'b0,R_data2[3:0]};")], ["mux_op2"]),
 ("U18", "decoder: W_reg tied to 0 (original RTL-01)", "dut_20bit_instruction_decoder.sv",
  [("W_reg     = 1'b1;", "W_reg     = 1'b0;")], ["decoder"]),
 ("U19", "decoder: R_addr1 taken from the R_addr2 field", "dut_20bit_instruction_decoder.sv",
  [("R_addr1   = Instruction[11:8];", "R_addr1   = Instruction[7:4];")], ["decoder"]),
 ("U20", "decoder: immediate loses bit 7", "dut_20bit_instruction_decoder.sv",
  [("Imm_Data  = Instruction[7:0];", "Imm_Data  = {1'b0,Instruction[6:0]};")], ["decoder"]),
 ("U21", "decoder: Res_sel taken from the wrong bits", "dut_20bit_instruction_decoder.sv",
  [("Res_sel   = Instruction[19:18];", "Res_sel   = Instruction[18:17];")], ["decoder"]),
 ("U22", "decoder: Op2_sel taken from the operation bit", "dut_20bit_instruction_decoder.sv",
  [("Op2_sel   = Instruction[16];", "Op2_sel   = Instruction[17];")], ["decoder"]),
 ("U23", "decoder: W_addr off by one bit position", "dut_20bit_instruction_decoder.sv",
  [("W_addr    = Instruction[15:12];", "W_addr    = Instruction[14:11];")], ["decoder"]),
 ("U24", "execution: logic and shift results swapped in the result mux", "dut_execution_unit.sv",
  [("  Result_LU,\n  Result_SU,\n  8'd0,", "  Result_SU,\n  Result_LU,\n  8'd0,")], ["execution"]),
 ("U25", "execution: res_sel=3 returns 1 instead of 0", "dut_execution_unit.sv",
  [("  8'd0,\n  Result_mux", "  8'd1,\n  Result_mux")], ["execution"]),
 ("U26", "execution: shift unit operation input tied to 0", "dut_execution_unit.sv",
  [("dut_shift_unit su1 (\n  operation,", "dut_shift_unit su1 (\n  1'b0,")], ["execution"]),
 ("U27", "execution: shift unit operands swapped", "dut_execution_unit.sv",
  [("dut_shift_unit su1 (\n  operation,\n  d1,\n  d2,", "dut_shift_unit su1 (\n  operation,\n  d2,\n  d1,")], ["execution"]),
 ("U28", "execution: result truncated to 8 bits", "dut_execution_unit.sv",
  [("assign result=Result_mux;", "assign result={2'b00,Result_mux[7:0]};")], ["execution"]),
 ("U29", "execution: logic unit operation input tied to 1", "dut_execution_unit.sv",
  [("dut_logic_unit lu1 (\n  operation,", "dut_logic_unit lu1 (\n  1'b1,")], ["execution"]),
 ("T01", "top: reset does not flush the write-enable chain", "dut_top_risc8_pipelined.sv",
  [("if(rst) begin", "if(1'b0) begin")], ["top"]),
 ("T02", "regfile: reset ignored", "dut_register_bank.sv",
  [("if(rst) begin", "if(1'b0) begin")], ["regbank", "top"]),
 ("T03", "top: write-back address one stage early", "dut_top_risc8_pipelined.sv",
  [(".waddr     (waddr_q_q_q),", ".waddr     (waddr_q_q),")], ["top"]),
 ("T04", "top: write enable one stage early", "dut_top_risc8_pipelined.sv",
  [(".write_reg (write_reg_q_q_q),", ".write_reg (write_reg_q_q),")], ["top"]),
 ("T05", "top: write-back data taken from the EX result", "dut_top_risc8_pipelined.sv",
  [("assign wdata = result_q[7:0];", "assign wdata = result[7:0];")], ["top"]),
 ("T06", "top: operation select misaligned by one stage", "dut_top_risc8_pipelined.sv",
  [(".operation (operation_q_q),", ".operation (operation_q),")], ["top"]),
 ("T07", "top: res_sel misaligned by one stage", "dut_top_risc8_pipelined.sv",
  [(".res_sel   (res_sel_q_q),", ".res_sel   (res_sel_q),")], ["top"]),
 ("T08", "top: immediate path misaligned by one stage", "dut_top_risc8_pipelined.sv",
  [(".Imm_Data (imm_data_q),", ".Imm_Data (imm_data),")], ["top"]),
 ("T09", "regfile: write-through forwarding added (hazard window disappears)", "dut_register_bank.sv",
  [("assign rdata1 = RB[raddr1];", "assign rdata1 = (write_reg && waddr==raddr1) ? wdata : RB[raddr1];")], ["top"]),
 ("T10", "regfile: write ignores write_reg", "dut_register_bank.sv",
  [("else if(write_reg) begin", "else begin")], ["regbank", "top"]),
]


def table_actuals(stdout, tests):
    res = {}
    for line in stdout.splitlines():
        p = line.split()
        if len(p) >= 4 and p[0] in tests and p[1] in ("PASS", "FAIL"):
            res[p[0]] = p[2]
    return res


def make_copy():
    tmp = pathlib.Path(tempfile.mkdtemp(prefix="risc8_mut_"))
    for d in ("rtl", "tb", "scripts"):
        shutil.copytree(ROOT / d, tmp / d, ignore=shutil.ignore_patterns("__pycache__"))
    return tmp


def run_reg(tmp, sim, tests):
    return subprocess.run([sys.executable, str(tmp / "scripts" / "run_regression.py"), "--sim", sim] + tests,
                          capture_output=True, text=True, cwd=tmp)


def run_one(m, sim):
    mid, desc, fname, edits, tests = m
    tmp = make_copy()
    try:
        p = tmp / "rtl" / fname
        s = p.read_text()
        for old, new in edits:
            if old not in s:
                return mid, desc, tests, "NOT-APPLIED", ""
            s = s.replace(old, new)
        p.write_text(s)
        r = run_reg(tmp, sim, tests)
        act = table_actuals(r.stdout, tests)
        failed = [t for t in tests if act.get(t) == "FAIL"]
        if failed:
            return mid, desc, tests, "CAUGHT", "by " + ",".join(failed)
        if any(v == "ERROR" for v in act.values()) or not act:
            return mid, desc, tests, "BROKEN", "mutated RTL did not compile/run"
        return mid, desc, tests, "MISSED", ""
    finally:
        shutil.rmtree(tmp, ignore_errors=True)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--sim", choices=["icarus", "verilator", "modelsim"], default="icarus")
    ap.add_argument("--only", default="", help="comma separated mutation ids")
    ap.add_argument("--jobs", type=int, default=max(1, min(4, os.cpu_count() or 1)))
    ap.add_argument("--list", action="store_true")
    a = ap.parse_args()
    if a.list:
        for m in M:
            print(f"{m[0]}  {m[1]}   [{','.join(m[4])}]")
        return
    sel = [m for m in M if not a.only or m[0] in a.only.split(",")]

    tmp = make_copy()
    try:
        r = run_reg(tmp, a.sim, [])
    finally:
        shutil.rmtree(tmp, ignore_errors=True)
    if r.returncode != 0:
        print("baseline is not green on this simulator, mutation results would be meaningless:\n" + r.stdout[-1500:])
        sys.exit(2)
    print(f"baseline green on {a.sim}; running {len(sel)} mutations with {a.jobs} parallel job(s)")

    with cf.ThreadPoolExecutor(max_workers=a.jobs) as ex:
        results = list(ex.map(lambda m: run_one(m, a.sim), sel))
    bad = 0
    for mid, desc, tests, status, info in results:
        print(f"{status:<11} {mid}  {desc}  [{','.join(tests)}] {info}")
        bad += status != "CAUGHT"
    caught = len(results) - bad
    print(f"\nmutations caught: {caught} / {len(results)}" + ("" if not bad else f"   ({bad} NOT caught - see above)"))
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
