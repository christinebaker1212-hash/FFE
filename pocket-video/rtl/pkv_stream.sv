// Streams part of the video file from SD: asks the host for 64 KB pieces, buffers them in the
// 256 KB SRAM as a ring, and hands out bytes in order. `start` drops everything and begins at
// a new position; it is safe at any time, including while the host is still writing.
`default_nettype none
module pkv_stream #(
    parameter SRAM_CYCLES = 6             // clocks per SRAM access (6 = 81 ns at 74.25 MHz)
) (
    input  wire        clk,
    input  wire        start,
    input  wire [31:0] sector, end_sector,
    output wire [7:0]  data,
    output wire        valid,
    input  wire        ready,

    input  wire [31:0] bridge_addr,       // file data arrives at 0x1xxxxxxx
    input  wire        bridge_wr,
    input  wire [31:0] bridge_wr_data,
    output reg         rd_req,
    output reg  [47:0] rd_offset,
    output wire [31:0] rd_addr,
    output reg  [31:0] rd_len,
    input  wire        rd_done, rd_err,

    output reg  [16:0] sram_a,
    output reg  [15:0] sram_dq_out,
    output reg         sram_dq_oe,
    input  wire [15:0] sram_dq_in,
    output reg         sram_oe_n, sram_we_n
);
    localparam [18:0] RING = 19'h40000, PIECE = 19'h10000;

    initial begin rd_req = 0; sram_oe_n = 1; sram_we_n = 1; sram_dq_oe = 0; end

    // ---------------------------------------------------------------- incoming words
    // Each word keeps its own address, so nothing depends on the order the host writes in.
    reg [47:0] fifo [0:1023]; reg [47:0] fq;
    reg [10:0] fw = 0, fr = 0;
    wire file_wr = bridge_wr && bridge_addr[31:28] == 4'h1;
    wire fempty  = fw == fr;
    always @(posedge clk) begin
        if (file_wr) fifo[fw[9:0]] <= {bridge_addr[17:2], bridge_wr_data};
        fq <= fifo[fr[9:0]];
        if (file_wr) fw <= fw + 11'd1;
    end

    // ---------------------------------------------------------------- requests to the host
    reg [31:0] next_sec, last_sec;        // next sector to ask for, end of the range
    reg [18:0] wp, rp;                    // bytes received / fetched, modulo twice the ring
    reg [18:0] piece;
    reg restarting = 0, active = 0, committing = 0;
    reg [15:0] backoff = 0;
    wire [18:0] used = wp - rp;
    wire [31:0] left = last_sec - next_sec;
    assign rd_addr = {4'h1, 10'd0, wp[17:0]};

    // ---------------------------------------------------------------- SRAM access and output
    typedef enum logic [2:0] { M_IDLE, M_FETCH, M_WR0, M_WR1, M_RD } mstate_t;
    mstate_t ms = M_IDLE;
    reg [3:0] mc; reg half;
    reg [15:0] of [0:7]; reg [3:0] ow = 0, orp = 0; reg obyte = 0;   // output halfwords
    wire [3:0] ofill = ow - orp;
    wire idle_mem = ms == M_IDLE;
    assign valid = ofill != 0 && !restarting && !start;
    assign data  = obyte ? of[orp[2:0]][7:0] : of[orp[2:0]][15:8];

    always @(posedge clk) begin
        if (valid && ready) begin obyte <= ~obyte; if (obyte) orp <= orp + 4'd1; end

        case (ms)
        M_IDLE: begin
            sram_oe_n <= 1'b1; sram_we_n <= 1'b1; sram_dq_oe <= 1'b0; mc <= 4'd0; half <= 1'b0;
            if (!fempty) ms <= M_FETCH;
            else if (active && !restarting && used != 0 && ofill < 7) begin
                sram_a <= rp[17:1]; sram_oe_n <= 1'b0; ms <= M_RD;
            end
        end
        M_FETCH: ms <= M_WR0;                                   // FIFO read
        M_WR0: begin                                            // address and data set up
            sram_a <= {fq[47:32], half}; sram_dq_out <= half ? fq[15:0] : fq[31:16];
            sram_dq_oe <= 1'b1; mc <= 4'd0; ms <= M_WR1;
        end
        M_WR1: begin
            mc <= mc + 4'd1;
            sram_we_n <= !(mc < SRAM_CYCLES - 2);               // rises one clock before the end
            if (mc == SRAM_CYCLES - 2) begin
                half <= 1'b1;
                if (half) begin fr <= fr + 11'd1; ms <= M_IDLE; end else ms <= M_WR0;
            end
        end
        M_RD: begin
            mc <= mc + 4'd1;
            if (mc == SRAM_CYCLES - 1) begin
                of[ow[2:0]] <= sram_dq_in; ow <= ow + 4'd1; rp <= rp + 19'd2;
                sram_oe_n <= 1'b1; ms <= M_IDLE;
            end
        end
        default: ms <= M_IDLE;
        endcase

        // requests
        if (backoff != 0) backoff <= backoff - 16'd1;
        if (rd_req && rd_done) begin
            rd_req <= 1'b0;
            if (rd_err) backoff <= 16'hFFFF;                    // try the same piece again
            else committing <= 1'b1;
        end
        if (committing && fempty && idle_mem) begin             // every word is in the SRAM
            committing <= 1'b0; wp <= wp + piece;
            // A piece in flight when `start` came must not move the new position.
            if (!restarting) next_sec <= next_sec + {22'd0, piece[18:9]};
        end
        if (active && !restarting && !rd_req && !committing && backoff == 0 &&
            left != 0 && used <= RING - PIECE) begin
            piece     <= left >= 128 ? PIECE : {3'd0, left[6:0], 9'd0};
            rd_len    <= left >= 128 ? {13'd0, PIECE} : {16'd0, left[6:0], 9'd0};
            rd_offset <= {7'd0, next_sec, 9'd0};
            rd_req    <= 1'b1;
        end

        if (start) begin restarting <= 1'b1; next_sec <= sector; last_sec <= end_sector; end
        else if (restarting && !rd_req && !committing && fempty && idle_mem) begin
            restarting <= 1'b0; active <= 1'b1; backoff <= 16'd0;
            wp <= 19'd0; rp <= 19'd0; ow <= 4'd0; orp <= 4'd0; obyte <= 1'b0;
        end
    end
endmodule
`default_nettype wire
