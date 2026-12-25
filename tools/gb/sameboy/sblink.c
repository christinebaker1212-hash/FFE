/* Two SameBoy consoles (Game Boy Color) in step, joined by the link cable: link-mode tests (tools/spa/test/link.py).
 * Links SameBoy's own core objects, no libretro.
 * usage: sblink ROM ROM2 BOOTROM [OFFSET]   (console 1 runs OFFSET 8 MHz cycles ahead: another phase)
 * commands (one a line), each answered with one line; C = the console, 0 or 1:
 *   f N K0 K1        N frames (console 0's), the keys held (a b s t u d l r, or -)  -> "ok FRAME"
 *   r C ADDR N       read memory as the CPU sees it (hex)
 *   R C BANK ADDR N  read work RAM ($D000-$DFFF: BANK)     P C BANK ADDR HEX  write it
 *   s C PATH         screenshot (PPM)
 *   x 0|1            the cable out / in
 *   p C              pc sp af bc de hl
 *   n                bytes each console finished (as the clock's master)
 *   S PATH / L PATH  both consoles' states (PATH.0, PATH.1)
 *   q
 * build: tools/gb/sameboy/build_sblink.sh */
#include "gb.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static GB_gameboy_t g[2];
static uint32_t px[2][256 * 224];
static uint8_t *cart[2]; static size_t cartn[2];
static bool sent[2]; static int plugged = 1; static unsigned bits[2];

