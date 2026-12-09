module top (
    input  wire         clk_27m,    // Zegar 27 MHz (pin 4)
    input  wire         btn_rst,    // Przycisk S1 (pin 88, aktywny stanem wysokim)
    output wire [5:0]   led,        // Diody LED0-LED5 (piny 15-20, aktywne stanem niskim)
    output wire         tmds_clk_p, // HDMI TMDS zegar + (pin 33)
    output wire         tmds_clk_n, // HDMI TMDS zegar - (pin 34)
    output wire [2:0]   tmds_d_p,   // HDMI TMDS dane + (piny 35, 37, 39)
    output wire [2:0]   tmds_d_n,   // HDMI TMDS dane - (piny 36, 38, 40)
    output wire         uart_tx     // Fizyczne połączenie z uart_tx gniazda usb
);
    // Generator Power-on Reset + obsługa przycisku S1 -------------------------------------------
    reg [5:0] reset_cnt = 6'd0;
    wire resetn = &reset_cnt;

    always @(posedge clk_27m) begin
        if (btn_rst)
            reset_cnt <= 6'd0;
        else if (!resetn)
            reset_cnt <= reset_cnt + 6'd1;
    end

    // Instancja PicoRV32 -----------------------------------------------------------------------
    wire        mem_valid;
    wire        mem_instr;
    reg         mem_ready;
    wire [31:0] mem_addr;
    wire [31:0] mem_wdata;
    wire [ 3:0] mem_wstrb;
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
        .mem_valid  (mem_valid),        // rv32 zgłasza żądanie dostepu do pamięci 
        .mem_instr  (mem_instr),
        .mem_ready  (mem_ready),        // Urządzenie odpowiada po wykonaniu pracy zleconej przez rv32
        .mem_addr   (mem_addr),         // Wiązka wychodząca z rv32 wskazująca na adres bajtowy
        .mem_wdata  (mem_wdata),        // 32 bitowa wiązka danych do zapisu (CPU -> FPGA)
        .mem_wstrb  (mem_wstrb),        // 4 bitowa maska zapisu wybiera, który bajt będziemy zapisywać (lub odczyt | mem_wstrb == 4'd0)
        .mem_rdata  (mem_rdata),        // 32 bitowy rejestr wyjściowy pamięci przechowujący całe odczytane słowo (mem_rdata = is_ram ? ram_rdata : io_rdata | W procesorze odczyt RAM albo IO)
        .pcpi_wr    (1'b0),
        .pcpi_rd    (32'd0),
        .pcpi_wait  (1'b0),
        .pcpi_ready (1'b0),
        .irq        (32'd0)
    );

    // Dekodowanie adresów: 16 KB RAM (0x0000_0000 - 0x0000_3FFF) oraz peryferia MMIO --------
    `include "include/mmap.vh"

    wire is_ram         = (mem_addr < RAM_SIZE);                                       // 0x0000_0000 - 0x0000_3FFF (16 KB)
    wire is_led         = (mem_addr == MMIO_LED_ADDR);
    wire is_uart_data   = (mem_addr == MMIO_UART_DATA_ADDR);
    wire is_uart_status = (mem_addr == MMIO_UART_STATUS_ADDR);

    // PAMIĘĆ RAM (16 KB = 4096 słów po 32 bity) ---------------------------------------------
    wire [31:0] ram_rdata;
    wire        ram_en = mem_valid && !mem_ready && is_ram;

    ram u_ram (
        .clk   (clk_27m),
        .en    (ram_en),
        .wstrb (mem_wstrb),
        .addr  (mem_addr[13:2]),
        .wdata (mem_wdata),
        .rdata (ram_rdata)
    );

    // BLOK UART -------------------------------------------------------------------------------

    wire uart_tx_busy;
    wire uart_tx_start = mem_valid && !mem_ready && is_uart_data && mem_wstrb[0];       // Wzorzec: odrozniamy zapis (mem_wstrb[0]) od odczytu!

    uart_tx u_uart (
        .clk_27m(clk_27m),
        .resetn(resetn),
        .uart_tx(uart_tx),
        .tx_start(uart_tx_start),
        .tx_data(mem_wdata[7:0]),
        .tx_busy(uart_tx_busy)
    );

    // Podsystem wyjścia wideo HDMI (1280x720@60Hz) --------------------------------------------
    top_hdmi u_hdmi (
        .clk_27m    (clk_27m),
        .tmds_clk_p (tmds_clk_p),
        .tmds_clk_n (tmds_clk_n),
        .tmds_d_p   (tmds_d_p),
        .tmds_d_n   (tmds_d_n)
    );

    // Obsługa peryferiów MMIO i sygnału mem_ready ---------------------------------------------
    reg [5:0]  led_reg = 6'b000000;
    reg [31:0] io_rdata;

    assign led = ~led_reg;                                                          // Inwersja: stan 0 zapala diody na Tang Nano 20K
    assign mem_rdata = is_ram ? ram_rdata : io_rdata;                               // Wybiera między dostępem ram a portami IO

    always @(posedge clk_27m) begin
        mem_ready <= 1'b0;

        if (mem_valid && !mem_ready) begin
            mem_ready <= 1'b1;

            if (is_led) begin
                if (mem_wstrb[0]) led_reg <= mem_wdata[5:0];                        // aktualizacja led_reg
                io_rdata <= {26'd0, led_reg};                                       // io_rdata -> status diod

            end else if (uart_tx_status) io_rdata <= {31'd0, uart_tx_busy};           // io_rdata -> status tx

                else io_rdata <= 32'h0;                                             // io_rdata -> czyste

        end
    end

    // -----------------------------------------------------------------------------------------

endmodule
