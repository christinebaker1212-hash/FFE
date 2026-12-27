//
// Pocket Video. setup_project.py puts this at the end of the template's core_top.
// The clocks and synch_3 above it are the template's own.
//
    wire [15:0] pv_sram_out;
    wire        pv_sram_oe;

pkv_player player (
    .clk_74a        ( clk_74a ),
    .clk_vid        ( clk_core_12288 ),
    .ready          ( pll_core_locked_s ),
    .bridge_addr    ( bridge_addr ),
    .bridge_rd      ( bridge_rd ),
    .bridge_rd_data ( bridge_rd_data ),
    .bridge_wr      ( bridge_wr ),
    .bridge_wr_data ( bridge_wr_data ),
    .cont1_key      ( cont1_key ),
    .sram_a         ( sram_a ),
    .sram_dq_out    ( pv_sram_out ),
    .sram_dq_oe     ( pv_sram_oe ),
    .sram_dq_in     ( sram_dq ),
    .sram_oe_n      ( sram_oe_n ),
    .sram_we_n      ( sram_we_n ),
    .video_rgb      ( video_rgb ),
    .video_de       ( video_de ),
    .video_vs       ( video_vs ),
    .video_hs       ( video_hs ),
    .aud_mclk       ( audio_mclk ),
    .aud_sclk       ( ),
    .aud_lrck       ( audio_lrck ),
    .aud_dac        ( audio_dac )
);

assign sram_dq   = pv_sram_oe ? pv_sram_out : 16'hZZZZ;
assign sram_ub_n = 1'b0;
assign sram_lb_n = 1'b0;
assign video_rgb_clock    = clk_core_12288;
assign video_rgb_clock_90 = clk_core_12288_90deg;
assign video_skip         = 1'b0;
