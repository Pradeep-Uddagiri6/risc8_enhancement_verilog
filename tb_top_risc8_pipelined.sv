/*testbench top risc8 processor pipelined*/
module tb_top_risc8_pipelined();
/*declare stimulus to dut as reg*/
  reg clk;
  reg [19:0] instruction;
/*declare out put driven by dut as wire*/
  wire [9:0] out;
/*declare expected results variables*/
  reg [9:0] exp_result,
            exp_result_au;
  reg [7:0] exp_result_lu,
            exp_result_su;
/*declare loop iterator variables*/
  integer i,
	  k;
/*declare score board counter variables*/
  integer arith_pass_cnt=0,
	  arith_fail_cnt=0,
	  logic_pass_cnt=0,
	  logic_fail_cnt=0,
	  shift_pass_cnt=0,
	  shift_fail_cnt=0;
/*dut top module instantiation*/
  dut_top_risc_pipelined dut_top_inst1 (
    clk,
    instruction,
    out
  );
/*declare variables to read data from ref memory*/
  reg [7:0] rdata1,
            rdata2;
/*temprory variables for saving instruction decoded values*/
reg [1:0] result_sel;
reg rst,
    write_reg,
    operation,
    op2_sel;
reg [3:0] w_addr,
          raddr1,
	  raddr2;
reg [7:0] imm_data;
/*reference memory model*/
 reg [9:0]ref_memory[15:0];
/*clock generation 20mhz*/
  always begin 
    #5 clk=~clk;
  end
/*stimulus generator*/
  initial begin
    clk = 1'b0;
    rst = 1'b1;

    if(rst) begin
      for (k=0;k<16;k++) begin
        ref_memory[k]=8'd0;
      end	
    end

    #10 rst = 1'b0;

    for(i=0;i<16;i++) begin
      dut_top_inst1.rb1.RB[i]='0;
    end   

    repeat(200000) begin
      @(posedge clk)
      instruction= $random();
      instruction_decoder(instruction,write_reg,operation,op2_sel,result_sel,w_addr,raddr1,raddr2,imm_data);
      if(!rst) begin	
        if(write_reg == 1'b0) begin
            if(op2_sel==1) begin
              rdata1 = ref_memory[raddr1];
              rdata2 = ref_memory[raddr2];
	      @(posedge clk);
	      @(posedge clk);
	      check_result;
            end
            else begin
              rdata1 = ref_memory[raddr1];
              rdata2 = imm_data;
	      @(posedge clk);
	      @(posedge clk);
              check_result;
            end
          end 
          /*else begin
            ref_memory[w_addr]=exp_result;
          end*/
      end
    end
    $display("---------------------------------------------------");
    if(arith_fail_cnt+logic_fail_cnt+shift_fail_cnt==0) begin
      $display("%0t ps random test passed",$time);
    end
    else begin
      $display("%0t ps random test failed",$time);
    end
    $display("---------------------------------------------------");
   #25  $finish();
   end
/*task instruction decoder*/
task instruction_decoder;
  input [19:0] instruction;


  output write_reg,
	 operation,
	 op2_sel;
  output [1:0] result_sel;
  output [3:0]  w_addr,
               raddr1,
               raddr2;
  output [7:0] imm_data;
    write_reg = 1'b0;
    operation = instruction[17];
    op2_sel   = instruction[16];
    result_sel= instruction[19:18];
    w_addr    = instruction[15:12];
    raddr1    = instruction[11:8];
    raddr2    = instruction[7:4];
    imm_data  = instruction[7:0];
endtask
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
      1'b0: exp_result_su = d2 >> d1[2:0];
      1'b1: exp_result_su = d2 << d1[2:0];
      default: exp_result_su = 0; 
    endcase
    return exp_result_su;
  end
endfunction
/*reference model risc8 pipeleined*/
task check_result;   
  begin
    case(result_sel)
      2'b00: begin /*Arithmetic Unit*/	   
        exp_result = ref_model_au(rdata1,rdata2,operation);
	#1;
	if(exp_result!==out)begin
          arith_fail_cnt = arith_fail_cnt+1;
	  $display("%0t ps [Arithmetic Unit Fail]",$time);
	end
	else begin
	  arith_pass_cnt = arith_pass_cnt+1;
        end  
      end	
      2'b01: begin /*Logic Unit*/	    
        exp_result = ref_model_lu(rdata1,rdata2,operation);
	#1;
	if(exp_result!==out)begin
          logic_fail_cnt = logic_fail_cnt+1;
	  $display("%0t ps [logic Unit Fail]",$time);
	  $display("%0t ps exp_result=%0d out=%0d",$time,exp_result,out);
	end
	else begin
	  logic_pass_cnt = logic_pass_cnt+1;
        end  
      end	
      2'b10: begin /*Shift Unit*/	    
        exp_result = ref_model_su(rdata1,rdata2,operation);
	#1;
	if(exp_result!==out)begin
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
endtask  
endmodule

