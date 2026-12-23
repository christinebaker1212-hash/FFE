/* PUYO1.EXE / PUYO2.EXE: speech bubbles of the comic scenes with proportional letters.
   Text: x y w h, then ' '..'~' letters, '\n', 1 = end, 2 = end but the bubble stays, 3 clear, 4 n speed, 5 n wait, 6 n wait after the text */
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned int u32;
extern volatile int G_FLY, G_BUBBLE, G_LETTERS, G_TAIL, G_DONE, G_SHEET, G_W, G_H, G_X, G_Y;
extern u8 *new_task(void *fn, int list);
extern void end_task(u8 *t), draw_bubble(int x, int y, int w, int h), sound(int, int, int, int, int, int), letter_task(u8 *t);
#define I(t, o) (*(int *)((t) + (o)))
#define S(t, o) (*(u16 *)((t) + (o)))
extern const u8 glyph[96], adv[96];             /* index and width of every letter from ' ' on */

static u8 *text = (u8 *)1; static int px = 1, cleared = 1;

static void letter(u8 *t, int c) {
    u8 *o = new_task(letter_task, 4);
    S(o, 0x70) = 1; I(o, 0x50) = (G_X * 8 + px) << 12; I(o, 0x54) = (I(t, 0x54) * 3 + G_Y) << 15;
    o[0x73] = LAYER; S(o, 0x6a) = glyph[c - ' '] + 0x1e; S(o, 0x6e) = 0x30; S(o, 0x6c) = G_SHEET;
}

void talk(u8 *t) {
    int c;
    if (G_FLY) { G_DONE = 1; end_task(t); return; }
#ifdef P1
    c = I(t, 0xa4);
    if (c > 0) { I(t, 0xa4) = --c; if (c <= 0 && cleared) { cleared = 0; G_LETTERS = 0; } return; }
#else
    if (I(t, 0xa4)) { I(t, 0xa4)--; return; }
#endif
    if (I(t, 0xac) == 1) { G_BUBBLE = 0; end_task(t); return; }
    if (I(t, 0xac) == -1) { G_LETTERS = 0; end_task(t); return; }
    if (!G_LETTERS) G_LETTERS = 1;
    for (;;) {
        c = *text++;
        if (c > ' ') {
            letter(t, c); px += adv[c - ' '];
            if (c != '.' && *text > ' ' && *text != '.') { c = *text++; letter(t, c); px += adv[c - ' ']; }
            I(t, 0xa4) = I(t, 0xa8); sound(1, 1, 0x40, 4, 0, 0); return;
        }
        switch (c) {
        case ' ': px += adv[0]; break;
        case '\n': px = 0; I(t, 0x54)++; break;
        case 1: I(t, 0xac) = 1; goto end;
        case 2: I(t, 0xac) = -1; end: I(t, 0xa4) = I(t, 0x98); G_DONE = 1; return;
#ifdef P1
        case 3: px = 0; I(t, 0x54) = 0; I(t, 0xa4) = 0x2b; cleared = 1; return;
#else
        case 3: px = 0; I(t, 0x54) = 0; I(t, 0xa4) = 1; G_LETTERS = 0; return;
#endif
        case 4: I(t, 0xa8) = *text++; break;
        case 5: I(t, 0xa4) = *text++; return;
        case 6: I(t, 0x98) = *text++; return;
        }
    }
}

/* script operation E0 */
void say(u8 *p) {
    u8 *q = *(u8 **)(p + 0x1c), *s = *(u8 **)(q + 4), *t;
    G_TAIL = (signed char)q[1]; G_DONE = 0;
    draw_bubble(s[0] - 1, s[1] - 1, s[2] + 1, s[3] + 1);
    G_X = s[0]; G_Y = s[1]; G_W = s[2]; G_H = s[3]; text = s + 4; px = 0; cleared = 0;
    t = new_task(talk, 5);
#ifdef P1
    I(t, 0xa4) = 2;
#else
    I(t, 0xa4) = 0;
#endif
    S(t, 0x70) = 0; I(t, 0x58) = 0; I(t, 0xa8) = 1; I(t, 0xac) = 0; I(t, 0x98) = 0x28; I(t, 0x50) = 0; I(t, 0x54) = 0;
    G_BUBBLE = 1; G_LETTERS = 1; *(u8 **)(p + 0x1c) = q + 8;
}
