/* English text engine for RPG Tsukuru Advance (thumb, linked at 0x08800000).
 * See docs/rta-text-engine.md, "How the English is drawn". */
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned int u32; typedef signed char s8;

/* ---- tables written by build.py ---- */
extern const u32 STR_OFF[];            /* offsets into STR_DATA by string id */
extern const u8  STR_DATA[];           /* ASCII, 0x0a = new line, 0x0b-0x10 + n = name code, 0 = end */
extern const u8  FONT_ADV[2][96];
extern const u8  FONT_ROW[2][96][12];
extern const u32 NIB[256];             /* 8 pixels -> 8 nibbles of 0xf */

#define JPFONT ((const u32*)0x0872b184)
#define JPMASK ((const u32*)0x0873a184)
#define BGPAT  ((const u32* const*)0x080f21e8)
#define CTX    (*(u8**)0x02010124)
#define DMA3   ((volatile u32*)0x040000d4)
typedef int (*namefn)(u16*, int, int);
#define GETNAME ((namefn)0x080dee05)

#define FILL1 0x00ff
#define FILL2 0x08ff

__attribute__((noinline)) void rta_overflow(const u16 *s, int len, int w) { __asm__ volatile("" : : "r"(s), "r"(len), "r"(w)); }

/* token at s -> string id, *n = units used; -1 = not a token */
int tok(const u16 *s, int *n) {
    int c = s[0], id;
    if (c & 0x8000) { id = c & 0x7fff; *n = 1; }
    else if (c >= 0x860 && c < 0x8ff) { id = c - 0x860; *n = 1; }
    else if (c > 0x900 && c < 0xa00 && (s[1] & 0xff) >= 0x20) { id = ((c & 0xff) - 1) * 224 + (s[1] & 0xff) - 0x20; *n = 2; }
    else return -1;
    while (s[*n] == FILL1 || s[*n] == FILL2) ++*n;
    return id;
}
static inline const u8 *str(int id) { return STR_DATA + STR_OFF[id]; }
static inline int ascii(int c) {       /* JP glyph codes that have an English-font shape */
    if (c >= '0' && c <= '9') return c;
    if (c >= 'A' && c <= 'Z') return c;
    if (c >= 'a' && c <= 'z') return c;
    switch (c) { case 0x20: case '!': case '%': case '+': case ',': case '-': case '.': case ':': case '?': return c; case 0x40: return '~'; }
    return 0;
}

struct pen { u32 *dst; int x, max; u32 fg; int shift, f, only; };  /* dst 0 = measure only */

static void put_en(struct pen *p, int ch) {
    int i = ch - 0x20;
    if (p->dst && ch != ' ' && p->x < p->max && p->x > -8) {
        const u8 *r = FONT_ROW[p->f][i]; int x = p->x, y;
        for (y = 2; y < 14; y++) {
            u32 b = *r++;
            if (!b) continue;
            if (x < 0) b >>= -x;
            {
                int cx = x < 0 ? 0 : x, s = (cx & 7) * 4; u32 m = NIB[b], *d = p->dst + (cx >> 3) * 16 + y, a = m << s;
                *d = (*d & ~a) | (a & p->fg);
                if (s && (cx >> 3) * 8 + 8 < p->max) { a = m >> (32 - s); d += 16; *d = (*d & ~a) | (a & p->fg); }
            }
        }
    }
    p->x += FONT_ADV[p->f][i];
}
static void put_jp(struct pen *p, int c) {
    if (p->dst && c != 0x20 && p->x < p->max && p->x > -8) {
        const u32 *g = JPFONT + (c >> 1) * 12, *k = JPMASK + (c >> 2) * 12; int x = p->x, y, cx = x < 0 ? 0 : x, s = (cx & 7) * 4;
        for (y = 2; y < 14; y++) {
            u32 v = ((*g++ >> (2 * (c & 1))) & 0x33333333) << p->shift, m = ((*k++ >> (c & 3)) & 0x11111111) * 15, *d = p->dst + (cx >> 3) * 16 + y;
            if (x < 0) { v >>= -x * 4; m >>= -x * 4; }
            *d = (*d & ~(m << s)) | (v << s);
            if (s && (cx >> 3) * 8 + 8 < p->max) { d += 16; *d = (*d & ~(m >> (32 - s))) | (v >> (32 - s)); }
        }
    }
    p->x += 8;
}

