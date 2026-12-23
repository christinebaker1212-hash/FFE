/* PUYO2.EXE, the secrets in the opening of Puyo Puyo Tsu: the step to the next letter is the width of the sprite,
   not always 16 pixels.  Returns the x position in v0 and the step in v1 (both with 12 bits of fraction). */
typedef unsigned short u16; typedef unsigned int u32; typedef unsigned long long u64;
typedef struct { u16 u, v, w, h; short xo, yo; } Frame;
typedef struct { u32 head[3]; Frame f[1]; } Sheet;

u64 step(const char *o) {
    const Sheet *s = *(const Sheet **)(*(const char **)SHEETS + *(const u16 *)(o + 0x6c) * 0x24 + 0x1c);
    return *(const u32 *)(o + 0x50) | (u64)(u32)(s->f[*(const u16 *)(o + 0x6a)].w << 12) << 32;
}
