/*--dut register_bank---*/

module dut_register_bank(
  input       rst,
  	 write_reg,

  input [3:0] waddr,
  	      raddr1,
	      raddr2,
  
  input [7:0] wdata,
  
  output reg [7:0] rdata1,
	  	   rdata2
 );

  
 /*register bank declaration*/
  reg [9:0] RB [15:0];

/* for loop iterator variable*/
integer i;
  /*----read write logic----*/ 
  always@(*) begin
    if(rst) begin
      for(i=0;i<16;i++)begin
    	RB[i]= '0;
       end    
      rdata1 = 8'd0;
      rdata2 = 8'd0;
    end
    else begin 
      if(write_reg==1'b1) begin
        RB[waddr] = wdata;
      end
      else begin
        rdata1 = RB[raddr1];
        rdata2 = RB[raddr2];
      end	
    end
  end
endmodule

  
    
    
    
   
    
    
  
  
      
        
        
  
  
  
  
  


