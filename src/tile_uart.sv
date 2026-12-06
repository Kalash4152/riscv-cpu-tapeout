`default_nettype none
`timescale 1ns/1ps
module tile_uart #(parameter integer DIV=174)(input wire clk,rst,rx,output wire tx,
    input wire tx_push,input wire [7:0] tx_byte,output wire tx_ready,
    input wire rx_pop,output reg [7:0] rx_byte,output reg rx_valid,output reg rx_error);
    localparam W=$clog2(DIV+1);
    reg [9:0] shift;
    reg [3:0] tx_left;
    reg [W-1:0] tx_timer;
    assign tx_ready=tx_left==0;
    assign tx=tx_ready ? 1'b1 : shift[0];
    always @(posedge clk) begin
        if(rst) begin tx_left<=0;tx_timer<=0;shift<='1;end
        else if(tx_ready && tx_push) begin
            shift<={1'b1,tx_byte,1'b0};tx_left<=10;tx_timer<=DIV-1;
        end else if(!tx_ready) begin
            if(tx_timer==0) begin shift<={1'b1,shift[9:1]};tx_left<=tx_left-1'b1;tx_timer<=DIV-1;end
            else tx_timer<=tx_timer-1'b1;
        end
    end
    (* ASYNC_REG="TRUE" *) reg rx_meta=1,rx_sync=1;
    always @(posedge clk) begin rx_meta<=rx;rx_sync<=rx_meta;end
    reg [3:0] sample;
    reg [W-1:0] rx_timer;
    reg [7:0] buffer_q;
    always @(posedge clk) begin
        if(rst) begin sample<=0;rx_timer<=0;buffer_q<=0;rx_valid<=0;rx_byte<=0;rx_error<=0;end
        else begin
            if(rx_pop) rx_valid<=0;
            if(sample==0) begin
                if(!rx_sync) begin sample<=1;rx_timer<=DIV/2-1;end
            end else if(rx_timer!=0) rx_timer<=rx_timer-1'b1;
            else begin
                rx_timer<=DIV-1;
                case(sample)
                1: sample<=rx_sync ? 0 : 2;
                10: begin
                    sample<=0;
                    if(rx_sync && (!rx_valid || rx_pop)) begin rx_byte<=buffer_q;rx_valid<=1;rx_error<=0;end
                    else rx_error<=1;
                end
                default: begin buffer_q<={rx_sync,buffer_q[7:1]};sample<=sample+1'b1;end
                endcase
            end
        end
    end
endmodule
`default_nettype wire
