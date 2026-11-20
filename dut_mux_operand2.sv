//dut operand2 selection mux
module dut_mux_operand2(
  input [7:0] Imm_Data,
              R_data2,

  input Op2_Sel,

  output reg [7:0] Operand2
); 
  always@(*)
    case(Op2_Sel)
      1'b0:Operand2=Imm_Data;
      1'b1:Operand2=R_data2;
    endcase
endmodule
