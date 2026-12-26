/* English text engine for RPG Tsukuru Advance (thumb, linked at 0x08800000).
 * See docs/rta-text-engine.md, "How the English is drawn". */
typedef unsigned char u8; typedef unsigned short u16; typedef unsigned int u32; typedef signed char s8;

/* ---- tables written by build.py ---- */
extern const u32 STR_OFF[];            /* offsets into STR_DATA by string id */
extern const u8  STR_DATA[];           /* ASCII, 0x0a = new line, 0x0b-0x10 + n = name code, 0 = end;
                                          0x13 n = go to column n, 0x14 / 0x15 = condensed / normal letters;
                                          2 = capitalise what follows, 3 = next name in capitals, 4 n = centre this line in n cells;
                                          { | } = heart, note, spade */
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
#define FILL3 0x00fe                    /* one in eight: 16 bytes ff at the start of a 4 KB block mean an erased save chip to the game */
#define FILL(c) ((c) == FILL1 || (c) == FILL2 || (c) == FILL3)

__attribute__((noinline)) void rta_overflow(const u16 *s, int len, int w) { __asm__ volatile("" : : "r"(s), "r"(len), "r"(w)); }

/* token at s -> string id, *n = units used; -1 = not a token */
int tok(const u16 *s, int *n) {
    int c = s[0], id;
    if (c & 0x8000) { id = c & 0x7fff; *n = 1; }
    else if (c >= 0x860 && c < 0x8ff) { id = c - 0x860; *n = 1; }
    else if (c > 0x900 && c < 0xa00 && (s[1] & 0xff) >= 0x20) { id = ((c & 0xff) - 1) * 224 + (s[1] & 0xff) - 0x20; *n = 2; }
    else return -1;
    while (FILL(s[*n])) ++*n;
    return id;
}
#define DYN     ((u8*)0x02011b38)       /* 0x500 bytes taken from the start of the heap (literal at 0x080eb6f8) */
#define DYNID   16383
static inline const u8 *str(int id) { return id == DYNID ? DYN : STR_DATA + STR_OFF[id]; }
/* length of the item at t: letter, name code (kind, number) or raw glyph (1, high, low) */
static inline int step(int c) { return c == 1 ? 3 : (c >= 0x0b && c <= 0x10) || c == 0x13 || c == 4 ? 2 : 1; }
static inline int ascii(int c) {       /* JP glyph codes that have an English-font shape */
    if (c >= '0' && c <= '9') return c;
    if (c >= 'A' && c <= 'Z') return c;
    if (c >= 'a' && c <= 'z') return c;
    switch (c) { case 0x20: case '!': case '%': case '+': case ',': case '-': case '.': case ':': case '?': return c; case 0x40: return '~';
        case 0x833: return '('; case 0x834: return ')'; case 0x837: return '='; case 0x842: return '<'; case 0x843: return '>'; case 0x846: return '$';
        case 0x847: return '{'; case 0x848: return '}'; case 0x84a: return '|'; case 0x857: case 0x858: return '\''; case 0x85a: return '/'; }
    return 0;
}

static int typed(int c) {              /* and back: the glyph code a player could type */
    switch (c) { case '~': return 0x40; case '(': case '[': return 0x833; case ')': case ']': return 0x834; case '=': return 0x837;
        case '<': return 0x842; case '>': return 0x843; case '$': return 0x846; case '{': return 0x847; case '}': return 0x848; case '|': return 0x84a;
        case '\'': case '"': return 0x858; case '/': return 0x85a; case ';': return ','; case '&': return '+'; case '*': return 0x2a; }
    return c;
}
int letters(u16 *dst, const u16 *s, int room);
struct pen { u32 *dst; int x, max; u32 fg; int shift, f, cap; u8 *rec; int grid, over, whole, one; };  /* dst 0 = measure only */

