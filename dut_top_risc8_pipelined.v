/*dut_top*/

/*RISC_processor_Pipelined*/

module dut_top_risc_pipelined( 
  input clk,
        
        [19:0] instruction
  
  output [7:0] out
  );

/*nets declaration*/
  wire operation,
       write_reg,
         op2_sel,

       [7:0]     imm,
               wdata,
              rdata1,
              rdata2,
              result,
            operand2,

       [3:0] raddr1,
	     raddr2,
              waddr,

       [1:0] res_sel;
  
/*--local registers--*/  
  reg op2_sel_q,
      operation_q,
      operation_q_q,
      write_reg_q,
      write_reg_q_q,
      write_reg_q_q_q,
  
      [7:0]      imm_q,
              result_q, 
              rdata1_q,
            operand2_q,

      [3:0] waddr_q,
            waddr_q_q,
	    waddr_q_q_q, 
            raddr1_q,
            raddr2_q,

      [1:0] res_sel_q,
            res_sel_q_q;

 /*--------------------dut individual units/blocks instantiation-------------------------*/

 /*-----Control Unit/Instruction decoder-----*/
 dut_instruction_decoder dut_instr_dec_inst1 (
   instruction,
   operation,
   res_sel,
   raddr1,
   raddr2,
   imm,
   op2_sel,
   waddr,
   write_reg
 );
  register_bank rb1(rst,raddr1_q,raddr2_q,waddr_q_q_q,wdata,write_reg_q_q_q,rdata1,rdata2);
  mux_op2 m1 (imm_q,rdata2,op2_sel_q,operand2);
  EU e1 (rdata1_q,operand2_q,operation_q_q,res_sel_q_q,result);
 
  always@(posedge clk) begin
    
    raddr1_q <= raddr1;
    
    raddr2_q <= raddr2;
    
    imm_q <= imm;
    
    op2_sel_q <= op2_sel;
    
    
    
    operation_q <= operation;
   
    operation_q_q <= operation_q;
    
    
    
    res_sel_q <= res_sel;
    
    res_sel_q_q <= res_sel_q;
    
    
    
    
    waddr_q <= waddr;
    
    waddr_q_q <= waddr_q;
   
    waddr_q_q_q <= waddr_q_q;
    
   
    
    write_reg_q <= write_reg;
    
    write_reg_q_q <= write_reg_q;
    
    write_reg_q_q_q <= write_reg_q_q;
    
    
    
    rdata1_q <= rdata1;
   
    operand2_q <= operand2;
    
    result_q <= result;
    
    end
  
 assign wdata = result_q;

  
  
  assign out=result;
  
   always@(posedge clk)
       
    $strobe("time=%0d",$time,"\n instruction=%0d out=%0d",instruction,out);
  
  
endmodule




module t_top();
  
  reg clk;
  
  reg [19:0] instruction;
  
  wire [7:0] out;
  
  integer i;

  top t1 (instruction,clk,out);

  always 
    
    #5 clk=~clk;
  
  initial begin
    
    clk=1'b0;
    
   t1.rb1.RB[0]='0;
    
    for(i=1;i<16;i=i+1'b1)
     
         t1.rb1.RB[i] =i%i;

    
    @(posedge clk)
    
    instruction=20'b00011111000011111111;//twdata=8'd100;twaddr=4'd0;

  
   #1000  $finish();
   
    
   end
  

endmodule
    
    
  
  

