`timescale 1ns / 1ps

module i2c_slave #(
    parameter [6:0] ADDRESS= 7'h50
)(
    input clk,
    input reset,
    input [7:0] tx_data,
    output reg [7:0] rx_data,
    output reg rx_valid,
    
    inout sda,
    input scl
    );
    
    //For bringing the bus signals into clk domain
    reg [1:0] scl_sync, sda_sync;
    reg scl_old, sda_old;
    
    always @(posedge clk or posedge reset)
        begin
            if (reset)
                begin
                    scl_sync<=2'b11;
                    sda_sync<=2'b11;
                    scl_old<=1;
                    sda_old<=1;
                end
            else
                begin
                    scl_sync<={scl_sync[0],scl};
                    sda_sync<={sda_sync[0],sda};
                    scl_old<=scl_sync[1];
                    sda_old<=sda_sync[1];
                end
        end
    
    wire scl_in = scl_sync[1];
    wire sda_in = sda_sync[1];
    wire scl_rise = scl_in&~scl_old;
    wire scl_fall = ~scl_in&scl_old;
    wire start_cond = ~sda_in&sda_old & scl_in;
    wire stop_cond = sda_in&~sda_old & scl_in;
    
    reg sda_low;
    assign sda=sda_low?1'b0:1'bz;
    
    localparam IDLE = 3'd0,
               ADDR = 3'd1,
               ADDR_ACK = 3'd2,
               RX = 3'd3,
               RX_ACK = 3'd4,
               TX = 3'd5,
               DONE = 3'd6;
    
    reg [2:0] state;
    reg [3:0] count;
    reg [7:0] shift;
    reg is_read;
    
    reg [2:0] next_state;
    reg [3:0] count_next;
    reg [7:0] shift_next;
    reg is_read_next;
    reg sda_low_next;
    reg [7:0] rx_data_next;
    reg rx_valid_next;
    
    wire addr_ok = (shift[7:1]==ADDRESS);
    
    always @(posedge clk or posedge reset)
        begin
            if (reset)
                begin
                    state<=IDLE;
                    count<=0;
                    shift<=0;
                    is_read<=0;
                    sda_low<=0;
                    rx_data<=0;
                    rx_valid<=0;
                end
            else
                begin
                    state<=next_state;
                    count<=count_next;
                    shift<=shift_next;
                    is_read<=is_read_next;
                    sda_low<=sda_low_next;
                    rx_data<=rx_data_next;
                    rx_valid<=rx_valid_next;
                end
        end
    
    always @(*)
        begin
            next_state=state;
            count_next=count;
            
            if(start_cond)
                begin
                    next_state=ADDR;
                    count_next=0;
                end
            else if (stop_cond)
                begin
                    next_state=IDLE;
                    count_next=0;
                end
            else
                begin
                    case(state)
                        
                        IDLE: ;
                        
                        ADDR: begin
                            if (scl_rise)
                                count_next=count+1;
                            if (scl_fall && count==8)
                                begin
                                    count_next=0;
                                    if (addr_ok)
                                        next_state=ADDR_ACK;
                                    else
                                        next_state=DONE;
                                end
                        end
                        
                        ADDR_ACK: begin
                            if (scl_fall)
                                begin
                                    count_next=0;
                                    if(is_read)
                                        next_state=TX;
                                    else
                                        next_state=RX;
                                end
                        end
                        
                        RX: begin
                            if(scl_rise)
                                count_next=count+1;
                            if (scl_fall && count==8)
                                begin
                                    count_next=0;
                                    next_state=RX_ACK;
                                end
                        end
                        
                        RX_ACK: begin
                            if(scl_fall)
                                next_state=DONE;
                        end
                        
                        TX: begin
                            if (scl_fall)
                                begin
                                    if (count==7)
                                        begin
                                            count_next=0;
                                            next_state=DONE;
                                        end
                                    else
                                        count_next=count+1;
                                end
                        end
                        
                        DONE: ;
                        
                    endcase
                end
        end
    
    always @(*)
        begin
            shift_next=shift;
            is_read_next=is_read;
            sda_low_next=sda_low;
            rx_data_next=rx_data;
            rx_valid_next=0;
            
            if(start_cond || stop_cond)
                sda_low_next=0;
            else
                begin
                    case(state)
                        
                        ADDR: begin
                            if(scl_rise)
                                shift_next={shift[6:0],sda_in};
                            if(scl_fall && count==8)
                                begin
                                    if(addr_ok)
                                        begin
                                            is_read_next=shift[0];
                                            sda_low_next=1;
                                        end
                                    else
                                        sda_low_next=0;
                                end
                        end
                        
                        ADDR_ACK: begin
                            if(scl_fall)
                                begin
                                    if(is_read)
                                        begin
                                            shift_next=tx_data;
                                            sda_low_next=~tx_data[7];
                                        end
                                    else
                                        sda_low_next=0;
                                end
                        end
                        
                        RX: begin
                            if (scl_rise)
                                shift_next={shift[6:0], sda_in};
                            if (scl_fall && count==8)
                                begin
                                    rx_data_next=shift;
                                    rx_valid_next=1;
                                    sda_low_next=1;       //ACK
                                end
                        end
                        
                        RX_ACK: begin
                            if(scl_fall)
                                sda_low_next=0;
                        end
                           
                        TX: begin
                            if (scl_fall)
                                begin
                                    if (count==7)
                                        sda_low_next=0;
                                    else
                                        begin
                                            shift_next={shift[6:0],1'b0};
                                            sda_low_next=~shift[6];
                                        end
                                end
                        end 
                        
                        default: sda_low_next=0;
                    endcase
                end
        end           
                                    
endmodule
