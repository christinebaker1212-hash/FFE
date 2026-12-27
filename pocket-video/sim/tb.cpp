// Simulates the Pocket around pkv_player: APF host commands, SD reads with limited speed and
// latency, the SRAM chip, the scaler's view of the video bus, and an I2S receiver.
#include "Vpkv_player.h"
#include "verilated.h"
#include <cstdio>
#include <cstdlib>
#include <cstring>
#include <deque>
#include <string>
#include <vector>
typedef uint64_t u64;
static const double T74 = 1e12 / 74.25e6, TV = 1e12 / 12.288e6;     // picoseconds
struct Key { double t; uint32_t mask; double dur; };
struct Word { uint32_t a, d; };

int main(int argc, char **argv) {
    Verilated::commandArgs(argc, argv);
    std::string file, out = "out"; double ms = 100, kbps = 2500, lat_ms = 5, stall_ms = 0, reload_ms = -1;
    std::string file2; std::vector<Key> keys;
    for (int i = 1; i < argc; i++) {
        std::string a = argv[i]; auto v = [&] { return argv[++i]; };
        if (a == "-f") file = v(); else if (a == "-o") out = v(); else if (a == "-ms") ms = atof(v());
        else if (a == "-rate") kbps = atof(v()); else if (a == "-lat") lat_ms = atof(v());
        else if (a == "-stall") stall_ms = atof(v());               // one long pause at 60% of the run
        else if (a == "-reload") { reload_ms = atof(v()); file2 = v(); }
        else if (a == "-key") { Key k; sscanf(v(), "%lf:%x:%lf", &k.t, &k.mask, &k.dur); keys.push_back(k); }
    }
    FILE *f = fopen(file.c_str(), "rb"); if (!f) { perror(file.c_str()); return 2; }
    FILE *fv = fopen((out + ".frames").c_str(), "wb"), *fa = fopen((out + ".pcm").c_str(), "wb"),
         *fl = fopen((out + ".log").c_str(), "w");
    auto *d = new Vpkv_player; d->ready = 0; d->clk_74a = d->clk_vid = 0; d->eval();
    std::vector<uint16_t> sram(1 << 17, 0xDEAD);
    int errors = 0; auto fail = [&](const char *m) { if (errors++ < 10) printf("TB ERROR: %s\n", m); };

    // host: a queue of bridge words plus a small state machine
    std::deque<Word> wq; int hs = 0; u64 n74 = 0, wait_until = 0; uint32_t rdq = 0; int rdw = 0;
    uint32_t par[4]; int boot = 0; double next_word = 0; uint32_t hostcmd_id = 0; u64 rd_left = 0; uint32_t rd_a = 0;
    uint64_t reads = 0, bytes = 0; bool reloaded = false, stalled = false;
    auto word = [&](uint32_t a, uint32_t v) { wq.push_back({a, v}); };
    auto file_size = [&] { fseek(f, 0, SEEK_END); return (u64)ftell(f); };
    // sram
    uint32_t last_a = 0; int stable = 0; int prev_we = 1; int we_low = 0; uint32_t we_a = 0;
    // video
    std::vector<uint8_t> pic; int pw = 0, x = 0, y = 0, lde = 0; double tvs = -1; int eol = -1; int nframe = 0; double first_rate = 0;
    // audio
    int lsclk = 0, llr = 0; uint32_t shift = 0; int nb = 0; int16_t L = 0;

    double t74 = 0, tv = 1000, now = 0, end = ms * 1e9;
    while (now < end) {
        if (t74 <= tv) {                                        // ---- 74.25 MHz edge
            now = t74; t74 += T74; n74++;
            d->ready = n74 > 200;
            // SRAM read data: garbage until address and output enable have been stable
            bool rd = !d->sram_oe_n && d->sram_we_n;
            d->sram_dq_in = rd && stable >= 5 ? sram[d->sram_a] : (uint16_t)(0xBAD0 ^ n74);
            if (rd && d->sram_dq_oe) fail("SRAM bus conflict");
            d->bridge_wr = d->bridge_rd = 0;
            if (!wq.empty()) {
                if (now >= next_word) {
                    d->bridge_wr = 1; d->bridge_addr = wq.front().a; d->bridge_wr_data = wq.front().d; wq.pop_front();
                    next_word = now + 88 * T74;             // the framework's fastest rate, 3.4 MB/s
                }
            } else if (rdw) {                                   // read: data must be there by the next strobe
                if (--rdw == 0) rdq = d->bridge_rd_data;
            } else if (n74 >= wait_until) switch (hs) {
                #define READ(addr, nxt) { d->bridge_rd = 1; d->bridge_addr = addr; rdw = 8; hs = nxt; }
                case 0: word(0xF8000000, 0x434D0000); hs = 1; break;           // Request Status
                case 1: READ(0xF8000000, 2); break;
                case 2: if ((rdq >> 16) != 0x4F4B) { hs = 1; break; }
                        if ((rdq & 0xffff) >= 2) hs = 3; else { hs = 0; wait_until = n74 + 1000; } break;
                case 3: { u64 s = file_size();                                 // slot table, then start
                        word(0xF8002000, 1 | (uint32_t)(s >> 32 << 16)); word(0xF8002004, (uint32_t)s);
                        for (int i = 1; i < 32; i++) { word(0xF8002000 + 8 * i, 0); word(0xF8002004 + 8 * i, 0); }
                        word(0xF8000000, 0x434D008F); word(0xF8000000, 0x434D0010); word(0xF8000000, 0x434D0011);
                        hs = 4; break; }
                case 4: READ(0xF8002004, 5); break;
                case 5: if (rdq != (uint32_t)file_size()) fail("slot table read back"); hs = 10; break;
                case 10:                                                      // poll for target commands
                    if (reload_ms >= 0 && !reloaded && now > reload_ms * 1e9) {
                        reloaded = true; fclose(f); f = fopen(file2.c_str(), "rb"); if (!f) return 2;
                        word(0xF8000020, 1); word(0xF8000024, (uint32_t)file_size()); word(0xF8000000, 0x434D008A); break;
                    }
                    READ(0xF8001000, 11); break;
                case 11: if ((rdq >> 16) != 0x636D) { hs = 10; wait_until = n74 + 2000; break; }
                    hostcmd_id = rdq & 0xffff; word(0xF8001000, 0x62750000);
                    if (hostcmd_id == 0x140) { word(0xF8001000, 0x6F6B0000); hs = 10; }
                    else if (hostcmd_id == 0x180 || hostcmd_id == 0x181) hs = 12;
                    else { fail("unknown target command"); hs = 10; } break;
                case 12: READ(0xF8001004, 13); break;
                case 13: rd_a = rdq; READ(rd_a, 14); break;
                case 14: par[0] = rdq; READ(rd_a + 4, 15); break;
                case 15: par[1] = rdq; READ(rd_a + 8, 16); break;
                case 16: par[2] = rdq; READ(rd_a + 12, 17); break;
                case 17: { par[3] = rdq; hs = 18; reads++; double l = lat_ms;
                    if (stall_ms > 0 && !stalled && now > 0.6 * end) { stalled = true; l += stall_ms; }
                    wait_until = n74 + (u64)(l * 74250);
                    u64 off = par[1] | (hostcmd_id == 0x181 ? (u64)(par[0] >> 16) << 32 : 0);
                    if ((par[0] & 0xffff) != 1) fail("wrong slot id");
                    fprintf(fl, "read t=%.3f off=%llu len=%u\n", now / 1e9, (unsigned long long)off, par[3]);
                    if (off + par[3] > file_size()) { fail("read past end of file"); word(0xF8001000, 0x6F6B0002); hs = 10; break; }
                    fseek(f, off, SEEK_SET); rd_left = par[3]; rd_a = par[2]; bytes += rd_left; break; }
                case 18: {                                                    // one 512-byte burst at a time
                    if (!rd_left) { word(0xF8001000, 0x6F6B0000); hs = 10; break; }
                    uint8_t b[512]; size_t n = fread(b, 1, rd_left < 512 ? rd_left : 512, f);
                    for (size_t i = 0; i < n; i += 4)
                        word(rd_a + i, b[i] << 24 | b[i + 1] << 16 | b[i + 2] << 8 | b[i + 3]);
                    rd_a += n; rd_left -= n;
                    wait_until = n74 + (u64)(n / (kbps * 1000) * 74.25e6); break; }
            }
            uint32_t k = 0x10000000; for (auto &q : keys) if (now >= q.t * 1e9 && now < (q.t + q.dur) * 1e9) k |= q.mask;
            d->cont1_key = k;
            d->clk_74a = 1; d->eval(); d->clk_74a = 0; d->eval();
            if (d->sram_a == last_a && !d->sram_oe_n) stable++; else stable = 0;
            if (d->sram_dq_oe) stable = 0;
            if (!d->sram_we_n) { if (prev_we) { we_a = d->sram_a; we_low = 0; if (d->sram_a != last_a) fail("SRAM address changes as write starts"); }
                we_low++; if (d->sram_a != we_a) fail("SRAM address moved during write"); }
            else if (!prev_we) { if (we_low < 4 || d->sram_a != we_a || !d->sram_dq_oe) fail("SRAM write timing"); sram[we_a] = d->sram_dq_out; }
            prev_we = d->sram_we_n; last_a = d->sram_a;
        } else {                                                // ---- 12.288 MHz edge
            now = tv; tv += TV;
            d->clk_vid = 1; d->eval();
            if (d->video_vs) {
                if (tvs >= 0) { double hz = 1e12 / (now - tvs);
                    if (hz < 47 || hz > 61) fail("refresh rate out of range");
                    uint32_t h[4] = {(uint32_t)pw, (uint32_t)y, (uint32_t)eol, (uint32_t)(tvs / 1e6)};
                    if (pic.size() != (size_t)pw * y * 3) fail("ragged lines");
                    fwrite(h, 4, 4, fv); fwrite(pic.data(), 1, pic.size(), fv); nframe++; }
                tvs = now; pic.clear(); y = 0; x = 0; if (d->video_de || d->video_hs) fail("VS overlaps DE/HS");
            }
            if (d->video_de) { pic.push_back(d->video_rgb >> 16); pic.push_back(d->video_rgb >> 8); pic.push_back(d->video_rgb); x++; }
            else if (lde) { pw = x; x = 0; y++; eol = d->video_rgb >> 13; if (d->video_rgb & 0x1fff) fail("bad end-of-line word"); }
            else if (d->video_rgb) fail("RGB not zero in blanking");
            lde = d->video_de;
            if (d->aud_sclk && !lsclk) {
                if ((int)d->aud_lrck != llr) { nb = 0; shift = 0; llr = d->aud_lrck; }     // delay slot
                else if (nb < 16) { shift = shift << 1 | d->aud_dac; if (++nb == 16) {
                    if (!llr) L = (int16_t)shift; else { int16_t p[2] = {L, (int16_t)shift}; fwrite(p, 2, 2, fa); } } }
            }
            lsclk = d->aud_sclk;
            d->clk_vid = 0; d->eval();
        }
    }
    printf("%d refreshes, %llu reads, %llu bytes, %d errors\n", nframe, (unsigned long long)reads, (unsigned long long)bytes, errors);
    fclose(fv); fclose(fa); fclose(fl);
    fflush(stdout);
    _exit(errors ? 1 : 0);
}
