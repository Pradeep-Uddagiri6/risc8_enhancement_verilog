/*-----------------------dut instruction decoder\control unit-------------------------*/
module dut_20bit_instruction_decoder (
  input [19:0] Instruction,

  output reg W_reg,
	     Op2_sel,
             operation,

             [3:0] W_addr,
                   R_addr1,
                   R_addr2,
                   
             [7:0] Imm_Data,
             
             [1:0] Res_sel
);

/*---Instruvtion decoding logic---*/
  always@(Instruction) begin
    W_reg     = 1'b1;
    W_addr    = Instruction[15:12];
    Res_sel   = Instruction[19:18];
    Op2_sel   = Instruction[16];
    R_addr1   = Instruction[11:8];
    R_addr2   = Instruction[7:4];
    Imm_Data  = Instruction[7:0];
    operation = Instruction[17];
   end
endmodule



