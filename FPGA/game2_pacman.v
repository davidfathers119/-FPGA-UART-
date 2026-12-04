`timescale 1ns / 1ps
// Maze and 5x5 character artwork adapted from Pacman-on-FPGA by Emilio Kartono.
// See GAME2_LICENSE.txt.
module game2_pacman #(
    parameter STEP_CYCLES = 18000000
)(
    input clk, rst_n, active,
    input up_press, down_press, left_press, right_press, restart_press,
    input [8:0] display_addr,
    output reg [2:0] display_tile,
    output reg [4:0] pac_x, pac_y,
    output reg [4:0] ghost0_x, ghost0_y, ghost1_x, ghost1_y,
    output reg [4:0] ghost2_x, ghost2_y, ghost3_x, ghost3_y,
    output reg [1:0] direction,
    output reg [7:0] eaten,
    output reg started, game_over, won,
    output wire map_ready
);
    localparam UP = 0, RIGHT = 1, DOWN = 2, LEFT = 3;
    localparam INIT = 0, READY = 1, PLAYER_READ = 2, PLAYER_WAIT = 3,
               PLAYER_CHECK = 4, FALLBACK_READ = 5, FALLBACK_WAIT = 6,
               FALLBACK_CHECK = 7, PLAYER_COMMIT = 8, GHOST_READ = 9,
               GHOST_WAIT = 10, GHOST_CHECK = 11;
    localparam COUNT_WIDTH = STEP_CYCLES > 1 ? $clog2(STEP_CYCLES) : 1;
    reg [3:0] state;
    reg [COUNT_WIDTH-1:0] step_count;
    reg [8:0] init_index;
    reg [4:0] init_x, init_y;
    reg [1:0] wanted, trial_dir, ghost_index;
    reg has_direction;
    reg [3:0] ghost_reverse;
    reg [4:0] target_x, target_y;
    reg [8:0] logic_addr;
    reg write_map;
    reg [2:0] write_value;
    reg [2:0] logic_tile;
    reg [2:0] map [0:511];
    assign map_ready = state != INIT;
    wire [62:0] init_row = initial_row(init_y);

    function [62:0] initial_row;
        input [4:0] row;
        begin
            case (row)
            5'd0: initial_row = 63'b000011011011011011011011011011011011011011011011011011011011000;
            5'd1: initial_row = 63'b000011010010010010010010010010011010010010010010010010010011000;
            5'd2: initial_row = 63'b000011001011011010011011011010011010011011011010011011001011000;
            5'd3: initial_row = 63'b000011010010010010010010010010010010010010010010010010010011000;
            5'd4: initial_row = 63'b000011010011011010011010011011011011011010011010011011010011000;
            5'd5: initial_row = 63'b000011010010010010011010010010011010010010011010010010010011000;
            5'd6: initial_row = 63'b000011011011011010011011011000011000011011011010011011011011000;
            5'd7: initial_row = 63'b000000000000011010011000000000000000000000011010011000000000000;
            5'd8: initial_row = 63'b011011011011011010011000011011100011011000011010011011011011011;
            5'd9: initial_row = 63'b000000000000000010000000011000000000011000000010000000000000000;
            5'd10: initial_row = 63'b011011011011011010011000011011011011011000011010011011011011011;
            5'd11: initial_row = 63'b000000000000011010011000000000000000000000011010011000000000000;
            5'd12: initial_row = 63'b000011011011011010011000011011011011011000011010011011011011000;
            5'd13: initial_row = 63'b000011010010010010010010010010011010010010010010010010010011000;
            5'd14: initial_row = 63'b000011010011011010011011011010011010011011011010011011010011000;
            5'd15: initial_row = 63'b000011001010011010010010010010010010010010010010011010001011000;
            5'd16: initial_row = 63'b000011011010011010011010011011011011011010011010011010011011000;
            5'd17: initial_row = 63'b000011010010010010011010010010011010010010011010010010010011000;
            5'd18: initial_row = 63'b000011010011011011011011011010011010011011011011011011010011000;
            5'd19: initial_row = 63'b000011010010010010010010010010010010010010010010010010010011000;
            5'd20: initial_row = 63'b000011011011011011011011011011011011011011011011011011011011000;
            default: initial_row = {21{3'b011}};
            endcase
        end
    endfunction

    function [4:0] next_x;
        input [4:0] x, y;
        input [1:0] dir;
        begin
            case (dir)
                LEFT:  next_x = x == 0 ? (y == 9 ? 20 : 31) : x - 1'b1;
                RIGHT: next_x = x == 20 ? (y == 9 ? 0 : 31) : x + 1'b1;
                default: next_x = x;
            endcase
        end
    endfunction

    function [4:0] next_y;
        input [4:0] y;
        input [1:0] dir;
        begin
            case (dir)
                UP: next_y = y == 0 ? 31 : y - 1'b1;
                DOWN: next_y = y == 20 ? 31 : y + 1'b1;
                default: next_y = y;
            endcase
        end
    endfunction

    function [8:0] address;
        input [4:0] x, y;
        begin
            address = y * 9'd21 + x;
        end
    endfunction

    wire target_valid = target_x < 21 && target_y < 21;
    wire target_open = target_valid && logic_tile != 3 && logic_tile != 4;
    wire player_on_ghost = (target_x == ghost0_x && target_y == ghost0_y) ||
                           (target_x == ghost1_x && target_y == ghost1_y) ||
                           (target_x == ghost2_x && target_y == ghost2_y) ||
                           (target_x == ghost3_x && target_y == ghost3_y);
    reg [4:0] ghost_x, ghost_y;
    reg [1:0] ghost_dir;
    always @* begin
        case (ghost_index)
            0: begin ghost_x = ghost0_x; ghost_y = ghost0_y; ghost_dir = ghost_reverse[0] ? DOWN : UP; end
            1: begin ghost_x = ghost1_x; ghost_y = ghost1_y; ghost_dir = ghost_reverse[1] ? LEFT : RIGHT; end
            2: begin ghost_x = ghost2_x; ghost_y = ghost2_y; ghost_dir = ghost_reverse[2] ? UP : DOWN; end
            default: begin ghost_x = ghost3_x; ghost_y = ghost3_y; ghost_dir = ghost_reverse[3] ? RIGHT : LEFT; end
        endcase
    end

    always @* begin
        write_map = 0;
        write_value = 0;
        if (state == INIT && active) begin
            write_map = 1;
            write_value = init_row[init_x * 3 +: 3];
        end else if (state == PLAYER_COMMIT && active && target_open &&
                     (logic_tile == 1 || logic_tile == 2)) begin
            write_map = 1;
        end
    end

    always @(posedge clk) begin
        display_tile <= map[display_addr];
        logic_tile <= map[logic_addr];
        if (write_map)
            map[logic_addr] <= write_value;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state <= INIT;
            init_index <= 0; init_x <= 0; init_y <= 0; logic_addr <= 0;
            pac_x <= 2; pac_y <= 1;
            ghost0_x <= 5; ghost0_y <= 3;
            ghost1_x <= 10; ghost1_y <= 3;
            ghost2_x <= 15; ghost2_y <= 9;
            ghost3_x <= 13; ghost3_y <= 19;
            direction <= RIGHT; wanted <= RIGHT; trial_dir <= RIGHT;
            has_direction <= 0;
            target_x <= 2; target_y <= 1;
            ghost_index <= 0; ghost_reverse <= 0;
            eaten <= 0; started <= 0; game_over <= 0; won <= 0;
            step_count <= 0;
        end else if (!active || (restart_press && (game_over || won))) begin
            state <= INIT;
            init_index <= 0; init_x <= 0; init_y <= 0; logic_addr <= 0;
            pac_x <= 2; pac_y <= 1;
            ghost0_x <= 5; ghost0_y <= 3;
            ghost1_x <= 10; ghost1_y <= 3;
            ghost2_x <= 15; ghost2_y <= 9;
            ghost3_x <= 13; ghost3_y <= 19;
            direction <= RIGHT; wanted <= RIGHT; trial_dir <= RIGHT;
            has_direction <= 0;
            target_x <= 2; target_y <= 1;
            ghost_index <= 0; ghost_reverse <= 0;
            eaten <= 0; started <= 0; game_over <= 0; won <= 0;
            step_count <= 0;
        end else begin
            if (state != INIT && !game_over && !won) begin
                if (up_press) begin wanted <= UP; started <= 1; end
                else if (right_press) begin wanted <= RIGHT; started <= 1; end
                else if (down_press) begin wanted <= DOWN; started <= 1; end
                else if (left_press) begin wanted <= LEFT; started <= 1; end
            end
            case (state)
                INIT: begin
                    if (init_index == 440) begin
                        state <= READY;
                        step_count <= 0;
                    end else begin
                        init_index <= init_index + 1'b1;
                        logic_addr <= init_index + 1'b1;
                        if (init_x == 20) begin
                            init_x <= 0;
                            init_y <= init_y + 1'b1;
                        end else
                            init_x <= init_x + 1'b1;
                    end
                end
                READY: begin
                    if (started && !game_over && !won) begin
                        if (step_count == STEP_CYCLES - 1) begin
                            step_count <= 0;
                            state <= PLAYER_READ;
                        end else
                            step_count <= step_count + 1'b1;
                    end
                end
                PLAYER_READ: begin
                    trial_dir <= wanted;
                    target_x <= next_x(pac_x, pac_y, wanted);
                    target_y <= next_y(pac_y, wanted);
                    logic_addr <= address(next_x(pac_x, pac_y, wanted), next_y(pac_y, wanted));
                    state <= PLAYER_WAIT;
                end
                PLAYER_WAIT: state <= PLAYER_CHECK;
                PLAYER_CHECK: begin
                    if (target_open)
                        state <= PLAYER_COMMIT;
                    else if (has_direction)
                        state <= FALLBACK_READ;
                    else begin
                        ghost_index <= 0;
                        state <= GHOST_READ;
                    end
                end
                FALLBACK_READ: begin
                    trial_dir <= direction;
                    target_x <= next_x(pac_x, pac_y, direction);
                    target_y <= next_y(pac_y, direction);
                    logic_addr <= address(next_x(pac_x, pac_y, direction), next_y(pac_y, direction));
                    state <= FALLBACK_WAIT;
                end
                FALLBACK_WAIT: state <= FALLBACK_CHECK;
                FALLBACK_CHECK: begin
                    if (target_open)
                        state <= PLAYER_COMMIT;
                    else begin
                        ghost_index <= 0;
                        state <= GHOST_READ;
                    end
                end
                PLAYER_COMMIT: begin
                    pac_x <= target_x;
                    pac_y <= target_y;
                    direction <= trial_dir;
                    has_direction <= 1;
                    if (player_on_ghost) begin
                        game_over <= 1;
                        state <= READY;
                    end else if (logic_tile == 1 || logic_tile == 2) begin
                        eaten <= eaten + 1'b1;
                        if (eaten == 150) begin
                            won <= 1;
                            state <= READY;
                        end else begin
                            ghost_index <= 0;
                            state <= GHOST_READ;
                        end
                    end else begin
                        ghost_index <= 0;
                        state <= GHOST_READ;
                    end
                end
                GHOST_READ: begin
                    target_x <= next_x(ghost_x, ghost_y, ghost_dir);
                    target_y <= next_y(ghost_y, ghost_dir);
                    logic_addr <= address(next_x(ghost_x, ghost_y, ghost_dir), next_y(ghost_y, ghost_dir));
                    state <= GHOST_WAIT;
                end
                GHOST_WAIT: state <= GHOST_CHECK;
                GHOST_CHECK: begin
                    if (!target_open)
                        ghost_reverse[ghost_index] <= ~ghost_reverse[ghost_index];
                    else if (target_x == pac_x && target_y == pac_y) begin
                        game_over <= 1;
                    end else begin
                        case (ghost_index)
                            0: begin ghost0_x <= target_x; ghost0_y <= target_y; end
                            1: begin ghost1_x <= target_x; ghost1_y <= target_y; end
                            2: begin ghost2_x <= target_x; ghost2_y <= target_y; end
                            3: begin ghost3_x <= target_x; ghost3_y <= target_y; end
                        endcase
                    end
                    if (ghost_index == 3 || (target_open && target_x == pac_x && target_y == pac_y))
                        state <= READY;
                    else begin
                        ghost_index <= ghost_index + 1'b1;
                        state <= GHOST_READ;
                    end
                end
                default: state <= INIT;
            endcase
        end
    end
endmodule
