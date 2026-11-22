/*--dut register_bank---*/
/* 16 x 8-bit register file.
   - synchronous, active-high reset clears all registers (reset has priority over write)
   - synchronous write on posedge clk when write_reg=1
   - two combinational read ports (read-before-write: a same-cycle write is visible after the edge) */
module dut_register_bank(
  input       clk,
              rst,
              write_reg,

  input [3:0] waddr,
              raddr1,
              raddr2,

  input [7:0] wdata,

  output [7:0] rdata1,
               rdata2
 );

 /*register bank declaration*/
  reg [7:0] RB [0:15];

  integer i;

  always@(posedge clk) begin
    if(rst) begin
      for(i=0;i<16;i=i+1) begin
        RB[i] <= 8'd0;
      end
    end
    else if(write_reg) begin
      RB[waddr] <= wdata;
    end
  end

  assign rdata1 = RB[raddr1];
  assign rdata2 = RB[raddr2];
endmodule
