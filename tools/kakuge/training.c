/* Turbo battles and Training mode for Kakuge Yarou.
 *
 * Built by training.py (gcc for MIPS I) and linked at 0x800BCD40, in main RAM
 * the original game never uses; training.py also makes the small patches in the
 * executable that call the hook_* functions below. The game's variables are
 * reached through the game's own global pointer (0x80069D80), which keeps the
 * code short; so are the module's, which sit in a freed table at 0x800635DC. Everything drawn uses the
 * game's own sprite and box routines.
 */
typedef unsigned char u8;
typedef signed char s8;
typedef unsigned short u16;
typedef short s16;
typedef unsigned int u32;
typedef int s32;

#define W(a) (*(volatile u32 *)(a))
#define S(a) (*(volatile s32 *)(a))
#define H(a) (*(volatile u16 *)(a))
#define B(a) (*(volatile u8 *)(a))

/* game functions (addresses in training.py) */
extern void g_pads(void);                       /* read both controllers */
extern void g_history(void);                    /* store this tick's fight input */
extern void g_object(void);                     /* run the current object */
extern void g_collide(void);                    /* hits, camera, end of round */
extern void g_drawall(void);                    /* sprites of all objects */
extern void g_sprite(void *spr, void *ot, int pri);
extern void g_box(void *box, void *ot, int pri);
extern void g_sound(int n);
extern int g_rand(void);
extern int g_setaction(int n);
extern void g_text(const char *s, int x, int y, int cells);
extern void g_loadimage(void *rect, const void *data);
extern void g_applysound(void);
extern const u8 g_font[];                       /* widths of 0x20-0x7F */
extern const u8 icons[], icon_clut[];           /* training.py */

/* game variables (addresses in training.py) */
extern volatile u32 FRAME;
extern volatile u32 HIST_I;
#define HIST      ((volatile u32 *)0x8009EEC8)
extern volatile u32 OBJ_I;
extern volatile u32 OBJ_P;
extern volatile u32 PRESSED;
extern volatile u32 REPEAT;
extern volatile u32 PAD1;
extern volatile u32 PAD2;
extern volatile u32 PRESS1;
extern volatile u32 PRESS2;
extern volatile u32 REP1;
extern volatile u32 REP2;
extern volatile u32 PAUSED;
extern volatile s32 PHASE;                 /* -1 menus, 0 intro, 1 fight, 2-4 over */
extern volatile u32 LIVE;                 /* pausing allowed */
extern volatile u32 FREEZE;
extern volatile u32 DEMO;
extern volatile u32 TIMER;
extern volatile u32 KIND;                 /* 1 = two fighters */
extern volatile u32 MENU_SEL;
extern volatile u32 MODE;
extern volatile u32 CPU2;
extern volatile u32 DRAWBUF;
extern volatile s32 CAM_X;
extern volatile s32 CAM_Y;
#define TURBO     B(0x8008FA26)                 /* new option, unused byte of the settings */
#define OBJS      0x80087910

typedef struct {
    u32 type, draw; s32 x, y, vx, vy; u32 f18, f1c, f20, f24, f28, f2c, f30;
    u32 anim, count, f3c, f40, f44, f48, f4c;
    u8 p, p2, face, spr; u32 state, flags, f5c, f60, action, f68, f6c, next, f74, f78, f7c;
} Obj;
typedef struct { s32 x, y, f8, life, f10, f14, f18, f1c; u32 stock, gauge; u8 rest[0x118 - 0x28]; } Fighter;
#define P(i)  ((Obj *)(0x80087E90 - (i) * 0x80))
#define F(i)  ((Fighter *)(0x8006A718 + (i) * 0x118))
#define HITBOX(o) ((u8 *)(0x8006A970 + (o)->spr * 200))

#define F_BUSY  0x1000          /* attacking or being hit */
#define F_GUARD 0x2000
#define F_STUN  0x10000000
#define F_AIR   0x400
#define F_CROUCH 0x200

typedef struct { u32 attr; s16 x, y; u16 w, h, tpage; u8 u, v; u16 cx, cy; u8 r, g, b; s16 mx, my, sx, sy; s32 rot; } Spr;
typedef struct { u32 attr; s16 x, y; u16 w, h; u8 r, g, b; } Box;

