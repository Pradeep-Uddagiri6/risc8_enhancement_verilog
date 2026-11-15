/*test bench 20-bit instruction decoder*/
module tb_20bit_instruction_decoder;
/*-dut stimulus signals-*/
  reg [19:0] Instruction;

/*-dut output signals-*/
   wire W_reg,
        Op2_sel,
        Operation;

   wire [3:0] W_addr,
              R_addr1,
              R_addr2;
       
   wire [7:0] Imm_Data;
       
   wire [1:0] Res_sel;

/*self-checking scoreboard variables*/
   reg  [19:0] gen_instr;

   integer pend_txn_cnt    = 0,
           gen_txn_cnt     = 0,
           checked_txn_cnt = 0,
	   instr_pass_cnt  = 0,
	   instr_fail_cnt  = 0;

/*expected decoded values from instruction*/

   reg expected_w_reg,
        expected_Op2_sel,
        expected_Operation;

   reg [3:0] expected_W_addr,
              expected_R_addr1,
              expected_R_addr2;
       
   reg [7:0] expected_Imm_Daa;
       
   reg [1:0] expected_Res_sel;

/*-------------------dut instatiation--------------------*/
  dut_20bit_instruction_decoder dut_20bit_instr_decd_inst1(
    Instruction,
    W_reg,
    Op2_sel,
    Operation,
    W_addr,
    R_addr1,
    R_addr2,
    Imm_Data,
    Res_sel
  );

/*----stimulus generator-----*/
  initial begin
    repeat(200000) begin
      Instruction = $random();
      
      gen_instr   = Instruction;
     
      gen_txn_cnt  = gen_txn_cnt+1;
      pend_txn_cnt = pend_txn_cnt+1;

      expected_Res_sel   = gen_instr[19:18];
      expected_W_addr    = gen_instr[15:12];
      expected_w_reg     = 1'b1;
      expected_Op2_sel   = gen_instr[16];
      expected_R_addr1   = gen_instr[11:8];
      expected_R_addr2   = gen_instr[7:4];
      expected_Imm_Daa   = gen_instr[7:0];
      expected_Operation = gen_instr[17];
      #1;
    end

//score board prints
  $display("--------------------------------------------------------------------------------------------------------");
  $display("%0t GENERATED TXNS      = %0d",$time,gen_txn_cnt);
  $display("%0t CHECKED TXNS        = %0d",$time,checked_txn_cnt);
  $display("%0t INSTR PASS_COUNT    = %0d",$time,instr_pass_cnt);
  $display("%0t INSTR FAIL_COUNT    = %0d",$time,instr_fail_cnt);
  $display("%0t PENDING_COUNT       = %0d",$time,pend_txn_cnt);
  $display("--------------------------------------------------------------------------------------------------------");

  if (instr_pass_cnt + instr_fail_cnt + pend_txn_cnt == gen_txn_cnt) begin
    $display("\nALL_%0d_TXNS_CHECKED",gen_txn_cnt);
  end
     
  if (checked_txn_cnt==200000 && instr_fail_cnt==0) begin
    $display("\nINSTRUCTION_DECODER_TEST_PASSED");
  end
  else begin
    $display("\nINSTRUCTION_DECODER_TEST_FAILED");
  end
  
  $display("----------------------------------------------------------------------------------------------------- \n");
  $display("[simulation_time_at_finish=%0t] Simulation Completed",$time);
  $display("----------------------------------------------------------------------------------------------------- \n");
  $finish;
end

 always@(Instruction)begin
   #0;
   if(pend_txn_cnt>0) begin
     if(expected_w_reg     == W_reg    &&
	expected_W_addr    == W_addr   &&
	expected_Res_sel   == Res_sel  &&
        expected_Op2_sel   == Op2_sel  &&
	expected_R_addr1   == R_addr1  &&
	expected_R_addr2   == R_addr2  &&
	expected_Imm_Daa   == Imm_Data &&
        expected_Operation == Operation) begin

	checked_txn_cnt = checked_txn_cnt+1;
	pend_txn_cnt    = pend_txn_cnt -1;
	instr_pass_cnt  = instr_pass_cnt+1;
      end
      else if(expected_w_reg     != W_reg    ||
              expected_W_addr    != W_addr   ||
              expected_Res_sel   != Res_sel  ||
              expected_Op2_sel   != Op2_sel  ||
              expected_R_addr1   != R_addr1  ||
              expected_R_addr2   != R_addr2  ||
              expected_Imm_Daa   != Imm_Data ||
              expected_Operation != Operation) begin

	checked_txn_cnt = checked_txn_cnt+1;
	pend_txn_cnt    = pend_txn_cnt -1;
	instr_fail_cnt  = instr_fail_cnt+1;
        
	$display("--------------------------------------------------------------------------------------------------------");
        $display(
	  "%0t [DECODE ERROR] 
	  W_reg = %0b 
	  W_addr = %0b
	  Res_sel = %0b
	  Op2_sel = %0b
          R_addr1 = %0b
	  R_addr2 = %0b
	  Imm_Data = %0b
	  operation = %0b",
	  $time,
	  W_reg,
	  W_addr,
	  Res_sel,
	  Op2_sel,
	  R_addr1,
	  R_addr2,
	  Imm_Data,
	  Operation
	);
      end
    end  
  end
endmodule
