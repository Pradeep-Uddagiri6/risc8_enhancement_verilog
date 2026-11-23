#!/usr/bin/env python3
"""Code-coverage analysis with Verilator 5.x (line + toggle coverage of the DUT, all 8 testbenches merged).

  python3 scripts/coverage.py                 run every TB with coverage, merge, write results/coverage_report.md
  python3 scripts/coverage.py --annotate      also keep annotated sources in sim/cov/annotated/ (lines marked % = never hit)
  python3 scripts/coverage.py --html          also write a browsable HTML report: results/coverage_html/index.html (needs lcov: sudo apt install lcov)
  python3 scripts/coverage.py --quick         +NVEC=2000 on the unit TBs and +NRAND=2000 on the top TB (smoke run)

Only files under rtl/ are reported (testbench code is excluded).
Verilator's generated --binary main does not write the coverage file, so this script builds each TB with its own tiny
main that calls coveragep()->write().  The coverage file must be written while the model is still alive (an earlier version wrote it after destruction and
produced garbage counts).  Functional coverage (covergroups) is NOT possible on Verilator 5.020 and is
tracked separately by the coverage counters printed inside each testbench.

Needs Verilator 5.x (verilator, verilator_coverage) and a C++ compiler.
"""
import argparse, pathlib, re, shutil, subprocess, sys, time

ROOT = pathlib.Path(__file__).resolve().parent.parent
RTL = ["rtl/dut_arithmetic_unit.sv", "rtl/dut_logic_unit.sv", "rtl/dut_shift_unit.sv", "rtl/dut_mux_4x1.sv",
       "rtl/dut_execution_unit.sv", "rtl/dut_mux_operand2.sv", "rtl/dut_register_bank.sv",
       "rtl/dut_20bit_instruction_decoder.sv", "rtl/dut_top_risc8_pipelined.sv"]
TBS = ["tb_arithmetic_unit", "tb_logic_unit", "tb_shift_unit", "tb_mux_operand2",
       "tb_20bit_instruction_decoder", "tb_register_bank", "tb_execution_unit", "tb_top_risc8_pipelined"]
MAIN = """#include "V{tb}.h"
#include "verilated.h"
#include "verilated_cov.h"
#include <memory>
int main(int argc, char** argv) {{
  const std::unique_ptr<VerilatedContext> ctx{{new VerilatedContext}};
  ctx->commandArgs(argc, argv);
  {{
    const std::unique_ptr<V{tb}> top{{new V{tb}{{ctx.get()}}}};
    while (!ctx->gotFinish()) {{
      top->eval();
      if (!top->eventsPending()) break;
      ctx->time(top->nextTimeSlot());
    }}
    top->final();
    ctx->coveragep()->write("coverage.dat");   // must happen while the model is still alive: the counters live inside it
  }}
  return 0;
}}
"""
VERDICT = re.compile(r"(\w+_TEST_PASSED|TB_TOP_PASSED|\w+_TEST_FAILED|TB_TOP_FAILED|\w+_PARTIAL_RUN_OK)")


