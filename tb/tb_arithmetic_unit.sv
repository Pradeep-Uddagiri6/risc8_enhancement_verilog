module tb_arithmetic_unit;
//stimulus variables going to DUT declared as reg type
  reg      operation;

  reg [7:0] operand1;
  reg [7:0] operand2;

//Output driven by DUT declared as wire
  wire [9:0] result;

  reg [9:0]             expected_result;
  reg [16:0]   generated_inputs_pattern;

//scoreboard counter variables
  integer txn_cnt        =0;
  integer checked_cnt    =0;
  integer add_pass_cnt   =0;
  integer add_fail_cnt   =0;
  integer sub_fail_cnt   =0;
  integer sub_pass_cnt   =0;
  integer pend_txn_cnt   =0;

//design module instantiation with ordered connections
dut_arithmetic_unit au1 (operation,operand1,operand2,result);

//random stimulus generator
initial begin
  repeat(200000) begin
    {operation,operand1,operand2}=$random();
    generated_inputs_pattern= {operation,operand1,operand2};
    txn_cnt=txn_cnt+1;
    pend_txn_cnt = pend_txn_cnt+1;
    #10;

    //$display("----------------------------------------------------------------------");
  end

//score board prints
  $display("--------------------------------------------------------------------------------------------------------");
  $display("%0t GENERATED TXNS      = %0d",$time,txn_cnt);
  $display("%0t CHECKED TXNS        = %0d",$time, checked_cnt);
  $display("%0t ADD PASS_COUNT      = %0d",$time,add_pass_cnt);
  $display("%0t ADD FAIL_COUNT      = %0d",$time,add_fail_cnt);
  $display("%0t SUB PASS_COUNT      = %0d",$time,sub_pass_cnt);
  $display("%0t SUB FAIL_COUNT      = %0d",$time,sub_fail_cnt);
  $display("%0t PENDING_COUNT       = %0d",$time,pend_txn_cnt);
  $display("--------------------------------------------------------------------------------------------------------");

  if (add_pass_cnt + add_fail_cnt + sub_pass_cnt + sub_fail_cnt + pend_txn_cnt == txn_cnt) begin
    $display("\nALL_%0d_TXNS_CHECKED",txn_cnt);
  end

  if (checked_cnt==200000 && add_fail_cnt==0 && sub_fail_cnt==0) begin
    $display("\nARITHMETIC_UNIT_TEST_PASSED");
  end
  else begin
    $display("\nARITHMETIC_UNIT_TEST_FAILED");
  end

  $display("----------------------------------------------------------------------------------------------------- \n");
  $display("[simulation_time_at_finish=%0t] Simulation Completed",$time);
  $display("----------------------------------------------------------------------------------------------------- \n");
  $finish;
end

initial begin
  //$display("--------------------------------------------------------------------------------------------------------");
  //$monitor("time=%0d",$time,"\nOperation=%0b\nOperand1=%0b\nOperand2=%0b\nResult=%0b",
  //operation,operand1,operand2,result);
 end

//self checking scoreboard

always@(operation,operand1,operand2) begin
  #0;
  if(pend_txn_cnt>0) begin
    checked_cnt = checked_cnt +1;
    if(operation == 1'b0) begin
      expected_result = operand1+operand2;
      if(result == expected_result) begin
        add_pass_cnt = add_pass_cnt+1;
        pend_txn_cnt = pend_txn_cnt-1;
      end
      else begin
        add_fail_cnt = add_fail_cnt+1;
        $display("%0t ADDER_ERROR",$time);
        $display("%0t operation=%0b operand1=%0b operand2=%0b result = %0b expected_result=%0b",
        $time, operation,operand1,operand2,result,expected_result);
        pend_txn_cnt = pend_txn_cnt-1;
      end
    end
    else begin
      expected_result = operand1-operand2;
      if(result == expected_result) begin
        sub_pass_cnt  = sub_pass_cnt+1;
        pend_txn_cnt  = pend_txn_cnt-1;
      end
      else begin
        sub_fail_cnt = sub_fail_cnt+1;
        $display("%0t SUBTRACTOR_ERROR",$time);
        $display("%0t operation=%0b operand1=%0b operand2=%0b result = %0b expected_result=%0b",
        $time, operation,operand1,operand2,result,expected_result);
        pend_txn_cnt = pend_txn_cnt-1;
      end
    end
  end
end

endmodule

