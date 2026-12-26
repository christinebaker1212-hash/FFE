/* Scriptable mGBA 0.10 core for tools/rta/gba.py: frames, keys, screens, states,
 * read/write/execute tracing.
 * gcc -O2 -shared -fPIC -o gbadrv.so gbadrv.c -lmgba                              */
#include <mgba/flags.h>
#include <mgba/core/core.h>
#include <mgba/core/config.h>
#include <mgba/core/log.h>
#include <mgba/internal/arm/arm.h>
#include <mgba/internal/gba/gba.h>
#include <mgba-util/vfs.h>
#include <stdlib.h>
#include <string.h>
#include <fcntl.h>

typedef struct { uint32_t pc, addr, val, size_w, lr, sp; } Log;
#define MAXLOG (1 << 20)
static struct mCore* core; static struct ARMCore* cpu;
static uint32_t video[240 * 160];
static struct ARMMemory orig;
static uint32_t *romrd;                 /* pc of the last read of each ROM byte   */
static uint8_t *exec;                   /* ROM halfwords executed                 */
static uint32_t rmask = 0x1ffffff;
static struct { uint32_t lo, hi; int kind; } W[16]; static int nw;
static Log *lg; static int nlg;
static uint32_t bps[64]; static int nbp; static uint32_t hitpc;

static void quiet(struct mLogger* l, int c, enum mLogLevel v, const char* f, va_list a) { (void)l;(void)c;(void)v;(void)f;(void)a; }
static struct mLogger logger = { .log = quiet };

static inline uint32_t curpc(void) { return cpu->gprs[15] - (cpu->executionMode == MODE_THUMB ? 4 : 8); }
static inline void note(uint32_t a, uint32_t v, int sz, int wr) {
    if (!wr && romrd && a >= 0x08000000 && a < 0x0a000000)
        for (int i = 0; i < sz; ++i) romrd[(a + i) & rmask] = curpc();
    for (int i = 0; i < nw; ++i)
        if (a + sz > W[i].lo && a < W[i].hi && (W[i].kind & (wr ? 2 : 1)) && nlg < MAXLOG)
            lg[nlg++] = (Log){ curpc(), a, v, sz | (wr << 8), cpu->gprs[14], cpu->gprs[13] };
}
static uint32_t l32(struct ARMCore* c, uint32_t a, int* n) { uint32_t v = orig.load32(c, a, n); note(a & ~3, v, 4, 0); return v; }
static uint32_t l16(struct ARMCore* c, uint32_t a, int* n) { uint32_t v = orig.load16(c, a, n); note(a & ~1, v, 2, 0); return v; }
static uint32_t l8(struct ARMCore* c, uint32_t a, int* n) { uint32_t v = orig.load8(c, a, n); note(a, v, 1, 0); return v; }
static void s32(struct ARMCore* c, uint32_t a, int32_t v, int* n) { note(a & ~3, v, 4, 1); orig.store32(c, a, v, n); }
static void s16(struct ARMCore* c, uint32_t a, int16_t v, int* n) { note(a & ~1, (uint16_t)v, 2, 1); orig.store16(c, a, v, n); }
static void s8(struct ARMCore* c, uint32_t a, int8_t v, int* n) { note(a, (uint8_t)v, 1, 1); orig.store8(c, a, v, n); }
static uint32_t lm(struct ARMCore* c, uint32_t a, int m, enum LSMDirection d, int* n) {
    int k = __builtin_popcount(m); uint32_t b = a & ~3;
    uint32_t s = d == LSM_IA ? b : d == LSM_IB ? b + 4 : d == LSM_DA ? b - 4 * k + 4 : b - 4 * k;
    for (int i = 0; i < k; ++i) note(s + 4 * i, 0, 4, 0);
    return orig.loadMultiple(c, a, m, d, n); }
static uint32_t sm(struct ARMCore* c, uint32_t a, int m, enum LSMDirection d, int* n) {
    int k = __builtin_popcount(m); uint32_t b = a & ~3;
    uint32_t s = d == LSM_IA ? b : d == LSM_IB ? b + 4 : d == LSM_DA ? b - 4 * k + 4 : b - 4 * k;
    int j = 0; for (int i = 0; i < 16; ++i) if (m >> i & 1) note(s + 4 * j++, cpu->gprs[i], 4, 1);
    return orig.storeMultiple(c, a, m, d, n); }

