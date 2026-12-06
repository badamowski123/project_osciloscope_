module top_hdmi (
    input  wire       clk_27m,
    output wire       tmds_clk_p,
    output wire       tmds_clk_n,
    output wire [2:0] tmds_d_p,
    output wire [2:0] tmds_d_n
);
    // 1. Generacja zegara serializacji 371.25 MHz (27 MHz * 55 / 4)
    wire clk_serial;
    wire pll_lock;

    rPLL #(
        .FCLKIN           ("27"),
        .IDIV_SEL         (3),          // Dzielenie przez 4
        .FBDIV_SEL        (54),         // Mnozenie przez 55
        .ODIV_SEL         (2),          // VCO = 742.5 MHz
        .DYN_IDIV_SEL     ("false"),
        .DYN_FBDIV_SEL    ("false"),
        .DYN_ODIV_SEL     ("false"),
        .DYN_DA_EN        ("true"),
        .CLKOUT_BYPASS    ("false"),
        .CLKOUTP_BYPASS   ("false"),
        .CLKOUTD_BYPASS   ("false"),
        .CLKOUT_FT_DIR    (1'b1),
        .CLKOUTP_FT_DIR   (1'b1),
        .CLKOUT_DLY_STEP  (0),
        .CLKOUTP_DLY_STEP (0),
        .CLKFB_SEL        ("internal"),
        .CLKOUTD_SRC      ("CLKOUT"),
        .CLKOUTD3_SRC     ("CLKOUT"),
        .DEVICE           ("GW2AR-18C")
    ) u_pll (
        .CLKOUT  (clk_serial),
        .LOCK    (pll_lock),
        .CLKOUTP (),
        .CLKOUTD (),
        .CLKOUTD3(),
        .RESET   (1'b0),
        .RESET_P (1'b0),
        .CLKIN   (clk_27m),
        .CLKFB   (1'b0),
        .FBDSEL  (6'b0),
        .IDSEL   (6'b0),
        .ODSEL   (6'b0),
        .PSDA    (4'b0),
        .DUTYDA  (4'b0),
        .FDLY    (4'b0)
    );

    // 2. Podzial zegara przez 5 -> 74.25 MHz (zegar piksela)
    wire clk_pixel;

    CLKDIV #(
        .DIV_MODE ("5"),
        .GSREN    ("false")
    ) u_clkdiv (
        .CLKOUT (clk_pixel),
        .HCLKIN (clk_serial),
        .RESETN (pll_lock),
        .CALIB  (1'b0)
    );

    // Synchronizacja resetu do domeny zegara piksela
    reg [1:0] rst_sync;
    always @(posedge clk_pixel or negedge pll_lock) begin
        if (!pll_lock) rst_sync <= 2'b11;
        else           rst_sync <= {rst_sync[0], 1'b0};
    end
    wire rst_pixel = rst_sync[1];

    // 3. Generator wideo i pasow testowych
    wire       hsync, vsync, de;
    wire [7:0] r, g, b;

    video_timing u_timing (
        .clk_pixel (clk_pixel),
        .rst       (rst_pixel),
        .hsync     (hsync),
        .vsync     (vsync),
        .de        (de),
        .r         (r),
        .g         (g),
        .b         (b)
    );

    // 4. Trzy kodery TMDS (kanal 0 = B + sync, kanal 1 = G, kanal 2 = R)
    wire [9:0] tmds_ch [0:2];

    tmds_encoder u_enc_b (
        .clk      (clk_pixel),
        .rst      (rst_pixel),
        .data     (b),
        .ctrl     ({vsync, hsync}),
        .de       (de),
        .tmds_out (tmds_ch[0])
    );

    tmds_encoder u_enc_g (
        .clk      (clk_pixel),
        .rst      (rst_pixel),
        .data     (g),
        .ctrl     (2'b00),
        .de       (de),
        .tmds_out (tmds_ch[1])
    );

    tmds_encoder u_enc_r (
        .clk      (clk_pixel),
        .rst      (rst_pixel),
        .data     (r),
        .ctrl     (2'b00),
        .de       (de),
        .tmds_out (tmds_ch[2])
    );

    // 5. Serializacja 10:1 (OSER10) i bufory roznicowe (ELVDS_OBUF)
    wire [2:0] ser_d;
    wire       ser_clk;

    genvar i;
    generate
        for (i = 0; i < 3; i = i + 1) begin : gen_tmds_data
            OSER10 #(
                .GSREN ("false"),
                .LSREN ("true")
            ) u_oser_d (
                .Q     (ser_d[i]),
                .D0    (tmds_ch[i][0]),
                .D1    (tmds_ch[i][1]),
                .D2    (tmds_ch[i][2]),
                .D3    (tmds_ch[i][3]),
                .D4    (tmds_ch[i][4]),
                .D5    (tmds_ch[i][5]),
                .D6    (tmds_ch[i][6]),
                .D7    (tmds_ch[i][7]),
                .D8    (tmds_ch[i][8]),
                .D9    (tmds_ch[i][9]),
                .PCLK  (clk_pixel),
                .FCLK  (clk_serial),
                .RESET (rst_pixel)
            );

            ELVDS_OBUF u_obuf_d (
                .I  (ser_d[i]),
                .O  (tmds_d_p[i]),
                .OB (tmds_d_n[i])
            );
        end
    endgenerate

    // Kanal zegarowy HDMI (staly przebieg 5 zer i 5 jedynek)
    OSER10 #(
        .GSREN ("false"),
        .LSREN ("true")
    ) u_oser_clk (
        .Q     (ser_clk),
        .D0    (1'b1),
        .D1    (1'b1),
        .D2    (1'b1),
        .D3    (1'b1),
        .D4    (1'b1),
        .D5    (1'b0),
        .D6    (1'b0),
        .D7    (1'b0),
        .D8    (1'b0),
        .D9    (1'b0),
        .PCLK  (clk_pixel),
        .FCLK  (clk_serial),
        .RESET (rst_pixel)
    );

    ELVDS_OBUF u_obuf_clk (
        .I  (ser_clk),
        .O  (tmds_clk_p),
        .OB (tmds_clk_n)
    );
    
endmodule