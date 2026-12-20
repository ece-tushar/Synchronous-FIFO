interface fifo_if #(
  parameter DW = 8
)( input logic clk, rst
 );
  
  logic w_en,r_en;
  logic [DW-1:0] data_in;
  logic ff,ef;
  logic [DW-1:0]data_out;
  
  clocking cb @(posedge clk);
    output w_en, r_en;
    output data_in;
    input ff,ef,data_out;
  endclocking
  
  clocking mon_cb @(posedge clk);
    input w_en,r_en,data_in,ff,ef,data_out;
  endclocking
  
  modport tb (clocking cb, input rst);
  modport mon (clocking mon_cb, input rst);  
    
  full_flag_check : assert property ( @(posedge clk) disable iff (rst)
                                     $fell(ff) |-> $past(r_en) 	 
                                    ) else $error("ff fell without read");
    
  empty_flag_check : assert property ( @(posedge clk) disable iff (rst)
                                      $fell(ef) |-> $past(w_en)  
                                     ) else $error("ef fell without write");
   
endinterface




module Datapath #(
    parameter DATA_WIDTH = 8,
    parameter ADDR_WIDTH = 4,
    parameter RAM_DEPTH = 16
    )(
    input w_en,r_en,clk,rst,
    input [DATA_WIDTH-1:0] data_in,
    output FullFlag,EmptyFlag,
    output [DATA_WIDTH-1:0] data_out
    );
    

    wire  w_dsbl,r_dsbl,full_flag;
    wire [ADDR_WIDTH-1:0] w_ptr,r_ptr;
    wire [ADDR_WIDTH:0] w_cnt,r_cnt;
    wire [DATA_WIDTH-1:0] ram_data_out;
    wire w_phase,r_phase,wrt_allwd,rd_allwd,empty_flag;
    
    assign w_phase = w_cnt[ADDR_WIDTH];
    assign r_phase = r_cnt[ADDR_WIDTH];
    
    assign w_ptr = w_cnt[ADDR_WIDTH-1:0];
    assign r_ptr = r_cnt[ADDR_WIDTH-1:0];
    
    RAM16x8 #(DATA_WIDTH,RAM_DEPTH,ADDR_WIDTH)
    RAM1     (data_in,clk,rst,w_dsbl,
              w_ptr,r_ptr,ram_data_out);
                  
    counter #(ADDR_WIDTH)
    WCNTR    (clk,rst,w_dsbl,w_cnt);
    
    counter #(ADDR_WIDTH)
    RCNTR    (clk,rst,r_dsbl,r_cnt);
    
    OPreg   #(DATA_WIDTH)
    OUTreg   (ram_data_out,clk,rst,r_dsbl,
              data_out);
    
    assign full_flag = (w_ptr == r_ptr) && (w_phase != r_phase);
    assign wrt_allwd = (~full_flag) || (full_flag && w_en && r_en);
    
    assign empty_flag = (w_cnt == r_cnt);
  assign rd_allwd = /*1'b0*/(~empty_flag);    // trying to get the assertions to fire. 
        
    assign w_dsbl = ~(wrt_allwd && w_en);
    assign r_dsbl = ~(rd_allwd && r_en);
    
    assign FullFlag = full_flag;
    assign EmptyFlag = empty_flag;
    
endmodule

module RAM16x8 #(
    parameter DATA_WIDTH = 8,
    parameter DEPTH      = 16,
    parameter ADDR_WIDTH = 4
    )(
    input [DATA_WIDTH-1:0] data_in,
    input clk,rst,w_dsbl,
    input [ADDR_WIDTH-1:0] w_addr,r_addr,
    output [DATA_WIDTH-1:0] data_out
    );

    reg [DATA_WIDTH-1:0] mem [0:DEPTH-1];
    integer i;
    always @ (posedge clk)
        if (rst)
            begin
                for (i = 0; i < DEPTH; i = i + 1)
                    mem[i] <= {DATA_WIDTH{1'b0}};
            end
  else if (!w_dsbl)
            mem[w_addr] <= data_in;
              
    assign data_out = mem[r_addr];
      
endmodule

module counter #(
    parameter ADDR_WIDTH = 4
    )(
    input clk,rst,dsbl,
    output reg [ADDR_WIDTH:0] count
    );
    
    always @ (posedge clk)
        if (rst)
            count <= {(ADDR_WIDTH+1){1'b0}};
        else if (!dsbl)
            count <= count + 1;
            
endmodule
    
module OPreg #(
    parameter DATA_WIDTH = 8
    )(
    input [DATA_WIDTH-1:0] data_in,
    input clk,rst,r_dsbl,
    output reg [DATA_WIDTH-1:0] data_out
    );
    
    always @ (posedge clk)
        if (rst)
           data_out <= {DATA_WIDTH{1'b0}};
        else if (!r_dsbl)
            data_out <= data_in;
  
endmodule 
