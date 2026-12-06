`timescale 1ns / 1ps

// Proste modele symulacyjne prymitywów Gowin FPGA dla Icarus Verilog (nie są syntezowane).

module rPLL #(
    parameter FCLKIN           = "27",
    parameter IDIV_SEL         = 0,
    parameter FBDIV_SEL        = 0,
    parameter ODIV_SEL         = 2,
    parameter DYN_IDIV_SEL     = "false",
    parameter DYN_FBDIV_SEL    = "false",
    parameter DYN_ODIV_SEL     = "false",
    parameter DYN_DA_EN        = "false",
    parameter CLKOUT_BYPASS    = "false",
    parameter CLKOUTP_BYPASS   = "false",
    parameter CLKOUTD_BYPASS   = "false",
    parameter CLKOUT_FT_DIR    = 1'b1,
    parameter CLKOUTP_FT_DIR   = 1'b1,
    parameter CLKOUT_DLY_STEP  = 0,
    parameter CLKOUTP_DLY_STEP = 0,
    parameter CLKFB_SEL        = "internal",
    parameter CLKOUTD_SRC      = "CLKOUT",
    parameter CLKOUTD3_SRC     = "CLKOUT",
    parameter DEVICE           = "GW2AR-18C"
) (
    output reg        CLKOUT,
    output reg        LOCK,
    output wire       CLKOUTP,
    output wire       CLKOUTD,
    output wire       CLKOUTD3,
    input  wire       RESET,
    input  wire       RESET_P,
    input  wire       CLKIN,
    input  wire       CLKFB,
    input  wire [5:0] FBDSEL,
    input  wire [5:0] IDSEL,
    input  wire [5:0] ODSEL,
    input  wire [3:0] PSDA,
    input  wire [3:0] DUTYDA,
    input  wire [3:0] FDLY
);
    realtime last_edge_t = 0.0;
    realtime clkin_period = 0.0;
    realtime half_out = 0.0;
    integer  clkin_cnt = 0;

    assign CLKOUTP  = CLKOUT;
    assign CLKOUTD  = 1'b0;
    assign CLKOUTD3 = 1'b0;

    initial begin
        CLKOUT = 1'b0;
        LOCK   = 1'b0;
    end

    always @(posedge CLKIN or posedge RESET or posedge RESET_P) begin
        if (RESET || RESET_P) begin
            clkin_cnt    = 0;
            clkin_period = 0.0;
            half_out     = 0.0;
            LOCK         <= 1'b0;
        end else begin
            if (last_edge_t > 0.0) begin
                clkin_period = $realtime - last_edge_t;
                half_out     = clkin_period * (IDIV_SEL + 1.0) / (2.0 * (FBDIV_SEL + 1.0));
            end
            last_edge_t = $realtime;
            clkin_cnt   = clkin_cnt + 1;
            if (clkin_cnt >= 4 && half_out > 0.0)
                LOCK <= 1'b1;
        end
    end

    always begin
        if (LOCK && half_out > 0.0) begin
            #(half_out);
            if (LOCK)
                CLKOUT = ~CLKOUT;
        end else begin
            CLKOUT = 1'b0;
            @(posedge LOCK);
        end
    end
endmodule

module CLKDIV #(
    parameter DIV_MODE = "5",
    parameter GSREN    = "false"
) (
    output reg  CLKOUT,
    input  wire HCLKIN,
    input  wire RESETN,
    input  wire CALIB
);
    localparam integer DIV_N = (DIV_MODE == "2") ? 2 :
                               (DIV_MODE == "4") ? 4 :
                               (DIV_MODE == "8") ? 8 : 5;
    integer cnt = 0;

    initial CLKOUT = 1'b0;

    always @(posedge HCLKIN or negedge RESETN) begin
        if (!RESETN) begin
            cnt    <= 0;
            CLKOUT <= 1'b0;
        end else begin
            if (cnt == DIV_N - 1)
                cnt <= 0;
            else
                cnt <= cnt + 1;
            CLKOUT <= (cnt < (DIV_N / 2));
        end
    end
endmodule

module OSER10 #(
    parameter GSREN = "false",
    parameter LSREN = "true"
) (
    output reg  Q,
    input  wire D0,
    input  wire D1,
    input  wire D2,
    input  wire D3,
    input  wire D4,
    input  wire D5,
    input  wire D6,
    input  wire D7,
    input  wire D8,
    input  wire D9,
    input  wire PCLK,
    input  wire FCLK,
    input  wire RESET
);
    reg [9:0] pdata = 10'd0;
    reg [9:0] shift_reg = 10'd0;
    integer   bit_idx = 0;

    initial Q = 1'b0;

    always @(posedge PCLK or posedge RESET) begin
        if (RESET)
            pdata <= 10'd0;
        else
            pdata <= {D9, D8, D7, D6, D5, D4, D3, D2, D1, D0};
    end

    always @(posedge FCLK or negedge FCLK or posedge RESET) begin
        if (RESET) begin
            bit_idx   <= 0;
            shift_reg <= 10'd0;
            Q         <= 1'b0;
        end else if (bit_idx == 0) begin
            Q         <= pdata[0];
            shift_reg <= {1'b0, pdata[9:1]};
            bit_idx   <= 1;
        end else begin
            Q         <= shift_reg[0];
            shift_reg <= {1'b0, shift_reg[9:1]};
            bit_idx   <= (bit_idx == 9) ? 0 : (bit_idx + 1);
        end
    end
endmodule

module ELVDS_OBUF (
    input  wire I,
    output wire O,
    output wire OB
);
    assign O  = I;
    assign OB = ~I;
endmodule
