module tmds_encoder (
    input  wire       clk,      // Zegar piksela (74,25MHz)
    input  wire       rst,      
    input  wire [7:0] data,     // Wartość składowej koloru
    input  wire [1:0] ctrl,     // Kanał 0: {vsync, hsync}, kanaly 1 i 2: 2'b00
    input  wire       de,       // Data Enable ('1' - obraz aktywny | '0' - wygaszenie)
    output reg  [9:0] tmds_out  // Zakodowane wyjście
);
    // Etap 1: minimalizacja przejść (XOR lub XNOR)
    wire [3:0] n1_d = data[0] + data[1] + data[2] + data[3]
                    + data[4] + data[5] + data[6] + data[7];                                      // Ilość '1'
    wire use_xnor = (n1_d > 4'd4) || (n1_d == 4'd4 && data[0] == 1'b0);                           // Jeżeli warunki zachodzą wybierany XNOR jeżeli nie XOR

    wire [8:0] q_m;                                                                               // Kodowanie (XOR wartości poprzednio zakodowanej z aktualną )
    assign q_m[0] = data[0];
    assign q_m[1] = use_xnor ? ~(q_m[0] ^ data[1]) : (q_m[0] ^ data[1]);
    assign q_m[2] = use_xnor ? ~(q_m[1] ^ data[2]) : (q_m[1] ^ data[2]);
    assign q_m[3] = use_xnor ? ~(q_m[2] ^ data[3]) : (q_m[2] ^ data[3]);
    assign q_m[4] = use_xnor ? ~(q_m[3] ^ data[4]) : (q_m[3] ^ data[4]);
    assign q_m[5] = use_xnor ? ~(q_m[4] ^ data[5]) : (q_m[4] ^ data[5]);
    assign q_m[6] = use_xnor ? ~(q_m[5] ^ data[6]) : (q_m[5] ^ data[6]);
    assign q_m[7] = use_xnor ? ~(q_m[6] ^ data[7]) : (q_m[6] ^ data[7]);
    assign q_m[8] = ~use_xnor;                                                                     // '1' = XOR | '0' = XNOR

    // Etap 2: bilans składowej stałej
    wire [3:0] n1_qm = q_m[0] + q_m[1] + q_m[2] + q_m[3]
                     + q_m[4] + q_m[5] + q_m[6] + q_m[7];
    wire signed [5:0] diff = $signed({1'b0, n1_qm, 1'b0}) - 6'sd8;                                 // Różnica (liczba jedynek - liczba zer) = 2 * n1_qm - 8

    reg signed [5:0] cnt;                                                                           // Definicja licznika dysproporcji

    always @(posedge clk) begin
        if (rst) begin
            cnt      <= 6'sd0;
            tmds_out <= 10'b1101010100;
        end else if (!de) begin
            cnt <= 6'sd0;
            case (ctrl)
                2'b00:   tmds_out <= 10'b1101010100;
                2'b01:   tmds_out <= 10'b0010101011;
                2'b10:   tmds_out <= 10'b0101010100;
                default: tmds_out <= 10'b1010101011;
            endcase
        end else begin
            if ((cnt == 6'sd0) || (diff == 6'sd0)) begin                                         // Linia lub słowo w równowadze
                tmds_out <= {~q_m[8], q_m[8], (q_m[8] ? q_m[7:0] : ~q_m[7:0])};
                cnt      <= q_m[8] ? (cnt + diff) : (cnt - diff);
            end else if ((cnt > 6'sd0 && diff > 6'sd0) || (cnt < 6'sd0 && diff < 6'sd0)) begin  // Błąd przy zgodnych znakach (cnt + (q_m[8] ? 2 : 0) - diff)
                tmds_out <= {1'b1, q_m[8], ~q_m[7:0]};
                cnt      <= cnt + (q_m[8] ? 6'sd2 : 6'sd0) - diff;
            end else begin                                                                      // Błąd przy odwrotnych znakach (cnt - (q_m[8] ? 0 : 2) + diff)
                tmds_out <= {1'b0, q_m[8], q_m[7:0]};
                cnt      <= cnt - (q_m[8] ? 6'sd0 : 6'sd2) + diff;
            end
        end
    end
endmodule