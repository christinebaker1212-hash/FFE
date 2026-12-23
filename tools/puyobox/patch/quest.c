/* QUEST.EXE: two ASCII letters per 16-bit character code, proportional glyphs. */
typedef unsigned char u8; typedef unsigned short u16; typedef short s16; typedef unsigned int u32;

typedef struct {                /* text window, 0x6c bytes */
    void *obj; int state; s16 homex, homey, x, y; u8 colour, delay, count, f13, chw, chh, lineh, prio, xgap, ygap, effect, flags;
    u8 pad[0x6c - 0x22];
} Win;
extern Win win[];               /* 0x800EF608 */
extern void putc_orig(int w, int c, int a2);

#define SPACE 4                 /* width of a space at the normal size (12) */

static void one(int w, int c) {
    Win *p = &win[w];
    if (c == ' ') { p->flags |= 1; p->x += SPACE * p->chw / 12 + p->xgap; return; }
    putc_orig(w, c, 0);
}

void qputc(int w, int c, int a2) {
    w &= 0xff; c &= 0xffff;
    if (c & 0x8080) { putc_orig(w, c, a2); return; }
    one(w, c & 0xff);
    if (c >> 8) one(w, c >> 8);
}
