// APF host/target command registers (bridge address 0xF8xxxxxx), written from Analogue's
// "Host/Target Commands" documentation. Provides the data slot read command the player
// streams with, and menu/reset/file-change notifications.
`default_nettype none
module pkv_bridge (
    input  wire        clk,               // clk_74a
    input  wire        ready,             // clocks are up
    input  wire [31:0] bridge_addr,
    input  wire        bridge_rd,
    output reg  [31:0] bridge_rd_data,
    input  wire        bridge_wr,
    input  wire [31:0] bridge_wr_data,

    output reg         running,           // out of reset
    output reg         slot_changed,      // pulse: the user picked another file
    output reg         in_menu,

    input  wire        rd_req,            // hold until rd_done
    input  wire [15:0] rd_slot,
    input  wire [47:0] rd_offset,
    input  wire [31:0] rd_addr,
    input  wire [31:0] rd_len,
    output reg         rd_done,           // pulse
    output reg         rd_err             // with rd_done
);
    localparam [31:0] HPAR = 32'hF8000020, HRSP = 32'hF8000040,
                      TPAR = 32'hF8000080, TRSP = 32'hF80000A0;
    reg [31:0] host0, targ0;
    reg [31:0] hpar [0:3], tpar [0:3];
    reg [31:0] table_q, slots [0:63];     // data slot id/size table, kept for the host
    wire cs = bridge_addr[31:24] == 8'hF8;
    wire [15:0] a = bridge_addr[15:0];
    wire tab = cs && a[15:8] == 8'h20;

    initial begin host0 = 0; targ0 = 0; running = 0; in_menu = 0; slot_changed = 0; rd_done = 0; end

    always @(posedge clk) begin
        if (bridge_wr && tab) slots[a[7:2]] <= bridge_wr_data;
        table_q <= slots[a[7:2]];
    end

    reg rd_tab, rd_p; reg [31:0] rd_reg;
    always @(posedge clk) begin           // the host allows until the next read strobe
        rd_p <= bridge_rd; rd_tab <= tab;
        case (a)
            16'h0000: rd_reg <= host0;
            16'h0004: rd_reg <= HPAR;
            16'h0008: rd_reg <= HRSP;
            16'h1000: rd_reg <= targ0;
            16'h1004: rd_reg <= TPAR;
            16'h1008: rd_reg <= TRSP;
            16'h0080, 16'h0084, 16'h0088, 16'h008C: rd_reg <= tpar[a[3:2]];
            default:  rd_reg <= 32'd0;    // every response word this core gives is 0
        endcase
        if (!cs) rd_reg <= 32'd0;
        if (rd_p) bridge_rd_data <= rd_tab ? table_q : rd_reg;
    end

    typedef enum logic [2:0] { T_BOOT, T_IDLE, T_SEND, T_WAIT, T_GAP } tstate_t;
    tstate_t ts = T_BOOT;
    reg host_go = 0, was_read = 0;
    always @(posedge clk) begin
        slot_changed <= 1'b0; rd_done <= 1'b0; host_go <= 1'b0;

        if (bridge_wr && cs) begin
            if (a == 16'h0000) begin host0 <= bridge_wr_data; host_go <= bridge_wr_data[31:16] == "CM"; end
            if (a == 16'h1000) targ0 <= bridge_wr_data;
            if (a[15:4] == 12'h002) hpar[a[3:2]] <= bridge_wr_data;
        end
        if (host_go) begin
            host0 <= {"OK", 16'd0};
            case (host0[15:0])
                16'h0000: host0[15:0] <= !ready ? 16'd1 : running ? 16'd4 : ts == T_BOOT ? 16'd2 : 16'd3;
                16'h0010: running <= 1'b0;
                16'h0011: running <= 1'b1;
                16'h008A: slot_changed <= 1'b1;
                16'h00B0: in_menu <= hpar[0][0];
                default: ;
            endcase
        end

        case (ts)
        T_BOOT: if (ready) begin targ0 <= {"cm", 16'h0140}; was_read <= 1'b0; ts <= T_WAIT; end
        T_IDLE: if (rd_req) begin
            // 0181 takes 48-bit offsets; keep to the older 0180 below 4 GB.
            tpar[0] <= {rd_offset[47:32], rd_slot}; tpar[1] <= rd_offset[31:0];
            tpar[2] <= rd_addr; tpar[3] <= rd_len; was_read <= 1'b1; ts <= T_SEND;
        end
        T_SEND: begin targ0 <= {"cm", tpar[0][31:16] != 0 ? 16'h0181 : 16'h0180}; ts <= T_WAIT; end
        T_WAIT: if (targ0[31:16] == "ok") begin
            rd_done <= was_read; rd_err <= targ0[15:0] != 0; ts <= T_GAP;
        end
        T_GAP: ts <= T_IDLE;              // lets rd_req fall
        default: ts <= T_IDLE;
        endcase
    end
endmodule
`default_nettype wire