#define TX 960                  /* private VRAM: 960-1023, 160-223 */
#define TY 160
#define TPAGE 0x0F
#define CELLS 72
#define ROWS 7
#define RECMAX 600

enum { D_STAND, D_CROUCH, D_JUMP, D_CPU, D_PAD2, D_PLAY };
enum { M_ACTION, M_GUARD, M_LIFE, M_GAUGE, M_SPEED, M_HIST, M_METER, M_INFO, M_BOXES,
       M_RECORD, M_RESET, M_QUIT, M_N };

u32 sel14;                      /* highlighted main-menu row in the title picture */
static u8 training, ready, turbo_acc, slow, cursor;
static u8 set[M_RECORD];
static u8 wait, rec, guarding, seen[2], run, idle;
static u16 rec_n, rec_pos, full_t;
static s16 n;                   /* frames in the frame meter */
static u8 meter[2][CELLS];
static u32 last_anim[2], last_count[2], timer0;
static s32 life0[2], startup, active, recover, freed[2];
static u8 first, stunned;
static u32 move[2];
static u8 had[2];
static s32 combo, damage, combo_max;
static u8 hv[ROWS], hn[ROWS];
static u8 buf[RECMAX];
static void *ot;

static const char *const label[M_N] = {
    "Dummy Action", "Dummy Guard", "Life", "Super Gauge", "Game Speed", "Input History",
    "Frame Meter", "Damage Info", "Hitboxes", "Record Dummy", "Reset Positions", "Quit Training" };
static const char *value[M_RECORD][6] = {
    { "Stand", "Crouch", "Jump", "CPU", "Controller 2", "Playback" },
    { "None", "All", "After First Hit", "Random" },
    { "Refill", "Always Full" }, { "Normal", "Always Full" },
    { "100%", "75%", "50%", "25%" },
    { "ON", "OFF" }, { "ON", "OFF" }, { "ON", "OFF" }, { "OFF", "ON" } };
static const u8 count[M_RECORD] = { 6, 4, 2, 2, 4, 2, 2, 2, 2 };

#define T1 __attribute__((section(".text1"), noinline))    /* small freed areas in the EXE */
#define T2 __attribute__((section(".text2"), noinline))

/* ------------------------------------------------------------ drawing */
static void sprite(int x, int y, int u, int v, int w, int h, int clut, u32 rgb, int pri)
{
    Spr s;
    s.attr = 0; s.x = x; s.y = y; s.w = w; s.h = h; s.tpage = TPAGE; s.u = u; s.v = TY + v;
    s.cx = clut ? TX : 80; s.cy = clut ? TY + 60 : 483;
    s.r = rgb; s.g = rgb >> 8; s.b = rgb >> 16;
    s.mx = s.my = 0; s.sx = s.sy = 4096; s.rot = 0;
    g_sprite(&s, ot, pri);
}

static void box(int x, int y, int w, int h, u32 rgb, u32 attr, int pri)
{
    Box b;
    b.attr = attr; b.x = x; b.y = y; b.w = w; b.h = h;
    b.r = rgb; b.g = rgb >> 8; b.b = rgb >> 16;
    g_box(&b, ot, pri);
}

#define SHADE 0x40000000        /* half-transparent */
#define WHITE 0x808080
#define GREY  0x505050
#define YELLOW 0x208080
static int text(int x, int y, const char *s, u32 rgb, int pri)
{
    int c, a;
    while ((c = (u8)*s++)) {
        c -= 32;
        a = g_font[c];
        if (c)
            sprite(x - ((8 - a) >> 1), y, (c & 31) * 8, (c >> 5) * 16, 8, 14, 0, rgb, pri);
        x += a;
    }
    return x;
}

static int number(int x, int y, int v, int plus, u32 rgb, int pri)
{
    char t[8];
    int i = 7, neg = v < 0;
    if (neg) v = -v;
    t[7] = 0;
    do { t[--i] = '0' + v % 10; v /= 10; } while (v);
    if (neg) t[--i] = '-';
    else if (plus && t[i] != '0') t[--i] = '+';
    return text(x, y, t + i, rgb, pri);
}

