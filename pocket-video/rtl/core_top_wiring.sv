// How to connect pkv_player inside `core_top` of Analogue's core template.
// NOT COMPILED YET: signal names on the outside follow the template as documented; check them
// against your copy. This file is a fragment to paste in, not a module to add to the project.
//
// 1. Remove the template's own bridge read mux, core_bridge_cmd instance, test picture and
//    audio code (pkv_player contains its own command handler).
// 2. The template PLL must give 12.288 MHz at 0 and 90 degrees. Audio and video share it.
// 3. Paste this, and add ../rtl/pkv_*.sv and pocket_video.sdc to the project.

assign bridge_endian_little = 1'b0;       // first byte of the file arrives in bits 31:24

wire        clk_vid, clk_vid_90, pll_locked;       // from the template PLL
wire        pll_locked_s;                          // pll_locked synchronised to clk_74a
wire [15:0] ram_out;
wire        ram_oe;

pkv_player player (
    .clk_74a(clk_74a), .clk_vid(clk_vid), .ready(pll_locked_s),
    .bridge_addr(bridge_addr), .bridge_rd(bridge_rd), .bridge_rd_data(bridge_rd_data),
    .bridge_wr(bridge_wr), .bridge_wr_data(bridge_wr_data), .cont1_key(cont1_key),
    .sram_a(sram_a), .sram_dq_out(ram_out), .sram_dq_oe(ram_oe), .sram_dq_in(sram_dq),
    .sram_oe_n(sram_oe_n), .sram_we_n(sram_we_n),
    .video_rgb(video_rgb), .video_de(video_de), .video_vs(video_vs), .video_hs(video_hs),
    .aud_mclk(audio_mclk), .aud_sclk(), .aud_lrck(audio_lrck), .aud_dac(audio_dac)
);
assign sram_dq   = ram_oe ? ram_out : 16'hZZZZ;
assign sram_ub_n = 1'b0;
assign sram_lb_n = 1'b0;
assign video_rgb_clock    = clk_vid;
assign video_rgb_clock_90 = clk_vid_90;
assign video_skip         = 1'b0;
