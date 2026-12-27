`default_nettype none
// Simple dual-port, dual-clock RAM with a registered output (maps to M10K blocks).
module pkv_ram #(parameter AW = 8, DW = 8, DEPTH = 256) (
    input  wire wclk, input wire we, input wire [AW-1:0] wa, input wire [DW-1:0] d,
    input  wire rclk, input wire [AW-1:0] ra, output reg [DW-1:0] q
);
    reg [DW-1:0] m [0:DEPTH-1]; reg [DW-1:0] q0;
    always @(posedge wclk) if (we) m[wa] <= d;
    always @(posedge rclk) begin q0 <= m[ra]; q <= q0; end
endmodule

// Dual-clock FIFO, first word visible while not empty. Each side is cleared by its own reset;
// hold both together before using it again.
module pkv_afifo #(parameter AW = 12, DW = 32) (
    input  wire wclk, input wire wrst, input wire push, input wire [DW-1:0] d, output wire full,
    input  wire rclk, input wire rrst, input wire pop, output reg [DW-1:0] q, output wire empty
);
    reg [DW-1:0] m [0:(1<<AW)-1];
    reg [AW:0] wb = 0, wg = 0, rb = 0, rg = 0, wg1 = 0, wg2 = 0, rg1 = 0, rg2 = 0;
    wire [AW:0] wn = wb + 1'b1;
    reg have = 0;                         // q holds the next word
    assign full  = wg == {~rg2[AW:AW-1], rg2[AW-2:0]};
    assign empty = !have;
    always @(posedge wclk) begin
        rg1 <= rg; rg2 <= rg1;
        if (push && !full) begin m[wb[AW-1:0]] <= d; wb <= wn; wg <= wn ^ (wn >> 1); end
        if (wrst) begin wb <= 0; wg <= 0; end
    end
    wire more = rg != wg2;
    wire load = more && (!have || pop);
    wire [AW:0] rn = rb + 1'b1;
    always @(posedge rclk) begin
        wg1 <= wg; wg2 <= wg1;
        if (load) begin q <= m[rb[AW-1:0]]; rb <= rn; rg <= rn ^ (rn >> 1); have <= 1'b1; end
        else if (pop) have <= 1'b0;
        if (rrst) begin rb <= 0; rg <= 0; have <= 1'b0; end
    end
endmodule
`default_nettype wire