static T1 void load_gfx(void)
{
    char line[34];
    s16 r[4];
    int i, k;
    for (k = 0; k < 3; k++) {
        line[0] = 3;                            /* one glyph per 8-px cell */
        for (i = 0; i < 32; i++) line[i + 1] = 32 + k * 32 + i;
        line[33] = 0;
        g_text(line, TX, TY + k * 16, 32);
    }
    r[0] = TX; r[1] = TY + 48; r[2] = 36; r[3] = 11;
    g_loadimage(r, icons);
    r[1] = TY + 60; r[2] = 16; r[3] = 1;
    g_loadimage(r, icon_clut);
}

/* -------------------------------------------------------------- input */
static int flip(int v)          /* back/forward of one fighter as the other's */
{
    if (P(0)->face == P(1)->face) return v;
    return (v & ~3) | ((v & 1) << 1) | ((v >> 1) & 1);
}

static void push_history(int v)
{
    int i;
    if (F(0)->f8) v = (v & ~3) | ((v & 1) << 1) | ((v >> 1) & 1);   /* 1 left, 2 right */
    if (v == hv[0]) { if (hn[0] < 99) hn[0]++; return; }
    for (i = ROWS - 1; i > 0; i--) { hv[i] = hv[i - 1]; hn[i] = hn[i - 1]; }
    hv[0] = v; hn[0] = 1;
}

/* in place of g_history: the dummy's input for this tick */
void hook_input(void)
{
    volatile u32 *h = HIST + HIST_I;
    int v, d;
    g_history();
    if (!training || PHASE != 1) return;
    if (wait) { h[0] = 0; if (!PAD1) wait = 0; }    /* the press that closed the menu */
    v = h[0] & 0xff;
    d = 0;
    if (rec == 2) rec = 2 - !wait;              /* starts once the buttons are up */
    else if (rec == 1) {
        d = flip(v);
        h[0] = v = 0;
        buf[rec_n++] = d;
        if (rec_n >= RECMAX) rec = 0;
    } else switch (set[M_ACTION]) {
    case D_CROUCH: d = 8; break;
    case D_JUMP: d = 4; break;
    case D_PAD2: d = h[256]; break;
    case D_PLAY:
        if (rec_n) {
            d = buf[rec_pos];
            if (++rec_pos >= rec_n) rec_pos = 0;
        }
        break;
    }
    h[256] = d;
    CPU2 = !rec && set[M_ACTION] == D_CPU;
    push_history(v);
}

static T1 void place(int p, s32 x)
{
    Obj *o = P(p);
    u32 save = OBJ_P;
    o->x = F(p)->x = x; o->y = F(p)->y = 0x690000;
    o->vx = o->vy = 0;
    o->flags &= ~(F_BUSY | F_GUARD | F_STUN | F_AIR | F_CROUCH);
    o->next = 0; o->action = 0;
    OBJ_P = (u32)o;
    g_setaction(1);
    OBJ_P = save;
}

static T1 void reset_positions(void)
{
    s32 a = 0x3c0000, b = 0x640000;
    if (PAD1 & 0x8000) { a = 0x200000; b = 0x0c0000; }
    if (PAD1 & 0x2000) { a = 0x800000; b = 0x940000; }
    place(0, a); place(1, b);
    run = 0; combo = 0;
}

static void menu(void)
{
    int k = PRESS1, r = REP1, d = 0;
    PRESSED = 0;
    if (r & 0x5000) {
        cursor = r & 0x1000 ? (cursor ? cursor - 1 : M_N - 1) : (cursor + 1) % M_N;
        g_sound(1);
    }
    if (k & 0x840) goto close;
    if (r & 0x8000) d = -1;
    if (r & 0x2000) d = 1;
    if (cursor < M_RECORD) {
        if (k & 0x20) d = 1;
        if (d) {
            set[cursor] = (set[cursor] + count[cursor] + d) % count[cursor];
            g_sound(2);
            if (cursor == M_ACTION) rec_pos = 0;
        }
    } else if (k & 0x20) {
        if (cursor == M_RECORD) { rec = 2; rec_n = rec_pos = 0; set[M_ACTION] = D_PLAY; }
        if (cursor == M_RESET) reset_positions();
        if (cursor == M_QUIT) { training = 0; CPU2 = 0; PAUSED = 2; PRESSED = 0x800; return; }
        goto close;
    }
    return;
close:
    wait = 1;
    PAUSED = 1;                                 /* "continue" of the original menu */
    PRESSED = 0x800;
}

