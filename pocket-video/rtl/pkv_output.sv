// Video timing, frame presentation and audio output, all from one 12.288 MHz clock.
// One refresh lasts `refresh_clks` clocks, chosen by the converter so that a whole number of
// refreshes is exactly one video frame. Audio is released frame by frame, so picture and
// sound cannot drift apart.
`default_nettype none
module pkv_output (
    input  wire        clk,               // 12.288 MHz

    // from the player's clock domain; the wide values are stable whenever they are used
    input  wire        flush,             // level: drop queued frame and sound
    output reg         flush_ack,
    input  wire        blank_req,         // with flush: go black until the next frame
    input  wire [9:0]  width, height,
    input  wire [2:0]  slot,
    input  wire [23:0] refresh_clks,
    input  wire [7:0]  hold,
    input  wire        frame_tgl,         // toggles when the back buffer is complete
    input  wire [15:0] frame_samples,
    output reg         frame_ack,         // follows frame_tgl once it is on screen
    output reg         front,
    input  wire        paused, step,      // step: show one new frame even though paused
    input  wire        osd, fault,
    input  wire [9:0]  progress,          // bar length in pixels

    output reg  [16:0] fb_ya, output reg [14:0] fb_ca,
    input  wire [7:0]  fb_y, fb_u, fb_v,  // two clocks after the address

    output wire        af_pop,
    input  wire        af_empty,
    input  wire [31:0] af_q,              // {left, right}, valid while not empty

    output reg  [23:0] rgb,
    output reg         de, vs, hs,
    output wire        aud_mclk, output reg aud_lrck, output reg aud_dac, output wire aud_sclk
);
    // synchronisers
    reg [2:0] sfl, stg, spa, sst, sos, sfa;
    always @(posedge clk) begin
        sfl <= {sfl[1:0], flush}; stg <= {stg[1:0], frame_tgl}; spa <= {spa[1:0], paused};
        sst <= {sst[1:0], step};  sos <= {sos[1:0], osd};       sfa <= {sfa[1:0], fault};
    end
    wire fl = sfl[2];
    wire pausd = spa[2];

    // ---------------------------------------------------------------- timing
    reg [9:0]  w = 320, h = 240; reg [2:0] sl = 0; reg [23:0] rc = 204800;
    reg [23:0] fclk = 0; reg [8:0] hc = 0; reg [11:0] line = 0; reg [7:0] shown = 1;
    reg        black = 1;
    reg [16:0] credit = 0;                // samples released but not yet played
    wire       last  = fclk >= rc - 24'd1;
    wire       fresh = stg[2] != frame_ack;
    wire       flip  = last && fresh && shown >= hold && (!pausd || sst[2]) && !fl;
    wire       tick, play;

    initial begin front = 0; frame_ack = 0; flush_ack = 0; end
    always @(posedge clk) begin
        fclk <= fclk + 24'd1; hc <= hc + 9'd1;
        if (&hc) line <= line + 12'd1;
        if (last) begin
            fclk <= 24'd0; hc <= 9'd0; line <= 12'd0;
            if (shown != 8'hFF) shown <= shown + 8'd1;
        end
        if (flip) begin
            front <= ~front; frame_ack <= stg[2]; shown <= 8'd1; black <= 1'b0;
            w <= width; h <= height; sl <= slot; rc <= refresh_clks;
        end
        credit <= credit + (flip ? {1'b0, frame_samples} : 17'd0) - {16'd0, play};

        flush_ack <= fl;
        if (fl) begin
            credit <= 17'd0; shown <= 8'hFF; frame_ack <= stg[2];
            if (blank_req) black <= 1'b1;
        end
    end

    // ---------------------------------------------------------------- picture
    localparam [11:0] TOP = 8; localparam [8:0] LEFT = 16;
    wire       vis  = line >= TOP && line < TOP + {2'd0, h};
    wire       act  = vis && hc >= LEFT && {1'b0, hc} < {1'b0, LEFT} + w;
    wire [9:0] x    = {1'b0, hc - LEFT};
    wire [9:0] y    = line[9:0] - TOP[9:0];
    reg [14:0] crow;
    always @(posedge clk) begin           // frame memory addresses, stage 1
        if (fclk == 0) begin fb_ya <= 17'h1FFFF; crow <= 15'd0; end
        else if (act) fb_ya <= fb_ya + 17'd1;
        if (vis && y[0] && hc == 9'd511) crow <= crow + {6'd0, w[9:1]};
        fb_ca <= crow + {6'd0, x[9:1]};
    end

    // Overlay: a progress bar along the bottom, pause bars at the top left.
    wire in_track = x >= 16 && x < w - 16 && y >= h - 16 && y < h - 10;
    wire in_fill  = in_track && x < 10'd16 + progress;
    wire in_edge  = x >= 14 && x < w - 14 && y >= h - 18 && y < h - 8;
    wire in_pause = pausd && y >= 12 && y < 28 && ((x >= 14 && x < 19) || (x >= 23 && x < 28));

    reg [5:1] pde, pvs, phs; reg [1:0] ov1, ov2, ov3, ov4;
    reg signed [8:0]  yy, uu, vv;
    reg signed [18:0] r, gg, b;
    function automatic [7:0] clip(input signed [18:0] v);
        clip = v < 0 ? 8'd0 : v > 19'sd65280 ? 8'd255 : v[15:8];
    endfunction
    always @(posedge clk) begin
        pde <= {pde[4:1], act};
        pvs <= {pvs[4:1], fclk == 0};
        phs <= {phs[4:1], hc == 9'd4 && line < TOP + {2'd0, h} + 12'd4};
        ov1 <= !sos[2] ? 2'd0 : (in_fill | in_pause) ? 2'd3 : in_track ? 2'd2 : in_edge ? 2'd1 : 2'd0;
        ov2 <= ov1; ov3 <= ov2; ov4 <= ov3;
        // address at stage 1, memory data at stage 3
        yy <= {1'b0, fb_y}; uu <= {1'b0, fb_u} - 9'd128; vv <= {1'b0, fb_v} - 9'd128;     // 4
        r  <= yy * 19'sd256 + vv * 19'sd359 + 19'sd128;                                  // 5
        gg <= yy * 19'sd256 - uu * 19'sd88 - vv * 19'sd183 + 19'sd128;
        b  <= yy * 19'sd256 + uu * 19'sd454 + 19'sd128;
        de <= pde[5]; vs <= pvs[5]; hs <= phs[5];
        rgb <= 24'd0;
        if (pde[5]) begin
            if (ov5 == 2'd3) rgb <= 24'hFFFFFF;
            else if (ov5 == 2'd2) rgb <= 24'h505050;
            else if (ov5 == 2'd1) rgb <= 24'h101010;
            else if (sfa[2]) rgb <= 24'h600000;                  // not a playable file
            else if (!black) rgb <= {clip(r), clip(gg), clip(b)};
        end else if (de) rgb <= {8'd0, sl, 13'd0};               // end of line: scaler slot
    end
    reg [1:0] ov5;
    always @(posedge clk) ov5 <= ov4;

    // ---------------------------------------------------------------- sound (I2S, 48 kHz)
    reg [7:0] ac = 0; reg [15:0] left = 0, right = 0;
    assign tick   = ac == 8'd255;
    assign play   = tick && credit != 0 && !af_empty && !pausd && !fl;
    assign af_pop = play;
    assign aud_mclk = clk;
    assign aud_sclk = ac[1];
    wire [4:0] bitn = ac[6:2];
    always @(posedge clk) begin
        ac <= ac + 8'd1;
        if (play) {left, right} <= af_q;                         // otherwise hold: silent, no click
        aud_lrck <= ac[7];
        if (ac[1:0] == 2'd0)
            aud_dac <= bitn >= 1 && bitn <= 16 ? (ac[7] ? right[4'd0 - bitn[3:0]] : left[4'd0 - bitn[3:0]]) : 1'b0;
    end
endmodule
`default_nettype wire