def sh(cmd, cwd=None, log=None):
    r = subprocess.run(cmd, cwd=cwd, capture_output=True, text=True)
    if log:
        pathlib.Path(log).write_text(r.stdout + r.stderr)
    return r


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--annotate", action="store_true")
    ap.add_argument("--quick", action="store_true")
    ap.add_argument("--html", action="store_true", help="HTML report via lcov genhtml (open results/coverage_html/index.html)")
    a = ap.parse_args()
    for tool in ("verilator", "verilator_coverage"):
        if not shutil.which(tool):
            print(f"{tool} not found (need Verilator 5.x).  See docs/OPEN_SOURCE_TOOLS.md")
            sys.exit(2)

    cov = ROOT / "sim" / "cov"
    shutil.rmtree(cov, ignore_errors=True)
    cov.mkdir(parents=True)
    dats, rows, failed = [], [], False
    for tb in TBS:
        d = cov / tb
        d.mkdir()
        (d / "cov_main.cpp").write_text(MAIN.format(tb=tb))
        t0 = time.time()
        b = sh(["verilator", "--cc", "--exe", "--build", "--timing", "-j", "2",
                "--coverage-line", "--coverage-toggle", "-Wno-fatal", "-Wno-lint", "-Wno-style",
                "--top-module", tb, "-Mdir", str(d / "obj"), *RTL, f"tb/{tb}.sv", str(d / "cov_main.cpp")],
               cwd=ROOT, log=d / "build.log")
        if b.returncode != 0:
            print(f"{tb:32} BUILD FAILED (see {d}/build.log)")
            failed = True
            continue
        args = ["./obj/V" + tb]
        if a.quick:
            args += ["+NVEC=2000", "+NRAND=2000"]
        r = sh(args, cwd=d, log=d / "run.log")
        v = VERDICT.findall(r.stdout)
        verdict = v[-1] if v else "NO VERDICT"
        ok = verdict.endswith("PASSED") or verdict.endswith("PARTIAL_RUN_OK")
        failed |= not ok
        print(f"{tb:32} {verdict:34} {time.time() - t0:5.1f}s")
        if (d / "coverage.dat").exists():
            shutil.move(str(d / "coverage.dat"), str(cov / f"{tb}.dat"))
            dats.append(cov / f"{tb}.dat")
        rows.append((tb, verdict))
    if failed or not dats:
        print("a testbench failed or produced no coverage data - not reporting")
        sys.exit(1)

    merged = cov / "merged.dat"
    sh(["verilator_coverage", "--write", str(merged), *map(str, dats)], cwd=ROOT)
    if a.annotate:
        sh(["verilator_coverage", "--annotate", str(cov / "annotated"), "--annotate-all", "--annotate-min", "1", str(merged)],
           cwd=ROOT, log=cov / "annotate.log")

    if a.html:
        if not shutil.which("genhtml"):
            print("genhtml not found: sudo apt install lcov   (HTML report skipped)")
        else:
            info = cov / "coverage.info"
            sh(["verilator_coverage", "--write-info", str(info), str(merged)], cwd=ROOT)
            # keep only the RTL, drop testbench files from the report
            txt, keep, buf = info.read_text(), [], []
            for rec in txt.split("end_of_record"):
                if "SF:" in rec and "/rtl/" in rec.split("SF:")[1].split("\n")[0].replace("\\", "/") or "SF:rtl/" in rec:
                    keep.append(rec + "end_of_record")
            info.write_text("\n".join(k.strip("\n") for k in keep) + "\n")
            shutil.rmtree(ROOT / "results" / "coverage_html", ignore_errors=True)
            g = sh(["genhtml", "--branch-coverage", "--ignore-errors", "source,unmapped,inconsistent,category,empty",
                    "-o", str(ROOT / "results" / "coverage_html"), str(info)], cwd=ROOT, log=cov / "genhtml.log")
            print("HTML report: results/coverage_html/index.html" if g.returncode == 0 else f"genhtml failed, see {cov}/genhtml.log")

    def parse(path):
        """-> {(file, line, page-kind, signal/comment, column): total hits across every instance of that point}"""
        pts = {}
        for ln in pathlib.Path(path).read_text().splitlines():
            if not ln.startswith("C '"):
                continue
            body, _, cnt = ln[3:].rpartition("' ")
            f = dict(x.split("\x02", 1) for x in body.split("\x01") if "\x02" in x)
            if not f.get("f", "").startswith("rtl/"):
                continue
            kind = f["page"].split("/")[0].replace("v_", "")          # line | branch | toggle
            key = (f["f"], int(f["l"]), kind, f.get("o", ""), f.get("n", ""))
            pts[key] = pts.get(key, 0) + int(cnt)
        return pts

    allpts = parse(merged)
    kinds = ["line", "branch", "toggle"]
    out = ["# Code coverage report (Verilator 5.020)", "",
           f"Generated by `python3 scripts/coverage.py{' --quick' if a.quick else ''}`; all 8 testbenches merged; "
           "RTL files only. A point that exists in several module instances counts once and is covered if any instance hits it.", "",
           "* **line / branch**: statement and if/case-arm coverage.",
           "* **toggle**: a signal bit counts as covered when it changed value at least once (Verilator counts changes, not each direction).  "
           "`results/toggle_report.md` is an independent waveform check that requires both 0->1 and 1->0 on the top-level signals.", "",
           "| RTL file | line | branch | toggle | all points |", "|---|---|---|---|---|"]
    def frac(c, t):
        return f"{c}/{t} ({100.0 * c / t:.0f}%)" if t else "-"
    tot = {k: [0, 0] for k in kinds}
    for f in RTL:
        row, ac, at = [], 0, 0
        for k in kinds:
            pts = [v for key, v in allpts.items() if key[0] == f and key[2] == k]
            c = sum(1 for v in pts if v > 0)
            row.append(frac(c, len(pts)))
            tot[k][0] += c
            tot[k][1] += len(pts)
            ac += c
            at += len(pts)
        out.append(f"| `{f}` | " + " | ".join(row) + f" | {frac(ac, at)} |")
    allc = sum(v[0] for v in tot.values())
    allt = sum(v[1] for v in tot.values())
    out.append("| **total** | " + " | ".join(f"**{frac(*tot[k])}**" for k in kinds) + f" | **{frac(allc, allt)}** |")
    holes = sorted((k for k, v in allpts.items() if v == 0))
    out += ["", f"## Points never hit ({len(holes)})", ""]
    out += [f"- `{k[0]}:{k[1]}` {k[2]} `{k[3]}`" for k in holes] or ["- none"]
    (ROOT / "results").mkdir(exist_ok=True)
    (ROOT / "results" / "coverage_report.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    main()
