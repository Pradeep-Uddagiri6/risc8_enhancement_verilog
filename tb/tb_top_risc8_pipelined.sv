/* testbench: top risc8 pipelined
 *
 * One instruction is issued EVERY clock (back-to-back).  A cycle-accurate predictor, written from the
 * pipeline spec (see rtl/dut_top_risc8_pipelined.sv header), predicts for every instruction
 *   - the EX result visible on `out`            (2 cycles after issue)
 *   - the write-back data/address/enable        (3 cycles after issue)
 *   - the architectural register-file contents  (compared every cycle against dut.rb1.RB)
 * The reference ALU below is the operation spec "as currently implemented" (logic unit uses
 * logical &&/|| -> decision D-02; shift: value=operand2, amount=operand1[2:0] -> D-05).
 *
 * Phases: reset | directed init + corner sweep | known-hazard-window check | random hazard-free
 *         (also cross-checked against a sequential ISA model) | random with hazards + reset injection.
 * Knobs:  +SEED=<n>  +NRAND=<n>   (stimulus = built-in xorshift32, identical on Icarus/ModelSim/Verilator)
 */
module tb_top_risc8_pipelined;
  reg        clk;
  reg        rst;
  reg [19:0] instruction;
  wire [9:0] out;

  dut_top_risc8_pipelined dut (.clk(clk), .rst(rst), .instruction(instruction), .out(out));

  initial clk = 1'b0;
  always #5 clk = ~clk;                    /* 100 MHz */

  /* ------------------------------------------------------------ models and state */
  reg [7:0] ref_rf  [0:15];                /* pipeline-timing register file view            */
  reg [7:0] arch_rf [0:15];                /* sequential ISA model (hazard-free phases only) */
  reg [9:0] q_out  [0:7];                  /* ring buffers indexed by (issue number % 8)     */
  reg [7:0] q_wb   [0:7];
  reg       q_wr   [0:7];
  reg [3:0] q_wa   [0:7];

  integer m;                               /* issue number of the instruction driven this cycle */
  integer seed, nrand;
  reg [31:0] rng;                          /* xorshift32 state: same stimulus on every simulator (TB-12) */
  reg [19:0] g_ins;

  /* error / check counters */
  integer out_chk = 0, out_err = 0, wb_chk = 0, wb_err = 0, rf_chk = 0, rf_err = 0;
  integer isa_chk = 0, isa_err = 0, haz_dir_err = 0, errs_printed = 0;
  /* stimulus statistics */
  integer n_issued = 0, n_rst_cycles = 0, n_resets = 0;
  integer n_raw1 = 0, n_raw2 = 0, n_raw3 = 0;
  integer cnt_op [0:7];                    /* index = {res_sel, operation} */
  integer n_a_nz = 0, n_b_nz = 0, n_wr_to [0:15];

  function [9:0] ref_alu;
    input [1:0] sel;
    input       op;
    input [7:0] a, b;
    begin
      case (sel)
        2'b00:   ref_alu = op ? ({2'b00, a} - {2'b00, b}) : ({2'b00, a} + {2'b00, b});
        2'b01:   ref_alu = op ? {9'b0, ((a != 8'd0) || (b != 8'd0))}
                              : {9'b0, ((a != 8'd0) && (b != 8'd0))};
        2'b10:   ref_alu = op ? {2'b00, (b << a[2:0])} : {2'b00, (b >> a[2:0])};
        default: ref_alu = 10'd0;
      endcase
    end
  endfunction

  function [31:0] rand32;                  /* xorshift32, never returns the same value twice in a row */
    input dummy;                           /* Verilog-2001 functions need at least one input */
    begin
      rng = rng ^ (rng << 13);
      rng = rng ^ (rng >> 17);
      rng = rng ^ (rng << 5);
      rand32 = rng;
    end
  endfunction

  function [19:0] mk;                      /* build an instruction */
    input [1:0] sel;
    input       op, osel;
    input [3:0] wa, ra1;
    input [7:0] low;                       /* immediate, or {raddr2, x} when osel=1 */
    mk = {sel, op, osel, wa, ra1, low};
  endfunction

  function [7:0] corner;
    input [2:0] i;
    case (i)
      3'd0: corner = 8'h00;  3'd1: corner = 8'h01;  3'd2: corner = 8'h7F;  3'd3: corner = 8'h80;
      3'd4: corner = 8'hFF;  3'd5: corner = 8'hAA;  3'd6: corner = 8'h55;  default: corner = 8'hF0;
    endcase
  endfunction

  task report_err;
    input [255:0] what;
    begin
      if (errs_printed < 25) begin
        errs_printed = errs_printed + 1;
        $display("%0t [ERROR %0s] issue#=%0d out=%0h wdata=%0h wr=%b wa=%0h", $time, what, m,
                 out, dut.wdata, dut.write_reg_q_q_q, dut.waddr_q_q_q);
      end
    end
  endtask

  /* ------------------------------------------------------------ one clock of the testbench */
  task cycle;
    input [19:0] ins;
    input        rst_val;
    input        do_isa;
    integer j, k;
    reg [1:0] sel; reg op, osel; reg [3:0] wa, ra1, ra2; reg [7:0] imm, a, b, aa, bb;
    reg [9:0] r, risa;
    reg h1, h2, h3;
    begin
      @(negedge clk);
      /* (1) check what the DUT shows now: out = result of issue m-2, write-back stage = issue m-3 */
      j = m - 2;
      if (j >= 0) begin
        out_chk = out_chk + 1;
        if (out !== q_out[j % 8]) begin out_err = out_err + 1; report_err("out"); end
      end
      j = m - 3;
      if (j >= 0) begin
        wb_chk = wb_chk + 1;
        if (dut.write_reg_q_q_q !== q_wr[j % 8] ||
            (q_wr[j % 8] && (dut.waddr_q_q_q !== q_wa[j % 8] || dut.wdata !== q_wb[j % 8]))) begin
          wb_err = wb_err + 1; report_err("writeback");
        end
      end
      for (k = 0; k < 16; k = k + 1) begin
        rf_chk = rf_chk + 1;
        if (dut.rb1.RB[k] !== ref_rf[k]) begin rf_err = rf_err + 1; report_err("regfile"); end
      end

      /* (2) model update for the edge that follows this negedge */
      if (rst_val) begin                   /* reset: flush instrs m-3..m-1 (and m), clear register file */
        for (k = 1; k <= 3; k = k + 1) if (m - k >= 0) q_wr[(m - k) % 8] = 1'b0;
        for (k = 0; k < 16; k = k + 1) ref_rf[k] = 8'd0;
        n_rst_cycles = n_rst_cycles + 1;
      end else begin                       /* instr m-3 commits at the coming edge */
        j = m - 3;
        if (j >= 0 && q_wr[j % 8]) ref_rf[q_wa[j % 8]] = q_wb[j % 8];
      end

      /* (3) predict instruction m (operands = register file as seen after the coming edge) */
      sel = ins[19:18]; op = ins[17]; osel = ins[16]; wa = ins[15:12];
      ra1 = ins[11:8];  ra2 = ins[7:4]; imm = ins[7:0];
      a = ref_rf[ra1];
      b = osel ? ref_rf[ra2] : imm;
      r = ref_alu(sel, op, a, b);

      /* RAW statistics against the 3 previous issues (distance 1, 2 = hazard, 3 = boundary) */
      h1 = q_wr[(m + 7) % 8] && ((ra1 == q_wa[(m + 7) % 8]) || (osel && ra2 == q_wa[(m + 7) % 8]));
      h2 = q_wr[(m + 6) % 8] && ((ra1 == q_wa[(m + 6) % 8]) || (osel && ra2 == q_wa[(m + 6) % 8]));
      h3 = q_wr[(m + 5) % 8] && ((ra1 == q_wa[(m + 5) % 8]) || (osel && ra2 == q_wa[(m + 5) % 8]));
      if (!rst_val && m >= 3) begin
        if (h1) n_raw1 = n_raw1 + 1;
        else if (h2) n_raw2 = n_raw2 + 1;
        else if (h3) n_raw3 = n_raw3 + 1;
      end

      if (do_isa) begin                    /* sequential ISA model must agree when there is no hazard */
        aa = arch_rf[ra1];
        bb = osel ? arch_rf[ra2] : imm;
        risa = ref_alu(sel, op, aa, bb);
        isa_chk = isa_chk + 1;
        if (risa !== r) begin isa_err = isa_err + 1; report_err("isa-vs-pipeline-model"); end
        arch_rf[wa] = risa[7:0];
      end

      q_out[m % 8] = r;
      q_wb [m % 8] = r[7:0];
      q_wa [m % 8] = wa;
      q_wr [m % 8] = !rst_val;             /* every instruction writes back; reset squashes it */

      if (!rst_val) begin
        cnt_op[{sel, op}] = cnt_op[{sel, op}] + 1;
        n_wr_to[wa] = n_wr_to[wa] + 1;
        if (a != 8'd0) n_a_nz = n_a_nz + 1;
        if (b != 8'd0) n_b_nz = n_b_nz + 1;
      end

      /* (4) drive */
      instruction = ins;
      rst         = rst_val;
      n_issued    = n_issued + 1;
      m           = m + 1;
    end
  endtask

  /* sequential ISA model state = pipeline view with all in-flight writes applied */
  task sync_arch;
    integer j, k;
    begin
      for (k = 0; k < 16; k = k + 1) arch_rf[k] = ref_rf[k];
      for (j = m - 3; j < m; j = j + 1)
        if (j >= 0 && q_wr[j % 8]) arch_rf[q_wa[j % 8]] = q_wb[j % 8];
    end
  endtask

  /* constrained-random instruction; hazard_free: sources never equal the dest of the previous 2 issues */
  task gen_instr;
    input hazard_free;
    reg ok; reg [19:0] t;
    begin
      ok = 1'b0;
      while (!ok) begin
        t  = rand32(1'b0);
        ok = 1'b1;
        if (hazard_free) begin
          if (t[11:8] == q_wa[(m + 7) % 8] || t[11:8] == q_wa[(m + 6) % 8]) ok = 1'b0;
          if (t[16] && (t[7:4] == q_wa[(m + 7) % 8] || t[7:4] == q_wa[(m + 6) % 8])) ok = 1'b0;
        end
      end
      g_ins = t;
    end
  endtask

  /* ------------------------------------------------------------ test sequence */
  integer i, s, o, a_i, b_i, n, rr, rlen;

  initial begin
    if (!$value$plusargs("SEED=%d", seed)) seed = 1;
    if (!$value$plusargs("NRAND=%d", nrand)) nrand = 100000;
    rng = seed * 32'h9E3779B1 + 32'h1;
    if (rng == 32'h0) rng = 32'h1;
    $display("TB seed=%0d nrand=%0d (xorshift32 stimulus)", seed, nrand);
    m = 0; rst = 1'b1; instruction = 20'd0;
    for (i = 0; i < 8; i = i + 1) begin q_out[i] = 10'd0; q_wb[i] = 8'd0; q_wr[i] = 1'b0; q_wa[i] = 4'd0; cnt_op[i] = 0; end
    for (i = 0; i < 16; i = i + 1) begin ref_rf[i] = 8'd0; arch_rf[i] = 8'd0; n_wr_to[i] = 0; end

    /* ---- phase 1: reset */
    repeat (3) cycle(20'h0, 1'b1, 1'b0);

    /* ---- phase 2: directed init: r1..r7 = 1..7, r8..r15 = corner values (all sources r0 = 0) */
    for (i = 1; i <= 7; i = i + 1) cycle(mk(2'b00, 1'b0, 1'b0, i[3:0], 4'd0, i[7:0]), 1'b0, 1'b0);
    for (i = 0; i < 8; i = i + 1)  cycle(mk(2'b00, 1'b0, 1'b0, 4'd8 + i[3:0], 4'd0, corner(i[2:0])), 1'b0, 1'b0);
    repeat (3) cycle(mk(2'b11, 1'b0, 1'b0, 4'd0, 4'd0, 8'd0), 1'b0, 1'b0);   /* fillers: write 0 to r0 */

    /* ---- phase 3: corner sweep, every cycle a new instruction, dest r0, sources r1..r15 (no hazards) */
    sync_arch;
    for (s = 0; s < 3; s = s + 1)
      for (o = 0; o < 2; o = o + 1)
        for (a_i = 1; a_i < 16; a_i = a_i + 1)
          for (b_i = 0; b_i < 23; b_i = b_i + 1)
            if (b_i < 15) cycle(mk(s[1:0], o[0], 1'b1, 4'd0, a_i[3:0], {b_i[3:0] + 4'd1, 4'h0}), 1'b0, 1'b1);
            else          cycle(mk(s[1:0], o[0], 1'b0, 4'd0, a_i[3:0], corner(b_i - 15)), 1'b0, 1'b1);
    /* res_sel = 11 writes zero */
    for (i = 1; i <= 7; i = i + 1) cycle(mk(2'b11, i[0], i[1], i[3:0], 4'd8 + i[3:0], 8'h00), 1'b0, 1'b1);
    repeat (4) cycle(mk(2'b11, 1'b0, 1'b0, 4'd0, 4'd0, 8'd0), 1'b0, 1'b1);

    /* ---- phase 4: documented hazard window (no forwarding, D-03):
          dependent instruction at distance 1 and 2 reads the OLD value, at distance 3 the NEW one */
    cycle(mk(2'b11, 1'b0, 1'b0, 4'd10, 4'd0, 8'd0), 1'b0, 1'b0);              /* r10 = 0            */
    repeat (3) cycle(mk(2'b11, 1'b0, 1'b0, 4'd0, 4'd0, 8'd0), 1'b0, 1'b0);
    cycle(mk(2'b00, 1'b0, 1'b0, 4'd10, 4'd10, 8'h11), 1'b0, 1'b0);            /* h0: r10 = r10+0x11 */
    cycle(mk(2'b00, 1'b0, 1'b0, 4'd11, 4'd10, 8'h22), 1'b0, 1'b0);            /* h1: dist 1 -> 0x22 */
    cycle(mk(2'b00, 1'b0, 1'b0, 4'd12, 4'd10, 8'h33), 1'b0, 1'b0);            /* h2: dist 2 -> 0x33 */
    cycle(mk(2'b00, 1'b0, 1'b0, 4'd13, 4'd10, 8'h44), 1'b0, 1'b0);            /* h3: dist 3 -> 0x55 */
    repeat (5) cycle(mk(2'b11, 1'b0, 1'b0, 4'd0, 4'd0, 8'd0), 1'b0, 1'b0);
    if (dut.rb1.RB[10] !== 8'h11 || dut.rb1.RB[11] !== 8'h22 ||
        dut.rb1.RB[12] !== 8'h33 || dut.rb1.RB[13] !== 8'h55) begin
      haz_dir_err = haz_dir_err + 1;
      $display("[ERROR hazard-window] r10=%0h r11=%0h r12=%0h r13=%0h (expected 11 22 33 55)",
               dut.rb1.RB[10], dut.rb1.RB[11], dut.rb1.RB[12], dut.rb1.RB[13]);
    end

    /* ---- phase 5: random, hazard-free, back-to-back, cross-checked against the ISA model */
    sync_arch;
    for (n = 0; n < nrand; n = n + 1) begin
      gen_instr(1'b1);
      cycle(g_ins, 1'b0, 1'b1);
    end

    /* ---- phase 6: random with hazards allowed + reset injected into the running pipeline */
    n = 0;
    while (n < nrand) begin
      gen_instr(1'b0);
      if ((rand32(1'b0) & 32'h1FF) == 0) begin           /* ~1 reset per 512 instructions */
        rlen = 1 + ((rand32(1'b0) & 32'h7FFFFFFF) % 3);
        n_resets = n_resets + 1;
        for (rr = 0; rr < rlen; rr = rr + 1) begin cycle(g_ins, 1'b1, 1'b0); gen_instr(1'b0); end
      end
      cycle(g_ins, 1'b0, 1'b0);
      n = n + 1;
    end

    /* ---- drain: a few more cycles so the last instructions are checked end to end */
    repeat (6) begin gen_instr(1'b1); cycle(g_ins, 1'b0, 1'b0); end

    /* ---- summary */
    $display("------------------------------------------------------------------");
    $display("instructions issued (1 per clock) = %0d   reset cycles = %0d (%0d reset events in phase 6)", n_issued, n_rst_cycles, n_resets);
    $display("EX-result (out) checks   = %0d   errors = %0d", out_chk, out_err);
    $display("write-back checks        = %0d   errors = %0d", wb_chk, wb_err);
    $display("register-file checks     = %0d   errors = %0d", rf_chk, rf_err);
    $display("ISA-model cross-checks   = %0d   mismatches = %0d", isa_chk, isa_err);
    $display("known hazard window test errors = %0d", haz_dir_err);
    $display("RAW exercised: distance1=%0d distance2=%0d distance3=%0d", n_raw1, n_raw2, n_raw3);
    $display("instr mix {res_sel,op}: add=%0d sub=%0d and=%0d or=%0d shr=%0d shl=%0d zero=%0d",
             cnt_op[0], cnt_op[1], cnt_op[2], cnt_op[3], cnt_op[4], cnt_op[5], cnt_op[6] + cnt_op[7]);
    $display("non-zero operands: operand1=%0d operand2=%0d  (of %0d issued, non-reset)", n_a_nz, n_b_nz, n_issued - n_rst_cycles);
    $display("------------------------------------------------------------------");
    if (out_err + wb_err + rf_err + isa_err + haz_dir_err == 0 && out_chk > 0 && wb_chk > 0 && isa_chk > 0)
      $display("TB_TOP_PASSED");
    else
      $display("TB_TOP_FAILED");
    $finish;
  end
endmodule
