/*----dut shift unit---*/
module dut_shift_unit  (
  input Operation,

  input [7:0] Operand1,
   	      Operand2,

  output reg [7:0] Result
);

/*Logical right and left shift of Operand2 by Operand1[2:0] (semantics: see D-05)*/
always@(*)begin
  if(Operation==1'b0) begin
    Result=Operand2>>Operand1[2:0];
  end
  else begin
    Result=Operand2<<Operand1[2:0];
  end
end
endmodule
