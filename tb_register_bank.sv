/*tb register bank*/
module tb_register_bank;
/*declare dut stimulus as reg*/  
  reg rst,
      write_reg;

  reg [3:0] waddr,
            raddr1,
	    raddr2;

  reg [7:0] wdata;

/*reference memory model*/
 reg [7:0]exp_memory[15:0];

/*declare dut outputs as wire*/  
  wire [7:0] rdata1,
	     rdata2;

/*for loop iterator variable*/ 
  integer i,
	  k,
          j;
/* scoreboard counter variables*/
  integer port1_pass_cnt=0,
  	  port2_pass_cnt=0,
	  port1_fail_cnt=0,
	  port2_fail_cnt=0;

/* ---------------------register bank dut instantiation-----------------------*/
  dut_register_bank  rb1 (rst,write_reg,waddr,raddr1,raddr2,wdata,rdata1,rdata2);
 
  initial begin
/*dump variables into vcd for wave form*/	  
    $dumpfile("register_bank.vcd");
    $dumpvars;
    
    rst = 1'b1;
    if(rst)begin
      if(rdata1 !== rdata2) begin
        $dispaly("%0t [Reset Test Fail]",$time);
      end
      else begin
        $display("%0t [Reset Test Pass]",$time);	      
      end
      for (k=0;k<16;k++) begin
        exp_memory[k]=8'd0;
      end	
    end 
    #1;
    rst = 1'b0; write_reg=1'b1;
    
    for (i=0;i<4096;i++) begin
      {waddr,wdata} = i[11:0];
      if(write_reg&&!rst)begin   
        exp_memory[waddr] = wdata;
      end 
      #1;
      write_reg=1'b0;
/*read after write check*/
    for (j=0;j<16;j++)begin
      raddr2 =    j;
      raddr1 = 15-j;

      if(!write_reg && !rst)begin
	#0;
        if(exp_memory[raddr1]=== rdata1) begin
          port1_pass_cnt = port1_pass_cnt+1;
        end
        else begin
          port1_fail_cnt= port1_fail_cnt+1;
          $display("%0t [Port1 Error] 
          raddr1                  = %0d
          dut_rdata1              = %0d
          reference_memory_rdata1 = %0d",
          $time,raddr1,rdata1,exp_memory[raddr1],
	  );
        end

        if(exp_memory[raddr2]!== rdata2) begin
          port2_fail_cnt= port2_fail_cnt+1;
          $display("%0t [Port2 Error]
            raddr2                  = %0d
            dut_rdata2              = %0d
            reference_memory_rdata2 = %0d",
           $time,raddr2,rdata2,exp_memory[raddr2]
          );
        end
        else begin
	 port2_pass_cnt = port2_pass_cnt+1;
        end
      end
      #2;
    end
    write_reg=1'b1;
  end
/*scoreboard prints*/
    $display("-----------------------------------------");
  
    $display("port1_pass_cnt= %0d", port1_pass_cnt);
    $display("port2_pass_cnt= %0d", port2_pass_cnt);
    $display("port1_fail_cnt= %0d", port1_fail_cnt);
    $display("port2_fail_cnt= %0d", port2_fail_cnt);
 
    if(port1_fail_cnt+port2_fail_cnt != 0)begin
      $display("%0t Read After Write Test Fail",$time);
    end
    else begin
      $display("%0t Read After Write Test Pass",$time);
    end
    $display("-----------------------------------------");
   
  end
endmodule 
