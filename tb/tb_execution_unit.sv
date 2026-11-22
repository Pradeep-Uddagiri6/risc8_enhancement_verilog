/* tb_execution_unit  (arithmetic + logic + shift + 4:1 result mux, integrated)
 * Stimulus : EXHAUSTIVE - all 2^19 {res_sel, operation, d1, d2} combinations, one per clock.
 * Timing   : inputs change on negedge clk, outputs are sampled on the following posedge clk (no #0, no races).
 * Model    : spec, written independently of the RTL:
 *              res_sel 0 : d1 +/- d2 as a 10-bit value (operation 0 add, 1 subtract)
 *              res_sel 1 : logic  (operation 0 AND, 1 OR), zero-extended to 10 bits     [D-02: see tb_logic_unit]
 *              res_sel 2 : d2 shifted by d1[2:0], logical, operation 0 right / 1 left, zero-extended
 *              res_sel 3 : 0
 * Plusargs : +BITWISE   logic model = bitwise AND/OR instead of the current logical && / ||  (D-02, expected to FAIL today)
 *            +NVEC=<n>  first n vectors only (PARTIAL_RUN_OK, never TEST_PASSED)
 */
module tb_execution_unit;
  localparam TOTAL = 524288;

  reg        clk;
  reg  [7:0] d1, d2;
  reg        operation;
  reg  [1:0] res_sel;
  wire [9:0] result;

  dut_execution_unit dut (
    .d1        (d1),
    .d2        (d2),
    .operation (operation),
    .res_sel   (res_sel),
    .result    (result)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  function [9:0] m_arith;
    input       op;
    input [7:0] a, b;
    reg   [9:0] nb;
    begin
      if (!op) m_arith = {2'b00, a} + {2'b00, b};
      else begin
        nb      = ~{2'b00, b};
        m_arith = {2'b00, a} + nb + 10'd1;
      end
    end
  endfunction

  function [7:0] m_logic;
    input       op;
    input       bitwise;
    input [7:0] a, b;
    reg         ta, tb;
    reg   [7:0] r;
    integer     k;
    begin
      if (bitwise) begin
        for (k = 0; k < 8; k = k + 1) r[k] = op ? (a[k] | b[k]) : (a[k] & b[k]);
        m_logic = r;
      end else begin
        ta = (a != 8'd0);
        tb = (b != 8'd0);
        m_logic = {7'd0, (op ? (ta | tb) : (ta & tb))};
      end
    end
  endfunction

  function [7:0] m_shift;
    input       op;
    input [7:0] amount_src, value;
    reg   [7:0] r;
    integer     k, amount;
    begin
      r      = value;
      amount = amount_src[2:0];
      for (k = 0; k < amount; k = k + 1)
        r = op ? {r[6:0], 1'b0} : {1'b0, r[7:1]};
      m_shift = r;
    end
  endfunction

  function [9:0] model;
    input [1:0] sel;
    input       op;
    input       bitwise;
    input [7:0] a, b;
    begin
      case (sel)
        2'd0:    model = m_arith(op, a, b);
        2'd1:    model = {2'b00, m_logic(op, bitwise, a, b)};
        2'd2:    model = {2'b00, m_shift(op, a, b)};
        default: model = 10'd0;
      endcase
    end
  endfunction

  integer n, nvec, checks, errors, i;
  integer mix [0:7];
  reg       bitwise;
  reg [9:0] exp_result;

  initial begin
    checks = 0; errors = 0; nvec = TOTAL;
    for (i = 0; i < 8; i = i + 1) mix[i] = 0;
    bitwise = $test$plusargs("BITWISE");
    if ($value$plusargs("NVEC=%d", nvec)) begin
      if (nvec > TOTAL) nvec = TOTAL;
      if (nvec < 1)     nvec = 1;
    end
    $display("logic model: %0s", bitwise ? "BITWISE (&, |)  [+BITWISE]" : "LOGICAL (&&, ||)  [matches current RTL, D-02 open]");

    for (n = 0; n < nvec; n = n + 1) begin
      @(negedge clk);
      {res_sel, operation, d1, d2} = n[18:0];
      @(posedge clk);
      exp_result = model(res_sel, operation, bitwise, d1, d2);
      checks = checks + 1;
      if (result !== exp_result) begin
        errors = errors + 1;
        if (errors <= 10)
          $display("[EXEC ERROR] vec=%0d res_sel=%0d op=%0b d1=%0h d2=%0h dut=%0h expected=%0h",
                   n, res_sel, operation, d1, d2, result, exp_result);
      end
      mix[{res_sel, operation}] = mix[{res_sel, operation}] + 1;
    end

    $display("----------------------------------------------------------------------");
    $display("execution unit: checked %0d of %0d vectors, errors = %0d", checks, TOTAL, errors);
    $display("coverage {res_sel,op}: add=%0d sub=%0d and=%0d or=%0d shr=%0d shl=%0d zero=%0d",
             mix[0], mix[1], mix[2], mix[3], mix[4], mix[5], mix[6] + mix[7]);
    if (errors == 0 && checks == TOTAL) $display("EXECUTION_UNIT_TEST_PASSED");
    else if (errors == 0)               $display("EXECUTION_UNIT_PARTIAL_RUN_OK (%0d of %0d vectors, not a full verification)", checks, TOTAL);
    else                                $display("EXECUTION_UNIT_TEST_FAILED");
    $display("----------------------------------------------------------------------");
    $finish;
  end
endmodule
