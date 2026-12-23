/* PUYO2.EXE: the introduction of the opponent before a stage, with proportional letters.
   Text: ' '..'~' letters, '\n', 1 n = wait, 2 = finished signal, 0 = end */
typedef unsigned char u8; typedef unsigned short u16;
extern volatile int G_RUN, G_READY;
extern u8 *new_task(void *fn, int list);
extern void end_task(u8 *t), sound(int, int, int, int, int, int), letter_task(u8 *t);
#define I(t, o) (*(int *)((t) + (o)))
#define S(t, o) (*(u16 *)((t) + (o)))
extern const u8 glyph[96], adv[96];

static void show(u8 *t) {
    u8 *p = (u8 *)I(t, 0xa0), *o; int c;
    if (!G_RUN) { end_task(t); return; }
    if (--I(t, 0x98)) return;
    for (;;) {
        c = *p++;
        if (c > ' ') break;
        if (c == ' ') I(t, 0x50) += adv[0] << 12;
        else if (c == '\n') { I(t, 0x50) = 32 << 12; I(t, 0x54) += 24 << 12; }
        else if (c == 1) { I(t, 0x98) = *p++; I(t, 0xa0) = (int)p; return; }
        else if (c == 2) G_READY = 1;
        else { end_task(t); return; }
    }
    if (I(t, 0x9c) ^= 1) sound(0, 1, 0x40, 4, 0, 0);
    o = new_task(letter_task, 4);
    S(o, 0x70) = 1; I(o, 0x50) = I(t, 0x50); I(o, 0x54) = I(t, 0x54); o[0x73] = 1; S(o, 0x6c) = 0x88; S(o, 0x6a) = glyph[c - ' ']; S(o, 0x6e) = 0x10;
    I(t, 0x50) += adv[c - ' '] << 12; I(t, 0x98) = 1; I(t, 0xa0) = (int)p;
}

void intro(u8 *text) {
    u8 *t = new_task(show, 4);
    I(t, 0x50) = 32 << 12; S(t, 0x70) = 0; I(t, 0x54) = 40 << 12; I(t, 0x98) = 2; I(t, 0x9c) = 0; I(t, 0xa0) = (int)text;
}
