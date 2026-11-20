/* dut_logic_unit_risc_processor*/
module dut_logic_unit(
  input Operation,
  
  input [7:0] Operand1,
              Operand2,
  
  output reg [7:0] Result
);

/*------logical AND and OR operations----*/
always@(Operand2,Operand1,Operation)begin
  if(Operation==1'b0) begin
    Result=Operand1&&Operand2;
  end
  else begin 
    Result=Operand1||Operand2;
  end
end  
endmodule


