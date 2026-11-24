# RISC8 – Verification Plan, Gap Analysis & Roadmap Tracker

> Living document. Update the **Status** column and the **Progress Log** at the end of every working session, then commit.
> Status legend: `☐` todo · `◐` in progress · `☑` done · `⊘` dropped/decided-against

- Baseline date: 2026-11-21
- Baseline tooling: Icarus Verilog 12.0 (`-g2012`). Commercial-simulator results not yet collected (see O-01).
- Baseline source: files as uploaded (9 DUT files, 7 unit/top TBs + arithmetic unit TB, README stub).

---

## 1. Where the project stands today

**Maturity: Level 1 of 5** – self-checking, plain-Verilog testbenches with scoreboard counters and per-unit reference models. A solid training-level start with good modular structure. Several defects (in both RTL and TBs) are currently invisible because the TBs are weak or mirror the RTL.

| Level | Description | Status |
|---|---|---|
| L0 | Waveform-eyeballing / directed only | passed |
| **L1** | **Self-checking TBs, counters, simple random** | **← current** |
| L2 | Clean SV TBs, independent ref model, SVA, functional + code coverage, scripted regression | next target |
| L3 | Layered environment (UVM) at top level: agent, sequences, scoreboard, predictor, coverage | |
| L4 | Formal (SVA proofs / equivalence), CI, coverage closure report, bug-tracking evidence | |

### 1.1 Baseline regression (as-uploaded files, Icarus 12)

| Testbench | Compiles? | Result | Comment |
|---|---|---|---|
| tb_arithmetic_unit | ✅ | **PASS** 200k/200k, 0 fail | Good. Only unit that is genuinely clean |
| tb_logic_unit | ❌ | syntax error (multi-line string literal) | non-portable string |
| tb_shift_unit | ❌ | same | |
| tb_mux_operand2 | ❌ | same | |
| tb_20bit_instruction_decoder | ❌ | same | also expects `W_reg=1`, DUT drives 0 (by inspection) |
| tb_register_bank | ❌ | same + `$dispaly` typo, trailing comma in `$display`, scoreboard prints appear outside the `initial` block (by inspection) | |
| tb_execution_unit | ✅ | "PASS" (100 vectors) | **vacuous** – see TB-06 (rewritten in v0.5, exhaustive) |
| tb_top_risc8_pipelined | ✅ (after renaming arithmetic module) | **FAIL** – 18,550 shift mismatches | real DUT bug RTL-05; and see TB-01 |

Experiment results worth remembering:
- Changing only the shift unit's sensitivity list to `always @(*)` turns the top-level run from 18,550 failures into a clean pass → RTL-05 confirmed.
- Probe on the top-level run: `rdata1` / `rdata2` were non-zero in **3 of 600,003 cycles** → the "200,000 random instructions" essentially all executed with operand1 = 0 (TB-01).

### 1.2 Instruction format inferred from RTL (needs to become an official spec – see P1)

```
 19 18 | 17 | 16      | 15 12 | 11  8 | 7      4 | 3 0
 res_sel op    op2_sel   waddr   raddr1  raddr2 /   (low nibble of imm)
                                          imm[7:0] overlaps raddr2[3:0]+[7:4]
```
- `res_sel`: 00 = arithmetic (add/sub), 01 = logic (and/or), 10 = shift (>> / <<), 11 = (unused, returns 0)
- `operation` (bit 17): selects second function within the unit (0: add / and / shr, 1: sub / or / shl)
- `op2_sel`: 0 = immediate, 1 = register (note: counter-intuitive polarity, document it)
- Imm and raddr2 share bits [7:4] – fine, but means R-type and I-type are mutually exclusive via `op2_sel`
- **No write-enable bit exists in the encoding** → how the register file gets written is an open architecture decision (D-01)

---

## 2. Findings register

Severity: **S1** blocks correctness/compile · **S2** hides bugs or wrong behaviour · **S3** quality / standards.