static uint32_t enc(GB_gameboy_t *gb, uint8_t r, uint8_t gr, uint8_t b) { return r << 16 | gr << 8 | b; }
static int who(GB_gameboy_t *gb) { return gb == &g[1]; }
static void st(GB_gameboy_t *gb, bool bit) { sent[who(gb)] = bit; }
static bool en(GB_gameboy_t *gb) {
	int i = who(gb); bits[i]++;
	if (!plugged) return true;
	bool r = GB_serial_get_data_bit(&g[!i]); GB_serial_set_data_bit(&g[!i], sent[i]); return r;
}
static void keys(int c, const char *s) {
	bool k[GB_KEY_MAX] = {0};
	for (; *s; s++) switch (*s) {
		case 'r': k[GB_KEY_RIGHT] = 1; break; case 'l': k[GB_KEY_LEFT] = 1; break;
		case 'u': k[GB_KEY_UP] = 1; break;    case 'd': k[GB_KEY_DOWN] = 1; break;
		case 'a': k[GB_KEY_A] = 1; break;     case 'b': k[GB_KEY_B] = 1; break;
		case 's': k[GB_KEY_SELECT] = 1; break; case 't': k[GB_KEY_START] = 1; break;
	}
	for (int i = 0; i < GB_KEY_MAX; i++) GB_set_key_state(&g[c], i, k[i]);
}
static long ahead = 0;                  /* console 0's time less console 1's (8 MHz) */
static bool vb[2];
static void vbl(GB_gameboy_t *gb, GB_vblank_type_t t) { (void) t; vb[who(gb)] = true; }
static void step(void) {
	if (ahead <= 0) ahead += GB_run(&g[0]); else ahead -= GB_run(&g[1]);
}
static uint8_t *load(const char *p, size_t *n) {
	FILE *f = fopen(p, "rb"); if (!f) { perror(p); exit(1); }
	fseek(f, 0, SEEK_END); *n = ftell(f); fseek(f, 0, SEEK_SET);
	uint8_t *b = malloc(*n); if (fread(b, 1, *n, f) != *n) exit(1); fclose(f); return b;
}
int main(int argc, char **argv) {
	if (argc < 4) { fprintf(stderr, "usage: sblink ROM ROM2 BOOTROM [OFFSET]\n"); return 2; }
	for (int i = 0; i < 2; i++) {
		size_t n; GB_init(&g[i], GB_MODEL_CGB_E);
		GB_set_pixels_output(&g[i], px[i]); GB_set_rgb_encode_callback(&g[i], enc);
		GB_set_color_correction_mode(&g[i], GB_COLOR_CORRECTION_DISABLED);
		GB_set_border_mode(&g[i], GB_BORDER_NEVER);
		GB_set_vblank_callback(&g[i], vbl);
		uint8_t *b = load(argv[3], &n); GB_load_boot_rom_from_buffer(&g[i], b, n); free(b);
		cart[i] = load(argv[1 + i], &cartn[i]); GB_load_rom_from_buffer(&g[i], cart[i], cartn[i]);
		GB_set_sample_rate(&g[i], 0);
		GB_set_serial_transfer_bit_start_callback(&g[i], st);
		GB_set_serial_transfer_bit_end_callback(&g[i], en);
	}
	ahead = argc > 4 ? atol(argv[4]) : 0;
	setvbuf(stdout, NULL, _IOLBF, 0);
	char l[4200]; long fr = 0;
	while (fgets(l, sizeof l, stdin)) {
		char a[5][2100] = {{0}}; int n = sscanf(l, "%2099s %2099s %2099s %2099s %2099s", a[0], a[1], a[2], a[3], a[4]);
		if (n < 1) continue;
		int c = a[1][0] == '1'; char k = a[0][0];
		if (k == 'f') {
			int cnt = atoi(a[1]); keys(0, n > 2 ? a[2] : "-"); keys(1, n > 3 ? a[3] : "-");
			for (int i = 0; i < cnt; i++) { vb[0] = false; while (!vb[0]) step(); fr++; }
			printf("ok %ld\n", fr);
		} else if (k == 'r') {
			unsigned ad = strtoul(a[2], 0, 16); int cnt = atoi(a[3]);
			for (int i = 0; i < cnt; i++) printf("%02X", GB_safe_read_memory(&g[c], ad + i));
			printf("\n");
		} else if (k == 'R' || k == 'P') {
			size_t sz; uint16_t bk; uint8_t *w = GB_get_direct_access(&g[c], GB_DIRECT_ACCESS_RAM, &sz, &bk);
			unsigned b = strtoul(a[2], 0, 16), ad = strtoul(a[3], 0, 16);
			size_t o = ad < 0xD000 ? ad - 0xC000 : b * 0x1000 + ad - 0xD000;
			if (k == 'R') { int cnt = atoi(a[4]); for (int i = 0; i < cnt; i++) printf("%02X", w[o + i]); printf("\n"); }
			else { for (int i = 0; a[4][2 * i] && a[4][2 * i + 1]; i++) { char h[3] = {a[4][2 * i], a[4][2 * i + 1], 0}; w[o + i] = strtoul(h, 0, 16); } printf("ok\n"); }
		} else if (k == 'V') {				/* V console bank address(8000-9FFF) n */
			size_t sz; uint16_t bk; uint8_t *w = GB_get_direct_access(&g[c], GB_DIRECT_ACCESS_VRAM, &sz, &bk);
			unsigned o = strtoul(a[2], 0, 16) * 0x2000 + strtoul(a[3], 0, 16) - 0x8000; int cnt = atoi(a[4]);
			for (int i = 0; i < cnt; i++) printf("%02X", w[o + i]);
			printf("\n");
		} else if (k == 's') {
			FILE *f = fopen(a[2], "wb"); if (f) { fprintf(f, "P6\n160 144\n255\n");
				for (int i = 0; i < 160 * 144; i++) { uint32_t p = px[c][i]; fputc(p >> 16, f); fputc(p >> 8, f); fputc(p, f); } fclose(f); }
			printf("ok\n");
		} else if (k == 'x') { plugged = c; printf("ok\n"); }
		else if (k == 'p') { GB_registers_t *r = GB_get_registers(&g[c]); printf("%04X %04X %04X %04X %04X %04X\n", r->pc, r->sp, r->af, r->bc, r->de, r->hl); }
		else if (k == 'n') printf("%u %u\n", bits[0] / 8, bits[1] / 8);
		else if (k == 'S' || k == 'L') {
			int bad = 0; char p[2200];
			for (int i = 0; i < 2; i++) { snprintf(p, sizeof p, "%s.%d", a[1], i); bad |= k == 'S' ? GB_save_state(&g[i], p) : GB_load_state(&g[i], p); }
			printf(bad ? "err\n" : "ok\n");
		} else if (k == 'q') break;
		else printf("?\n");
	}
	return 0;
}
