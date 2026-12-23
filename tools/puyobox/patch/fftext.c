/* PUYO1.EXE / PUYO2.EXE: the text of the attract demos, written into a picture in video memory.
   Replaces the MoveImage of one character: the sprite list gives letter n as the rectangle at x = sheet + n. */
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned int u32;
typedef struct { u16 x, y, w, h; } Rect;
extern int LoadImage(Rect *r, void *p);
extern const u8 *const glyph[96]; extern const u8 adv[96];      /* 4 bit pixels, 16 rows of (adv + 1) / 2 bytes */
static u16 line[2][16][38] = {{{1}}}; static int px = 1, cur = 1; static Rect to = {1, 1, 1, 1};

int letter(Rect *r, int x, int y) {
    int n = (r->x & 63) + (r->y & 1) * 64, i, k, w = adv[n]; const u8 *g = glyph[n]; u16 (*l)[38];
    if (x == 0x3c0 || y != to.y) {                              /* a new line: the other buffer, so that a waiting transfer stays whole */
        cur ^= 1; px = 0; l = line[cur]; for (i = 0; i < 16; i++) for (k = 0; k < 38; k++) l[i][k] = 0;
    }
    l = line[cur];
    if (g) for (i = 0; i < 16; i++) for (k = 0; k < w; k++) {
        int v = g[i * ((w + 1) >> 1) + (k >> 1)] >> (k & 1) * 4 & 15, p = px + k;
        if (v && p < 152) l[i][p >> 2] |= v << (p & 3) * 4;
    }
    px += w; to.x = 0x3c0; to.y = y; to.w = 38; to.h = 16; LoadImage(&to, l); return 0;
}
