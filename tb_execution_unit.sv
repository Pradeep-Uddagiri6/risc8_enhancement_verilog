
/*test bench execution unit*/
module tb_execution_unit;
/*declare stimulus to dut as reg*/
  reg [7:0] d1,
	    d2;
  reg [1:0] res_sel;
  reg operation;
/*declare output of dut as wire*/ 
  wire [9:0] result;
/*declare expected results variables*/
  reg [9:0] exp_result,
            exp_result_au;
  reg [7:0] exp_result_lu,
            exp_result_su;
/*declare score board counter variables*/
  integer arith_pass_cnt=0,
	  arith_fail_cnt=0,
	  logic_pass_cnt=0,
	  logic_fail_cnt=0,
	  shift_pass_cnt=0,
	  shift_fail_cnt=0;
/* dut execution unit instantiation*/  
dut_execution_unit eu1 (d1,d2,operation,res_sel,result);
/*stimulus generator*/
initial begin
  repeat(100) begin
    {d1,d2,res_sel,operation}=$random();
    #1;
  end
/* print pass/fail counter values*/
  $display("------------------------------------------------");
  $display("%0t ps arith_pass_cnt = %0d",$time,arith_pass_cnt);
  $display("%0t ps arith_fail_cnt = %0d",$time,arith_fail_cnt);
  $display("%0t ps logic_pass_cnt = %0d",$time,logic_pass_cnt);
  $display("%0t ps logic_fail_cnt = %0d",$time,logic_fail_cnt);
  $display("%0t ps shift_pass_cnt = %0d",$time,shift_pass_cnt);
  $display("%0t ps logic_fail_cnt = %0d",$time,logic_fail_cnt);
/*Arithmetic Unit pass/fail condition*/
  if(arith_fail_cnt==0)begin
    $display("%0t ps [Arithmetic Unit Test Pass]",$time);
  end
  else begin
    $display("%0t ps [Arithmetic Unit Test Fail]",$time);
  end
/*Logic Unit pass/fail condition*/
  if(logic_fail_cnt==0)begin
    $display("%0t ps [Logic Unit Test Pass]",$time);
  end
  else begin
    $display("%0t ps [Logic Unit Test Fail]",$time);
  end
/*Shift Unit pass/fail condition*/
  if(shift_fail_cnt==0)begin
    $display("%0t ps [Shift Unit Test Pass]",$time);
  end
  else begin
    $display("%0t ps [Shift Unit Test Fail]",$time);
  end
/*execution unit pass fail condition*/    	  
  if(arith_fail_cnt+logic_fail_cnt+shift_fail_cnt==0)begin
    $display("%0t ps [execution Unit Test Pass]",$time);
  end
  else begin
    $display("%0t ps [execution Unit Test Fail]",$time);
  end
  $display("------------------------------------------------");
  $finish;
end
/*function reference model arithmetic_unit*/
function [9:0] ref_model_au;
  input [7:0] d1,d2;
  input operation;
  begin
    case(operation)
      1'b0: exp_result_au = d1 + d2;
      1'b1: exp_result_au = d1 - d2;
      default: exp_result_au = 0; 
    endcase
    return exp_result_au;
  end
endfunction
/*function reference model logic_unit*/
function [9:0] ref_model_lu;
  input [7:0] d1,d2;
  input operation;
  begin
    case(operation)
      1'b0: exp_result_lu = d1 && d2;
      1'b1: exp_result_lu = d1 || d2;
      default: exp_result_lu = 0; 
    endcase
    return exp_result_lu;
  end
endfunction
/*function reference model shift_unit*/
function [9:0] ref_model_su;
  input [7:0] d1,d2;
  input operation;
  begin
    case(operation)
      1'b0: exp_result_su = d1 >> d2;
      1'b1: exp_result_su = d1 << d2;
      default: exp_result_su = 0; 
    endcase
    return exp_result_su;
  end
endfunction
/*reference model arithmetic unit*/    
  always@(*) begin
    #0;	  
    case(res_sel)
      2'b00: begin /*Arithmetic Unit*/	   
        exp_result = ref_model_au(d1,d2,operation);
	if(exp_result!=result)begin
          arith_fail_cnt = arith_fail_cnt+1;
	  $display("%0t ps [Arithmetic Unit Fail]",$time);
	end
	else begin
	  arith_pass_cnt = arith_pass_cnt+1;
        end  
      end	
      2'b01: begin /*Logic Unit*/	    
        exp_result = ref_model_lu(d1,d2,operation);
	if(exp_result!=result)begin
          logic_fail_cnt = logic_fail_cnt+1;
	  $display("%0t ps [logic Unit Fail]",$time);
	end
	else begin
	  logic_pass_cnt = logic_pass_cnt+1;
        end  
      end	
      2'b11: begin /*Shift Unit*/	    
        exp_result = ref_model_su(d1,d2,operation);
	if(exp_result!=result)begin
          shift_fail_cnt = shift_fail_cnt+1;
	  $display("%0t ps [shift Unit Fail]",$time);
	end
	else begin
	  shift_pass_cnt = shift_pass_cnt+1;
        end  
      end
      default: exp_result =0;
    endcase  
  end
endmodule
          
