module video_timing (
    input  wire       clk_pixel,
    input  wire       rst,
    output reg        hsync,
    output reg        vsync,
    output reg        de,
    output reg  [7:0] r,
    output reg  [7:0] g,
    output reg  [7:0] b
);
    // Parametry czasowe dla 1280x720 @ 60Hz (zegar piksela 74.25 MHz) | f = Vtotal x Htotal x refreshrate | |-------------------H_ACTIVE------------------------||------H_FP------||---H_SYNC---||--------H_BP--------|
    localparam H_ACTIVE = 1280;
    localparam H_FP     = 110;
    localparam H_SYNC   = 40;
    localparam H_BP     = 220;
    localparam H_TOTAL  = H_ACTIVE + H_FP + H_SYNC + H_BP; // 1650

    localparam V_ACTIVE = 720;
    localparam V_FP     = 5;
    localparam V_SYNC   = 5;
    localparam V_BP     = 20;
    localparam V_TOTAL  = V_ACTIVE + V_FP + V_SYNC + V_BP; // 750

    reg [11:0] h_cnt;
    reg [10:0] v_cnt;

    // Liczniki pozycji piksela (X, Y)
    always @(posedge clk_pixel) begin
        if (rst) begin
            h_cnt <= 12'd0;
            v_cnt <= 11'd0;
        end else if (h_cnt == H_TOTAL - 1) begin                                            // Jeżeli h_cnt osiągnie max -> zeruje się i zwieksza v_cnt o '1'
            h_cnt <= 12'd0;
            v_cnt <= (v_cnt == V_TOTAL - 1) ? 11'd0 : (v_cnt + 11'd1);                      // Jeżeli v_cnt osiągnie max -> oba liczniki zerują się / Standardowo -> inkrementacja v_cnt
        end else begin
            h_cnt <= h_cnt + 12'd1;                                                         // Inkrementacja h_cnt
        end
    end


    // Generacja sygnałów sterujacych
    always @(posedge clk_pixel) begin
        if (rst) begin
            hsync <= 1'b0;
            vsync <= 1'b0;
            de    <= 1'b0;
            r     <= 8'd0;
            g     <= 8'd0;
            b     <= 8'd0;
        end else begin
            de    <= (h_cnt < H_ACTIVE) && (v_cnt < V_ACTIVE);
            hsync <= (h_cnt >= H_ACTIVE + H_FP) && (h_cnt < H_ACTIVE + H_FP + H_SYNC);      // H_SYNC timeframe
            vsync <= (v_cnt >= V_ACTIVE + V_FP) && (v_cnt < V_ACTIVE + V_FP + V_SYNC);      // V_SYNC timeframe

            if (h_cnt < 160)       {r, g, b} <= 24'hFF_FF_FF; // Bialy
            else if (h_cnt < 320)  {r, g, b} <= 24'hFF_FF_00; // Zolty
            else if (h_cnt < 480)  {r, g, b} <= 24'h00_FF_FF; // Cyjan
            else if (h_cnt < 640)  {r, g, b} <= 24'h00_FF_00; // Zielony
            else if (h_cnt < 800)  {r, g, b} <= 24'hFF_00_FF; // Magenta
            else if (h_cnt < 960)  {r, g, b} <= 24'hFF_00_00; // Czerwony
            else if (h_cnt < 1120) {r, g, b} <= 24'h00_00_FF; // Niebieski
            else                   {r, g, b} <= 24'h00_00_00; // Czarny
 
        end
    end
endmodule