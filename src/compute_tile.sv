`default_nettype none
`timescale 1ns/1ps
module compute_tile #(parameter integer UART_DIV=174)(input wire clk,rst,rx,output wire tx,
    output wire [3:0] leds);
    localparam [31:0] BASE=32'h10004000;
    wire valid,instr,trap,word_access;
    wire [31:0] addr,wd;
    wire [3:0] strb;
    logic ready;
    logic [31:0] rd;
    picorv32 #(.ENABLE_REGS_16_31(0),.ENABLE_COUNTERS(0),.ENABLE_COUNTERS64(0),
        .ENABLE_MUL(0),.ENABLE_FAST_MUL(0),.ENABLE_DIV(0),.ENABLE_IRQ(0),
        .TWO_STAGE_SHIFT(0),.COMPRESSED_ISA(0)) cpu(.clk(clk),.resetn(!rst),.trap(trap),
        .mem_valid(valid),.mem_instr(instr),.mem_ready(ready),.mem_addr(addr),
        .mem_data_word(word_access),.mem_wdata(wd),.mem_wstrb(strb),.mem_rdata(rd),.irq(32'd0),
        .pcpi_wr(1'b0),.pcpi_rd(32'd0),.pcpi_wait(1'b0),.pcpi_ready(1'b0));
    wire [31:0] rom_data;
    boot_rom rom(addr[9:2],rom_data);
    wire rom_sel=addr<1024 && addr[1:0]==0 && strb==0;
    wire io_sel=addr[31:6]==BASE[31:6] && addr[1:0]==0 && !instr;
    wire [3:0] regnum=addr[5:2];
    wire wr=io_sel && strb==4'hf && valid && !rst;
    wire load=io_sel && strb==0 && word_access && valid && !rst;
    reg [7:0] a,b;
    wire cmd_ready,busy,done;
    wire [31:0] result;
    wire [3:0] flags;
    wire [7:0] cycles;
    command_unit commands(clk,rst,wr && regnum==2,wr && regnum==3 && wd[0],
        wd[7:0],a,b,cmd_ready,busy,done,result,flags,cycles);
    wire stream_ready,stream_valid;
    wire [7:0] stream_byte;
    pipeline_top stream(.clk(clk),.rst(rst),.in_data(wd[7:0]),
        .start(wr && regnum==7),.fifo_in_ready(stream_ready),.out_data(stream_byte),
        .out_valid(stream_valid),.out_ready(load && regnum==8));
    wire tx_ready,rx_valid,rx_error;
    wire [7:0] rx_byte;
    tile_uart #(.DIV(UART_DIV)) uart(clk,rst,rx,tx,wr && regnum==9,wd[7:0],tx_ready,
        load && regnum==10 && rx_valid,rx_byte,rx_valid,rx_error);
    reg fault;
    reg [1:0] fw_status;
    logic bad;
    always @* begin
        ready=valid; rd=0;bad=0;
        if(rom_sel) rd=rom_data;
        else if(wr) case(regnum)
            0,1,3,11: ;
            2: ready=cmd_ready;
            7: ready=stream_ready;
            9: ready=tx_ready;
            default: bad=1;
        endcase
        else if(load) case(regnum)
            3: rd={30'd0,busy,done};
            4: rd=result;
            5: rd={28'd0,flags};
            6: rd={24'd0,cycles};
            8: begin ready=stream_valid;rd={24'd0,stream_byte};end
            10: begin ready=rx_valid;rd={24'd0,rx_byte};end
            default: bad=1;
        endcase
        else begin bad=valid; rd=32'h00100073;end
    end
    always @(posedge clk) begin
        if(rst) begin a<=0;b<=0;fault<=0;fw_status<=0;end
        else begin
            if(bad && valid && ready) fault<=1;
            if(wr && ready) case(regnum)
                0:a<=wd[7:0];
                1:b<=wd[7:0];
                11:fw_status<=wd[1:0];
                default:;
            endcase
        end
    end
    assign leds={trap|fault|fw_status[1],flags[3]|rx_error,done,fw_status[0]};
endmodule
`default_nettype wire
