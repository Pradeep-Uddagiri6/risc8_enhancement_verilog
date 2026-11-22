/* tb_shift_unit
 * Stimulus : EXHAUSTIVE - all 2^17 {operation, operand1, operand2} combinations, one per clock.
 *            (operand1 is driven over all 256 values although only operand1[2:0] is the shift amount,
 *            so "amount bits above [2:0] are ignored" is verified too.)
 * Timing   : inputs change on negedge clk, outputs are sampled on the following posedge clk (no #0, no races).
 * Model    : independent of the RTL expression: shifts operand2 ONE BIT AT A TIME, operand1[2:0] times,
 *            logical (zero fill), 8-bit result.  operation 0 = shift right, 1 = shift left.   (decision D-05)
 * Plusarg  : +NVEC=<n> runs only the first n vectors (PARTIAL_RUN_OK, never TEST_PASSED).
 */
module tb_shift_unit;
  localparam TOTAL = 131072;

  reg        clk;
  reg        operation;
  reg  [7:0] operand1, operand2;
  wire [7:0] result;

  dut_shift_unit dut (
    .Operation (operation),
    .Operand1  (operand1),
    .Operand2  (operand2),
    .Result    (result)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  function [7:0] model;
    input       op;
    input [7:0] amount_src, value;
    reg   [7:0] r;
    integer     k, amount;
    begin
      r      = value;
      amount = amount_src[2:0];
      for (k = 0; k < amount; k = k + 1)
        r = op ? {r[6:0], 1'b0} : {1'b0, r[7:1]};
      model = r;
    end
  endfunction

  integer n, nvec, checks, errors, i;
  integer hits_r [0:7];
  integer hits_l [0:7];
  reg [7:0] exp_result;

  initial begin
    checks = 0; errors = 0; nvec = TOTAL;
    for (i = 0; i < 8; i = i + 1) begin hits_r[i] = 0; hits_l[i] = 0; end
    if ($value$plusargs("NVEC=%d", nvec)) begin
      if (nvec > TOTAL) nvec = TOTAL;
      if (nvec < 1)     nvec = 1;
    end

    for (n = 0; n < nvec; n = n + 1) begin
      @(negedge clk);
      {operation, operand1, operand2} = n[16:0];
      @(posedge clk);
      exp_result = model(operation, operand1, operand2);
      checks = checks + 1;
      if (result !== exp_result) begin
        errors = errors + 1;
        if (errors <= 10)
          $display("[SHIFT ERROR] vec=%0d op=%0b amount_src=%0h value=%0h dut=%0h expected=%0h",
                   n, operation, operand1, operand2, result, exp_result);
      end
      if (operation) hits_l[operand1[2:0]] = hits_l[operand1[2:0]] + 1;
      else           hits_r[operand1[2:0]] = hits_r[operand1[2:0]] + 1;
    end

    $display("----------------------------------------------------------------------");
    $display("shift unit: checked %0d of %0d vectors, errors = %0d", checks, TOTAL, errors);
    $display("coverage (vectors per amount 0..7): right = %0d %0d %0d %0d %0d %0d %0d %0d   left = %0d %0d %0d %0d %0d %0d %0d %0d",
             hits_r[0], hits_r[1], hits_r[2], hits_r[3], hits_r[4], hits_r[5], hits_r[6], hits_r[7],
             hits_l[0], hits_l[1], hits_l[2], hits_l[3], hits_l[4], hits_l[5], hits_l[6], hits_l[7]);
    if (errors == 0 && checks == TOTAL) $display("SHIFT_UNIT_TEST_PASSED");
    else if (errors == 0)               $display("SHIFT_UNIT_PARTIAL_RUN_OK (%0d of %0d vectors, not a full verification)", checks, TOTAL);
    else                                $display("SHIFT_UNIT_TEST_FAILED");
    $display("----------------------------------------------------------------------");
    $finish;
  end
endmodule
