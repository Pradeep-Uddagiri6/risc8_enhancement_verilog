/*----execution _Unit----*/
module dut_execution_unit(
/*port declartion & directions inside parenthesis*/ 
/*----inputs----*/  
  input [7:0]  d1,
	       d2,
  input operation,
  input [1:0] res_sel,
/*-----outputs------*/ 
  output  [9:0] result
);

/*nets declaration for internal module connections*/ 
  wire [9:0] Result_AU,
	     Result_mux;
  wire [7:0] Result_LU,
	     Result_SU;
  
 /*dut individual units/blocks instantiation*/
 /*---Arithmetic Unit---*/
 dut_arithmetic_unit au1 (
   operation,
   d1,
   d2,
   Result_AU
 );
/*---logic unit---*/  
dut_logic_unit lu1 (
  operation,
  d1,
  d2,
  Result_LU
);
/*---shift unit---*/  
dut_shift_unit su1 (
  operation,
  d1,
  d2,
  Result_SU
);
/*---mux 4x1---*/
dut_mux_4x1 m2 (
  res_sel,
  Result_AU,
  Result_LU,
  Result_SU,
  8'd0,
  Result_mux
);
  assign result=Result_mux;
endmodule


          
  
  
  
  


