`timescale 1ns / 1ps

module i2c_master #(
    parameter SYSTEM_CLK_HZ= 50_000_000,
    parameter I2C_SCL_HZ= 100_000
    )(
    //System inputs
    input clk,
    input reset,
    input start,
    
    //Transaction inputs
    input rw,
    input [6:0] slave_address,
    input [7:0] write_data,
    
    //Status outputs
    output reg busy,
    output reg done,
    output reg [7:0] read_data,
    output reg slave_nack_error,
    
    //I2C bus
    inout sda,
    inout scl
    );
    
    //One SCL period is divided into 4 equal steps (bit_phase)
    //0 - SCL low, new SDA value is put on the line
    //1 - SCL goes high
    //2 - SCL high, SDA is sample here
    //3 - SCL goes low, move to next bit
    
    localparam QUARTER_PERIOD_CLKS = SYSTEM_CLK_HZ / (I2C_SCL_HZ*4);
    reg [15:0]  quarter_period_counter;
    wire quarter_tick=(quarter_period_counter==QUARTER_PERIOD_CLKS-1);
    
    always @(posedge clk or posedge reset)
        begin
            if (reset)
                quarter_period_counter<=0;
            else if (quarter_tick)
                quarter_period_counter<=0;
            else
                quarter_period_counter<=quarter_period_counter+1;
        end
        
    reg sda_released;
    reg scl_released;
    
    assign scl = scl_released? 1'bz: 1'b0;
    assign sda = sda_released? 1'bz: 1'b0;
    
    localparam IDLE = 4'd0,
              START =4'd1,
              ADDRESS = 4'd2,
              ADDR_ACK = 4'd3,
              SEND_DATA = 4'd4,
              DATA_ACK = 4'd5,
              RECEIVE_DATA = 4'd6,
              MASTER_NACK = 4'd7,
              STOP = 4'd8;
    
    //Current state registers          
    reg [3:0] state;
    reg [1:0] bit_phase;
    reg [2:0] bit_index;
    reg [7:0] shift_reg;
    reg rw_latched;
    reg [7:0] write_data_latched;
    
    //Next_state registers
    reg [3:0] next_state;
    reg [1:0] bit_phase_next;
    reg [2:0] bit_index_next;
    reg [7:0] shift_reg_next;
    reg rw_latched_next;
    reg [7:0] write_data_latched_next;
    reg [7:0] read_data_next;
    reg busy_next;
    reg done_next;
    reg slave_nack_error_next;
    reg scl_released_next;
    reg sda_released_next;
    
    //while we send a byte the master rives SDA, in every other bit it let go
    wire phase_end = quarter_tick && (bit_phase==2'd3);
    wire master_is_sending = (state==ADDRESS)||(state==SEND_DATA);
    wire master_waits_ack = (state==ADDR_ACK)||(state==DATA_ACK);
    
    always @(posedge clk or posedge reset)
        begin
            if (reset)
                begin
                    state<=IDLE;
                    bit_phase<=0;
                    bit_index<=0;
                    shift_reg<=0;
                    rw_latched<=0;
                    write_data_latched<=0;
                    read_data<=0;
                    busy<=0;
                    done<=0;
                    slave_nack_error<=0;
                    scl_released<=1;
                    sda_released<=1;
                end
            else
                begin
                    state<=next_state;
                    bit_phase<=bit_phase_next;
                    bit_index<=bit_index_next;
                    shift_reg<=shift_reg_next;
                    rw_latched<=rw_latched_next;
                    write_data_latched<=write_data_latched_next;
                    read_data<=read_data_next;
                    busy<=busy_next;
                    done<=done_next;
                    slave_nack_error<=slave_nack_error_next;
                    scl_released<=scl_released_next;
                    sda_released<=sda_released_next;
                end
        end
        
    always @(*)
        begin
            next_state=state;
            bit_phase_next=bit_phase;
            bit_index_next=bit_index;
            
            //phase counter runs on every quarter tick outside IDLE
            if (state!= IDLE && quarter_tick)
                bit_phase_next= bit_phase+1;
            
            case(state)
                
                IDLE: begin
                    if (start)
                        begin
                            bit_phase_next=0;
                            next_state=START;
                        end
                end
                
                START: begin
                    if (phase_end)
                        begin
                            bit_index_next=3'd7;
                            next_state=ADDRESS;
                        end
                end
                
                ADDRESS: begin
                    if (phase_end)
                        begin
                            if (bit_index==0)
                                next_state=ADDR_ACK;
                            else
                                bit_index_next=bit_index-1;
                        end
                end
                
                ADDR_ACK: begin
                    if (phase_end)
                        begin
                            bit_index_next=3'd7;
                            if (slave_nack_error)
                                next_state=STOP;
                            else if (rw_latched)
                                next_state=RECEIVE_DATA;
                            else
                                next_state=SEND_DATA;
                        end
                end
                
                SEND_DATA: begin
                    if (phase_end)
                        begin
                            if (bit_index==0)
                                next_state=DATA_ACK;
                            else
                                bit_index_next=bit_index-1;
                        end
                end
                
                DATA_ACK: begin
                    if (phase_end)
                        next_state=STOP;
                end
                
                RECEIVE_DATA: begin
                    if (phase_end)
                        begin
                            if (bit_index==0)
                                next_state=MASTER_NACK;
                            else
                                bit_index_next=bit_index-1;
                        end
                end
                
                MASTER_NACK: begin
                    if (phase_end)            
                        next_state=STOP;
                end
                
                STOP: begin
                    if (phase_end)
                        next_state=IDLE;
                end
                
                default: next_state=IDLE;
            
            endcase
        end
    
    always @(*)
        begin
            shift_reg_next=shift_reg;
            rw_latched_next=rw_latched;
            write_data_latched_next=write_data_latched;
            read_data_next=read_data;
            busy_next=busy;
            slave_nack_error_next=slave_nack_error;
            scl_released_next=scl_released;
            sda_released_next=sda_released;
            done_next=0;
            
            case(state)
                
                IDLE: begin
                    scl_released_next=1;
                    sda_released_next=1;
                    if (start)
                        begin
                            rw_latched_next=rw;
                            write_data_latched_next=write_data;
                            shift_reg_next={slave_address,rw};
                            slave_nack_error_next=0;
                            busy_next=1;
                        end
                end
                
                START: begin
                    if (quarter_tick)
                        begin
                            case(bit_phase)
                                2'd0: begin
                                    scl_released_next=1;
                                    sda_released_next=1;
                                end
                                2'd1: sda_released_next=0;
                                2'd3: scl_released_next=0;
                            endcase
                        end
                end
                
                STOP: begin
                    if (quarter_tick)
                        begin
                            case(bit_phase)
                                2'd0: begin
                                    scl_released_next=0;
                                    sda_released_next=0;
                                end
                                2'd1: scl_released_next=1;
                                2'd3: begin
                                    sda_released_next=1;
                                    busy_next=0;
                                    done_next=1;
                                end
                            endcase
                        end
                end
                
               ADDRESS, ADDR_ACK, SEND_DATA, DATA_ACK, RECEIVE_DATA, MASTER_NACK: begin
                   if (quarter_tick)
                       begin
                           case (bit_phase)
                               2'd0: begin
                                   scl_released_next=0;
                                   if (state==MASTER_NACK)
                                       sda_released_next=1;
                                   else if (master_is_sending)
                                       sda_released_next=shift_reg[7];
                                   else
                                       sda_released_next=1;
                               end
                               2'd1: scl_released_next=1;
                               2'd2: begin
                                   if (master_waits_ack && sda)
                                       slave_nack_error_next=1;
                                   if (state==RECEIVE_DATA)
                                       shift_reg_next={shift_reg[6:0],sda};
                               end
                               2'd3: begin
                                   scl_released_next=0;
                                   if (master_is_sending)
                                       shift_reg_next={shift_reg[6:0],1'b0};
                                   if (state==ADDR_ACK && !slave_nack_error && !rw_latched)
                                       shift_reg_next=write_data_latched;
                                   if (state==RECEIVE_DATA && bit_index==0)
                                       read_data_next=shift_reg;
                               end
                           endcase
                       end
               end
           
           endcase
       end              
endmodule