/* A strict SM83 / Game Boy bus model for auditing a ROM (MBC5, GB and GBC). It draws nothing: it runs the program with
   cycle-counted memory accesses and records every access that real hardware forbids or leaves undefined. */
#include <stdint.h>
#include <string.h>
#include <stdlib.h>
typedef uint8_t u8; typedef uint16_t u16; typedef uint32_t u32;
u8 rom[0x800000], wram[0x8000], vram[0x4000], oam[0xA0], hram[0x80], io[0x80], sram[0x20000];
static u8 wi[0x8000], hi_[0x80]; u32 romsize; u8 keys;                 /* keys: right left up down a b select start */
int cgb, ds; static u8 speedreq; static int romb, ramb, ramen;
static u8 A,F,B,C_,D,E_,H,L_; static u16 SP, PC; static int ime, eidelay, halted; static u16 opc; static int opb;
u8 ie; static int dot, ly; static int lcdon; static u32 divc; static int statline; static int oamdma; static int hdma_on; static int gd;
u32 frames; int minsp, stopped, inisr; long cyc;
enum { X_VRAM3, X_OAM, X_UNINIT, X_UNUSABLE, X_ECHO, X_SRAMOFF, X_LCDOFF, X_ILLEGAL, X_ROMW, X_GDMA3, X_IO, X_BANK, X_DMABUS, X_STACK, X_HALT, X_N };
typedef struct { int type, bank, pc, addr, ly, dot, n; u32 frame; int tag; } Ev; Ev ev[4096]; int nev; int tag;
static void rec(int t, int addr) {
  int b = opc < 0x4000 ? 0 : opc < 0x8000 ? romb : opc >= 0xFF80 ? -1 : -2;
  for (int i = 0; i < nev; i++) if (ev[i].type == t && ev[i].pc == opc && ev[i].bank == b) { ev[i].n++; return; }
  if (nev < 4096) { Ev e = { t, b, opc, addr, ly, dot, 1, frames, tag }; ev[nev++] = e; }
}
static int mode(void) { if (!lcdon) return 0; if (ly >= 144) return 1; if (dot < 80) return 2; return dot < 80 + 172 ? 3 : 0; }
static void statirq(void) {
  u8 s = io[0x41]; int m = mode(); int l = lcdon && ((s & 8 && m == 0) || (s & 16 && m == 1) || (s & 32 && m == 2) || (s & 64 && ly == io[0x45]));
  if (l && !statline) io[0x0F] |= 2; statline = l;
}
static u8 rd0(u16 a);
static int vb(void) { return cgb ? io[0x4F] & 1 : 0; }
static int wb(void) { int b = cgb ? io[0x70] & 7 : 1; return b ? b : 1; }
static void hdma16(void) {
  u16 s = (io[0x51] << 8 | io[0x52]) & 0xFFF0, d = (io[0x53] << 8 | io[0x54]) & 0x1FF0;
  for (int i = 0; i < 16; i++) vram[vb() * 0x2000 + ((d + i) & 0x1FFF)] = rd0(s + i);
  s += 16; d += 16; io[0x51] = s >> 8; io[0x52] = s; io[0x53] = d >> 8; io[0x54] = d;
}
static void dots(int n) {
  for (int i = 0; i < n; i++) {
    if (!lcdon) { if (++dot >= 70224) { dot = 0; frames++; } continue; }
    dot++;
    if (dot == 80 || dot == 252) { statirq(); if (dot == 252 && hdma_on && ly < 144) { hdma16(); u8 l = (io[0x55] & 0x7F) - 1; if (l == 0xFF) { hdma_on = 0; io[0x55] = 0xFF; } else io[0x55] = l; } }
    if (dot == 456) { dot = 0; if (++ly == 154) ly = 0; if (ly == 144) { io[0x0F] |= 1; frames++; } statirq(); }
  }
}
static void tick(void) {              /* one M-cycle */
  dots(ds ? 2 : 4); cyc++;
  u32 o = divc; divc += 4; if (oamdma) oamdma--;
  if (io[7] & 4) { static const int sh[4] = { 1024, 16, 64, 256 }; int p = sh[io[7] & 3]; if (o / p != divc / p) if (++io[5] == 0) { io[5] = io[6]; io[0x0F] |= 4; } }
}
static u8 joy(void) { u8 r = io[0] & 0x30, k = 0; if (!(r & 0x10)) k |= keys & 15; if (!(r & 0x20)) k |= keys >> 4; return 0xC0 | r | (~k & 15); }
static u8 rd0(u16 a) {
  if (a < 0x4000) return rom[a];
  if (a < 0x8000) return rom[(romb * 0x4000 + a - 0x4000) % romsize];
  if (a < 0xA000) return vram[vb() * 0x2000 + a - 0x8000];
  if (a < 0xC000) return ramen ? sram[ramb * 0x2000 + a - 0xA000] : 0xFF;
  if (a < 0xD000) return wram[a - 0xC000];
  if (a < 0xE000) return wram[wb() * 0x1000 + a - 0xD000];
  if (a < 0xFE00) return rd0(a - 0x2000);
  if (a < 0xFEA0) return oam[a - 0xFE00];
  if (a < 0xFF00) return 0;
  if (a >= 0xFF80) return a == 0xFFFF ? ie : hram[a - 0xFF80];
  switch (a & 0x7F) {
    case 0: return joy(); case 4: return divc >> 8; case 0x0F: return io[15] | 0xE0; case 0x41: return 0x80 | (io[0x41] & 0x78) | (ly == io[0x45]) << 2 | mode();
    case 0x44: return ly; case 0x4D: return cgb ? ds << 7 | 0x7E | speedreq : 0xFF; case 0x70: return cgb ? io[0x70] | 0xF8 : 0xFF; case 0x4F: return cgb ? io[0x4F] | 0xFE : 0xFF;
    case 0x26: return io[0x26] | 0x70; case 0x02: return io[2] | 0x7E; default: return io[a & 0x7F]; }
}
static int known(int r) { return r == 0 || r == 1 || r == 2 || (r >= 4 && r <= 7) || r == 15 || (r >= 0x10 && r <= 0x14) || (r >= 0x16 && r <= 0x1E) || (r >= 0x20 && r <= 0x26) || (r >= 0x30 && r <= 0x4B)
  || (cgb && (r == 0x4D || r == 0x4F || (r >= 0x51 && r <= 0x56) || (r >= 0x68 && r <= 0x6B) || r == 0x70)); }
