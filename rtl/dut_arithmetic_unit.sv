// Arithmetic Unit_RISC_Processor.

module dut_arithmetic_unit(operation,operand1,operand2,result);
//input ports declaration
  input      operation;
  input [7:0] operand1;
  input [7:0] operand2;

//output ports declaration
  output reg [9:0] result;

//procedural block for doing the arithmetic operation
always@(operand1,operand2,operation)
  if(operation==1'b0) begin
    result=operand1+operand2;
  end
  else begin
    result=operand1-operand2;
  end
endmodule

