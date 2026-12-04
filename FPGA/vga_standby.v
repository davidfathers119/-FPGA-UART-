`timescale 1ns / 1ps
// DVD-only standby extracted from HW_06\Pattern.v.
// 100 MHz system clock, 25 MHz pixel enable, 640x480 at approximately 59.52 Hz.
module vga_standby(
    input clk,
    input rst_n,
    input game_active,
    input [11:0] game_pixel,
    output [9:0] game_x,
    output [9:0] game_y,
    output reg hsync,
    output reg vsync,
    output reg [3:0] R,
    output reg [3:0] G,
    output reg [3:0] B
);
    reg [1:0] pixel_div;
    wire pixel_tick = pixel_div == 2'd3;
    reg [9:0] x_cnt, y_cnt;
    wire line_end = x_cnt == 10'd799;
    wire frame_end = line_end && y_cnt == 10'd524;
    wire video_active = x_cnt >= 10'd144 && x_cnt < 10'd784 &&
                        y_cnt >= 10'd35 && y_cnt < 10'd515;
    wire [9:0] xpos = x_cnt - 10'd144;
    wire [9:0] ypos = y_cnt - 10'd35;
    assign game_x = xpos;
    assign game_y = ypos;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            pixel_div <= 0;
            x_cnt <= 0;
            y_cnt <= 0;
        end else begin
            pixel_div <= pixel_div + 1'b1;
            if (pixel_tick) begin
                x_cnt <= line_end ? 10'd0 : x_cnt + 1'b1;
                if (frame_end)
                    y_cnt <= 0;
                else if (line_end)
                    y_cnt <= y_cnt + 1'b1;
            end
        end
    end

    localparam [9:0] DVD_WIDTH = 102, DVD_HEIGHT = 64;
    localparam [9:0] DVD_MAX_X = 640 - DVD_WIDTH, DVD_MAX_Y = 480 - DVD_HEIGHT;
    localparam [9:0] DVD_STEP_X = 4, DVD_STEP_Y = 7;
    reg [9:0] dvd_left, dvd_top;
    reg dvd_right, dvd_down;
    reg [2:0] dvd_color;
    wire dvd_hit_x = dvd_right ? dvd_left >= DVD_MAX_X - DVD_STEP_X :
                                dvd_left <= DVD_STEP_X;
    wire dvd_hit_y = dvd_down ? dvd_top >= DVD_MAX_Y - DVD_STEP_Y :
                               dvd_top <= DVD_STEP_Y;

    // Updating only in blanking prevents the image from tearing within a frame.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dvd_left <= 10'd420;
            dvd_top <= 10'd100;
            dvd_right <= 1'b0;
            dvd_down <= 1'b1;
            dvd_color <= 0;
        end else if (pixel_tick && frame_end) begin
            if (dvd_hit_x) begin
                dvd_left <= dvd_right ? DVD_MAX_X : 10'd0;
                dvd_right <= !dvd_right;
            end else
                dvd_left <= dvd_right ? dvd_left + DVD_STEP_X : dvd_left - DVD_STEP_X;
            if (dvd_hit_y) begin
                dvd_top <= dvd_down ? DVD_MAX_Y : 10'd0;
                dvd_down <= !dvd_down;
            end else
                dvd_top <= dvd_down ? dvd_top + DVD_STEP_Y : dvd_top - DVD_STEP_Y;  
            if (dvd_hit_x || dvd_hit_y)
                dvd_color <= dvd_color == 5 ? 3'd0 : dvd_color + 1'b1;
        end
    end

    function [16:0] dvd_row;
        input [2:0] glyph_y;
        begin
            case (glyph_y)
                0: dvd_row = {5'b11110, 1'b0, 5'b10001, 1'b0, 5'b11110};
                1, 2, 3: dvd_row = {5'b10001, 1'b0, 5'b10001, 1'b0, 5'b10001};
                4: dvd_row = {5'b10001, 1'b0, 5'b01010, 1'b0, 5'b10001};
                5: dvd_row = {5'b10001, 1'b0, 5'b00100, 1'b0, 5'b10001};
                6: dvd_row = {5'b11110, 1'b0, 5'b00100, 1'b0, 5'b11110};
                default: dvd_row = 0;
            endcase
        end
    endfunction

    wire [9:0] dvd_x = xpos - dvd_left, dvd_y = ypos - dvd_top;
    wire [9:0] glyph_x = dvd_x / 10'd6;
    wire [9:0] glyph_y = dvd_y / 10'd6;
    wire [16:0] glyph_bits = dvd_row(glyph_y[2:0]);
    wire dvd_text = dvd_x < DVD_WIDTH && dvd_y < 42 && glyph_bits[16 - glyph_x];
    wire [9:0] disc_dx = dvd_x < 51 ? 10'd51 - dvd_x : dvd_x - 10'd51;
    reg dvd_disc;
    // Exact integer spans of 1600 <= dx^2 + 64*dy^2 <= 2304, without multipliers.
    always @* begin
        case (dvd_y)
            49, 61: dvd_disc = disc_dx == 0;
            50, 60: dvd_disc = disc_dx <= 26;
            51, 59: dvd_disc = disc_dx >= 24 && disc_dx <= 35;
            52, 58: dvd_disc = disc_dx >= 32 && disc_dx <= 41;
            53, 57: dvd_disc = disc_dx >= 37 && disc_dx <= 45;
            54, 56: dvd_disc = disc_dx >= 40 && disc_dx <= 47;
            55: dvd_disc = disc_dx >= 40 && disc_dx <= 48;
            default: dvd_disc = 1'b0;
        endcase
    end
    reg [11:0] dvd_rgb;
    always @* begin
        case (dvd_color)
            0: dvd_rgb = 12'h0FF;
            1: dvd_rgb = 12'hF80;
            2: dvd_rgb = 12'hF0F;
            3: dvd_rgb = 12'h0F0;
            4: dvd_rgb = 12'hFF0;
            default: dvd_rgb = 12'hFFF;
        endcase
    end

    // Sync and RGB use the same pixel coordinates and register latency.
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hsync <= 1'b0;
            vsync <= 1'b0;
            {R, G, B} <= 12'h000;
        end else if (pixel_tick) begin
            hsync <= x_cnt >= 10'd96;
            vsync <= y_cnt >= 10'd2;
            if (video_active && game_active)
                {R, G, B} <= game_pixel;
            else if (video_active && dvd_x < DVD_WIDTH && dvd_y < DVD_HEIGHT &&
                !game_active &&
                (dvd_text || dvd_disc))
                {R, G, B} <= dvd_rgb;
            else
                {R, G, B} <= 12'h000;
        end
    end
endmodule
