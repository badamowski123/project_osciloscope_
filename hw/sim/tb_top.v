`timescale 1ns / 1ps

module tb_top;
    reg clk = 1'b0;
    reg btn_rst = 1'b1;
    wire [5:0] led;

    // Zegar 27 MHz (~37.037 ns okresu)
    always #18.518 clk = ~clk;

    top dut (
        .clk     (clk),
        .btn_rst (btn_rst),
        .led     (led)
    );

    initial begin
        $dumpfile("build/sim/tb_top.vcd");
        $dumpvars(0, tb_top);

        // Reset początkowy
        repeat (5) @(posedge clk);
        btn_rst = 1'b0;

        // Czekaj na zwolnienie wewnętrznego resetn (64 cykle) + wykonanie pierwszych instrukcji
        repeat (500) @(posedge clk);

        if (dut.resetn !== 1'b1) begin
            $display("BLAD: resetn nie przeszedl w stan wysoki!");
            $finish_and_return(1);
        end

        if (^led === 1'bx) begin
            $display("BLAD: nieznany stan (X) na wyjsciu led = %b", led);
            $finish_and_return(1);
        end

        $display("OK: symulacja zakonczona pomyslnie, led = %b, mem_addr = 0x%08h", led, dut.mem_addr);
        $finish;
    end
endmodule