static void acc(u16 a, int w) {       /* the checks */
  if (oamdma && a < 0xFF00) rec(X_DMABUS, a);
  if (a < 0x8000) return;
  if (a < 0xA000) { if (mode() == 3) rec(X_VRAM3, a); }
  else if (a < 0xC000) { if (!ramen) rec(X_SRAMOFF, a); }
  else if (a < 0xE000) { int i = a < 0xD000 ? a - 0xC000 : wb() * 0x1000 + a - 0xD000; if (w) wi[i] = 1; else if (!wi[i]) rec(X_UNINIT, a); }
  else if (a < 0xFE00) rec(X_ECHO, a);
  else if (a < 0xFEA0) { int m = mode(); if (m == 2 || m == 3) rec(X_OAM, a); }
  else if (a < 0xFF00) rec(X_UNUSABLE, a);
  else if (a >= 0xFF80 && a != 0xFFFF) { if (w) hi_[a - 0xFF80] = 1; else if (!hi_[a - 0xFF80]) rec(X_UNINIT, a); }
  else if (a < 0xFF80 && !known(a & 0x7F)) rec(X_IO, a);
}
static u8 rd(u16 a) { tick(); acc(a, 0); return rd0(a); }
static void wr(u16 a, u8 v) {
  tick(); acc(a, 1);
  if (a < 0x2000) { ramen = (v & 15) == 10; return; }
  if (a < 0x3000) { romb = v; if ((u32)v * 0x4000 >= romsize) rec(X_BANK, v); return; }
  if (a < 0x4000) { if (v & 1) rec(X_BANK, 256 + v); return; }
  if (a < 0x6000) { ramb = v & 15; if ((v & 7) > 3) rec(X_BANK, 512 + v); return; }
  if (a < 0x8000) { rec(X_ROMW, a); return; }
  if (a < 0xA000) { vram[vb() * 0x2000 + a - 0x8000] = v; return; }
  if (a < 0xC000) { if (ramen) sram[(ramb & 3) * 0x2000 + a - 0xA000] = v; return; }
  if (a < 0xD000) { wram[a - 0xC000] = v; return; }
  if (a < 0xE000) { wram[wb() * 0x1000 + a - 0xD000] = v; return; }
  if (a < 0xFE00) return;
  if (a < 0xFEA0) { oam[a - 0xFE00] = v; return; }
  if (a < 0xFF00) return;
  if (a >= 0xFF80) { if (a == 0xFFFF) ie = v; else hram[a - 0xFF80] = v; return; }
  int r = a & 0x7F;
  switch (r) {
    case 4: divc = 0; return; case 0x44: return; case 0x0F: io[15] = v & 31; return;
    case 0x40: { int on = v >> 7; if (lcdon && !on) { if (ly < 144) rec(X_LCDOFF, a); lcdon = 0; dot = 0; ly = 0; } else if (!lcdon && on) { lcdon = 1; dot = 0; ly = 0; } io[0x40] = v; statirq(); return; }
    case 0x41: io[0x41] = v & 0x78; statirq(); return; case 0x45: io[r] = v; statirq(); return;
    case 0x46: for (int i = 0; i < 160; i++) oam[i] = rd0((v << 8) + i); oamdma = 161; return;
    case 0x4D: if (cgb) speedreq = v & 1; return; case 0x4F: if (cgb) io[r] = v & 1; return; case 0x70: if (cgb) io[r] = v & 7; return;
    case 0x55: if (!cgb) return;
      { u16 s = (io[0x51] << 8 | io[0x52]) & 0xFFF0; if ((s >= 0x8000 && s < 0xA000) || s >= 0xE000) rec(X_GDMA3, s); }
      if (v & 0x80) { hdma_on = 1; io[0x55] = v & 0x7F; return; }
      if (hdma_on) { hdma_on = 0; io[0x55] |= 0x80; return; }
      for (int n = (v & 0x7F) + 1; n; n--) for (int k = 0, m = ds ? 16 : 8; k < m; k++) { if (mode() == 3) rec(X_GDMA3, ly); if (!k) hdma16(); tick(); }
      io[0x55] = 0xFF; return;
    case 0x02: io[2] = v; if ((v & 0x81) == 0x81) { io[1] = 0xFF; io[2] &= 0x7F; io[15] |= 8; } return;
    case 0x26: io[r] = v & 0x80; return;
    default: io[r] = v; }
}
static u8 f8(void) { return rd(PC++); } static u16 f16(void) { u8 l = f8(); return l | f8() << 8; }
static void push(u16 v) { tick(); wr(--SP, v >> 8); wr(--SP, v); if (SP < minsp) minsp = SP; if (SP < 0xC000 || (SP >= 0xE000 && SP < 0xFF80)) rec(X_STACK, SP); }
static u16 pop(void) { u8 l = rd(SP++); return l | rd(SP++) << 8; }
#define HL (H << 8 | L_)
static void sHL(u16 v) { H = v >> 8; L_ = v; }
static u8 gr(int r) { switch (r) { case 0: return B; case 1: return C_; case 2: return D; case 3: return E_; case 4: return H; case 5: return L_; case 6: return rd(HL); } return A; }
static void sr(int r, u8 v) { switch (r) { case 0: B = v; break; case 1: C_ = v; break; case 2: D = v; break; case 3: E_ = v; break; case 4: H = v; break; case 5: L_ = v; break; case 6: wr(HL, v); break; default: A = v; } }
static u16 g16(int r) { return r == 0 ? B << 8 | C_ : r == 1 ? D << 8 | E_ : r == 2 ? HL : SP; }
static void s16(int r, u16 v) { if (r == 0) { B = v >> 8; C_ = v; } else if (r == 1) { D = v >> 8; E_ = v; } else if (r == 2) sHL(v); else SP = v; }
static int cc(int c) { int z = F >> 7, k = F >> 4 & 1; return c == 0 ? !z : c == 1 ? z : c == 2 ? !k : k; }
static void alu(int o, u8 v) {
  int c = F >> 4 & 1, r;
  switch (o) {
    case 0: case 1: c = o ? c : 0; r = A + v + c; F = (!(r & 255)) << 7 | (((A & 15) + (v & 15) + c) > 15) << 5 | (r > 255) << 4; A = r; break;
    case 2: case 3: case 7: c = o == 3 ? c : 0; r = A - v - c; F = (!(r & 255)) << 7 | 64 | (((A & 15) - (v & 15) - c) < 0) << 5 | (r < 0) << 4; if (o != 7) A = r; break;
    case 4: A &= v; F = (!A) << 7 | 32; break; case 5: A ^= v; F = (!A) << 7; break; case 6: A |= v; F = (!A) << 7; break; }
}
static u8 rot(int o, u8 v) {
  int c = F >> 4 & 1, n; u8 r;
  switch (o) { case 0: n = v >> 7; r = v << 1 | n; break; case 1: n = v & 1; r = v >> 1 | n << 7; break; case 2: n = v >> 7; r = v << 1 | c; break; case 3: n = v & 1; r = v >> 1 | c << 7; break;
    case 4: n = v >> 7; r = v << 1; break; case 5: n = v & 1; r = v >> 1 | (v & 128); break; case 6: n = 0; r = v << 4 | v >> 4; break; default: n = v & 1; r = v >> 1; }
  F = (!r) << 7 | n << 4; return r;
}
static void step(void) {
  if (halted) { tick(); if (ie & io[15] & 31) halted = 0; else return; }
  if (ime && (ie & io[15] & 31)) { int k = 0; while (!((ie & io[15]) >> k & 1)) k++; io[15] &= ~(1 << k); ime = 0; opc = PC; tick(); push(PC); PC = 0x40 + 8 * k; tick(); }
  if (eidelay && !--eidelay) ime = 1;
  opc = PC; u8 op = f8(); int x = op >> 6, y = op >> 3 & 7, z = op & 7; u16 t;
  if (PC > 0x8000 && !((opc >= 0xC000 && opc < 0xE000) || opc >= 0xFF80)) rec(X_ILLEGAL, opc);
  if (x == 1) { if (op == 0x76) { halted = 1; if (!ime && !(ie & 31)) { rec(X_HALT, opc); stopped = 1; } } else sr(y, gr(z)); return; }
  if (x == 2) { alu(y, gr(z)); return; }
  if (x == 0) switch (z) {
    case 0: if (y == 0) return; if (y == 1) { t = f16(); wr(t, SP); wr(t + 1, SP >> 8); return; }
      if (y == 2) { f8(); if (cgb && speedreq) { ds ^= 1; speedreq = 0; for (int i = 0; i < 2050; i++) tick(); } else { rec(X_ILLEGAL, 0x10); stopped = 1; } return; }
      { signed char d = f8(); if (y == 3 || cc(y - 4)) { tick(); PC += d; } return; }
    case 1: if (y & 1) { int r = HL + g16(y >> 1); tick(); F = (F & 128) | (((HL & 0xFFF) + (g16(y >> 1) & 0xFFF)) > 0xFFF) << 5 | (r > 0xFFFF) << 4; sHL(r); } else s16(y >> 1, f16()); return;
    case 2: t = y < 2 ? g16(0) : y < 4 ? g16(1) : HL; if (y & 1) A = rd(t); else wr(t, A); if (y == 4 || y == 5) sHL(HL + 1); if (y >= 6) sHL(HL - 1); return;
    case 3: tick(); s16(y >> 1, g16(y >> 1) + (y & 1 ? -1 : 1)); return;
    case 4: { u8 v = gr(y) + 1; F = (F & 16) | (!v) << 7 | (!(v & 15)) << 5; sr(y, v); return; }
    case 5: { u8 v = gr(y) - 1; F = (F & 16) | (!v) << 7 | 64 | ((v & 15) == 15) << 5; sr(y, v); return; }
    case 6: sr(y, f8()); return;
    case 7: if (y < 4) { A = rot(y, A); F &= 16; return; }
      if (y == 4) { int a = A; if (F & 64) { if (F & 32) a = (a - 6) & 255; if (F & 16) a -= 0x60; } else { if (F & 32 || (a & 15) > 9) a += 6; if (F & 16 || a > 0x9F) a += 0x60; } F &= ~(32 | 128); if (a & 256) F |= 16; A = a; if (!A) F |= 128; return; }
      if (y == 5) { A = ~A; F |= 96; return; } if (y == 6) { F = (F & 128) | 16; return; } F = (F & 128) | (~F & 16); return; }
  switch (z) {
    case 0: if (y < 4) { tick(); if (cc(y)) { PC = pop(); tick(); } return; } if (y == 4) { wr(0xFF00 + f8(), A); return; } if (y == 6) { A = rd(0xFF00 + f8()); return; }
      { signed char d = f8(); int r = SP + d; F = (((SP & 15) + (d & 15)) > 15) << 5 | (((SP & 255) + (d & 255)) > 255) << 4; tick(); if (y == 5) { SP = r; tick(); } else sHL(r); return; }
    case 1: if (!(y & 1)) { t = pop(); if (y == 6) { A = t >> 8; F = t & 0xF0; } else s16(y >> 1, t); return; }
      if (y == 1) { PC = pop(); tick(); return; } if (y == 3) { PC = pop(); tick(); ime = 1; return; } if (y == 5) { PC = HL; return; } SP = HL; tick(); return;
    case 2: if (y < 4) { t = f16(); if (cc(y)) { PC = t; tick(); } return; } if (y == 4) { wr(0xFF00 + C_, A); return; } if (y == 6) { A = rd(0xFF00 + C_); return; } t = f16(); if (y == 5) wr(t, A); else A = rd(t); return;
    case 3: if (y == 0) { PC = f16(); tick(); return; }
      if (y == 1) { u8 c = f8(); int q = c >> 6, b = c >> 3 & 7, r = c & 7; u8 v = gr(r); if (q == 0) sr(r, rot(b, v)); else if (q == 1) F = (F & 16) | 32 | (!(v >> b & 1)) << 7; else sr(r, q == 2 ? v & ~(1 << b) : v | 1 << b); return; }
      if (y == 6) { ime = 0; eidelay = 0; return; } if (y == 7) { eidelay = 2; return; } break;
    case 4: if (y < 4) { t = f16(); if (cc(y)) { push(PC); PC = t; } return; } break;
    case 5: if (!(y & 1)) { push(y == 6 ? A << 8 | F : g16(y >> 1)); return; } if (y == 1) { t = f16(); push(PC); PC = t; return; } break;
    case 6: alu(y, f8()); return;
    case 7: push(PC); if (opc != 0x38 && y == 7) rec(X_ILLEGAL, 0x38); PC = y * 8; return; }
  rec(X_ILLEGAL, op); stopped = 1;
}
void boot(int c, int seed) {
  srand(seed); for (int i = 0; i < 0x8000; i++) wram[i] = rand() >> 7; for (int i = 0; i < 0x80; i++) hram[i] = rand() >> 7; for (int i = 0; i < 0xA0; i++) oam[i] = rand() >> 7;
  for (int i = 0; i < 0x4000; i++) vram[i] = c || i >= 0x2000 ? rand() >> 7 : 0;
  memset(wi, 0, sizeof wi); memset(hi_, 0, sizeof hi_); memset(io, 0, sizeof io); cgb = c; ds = 0; romb = 1; ramb = ramen = 0; speedreq = 0; ime = eidelay = halted = stopped = 0; hdma_on = oamdma = 0; nev = 0; minsp = 0xFFFF; frames = 0; cyc = 0;
  A = c ? 0x11 : 1; F = 0x80; B = 0; C_ = c ? 0 : 0x13; D = c ? 0xFF : 0; E_ = c ? 0x56 : 0xD8; H = c ? 0 : 1; L_ = c ? 0x0D : 0x4D; SP = 0xFFFE; PC = 0x100;
  io[0x40] = 0x91; lcdon = 1; ly = 144; dot = 0; io[0x47] = 0xFC; ie = 0; divc = 0xABCC; statline = 0;
}
int run(int n) { u32 f = frames + n; long g = cyc + 60000L * n; while (frames < f && !stopped && cyc < g) step(); return stopped; }
int peek(int a) { return rd0(a); }
void poke(int a, int v) { if (a >= 0xFF80) hram[a - 0xFF80] = v; else if (a >= 0xD000) wram[wb() * 0x1000 + a - 0xD000] = v; else wram[a - 0xC000] = v; }
int info(int k) { return k == 0 ? PC : k == 1 ? SP : k == 2 ? romb : k == 3 ? ly : k == 4 ? ds : minsp; }
typedef struct { u8 a[0x8000 * 2 + 0x4000 + 0xA0 + 0x100 + 0x80 + 0x20000]; int r[32]; long c; } Snap;
static void snap(Snap *s, int w) {
  u8 *p = s->a; int i = 0;
#define M(x) { if (w) memcpy(p, x, sizeof x); else memcpy(x, p, sizeof x); p += sizeof x; }
#define V(x) { if (w) s->r[i] = x; else x = s->r[i]; i++; }
  M(wram) M(wi) M(vram) M(oam) M(hram) M(hi_) M(io) M(sram)
  V(A) V(F) V(B) V(C_) V(D) V(E_) V(H) V(L_) V(SP) V(PC) V(ime) V(eidelay) V(halted) V(ie) V(dot) V(ly) V(lcdon) V(divc) V(statline) V(oamdma) V(hdma_on) V(romb) V(ramb) V(ramen) V(ds) V(speedreq) V(stopped) V(frames)
}
int snapsize(void) { return sizeof(Snap); } void save(Snap *s) { snap(s, 1); } void load(Snap *s) { snap(s, 0); }