/* g_pads moves on in the input history every frame, also when nothing runs */
static void hold_history(void) { HIST_I = (HIST_I - 1) & 0xff; }

/* in place of g_pads, once a frame */
void hook_pads(void)
{
    int i;
    u32 t;
    g_pads();
    sel14 = MENU_SEL * 14;
    if (PAUSED == 3) PAUSED = 0;                /* slow motion: see below */
    if (!training) return;
    if (PHASE < 0) {
        ready = 0;
        for (i = 0; i < 16; i++) {              /* one controller picks both fighters */
            Obj *o = (Obj *)(OBJS + i * 0x80);
            if (o->type == 11 && o->state == 2 && (o->flags & 12) == 4) {
                t = PRESS1; PRESS1 = PRESS2; PRESS2 = t;
                t = REP1; REP1 = REP2; REP2 = t;
            }
        }
        return;
    }
    if (PAUSED) { menu(); hold_history(); return; }
    if (PHASE != 1 || !LIVE) return;
    if (rec == 1 && (PRESSED & 0x900)) { rec = 0; rec_pos = 0; PRESSED = 0; return; }
    if (PRESSED & 0x100) reset_positions();
    if (set[M_SPEED] && !(PRESSED & 0x800)) {
        slow += 4 - set[M_SPEED];
        if (slow < 4) { PAUSED = 3; PRESSED = 0; hold_history(); }
        else slow -= 4;
    }
}

/* ------------------------------------------------------- frame by frame */
static int shot(int p)          /* a projectile of player p that can hit */
{
    int i;
    for (i = 12; i < 30; i++) {
        Obj *o = (Obj *)(OBJS + i * 0x80);
        if (o->type >= 2 && o->f1c >= 10 && o->p == p && *HITBOX(o)) return 1;
    }
    return 0;
}

static int threat(void)
{
    Obj *o = P(0);
    return ((o->flags & F_BUSY) && !(o->flags & F_STUN) && *HITBOX(o)) || shot(0);
}

static void guard(void)
{
    volatile u32 *h = HIST + HIST_I + 256;
    u32 f = P(0)->flags;
    int g = set[M_GUARD], on;
    if (rec == 1 || !g || set[M_ACTION] == D_PAD2) return;
    if (!threat()) return;
    on = g == 1 || (g == 2 && guarding) || (g == 3 && (guarding & 1));
    if (!on) return;
    *h = (*h & ~7) | 1;
    if (f & F_CROUCH) *h |= 8;
    if (f & F_AIR) *h &= ~8;
}

static int state(int p)
{
    Obj *o = P(p);
    u32 f = o->flags;
    int fired = shot(p), new = fired && !had[p];
    had[p] = fired;
    if (f & F_STUN) return f & F_GUARD ? 5 : 4;
    if (f & F_BUSY && o->action != 9 && o->action != 10) {   /* 9, 10: dashes */
        if (o->action != move[p]) {             /* a new attack, also a cancel; 0x15 = missed throw */
            move[p] = o->action;
            if (o->action >= 0x20) seen[p] = 0;
        }
        if (*HITBOX(o) || new) { seen[p] = 1; return 2; }
        return seen[p] ? 3 : 1;
    }
    seen[p] = 0; move[p] = 0;
    return f & (F_AIR | F_BUSY) ? 6 : 0;
}

