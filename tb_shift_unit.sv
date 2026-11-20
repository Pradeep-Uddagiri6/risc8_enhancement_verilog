
/*test bench shift unit*/
module tb_shift_unit;
/*declare input to stimulus as reg*/  
  reg Operation;
  
  reg[7:0] Operand1,
	   Operand2;
/*declare dut output as net type*/	   
  wire[7:0] Result;
/*for loop iterator variable*/
  integer i,
	  j;
/*score board counter variables*/
  integer shift_right_pass_cnt = 0,
	  shift_right_fail_cnt = 0,
	  shift_left_pass_cnt  = 0,
	  shift_left_fail_cnt  = 0,
	  gen_txn_cnt     =0,
	  checked_txn_cnt =0;
/*temporary variables*/
  reg [7:0] exp_result;
 
/*------------dut shift_unit instantiation---------------*/
  dut_shift_unit su1 (Operation,Operand1,Operand2,Result);
  
  initial begin
    Operation = 1'b1;
    for(i=0;i<65535;i++) begin
      {Operand2,Operand1}=i[15:0];
      gen_txn_cnt = gen_txn_cnt+1;
      if(Operation==0) begin
	exp_result = Operand2 >> Operand1[2:0];
      end
      else begin
	exp_result = Operand2 << Operand1[2:0];
      end
      for(j=0;j<2;j++)begin
        if (Operation==0) begin
          #0;
	  if(exp_result==Result) begin
	    checked_txn_cnt      = checked_txn_cnt+1;
	    shift_right_pass_cnt = shift_right_pass_cnt+1;
	  end
	  else begin
	    #0;
	    checked_txn_cnt      = checked_txn_cnt+1;
	    shift_right_fail_cnt = shift_right_fail_cnt+1;
	    $display("-------------------------");
	    $display("%0t pa [Right_Shift Error]",$time );
	    $display(
	       "%0t ps Operation  = %0b
	               Operand1   = %0b
	               Operand2   = %0b
		       result     = %0b
		       exp_result = %0b",
		$time,
		Operation,
		Operand1,
		Operand2,
		Result,
		exp_result
            );
	  end
        end
	else begin
          #0;
	  if(exp_result==Result) begin
	    checked_txn_cnt     = checked_txn_cnt+1;
            shift_left_pass_cnt = shift_left_pass_cnt+1;
	  end
	  else begin
            #0;		  
	    checked_txn_cnt     = checked_txn_cnt+1;
	    shift_left_fail_cnt = shift_left_fail_cnt+1;
	    $display("-------------------------");
	    $display("%0t pa [Shift Left Error]",$time );
	    $display(
	       "%0t ps Operation  = %0b
	               Operand1   = %0b
	               Operand2   = %0b
	               result     = %0b
	               exp_result = %0b",
	        $time,
	        Operation,
	        Operand1,
	        Operand2,
	        Result,
	        exp_result
            );
	  end
        end
	#1;
      end
      if(i%2==0)begin
	Operation=0;
      end
      else begin
  	Operation=1;
      end
      #1;
    end 
    $display("-------------------------------------------");
    $display("%0t ps shift_right_pass_cnt=%0d",$time,shift_right_pass_cnt);
    $display("%0t ps shift_right_fail_cnt=%0d",$time,shift_right_fail_cnt);
    $display("%0t ps shift_left_pass_cnt=%0d",$time,shift_left_pass_cnt);
    $display("%0t ps shift_left_fail_cnt=%0d",$time,shift_left_fail_cnt);

    if(shift_right_fail_cnt+shift_left_fail_cnt==0)begin
      $display("%0t ps Logic Unit Tests passed",$time);
    end
    else begin
      $display("%0t ps Logic Unit Tests failed",$time);
    end
    if(gen_txn_cnt*2 == checked_txn_cnt)begin
      $display("%0t ps All %0d transactions checked",$time,checked_txn_cnt);
    end
    else begin
      $display("%0t ps pend_txn_cnt=%0d",$time,gen_txn_cnt-checked_txn_cnt);
    end
    $display("-------------------------------------------");
    $display("%0t ps Simulation Finished",$time);
    $display("-------------------------------------------");
    $finish();
  end
endmodule