### 2.1 RTL

| ID | Sev | Finding | Evidence |
|---|---|---|---|
| RTL-01 | S1 | Decoder hard-wires `W_reg = 1'b0` → register file is **never written** by the pipeline; processor cannot hold state. Decoder TB expects 1, top TB assumes 0 (inconsistent) | read RTL; TB-01 probe |
| RTL-02 | S1 | Top has **no `rst` port**; `rst` is an implicit undriven wire feeding the register bank (iverilog warns). Reset can never reach the design; TB works around it via hierarchical backdoor writes | lint warning |
| RTL-03 | S1 | Register bank is purely combinational/level-sensitive `always @(*)` with write + reset + read inside: no clock, latch-like behaviour, reads frozen while `write_reg=1`, storage declared 10-bit but data 8-bit, reset mixed into combinational block | lint: "@* sensitive to all 16 words" |
| RTL-04 | S2 | Logic unit uses **logical** `&&` / `||` (result is only 0/1) instead of **bitwise** `&` / `\|`. The reference models in `tb_logic_unit` and the top/exec TBs copy the same expression, so the bug passes. Needs spec decision D-02 | read RTL + TBs |
| RTL-05 | S1 | Shift unit sensitivity list is `(Operation, Operand1, Operand1)` – `Operand2` missing, so output goes stale when only the shifted value changes | **confirmed by experiment** |
| RTL-06 | S3 | Shift unit comment says "arithmetic" shifts but implements logical shifts; shift amount comes from operand1 and value from operand2 (non-conventional, undocumented) | read RTL |
| RTL-07 | S1 | Module/file naming mismatch: uploaded `arithmetic_unit` module vs `dut_arithmetic_unit` instantiated in the execution unit (does not elaborate as uploaded); arithmetic files are `.txt`; `dut_top_risc8_pipelined.v` contains module `dut_top_risc_pipelined` | compile |
| RTL-08 | S2 | No hazard handling: back-to-back dependent instructions read stale register data (operands read 2 stages before write-back). Document as software NOP requirement or implement interlock/forwarding (D-03) | trace of pipeline |
| RTL-09 | S3 | `out` taps the **un-registered** execution result (EX stage), while write-back uses `result_q`. 10-bit result truncated to 8 bits at write-back; no carry/borrow/zero flags despite the 10-bit result | read RTL |
| RTL-10 | S3 | `res_sel = 11` silently returns 0 – undefined opcode behaviour not specified; no `default` in case statements, positional port connections everywhere, mixed `.v`/`.sv` | lint/style |

Positive notes: write-back alignment (`write_reg_q_q_q`, `waddr_q_q_q`, `result_q`) is consistent; the unit decomposition (decoder / regfile / operand mux / ALU units / result mux) is clean and easy to extend.

### 2.2 Testbench