static void put_en(struct pen *p, int ch) {
    int i;
    if (p->cap) { if (ch >= 'a' && ch <= 'z') ch -= 32; if (p->cap == 1) p->cap = 0; }
    i = ch - 0x20;
    if (p->rec) *p->rec++ = ch;
    if (p->dst && ch != ' ' && p->x < p->max && p->x > -8 && !(p->whole && p->x + FONT_ADV[p->f][i] - 1 > p->max)) {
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
    if (p->rec) { *p->rec++ = 1; *p->rec++ = 128 | c >> 7; *p->rec++ = 128 | (c & 127); }
    if (p->dst && c != 0x20 && p->x < p->max && p->x > -8) {
        const u32 *g = JPFONT + (c >> 1) * 12, *k = JPMASK + (c >> 2) * 12; int x = p->x, y, cx = x < 0 ? 0 : x, s = (cx & 7) * 4;
        for (y = 2; y < 14; y++) {
            u32 v = ((*g++ >> (2 * (c & 1))) & 0x33333333) << p->shift, m = ((~*k++ >> (c & 3)) & 0x11111111) * 15, *d = p->dst + (cx >> 3) * 16 + y;
            if (x < 0) { v >>= -x * 4; m >>= -x * 4; }
            *d = (*d & ~(m << s)) | (v << s);
            if (s && (cx >> 3) * 8 + 8 < p->max) { d += 16; *d = (*d & ~(m >> (32 - s))) | (v >> (32 - s)); }
        }
    }
    p->x += 8;
}

static void units(struct pen *p, const u16 *s, int len, int en);
static void template(struct pen *p, const u16 *s, int len, const u8 *t);
/* the name a control code stands for, as glyph codes / tokens */
static void getname(u16 *b, int kind, int n) {
    int i; for (i = 0; i < 20; i++) b[i] = 0;
    if (kind == 0x0b && n >= 1 && n <= 8 && !CTX) GETNAME(b, 1, n);       /* data editors: no game is running */
    else if (kind == 0x0b && n >= 1 && n <= 8) {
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
        if (c >= 0x0b && c <= 0x10) { u16 b[20]; getname(b, c, *t++); units(p, b, 18, 1); if (p->cap != 1) p->cap = 0; }
        else if (c == 1) { put_jp(p, (t[0] & 127) << 7 | (t[1] & 127)); t += 2; }
        else if (c == 2 || c == 3) p->cap = c - 1;
        else if (c == 0x13) p->x = 8 * *t++;
        else if (c == 0x14 || c == 0x15) p->f = 0x15 - c;
        else if (c == 0x16) { if (!p->one) put_en(p, 's'); }
        else if (c == 4) {
            int w = 8 * *t++; struct pen q = *p; q.dst = 0; q.rec = 0; q.x = 0; line(&q, t); if (q.x < w) p->x += (w - q.x + 1) >> 1;
        }
        else put_en(p, c);
    }
}
/* A string put together from pieces, one of which is an English pattern (first byte 5): the pattern is drawn, with
 * 6 'k' = the k-th other piece ('L' = the last), 7 = the first number, 8 = the second number, 9 = the third. */
static int piece(const u16 *s, int len, int i, int *num) {      /* end of the piece at i */
    int n, j = i;
    if (tok(s + i, &n) >= 0) { *num = 0; return i + n; }
    *num = 1;
    while (j < len && s[j] && tok(s + j, &n) < 0) { if (s[j] != 0x20 && (s[j] < '0' || s[j] > '9')) *num = 0; j++; }
    return j;
}
static void template(struct pen *p, const u16 *s, int len, const u8 *t) {
    int c;
    for (; (c = *t); t++) {
        int want, i, e, num, k = 0, last = -1, lend = 0;
        if (c < 6 || c > 9) {
            if (c == 1) { put_jp(p, (t[1] & 127) << 7 | (t[2] & 127)); t += 2; } else if (c == 2) p->cap = 1; else put_en(p, c);
            continue;
        }
        want = c == 6 ? *++t : c - 7 + '1';
        for (i = 0; i < len && s[i]; i = e) {
            int id = tok(s + i, &num); if (id >= 0 && *str(id) == 5) { e = i + num; continue; }
            e = piece(s, len, i, &num);
            if ((c != 6) == num) { k++; last = i; lend = e; if (k == want - '0') break; }
        }
        if (last >= 0 && (k == want - '0' || want == 'L')) {
            if (num && c != 6) { while (last < lend && s[last] == 0x20) last++; }
            units(p, s + last, lend - last, 1);
        }
    }
}
/* With p->grid (a line of a table) blanks keep what follows them on its original column, and numbers keep their 8 pixel digits. */
static void units(struct pen *p, const u16 *s, int len, int en) {
    int i = 0, n, grid = p->grid, num = 0; p->grid = 0;
    for (; i < len && s[i]; i++) {                          /* pieces around a pattern: the pattern is the whole text */
        int id = tok(s + i, &n);
        if (id >= 0) { const u8 *t = str(id); if (*t == 5) { template(p, s, len, t + 1); p->grid = grid; return; } i += n - 1; }
    }
    i = 0;
    while (i < len && s[i]) {
        int id = tok(s + i, &n);
        if (id >= 0) {
            const u8 *t = str(id); int c;
            p->one = i > 0 && s[i - 1] == '1' && (i < 2 || s[i - 2] < '0' || s[i - 2] > '9');       /* "1 step", "2 steps" */
            for (;;) { line(p, t); while ((c = *t) && c != 0x0a) t += step(c); if (!c) break; t++; put_en(p, ' '); }
            i += n; num = 0; continue;
        }
        if (grid && s[i] == 0x20) {
            int j = i; while (j < len && s[j] == 0x20) j++;
            num = j < len && s[j] >= '0' && s[j] <= '9';
            if (j < len && s[j] && (num || j - i > 1)) { if (p->x > 8 * j) { p->over = 1; put_en(p, ' '); } else p->x = 8 * j; }
            else put_en(p, ' ');
            i = j; continue;
        }
        if (s[i] < '0' || s[i] > '9') num = 0;
        { int a = en && !num ? ascii(s[i]) : 0; if (a) put_en(p, a); else put_jp(p, s[i]); i++; }
    }
    p->grid = grid;
}
static const u8 *nthline(const u8 *t, int k) {
    while (k > 0 && *t) { int c = *t; if (c == 0x0a) k--; t += step(c); }
    return t;
}
static void bgfill(u32 *dst, int len, int bg) {
    const u32 *b = BGPAT[bg];
    while (len-- > 0) { DMA3[0] = (u32)b; DMA3[1] = (u32)dst; DMA3[2] = 0x84000010; (void)DMA3[2]; dst += 16; }
}
/* font for line l of message string t: both lines of a page use the condensed one if either needs it */
static int pagefont(const u8 *t, int l) {
    int k;
    for (k = l & ~1; k < (l & ~1) + 2; k++) {
        const u8 *u = t; int j = k, c; struct pen p;
        while (j > 0 && *u) { c = *u; if (c == 0x0a) j--; u += step(c); }
        if (j) break;
        p.dst = 0; p.x = 0; p.f = 0; p.cap = 0; p.rec = 0; p.grid = 0; p.over = 0; p.whole = 0; line(&p, u);
        if (p.x - 1 > 128) return 1;
    }
    return 0;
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
    p.fg = fg; p.shift = shift; p.f = 0; p.cap = 0; p.rec = 0; p.grid = 1; p.over = 0; p.whole = 0;
    if (has == 1) {
        p.dst = 0; p.x = 0; units(&p, s, len, 1);
        if (p.x - 1 > len * 8 || p.over) {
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
                p.f = pagefont(str(id), (c >> 11) & 7); p.dst = 0; p.x = 0; line(&p, t);
                if (p.x - 1 > 128) rta_overflow(s, 16, p.x);
                p.dst = dst + i * 16; p.max = k * 8; p.x = -8 * ((c >> 7) & 15);
                /* cut off for good (a preview, not a line being typed out): leave out the letter that does not fit */
                p.whole = !(ISCELL(s[i + k]) && (s[i + k] >> 7) == (c >> 7) + k); if (((c >> 7) & 15) + k == 16) p.whole = 0;
                line(&p, t); p.whole = 0;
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
        p.dst = 0; p.x = 0; p.f = pagefont(str(id), l); p.cap = 0; p.rec = 0; p.grid = 0; p.over = 0; p.whole = 0; line(&p, t);
        while ((c = *e) && c != 0x0a) e += step(c);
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
            else if (c == 1) { c = (t[0] & 127) << 7 | (t[1] & 127); t += 2; }
            else if (c == 0x13) { while (k < 8 * 16 && k < *t && k < room) dst[k++] = 0x20; t++; }
            else if (c >= 2 && c <= 4) continue;
            else if (c >= 0x14 && c < 0x20) continue;
            else c = typed(c);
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
            for (j = 0; e[j]; j++) {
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

/* Text the game has put together in a message box buffer: names, numbers and ROM strings, one after another.
 * If any of it is ours, write it out as one English text (DYN), wrap it and lay it out as cells. */
#define ISTEXT(c) (!ISCELL(c))
static int wide(const u8 *a, const u8 *b, int f) {
    int x = 0; while (a < b) { if (*a == 1) x += 8; else if (*a >= 0x20) x += FONT_ADV[f][*a - 0x20]; a += step(*a); } return x - 1;
}
void finish(u16 *b) {
    int i, n, has = 0, first = -1; struct pen p; u8 *o, *t, *w;
    if ((u32)b >> 24 != 2 && (u32)b >> 24 != 3) return;
    for (i = 0; i < 128 && b[i]; i++) {
        if (ISCELL(b[i])) return;
        if ((n = tok(b + i, &has)) >= 0) { if (!i && !b[has]) { first = n; i += has; break; } first = -2; break; }
    }
    if (first == -1) return;
    if (first >= 0 && *str(first) != 5) { for (i = 0; i < 128; i++) b[i] = 0; cells(b, first, 127); return; }
    /* 1. write it out; a line break in a piece stays one */
    p.dst = 0; p.x = 0; p.f = 0; p.cap = 0; p.rec = DYN; p.grid = 0; p.over = 0; p.whole = 0; p.max = 0; p.fg = 0; p.shift = 0;
    for (i = 0; i < 128 && b[i]; ) {
        int id = tok(b + i, &n);
        if (id >= 0) {
            const u8 *s = str(id);
            if (*s == 5) { p.rec = DYN; template(&p, b, 128, s + 1); break; }
            for (;;) { int c; line(&p, s); while ((c = *s) && c != 0x0a) s += step(c); if (!c) break; s++; *p.rec++ = 0x0a; }
            i += n;
        } else { int a = ascii(b[i]); if (b[i] == 0x0a) *p.rec++ = 0x0a; else if (a) put_en(&p, a); else put_jp(&p, b[i]); i++; }
        if (p.rec > DYN + 0x2c0) break;
    }
    *p.rec = 0;
    /* 2. wrap at spaces */
    for (o = DYN, w = 0, t = DYN; ; ) {
        int c = *t;
        if (c == 0 || c == 0x0a || c == ' ') {
            if (w && wide(o, t, 0) > 128) { *w = 0x0a; o = w + 1; w = 0; }
            if (c == ' ') w = t;
            if (c == 0x0a) { o = t + 1; w = 0; }
            if (!c) break;
        }
        t += step(c);
    }
    for (i = 0; i < 128; i++) b[i] = 0;
    cells(b, DYNID, 127);
}

/* ---- game titles: 16 pixel letters, every one a sprite, 12 to a line ----
 * A line of letters and digits only is put together from the game's own Latin letters and cut into 16 pixel slices, each passed on as one "character" (0xe000 | line << 5 | slice). */
#define TCODE1 ((const u16*)0x0810fed8)     /* 256 characters, widths at 0x08110108 */
#define TCODE2 ((const u16*)0x081100d8)     /* 24 more, widths at 0x08110308 */
#define TW1 ((const u16*)0x08110108)
#define TW2 ((const u16*)0x08110308)
struct title { u16 tb[32]; u16 g[2][32]; u32 buf[32]; };
#define TT ((struct title*)(DYN + 0x300))
static int tglyph(int c) { int i; if (c == 0x20) return 999; for (i = 0; i < 256; i++) if (TCODE1[i] == c) return i; for (i = 0; i < 23; i++) if (TCODE2[i] == c) return 256 + i; return -1; }
static int tadv(int g) { return g == 999 ? 6 : (g < 256 ? TW1[g] : TW2[g - 256]) - 1; }
static void tprep(const u16 *s) {
    u16 t[64]; int i = 0, l, k = 0, n = 0;
    struct title *T = TT;
    letters(t, s, 60);
    for (l = 0; l < 2; l++) {
        int j = i, x = 0, sp = -1, spx = 0, lat = 1, a, m = 0;
        for (; t[j] && t[j] != 0x0a; j++) {
            if (!ascii(t[j])) lat = 0;
            if (t[j] == 0x20) { sp = j; spx = x; }
            if ((a = tglyph(t[j])) < 0) lat = 0; else x += tadv(a);
            if (lat ? x > 192 && !l && sp > i : 0) { j = sp; x = spx; break; }
        }
        if (lat && j > i) {
            for (a = i; a < j && m < 31; a++) T->g[l][m++] = tglyph(t[a]);
            T->g[l][m] = 0xffff; n = (x + 1 + 15) >> 4; if (n > 12) n = 12;
            for (a = 0; a < n; a++) T->tb[k++] = 0xe000 | l << 5 | a;
        } else {
            if (j > i + 12) j = i + 12;
            for (a = i, n = 0; a < j; a++, n++) T->tb[k++] = t[a];
        }
        i = j; if (t[i] == 0x0a || (lat && t[i] == 0x20)) i++;
        if (!l) { if (n < 12 || (t[i - 1] == 0x0a && i)) T->tb[k++] = 0x0a; }
    }
    T->tb[k] = 0;
}
static u32 *tslice(u8 *w, u8 *adv, int ch, const u8 *f1, const u8 *f2) {
    struct title *T = TT; const u16 *g = T->g[(ch >> 5) & 1]; int x = -16 * (ch & 31), i, y, r, end;
    for (i = 0; i < 32; i++) T->buf[i] = 0;
    for (; *g != 0xffff; x += tadv(*g++)) {
        const u32 *f; if (*g == 999 || x <= -16 || x >= 16) continue;
        f = (const u32*)(*g < 256 ? f1 + *g * 128 : f2 + (*g - 256) * 128);
        for (y = 0; y < 16; y++) for (i = 0; i < 16; i++) {
            int v = f[(y >> 3) * 16 + (i >> 3) * 8 + (y & 7)] >> 4 * (i & 7) & 15, px = x + i;
            if (v && px >= 0 && px < 16) { u32 *d = &T->buf[(y >> 3) * 16 + (px >> 3) * 8 + (y & 7)]; r = 4 * (px & 7); *d = (*d & ~(15u << r)) | (u32)v << r; }
        }
    }
    end = x + 1; if (end > 16) end = 16; if (end < 1) end = 1;
    *(u16*)w += end; *adv = end;
    return T->buf;
}
typedef u32 *(*tgfn)(u8*, int, int, int, const u8*, const u8*);
u32 *title_glyph_a(u8 *o, int l, int i, int ch, const u8 *f1, const u8 *f2) {
    if ((ch & 0xf000) == 0xe000) return tslice(o + 28 + 2 * l, o + 80 + i, ch, f1, f2);
    return ((tgfn)0x0805d361)(o, l, i, ch, f1, f2);
}
u32 *title_glyph_b(u8 *o, int l, int i, int ch, const u8 *f1, const u8 *f2) {
    if ((ch & 0xf000) == 0xe000) return tslice(o + 16 + 2 * l, o + 68 + i, ch, f1, f2);
    return ((tgfn)0x0805d429)(o, l, i, ch, f1, f2);
}
void title_a(u8 *o, const u16 *s) { tprep(s + 2); ((void(*)(u8*, const u16*))0x0805d135)(o, TT->tb - 2); }
void title_b(u8 *o) { u16 **p = (u16**)(o + 4), *q = *p; tprep(q); *p = TT->tb; ((void(*)(u8*))0x08063d1d)(o); *p = q; }
/* options, user game mode: the title is quoted there line by line; an English title is one line */
u32 *title_quote(void) {
    u32 *p = ((u32*(*)(void))0x08007cd1)(); const u16 *s = (const u16*)(*p + 4); u16 *t = (u16*)(DYN + 0x310); int i, n;
    if (tok(s, &n) < 0) return p;
    while (n > 1 && FILL(s[n - 1])) n--;
    for (i = 0; i < n; i++) t[i] = s[i];
    t[n] = 0; *(u32*)(DYN + 0x300) = (u32)(t - 2); return (u32*)(DYN + 0x300);
}

/* 0x080e1958: memcpy of a help text into its typewriter box */
void help_copy(u8 *d, const u8 *s, int n) { int i; for (i = 0; i < n; i += 2) *(u16*)(d + i) = *(const u16*)(s + i); finish((u16*)(d + 4)); }

/* ---- text entry screen (object o: +0x5c parameters {type, page | flags, .., u16 *text}, +0x60 page, +0x1aa text being typed) ---- */
#define KBTMP ((u16*)(DYN + 0x300))
static const u16 *kb_text(u8 *o, u16 *dst) {   /* the text as typed letters; messages wrapped at the 16 letters of a line */
    u8 *par = *(u8**)(o + 0x5c); const u16 *s = *(const u16**)(par + 4); int i, n, has = 0, k, col, sp;
    for (i = 0; i < 128 && s[i]; i++) if (tok(s + i, &n) >= 0) has = 1;
    if (!has) return 0;
    n = letters(dst, s, 128); if (n > 128) n = 128;
    if (par[0] == 11) {
        for (k = col = 0, sp = -1; k < n; k++) {
            if (dst[k] == 0x0a) { col = 0; sp = -1; continue; }
            if (dst[k] == 0x20) sp = k;
            if (++col > 16) { if (sp >= 0) { dst[sp] = 0x0a; col = k - sp; sp = -1; } else col = 1; }
        }
    }
    return dst;
}
void kb_load(u8 *o) {
    u8 *par = *(u8**)(o + 0x5c); u16 **p = (u16**)(par + 4), *q = *p; u16 *t = (u16*)kb_text(o, KBTMP);
    if (t) *p = t;
    ((void(*)(u8*))0x080de7dd)(o); *p = q;
    if (t) {                           /* room is what the Japanese text took, not what the typed letters take */
        int (*bytes)(const u16*) = (int(*)(const u16*))0x0800ffbd; int a = bytes(q), b = bytes(t);
        if (a > b) *(u16*)(o + 0x70) += a - b;
    }
}
void kb_store(u8 *o) {                 /* text left as it was stays the original string */
    const u16 *t = kb_text(o, KBTMP), *b = (const u16*)(o + 0x1aa); int i;
    if (t) { for (i = 0; i < 128 && t[i] == b[i] && t[i]; i++); if (i == 128 || t[i] == b[i]) return; }
    ((void(*)(u8*))0x080de851)(o);
}
/* tiles of the first keyboard page: a screen that would open on the first kana page opens on the letters */
void kb_tiles(u8 *o, int id, int base) {
    void (*load)(u8*, int, int) = (void(*)(u8*, int, int))0x08015acd;
    load(o, id, base); if (o[0x60] == 0) o[0x60] = 2;
    if (o[0x60] == 2) load(o, 341, base); else if (o[0x60] == 1) load(o, 340, base);
}

/* replaces 0x0800ff74: glyph codes -> save bytes; a ROM string becomes the 3-byte token 09 hh ll */
int encode(const u16 *s, u8 *d, int room) {
    u8 *o = d; int c, n;
    while (room > 0 && (c = *s)) {
        if (c & 0x8000) {
            int id = tok(s, &n);
            if (n == 1 && id < 159) { id += 0x860; *o++ = id >> 8; *o++ = id; s++; room--; continue; }      /* one glyph: two bytes */
            *o++ = 9; *o++ = id / 224 + 1; *o++ = id % 224 + 0x20;
            s += n; room -= n; for (n -= 3; n > 0; n--) *o++ = n & 7 ? 0xff : 0xfe; continue;
        }
        if (c >> 8) *o++ = c >> 8;
        *o++ = c; s++; room--;
    }
    *o++ = 0; return o - d;
}

/* cells a string needs in a window that takes its size from the text (menus, notices); the Japanese length if that is enough */
int needs(const u16 *s) {
    int n = ((int(*)(const u16*))0x0800ff1d)(s), i, k, has = 0, a, b; struct pen p;
    for (i = 0; i < n; i++) if (tok(s + i, &k) >= 0) has = 1;
    if (!has) return n;
    p.dst = 0; p.x = 0; p.f = 0; p.cap = 0; p.rec = 0; p.grid = 1; p.over = 0; p.whole = 0; p.max = 0; p.fg = 0; p.shift = 0;
    units(&p, s, n, 1); a = p.x - 1;
    p.f = 1; p.x = 0; units(&p, s, n, 1); b = p.x - 1;
    if (a <= 8 * n || b <= 8 * n) return n;
    a = (a + 7) >> 3; return a <= 26 ? a : (b + 7) >> 3;
}
/* exactly the cells a name covers, for centring */
int maker_cells(const u16 *s) {
    int n = ((int(*)(const u16*))0x0800ff1d)(s), k; struct pen p;
    if (tok(s, &k) < 0) return n;
    p.dst = 0; p.x = 0; p.f = 0; p.cap = 0; p.rec = 0; p.grid = 1; p.over = 0; p.whole = 0; p.max = 0; p.fg = 0; p.shift = 0;
    units(&p, s, n, 1); k = (p.x + 6) >> 3; return k < n ? k : n;
}
/* replaces 0x080df048: a message as rows of 17 for the lists and pages of the editors; mode 1 = game title. Returns the number of lines */
int rows(const u16 *src, u16 *dst, u32 mode) {
    int i, n, id, col = 0, ln = 0, w = ((const u16*)0x0812d138)[mode & 1];
    for (i = 0; i < 136; i++) dst[i] = 0;
    id = tok(src, &n);
    if (id >= 0) {
        u16 b[130]; for (i = 0; i < 130; i++) b[i] = 0;
        cells(b, id, 128);
        for (i = 0; b[i] && ln < 8; i++) {
            if (b[i] == 0x0a) { if (col < 16) dst[ln * 17 + col] = 0x0a; ln++; col = 0; }
            else {
                int l = (b[i] >> 11) & 7; if (l != ln) { ln = l; col = 0; }    /* a full line has no line break */
                dst[ln * 17 + col++] = b[i];
            }
        }
        return ln < 8 ? ln + 1 : 8;
    }
    for (i = 0; i < 128 && src[i]; i++) {
        int c = src[i]; u16 b[20], e[20]; int j = 0; e[1] = 0; e[0] = c;
        if (c >= 0xb00 && c < 0x1100) { getname(b, c >> 8, c & 255); letters(e, b, 18); }
        if (c == 0x0a) { dst[ln * 17 + col] = c; col = 0; if (++ln > 7) return 7; continue; }
        for (; e[j]; j++) { dst[ln * 17 + col] = e[j]; if (++col >= w) { col = 0; if (++ln > 7) return 7; } }
    }
    return col ? ln + 1 : ln;
}
