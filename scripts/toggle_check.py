#!/usr/bin/env python3
"""Independent toggle-coverage check for the top-level pipeline, from an Icarus waveform (VCD).

Why: Verilator counts a bit as toggled when it changed at all; this independent check requires BOTH directions (0->1 and 1->0).
This script counts, for every
signal directly inside dut_top_risc8_pipelined, how many bits were seen going 0->1 AND 1->0, from the actual waveform.

  python3 scripts/toggle_check.py [--nrand N]      default N = 20000 random instructions (the VCD gets large above ~50k)

Needs Icarus Verilog.  Writes results/toggle_report.md.
"""
import argparse, pathlib, re, subprocess, sys, tempfile

ROOT = pathlib.Path(__file__).resolve().parent.parent


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--nrand", type=int, default=20000)
    a = ap.parse_args()
    tmp = pathlib.Path(tempfile.mkdtemp(prefix="risc8_vcd_"))
    vcd = tmp / "t.vcd"
    (tmp / "dump.sv").write_text(
        f'module dumper; initial begin $dumpfile("{vcd}"); $dumpvars(0, tb_top_risc8_pipelined.dut); end endmodule\n')
    rtl = sorted(str(p) for p in (ROOT / "rtl").glob("*.sv"))
    r = subprocess.run(["iverilog", "-g2012", "-o", str(tmp / "a.out"), "-s", "tb_top_risc8_pipelined", "-s", "dumper",
                        *rtl, str(ROOT / "tb" / "tb_top_risc8_pipelined.sv"), str(tmp / "dump.sv")],
                       capture_output=True, text=True)
    if r.returncode:
        print(r.stderr)
        sys.exit(2)
    r = subprocess.run(["vvp", "-n", str(tmp / "a.out"), f"+NRAND={a.nrand}"], capture_output=True, text=True)
    if "TB_TOP_PASSED" not in r.stdout:
        print("top testbench did not pass; not reporting\n" + r.stdout[-800:])
        sys.exit(1)

    ids, last, tog, scope = {}, {}, {}, []
    for ln in vcd.read_text().splitlines():
        m = re.match(r"\$scope module (\S+)", ln)
        if m:
            scope.append(m.group(1))
            continue
        if ln.startswith("$upscope"):
            scope.pop()
            continue
        m = re.match(r"\$var \w+ (\d+) (\S+) (\w+)", ln)
        if m and len(scope) == 2:                       # signals directly inside the dut
            ids[m.group(2)] = (m.group(3), int(m.group(1)))
            continue
        m = re.match(r"(?:b([01xz]+) |([01xz]))(\S+)$", ln)
        if m and m.group(3) in ids:
            n, w = ids[m.group(3)]
            v = (m.group(1) or m.group(2)).rjust(w, "0")
            p = last.get(n)
            if p:
                for b in range(w):
                    x, y = p[w - 1 - b], v[w - 1 - b]
                    if x != y and x in "01" and y in "01":
                        tog.setdefault((n, b), set()).add(x + y)
            last[n] = v
    rows, tot_c, tot_t, holes = [], 0, 0, []
    for n, w in sorted(set(ids.values())):
        full = [b for b in range(w) if tog.get((n, b), set()) >= {"01", "10"}]
        miss = [b for b in range(w) if b not in full]
        tot_c += len(full)
        tot_t += w
        rows.append(f"| `{n}` | {w} | {len(full)} | {miss if miss else '-'} |")
        holes += [f"{n}[{b}]" for b in miss]
    out = ["# Toggle coverage of dut_top_risc8_pipelined (from an Icarus waveform)", "",
           f"Top TB with +NRAND={a.nrand}; a bit counts when seen going 0->1 and 1->0.  "
           "Independent of Verilator's toggle instrumentation, and stricter: both directions are required.", "",
           "| signal | bits | bits toggled both ways | missing bits |", "|---|---|---|---|", *rows, "",
           f"**total: {tot_c}/{tot_t} bits ({100.0 * tot_c / tot_t:.1f}%)**"]
    if holes:
        out += ["", "Holes: " + ", ".join(holes)]
    (ROOT / "results").mkdir(exist_ok=True)
    (ROOT / "results" / "toggle_report.md").write_text("\n".join(out) + "\n")
    print("\n".join(out))


if __name__ == "__main__":
    main()