| ID | Sev | Finding |
|---|---|---|
| TB-01 | S2 | Top TB: write-back reference update is commented out and RTL never writes, so the regfile stays 0 → all runs use operand1 = 0 and operand2 = imm or 0. Logic/shift/arith are effectively untested with real data |
| TB-02 | S2 | Top TB applies **one instruction at a time** (held for 3 clocks). Pipeline overlap, back-to-back instructions, hazards and latency alignment are never exercised |
| TB-03 | S2 | Stimulus driven with blocking assignment right after `@(posedge clk)` (race with DUT sampling); `rst` in TB is not connected to DUT; regfile initialised via hierarchical backdoor instead of reset |
| TB-04 | S2 | `res_sel = 2'b11` (25 % of random stimulus) is never checked |
| TB-05 | S2 | Reference models are copies of the RTL expressions → common-mode failures (RTL-04). Models must be written from the spec, independently |
| TB-06 | S2 | `tb_execution_unit`: only 100 vectors; shift is checked at `res_sel=2'b11` using `d1 >> d2` (different semantics from RTL, which uses `Operand2 >> Operand1[2:0]` at `res_sel=2'b10`). It "passes" only because ~97 % of random `d2` ≥ 8 → expected 0 = what the mux returns for sel 3. Real shift path never checked. Uses `!=` (X-blind) and `always @(*) #0` checker; summary prints `logic_fail_cnt` twice |
| TB-07 | S3 | Multi-line string literals in `$display` (illegal per SV-LRM unless `\`-continued; rejected by Icarus) in 5 TBs; typos (`$dispaly`) and trailing commas in register-bank TB |
| TB-08 | S3 | Input-change-triggered checkers (`always @(inputs) #0`) silently skip a vector when two consecutive random vectors are identical (≈1.5 expected per 200k for the 17-bit arithmetic TB). Prefer sample-on-clock or explicit stimulus/check handshake |
| TB-09 | S3 | No functional coverage, no code-coverage flow, no assertions, no fixed/printed seed, no waveform dumping standard, no regression script, no directed corner tests (e.g. `FF+FF`, `00-01`, shift by 0/7, reg R0/R15 boundaries), no pass/fail exit code for scripts |
| TB-11 | S3 | `tb_shift_unit` / `tb_mux_operand2` loops skip vectors (65534 of 65536 checked: loop bound / `i<65535`); shift TB prints "Logic Unit Tests passed" (copy-paste label) |
| TB-12 | S3 | **FIXED 2026-11-22: xorshift32 in the top TB; Icarus and Verilator now print identical counts.** Was: top TB stimulus uses `$random(seed)`: LRM-compliant simulators (Icarus, ModelSim/Questa, VCS, Xcelium) give identical streams, Verilator does not (near-constant values, 2000 resets instead of ~40) so a Verilator pass is weak evidence. Replace with a self-contained PRNG (xorshift) for tool-independent, reproducible stimulus (P3-12) |
| TB-13 | S3 | Legacy unit TBs (arithmetic, logic, shift, mux_op2, decoder, execution) rely on `#0` zero-delay ordering: fine on Icarus/ModelSim but on Verilator 5.020 arithmetic/decoder report FAILED only because the last vector is not checked (0 DUT mismatches), mux_op2 shows race mismatches, logic/shift/execution segfault. Runner marks them SKIP on Verilator. Fix = clock-based checking (P3-13) |
| TB-10 | S3 | Repo hygiene: README is a one-line stub; no build/run instructions; no `.gitignore`; no results/log artefacts |

---

### 2.3 Status of findings after stabilization (2026-11-21)

| Finding | Status | How verified |
|---|---|---|
| RTL-01 W_reg tied to 0 | **fixed** | decoder TB passes; mutation M02 caught |
| RTL-02 no rst port | **fixed** | top has `rst`; mutations M03/M04 caught |
| RTL-03 latch-style register file | **fixed** | clocked RF; new `tb_register_bank`; M13 caught; Verilator LATCH warnings gone |
| RTL-05 shift sensitivity list | **fixed** | M01 caught |
| RTL-07 naming | **fixed** | top module/file names match |
| RTL-08 no hazard handling | **documented**, pinned by directed test (M12 caught) | D-03 |
| RTL-04 logical vs bitwise | **open** (D-02) | M15 caught = change is detectable |
| RTL-06, RTL-09, RTL-10 | open / partial | |
| TB-01 operands always 0 | **fixed** (operand1 non-zero in ~56 % of instrs) | stats in top TB summary |
| TB-02 one instr at a time | **fixed** | 1 instr/clock, RAW dist 1/2/3 counted |
| TB-03 drive race / backdoor | **fixed** | negedge drive, no backdoor writes |
| TB-04 res_sel=11 unchecked | **fixed** | |
| TB-05 ref models copy RTL | **fixed in v0.5** (independent models in every TB); logic semantics still follow D-02 | |
| TB-05, TB-06, TB-08, TB-11, TB-13 | **fixed in v0.5** (six unit TBs rewritten, exhaustive, clock-based, Verilator-clean; 39/39 mutations caught) | v0.5 |
| TB-09, TB-10 | open | |

Mutation campaign (16 RTL mutations: reset, write-back alignment, enables, muxes, shift/logic/arith, forwarding): **16/16 caught**.

## 3. Open decisions (answer these before the related tasks start)

| ID | Question | Options | Decision |
|---|---|---|---|
| D-01 | How does an instruction request a register write? | (a) every instruction writes back except `res_sel=11` (treated as NOP) · (b) steal a bit / widen to 21-bit · (c) separate opcode field | ☑ **default taken 2026-11-21: `W_reg=1` for every instruction (res_sel=11 writes 0, no true NOP yet).** Revisit with P4-03 |
| D-02 | Logic unit semantics | bitwise `&`,`\|` (recommended for an 8-bit datapath) vs keep logical `&&`,`\|\|` | ☐ **OPEN – RTL and all reference models still use `&&`/`\|\|`; when decided flip the model in tb_logic_unit, tb_execution_unit and the top TB (`+BITWISE` on the first two already shows the failure)** (mutation M15 proves a change is detected, so flipping it is a 3-line edit) |
| D-03 | RAW hazard policy | document "insert 2 NOPs" · stall/interlock · forwarding network | ◐ **documented for now**: no forwarding, dependent instruction must be ≥3 issues after the writer (distance 1,2 read the OLD value). Locked by a directed test; P4-01 will change it |
| D-04 | Result width / flags | keep 10-bit `out` + 8-bit writeback (truncate) · add C/Z/N/V flags register | ☐ |
| D-05 | Shift semantics | keep (value=operand2, amount=operand1[2:0], logical) · swap operands · add arithmetic shift/rotate | ☐ |
| D-06 | Reg R0 | general-purpose (current) vs hard-wired zero | ☑ general-purpose kept |
| D-07 | Scope of "processor" | stay a pipelined datapath fed by an instruction port vs add PC + instruction memory (+ data memory/branches) | ☐ |

Open environment questions: **O-01** which simulators are available to you (Questa/VCS/Xcelium/Verilator/EDA Playground)? -> *answered 2026-11-22: ModelSim* UVM (P5) requires one that supports it.

---

## 4. Verification plan

### 4.1 Features to verify

| ID | Feature | Stimulus | Checker | Coverage item |
|---|---|---|---|---|
| F-01 | ADD (res_sel 00, op 0) incl. carry into bit 8/9 | directed corners + CR | ref model (spec-based) | cp_add_operands (0, 1, 7F, 80, FF, random) cross carry |
| F-02 | SUB incl. borrow / negative result | same | ref model | cp_sub_operands cross borrow |
| F-03 | AND / OR (per D-02) | directed + CR | ref model | cp_logic_op × operand bins (0, FF, AA/55) |
| F-04 | SHR / SHL, amounts 0–7, amount ≥ 8 masked | directed + CR | ref model | cp_shift_amt (0..7) × direction × value bins |
| F-05 | Result mux incl. undefined `res_sel=11` | CR | ref model + assertion | cp_res_sel (all 4) × op |
| F-06 | Operand-2 mux (imm vs reg) | CR | ref model | cp_op2_sel × operand bins |
| F-07 | Decoder field extraction (all 20 bits) | exhaustive-ish / CR | field-by-field predictor | cp_each_field_toggle |
| F-08 | Register file: reset values, write, read-after-write, dual read, same-address read/write, R0/R15 | directed + CR | memory model | cp_waddr × cp_raddr1 × cp_raddr2, write-while-read same address |
| F-09 | Pipeline latency & ordering (3-stage, back-to-back, bubbles) | streams with random gaps | cycle-accurate predictor | cp_back_to_back, cp_gap |
| F-10 | Hazards (per D-03) | dependent sequences at distance 1, 2, 3 | predictor with chosen semantics | cp_raw_distance × cp_unit |
| F-11 | Reset behaviour (initial, mid-stream) | assert rst in flight | assertions + model | cp_reset_in_flight |
| F-12 | X-propagation / illegal input handling | X on instruction bits, unused opcodes | assertions | – |

### 4.2 Methodology targets (L2 → L4)

1. **Independent reference model** written from the spec (function/class), never copy-pasted from RTL.
2. **Self-checking, clock-based scoreboard**; transaction queue handles pipeline latency.
3. **SVA assertions** bound to the DUT: reset values, no-X on outputs after reset, write-back alignment, one-hot/legal `res_sel`, regfile write → read-back, pipeline valid/latency.
4. **Functional coverage** (covergroups) per table above + crosses; **code coverage** (line/branch/toggle/FSM-n/a) from the simulator.
5. **Constrained-random + directed** tests with seed logging and reproducible re-run.
6. **Regression script** (Makefile or Python) running all unit TBs + top TB over N seeds, exits non-zero on fail, produces a summary table.
7. **Lint** (Verilator `--lint-only -Wall`, plus commercial lint if available) to zero warnings or documented waivers.
8. **UVM top-level env** (P5) and **formal** proofs of regfile and decoder properties.
9. **Bug-evidence trail**: every fixed bug gets a test that failed before the fix (see §6 workflow).

### 4.3 Exit criteria (project "done" for the verification milestone)

- All F-xx features have ≥1 test + ≥1 checker + ≥1 coverage item, tracked in the table above.
- Functional coverage 100 % (waivers documented), line/branch coverage ≥ 95 %, toggle ≥ 90 % (waivers documented).
- Lint clean; all assertions pass and are *covered* (no vacuous passes).
- Regression ≥ 100 seeds green on every committed change.
- Every S1/S2 finding in §2 closed with a regression test or explicitly waived in the decision log.

---

## 5. Roadmap & action tracker

### Phase 0 – Baseline & hygiene (1 session)
| ID | Task | Pri | Status | Notes |
|---|---|---|---|---|
| P0-01 | Baseline analysis & regression with open-source simulator | P0 | ☑ | done 2026-11-21, see §1.1 |
| P0-02 | Restructure repo: `rtl/`, `tb/`, `sim/`, `docs/`, `scripts/`, `results/` | P0 | ☑ | done 2026-11-21 |
| P0-03 | Fix naming: `arithmetic_unit` → `dut_arithmetic_unit`, rename `.txt` → `.sv`, align top file/module name (RTL-07) | P0 | ◐ | arithmetic renamed + top file now `.sv`; top **module** still `dut_top_risc_pipelined` (file name mismatch kept on purpose: renaming touches TB instantiation, do in P2) |
| P0-04 | Single-command build/run (`make all`, `make unit`, `make top`) and exit-code based pass/fail | P0 | ☑ | baseline-lock + `--strict` modes, lint ratchet |
| P0-05 | README: architecture block diagram, ISA table, how to run, status badge | P1 | ◐ | README with layout, how to run, known issues done; block diagram + ISA table pending spec (P1) |
| P0-07 | ModelSim/Questa flow: `.do` scripts, `make msim`, `--sim modelsim`, `docs/MODELSIM.md` | P0 | ◐ | written 2026-11-22, **not yet run in ModelSim** - send first `make msim` output; compare top-TB fingerprint lines in docs/MODELSIM.md |
| P0-08 | Open-source tool flow: `--sim verilator`, `run.sh vl`, `docs/OPEN_SOURCE_TOOLS.md` | P1 | ☑ | tested here (Icarus 12, Verilator 5.020) incl. injected-bug checks; Windows install path documented, not verified on a Windows machine |
| P0-06 | Add `.gitignore`, simulator logs/vcd excluded, tag `v0.1-baseline` | P1 | ◐ | `.gitignore` done; tag after you commit |

### Phase 1 – Specification (1 session)
| ID | Task | Pri | Status | Notes |
|---|---|---|---|---|
| P1-01 | Decide D-01 … D-07 and log them | P0 | ☐ | |
| P1-02 | Write `docs/spec.md`: instruction format, opcode table, pipeline diagram, latency, reset, hazards, undefined behaviour | P0 | ☐ | basis for independent ref model |
| P1-03 | Create feature list F-01…F-12 with unique IDs in `docs/vplan.md` (copy §4.1) | P1 | ☐ | |

### Phase 2 – Fix defects, bug-first (2–3 sessions)
For each item: write/enable a failing test → fix RTL → test passes → commit with the finding ID.
| ID | Task | Closes | Status |
|---|---|---|---|
| P2-01 | Shift unit: `always @(*)` (+ per D-05 semantics) | RTL-05, RTL-06 | ☑ sensitivity fixed + comment; D-05 semantics unchanged/open |
| P2-02 | Logic unit bitwise ops (per D-02) | RTL-04 | ☐ waiting for D-02 |
| P2-03 | Top: add `clk`/`rst` ports, wire reset to regfile | RTL-02 | ☑ sync active-high `rst`; also flushes the write-enable chain; module renamed `dut_top_risc8_pipelined`, named port connections |
| P2-04 | Register file rewrite: synchronous write, async/sync reset (spec), combinational reads, 8-bit storage, defined same-address behaviour | RTL-03 | ☑ clocked, sync reset (priority over write), comb read = read-before-write |
| P2-05 | Decoder: write-enable per D-01 | RTL-01 | ☑ `W_reg=1`, `always @(*)` |
| P2-06 | Result mux: defined `res_sel=11` behaviour + `default` branches | RTL-10 | ◐ res_sel=11 = write 0 is now specified and tested; `default` branches/named ports in sub-units pending |
| P2-07 | Lint-clean pass (Verilator -Wall), named port connections | RTL-10 | ◐ 25 -> 15 warnings (remaining: width/unused, no latches, no implicit nets); ratchet re-locked at 15 |

### Phase 3 – Testbench modernisation to L2 (3–4 sessions)
| ID | Task | Closes | Status |
|---|---|---|---|
| P3-01 | Make every unit TB compile on ≥2 simulators (string literals, typos, begin/end) | TB-07 | ◐ Icarus clean; top TB also builds/runs on Verilator (weak stimulus, TB-12); ModelSim pending first run (P0-07) |
| P3-02 | Replace copied ref models with spec-based models in one shared package/file | TB-05 | ✅ v0.5 |
| P3-03 | Directed corner-case tests per unit | TB-09 | ◐ exhaustive stimulus covers all corners; named directed tests not needed for combinational units |
| P3-04 | Fix `tb_execution_unit`: correct res_sel map, 10k+ vectors, `!==`, clock-based check | TB-06, TB-08 | ✅ v0.5 |
| P3-05 | Top TB: reset via port, no backdoor, drive on negedge/NBA, model write-back so operands are non-trivial | TB-01, TB-03 | ☑ (read-only hierarchical peeks into `rb1.RB` for checking; no backdoor writes) |
| P3-06 | Top TB: back-to-back instruction streams with predictor queue (pipeline-aware scoreboard) | TB-02 | ☑ 1 instr/clock, EX/write-back/regfile checked every cycle, ISA-model cross-check, reset injection |
| P3-07 | Check `res_sel=11` and illegal inputs | TB-04 | ◐ res_sel=11 checked (directed + random); X/illegal-input checks pending |
| P3-08 | SVA bind file (reset, X-check, alignment, regfile RAW) | TB-09 | ☐ |
| P3-09 | Functional covergroups for F-01…F-12; coverage report script | TB-09 | ☐ |
| P3-10 | Regression runner: N seeds, summary table, non-zero exit on failure | TB-09 | ☐ |
| P3-11 | Code coverage flow + first coverage report committed to `results/` | TB-09 | ✅ v0.6 (`run.sh cov`; line 100 %, branch 100 %, toggle 95 %, see D-02 evidence) |
| P3-12 | Self-contained PRNG in top TB (identical stimulus on every simulator) | TB-12 | ☑ |
| P3-13 | Rewrite the 6 legacy unit TBs clock-based (no `#0`), spec-based models, directed corners, all vectors checked; then enable them on Verilator | TB-13, TB-05, TB-06, TB-08, TB-11 | ✅ v0.5 |

### Phase 4 – Incremental architecture features (each = spec update → RTL → tests → coverage)
| ID | Feature | Depends | Status |
|---|---|---|---|
| P4-01 | RAW hazard handling per D-03 (interlock or forwarding) | P3-06 | ☐ |
| P4-02 | Status flags C/Z/N/V + registered `out`/valid signal | D-04 | ☐ |
| P4-03 | NOP / halt encoding, `valid` pipeline bit | D-01 | ☐ |
| P4-04 | More ALU ops: XOR, NOT, ASR, rotate | P3 done | ☐ |
| P4-05 | Program counter + instruction memory (fetch stage) | D-07 | ☐ |
| P4-06 | Data memory + load/store | P4-05 | ☐ |
| P4-07 | Branch / jump + flush | P4-05 | ☐ |

### Phase 5 – Industry-grade verification showcase (L3/L4)
| ID | Task | Status |
|---|---|---|
| P5-01 | UVM env at top level: instruction agent (driver/monitor/sequencer), predictor, scoreboard, coverage subscriber | ☐ |
| P5-02 | UVM sequences: directed, constrained-random, hazard-stress, reset-in-flight; test library with seed control | ☐ |
| P5-03 | Formal: SVA properties for regfile + decoder + pipeline alignment, proven (Jasper/SymbiYosys); cover properties to show non-vacuity | ☐ |
| P5-04 | CI (GitHub Actions): lint + unit + top regression + coverage artefact on every push | ☐ |
| P5-05 | Coverage closure report + bug log with before/after evidence | ☐ |
| P5-06 | Synthesis check (Yosys): no latches, area summary, gate-level simulation, RTL-vs-netlist equivalence | ✅ v0.6 (`run.sh synth`; see docs/SYNTHESIS.md). Timing (STA/SDC) still open: P5-07 |
| P5-07 | Static timing: SDC + OpenSTA/OpenLane on the sky130 netlist, fmax estimate, hold/setup report | ☐ |
| P5-08 | Gate-level sim of the sky130-mapped netlist (needs cell Verilog models), re-run after D-01/D-02 RTL changes | ☐ |

### Phase 6 – Release
| ID | Task | Status |
|---|---|---|
| P6-01 | Final README with architecture, vplan, results, coverage numbers, how to reproduce | ☐ |
| P6-02 | Tag `v1.0`, short write-up/diagram set for portfolio | ☐ |

---

## 6. Working agreement (how we keep this honest)

1. **Bug-first workflow**: reproduce with a failing test → fix → test passes → commit message references finding ID (e.g. `fix(RTL-05): shift sensitivity list`).
2. **Never change RTL and its checker in the same step without noting it** – the spec is the source of truth, not the RTL.
3. **Each feature**: spec change → vplan row → RTL → test → checker → coverage → regression green → tracker updated.
4. **Tracker hygiene**: update the Status column and the Progress Log before each commit; tag milestones (`v0.1-baseline`, `v0.5-L2`, `v1.0`).

---

## 7. Progress log

| Date | Session summary | Items closed | Next |
|---|---|---|---|
| 2026-11-21 | Uploaded files reviewed; baseline compiled/simulated on Icarus; findings register, vplan and roadmap created | P0-01 | Decide D-01…D-07 (esp. D-01, D-02, D-05); then P0-02…P0-06 |
| 2026-11-21 (2) | Baseline cleanup: repo restructure, compile fixes (string literals, `$dispaly`, arithmetic naming), Makefile + regression runner with baseline lock and strict mode, Verilator lint ratchet (25 warnings recorded) | P0-02, P0-04; P0-03/05/06 partial | Decide D-01…D-07, then P1 spec |
| 2026-11-21 (3) | Stabilization: `W_reg`/`rst` added, clocked register file, shift sensitivity fixed, top renamed; new pipeline-aware top TB (back-to-back, predictor, ISA cross-check, reset injection, hazard-window test), new regbank TB; 16/16 mutations caught; lint 25->15; all 8 TBs PASS | RTL-01/02/03/05/07, TB-01/02/03/04, P2-01/03/04/05, P3-05/06 | Decide D-02 (logic ops), D-05 (shift), D-03 (hazards); then P1 spec |
| 2026-11-22 | ModelSim/Questa flow (do-files, `make msim`, runner `--sim modelsim`, docs/MODELSIM.md); Verilator second-tool run exposed TB-12; git variants packaged | P0-07 (written, unverified in ModelSim) | Run `make msim` in ModelSim and send output; push variants; decide D-02/D-05 |
| 2026-11-22 (2) | User hit `make: command not found` (Windows/Git Bash): added `run.sh` make-free launcher; runner/lint now print clear messages when iverilog/verilator are missing (lint used to report a false OK without verilator) | P0-04 hardened | Run `bash run.sh msim` and send output |
| 2026-11-22 (3) | ModelSim GUI flow confirmed working by user. Verilator study: 5/7 legacy unit TBs not Verilator-compatible (TB-13); top TB made simulator-independent (xorshift32, TB-12 fixed, Icarus == Verilator bit-for-bit); `--sim verilator` / `run.sh vl`; 16/16 mutations re-caught on Icarus, 3 injected bugs caught on Verilator | TB-12, P3-12, P0-08 | Rewrite unit TBs (P3-13) or decide D-02/D-05 and write the spec (P1) |
| 2026-11-22 (4) | Six unit TBs rewritten (exhaustive, clock-based, independent models); all 8 TBs PASS on Icarus and Verilator with identical output; `scripts/mutation_check.py` 39/39 caught (29 by unit TBs alone); `+BITWISE` demo of D-02 | TB-05/06/08/11/13, P3-02/03/04/13 | Decide D-02/D-05, write spec (P1), add coverage/SVA |
| 2026-11-23 | Code-coverage analysis on v0.5 (Verilator, all 8 TBs merged): line 100 % (17/17), branch 100 % (10/10), toggle 95 % (559/588). Real toggle holes: logic-unit result bits 1..7 never change (logical `&&`/`||` gives a 1-bit result, evidence for D-02) and `mux_4x1` input 3 constant 0 (res_sel=11, by design). Top-level toggle 163/163 and independent waveform check 162/163 (only `write_reg`, tied to 1, D-01). Coverage-script bug found and fixed (file was written after model destruction). Positional port connections remain in `dut_execution_unit` (style item, planned for v0.6). ModelSim edition has no code-coverage license; Verilator + lcov HTML used instead | P3-11 | Decide D-01/D-02/D-05; functional coverage (P3-09), SVA (P3-10) |
| 2026-11-24 | Synthesis flow added (Yosys 0.33): generic netlist 839 cells / 184 flops (128 = 16x8 regfile), no latches; sky130hd mapping 611 cells, 186 flops, area 7842.5 um^2; gate-level sim of the generic netlist passes the top TB (20000 random instrs); formal equivalence RTL vs netlist proven (459/459 cells). STA not done (OpenSTA unavailable in apt) | P5-06 | Decide D-01/D-02/D-05; STA (P5-07); re-synthesize after v0.6 RTL |