static void hook(int on) {
    cpu->memory.load32 = on ? l32 : orig.load32; cpu->memory.load16 = on ? l16 : orig.load16; cpu->memory.load8 = on ? l8 : orig.load8;
    cpu->memory.store32 = on ? s32 : orig.store32; cpu->memory.store16 = on ? s16 : orig.store16; cpu->memory.store8 = on ? s8 : orig.store8;
    cpu->memory.loadMultiple = on ? lm : orig.loadMultiple; cpu->memory.storeMultiple = on ? sm : orig.storeMultiple;
}
int drv_open(const char* rom, const char* sav) {
    mLogSetDefaultLogger(&logger);
    core = mCoreFind(rom); if (!core) return 1;
    core->init(core); mCoreInitConfig(core, NULL);
    struct mCoreOptions o = { .useBios = false, .skipBios = true, .volume = 0x100, .audioBuffers = 1024 };
    mCoreConfigLoadDefaults(&core->config, &o); mCoreLoadConfig(core);
    core->setVideoBuffer(core, (color_t*)video, 240);
    if (!mCoreLoadFile(core, rom)) return 2;
    struct VFile* v = sav && *sav ? VFileOpen(sav, O_CREAT | O_RDWR) : VFileMemChunk(NULL, 0);
    core->loadSave(core, v);
    core->reset(core); cpu = core->cpu; orig = cpu->memory; lg = malloc(sizeof(Log) * MAXLOG);
    return 0;
}
void drv_reset(void) { core->reset(core); }
void drv_keys(uint32_t k) { core->setKeys(core, k); }
void drv_frames(int n) { while (n--) core->runFrame(core); }
const void* drv_video(void) { return video; }
uint32_t drv_frame(void) { return core->frameCounter(core); }
void drv_read(uint32_t a, uint8_t* out, int n) { while (n--) *out++ = core->busRead8(core, a++); }
void drv_write8(uint32_t a, uint32_t v) { core->busWrite8(core, a, v); }
void drv_write16(uint32_t a, uint32_t v) { core->busWrite16(core, a, v); }
void drv_write32(uint32_t a, uint32_t v) { core->busWrite32(core, a, v); }
void drv_poke(uint32_t a, uint32_t v) { core->rawWrite8(core, a, -1, v); }
int drv_statesize(void) { return core->stateSize(core); }
int drv_save(void* p) { return core->saveState(core, p); }
int drv_load(const void* p) { return core->loadState(core, p); }
int drv_sram(void** p) { return core->savedataClone(core, p); }
int drv_setsram(const void* p, int n) { return core->savedataRestore(core, p, n, 1); }
uint32_t* drv_regs(void) { return (uint32_t*)cpu->gprs; }
void drv_trace(int on) { if (on && !romrd) romrd = calloc(rmask + 1, 4); hook(on); }
uint32_t* drv_romrd(void) { return romrd; }
void drv_watch(uint32_t lo, uint32_t hi, int kind) { W[nw].lo = lo; W[nw].hi = hi; W[nw++].kind = kind; }
void drv_unwatch(void) { nw = 0; nlg = 0; }
int drv_log(Log** p) { *p = lg; int n = nlg; nlg = 0; return n; }
void drv_bp(uint32_t a) { if (!a) nbp = 0; else bps[nbp++] = a; }
/* run up to n frames; stop before the instruction at a breakpoint. 1 = hit */
int drv_runbp(int n) {
    uint32_t end = core->frameCounter(core) + n; int first = 1;
    while (core->frameCounter(core) < end) {
        if (!first) { uint32_t pc = cpu->gprs[15] - (cpu->executionMode == MODE_THUMB ? 2 : 4);
            for (int i = 0; i < nbp; ++i) if (bps[i] == pc) { hitpc = pc; return 1; } }
        first = 0; core->step(core);
    }
    return 0;
}
/* step n frames marking executed ROM halfwords */
uint8_t* drv_exec(int n) {
    if (!exec) exec = calloc((rmask + 1) / 2, 1);
    uint32_t end = core->frameCounter(core) + n;
    while (core->frameCounter(core) < end) {
        uint32_t pc = cpu->gprs[15] - (cpu->executionMode == MODE_THUMB ? 2 : 4);
        if (pc >= 0x08000000 && pc < 0x0a000000) exec[(pc & rmask) >> 1] = 1;
        core->step(core);
    }
    return exec;
}
uint32_t drv_hitpc(void) { return hitpc; }
