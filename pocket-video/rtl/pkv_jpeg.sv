// Baseline JPEG frame decoder (4:2:0, 8-bit, interleaved scan, any Huffman tables,
// restart markers). One byte in, one pixel out per clock. `start` begins a frame and
// aborts whatever was in progress.
`default_nettype none
module pkv_jpeg (
    input  wire        clk,
    input  wire        start,
    input  wire [7:0]  in_data,
    input  wire        in_valid,
    output wire        in_ready,
    input  wire        in_end,      // no more bytes will come for this frame
    input  wire [9:0]  width,       // luma width, a multiple of 16
    input  wire [9:0]  height,
    output reg         we_y, we_u, we_v,
    output reg  [16:0] waddr,
    output reg  [7:0]  wdata,
    output reg         done,        // one-clock pulse
    output reg         err          // with done: the frame was damaged
);
    typedef enum logic [4:0] {
        S_IDLE, S_FF, S_CODE, S_LENH, S_LENL, S_SEG, S_BLOCK, S_HUFF, S_SYM, S_SYM2,
        S_VAL, S_MUL, S_WR, S_ROW, S_DRAIN1, S_COL, S_NEXT, S_RST, S_DRAIN2, S_FINISH
    } state_t;
    state_t st = S_IDLE;

    // ---------------------------------------------------------------- tables
    reg [7:0] qt   [0:127];         // quantiser tables, zigzag order
    reg [7:0] hsym [0:1023];        // Huffman symbols: {ac, table, index}
    reg [7:0] hcnt [0:63];          // codes per length: {ac, table, length-1}
    reg [7:0] qt_q, hsym_q;
    reg [6:0] qt_wa; reg [9:0] hs_wa; reg [7:0] tab_wd; reg qt_we, hs_we;
    wire [6:0] qt_ra; wire [9:0] hs_ra;
    always @(posedge clk) begin
        if (qt_we) qt[qt_wa] <= tab_wd;
        if (hs_we) hsym[hs_wa] <= tab_wd;
        qt_q   <= qt[qt_ra];
        hsym_q <= hsym[hs_ra];
    end

    // ---------------------------------------------------------------- header parsing
    reg [7:0]  marker;
    reg [15:0] rem;                 // bytes left in this segment
    reg [8:0]  idx;                 // position inside the current table
    reg [1:0]  tsel;                // table being loaded
    reg [8:0]  nsym;
    reg [2:0]  tq, td, ta;          // per-component table choice (Y, U, V)
    reg [15:0] dri;

    // ---------------------------------------------------------------- bit reader
    // bb is left aligned with zeros below the valid bits, so running dry reads zeros.
    reg [31:0] bb; reg [5:0] bn; reg ff, mark_rst, mark_end;
    wire in_scan = st >= S_BLOCK && st <= S_RST;
    wire dry     = mark_rst | mark_end | (in_end & ~in_valid);
    reg  [3:0] vs;                  // size of the value being read
    wire fire_h  = st == S_HUFF && (bn != 0 || dry);
    wire fire_v  = st == S_VAL  && (bn >= {2'd0, vs} || dry);
    wire fire    = fire_h | fire_v;
    wire take_scan = in_scan & ~fire & (bn <= 24) & ~mark_rst & ~mark_end;
    wire in_header = st >= S_FF && st <= S_SEG;
    assign in_ready = in_header | take_scan;
    wire take = in_valid & in_ready;

    // ---------------------------------------------------------------- Huffman decoding
    reg [15:0] code, first; reg [8:0] index; reg [3:0] len;
    reg [5:0]  mx, my; reg [2:0] blk; reg [6:0] k;
    wire [1:0] comp   = blk < 4 ? 2'd0 : (blk == 4 ? 2'd1 : 2'd2);
    wire       is_ac  = k != 0;
    wire [1:0] tbl    = {is_ac, is_ac ? ta[comp] : td[comp]};
    wire [7:0] cnt    = hcnt[{tbl, len}];
    wire [15:0] code_b = {code[15:1], bb[31]};
    wire [16:0] limit = {1'b0, first} + {9'd0, cnt};
    wire       hit    = {1'b0, code_b} < limit;
    reg  [7:0] symi;
    assign hs_ra = {tbl, symi};
    assign qt_ra = {tq[comp], k[5:0]};

    wire [10:0] top   = bb[31:21];
    wire [10:0] raw   = top >> (4'd11 - vs);
    wire signed [12:0] val = vs == 0 ? 13'sd0 : bb[31] ? $signed({2'b0, raw})
                       : $signed({2'b0, raw}) - $signed((13'd1 << vs) - 13'd1);
    reg signed [12:0] dc [0:2];
    reg signed [12:0] level;
    reg signed [21:0] prod;
    wire signed [12:0] coef_w = prod > 22'sd4095 ? 13'sd4095 : prod < -22'sd4095 ? -13'sd4095 : prod[12:0];

    function automatic [5:0] zz(input [5:0] i);
        case (i)
         0:zz=0;   1:zz=1;   2:zz=8;   3:zz=16;  4:zz=9;   5:zz=2;   6:zz=3;   7:zz=10;
         8:zz=17;  9:zz=24; 10:zz=32; 11:zz=25; 12:zz=18; 13:zz=11; 14:zz=4;  15:zz=5;
        16:zz=12; 17:zz=19; 18:zz=26; 19:zz=33; 20:zz=40; 21:zz=48; 22:zz=41; 23:zz=34;
        24:zz=27; 25:zz=20; 26:zz=13; 27:zz=6;  28:zz=7;  29:zz=14; 30:zz=21; 31:zz=28;
        32:zz=35; 33:zz=42; 34:zz=49; 35:zz=56; 36:zz=57; 37:zz=50; 38:zz=43; 39:zz=36;
        40:zz=29; 41:zz=22; 42:zz=15; 43:zz=23; 44:zz=30; 45:zz=37; 46:zz=44; 47:zz=51;
        48:zz=58; 49:zz=59; 50:zz=52; 51:zz=45; 52:zz=38; 53:zz=31; 54:zz=39; 55:zz=46;
        56:zz=53; 57:zz=60; 58:zz=61; 59:zz=54; 60:zz=47; 61:zz=55; 62:zz=62; default:zz=63;
        endcase
    endfunction
    wire [5:0] nat = zz(k[5:0]);

    // ---------------------------------------------------------------- inverse DCT
    // Two passes of 64 outputs, each output an 8-term dot product. Coefficients are banked
    // by column and the intermediate by row, so all eight terms are read at once.
    reg [63:0] mask;                // which coefficients were written for this block
    reg [2:0]  pa, pb;              // vector and output number
    reg [15:0] rcount;
    wire       run = st == S_ROW || st == S_COL;

    function automatic signed [14:0] cosf(input [2:0] x, input [2:0] u);   // c(u)/2*cos, Q14
        reg [6:0] j; reg [4:0] m; reg n;
        begin
            j = {3'd0, x, 1'b1} * {4'd0, u};
            m = j[4:0];
            if (m > 16) m = 5'd0 - m;            // cos(2pi - t) = cos(t)
            n = m > 8;
            if (n) m = 5'd16 - m;
            case (m)
                0: cosf = 8192; 1: cosf = 8035; 2: cosf = 7568; 3: cosf = 6811;
                4: cosf = 5793; 5: cosf = 4551; 6: cosf = 3135; 7: cosf = 1598;
                default: cosf = 0;
            endcase
            if (u == 0) cosf = 5793;
            if (n) cosf = -cosf;
        end
    endfunction

    // pipeline control: stage n valid / pass / position
    reg  v1, v2, v3, v4, p1, p2, p3, p4;
    reg  [2:0] a1, a2, a3, a4, b1, b2, b3, b4;
    reg  signed [17:0] op [0:7];
    reg  signed [14:0] cs [0:7];
    reg  signed [32:0] pr [0:7];
    reg  signed [34:0] s0, s1;
    reg  signed [35:0] sum;
    wire signed [35:0] row_r = (sum + 36'sd1024) >>> 11;     // keep 3 fraction bits
    wire signed [35:0] col_r = ((sum + 36'sd65536) >>> 17) + 36'sd128;

    genvar g;
    generate for (g = 0; g < 8; g = g + 1) begin : bank
        reg signed [12:0] coef [0:7];
        reg signed [17:0] tmp  [0:7];
        always @(posedge clk) begin
            if (st == S_WR && nat[2:0] == g) coef[nat[5:3]] <= coef_w;
            if (v4 && !p4 && a4 == g) tmp[b4] <= row_r[17:0];
            op[g] <= st == S_COL ? tmp[pa]
                   : mask[{pa, 3'(g)}] ? {{5{coef[pa][12]}}, coef[pa]} : 18'sd0;
            cs[g] <= cosf(pb, 3'(g));
            pr[g] <= op[g] * cs[g];
        end
    end endgenerate

    // Destination address, computed alongside the arithmetic.
    reg  [2:0]  blk1; reg [9:0] px1, py1, px2, px3, px4; reg [19:0] ofs2, ofs3, ofs4;
    reg  [2:0]  c2, c3, c4;
    wire [2:0]  sel1 = blk1 < 4 ? 3'b001 : blk1 == 4 ? 3'b010 : 3'b100;
    wire [9:0]  stride = blk1 < 4 ? width : {1'b0, width[9:1]};
    always @(posedge clk) begin
        v1 <= run & ~start; p1 <= st == S_COL; a1 <= pa; b1 <= pb; blk1 <= blk;
        px1 <= blk < 4 ? {mx, blk[0], pa} : {1'b0, mx, pa};
        py1 <= blk < 4 ? {my, blk[1], pb} : {1'b0, my, pb};
        v2 <= v1 & ~start; p2 <= p1; a2 <= a1; b2 <= b1; px2 <= px1; ofs2 <= py1 * stride; c2 <= sel1;
        v3 <= v2 & ~start; p3 <= p2; a3 <= a2; b3 <= b2; px3 <= px2; ofs3 <= ofs2; c3 <= c2;
        v4 <= v3 & ~start; p4 <= p3; a4 <= a3; b4 <= b3; px4 <= px3; ofs4 <= ofs3; c4 <= c3;
        s0  <= pr[0] + pr[1] + pr[2] + pr[3];
        s1  <= pr[4] + pr[5] + pr[6] + pr[7];
        sum <= s0 + s1;
        {we_v, we_u, we_y} <= (v4 & p4 & ~start) ? c4 : 3'b000;
        waddr <= ofs4[16:0] + {7'd0, px4};
        wdata <= col_r < 0 ? 8'd0 : col_r > 255 ? 8'd255 : col_r[7:0];
    end

    // The arithmetic above has one more stage (pr -> s -> sum) than v1..v4 needs: op/cs are
    // stage 1, pr stage 2, s0/s1 stage 3, sum stage 4, so stage 4 flags qualify `sum`.

    // ---------------------------------------------------------------- main state machine
    wire last_mcu = {mx, 4'd0} + 10'd16 >= width && {my, 4'd0} + 10'd16 >= height;
    reg [3:0] drain;
    always @(posedge clk) begin
        done <= 1'b0; qt_we <= 1'b0; hs_we <= 1'b0;

        // bit buffer
        if (fire) begin
            bb <= bb << (fire_h ? 4'd1 : vs);
            bn <= bn > (fire_h ? 6'd1 : {2'd0, vs}) ? bn - (fire_h ? 6'd1 : {2'd0, vs}) : 6'd0;
        end else if (take && in_scan) begin
            if (ff) begin
                ff <= in_data == 8'hFF;
                if (in_data == 8'h00) begin
                    bb <= bb | (32'hFF000000 >> bn); bn <= bn + 6'd8;
                end else if (in_data[7:3] == 5'b11010) mark_rst <= 1'b1;
                else if (in_data != 8'hFF) mark_end <= 1'b1;
            end else if (in_data == 8'hFF) ff <= 1'b1;
            else begin
                bb <= bb | ({in_data, 24'd0} >> bn); bn <= bn + 6'd8;
            end
        end

        case (st)
        S_FF:   if (take && in_data == 8'hFF) st <= S_CODE;
        S_CODE: if (take) begin
            marker <= in_data;
            if (in_data == 8'hFF) st <= S_CODE;
            else if (in_data == 8'hD8 || in_data == 8'h01 || in_data == 8'h00) st <= S_FF;
            else if (in_data == 8'hD9) begin err <= 1'b1; st <= S_FINISH; end
            else st <= S_LENH;
        end
        S_LENH: if (take) begin rem[15:8] <= in_data; st <= S_LENL; end
        S_LENL: if (take) begin
            rem <= {rem[15:8], in_data} - 16'd2; idx <= 9'd0;
            st  <= {rem[15:8], in_data} <= 16'd2 ? S_FF : S_SEG;
            if (marker == 8'hC1 || marker == 8'hC2 || marker == 8'hC9 || marker == 8'hCA) begin
                err <= 1'b1; st <= S_FINISH;                    // progressive etc.
            end
        end
        S_SEG: if (take) begin
            rem <= rem - 16'd1; idx <= idx + 9'd1; tab_wd <= in_data;
            if (rem == 16'd1) st <= S_FF;
            case (marker)
            8'hDB:
                if (idx == 0) begin
                    tsel <= {1'b0, in_data[0]};
                    if (in_data[7:1] != 0) begin err <= 1'b1; st <= S_FINISH; end
                end else begin
                    qt_we <= 1'b1; qt_wa <= {tsel[0], idx[5:0] - 6'd1};
                    if (idx == 64) idx <= 9'd0;
                end
            8'hC4:
                if (idx == 0) begin tsel <= {in_data[4], in_data[0]}; nsym <= 9'd0; end
                else if (idx <= 16) begin
                    hcnt[{tsel, idx[3:0] - 4'd1}] <= in_data; nsym <= nsym + {1'b0, in_data};
                    if (idx == 16 && nsym + {1'b0, in_data} == 0) idx <= 9'd0;
                end else begin
                    hs_we <= 1'b1; hs_wa <= {tsel, idx[7:0] - 8'd17};
                    if (idx == nsym + 9'd16) idx <= 9'd0;
                end
            8'hC0: begin
                // precision, height, width, 3, then {id, sampling, quantiser} per component
                case (idx)
                0:  if (in_data != 8) begin err <= 1'b1; st <= S_FINISH; end
                2:  if (in_data != height[7:0]) begin err <= 1'b1; st <= S_FINISH; end
                4:  if (in_data != width[7:0]) begin err <= 1'b1; st <= S_FINISH; end
                5:  if (in_data != 3) begin err <= 1'b1; st <= S_FINISH; end
                7:  if (in_data != 8'h22) begin err <= 1'b1; st <= S_FINISH; end
                10, 13: if (in_data != 8'h11) begin err <= 1'b1; st <= S_FINISH; end
                8:  tq[0] <= in_data[0];
                11: tq[1] <= in_data[0];
                14: tq[2] <= in_data[0];
                default: ;
                endcase
            end
            8'hDD: dri <= {dri[7:0], in_data};
            8'hDA: begin
                case (idx)
                2: begin td[0] <= in_data[4]; ta[0] <= in_data[0]; end
                4: begin td[1] <= in_data[4]; ta[1] <= in_data[0]; end
                6: begin td[2] <= in_data[4]; ta[2] <= in_data[0]; end
                default: ;
                endcase
                if (rem == 16'd1) begin
                    st <= S_BLOCK; mx <= 6'd0; my <= 6'd0; blk <= 3'd0; rcount <= 16'd1;
                    bb <= 32'd0; bn <= 6'd0; ff <= 1'b0; mark_rst <= 1'b0; mark_end <= 1'b0;
                    dc[0] <= 13'sd0; dc[1] <= 13'sd0; dc[2] <= 13'sd0;
                end
            end
            default: ;
            endcase
        end

        S_BLOCK: begin
            k <= 7'd0; mask <= 64'd0;
            code <= 16'd0; first <= 16'd0; index <= 9'd0; len <= 4'd0;
            st <= S_HUFF;
        end
        S_HUFF: if (fire_h) begin
            code  <= {code_b[14:0], 1'b0};
            first <= {limit[14:0], 1'b0};
            index <= index + {1'b0, cnt};
            len   <= len + 4'd1;
            symi  <= index[7:0] + code_b[7:0] - first[7:0];
            if (hit) st <= S_SYM;
            else if (len == 4'd15) begin err <= 1'b1; st <= S_DRAIN2; drain <= 4'd0; end
        end
        S_SYM: st <= S_SYM2;                                    // table read
        S_SYM2: begin
            code <= 16'd0; first <= 16'd0; index <= 9'd0; len <= 4'd0;
            vs <= hsym_q[3:0];
            pa <= 3'd0; pb <= 3'd0;
            st <= S_VAL;
            if (hsym_q[3:0] > 4'd11) begin err <= 1'b1; st <= S_DRAIN2; drain <= 4'd0; end
            else if (is_ac) begin
                if (hsym_q[3:0] == 0) begin
                    if (hsym_q[7:4] == 4'hF && k < 7'd48) begin k <= k + 7'd16; st <= S_HUFF; end
                    else st <= S_ROW;                           // end of block
                end else if (k + {3'd0, hsym_q[7:4]} > 7'd63) begin
                    err <= 1'b1; st <= S_DRAIN2; drain <= 4'd0;
                end else k <= k + {3'd0, hsym_q[7:4]};
            end
        end
        S_VAL: if (fire_v) begin
            if (is_ac) level <= val;
            else begin level <= dc[comp] + val; dc[comp] <= dc[comp] + val; end
            st <= S_MUL;
        end
        S_MUL: begin prod <= level * $signed({1'b0, qt_q}); st <= S_WR; end
        S_WR: begin
            mask[nat] <= 1'b1; k <= k + 7'd1;
            st <= k == 7'd63 ? S_ROW : S_HUFF;
        end
        S_ROW: begin
            {pa, pb} <= {pa, pb} + 6'd1; drain <= 4'd0;
            if (&{pa, pb}) st <= S_DRAIN1;
        end
        S_DRAIN1: begin drain <= drain + 4'd1; if (drain == 4'd4) st <= S_COL; end
        S_COL: begin {pa, pb} <= {pa, pb} + 6'd1; if (&{pa, pb}) st <= S_NEXT; end
        S_NEXT: begin
            drain <= 4'd0; blk <= blk + 3'd1; st <= S_BLOCK;
            if (blk == 3'd5) begin
                blk <= 3'd0; rcount <= rcount + 16'd1; mx <= mx + 6'd1;
                if ({mx, 4'd0} + 10'd16 >= width) begin mx <= 6'd0; my <= my + 6'd1; end
                if (last_mcu) st <= S_DRAIN2;
                else if (dri != 0 && rcount == dri) st <= S_RST;
            end
        end
        S_RST: begin                                            // skip to the restart marker
            bb <= 32'd0; bn <= 6'd0; rcount <= 16'd1;
            dc[0] <= 13'sd0; dc[1] <= 13'sd0; dc[2] <= 13'sd0;
            if (mark_rst) begin mark_rst <= 1'b0; st <= S_BLOCK; end
            else if (dry) begin err <= 1'b1; st <= S_DRAIN2; end
        end
        S_DRAIN2: begin drain <= drain + 4'd1; if (drain == 4'd7) st <= S_FINISH; end
        S_FINISH: begin done <= 1'b1; st <= S_IDLE; end
        default: ;
        endcase

        if (in_header && in_end && !in_valid) begin err <= 1'b1; st <= S_FINISH; end
        if (start) begin
            st <= S_FF; err <= 1'b0; done <= 1'b0; dri <= 16'd0;
        end
    end
endmodule
`default_nettype wire
