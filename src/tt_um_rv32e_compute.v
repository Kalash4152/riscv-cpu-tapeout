`default_nettype none
`timescale 1ns/1ps
module tt_um_rv32e_compute(input wire [7:0] ui_in, output wire [7:0] uo_out,
    input wire [7:0] uio_in, output wire [7:0] uio_out, output wire [7:0] uio_oe,
    input wire ena,clk,rst_n);
    wire tx;
    wire [3:0] status;
    reg [1:0] release_pipe;
    always @(posedge clk or negedge rst_n)
        if(!rst_n) release_pipe <= 2'b11;
        else if (!ena) release_pipe <= 2'b11;
        else release_pipe <= {release_pipe[0],1'b0};
    compute_tile tile(clk,release_pipe[1],ui_in[1],tx,status);
    assign uo_out={3'b0,status[0],status[3],status[2],status[1],tx};
    assign uio_out=8'b0;
    assign uio_oe=8'b0;
endmodule
`default_nettype wire
