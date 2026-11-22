/* tb_20bit_instruction_decoder
 * Stimulus : EXHAUSTIVE - all 2^20 instruction words, one per clock.
 * Timing   : the instruction changes on negedge clk, outputs are sampled on the following posedge clk
 *            (combinational DUT: no #0, no races, every vector is checked).
 * Model    : field extraction by shift-and-mask from the documented format (independent of the RTL slices):
 *              [19:18] Res_sel  [17] operation  [16] Op2_sel  [15:12] W_addr
 *              [11:8] R_addr1   [7:4] R_addr2   [7:0] Imm_Data      W_reg = 1 for every instruction (D-01)
 * Plusarg  : +NVEC=<n> runs only the first n instructions (PARTIAL_RUN_OK, never TEST_PASSED).
 */
module tb_20bit_instruction_decoder;
  localparam TOTAL = 1048576;

  reg         clk;
  reg  [19:0] instruction;
  wire        w_reg, op2_sel, operation;
  wire [3:0]  w_addr, r_addr1, r_addr2;
  wire [7:0]  imm_data;
  wire [1:0]  res_sel;

  dut_20bit_instruction_decoder dut (
    .Instruction (instruction),
    .W_reg       (w_reg),
    .Op2_sel     (op2_sel),
    .operation   (operation),
    .W_addr      (w_addr),
    .R_addr1     (r_addr1),
    .R_addr2     (r_addr2),
    .Imm_Data    (imm_data),
    .Res_sel     (res_sel)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  function [19:0] field;                   /* (ins >> lo) & (2^width - 1) */
    input [19:0] ins;
    input integer lo, width;
    reg   [19:0] shifted, mask;
    begin
      shifted = ins >> lo;
      mask    = (20'd1 << width) - 20'd1;
      field   = shifted & mask;
    end
  endfunction

  integer n, nvec, checks, errors;
  integer e_wreg, e_op2, e_oper, e_waddr, e_ra1, e_ra2, e_imm, e_res;
  reg       x_wreg, x_op2, x_oper;
  reg [3:0] x_waddr, x_ra1, x_ra2;
  reg [7:0] x_imm;
  reg [1:0] x_res;
  reg       bad;

  initial begin
    checks = 0; errors = 0; nvec = TOTAL;
    e_wreg = 0; e_op2 = 0; e_oper = 0; e_waddr = 0; e_ra1 = 0; e_ra2 = 0; e_imm = 0; e_res = 0;
    if ($value$plusargs("NVEC=%d", nvec)) begin
      if (nvec > TOTAL) nvec = TOTAL;
      if (nvec < 1)     nvec = 1;
    end

    for (n = 0; n < nvec; n = n + 1) begin
      @(negedge clk);
      instruction = n[19:0];
      @(posedge clk);
      x_wreg  = 1'b1;
      x_op2   = field(instruction, 16, 1);
      x_oper  = field(instruction, 17, 1);
      x_waddr = field(instruction, 12, 4);
      x_ra1   = field(instruction,  8, 4);
      x_ra2   = field(instruction,  4, 4);
      x_imm   = field(instruction,  0, 8);
      x_res   = field(instruction, 18, 2);
      checks  = checks + 1;
      bad = 1'b0;
      if (w_reg    !== x_wreg ) begin e_wreg  = e_wreg  + 1; bad = 1'b1; end
      if (op2_sel  !== x_op2  ) begin e_op2   = e_op2   + 1; bad = 1'b1; end
      if (operation!== x_oper ) begin e_oper  = e_oper  + 1; bad = 1'b1; end
      if (w_addr   !== x_waddr) begin e_waddr = e_waddr + 1; bad = 1'b1; end
      if (r_addr1  !== x_ra1  ) begin e_ra1   = e_ra1   + 1; bad = 1'b1; end
      if (r_addr2  !== x_ra2  ) begin e_ra2   = e_ra2   + 1; bad = 1'b1; end
      if (imm_data !== x_imm  ) begin e_imm   = e_imm   + 1; bad = 1'b1; end
      if (res_sel  !== x_res  ) begin e_res   = e_res   + 1; bad = 1'b1; end
      if (bad) begin
        errors = errors + 1;
        if (errors <= 10)
          $display("[DECODER ERROR] ins=%05h  dut: w_reg=%b op2=%b oper=%b waddr=%h ra1=%h ra2=%h imm=%h res=%b | expected: %b %b %b %h %h %h %h %b",
                   instruction, w_reg, op2_sel, operation, w_addr, r_addr1, r_addr2, imm_data, res_sel,
                   x_wreg, x_op2, x_oper, x_waddr, x_ra1, x_ra2, x_imm, x_res);
      end
    end

    $display("----------------------------------------------------------------------");
    $display("decoder: checked %0d of %0d instructions, failing instructions = %0d", checks, TOTAL, errors);
    $display("per-field errors: w_reg=%0d op2_sel=%0d operation=%0d w_addr=%0d r_addr1=%0d r_addr2=%0d imm=%0d res_sel=%0d",
             e_wreg, e_op2, e_oper, e_waddr, e_ra1, e_ra2, e_imm, e_res);
    if (errors == 0 && checks == TOTAL) $display("INSTRUCTION_DECODER_TEST_PASSED");
    else if (errors == 0)               $display("INSTRUCTION_DECODER_PARTIAL_RUN_OK (%0d of %0d instructions, not a full verification)", checks, TOTAL);
    else                                $display("INSTRUCTION_DECODER_TEST_FAILED");
    $display("----------------------------------------------------------------------");
    $finish;
  end
endmodule
