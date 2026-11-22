/*dut_top*/

/*RISC_processor_Pipelined*/
/* Pipeline timing (instruction presented before edge P0):
     P0 : decode registers capture the decoded instruction
     P1 : register read + operand mux -> execute-stage registers      (out = EX result, valid after P1)
     P2 : result_q / write-back control registers
     P3 : register file write commits (visible to reads after P3)
   No forwarding: an instruction that reads a register written by one of the 2 instructions
   before it sees the OLD value (RAW hazard window = distance 1 and 2, see D-03).
   rst is synchronous, active high: clears the register file and flushes the in-flight
   write-enables, so instructions in the pipeline at reset time never write back. */
module dut_top_risc8_pipelined(
  input         clk,
  input         rst,
  input  [19:0] instruction,

  output [9:0]  out
  );

/*nets declaration*/
  wire operation,
       write_reg,
       op2_sel;

  wire [7:0] imm_data,
             wdata,
             rdata1,
             rdata2,
             operand2;

  wire [9:0] result;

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
   .Instruction (instruction),
   .W_reg       (write_reg),
   .Op2_sel     (op2_sel),
   .operation   (operation),
   .W_addr      (waddr),
   .R_addr1     (raddr1),
   .R_addr2     (raddr2),
   .Imm_Data    (imm_data),
   .Res_sel     (res_sel)
 );

 /*register bank*/
dut_register_bank rb1(
  .clk       (clk),
  .rst       (rst),
  .write_reg (write_reg_q_q_q),
  .waddr     (waddr_q_q_q),
  .raddr1    (raddr1_q),
  .raddr2    (raddr2_q),
  .wdata     (wdata),
  .rdata1    (rdata1),
  .rdata2    (rdata2)
 );

/*---mux op2 sel---*/
dut_mux_operand2 m1 (
  .Imm_Data (imm_data_q),
  .R_data2  (rdata2),
  .Op2_Sel  (op2_sel_q),
  .Operand2 (operand2)
 );
/*---execution unit---*/
dut_execution_unit eu1 (
  .d1        (rdata1_q),
  .d2        (operand2_q),
  .operation (operation_q_q),
  .res_sel   (res_sel_q_q),
  .result    (result)
);
/*----pipeline stages: datapath/control (qualified by the write-enable chain below)-----*/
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

    rdata1_q   <= rdata1;
    operand2_q <= operand2;
    result_q   <= result;
  end
/*----write-enable chain: reset flushes every in-flight instruction----*/
  always@(posedge clk) begin
    if(rst) begin
      write_reg_q     <= 1'b0;
      write_reg_q_q   <= 1'b0;
      write_reg_q_q_q <= 1'b0;
    end
    else begin
      write_reg_q     <= write_reg;
      write_reg_q_q   <= write_reg_q;
      write_reg_q_q_q <= write_reg_q_q;
    end
  end
/*--outputs assignment--*/
 assign wdata = result_q[7:0];
 assign out   = result;
endmodule
