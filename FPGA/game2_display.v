`timescale 1ns / 1ps
module game2_display(
    input clk, rst_n,
    input [9:0] x, y,
    output [8:0] map_addr,
    input [2:0] tile,
    input [4:0] pac_x, pac_y,
    input [4:0] ghost0_x, ghost0_y, ghost1_x, ghost1_y,
    input [4:0] ghost2_x, ghost2_y, ghost3_x, ghost3_y,
    input [1:0] direction,
    input started, game_over, won, map_ready,
    output reg [11:0] pixel
);
    wire [8:0] dx = x - 10'd110;
    wire [8:0] dy = y - 10'd30;
    wire [4:0] col = dx / 9'd20;
    wire [4:0] row = dy / 9'd20;
    reg [4:0] col_first, row_first;
    assign map_addr = row_first * 9'd21 + col_first;

    reg [2:0] sub_x, sub_y;
    reg board_pixel, pac_here, g0_here, g1_here, g2_here, g3_here;
    reg [1:0] pac_direction;
    reg text_pixel;
    reg [7:0] text_char;
    reg [2:0] text_x, text_y;
    reg [2:0] sub_x_first, sub_y_first;
    reg board_first, pac_first, g0_first, g1_first, g2_first, g3_first;
    reg [1:0] direction_first;
    reg text_first;
    reg [7:0] char_first;
    reg [2:0] text_x_first, text_y_first;
    wire [9:0] text_offset = x - 10'd260;
    wire [3:0] text_index = text_offset / 10'd12;
    wire [79:0] message = game_over ? "GAME OVER " :
                          won ? "YOU WIN   " :
                          started ? "          " : "READY     ";

    function [34:0] glyph;
        input [7:0] ch;
        begin
            case (ch)
                "A": glyph = 35'b01110_10001_10001_11111_10001_10001_10001;
                "D": glyph = 35'b11110_10001_10001_10001_10001_10001_11110;
                "E": glyph = 35'b11111_10000_10000_11110_10000_10000_11111;
                "G": glyph = 35'b01111_10000_10000_10111_10001_10001_01111;
                "I": glyph = 35'b11111_00100_00100_00100_00100_00100_11111;
                "M": glyph = 35'b10001_11011_10101_10101_10001_10001_10001;
                "N": glyph = 35'b10001_11001_10101_10011_10001_10001_10001;
                "O": glyph = 35'b01110_10001_10001_10001_10001_10001_01110;
                "R": glyph = 35'b11110_10001_10001_11110_10100_10010_10001;
                "U": glyph = 35'b10001_10001_10001_10001_10001_10001_01110;
                "V": glyph = 35'b10001_10001_10001_10001_10001_01010_00100;
                "W": glyph = 35'b10001_10001_10001_10101_10101_10101_01010;
                "Y": glyph = 35'b10001_10001_01010_00100_00100_00100_00100;
                default: glyph = 0;
            endcase
        end
    endfunction

    wire [34:0] glyph_bits = glyph(text_char);
    reg pac_bit, ghost_bit;
    reg [2:0] px, py;
    always @* begin
        px = sub_x;
        py = sub_y;
        case (pac_direction)
            0: begin px = sub_y; py = 4 - sub_x; end
            2: begin px = 4 - sub_y; py = sub_x; end
            3: begin px = 4 - sub_x; py = sub_y; end
        endcase
        case (py)
            0, 4: pac_bit = px >= 1 && px <= 3;
            1, 3: pac_bit = px <= 2;
            2: pac_bit = px <= 1;
            default: pac_bit = 0;
        endcase
        case (sub_y)
            0: ghost_bit = sub_x >= 1 && sub_x <= 3;
            1, 4: ghost_bit = sub_x == 0 || sub_x == 2 || sub_x == 4;
            2, 3: ghost_bit = 1;
            default: ghost_bit = 0;
        endcase
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            col_first <= 0; row_first <= 0; sub_x_first <= 0; sub_y_first <= 0;
            board_first <= 0; pac_first <= 0; g0_first <= 0; g1_first <= 0;
            g2_first <= 0; g3_first <= 0; direction_first <= 0;
            text_first <= 0; char_first <= " "; text_x_first <= 0; text_y_first <= 0;
            sub_x <= 0; sub_y <= 0; board_pixel <= 0;
            pac_here <= 0; g0_here <= 0; g1_here <= 0; g2_here <= 0; g3_here <= 0;
            pac_direction <= 0; text_pixel <= 0; text_char <= " ";
            text_x <= 0; text_y <= 0; pixel <= 0;
        end else begin
            col_first <= col; row_first <= row;
            sub_x_first <= (dx % 9'd20) >> 2;
            sub_y_first <= (dy % 9'd20) >> 2;
            board_first <= map_ready && x >= 110 && x < 530 && y >= 30 && y < 450;
            pac_first <= col == pac_x && row == pac_y;
            g0_first <= col == ghost0_x && row == ghost0_y;
            g1_first <= col == ghost1_x && row == ghost1_y;
            g2_first <= col == ghost2_x && row == ghost2_y;
            g3_first <= col == ghost3_x && row == ghost3_y;
            direction_first <= direction;
            text_first <= x >= 260 && x < 380 && y >= 455 && y < 469;
            char_first <= message[79 - text_index * 8 -: 8];
            text_x_first <= (text_offset % 10'd12) >> 1;
            text_y_first <= (y - 10'd455) >> 1;
            sub_x <= sub_x_first; sub_y <= sub_y_first; board_pixel <= board_first;
            pac_here <= pac_first; g0_here <= g0_first; g1_here <= g1_first;
            g2_here <= g2_first; g3_here <= g3_first; pac_direction <= direction_first;
            text_pixel <= text_first; text_char <= char_first;
            text_x <= text_x_first; text_y <= text_y_first;
            pixel <= 0;
            if (board_pixel) begin
                if (tile == 3 || tile == 4)
                    pixel <= 12'h00f;
                else if (tile == 2 && sub_x == 2 && sub_y == 2)
                    pixel <= 12'hfff;
                else if (tile == 1 && ((sub_x == 2 && sub_y >= 1 && sub_y <= 3) ||
                                      (sub_y == 2 && sub_x >= 1 && sub_x <= 3)))
                    pixel <= 12'hfff;
                if (pac_here && pac_bit) pixel <= 12'hff0;
                if (g0_here && ghost_bit) pixel <= 12'h0ff;
                if (g1_here && ghost_bit) pixel <= 12'hf00;
                if (g2_here && ghost_bit) pixel <= 12'h0f0;
                if (g3_here && ghost_bit) pixel <= 12'hf0f;
            end
            if (text_pixel && text_x < 5 && text_y < 7 &&
                glyph_bits[34 - (text_y * 5 + text_x)])
                pixel <= 12'hfff;
        end
    end
endmodule
