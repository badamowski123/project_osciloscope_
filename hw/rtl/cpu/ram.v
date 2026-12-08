module ram (
    input  wire        clk,
    input  wire        en,
    input  wire [3:0]  wstrb,
    input  wire [11:0] addr,   // numer 32-bitowego słowa (0..4095)
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);
    `ifndef FIRMWARE_HEX
        `define FIRMWARE_HEX "build/fw/firmware.hex"
    `endif

    // 4096 słów x 4 bajty = 16 KB (BSRAM)
    reg [31:0] memory [0:4095];
    initial $readmemh(`FIRMWARE_HEX, memory);

    always @(posedge clk) begin
        if (en) begin
            if (wstrb[0]) memory[addr][ 7: 0] <= wdata[ 7: 0];
            if (wstrb[1]) memory[addr][15: 8] <= wdata[15: 8];
            if (wstrb[2]) memory[addr][23:16] <= wdata[23:16];
            if (wstrb[3]) memory[addr][31:24] <= wdata[31:24];
            rdata <= memory[addr];
        end
    end
endmodule