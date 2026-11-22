/*tb register bank (clocked: sync write, sync reset, comb read)*/
module tb_register_bank;
  reg clk, rst, write_reg;
  reg [3:0] waddr, raddr1, raddr2;
  reg [7:0] wdata;
  wire [7:0] rdata1, rdata2;

  reg [7:0] exp_mem [0:15];
  integer i, j, k;
  integer checks = 0, errs = 0;

  dut_register_bank dut (
    .clk(clk), .rst(rst), .write_reg(write_reg),
    .waddr(waddr), .raddr1(raddr1), .raddr2(raddr2),
    .wdata(wdata), .rdata1(rdata1), .rdata2(rdata2)
  );

  initial clk = 1'b0;
  always #5 clk = ~clk;

  /* compare both read ports against the reference memory */
  task check_ports;
    input [3:0] a1, a2;
    input [255:0] tag;
    begin
      raddr1 = a1; raddr2 = a2;
      #1;
      checks = checks + 2;
      if (rdata1 !== exp_mem[a1]) begin
        errs = errs + 1;
        if (errs < 20) $display("%0t [%0s] port1 addr=%0d dut=%0h exp=%0h", $time, tag, a1, rdata1, exp_mem[a1]);
      end
      if (rdata2 !== exp_mem[a2]) begin
        errs = errs + 1;
        if (errs < 20) $display("%0t [%0s] port2 addr=%0d dut=%0h exp=%0h", $time, tag, a2, rdata2, exp_mem[a2]);
      end
    end
  endtask

  task check_all;
    input [255:0] tag;
    begin
      for (j = 0; j < 16; j = j + 1) check_ports(j[3:0], 4'd15 - j[3:0], tag);
    end
  endtask

  initial begin
    rst = 1'b1; write_reg = 1'b0; waddr = 0; raddr1 = 0; raddr2 = 0; wdata = 8'hxx;
    for (k = 0; k < 16; k = k + 1) exp_mem[k] = 8'd0;

    /* 1. reset clears everything (also a write attempted during reset is ignored) */
    @(negedge clk); write_reg = 1'b1; waddr = 4'd3; wdata = 8'hA5;
    @(negedge clk);
    check_all("reset");
    @(negedge clk); rst = 1'b0; write_reg = 1'b0;

    /* 2. exhaustive {waddr,wdata} write sweep with read-before-write / read-after-write checks */
    for (i = 0; i < 4096; i = i + 1) begin
      @(negedge clk);
      {waddr, wdata} = i[11:0];
      write_reg = 1'b1;
      check_ports(waddr, ~waddr, "read-before-write");  // old value still visible before the edge
      @(posedge clk); #1;
      exp_mem[waddr] = wdata;
      check_ports(waddr, ~waddr, "read-after-write");   // new value visible after the edge
      if (i % 64 == 0) check_all("full-sweep");
    end

    /* 3. write_reg = 0 must not change anything */
    @(negedge clk); write_reg = 1'b0;
    for (i = 0; i < 64; i = i + 1) begin
      @(negedge clk); waddr = i[3:0]; wdata = ~exp_mem[i[3:0]];
      @(posedge clk); #1;
    end
    check_all("no-write");

    /* 4. mid-stream reset (with write_reg asserted) clears all registers */
    @(negedge clk); rst = 1'b1; write_reg = 1'b1; waddr = 4'd9; wdata = 8'h5A;
    for (k = 0; k < 16; k = k + 1) exp_mem[k] = 8'd0;
    @(posedge clk); #1;
    check_all("mid-reset");
    @(negedge clk); rst = 1'b0; write_reg = 1'b0;

    /* 5. same address on both read ports, R0 and R15 boundaries */
    @(negedge clk); write_reg = 1'b1; waddr = 4'd0;  wdata = 8'h11;
    @(negedge clk); waddr = 4'd15; wdata = 8'hEE; exp_mem[0] = 8'h11;
    @(negedge clk); write_reg = 1'b0; exp_mem[15] = 8'hEE;
    check_ports(4'd0, 4'd0, "r0-r0");
    check_ports(4'd15, 4'd15, "r15-r15");
    check_ports(4'd0, 4'd15, "r0-r15");

    $display("-----------------------------------------");
    $display("checks = %0d  errors = %0d", checks, errs);
    if (errs == 0 && checks > 0) $display("REGISTER_BANK_TEST_PASSED");
    else                         $display("REGISTER_BANK_TEST_FAILED");
    $display("-----------------------------------------");
    $finish;
  end
endmodule
