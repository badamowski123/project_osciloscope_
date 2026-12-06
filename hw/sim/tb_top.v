`timescale 1ns / 1ps

module tb_top;
    reg        clk_27m = 1'b0;
    reg        btn_rst = 1'b1;
    wire [5:0] led;
    wire       tmds_clk_p;
    wire       tmds_clk_n;
    wire [2:0] tmds_d_p;
    wire [2:0] tmds_d_n;

    // Zegar 27 MHz (~37.037 ns okresu)
    always #18.518 clk_27m = ~clk_27m;

    top dut (
        .clk_27m    (clk_27m),
        .btn_rst    (btn_rst),
        .led        (led),
        .tmds_clk_p (tmds_clk_p),
        .tmds_clk_n (tmds_clk_n),
        .tmds_d_p   (tmds_d_p),
        .tmds_d_n   (tmds_d_n)
    );

    initial begin
        $dumpfile("build/sim/tb_top.vcd");
        $dumpvars(0, tb_top);

        // Reset początkowy
        repeat (5) @(posedge clk_27m);
        btn_rst = 1'b0;

        // Czekaj na zwolnienie wewnętrznego resetn (64 cykle) + start CPU i HDMI PLL
        repeat (500) @(posedge clk_27m);

        if (dut.resetn !== 1'b1) begin
            $display("BLAD: resetn nie przeszedl w stan wysoki!");
            $finish_and_return(1);
        end

        if (^led === 1'bx) begin
            $display("BLAD: nieznany stan (X) na wyjsciu led = %b", led);
            $finish_and_return(1);
        end

        if (dut.u_hdmi.pll_lock !== 1'b1) begin
            $display("BLAD: u_hdmi.pll_lock nie osiagnal stanu wysokiego!");
            $finish_and_return(1);
        end

        if ((tmds_clk_p === 1'bx) || (^tmds_d_p === 1'bx)) begin
            $display("BLAD: nieznany stan (X) na wyjsciach TMDS!");
            $finish_and_return(1);
        end

        $display("OK: symulacja zakonczona pomyslnie, led = %b, mem_addr = 0x%08h, pll_lock = %b",
                 led, dut.mem_addr, dut.u_hdmi.pll_lock);
        $finish;
    end
endmodule
