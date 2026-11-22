/* tb_arithmetic_unit
 * Stimulus : EXHAUSTIVE - all 2^17 {operation, operand1, operand2} combinations, one per clock.
 * Timing   : inputs change on negedge clk, outputs are sampled on the following posedge clk. The DUT is
 *            combinational, so nothing can race: no #0, no event-triggered checker, all vectors are checked.
 * Model    : spec "result = operand1 +/- operand2 as a 10-bit value", written independently of the RTL
 *            expression (subtraction via the two's-complement identity a + ~b + 1).
 * Plusarg  : +NVEC=<n> runs only the first n vectors (short waveform runs); such a run is reported as
 *            PARTIAL_RUN_OK and never as TEST_PASSED.
 */
module tb_arithmetic_unit;
  localparam TOTAL = 131072;

  reg        clk;
  reg        operation;
  reg  [7:0] operand1, operand2;
  wire [9:0] result;

  dut_arithmetic_unit dut (
    .operation (operation),
    .operand1  (operand1),
    .operand2  (operand2),
    .result    (result)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  function [9:0] model;
    input       op;
    input [7:0] a, b;
    reg   [9:0] a10, b10, nb;
    begin
      a10 = {2'b00, a};
      b10 = {2'b00, b};
      if (!op) begin
        model = a10 + b10;                 /* max 0x1FE, fits in 10 bits */
      end else begin
        nb    = ~b10;
        model = a10 + nb + 10'd1;          /* a - b modulo 2^10 */
      end
    end
  endfunction

  integer n, nvec, checks, errors;
  integer n_add, n_sub, n_carry, n_borrow, n_zero;
  reg [9:0] exp_result;

  initial begin
    checks = 0; errors = 0; nvec = TOTAL;
    n_add = 0; n_sub = 0; n_carry = 0; n_borrow = 0; n_zero = 0;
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
          $display("[ARITH ERROR] vec=%0d op=%0b a=%0h b=%0h dut=%0h expected=%0h",
                   n, operation, operand1, operand2, result, exp_result);
      end
      /* informational coverage */
      if (!operation) begin n_add = n_add + 1; if ({1'b0, operand1} + {1'b0, operand2} > 9'd255) n_carry = n_carry + 1; end
      else            begin n_sub = n_sub + 1; if (operand1 < operand2) n_borrow = n_borrow + 1; end
      if (exp_result == 10'd0) n_zero = n_zero + 1;
    end

    $display("----------------------------------------------------------------------");
    $display("arithmetic unit: checked %0d of %0d vectors, errors = %0d", checks, TOTAL, errors);
    $display("coverage: add=%0d (carry-out=%0d) sub=%0d (borrow=%0d) zero-result=%0d", n_add, n_carry, n_sub, n_borrow, n_zero);
    if (errors == 0 && checks == TOTAL) $display("ARITHMETIC_UNIT_TEST_PASSED");
    else if (errors == 0)               $display("ARITHMETIC_UNIT_PARTIAL_RUN_OK (%0d of %0d vectors, not a full verification)", checks, TOTAL);
    else                                $display("ARITHMETIC_UNIT_TEST_FAILED");
    $display("----------------------------------------------------------------------");
    $finish;
  end
endmodule
