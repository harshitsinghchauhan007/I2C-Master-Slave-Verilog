`timescale 1ns / 1ps

module i2c_master_tb;

    localparam CLK_HZ = 4_000_000;
    localparam SCL_HZ = 100_000;
    localparam CLK_PERIOD = 250;

    //Inputs
    reg clk=0;
    reg reset=1;
    reg start=0;
    reg rw=0;
    reg [6:0] slave_address=0;
    reg [7:0] write_data=0;
    
    //Outputs
    wire busy;
    wire done;
    wire [7:0] read_data;
    wire slave_nack_error;
    
    //I2C bus
    wire sda;
    wire scl;
    
    wire [7:0] slave_rx_data;
    wire slave_rx_valid;

    wire [7:0] slave_tx_data = 8'hA5;
    
    pullup(scl);
    pullup(sda);
    
    //Master
    i2c_master #(
        .SYSTEM_CLK_HZ(CLK_HZ),
        .I2C_SCL_HZ(SCL_HZ)
    ) master_inst (
        .clk(clk),
        .reset(reset),
        .start(start),
        .rw(rw),
        .slave_address(slave_address),
        .write_data(write_data),
        .busy(busy),
        .done(done),
        .read_data(read_data),
        .slave_nack_error(slave_nack_error),
        .scl(scl),
        .sda(sda)
    );
    
    i2c_slave #(
        .ADDRESS(7'h50)
) slave_inst (
        .clk(clk),
        .reset(reset),
        .tx_data(slave_tx_data),
        .rx_data(slave_rx_data),
        .rx_valid(slave_rx_valid),
        .sda(sda),
        .scl(scl)
    );
    
    //Clock generation
    always #(CLK_PERIOD/2) clk=~clk;
    
    //I2C transaction
    task i2c_transaction;
        input read_write;
        input [6:0] address;
        input [7:0] data;
        
        integer timeout;
        
        begin
            wait(busy==0);
            @(posedge clk);
            #1;
            rw=read_write;
            slave_address=address;
            write_data=data;
            start=1;
            
            @(posedge clk);
            #1;
            start=0;
            timeout=0;
            while(done!==1 && timeout<20000)
                begin
                    @(posedge clk);
                    #1;
                    timeout=timeout+1;
                end
            if (done==1)
                $display("Transaction completed");
            else
                $display("ERROR: Timeout");
        end
    endtask
    
    //Main test
    initial 
        begin
            repeat(5) @(posedge clk);
            #1 reset=0;
            
            repeat(5) @(posedge clk);
            
            $display("TEST 1: WRITE");
            i2c_transaction(0,7'h50,8'hB7);
            
            if(slave_rx_data==8'hB7)
                $display("PASS: WRITE SUCCESSFUL");
            else
                $display("FAIL: WRITE FAILED");
                
            
            $display("TEST 2: READ");
            i2c_transaction(1,7'h50,8'h00);
            
            if (read_data==8'hA5)
                $display("PASS: READ SUCCESSFUL");
            else
                $display("FAIL: READ FAILED");
            
            
            $display("TEST 3: WRONG ADDRESS");
            i2c_transaction(0,7'h51,8'h12);
            
            if (slave_nack_error == 1)
                $display("TEST 3 PASSED: WRONG ADDRESS");
            else
                $display("TEST 3 FAILED: WRONG ADDRESS");
                
            $display("TESTING FINISHED");
            
            $finish;
        end

endmodule