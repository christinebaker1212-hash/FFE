/* Scriptable headless Game Boy Color on top of SameBoy's core (two units, link cable).
   Built by tools/gbc/build_emu.sh, driven by tools/gbc/gbemu.py. */
#include <stdlib.h>
#include <string.h>
#ifndef GB_INTERNAL
#define GB_INTERNAL
#endif
#include "Core/gb.h"
#define MAXBP 64
#define MAXLOG 65536
#define MAXAU 512
typedef struct {
    uint32_t px[256 * 224];
    int nbp; uint32_t bp[MAXBP]; int hit; int stop_on_hit;
    uint32_t hits[MAXLOG][8]; int nhits;
    int wlo, whi; int rlo, rhi, rbank; uint32_t wlog[MAXLOG][3]; int nw;
    uint8_t *cov; int covon;
    int vbl; void *peer; bool bit;
    int audit; uint32_t au[MAXAU][4]; int nau; uint16_t splow; /* kind, place of the code, example address, count */
} ctx_t;
#define C(gb) ((ctx_t *)GB_get_user_data(gb))
static uint32_t enc(GB_gameboy_t *gb, uint8_t r, uint8_t g, uint8_t b) { return r | g << 8 | b << 16 | 0xFF000000u; }
static void vbl(GB_gameboy_t *gb, GB_vblank_type_t t) { C(gb)->vbl++; }
static int curbank(GB_gameboy_t *gb, uint16_t a) {
    if (a < 0x4000) return 0;
    if (a < 0x8000) return gb->mbc_rom_bank;
    if (a >= 0xD000 && a < 0xE000) return gb->cgb_ram_bank;
    return 0;
}
static void logcb(GB_gameboy_t *gb, const char *s, GB_log_attributes_t a) {}
/* audit: accesses the hardware does not allow, one row per kind and place in the code */
enum { AU_VRAM_W = 1, AU_VRAM_R, AU_OAM_W, AU_PAL_W, AU_LCD_OFF, AU_SRAM, AU_BANK, AU_DMA, AU_OP, AU_EXEC, AU_FEA0, AU_STACK, AU_ECHO, AU_ROM_W };
static void au(GB_gameboy_t *gb, int kind, uint32_t ex) {
    ctx_t *c = C(gb); uint32_t pc = curbank(gb, gb->pc) << 16 | gb->pc;
    for (int i = 0; i < c->nau; i++) if (c->au[i][0] == kind && c->au[i][1] == pc) { c->au[i][3]++; return; }
    if (c->nau < MAXAU) { uint32_t *a = c->au[c->nau++]; a[0] = kind; a[1] = pc; a[2] = ex; a[3] = 1; }
}
static void au_exec(GB_gameboy_t *gb, uint16_t a, uint8_t op) {
    if (gb->boot_rom_finished == 0) return;
    if (gb->sp < C(gb)->splow && gb->sp >= 0xC000) C(gb)->splow = gb->sp;
    if (op == 0xD3 || op == 0xDB || op == 0xDD || op == 0xE3 || op == 0xE4 || op == 0xEB || op == 0xEC || op == 0xED || op == 0xF4 || op == 0xFC || op == 0xFD) au(gb, AU_OP, a);
    if ((a >= 0x8000 && a < 0xC000) || (a >= 0xE000 && a < 0xFF80)) au(gb, AU_EXEC, a);
    if (gb->sp < 0xC000 || (gb->sp >= 0xE000 && gb->sp < 0xFF80)) au(gb, AU_STACK, gb->sp);
}
static void au_write(GB_gameboy_t *gb, uint16_t a, uint8_t v) {
    if (gb->boot_rom_finished == 0) return;
    int on = gb->io_registers[GB_IO_LCDC] & 0x80, ly; GB_display_sync(gb); ly = gb->io_registers[GB_IO_LY];
    if (a >= 0x8000 && a < 0xA000 && gb->vram_write_blocked) au(gb, AU_VRAM_W, a);
    else if (a >= 0xFE00 && a < 0xFEA0 && gb->oam_write_blocked) au(gb, AU_OAM_W, a);
    else if (a >= 0xFEA0 && a < 0xFF00) au(gb, AU_FEA0, a);
    else if (a >= 0xE000 && a < 0xFE00) au(gb, AU_ECHO, a);
    else if ((a == 0xFF69 || a == 0xFF6B) && gb->cgb_palettes_blocked) au(gb, AU_PAL_W, a);
    else if (a == 0xFF40 && on && !(v & 0x80) && (gb->io_registers[GB_IO_STAT] & 3) != 1) au(gb, AU_LCD_OFF, ly);   /* line 153 reads as LY 0 */
    else if (a >= 0xA000 && a < 0xC000 && !gb->mbc_ram_enable) au(gb, AU_SRAM, a);
    else if (a >= 0x2000 && a < 0x3000 && v >= gb->rom_size / 0x4000) au(gb, AU_BANK, v);
    else if (a >= 0x3000 && a < 0x4000 && (v & 1)) au(gb, AU_BANK, 0x100 | v);
    else if (a >= 0x6000 && a < 0x8000) au(gb, AU_ROM_W, a);
    else if (a == 0xFF55 && !(v & 0x80) && !gb->hdma_on_hblank && on) {    /* a block takes 32 dots; must end before line 0 */
        if (ly < 144 || ((v & 0x7F) + 1) * 32 > (154 - ly) * 456) au(gb, AU_DMA, ly << 8 | v);
    }
}
static void exec_cb(GB_gameboy_t *gb, uint16_t a, uint8_t op) {
    ctx_t *c = C(gb); uint32_t k = curbank(gb, a) << 16 | a;
    if (c->audit) au_exec(gb, a, op);
    if (c->covon && a < 0x8000) c->cov[(a < 0x4000 ? a : (k >> 16) * 0x4000 + (a & 0x3FFF)) & 0x1FFFFF] = 1;
    for (int i = 0; i < c->nbp; i++) if (c->bp[i] == k) {
        if (c->nhits < MAXLOG) {
            uint32_t *h = c->hits[c->nhits++];
            h[0] = k; h[1] = gb->af; h[2] = gb->bc; h[3] = gb->de; h[4] = gb->hl; h[5] = gb->sp;
            h[6] = GB_safe_read_memory(gb, gb->sp) | GB_safe_read_memory(gb, gb->sp + 1) << 8; h[7] = c->vbl;
        }
        c->hit = 1;
    }
}
static bool wr_cb(GB_gameboy_t *gb, uint16_t a, uint8_t v) {
    ctx_t *c = C(gb);
    if (c->audit) au_write(gb, a, v);
    if (a >= c->wlo && a < c->whi && c->nw < MAXLOG) {
        uint32_t *w = c->wlog[c->nw++]; w[0] = curbank(gb, a) << 16 | a; w[1] = v; w[2] = curbank(gb, gb->pc) << 16 | gb->pc;
    }
    return true;
}
static uint8_t rd_cb(GB_gameboy_t *gb, uint16_t a, uint8_t v) {
    ctx_t *c = C(gb);
    if (c->audit && gb->boot_rom_finished) {
        if (a >= 0x8000 && a < 0xA000 && gb->vram_read_blocked && !gb->in_dma_read) au(gb, AU_VRAM_R, a);
        if (a >= 0xA000 && a < 0xC000 && !gb->mbc_ram_enable) au(gb, AU_SRAM, a);
    }
    if (a >= c->rlo && a < c->rhi && (c->rbank < 0 || curbank(gb, a) == c->rbank) && gb->pc != a && c->nw < MAXLOG) {
        uint32_t *w = c->wlog[c->nw++]; w[0] = curbank(gb, a) << 16 | a | 0x80000000u; w[1] = v; w[2] = curbank(gb, gb->pc) << 16 | gb->pc;
    }
    return v;
}
static void ser_start(GB_gameboy_t *gb, bool bit) { C(gb)->bit = bit; }
static bool ser_end(GB_gameboy_t *gb) {
    GB_gameboy_t *p = C(gb)->peer; if (!p) return true;
    bool r = GB_serial_get_data_bit(p); GB_serial_set_data_bit(p, C(gb)->bit); return r;
}
static void ir_cb(GB_gameboy_t *gb, bool on) { GB_gameboy_t *p = C(gb)->peer; if (p) GB_set_infrared_input(p, on); }
GB_gameboy_t *em_new(const uint8_t *boot, int bn, const uint8_t *rom, int rn, int model) {
    GB_gameboy_t *gb = GB_init(GB_alloc(), model);
    ctx_t *c = calloc(1, sizeof *c); c->cov = calloc(1, 0x200000);
    GB_set_user_data(gb, c);
    GB_set_pixels_output(gb, c->px); GB_set_rgb_encode_callback(gb, enc);
    GB_set_vblank_callback(gb, vbl); GB_set_log_callback(gb, logcb);
    GB_set_border_mode(gb, GB_BORDER_NEVER);
    GB_set_color_correction_mode(gb, GB_COLOR_CORRECTION_DISABLED);
    GB_set_turbo_mode(gb, true, true);
    GB_load_boot_rom_from_buffer(gb, boot, bn); GB_load_rom_from_buffer(gb, rom, rn);
    GB_set_serial_transfer_bit_start_callback(gb, ser_start);
    GB_set_serial_transfer_bit_end_callback(gb, ser_end);
    return gb;
}
void em_free(GB_gameboy_t *gb) { ctx_t *c = C(gb); GB_free(gb); GB_dealloc(gb); free(c->cov); free(c); }
void em_link(GB_gameboy_t *a, GB_gameboy_t *b) {
    C(a)->peer = b; C(b)->peer = a; GB_set_infrared_callback(a, ir_cb); GB_set_infrared_callback(b, ir_cb);
}
static void cbs(GB_gameboy_t *gb) {
    ctx_t *c = C(gb);
    GB_set_execution_callback(gb, c->nbp || c->covon || c->audit ? exec_cb : NULL);
    GB_set_write_memory_callback(gb, c->whi > c->wlo || c->audit ? wr_cb : NULL);
    GB_set_read_memory_callback(gb, c->rhi > c->rlo || c->audit ? rd_cb : NULL);
}
void em_bp(GB_gameboy_t *gb, const uint32_t *b, int n, int stop) {
    ctx_t *c = C(gb); c->nbp = n > MAXBP ? MAXBP : n; memcpy(c->bp, b, 4 * c->nbp); c->nhits = 0; c->stop_on_hit = stop; cbs(gb);
}
void em_audit(GB_gameboy_t *gb, int on) { ctx_t *c = C(gb); c->audit = on; c->nau = 0; c->splow = 0xFFFF; cbs(gb); }
int em_nau(GB_gameboy_t *gb) { return C(gb)->nau; }
int em_splow(GB_gameboy_t *gb) { return C(gb)->splow; }
uint32_t *em_au(GB_gameboy_t *gb) { return &C(gb)->au[0][0]; }
void em_seed(uint64_t s) { GB_random_seed(s); }
void em_cov(GB_gameboy_t *gb, int on) { C(gb)->covon = on; cbs(gb); }
uint8_t *em_covp(GB_gameboy_t *gb) { return C(gb)->cov; }
void em_watch(GB_gameboy_t *gb, int wlo, int whi, int rlo, int rhi, int rb) {
    ctx_t *c = C(gb); c->wlo = wlo; c->whi = whi; c->rlo = rlo; c->rhi = rhi; c->rbank = rb; c->nw = 0; cbs(gb);
}
int em_nhits(GB_gameboy_t *gb) { return C(gb)->nhits; }
uint32_t *em_hits(GB_gameboy_t *gb) { return &C(gb)->hits[0][0]; }
int em_nw(GB_gameboy_t *gb) { return C(gb)->nw; }
uint32_t *em_wlog(GB_gameboy_t *gb) { return &C(gb)->wlog[0][0]; }
void em_clear(GB_gameboy_t *gb) { C(gb)->nhits = C(gb)->nw = 0; }
void em_keys(GB_gameboy_t *gb, int m) { GB_set_key_mask(gb, m); }
/* run n frames; returns 1 when a stop-breakpoint was hit */
int em_run(GB_gameboy_t *gb, int n) {
    ctx_t *c = C(gb); c->hit = 0; uint64_t t = 0, lim = (uint64_t)n * 140448;
    while (t < lim) { t += GB_run(gb); if (c->hit && c->stop_on_hit) return 1; c->hit = 0; }
    return 0;
}
void em_run2(GB_gameboy_t *a, GB_gameboy_t *b, int n) {
    int64_t d = 0; uint64_t t = 0, lim = (uint64_t)n * 140448;
    while (t < lim) { if (d >= 0) d -= GB_run(b); else { unsigned x = GB_run(a); d += x; t += x; } }
}
uint32_t *em_px(GB_gameboy_t *gb) { return C(gb)->px; }
void *em_mem(GB_gameboy_t *gb, int kind, size_t *size, uint16_t *bank) { return GB_get_direct_access(gb, kind, size, bank); }
int em_read(GB_gameboy_t *gb, int a) { return GB_safe_read_memory(gb, a); }
uint16_t *em_regs(GB_gameboy_t *gb) { return GB_get_registers(gb)->registers; }
int em_ssize(GB_gameboy_t *gb) { return GB_get_save_state_size(gb); }
void em_save(GB_gameboy_t *gb, uint8_t *b) { GB_save_state_to_buffer(gb, b); }
int em_load(GB_gameboy_t *gb, const uint8_t *b, int n) { return GB_load_state_from_buffer(gb, b, n); }
void em_reset(GB_gameboy_t *gb) { GB_reset(gb); }