static void track(void)
{
    int p, c[2], frozen = 0, k;
    for (p = 0; p < 2; p++) {
        Obj *o = P(p);
        c[p] = state(p);
        if (c[p] >= 1 && c[p] <= 3 && o->anim == last_anim[p] && o->count == last_count[p]) frozen = 1;
        last_anim[p] = o->anim; last_count[p] = o->count;
    }
    if (frozen) return;                         /* both stand still for the hit */
    if (!run) {
        if ((c[0] == 0 || c[0] == 6) && (c[1] == 0 || c[1] == 6)) return;
        run = 1; n = 0; idle = 0; stunned = 0;
        startup = active = recover = 0; freed[0] = freed[1] = -1;
        first = c[0] == 0 || c[0] == 6 || c[0] > 3;
        for (p = 0; p < 2; p++) for (k = 0; k < CELLS; k++) meter[p][k] = 0;
        if (set[M_GUARD] == 3) guarding = (g_rand() >> 4) & 1;
    }
    for (p = 0; p < 2; p++) {
        meter[p][n % CELLS] = c[p] + 1;
        if (c[p] == 0) { if (freed[p] < 0) freed[p] = n; }
        else if (c[p] != 6) freed[p] = -1;
    }
    k = c[first];
    if (k == 1) {
        if (active) startup = active = recover = stunned = 0;
        startup++;
    }
    if (k == 2) { active++; active += recover; recover = 0; }
    if (k == 3) recover++;
    k = c[first ^ 1];
    if (k == 4 || k == 5) stunned = 1;
    n++;
    if (n >= CELLS) { meter[0][n % CELLS] = 0; meter[1][n % CELLS] = 0; }
    if (freed[0] >= 0 && freed[1] >= 0) { if (++idle > 15) { run = 0; n -= 16; } }
    else idle = 0;
}

static void lives(void)
{
    int p, d;
    for (p = 0; p < 2; p++) {
        Fighter *f = F(p);
        d = life0[p] - f->life;
        if (p == 1) {
            if (d > 0) {
                if (!full_t) { combo = damage = 0; }
                combo++; damage += d; full_t = 1;
                if (damage > combo_max) combo_max = damage;
                if (set[M_GUARD] == 2) guarding = 1;
            }
            if (full_t && !(P(1)->flags & (F_STUN | F_AIR))) full_t = 0;
        }
        if (set[M_LIFE] || (!(P(p)->flags & (F_STUN | F_BUSY)) && f->life < 100 && !(FRAME & 63))
            || f->life > 100) f->life = 100;
        else if (f->life < 50) f->life = 50;
        life0[p] = f->life;
        if (set[M_GAUGE]) f->stock = 3;
    }
    if (set[M_GUARD] == 2 && !(P(1)->flags & F_STUN) && !(P(0)->flags & F_BUSY) && idle > 14 && !run)
        guarding = 0;
}

static void tick(void)
{
    if (training && KIND == 1 && PHASE == 1) {
        if (!ready) {
            ready = 1; run = 0; n = 0; combo = damage = combo_max = 0; slow = 0; rec = 0;
            timer0 = TIMER; life0[0] = life0[1] = 100;
            load_gfx();
        }
        guard();
        lives();
        TIMER = timer0;
        g_collide();
        track();
        return;
    }
    g_collide();
}

/* in place of g_collide: end of one game tick; turbo adds whole ticks */
void hook_tick(void)
{
    static const u8 rate[4] = { 0, 12, 20, 33 };
    u32 a, b, c, d, i;
    tick();
    if (!(TURBO & 3) || PHASE != 1 || !LIVE || DEMO || KIND != 1) { turbo_acc = 0; return; }
    turbo_acc += rate[TURBO & 3];
    if (turbo_acc < 100) return;
    turbo_acc -= 100;
    a = PRESSED; b = PRESS1; c = PRESS2; d = REPEAT;
    PRESSED = PRESS1 = PRESS2 = REPEAT = 0;
    HIST_I = (HIST_I + 1) & 0xff;
    hook_input();
    OBJ_P = OBJS;
    for (i = 0; i < 256; i++) {
        OBJ_I = i;
        if (*(volatile u32 *)OBJ_P) g_object();
        OBJ_P += 0x80;
    }
    if (PHASE >= 0 && !FREEZE) tick();
    PRESSED = a; PRESS1 = b; PRESS2 = c; REPEAT = d;
}

/* ------------------------------------------------------------ overlay */
static const u32 cell_rgb[8] = {
    0x201818, 0x302828, 0x70b010, 0x4030e8, 0xd87028, 0x30c8f0, 0xb0b070, 0x584848 };

