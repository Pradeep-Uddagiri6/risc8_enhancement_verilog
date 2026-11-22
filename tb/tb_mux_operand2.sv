/* tb_mux_operand2
 * Stimulus : EXHAUSTIVE - all 2^17 {Op2_Sel, Imm_Data, R_data2} combinations, one per clock.
 * Timing   : inputs change on negedge clk, outputs are sampled on the following posedge clk (no #0, no races).
 * Model    : spec "Op2_Sel = 0 selects the immediate, Op2_Sel = 1 selects register data 2", written in
 *            AND-OR form (mask select), independent of the RTL case statement.
 * Plusarg  : +NVEC=<n> runs only the first n vectors (PARTIAL_RUN_OK, never TEST_PASSED).
 */
module tb_mux_operand2;
  localparam TOTAL = 131072;

  reg        clk;
  reg        op2_sel;
  reg  [7:0] imm_data, r_data2;
  wire [7:0] operand2;

  dut_mux_operand2 dut (
    .Imm_Data (imm_data),
    .R_data2  (r_data2),
    .Op2_Sel  (op2_sel),
    .Operand2 (operand2)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  function [7:0] model;
    input       sel;
    input [7:0] imm, reg_data;
    reg   [7:0] m;
    begin
      m     = {8{sel}};                    /* all ones when the register is selected */
      model = (reg_data & m) | (imm & ~m);
    end
  endfunction

  integer n, nvec, checks, errors, n_imm, n_reg;
  reg [7:0] exp_result;

  initial begin
    checks = 0; errors = 0; nvec = TOTAL; n_imm = 0; n_reg = 0;
    if ($value$plusargs("NVEC=%d", nvec)) begin
      if (nvec > TOTAL) nvec = TOTAL;
      if (nvec < 1)     nvec = 1;
    end

    for (n = 0; n < nvec; n = n + 1) begin
      @(negedge clk);
      {op2_sel, imm_data, r_data2} = n[16:0];
      @(posedge clk);
      exp_result = model(op2_sel, imm_data, r_data2);
      checks = checks + 1;
      if (operand2 !== exp_result) begin
        errors = errors + 1;
        if (errors <= 10)
          $display("[MUX ERROR] vec=%0d sel=%0b imm=%0h reg=%0h dut=%0h expected=%0h",
                   n, op2_sel, imm_data, r_data2, operand2, exp_result);
      end
      if (op2_sel) n_reg = n_reg + 1; else n_imm = n_imm + 1;
    end

    $display("----------------------------------------------------------------------");
    $display("operand2 mux: checked %0d of %0d vectors, errors = %0d", checks, TOTAL, errors);
    $display("coverage: immediate selected=%0d register selected=%0d", n_imm, n_reg);
    if (errors == 0 && checks == TOTAL) $display("MUX_OPERAND2_TEST_PASSED");
    else if (errors == 0)               $display("MUX_OPERAND2_PARTIAL_RUN_OK (%0d of %0d vectors, not a full verification)", checks, TOTAL);
    else                                $display("MUX_OPERAND2_TEST_FAILED");
    $display("----------------------------------------------------------------------");
    $finish;
  end
endmodule
