package fifo_pkg;

class fifo_txn #(DW = 8);
  rand bit w_en,r_en;		
  rand bit [DW-1:0] d_in;
  
  bit [DW-1:0] d_out_obs;  //monitor's observations
  bit ff_obs, ef_obs; 
  
  virtual function void print();
    $display("[%0t] w_en=%b r_en=%b data_in=%0h | data_out=%0h full=%b empty=%b",$time, w_en, r_en, d_in, d_out_obs, ff_obs, ef_obs);
  endfunction
  
endclass

class wr_txn #(DW = 8) extends fifo_txn #(DW);
  constraint wr_c { {w_en,r_en} == 2'b10; }
endclass

class rd_txn #(DW = 8) extends fifo_txn #(DW);
  constraint rd_c {{w_en,r_en} == 2'b01;}
endclass

class generator #(DW = 8);
  
  rand bit is_write;
  int wr_weight = 70;
  
  constraint mix_c {
    is_write dist { 1:= wr_weight , 0:= (100 - wr_weight)
                  };
  }
  
  
  int count;
  mailbox #(fifo_txn #(DW)) mbx;
  
  function new (mailbox #(fifo_txn #(DW)) mbx, int count, int wr_weight);
    this.mbx = mbx;
    this.count = count;
    this.wr_weight = wr_weight;
  endfunction
  
  task run();
    
    fifo_txn #(DW) t;
    wr_txn #(DW) wt;
    rd_txn #(DW) rt;
    
    
    for (int i = 0; i < count; i++) begin
      if (!this.randomize()) $display("gen random fail");
      
      if (is_write) begin wt = new(); t = wt;end
      else begin rt = new(); t= rt; end
      
      if (!t.randomize()) $display("transaction random fail!");
      
      mbx.put(t);
      
    end
  endtask
endclass
    

class driver #(DW = 8);
  
  virtual fifo_if#(DW).tb vif;
  mailbox #(fifo_txn#(DW)) mbx;
  
  function new (mailbox #(fifo_txn#(DW)) mbx, virtual fifo_if#(DW).tb vif);
    this.mbx = mbx;
    this.vif = vif;
  endfunction
	
  task run();
    fifo_txn #(DW) t;
    
    vif.cb.w_en <= 0;
    vif.cb.r_en <= 0;
    vif.cb.data_in <= 0;
    
    wait (vif.rst == 0);
    @(vif.cb);
    
    forever begin
      
      mbx.get(t);
      
      vif.cb.w_en <= t.w_en;
      vif.cb.r_en <= t.r_en;
      vif.cb.data_in <= t.d_in;
      
      @(vif.cb);
      vif.cb.w_en <= 0;
      vif.cb.r_en <= 0; 
      
    end
  endtask
endclass

class monitor #(DW = 8);
  mailbox #(fifo_txn #(DW)) mbx;
  virtual fifo_if#(DW).mon vif;
  
  function new ( mailbox #(fifo_txn #(DW)) mbx,  virtual fifo_if#(DW).mon vif);
    this.mbx = mbx;
    this.vif = vif;
  endfunction
  
  task run();
    fifo_txn #(DW) t,prev;
    
    wait (vif.rst == 0);
    
    forever begin
      @(vif.mon_cb);
      t = new();
      
      t.w_en = vif.mon_cb.w_en;
      t.r_en = vif.mon_cb.r_en;
      t.d_in = vif.mon_cb.data_in;
      t.d_out_obs = vif.mon_cb.data_out;
      t.ff_obs = vif.mon_cb.ff;
      t.ef_obs = vif.mon_cb.ef;
      
      if (prev != null && prev.r_en && !prev.ef_obs) begin
        prev.d_out_obs = t.d_out_obs;
      end
      
      if (prev != null) mbx.put(prev);
      prev = t;
      
    end
  endtask
  
endclass
      

class scoreboard #(DW=8);
  
  mailbox #(fifo_txn#(DW)) mbx;
  
  int scb_wait_count;
  
  bit [DW-1:0] buffer[$];
  int depth;
  int ef_pass, ff_pass, data_pass;
  int ef_fail, ff_fail, data_fail;
  
  function new (mailbox #(fifo_txn#(DW)) mbx, int depth);
    this.mbx = mbx;
    this.depth = depth;
  endfunction
  
  task run();
    fifo_txn #(DW) t;
    bit [DW-1:0] exp;
    
    forever begin
      mbx.get(t);
      
      if (t.ff_obs == (buffer.size() == depth)) ff_pass++;
      else ff_fail++;
      if (t.ef_obs == (buffer.size() == 0)) ef_pass++;
      else ef_fail++;
      
	  if (t.r_en && buffer.size() > 0) begin
        exp = buffer.pop_front();
      if (t.d_out_obs === exp) data_pass++; else data_fail++;
      end

	  if (t.w_en && buffer.size() < depth)
        buffer.push_back(t.d_in);
      
      if (t.w_en || t.r_en) scb_wait_count++;
        
    end
  endtask
  

  function void report();
    $display("EF     pass=%0d fail=%0d", ef_pass, ef_fail);
    $display("FF     pass=%0d fail=%0d", ff_pass, ff_fail);
    $display("data   pass=%0d fail=%0d", data_pass, data_fail);
    if (ef_fail + ff_fail + data_fail == 0) $display("RESULT: PASS");
    else                                    $display("RESULT: FAIL");
  endfunction

  
endclass

class environment #(DW = 8);
  generator#(DW) gen;
  driver#(DW) drv;
  monitor#(DW) mon;
  scoreboard#(DW) scb;
  
  mailbox #(fifo_txn#(DW)) gen2drv;
  mailbox #(fifo_txn#(DW)) mon2scb;
  
  
  function new(virtual fifo_if#(DW).tb vif , virtual fifo_if#(DW).mon mon_vif, int count, int wr_weight, int depth);
    gen2drv = new();
    mon2scb = new();
    
    gen = new(gen2drv,count,wr_weight);
    drv = new(gen2drv,vif);
    mon = new(mon2scb,mon_vif);
    scb = new(mon2scb,depth);
  endfunction
  
  task run();
    fork
      drv.run();
      mon.run();
      scb.run();
    join_none
    
    gen.run();
    
    wait(scb.scb_wait_count == gen.count);
    
    disable fork;
      
    scb.report();
  endtask
endclass

endpackage

module fifo_test #(DW = 8)
  ( fifo_if.tb tif_tb, fifo_if.mon tif_mon, output logic rst);
  
  import fifo_pkg ::*;
  
  environment #(DW) env;
    initial begin
    rst = 1;
    #23;
    rst = 0;
  end
  
  initial begin
    env = new(tif_tb,tif_mon,100,70,16);
    env.run();
     rst = 1;
     #13;
     rst = 0;
    env = new(tif_tb,tif_mon,100,20,16);
    env.run();    
    $finish;
  end
    
endmodule
      
module tb_top;
  logic clk, rst;
  initial begin
    clk = 0;
  end
  always #5 clk = ~clk;
  
  localparam DW = 8;
  
  fifo_if #(.DW(DW)) topif(.clk(clk),.rst(rst));
  fifo_test #(.DW(DW)) ft (.tif_tb(topif.tb), .tif_mon(topif.mon), .rst(rst));
  
   Datapath #(.DATA_WIDTH(DW), .ADDR_WIDTH(4), .RAM_DEPTH(16)) dut (
    .w_en(topif.w_en), .r_en(topif.r_en),
    .clk(clk), .rst(rst),
    .data_in(topif.data_in),
    .FullFlag(topif.ff), .EmptyFlag(topif.ef),
    .data_out(topif.data_out));
  initial begin
  $dumpfile("dump.vcd");
  $dumpvars(0, tb_top);
end
  
endmodule