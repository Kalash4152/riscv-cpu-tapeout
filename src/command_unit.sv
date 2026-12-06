`default_nettype none
`timescale 1ns/1ps
module command_unit(input wire clk,rst,start,ack,input wire [7:0] command,a,b,
    output logic ready,busy,done,output logic [31:0] result,output logic [3:0] flags,
    output logic [7:0] cycles);
    localparam BOOTH=7'd9, MAC=7'd10, CLEAR=7'd11;
    wire [6:0] op=command[6:0];
    wire use_booth=op==BOOTH || op==MAC;
    wire alu_ready,alu_valid,booth_ready,booth_valid;
    wire [15:0] alu_y,product;
    wire [31:0] acc;
    wire [3:0] alu_flags;
    reg [6:0] active;
    reg accumulator_sign;
    wire mac_overflow = (accumulator_sign == product[15]) && (acc[31] != accumulator_sign);
    assign ready=!rst && !busy && (use_booth ? booth_ready : alu_ready);
    wire accept=start && ready;
    ALU arithmetic(.clk(clk),.rst(rst),.rev_mode(command[7]),.rs_opcode({1'b0,op}),
        .rs_a(a),.rs_b(b),.vin(accept && !use_booth && op!=CLEAR),.ready(alu_ready),
        .Y(alu_y),.valid_out(alu_valid),.flg_v(alu_flags[3]),.flg_si(alu_flags[2]),
        .flg_c(alu_flags[1]),.flg_z(alu_flags[0]));
    mac_shared signed_engine(.clk(clk),.rst(rst),.cycle_enable(accept && use_booth),
        .A(a),.B(b),.accumulate(op==MAC),.clear(accept && op==CLEAR),.mac_out(acc),
        .product(product),.vout(booth_valid),.ready(booth_ready));
    always @(posedge clk) begin
        if(rst) begin
            accumulator_sign<=0; busy<=0; done<=0; active<=0; result<=0; flags<=0; cycles<=0;
        end else begin
            if(ack) done<=0;
            if(accept) begin accumulator_sign<=acc[31];busy<=1;done<=0;cycles<=0;active<=op; end
            if(busy) begin
                cycles<=cycles+1'b1;
                if(active==CLEAR || booth_valid || alu_valid) begin
                    busy<=0;done<=1;
                    case(active)
                    CLEAR: begin result<=0; flags<=1; end
                    MAC: begin result<=acc; flags<={mac_overflow,acc[31],1'b0,acc==0}; end
                    BOOTH: begin result<={16'd0,product};flags<={1'b0,product[15],1'b0,product==0}; end
                    default: begin result<={16'd0,alu_y};flags<=alu_flags; end
                    endcase
                end
            end
        end
    end
endmodule
`default_nettype wire
