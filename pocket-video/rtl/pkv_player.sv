// Pocket Video: the whole player except PLL and pins. See ../README.md for how it is wired
// into Analogue's core template and ../docs-format.md for the .pkv file layout.
`default_nettype none
module pkv_player (
    input  wire        clk_74a,
    input  wire        clk_vid,           // 12.288 MHz
    input  wire        ready,             // PLL locked

    input  wire [31:0] bridge_addr,
    input  wire        bridge_rd,
    output wire [31:0] bridge_rd_data,
    input  wire        bridge_wr,
    input  wire [31:0] bridge_wr_data,
    input  wire [31:0] cont1_key,

    output wire [16:0] sram_a,
    output wire [15:0] sram_dq_out,
    output wire        sram_dq_oe,
    input  wire [15:0] sram_dq_in,
    output wire        sram_oe_n, sram_we_n,

    output wire [23:0] video_rgb,
    output wire        video_de, video_vs, video_hs,
    output wire        aud_mclk, aud_sclk, aud_lrck, aud_dac
);
    localparam SLOT_VIDEO = 16'd1;        // data slot id in data.json
    wire clk = clk_74a;

    // ---------------------------------------------------------------- host
    wire running, slot_changed, in_menu, rd_req, rd_done, rd_err;
    wire [47:0] rd_offset; wire [31:0] rd_addr, rd_len;
    pkv_bridge bridge (.clk(clk), .ready(ready), .bridge_addr(bridge_addr), .bridge_rd(bridge_rd),
        .bridge_rd_data(bridge_rd_data), .bridge_wr(bridge_wr), .bridge_wr_data(bridge_wr_data),
        .running(running), .slot_changed(slot_changed), .in_menu(in_menu),
        .rd_req(rd_req), .rd_slot(SLOT_VIDEO), .rd_offset(rd_offset), .rd_addr(rd_addr),
        .rd_len(rd_len), .rd_done(rd_done), .rd_err(rd_err));

    // ---------------------------------------------------------------- file bytes
    reg         s_start; reg [31:0] s_sector, s_end;
    wire [7:0]  b; wire b_valid; wire b_ready;
    wire        b_take = b_valid & b_ready;
    pkv_stream stream (.clk(clk), .start(s_start), .sector(s_sector), .end_sector(s_end),
        .data(b), .valid(b_valid), .ready(b_ready),
        .bridge_addr(bridge_addr), .bridge_wr(bridge_wr), .bridge_wr_data(bridge_wr_data),
        .rd_req(rd_req), .rd_offset(rd_offset), .rd_addr(rd_addr), .rd_len(rd_len),
        .rd_done(rd_done), .rd_err(rd_err),
        .sram_a(sram_a), .sram_dq_out(sram_dq_out), .sram_dq_oe(sram_dq_oe),
        .sram_dq_in(sram_dq_in), .sram_oe_n(sram_oe_n), .sram_we_n(sram_we_n));

    // ---------------------------------------------------------------- file header
    reg [9:0]  width = 320, height = 240; reg [2:0] vslot = 0; reg [7:0] hold = 1;
    reg [23:0] refresh_clks = 204800;
    reg [31:0] entries = 0, index_sector = 0, data_sector = 0, total_sectors = 0;

    // ---------------------------------------------------------------- decoder, frame memory
    reg  j_start, j_end, j_drop;
    wire j_in;                            // the decoder is being fed
    wire j_ready, j_done, j_err, we_y, we_u, we_v, front, frame_ack;
    wire [16:0] waddr; wire [7:0] wdata;
    pkv_jpeg jpeg (.clk(clk), .start(j_start), .in_data(b), .in_valid(j_in & b_valid),
        .in_ready(j_ready), .in_end(j_end), .width(width), .height(height),
        .we_y(we_y), .we_u(we_u), .we_v(we_v), .waddr(waddr), .wdata(wdata), .done(j_done), .err(j_err));

    reg [2:0] sfr, sak;
    always @(posedge clk) begin sfr <= {sfr[1:0], front}; sak <= {sak[1:0], frame_ack}; end
    wire back = ~sfr[2];
    wire [16:0] ya; wire [14:0] ca; wire [7:0] fy, fu, fv;
    // Two 76800-byte pictures side by side; every video size in video.json fits.
    reg we_y1, we_u1, we_v1; reg [17:0] wya; reg [15:0] wca; reg [7:0] wd1;
    always @(posedge clk) begin
        we_y1 <= we_y; we_u1 <= we_u; we_v1 <= we_v; wd1 <= wdata;
        wya <= {1'b0, waddr} + (back ? 18'd76800 : 18'd0);
        wca <= {1'b0, waddr[14:0]} + (back ? 16'd19200 : 16'd0);
    end
    wire [17:0] rya = {1'b0, ya} + (front ? 18'd76800 : 18'd0);
    wire [15:0] rca = {1'b0, ca} + (front ? 16'd19200 : 16'd0);
    pkv_ram #(18, 8, 153600) ram_y (clk, we_y1, wya, wd1, clk_vid, rya, fy);
    pkv_ram #(16, 8, 38400)  ram_u (clk, we_u1, wca, wd1, clk_vid, rca, fu);
    pkv_ram #(16, 8, 38400)  ram_v (clk, we_v1, wca, wd1, clk_vid, rca, fv);

    // ---------------------------------------------------------------- buttons
    // A/Start pause, left/right 10 s, up/down 60 s, L/R 5 min, B progress bar. Holding repeats.
    reg [15:0] k0, k1, kp; reg [24:0] rep;
    wire [15:0] steps = k1 & 16'h030F;
    wire rep_hit = rep == 25'd0;
    wire [15:0] hit = (k1 & ~kp) | (rep_hit ? steps : 16'd0);
    always @(posedge clk) begin
        k0 <= cont1_key[31:28] != 0 ? cont1_key[15:0] : 16'd0; k1 <= k0; kp <= k1;
        if (steps == 0 || steps != (kp & 16'h030F)) rep <= 25'd33_000_000;   // 0.45 s
        else rep <= rep_hit ? 25'd18_500_000 : rep - 25'd1;                  // then every 0.25 s
    end
    wire fwd = hit[3] | hit[0] | hit[9], bwd = hit[2] | hit[1] | hit[8];
    wire [31:0] amount = (hit[2] | hit[3]) ? 32'd10 : (hit[0] | hit[1]) ? 32'd60 : 32'd300;

    // ---------------------------------------------------------------- control
    typedef enum logic [3:0] {
        C_OFF, C_FLUSH, C_UNFLUSH, C_HDR, C_ISKIP, C_IREAD, C_PKT, C_AUD, C_JPG,
        C_JWAIT, C_PAD, C_SWAP, C_END, C_BAD
    } cstate_t;
    cstate_t cs = C_OFF, after;
    reg  [31:0] cur = 0, tgt = 0;         // position / wanted position, in index entries (seconds)
    reg  seek_req = 0, open_req = 0, user_pause = 0, step = 0, ended = 0;
    reg  flush = 0, blank = 0, frame_tgl = 0;
    wire flush_ack; reg [2:0] sfk; always @(posedge clk) sfk <= {sfk[1:0], flush_ack};
    reg  [31:0] sh, magic, jlen, aword; reg [15:0] nsamp, sleft; reg [8:0] pos; reg flag0;
    reg  [2:0] wait_c;
    reg  a_push; wire a_full;
    reg  started = 0;                     // a packet has been read since the last jump
    reg  [31:0] here = 0;                 // sector being read
    wire file_done = here >= total_sectors;
    wire [31:0] base = seek_req ? tgt : cur;
    wire [31:0] lastent = entries - 32'd1;
    wire playing = cs >= C_PKT && cs <= C_END;

    wire hdr_state = cs == C_HDR || cs == C_ISKIP || cs == C_IREAD || cs == C_PKT || cs == C_AUD && !a_push && !a_full
                   || cs == C_PAD && pos != 0;
    // Once the decoder has finished (j_drop) the rest of its bytes are discarded.
    assign j_in    = cs == C_JPG && !j_start && !j_drop;
    assign b_ready = hdr_state | (cs == C_JPG && !j_start && (j_drop | j_ready));
    wire [31:0] shn = {sh[23:0], b};

    initial begin s_start = 0; j_start = 0; j_end = 0; a_push = 0; end
    always @(posedge clk) begin
        s_start <= 1'b0; j_start <= 1'b0; a_push <= 1'b0;
        if (b_take) begin sh <= shn; pos <= pos + 9'd1; end

        case (cs)
        C_OFF: if (running) open_req <= 1'b1;
        C_FLUSH: if (sfk[2]) begin                              // output side is empty
            if (after == C_HDR) blank <= 1'b0;
            flush <= 1'b0; wait_c <= 3'd0; cs <= C_UNFLUSH;
        end
        C_UNFLUSH: begin
            wait_c <= sfk[2] ? 3'd0 : wait_c + 3'd1;            // let FIFO pointers settle
            if (&wait_c) begin
                s_start <= 1'b1; pos <= 9'd0; cs <= after;
                if (after == C_HDR) begin s_sector <= 32'd0; s_end <= 32'd1; end
                else begin s_sector <= index_sector + (cur >> 7); s_end <= index_sector + (cur >> 7) + 32'd1; end
            end
        end
        C_HDR: if (b_take) begin
            case (pos)
                3:  magic <= shn;
                5:  width  <= shn[9:0];
                7:  height <= shn[9:0];
                8:  vslot <= b[2:0];
                9:  hold <= b;
                15: refresh_clks <= shn[23:0];
                23: entries <= shn;
                27: index_sector <= shn;
                31: data_sector <= shn;
                35: total_sectors <= shn;
                36: if (magic != "PKV1" || width[3:0] != 0 || height[3:0] != 0 || width > 416 ||
                        height > 368 || entries == 0 || refresh_clks < 200000) cs <= C_BAD;
                    else begin cs <= C_PKT; s_start <= 1'b1; s_sector <= data_sector; s_end <= total_sectors;
                        pos <= 9'd0; end
                default: ;
            endcase
        end
        C_ISKIP: if (pos[8:2] == cur[6:0]) cs <= C_IREAD;       // reached the 4-byte entry
        C_IREAD: if (b_take && pos[1:0] == 2'd3) begin
            cs <= C_PKT; s_start <= 1'b1; s_sector <= shn; s_end <= total_sectors; pos <= 9'd0;
        end
        C_PKT: if (b_take) begin
            case (pos[3:0])
                3:  magic <= shn;
                9:  nsamp <= shn[15:0];
                11: flag0 <= b[0];
                15: begin
                    jlen <= shn; sleft <= nsamp; j_start <= 1'b1; j_drop <= 1'b0; j_end <= 1'b0;
                    if (magic != "PKVF") begin                  // damaged: go on at the next second
                        if (cur < lastent) begin tgt <= cur + 32'd1; seek_req <= 1'b1; end
                        else begin cs <= C_END; ended <= 1'b1; end
                    end else begin
                        if (flag0 && started) cur <= cur + 32'd1;
                        started <= 1'b1;
                        cs <= nsamp != 0 ? C_AUD : C_JPG;
                    end
                end
                default: ;
            endcase
        end
        C_AUD: if (b_take && pos[1:0] == 2'd3) begin
            aword <= shn; a_push <= 1'b1; sleft <= sleft - 16'd1;
            if (sleft == 16'd1) cs <= C_JPG;
        end
        C_JPG: begin
            if (j_done) j_drop <= 1'b1;
            if (b_take) begin
                jlen <= jlen - 32'd1;
                if (jlen == 32'd1) begin j_end <= 1'b1; cs <= C_JWAIT; end
            end
        end
        C_JWAIT: begin
            if (j_done) j_drop <= 1'b1;
            if (j_drop) begin cs <= C_PAD; wait_c <= 3'd0; end
        end
        C_PAD: if (pos == 0) begin
            wait_c <= wait_c + 3'd1;                            // last pixels reach memory
            if (&wait_c) begin frame_tgl <= ~frame_tgl; cs <= C_SWAP; end
        end
        C_SWAP: if (sak[2] == frame_tgl) begin                  // on screen; other buffer is free
            step <= 1'b0;
            cs <= file_done ? C_END : C_PKT;
            if (file_done) ended <= 1'b1;
        end
        default: ;
        endcase

        // buttons
        if (playing) begin
            if (hit[4] | hit[15]) begin
                if (ended) begin tgt <= 32'd0; seek_req <= 1'b1; user_pause <= 1'b0; end
                else user_pause <= ~user_pause;
            end
            if (fwd) begin tgt <= base + amount > lastent ? lastent : base + amount; seek_req <= 1'b1; end
            if (bwd) begin tgt <= base > amount ? base - amount : 32'd0; seek_req <= 1'b1; end
        end
        if (slot_changed) open_req <= 1'b1;

        // jumps: stop everything, then start again from the new place
        if (!flush && cs != C_FLUSH && cs != C_UNFLUSH) begin
            if (open_req && running) begin
                open_req <= slot_changed; seek_req <= 1'b0; cur <= 32'd0; user_pause <= 1'b0;
                blank <= 1'b1; flush <= 1'b1; after <= C_HDR; cs <= C_FLUSH;
            end else if (seek_req && !fwd && !bwd && playing) begin
                seek_req <= 1'b0; cur <= tgt;
                flush <= 1'b1; after <= C_ISKIP; cs <= C_FLUSH;
            end
            if ((open_req && running) || (seek_req && !fwd && !bwd && playing)) begin
                started <= 1'b0; ended <= 1'b0; step <= 1'b1;
                j_start <= 1'b0; a_push <= 1'b0; s_start <= 1'b0;
            end
        end
        if (!running) begin cs <= C_OFF; flush <= 1'b0; open_req <= 1'b0; seek_req <= 1'b0; end

        // sector position, to know when the last packet has been read
        if (s_start) here <= s_sector;
        else if (b_take && &pos) here <= here + 32'd1;
    end

    // ---------------------------------------------------------------- progress bar
    // progress = cur * (width - 32) / entries, by shift-and-subtract, continuously.
    reg [41:0] num, den; reg [9:0] quo, progress = 0; reg [3:0] dstep = 0;
    reg [27:0] osd_t = 0; reg [9:0] shown_len = 0;
    always @(posedge clk) begin
        if (dstep == 0) begin
            num <= cur * (width - 10'd32); den <= {1'b0, entries, 9'd0}; quo <= 10'd0; dstep <= 4'd1;
        end else if (dstep <= 10) begin
            if (num >= den) num <= num - den;
            quo <= {quo[8:0], num >= den}; den <= den >> 1; dstep <= dstep + 4'd1;
        end else begin progress <= quo; dstep <= 4'd0; end
        if (hit != 0 && playing) osd_t <= 28'd148_500_000;       // 2 s
        else if (osd_t != 0) osd_t <= osd_t - 28'd1;
    end

    // ---------------------------------------------------------------- output side
    wire af_empty, af_pop; wire [31:0] af_q;
    pkv_afifo #(12, 32) af (.wclk(clk), .wrst(flush), .push(a_push), .d(aword), .full(a_full),
        .rclk(clk_vid), .rrst(flush_ack), .pop(af_pop), .q(af_q), .empty(af_empty));
    pkv_output out (.clk(clk_vid), .flush(flush), .flush_ack(flush_ack), .blank_req(blank),
        .width(width), .height(height), .slot(vslot), .refresh_clks(refresh_clks), .hold(hold),
        .frame_tgl(frame_tgl), .frame_samples(nsamp), .frame_ack(frame_ack), .front(front),
        .paused(user_pause | in_menu | ended), .step(step),
        .osd(osd_t != 0 || user_pause || ended), .fault(cs == C_BAD), .progress(progress),
        .fb_ya(ya), .fb_ca(ca), .fb_y(fy), .fb_u(fu), .fb_v(fv),
        .af_pop(af_pop), .af_empty(af_empty), .af_q(af_q),
        .rgb(video_rgb), .de(video_de), .vs(video_vs), .hs(video_hs),
        .aud_mclk(aud_mclk), .aud_lrck(aud_lrck), .aud_dac(aud_dac), .aud_sclk(aud_sclk));
endmodule
`default_nettype wire
