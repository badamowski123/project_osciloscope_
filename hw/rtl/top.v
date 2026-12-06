module top (
    input  wire       clk_27m,    // Zegar 27 MHz (pin 4)
    input  wire       btn_rst,    // Przycisk S1 (pin 88, aktywny stanem wysokim)
    output wire [5:0] led,        // Diody LED0-LED5 (piny 15-20, aktywne stanem niskim)
    output wire       tmds_clk_p, // HDMI TMDS zegar + (pin 33)
    output wire       tmds_clk_n, // HDMI TMDS zegar - (pin 34)
    output wire [2:0] tmds_d_p,   // HDMI TMDS dane + (piny 35, 37, 39)
    output wire [2:0] tmds_d_n    // HDMI TMDS dane - (piny 36, 38, 40)
);
    // Generator Power-on Reset + obsługa przycisku S1
    // PicoRV32 wymaga aktywnego stanu niskiego na resetn przy starcie
    reg [5:0] reset_cnt = 6'd0;
    wire resetn = &reset_cnt;

    always @(posedge clk_27m) begin
        if (btn_rst)
            reset_cnt <= 6'd0;
        else if (!resetn)
            reset_cnt <= reset_cnt + 6'd1;
    end

    // Sygnały magistrali pamięci PicoRV32
    wire        mem_valid;
    wire        mem_instr;
    reg         mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [3:0]  mem_wstrb;
    wire [31:0] mem_rdata;

    picorv32 #(
        .ENABLE_COUNTERS(1),
        .ENABLE_MUL(1),
        .ENABLE_DIV(1),
        .ENABLE_IRQ(0),
        .PROGADDR_RESET(32'h0000_0000)
    ) u_cpu (
        .clk        (clk_27m),
        .resetn     (resetn),
        .mem_valid  (mem_valid),
        .mem_instr  (mem_instr),
        .mem_ready  (mem_ready),
        .mem_addr   (mem_addr),
        .mem_wdata  (mem_wdata),
        .mem_wstrb  (mem_wstrb),
        .mem_rdata  (mem_rdata),
        .pcpi_wr    (1'b0),
        .pcpi_rd    (32'd0),
        .pcpi_wait  (1'b0),
        .pcpi_ready (1'b0),
        .irq        (32'd0)
    );

    // Dekodowanie adresów: 16 KB RAM (0x0000_0000 - 0x0000_3FFF) oraz LED (0x1000_0000)
    `include "include/mmap.vh"
    localparam MEM_WORDS = 4096;
    wire is_ram = (mem_addr < (MEM_WORDS * 4));
    wire is_led = (mem_addr == MMIO_LED_ADDR);

    // Pamięć BSRAM (osobny blok zapewnia poprawną inferencję w Gowin EDA)
    `ifndef FIRMWARE_HEX
        `define FIRMWARE_HEX "build/fw/firmware.hex"
    `endif
    reg [31:0] memory [0:MEM_WORDS-1];
    initial $readmemh(`FIRMWARE_HEX, memory);

    reg [31:0] ram_rdata;
    wire ram_en = mem_valid && !mem_ready && is_ram;

    always @(posedge clk_27m) begin
        if (ram_en) begin
            if (mem_wstrb[0]) memory[mem_addr[13:2]][ 7: 0] <= mem_wdata[ 7: 0];
            if (mem_wstrb[1]) memory[mem_addr[13:2]][15: 8] <= mem_wdata[15: 8];
            if (mem_wstrb[2]) memory[mem_addr[13:2]][23:16] <= mem_wdata[23:16];
            if (mem_wstrb[3]) memory[mem_addr[13:2]][31:24] <= mem_wdata[31:24];
            ram_rdata <= memory[mem_addr[13:2]];
        end
    end

    // Obsługa peryferiów MMIO i sygnału mem_ready
    reg [5:0]  led_reg = 6'b000000;
    reg [31:0] io_rdata;

    assign led = ~led_reg; // Inwersja: stan 0 zapala diody na Tang Nano 20K
    assign mem_rdata = is_ram ? ram_rdata : io_rdata;

    always @(posedge clk_27m) begin
        mem_ready <= 1'b0;
        if (mem_valid && !mem_ready) begin
            mem_ready <= 1'b1;
            if (is_led) begin
                if (mem_wstrb[0]) led_reg <= mem_wdata[5:0];
                io_rdata <= {26'd0, led_reg};
            end else begin
                io_rdata <= 32'h0;
            end
        end
    end

    // Podsystem wyjścia wideo HDMI (1280x720@60Hz)
    top_hdmi u_hdmi (
        .clk_27m    (clk_27m),
        .tmds_clk_p (tmds_clk_p),
        .tmds_clk_n (tmds_clk_n),
        .tmds_d_p   (tmds_d_p),
        .tmds_d_n   (tmds_d_n)
    );
endmodule