static void units(struct pen *p, const u16 *s, int len, int en);
/* the name a control code stands for, as glyph codes / tokens */
static void getname(u16 *b, int kind, int n) {
    int i; for (i = 0; i < 20; i++) b[i] = 0;
    if (kind == 0x0b && n >= 1 && n <= 8) {
        const u16 *h = (const u16*)(CTX + 0x41c + (n - 1) * 0x60);
        if (!h[0]) { b[0] = 0x20; return; }
        for (i = 0; i < 6; i++) b[i] = h[i];
    } else {
        static const u8 T[6] = {0, 2, 4, 5, 3, 6};
        GETNAME(b, T[kind - 0x0b], n);
    }
}
static void line(struct pen *p, const u8 *t) {
    int c;
    while ((c = *t++) && c != 0x0a) {
        if (c >= 0x0b && c <= 0x10) { u16 b[20]; getname(b, c, *t++); units(p, b, 18, 1); }
        else put_en(p, c);
    }
}
static void units(struct pen *p, const u16 *s, int len, int en) {
    int i = 0, n;
    while (i < len && s[i]) {
        int id = tok(s + i, &n);
        if (id >= 0) {
            const u8 *t = str(id); int c;
            for (;;) { line(p, t); while ((c = *t) && c != 0x0a) t += (c >= 0x0b && c <= 0x10) ? 2 : 1; if (!c) break; t++; put_en(p, ' '); }
            i += n;
        } else { int a = en ? ascii(s[i]) : 0; if (a) put_en(p, a); else put_jp(p, s[i]); i++; }
    }
}
static const u8 *nthline(const u8 *t, int k) {
    while (k > 0 && *t) { int c = *t++; if (c == 0x0a) k--; else if (c >= 0x0b && c <= 0x10) t++; }
    return t;
}
static void bgfill(u32 *dst, int len, int bg) {
    const u32 *b = BGPAT[bg];
    while (len-- > 0) { DMA3[0] = (u32)b; DMA3[1] = (u32)dst; DMA3[2] = 0x84000010; (void)DMA3[2]; dst += 16; }
}
/* message cell 01 LLL CCCC IIIIIII : line L, column C, 7 bits of the string id (low on even columns, high on odd) */
#define ISCELL(c) (((c) & 0xc000) == 0x4000)
static int cellid(const u16 *s) {
    int c = s[0], o, d = (c >> 7) & 1;
    if (d) o = s[-1]; else { o = s[1]; if (!ISCELL(o) || (o >> 7) != ((c >> 7) + 1)) o = s[-1]; }
    if (!ISCELL(o)) return -1;
    return d ? ((c & 127) << 7 | (o & 127)) : ((o & 127) << 7 | (c & 127));
}

