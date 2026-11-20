/*testbench dut mux_op2_sel*/

module tb_mux_operand2;
/*declare dut stimulus as reg */
  reg [7:0] Imm_Data,
	    R_data2;

  reg Op2_Sel;

/* declare dut output as wire*/
  wire [7:0] Operand2;

/*loop iterator variable declaration*/
integer i,
	j;
/* temporary variables*/
  reg [7:0] expected_operand2;

/*scoreboard variables*/
  integer rdata2_pass_cnt   = 0,
	  rdata2_fail_cnt   = 0,
  	  imm_data_pass_cnt = 0,
	  imm_data_fail_cnt = 0;

/* dut mux_operannd2 instantiation*/
  dut_mux_operand2 mux_op2_inst(
    Imm_Data,
    R_data2,
    Op2_Sel,
    Operand2
  );


 /*stimulus generator*/

 initial begin
   Op2_Sel = 1'b0;

   for(i=0;i<65535;i++) begin
     {Imm_Data,R_data2} = i[15:0];
     if(Op2_Sel==1'b1)begin
       expected_operand2 = R_data2;
     end
     else begin 
       expected_operand2 = Imm_Data;
     end
     for(j=0;j<2;j++) begin 
       if(Op2_Sel == 1'b0) begin
         #0;
         if(expected_operand2 !== Operand2)begin
            imm_data_fail_cnt = imm_data_fail_cnt+1;
            $display("%0t ps [Mux Sel Error]",$time);
            $display("
             %0t Op2_Sel       = %0d 
                 operand2          = %0d
                 Imm_Data          = %0d
                 expected_operand2 = %0d", 
                 $time,
                 Op2_Sel,
                 Operand2,
                 Imm_Data,
                 expected_operand2
             );
           end
           else begin
             imm_data_pass_cnt = imm_data_pass_cnt+1;
           end
         end  
       else begin
         #0;	       
         if(expected_operand2 !== Operand2) begin
           rdata2_fail_cnt = rdata2_fail_cnt+1;
           $display("%0t ps [Mux Sel Error]",$time);
           $display(
              "%0t Op2_Sel      = %0d 
                   R_data2           = %0d
                   operand2          = %0d
                   expected_operand2 = %0d", 
                   $time,
        	   Op2_Sel,
        	   R_data2,
        	   Operand2,
        	   expected_operand2
             );
         end
         else begin
           rdata2_pass_cnt = rdata2_pass_cnt +1; 
         end 
       end
       #1;
     end
     #1;
     if(i%2 == 0) begin
       Op2_Sel=1'b1;
     end
     else begin
       Op2_Sel=1'b0;
     end  
   end
    
    $display("--------------------------------------------------");
    $display("%0t imm_data_pass_cnt=%0d",$time,imm_data_pass_cnt);
    $display("%0t imm_data_fail_cnt=%0d",$time,imm_data_fail_cnt);
    $display("%0t radata2_pass_cnt=%0d",$time,rdata2_pass_cnt);
    $display("%0t radata2_fail_cnt=%0d",$time,rdata2_fail_cnt);

    if(imm_data_fail_cnt+rdata2_fail_cnt == 16'd0) begin
      $display("%0t ps Mux_Op2_sel Test Passed",$time);
    end
    else begin
      $display("%0t ps Mux_Op2_sel Test Failed",$time);
    end

    $display("--------------------------------------------------");
    $finish();
  end 
endmodule
