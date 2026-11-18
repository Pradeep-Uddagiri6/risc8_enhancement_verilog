/*dut_top*/

/*RISC_processor_Pipelined*/

module dut_top_risc_pipelined( 
  input clk,
  input [19:0] instruction,
  
  output [9:0] out
  );

/*nets declaration*/
  wire operation,
       write_reg,
         op2_sel;

  wire [7:0]imm_data,
               wdata,
              rdata1,
              rdata2,
            operand2;

  wire [9:0]  result; 

  wire [3:0] raddr1,
	     raddr2,
              waddr;

  wire [1:0] res_sel;
  
/*--local registers--*/  
  reg op2_sel_q,
      operation_q,
      operation_q_q,
      write_reg_q,
      write_reg_q_q,
      write_reg_q_q_q;
  
  reg [7:0] imm_data_q,
              rdata1_q,
            operand2_q;

  reg [9:0] result_q;
  reg [3:0] waddr_q,
            waddr_q_q,
	    waddr_q_q_q, 
            raddr1_q,
            raddr2_q;

  reg [1:0] res_sel_q,
            res_sel_q_q;

 /*dut individual units/blocks instantiation*/

/*-----Control Unit/Instruction decoder-----*/
dut_20bit_instruction_decoder dut_instr_dec_inst1 (
   instruction,
   write_reg,
   op2_sel,
   operation,
   waddr,
   raddr1,
   raddr2,
   imm_data,
   res_sel
 );

 /*instruction decoder*/
dut_register_bank rb1(
  rst,
  write_reg_q_q_q,
  waddr_q_q_q,
  raddr1_q,
  raddr2_q,
  wdata,
  rdata1,
  rdata2
 );

/*---mux op2 sel---*/ 
dut_mux_operand2 m1 (
  imm_data_q,
  rdata2,
  op2_sel_q,
  operand2
 );
/*---execution unit---*/
dut_execution_unit eu1 (
  rdata1_q,
  operand2_q,
  operation_q_q,
  res_sel_q_q,
  result
);
/*----pipeline stages-----*/ 
  always@(posedge clk) begin
    raddr1_q <= raddr1;
    raddr2_q <= raddr2;

    imm_data_q <= imm_data;
    
    op2_sel_q <= op2_sel;
    
    operation_q   <= operation;
    operation_q_q <= operation_q;
    
    res_sel_q   <= res_sel;
    res_sel_q_q <= res_sel_q;
    
    waddr_q     <= waddr;
    waddr_q_q   <= waddr_q;
    waddr_q_q_q <= waddr_q_q;
    
    write_reg_q     <= write_reg;
    write_reg_q_q   <= write_reg_q;
    write_reg_q_q_q <= write_reg_q_q;
    
    rdata1_q   <= rdata1;
    operand2_q <= operand2;
    result_q   <= result;
  end
/*--outputs assignment--*/ 
 assign wdata = result_q;
 assign out=result;
endmodule




    
    
  
  