/* replaces 0x0801023c */
void draw(u32 *dst, const u16 *s, u32 len_, u32 bg_, u32 fg_) {
    int len = len_ & 255, bg = bg_ & 255, shift = fg_ & 255, i, n, has = 0;
    struct pen p; u32 fg = 0x22222222u << shift;
    bgfill(dst, len, bg);
    for (i = 0; i < len && s[i]; i++) { if (ISCELL(s[i])) { has = 2; break; } if (tok(s + i, &n) >= 0) { has = 1; break; } }
    p.fg = fg; p.shift = shift; p.f = 0;
    if (has == 1) {
        p.dst = 0; p.x = 0; units(&p, s, len, 1);
        if (p.x - 1 > len * 8) {
            p.f = 1; p.x = 0; units(&p, s, len, 1);
            if (p.x - 1 > len * 8) rta_overflow(s, len, p.x);
        }
        p.dst = dst; p.x = 0; p.max = len * 8; units(&p, s, len, 1);
        return;
    }
    for (i = 0; i < len && s[i]; ) {
        int c = s[i];
        if (ISCELL(c)) {
            int id = cellid(s + i), k = 1; const u8 *t;
            while (i + k < len && ISCELL(s[i + k]) && (s[i + k] >> 7) == (c >> 7) + k && ((c >> 7) & 15) + k < 16) k++;
            if (id >= 0) {
                t = nthline(str(id), (c >> 11) & 7);
                p.f = 0; p.dst = 0; p.x = 0; line(&p, t);
                if (p.x - 1 > 128) { p.f = 1; p.x = 0; line(&p, t); if (p.x - 1 > 128) rta_overflow(s, 16, p.x); }
                p.dst = dst + i * 16; p.max = k * 8; p.x = -8 * ((c >> 7) & 15); line(&p, t);
            }
            i += k; continue;
        }
        if (c != 0x20) { p.dst = dst + i * 16; p.x = 0; p.max = 8; p.f = 0; put_jp(&p, c); }
        i++;
    }
}

/* lay out string id as message cells: every 8 pixels of a line is one "character" */
int cells(u16 *dst, int id, int room) {
    const u8 *t = str(id); int l = 0, n = 0;
    for (;;) {
        struct pen p; int k, c; const u8 *e = t;
        p.dst = 0; p.x = 0; p.f = 0; line(&p, t);
        if (p.x - 1 > 128) { p.f = 1; p.x = 0; line(&p, t); }
        while ((c = *e) && c != 0x0a) e += (c >= 0x0b && c <= 0x10) ? 2 : 1;
        k = (p.x - 1 + 7) >> 3; if (p.x <= 0) k = 0; else if (k < 2) k = 2; if (k > 16) k = 16;
        for (c = 0; c < k && n < room; c++) dst[n++] = 0x4000 | l << 11 | c << 7 | ((c & 1) ? id >> 7 : id & 127);
        l++;
        if (!*e || l == 8) break;
        if (k < 16 && n < room) dst[n++] = 0x0a;
        t = e + 1;
    }
    return l;
}
/* expand tokens in a glyph string to typed letters (for the editors and for the user's own messages) */
int letters(u16 *dst, const u16 *s, int room) {
    int i = 0, n, k = 0;
    while (s[i] && k < room) {
        int id = tok(s + i, &n);
        if (id < 0) { dst[k++] = s[i++]; continue; }
        const u8 *t = str(id); int c;
        while ((c = *t) && k < room) {
            t++;
            if (c >= 0x0b && c <= 0x10) c = c << 8 | *t++;
            else if (c == '~') c = 0x40; else if (c == '\'') c = 0xe8; 
            dst[k++] = c;
        }
        i += n;
    }
    dst[k] = 0; return k;
}
/* replaces 0x080df220: message text -> box text, returns the number of lines */
/* returns the index of the last line */
int expand(const u16 *src, u16 *dst, u8 *ctx) {
    int i, n, k = 0, col = 0, ln = 0, id;
    for (i = 0; i < 128; i++) dst[i] = 0;
    id = tok(src, &n);
    if (id >= 0) return cells(dst, id, 128) - 1;
    for (i = 0; src[i] && k < 128; i++) {
        int c = src[i];
        if (c >= 0xb00 && c < 0x1100) {
            u16 b[20], e[20]; int j; getname(b, c >> 8, c & 255); letters(e, b, 18);
            if (!b[0]) continue;
            for (j = 0; e[j] && j < 9; j++) {
                dst[k++] = e[j]; if (k == 128) return ln;
                if (++col > 15) { col = 0; if (++ln > 7) return 7; }
            }
            continue;
        }
        dst[k++] = c;
        if (c == 0x0a) { col = 0; if (++ln > 7) return 7; }
        else if (++col > 15) { col = 0; if (++ln > 7) return 7; }
    }
    return ln;
}
