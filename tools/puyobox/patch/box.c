/* GOCHA1, GOCHA2, HORI2, HORI4, MINPUYO: help line of the option menus and the descriptions of the special attacks */
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned int u32;
typedef struct { u16 x, y, w, h; } Rect;
extern volatile int MENU, LINE, HOLD;
extern void end_task(u8 *t);
extern int LoadImage(Rect *r, void *p);
#define I(t, o) (*(int *)((t) + (o)))
extern const u8 *const glyph[96]; extern const u8 adv[96];      /* 4 bit pixels, 16 rows of (adv + 1) / 2 bytes */
extern const char *const help[46];
static u16 b0[160] = {1}, b1[160] = {1}, b2[160] = {1}, last[16] = {1}; static int cur = 1, px = 1; static Rect to[3] = {{1}};

static __attribute__((noinline)) void draw(u16 *l, int c, int x) {
    int i, k, w = adv[c]; const u8 *g = glyph[c];
    for (i = 0; i < 16; i++) for (k = 0; k < w; k++) {
        int v = g[i * ((w + 1) >> 1) + (k >> 1)] >> (k & 1) * 4 & 15, p = x + k;
        if (v) l[i * 10 + (p >> 2)] |= v << (p & 3) * 4;
    }
}

void help_task(u8 *t) {                          /* +50 line has begun, +54 line, +A0 text, +A4 +A8 menu position, +B0 letter */
    const char *s; int c, i, k, w, n = 2, f = 0, x0; u16 *l; Rect *r;
    if (I(t, 0xa4) != MENU || I(t, 0xa8) != LINE) { end_task(t); return; }
    if (HOLD) return;
    s = help[I(t, 0xa0)] + I(t, 0xb0);
    if (!*s) { end_task(t); return; }
    if (*s == '\n') { s++; I(t, 0xb0)++; I(t, 0x54)++; I(t, 0x50) = 0; }
    if (!I(t, 0x50)) { px = 0; I(t, 0x50) = 1; for (i = 0; i < 16; i++) last[i] = 0; }
    if (++cur > 2) cur = 0;
    l = cur == 0 ? b0 : cur == 1 ? b1 : b2; r = &to[cur]; x0 = px >> 2;
    for (i = 0; i < 160; i++) l[i] = 0;
    for (i = 0; i < 16; i++) l[i * 10] = last[i];                /* 10 words a row, from the word where the last letter ended */
    while (n && *s && *s != '\n') {
        c = *s++ - ' '; I(t, 0xb0)++; if (c) { n--; f = 1; draw(l, c, px - x0 * 4); }
        px += adv[c];
    }
    for (i = 0; i < 16; i++) last[i] = l[i * 10 + (px >> 2) - x0];
    if (f) { r->x = 0x340 + x0; r->y = 0x1e0 + I(t, 0x54) * 16; w = 64 - x0; if (w > 10) w = 10; else for (i = 0; i < 16; i++) for (k = 0; k < w; k++) l[i * w + k] = l[i * 10 + k]; r->w = w; r->h = 16; LoadImage(r, l); }
}

extern u32 *get_packet(void); extern void put_packet(u32 *p);
extern u8 *volatile const DRAW, *volatile const SHEETS;         /* current drawing environment, table of loaded pictures */
extern u8 names[]; extern const char *const attack[54]; extern const u8 su[96], sv[96], sw[96];

void attack_text(int x, int y, u8 *str) {
    int n = (str - names) / 0x84, d = (str - names) % 0x84 != 0, c, x0 = x; const char *s = attack[n * 2 + d]; u8 *q = SHEETS + 0xc54;
    u32 *p = get_packet(), *ot = (u32 *)(DRAW + 0xc4); int px_ = *(u16 *)q & 0x3ff, py = *(u16 *)(q + 2);
    while ((c = *s++)) {
        if (c == '\n') { y += 12; x = x0; continue; }
        c -= ' ';
        if (c) {
            p[0] = 4 << 24 | (*ot & 0xffffff); *ot = (*ot & 0xff000000) | ((u32)p & 0xffffff);
            p[1] = 0x64808080; p[2] = y << 16 | (x & 0xffff); p[3] = 0x7906 << 16 | sv[c] << 8 | su[c]; p[4] = 12 << 16 | sw[c]; p += 5;
        }
        x += sw[c];
    }
    p[0] = 1 << 24 | (*ot & 0xffffff); *ot = (*ot & 0xff000000) | ((u32)p & 0xffffff);
    p[1] = 0xe1000000 | (*(short *)(q + 8) & 3) << 7 | (py & 0x100) >> 4 | px_ >> 6 | (py & 0x200) << 2; p += 2;
    put_packet(p);
}
