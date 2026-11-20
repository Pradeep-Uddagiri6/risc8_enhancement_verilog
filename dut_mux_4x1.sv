/*---dut mux41---*/
module dut_mux_4x1(
  input [1:0] sel,
  input [9:0] in0,
  input [7:0] in1,
	      in2,
	      in3,
  output reg[9:0] out
);
  always@(*) begin
    case({sel})
      2'd0:out=in0;
      2'd1:out=in1;
      2'd2:out=in2;
      2'd3:out=in3;
    endcase
  end
endmodule