static void draw_meter(void)
{
    int p, i, y, x;
    box(14, 193, CELLS * 4 + 3, 13, 0x100808, 0, 5);
    for (p = 0; p < 2; p++) {
        y = 194 + p * 6;
        for (i = 0; i < CELLS; i++)
            box(16 + i * 4, y, 3, 5, cell_rgb[meter[p][i]], 0, 4);
    }
    if (!n) return;
    x = 18; y = 178;
    box(14, 179, CELLS * 4 + 3, 14, 0, SHADE, 5);
    if (first) x = text(x, y, "2P ", YELLOW, 4);
    x = text(x, y, "Startup ", WHITE, 4);
    x = number(x, y, startup + (active != 0), 0, YELLOW, 4);
    x = text(x, y, "   Active ", WHITE, 4);
    x = number(x, y, active, 0, YELLOW, 4);
    x = text(x, y, "   Recovery ", WHITE, 4);
    x = number(x, y, recover, 0, YELLOW, 4);
    if (stunned && !run) {
        x = text(x, y, "   Advantage ", WHITE, 4);
        i = freed[first ^ 1] - freed[first];
        number(x, y, i, 1, i < 0 ? 0x4040a0 : 0x60a040, 4);
    }
}

static void draw_history(void)
{
    static const u8 dir[16] = { 8, 6, 2, 8, 0, 7, 1, 0, 4, 5, 3, 4, 8, 6, 2, 8 };
    int i, k, x, y = 103;
    for (i = 0; i < ROWS; i++, y += 11) {
        if (!hn[i]) break;
        box(12, y - 1, 60, 11, 0, SHADE, 5);
        number(hn[i] < 10 ? 20 : 15, y - 2, hn[i], 0, i ? 0x686868 : WHITE, 4);
        sprite(27, y, dir[hv[i] & 15] * 11, 48, 11, 11, 1, WHITE, 4);
        x = 39;
        for (k = 0; k < 4; k++)
            if (hv[i] & (k == 0 ? 0x40 : k == 1 ? 0x80 : k == 2 ? 0x20 : 0x10)) {
                sprite(x, y, 99 + k * 11, 48, 11, 11, 1, WHITE, 4);
                x += 11;
            }
    }
}

static T2 void frame_box(int x, int y, int w, int h, u32 rgb)
{
    box(x, y, w, 1, rgb, 0, 4); box(x, y + h, w + 1, 1, rgb, 0, 4);
    box(x, y, 1, h, rgb, 0, 4); box(x + w, y, 1, h, rgb, 0, 4);
}

static T2 void draw_boxes(void)
{
    int i, k;
    for (i = 10; i < 30; i++) {
        Obj *o = (Obj *)(OBJS + i * 0x80);
        u8 *b;
        if (o->type < 2 || o->f1c < 10) continue;
        b = HITBOX(o);
        for (k = 0; k < 5; k++, b += 8) {
            int dx = (s8)b[1];
            if (!b[0]) continue;
            if (o->face & 1) dx = -dx;
            frame_box((o->x >> 14) - (CAM_X >> 14) + dx - b[3], (o->y >> 14) - (CAM_Y >> 14) + (s8)b[2] - b[4],
                      b[3] * 2, b[4] * 2, k ? 0xd0a030 : 0x3030f0);
        }
    }
}

static void draw_menu(void)
{
    int i, y = 30, x;
    text(133, y, "Training Mode", YELLOW, 2);
    for (i = 0; i < M_N; i++) {
        y = 45 + i * 13;
        if (i == cursor) box(56, y + 1, 208, 13, 0x603018, 0, 3);
        text(62, y, label[i], i == cursor ? WHITE : 0x686868, 2);
        x = 168;
        if (i < M_RECORD) text(x, y, value[i][set[i]], i == cursor ? YELLOW : 0x686868, 2);
        else if (i == M_RECORD && rec_n) { x = number(x, y, rec_n, 0, GREY, 2); text(x, y, " frames", GREY, 2); }
        else if (i == M_RESET) text(x, y, "(SELECT)", GREY, 2);
    }
    box(52, 26, 216, 178, 0x080808, 0, 4);
    box(51, 25, 218, 180, 0x706050, 0, 4);
}

