/*dut instruction decoder\control unit*/
/* Instruction format (20 bit):
   [19:18] Res_sel   result select: 00 arithmetic, 01 logic, 10 shift, 11 zero
   [17]    operation function inside the selected unit (0: add/and/shr, 1: sub/or/shl)
   [16]    Op2_sel   0: operand2 = immediate, 1: operand2 = register R_addr2
   [15:12] W_addr    destination register
   [11:8]  R_addr1   source register 1 (operand1)
   [7:4]   R_addr2   source register 2 (overlaps Imm_Data[7:4])
   [7:0]   Imm_Data  immediate
   W_reg: every instruction writes back (D-01); a reset flushes it in the top pipeline. */
module dut_20bit_instruction_decoder (
  input [19:0] Instruction,

  output reg     W_reg,
	       Op2_sel,
             operation,

  output reg [3:0] W_addr,
                   R_addr1,
                   R_addr2,

  output reg [7:0] Imm_Data,

  output reg [1:0] Res_sel
);

/*---Instruction decoding logic---*/
  always@(*) begin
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
