/* tb_logic_unit
 * Stimulus : EXHAUSTIVE - all 2^17 {operation, operand1, operand2} combinations, one per clock.
 * Timing   : inputs change on negedge clk, outputs are sampled on the following posedge clk (no #0, no races).
 * Model    : independent of the RTL expression, built from "is the operand non-zero" flags.
 *
 * DECISION D-02 (open): the RTL currently uses the LOGICAL operators && / || (result is only 0 or 1), which
 * is what this bench checks by default. +BITWISE switches the model to bitwise AND/OR, i.e. what an 8-bit
 * datapath normally means: with the current RTL that run must FAIL (bug-first evidence for roadmap item
 * P2-02). The bench also prints on how many vectors the two interpretations differ.
 * Plusarg  : +NVEC=<n> runs only the first n vectors (PARTIAL_RUN_OK, never TEST_PASSED).
 */
module tb_logic_unit;
  localparam TOTAL = 131072;

  reg        clk;
  reg        operation;
  reg  [7:0] operand1, operand2;
  wire [7:0] result;

  dut_logic_unit dut (
    .Operation (operation),
    .Operand1  (operand1),
    .Operand2  (operand2),
    .Result    (result)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  function [7:0] model_logical;            /* operation 0: AND, 1: OR - truth-value semantics */
    input       op;
    input [7:0] a, b;
    reg         ta, tb;
    begin
      ta = (a != 8'd0);
      tb = (b != 8'd0);
      model_logical = {7'd0, (op ? (ta | tb) : (ta & tb))};
    end
  endfunction

  function [7:0] model_bitwise;            /* operation 0: AND, 1: OR - per-bit semantics */
    input       op;
    input [7:0] a, b;
    reg   [7:0] r;
    integer     k;
    begin
      for (k = 0; k < 8; k = k + 1)
        r[k] = op ? (a[k] | b[k]) : (a[k] & b[k]);
      model_bitwise = r;
    end
  endfunction

  integer n, nvec, checks, errors, n_differ, n_and, n_or;
  reg       bitwise;
  reg [7:0] exp_result;

  initial begin
    checks = 0; errors = 0; nvec = TOTAL; n_differ = 0; n_and = 0; n_or = 0;
    bitwise = $test$plusargs("BITWISE");
    if ($value$plusargs("NVEC=%d", nvec)) begin
      if (nvec > TOTAL) nvec = TOTAL;
      if (nvec < 1)     nvec = 1;
    end
    $display("logic model: %0s", bitwise ? "BITWISE (&, |)  [+BITWISE]" : "LOGICAL (&&, ||)  [matches current RTL, D-02 open]");

    for (n = 0; n < nvec; n = n + 1) begin
      @(negedge clk);
      {operation, operand1, operand2} = n[16:0];
      @(posedge clk);
      exp_result = bitwise ? model_bitwise(operation, operand1, operand2)
                           : model_logical(operation, operand1, operand2);
      checks = checks + 1;
      if (result !== exp_result) begin
        errors = errors + 1;
        if (errors <= 10)
          $display("[LOGIC ERROR] vec=%0d op=%0b a=%0h b=%0h dut=%0h expected=%0h",
                   n, operation, operand1, operand2, result, exp_result);
      end
      if (model_logical(operation, operand1, operand2) !== model_bitwise(operation, operand1, operand2)) n_differ = n_differ + 1;
      if (operation) n_or = n_or + 1; else n_and = n_and + 1;
    end

    $display("----------------------------------------------------------------------");
    $display("logic unit: checked %0d of %0d vectors, errors = %0d", checks, TOTAL, errors);
    $display("coverage: and=%0d or=%0d ; D-02 info: logical and bitwise semantics differ on %0d of %0d vectors", n_and, n_or, n_differ, checks);
    if (errors == 0 && checks == TOTAL) $display("LOGIC_UNIT_TEST_PASSED");
    else if (errors == 0)               $display("LOGIC_UNIT_PARTIAL_RUN_OK (%0d of %0d vectors, not a full verification)", checks, TOTAL);
    else                                $display("LOGIC_UNIT_TEST_FAILED");
    $display("----------------------------------------------------------------------");
    $finish;
  end
endmodule