/* in place of g_drawall */
void hook_draw(void)
{
    u32 paused = PAUSED;
    int x;
    if (training) PAUSED = 0;                   /* no original pause window */
    else if (paused == 3) PAUSED = 0;
    g_drawall();
    PAUSED = paused;
    if (!training || !ready || PHASE != 1) return;
    ot = (void *)(0x8006D810 + DRAWBUF * 20);
    if (paused && paused != 3) { draw_menu(); return; }
    if (!set[M_METER]) draw_meter();
    if (!set[M_HIST]) draw_history();
    if (set[M_BOXES]) draw_boxes();
    if (!set[M_INFO]) {
        box(121, 43, 79, 40, 0, SHADE, 5);
        text(129, 43, "Damage", WHITE, 4); number(181, 43, damage, 0, YELLOW, 4);
        text(129, 56, "Combo", WHITE, 4); number(181, 56, combo, 0, YELLOW, 4);
        text(129, 69, "Max", WHITE, 4); number(181, 69, combo_max, 0, YELLOW, 4);
    }
    if (rec) {
        box(76, 161, 168, 15, 0, SHADE, 5);
        x = text(82, 161, "Recording 2P ", 0x4040ff, 4);
        text(number(x, 161, rec_n / 60, 0, WHITE, 4), 161, " / 10  (SELECT: stop)", WHITE, 4);
    }
}

/* ------------------------------------ a created character's introduction */
/* in place of g_text(s, x, y, cells): two rows of 128 px, wrapped between words.
   The character list has a picture row for each; the select screens show the
   two halves of one 256-px line, so there row 2 starts with a tab to 128. */
void hook_intro(const u8 *s, int x, int y)
{
    char t[40];
    int i, w = 0, cut = 0, c, j;
    for (i = 0; (c = s[i]) != 0; i++) {
        if (c < 0x80) {
            w += g_font[c - 32];
            if (w > 127) break;
            if (c == ' ') cut = i;
        } else {
            w += 16;
            if (w > 128) break;
            i++;
        }
    }
    if (!c) cut = i;
    else {
        for (w = 0, j = cut + 1; s[j] && s[j] < 0x80; j++) w += g_font[s[j] - 32];
        if (!cut || w > 127) cut = i;           /* no space, or row 2 would be too long */
    }
    for (i = 0; i < cut; i++) t[i] = s[i];
    if (s[cut] == ' ') cut++;
    if (x == 0x380) {
        t[i] = 0;
        g_text(t, x, y, 16);
        g_text((const char *)s + cut, x, y + 16, 16);
        return;
    }
    t[i++] = 0x18;
    while ((t[i++] = s[cut++]));
    g_text(t, x, y, 32);
}

/* -------------------------------------------- main menu and options page */
/* new order: ORIGINAL GAME, USER GAME, VS BATTLE, TRAINING, EDITOR, OPTION,
   MEMORY CARD. Training runs as a versus battle; the later rows keep the game
   mode numbers they had. */
int hook_menu(void)
{
    int s = MENU_SEL;
    training = s == 3;
    ready = 0;
    MODE = s > 2 ? s - 1 : s;
    return s;
}

const u32 menu_table[7] = { 0x80036c14, 0x80036c14, 0x80036c6c, 0x80036c6c, 0x80036c84, 0x80036c9c, 0x80036cb4 };

const char *const turbo_name[4] = { "OFF", "Turbo 1", "Turbo 2", "Turbo 3" };
u32 option_list[12] = { 0, 10, 0x44199, 0x44219, 0x44299, 0x44319, 0x44399, 0x44419, 0x44499, 0x44519,
                        0x44599, 0x44619 };
extern const u32 option_table[7];
__asm__(".section .rodata,\"a\"\n.globl option_table\n.align 2\noption_table:\n"
        ".word 0x8003f8a8, 0x8003f8c4, 0x8003f8d0, 0x8003f8dc, 0x8003f948, 0x8003f954, turbo_change\n"
        ".text\n.set noreorder\n.set noat\n"
        "turbo_change: lui $a0, 0x8009\n j 0x8003f95c\n addiu $a0, $a0, -0x5da\n"
        ".set at\n.set reorder\n");

/* last value line of the Options page: the turbo setting under Rounds to Win */
void hook_optline(const char *s, int x, int y, int cells)
{
    g_text(s, x, y, cells);
    g_text(turbo_name[TURBO & 3], x, 0x60, cells);
}

void hook_defaults(void) { TURBO = 0; g_applysound(); }
