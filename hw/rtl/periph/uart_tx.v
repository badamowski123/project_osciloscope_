module uart_tx (
input wire          clk_27m,
input wire          resetn,
input wire          tx_start,
input wire  [7:0]   tx_data,
output wire         tx_busy,
output reg          uart_tx
);

parameter CLK_FREQ = 27_000_000;
parameter BAUD_RATE = 115_200;
localparam BAUD_DIV = (CLK_FREQ + (BAUD_RATE/2))/BAUD_RATE;     // 234

localparam IDLE = 2'd0;
localparam START = 2'd1;
localparam DATA = 2'd2;
localparam STOP = 2'd3;

reg [1:0] state;                                                // Przechowuje w którym stanie aktualnie znajduje się system (IDLE|START|DATA|STOP)
reg [15:0] baud_cnt;                                            // Odlicza czas trwania jednego bitu
reg [2:0] bit_idx;                                              // Liczy aktualnie przesyłany bit
reg [7:0] tx_shift;                                             // Rejestr przesuwny przechowujący bajt podczas wysyłania

always @(posedge clk_27m) begin
    if (!resetn) begin
        state <= IDLE;
        uart_tx <= 1'b1;
        baud_cnt <= 16'b0;
        bit_idx <= 3'b0;
        tx_shift <= 8'b0;
    end else begin
        if (state == IDLE) begin
            uart_tx <= 1'b1;
                if (tx_start) begin
                    tx_shift <= tx_data;
                    baud_cnt <= (BAUD_DIV-1);
                    uart_tx <= 1'b0;
                    state <= START;
                end
        end else if (state == START) begin
            if (baud_cnt > 0) begin
                baud_cnt <= baud_cnt - 16'd1;
            end else if (baud_cnt == 16'd0) begin
                baud_cnt <= (BAUD_DIV-1);
                bit_idx <= 3'd0;
                uart_tx <= tx_shift[0];
                state <= DATA;
            end 
        end else if (state == DATA) begin
            if (baud_cnt > 0) begin
                baud_cnt <= baud_cnt - 16'd1;
            end else if (baud_cnt == 16'd0) begin
                baud_cnt <= (BAUD_DIV-1);
                if (bit_idx == 3'd7) begin
                    uart_tx <= 1'b1;
                    state <= STOP;
                end else begin
                    bit_idx <= bit_idx + 3'd1;
                    tx_shift <= {1'b0, tx_shift[7:1]};
                    uart_tx <= tx_shift[1];
                end
            end
        end else begin
            if (baud_cnt > 0) begin
                baud_cnt <= baud_cnt - 16'd1;
            end else if (baud_cnt == 16'd0) begin
                state <= IDLE;
            end
        end
    end
end

assign tx_busy = (state != IDLE);

endmodule