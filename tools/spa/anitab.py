"""Sonic Pocket Adventure (GBC port): what each animation script does in a step, worked out at build time.

The object engine's script interpreter (src/obj2.s do_anim) keeps what a script does from a place (the script
pointer at a step's start) in a small table in RAM, so the next object there need not decode the script again.
The scripts are ROM, so the same entries can be made here for every place of every script in the user's ROM, in
the same 42-byte format; do_anim looks a place up in this table first (no decoding, no table misses), and only
places not found here go to the interpreter.

A step is kept when from its place it comes, through jumps (02), up to two writes to the object (05 / 06 / 07)
and at most one test of an object byte (the condition 0A, or the frame choice 08; more of the same byte's value), to one sprite command 01, or
to 1-4 sprite commands (04 / 0E, or the one 08 chose; 4: no writes) and their wait (03); with the wait lasting, or just over.
One entry for each case: the test's outcomes, the wait lasting / just over.

Entry: +0 the place (3), +3 the kind (bits 0-2: the sprite commands 1-3, 5 four of them, 4 the command 01; bit 7 the wait just
over, bit 6 and the script ended there; bit 5 a test, bit 4 its outcome), +4 the wait, +5 the script pointer
after the step (3), +8 the test (the object byte's offset, the comparison with the writes' number in bits 4-5,
the value), +11 the sprites' reach for the off-screen test, +15 the sprites (5 bytes each), +30 the writes
(offset, length, bytes).

The scripts' places are found from the ROM alone: every 3-byte pointer in the ROM whose target reads as a whole
script (known commands, sprites of the collection, jumps to scripts, an end) is a start; from there every place
a step can leave the script pointer at. A pointer that only looks like one adds entries nobody asks for.
"""
import struct

ROM_BASE = 0x200000
LO, HI = 0x390000, 0x3F0000                 # the scripts' chunks (build.py ngp_chunks: copied whole)
SIZE = {0: 1, 1: 4, 2: 4, 3: 2, 4: 6, 5: 3, 6: 4, 7: 6, 9: 4, 0x0A: 7, 0x0B: 3, 0x0C: 4, 0x0D: 4, 0x0E: 4}
ENTRY = 42


class Tab:
    def __init__(self, rom, sprite_ok):
        self.b = rom.b
        self.sprite_ok = sprite_ok          # sprite (collection offset) -> drawable
        self.valid = {}                     # place -> the script from it reads whole
        self.steps = {}                     # place -> entries (bytes) or None

    def rd(self, p):
        return self.b[p - ROM_BASE]

    def w16(self, p):
        return self.rd(p) | self.rd(p + 1) << 8

    def p24(self, p):
        return self.rd(p) | self.rd(p + 1) << 8 | self.rd(p + 2) << 16

    def inside(self, p):
        return LO <= p < HI - 8

    # ---- is this a script? every command from p on (all the ways it may go) is known and sound, and each way
    # ends (00, a wait for ever, or back at a place seen)
    def script(self, p):
        if p in self.valid:
            return self.valid[p]
        seen, todo, n, ok = set(), [p], 0, True
        while todo and ok:
            q = todo.pop()
            while True:
                if q in seen:
                    break
                if self.valid.get(q):
                    break
                if not self.inside(q) or self.valid.get(q) is False:
                    ok = False
                    break
                seen.add(q)
                n += 1
                if n > 400:
                    ok = False
                    break
                c = self.rd(q)
                if c == 0:
                    break
                if c == 1:
                    if not self.sprite_ok(self.w16(q + 2)):
                        ok = False
                    if self.rd(q + 1) == 0:
                        break
                    q += 4
                elif c == 2:
                    q = self.p24(q + 1)
                elif c == 3:
                    if self.rd(q + 1) == 0:
                        break
                    q += 2
                elif c in (4, 0x0E):
                    if not self.sprite_ok(self.w16(q + 2)) or self.rd(q + 1) & 0x3C:
                        ok = False
                    q += SIZE[c]
                elif c in (5, 6, 7):
                    if self.rd(q + 1) >= 0x80:
                        ok = False
                    q += SIZE[c]
                elif c == 8:
                    nn = self.rd(q + 2)
                    if self.rd(q + 1) >= 0x80 or nn == 0 or nn > 32:
                        ok = False
                        break
                    k = self.rd(q + 3)
                    if k not in (4, 0x0E):
                        ok = False
                        break
                    for i in range(nn):
                        e = q + 3 + i * SIZE[k]
                        if self.rd(e) != k or not self.sprite_ok(self.w16(e + 2)):
                            ok = False
                    q += 3 + nn * SIZE[k]
                elif c == 9:
                    if not ROM_BASE <= self.p24(q + 1) < 0x400000:
                        ok = False
                    q += 4
                elif c == 0x0A:
                    if self.rd(q + 1) >= 0x80 or self.rd(q + 2) > 9:
                        ok = False
                    todo.append(self.p24(q + 4))
                    q += 7
                elif c in (0x0B, 0x0C, 0x0D):
                    q += SIZE[c]
                else:
                    ok = False
                if not ok:
                    break
        for q in seen:
            if ok:
                self.valid[q] = True
        if not ok:
            self.valid[p] = False
        return ok

    # ---- the step from place p: its entries (one a case), and the places it may leave the script at
    def step(self, p):
        if p in self.steps:
            return self.steps[p]
        out = []
        self._walk(p, p, p, [], None, [], 0, out)
        self.steps[p] = out
        return out

    def _walk(self, p0, q, st, writes, test, sprites, jumps, out):
        """st: the script pointer as the object holds it (the interpreter stores it at a jump, before it; after
        a write; at a condition's target; at the command 01; past a wait just over)"""
        while True:
            if not self.inside(q):
                return
            c = self.rd(q)
            if c == 2:
                jumps += 1
                if jumps > 8:
                    return
                st = q
                q = self.p24(q + 1)
            elif c in (5, 6, 7):
                n = SIZE[c] - 2
                if sprites or len(writes) >= 2:
                    return
                writes = writes + [(self.rd(q + 1), bytes(self.rd(q + 2 + i) for i in range(n)))]
                q += SIZE[c]
                st = q
            elif c == 0x0A:
                oo = self.rd(q + 1)
                if (test and not (self.rd(q + 2) == 8 and test[0] == oo and test[1] == 8 and not test[3])) or any(o <= oo < o + len(v) for o, v in writes):
                    return
                op, vv = self.rd(q + 2), self.rd(q + 3)
                if test and op == 8 and test[0] == oo and test[1] == 8 and not test[3]:
                    ex = test[4] if len(test) > 4 else (test[2],)       # (a chain of "byte = value": equal to this one,
                    if vv in ex:                        # so none before; or, after them all, none of them)
                        return
                    self._walk(p0, self.p24(q + 4), self.p24(q + 4), writes, (oo, 8, vv, True), sprites, jumps + 1, out)
                    test = (oo, 8, vv, False, ex + (vv,))
                    q += 7
                    continue
                self._walk(p0, self.p24(q + 4), self.p24(q + 4), writes, (oo, op, vv, True), sprites, jumps + 1, out)
                test = (oo, op, vv, False)
                q += 7
            elif c == 8:
                oo, nn, k = self.rd(q + 1), self.rd(q + 2), self.rd(q + 3)
                if test and test[3] and test[0] == oo and k in (4, 0x0E) and len(sprites) < 3 and \
                        (test[1] == 8 and test[2] < nn or test[1] == 5 and test[2] >= nn):
                    if test[1] == 8:                    # (a second choice by the same byte: the case is known)
                        sprites = sprites + [self._spr(q + 3 + test[2] * SIZE[k])]
                    q += 3 + nn * SIZE[k]
                    continue
                if test or any(o <= oo < o + len(v) for o, v in writes) or k not in (4, 0x0E):
                    return
                past = q + 3 + nn * SIZE[k]
                if len(sprites) < 3:
                    for i in range(nn):                 # (the object's byte = i: command i drawn)
                        e = q + 3 + i * SIZE[k]
                        self._walk(p0, past, st, writes, (oo, 8, i, True), sprites + [self._spr(e)], jumps, out)
                test = (oo, 5, nn, True)                # (nn or more, unsigned: none)
                q = past
            elif c in (4, 0x0E):
                if len(sprites) >= (3 if writes else 4):        # (a fourth's bytes run into the writes' place)
                    return
                sprites = sprites + [self._spr(q)]
                q += SIZE[c]
            elif c == 1:
                if sprites:
                    return
                dd = self.rd(q + 1)
                s = bytes([0, self.rd(q + 2), self.rd(q + 3)])
                out.append(self._entry(p0, 4, dd, q, test, writes, [], s))
                if dd:
                    k = 0x84 | (0x40 if self.rd(q + 4) == 0 else 0)
                    out.append(self._entry(p0, k, dd, q + 4, test, writes, [], s))
                return
            elif c == 3:
                if not sprites:
                    return
                dd = self.rd(q + 1)
                if writes and len(sprites) > 3:
                    return
                n = len(sprites) if len(sprites) < 4 else 5      # (the kind's number)
                out.append(self._entry(p0, n, dd, st, test, writes, sprites, None))
                if dd:
                    k = 0x80 | n | (0x40 if self.rd(q + 2) == 0 else 0)
                    out.append(self._entry(p0, k, dd, q + 2, test, writes, sprites, None))
                return
            else:
                return

    def _spr(self, e):
        """(command, ff, sprite low, high, xx, yy)"""
        if self.rd(e) == 4:
            return (4, self.rd(e + 1), self.rd(e + 2), self.rd(e + 3), self.rd(e + 4), self.rd(e + 5))
        return (0x0E, self.rd(e + 1), self.rd(e + 2), self.rd(e + 3), 0, 0)

    def _entry(self, p0, kind, dd, after, test, writes, sprites, s01):
        if test and len(test) > 4:                   # (none of a chain's values: no test, after the others: pack)
            test = None
        e = bytearray(ENTRY)
        e[0:3] = struct.pack('<I', p0)[:3]
        e[3] = kind | ((0x20 | (0x10 if test[3] else 0)) if test else 0)
        e[4] = dd
        e[5:8] = struct.pack('<I', after)[:3]
        if test:
            e[8], e[9], e[10] = test[0], test[1] & 0x0F, test[2]
        e[9] |= len(writes) << 4
        rx = ry = 0
        o = 15
        if s01 is not None:
            e[15:18] = s01
        for c, ff, s0, s1, xx, yy in sprites:
            if c == 4:
                e[o:o + 5] = bytes([ff & 0xFD, s0, s1, xx, yy])
                rx = max(rx, 256 - xx if xx & 0x80 else xx)
                ry = max(ry, 256 - yy if yy & 0x80 else yy)
            else:
                e[o:o + 5] = bytes([ff | 2, s0, s1, 0, 0])
            o += 5
        if rx < 112 and ry < 120:
            e[11:15] = bytes([rx + 64, 2 * rx + 32, ry + 64, 2 * ry + 16])
        o = 30
        for oo, v in writes:
            e[o:o + 2 + len(v)] = bytes([oo, len(v)]) + v
            o += 2 + len(v)
        assert o <= ENTRY
        return bytes(e), after

    # ---- every place: the starts (pointers into the scripts' chunks that read as scripts), then on
    def places(self):
        b = self.b
        starts = set()
        for o in range(len(b) - 2):
            if 0x39 <= b[o + 2] <= 0x3E:
                p = b[o] | b[o + 1] << 8 | b[o + 2] << 16
                if p not in starts and self.script(p):
                    starts.add(p)
        todo, done = sorted(starts), set()
        while todo:
            p = todo.pop()
            if p in done:
                continue
            done.add(p)
            for e, after in self.step(p):
                if after not in done:
                    todo.append(after)
        return {p: [e for e, _ in self.steps[p]] for p in done if self.steps[p]}


def table(rom, sprite_ok):
    return Tab(rom, sprite_ok).places()


def pack(tab, bank0):
    """the table for the ROM: the directory (bank bank0: $4000 + 4 x the place's low 10 bits: the bank and the
    address of that bucket's entries, bank 0: none; the banks' low bytes) and the entries' banks (from bank0 + 1): 6 entries a page
    (at 0, 42 .. 210: an entry never crosses a page), a bucket's entries one after the other, the buckets in
    the order of their numbers; do_anim reads on until an entry's first byte is not the place's low byte (it
    compares the whole place, so a neighbour with the same low byte only costs time), and a byte after a
    bank's last entry stops it there"""
    by = {}
    for p in sorted(tab):
        t = any(e[3] & 0x20 for e in tab[p])         # (lasting waits first, but of 1; what a chain of tests leaves, last)
        by.setdefault(p & 0x3FF, []).extend(sorted(tab[p], key=lambda e: (t and not e[3] & 0x20, (e[3] >> 7) ^ (e[4] == 1))))
    d = bytearray(0x4000)
    PER = 0x4000 // 256 * 6                          # (the entries a bank holds)
    banks, cur, pos = [], bytearray(0x4000), 0

    def slot(n):                                     # entry number n of a bank -> its offset
        return (n // 6) * 256 + (n % 6) * ENTRY
    for i in sorted(by):
        es = by[i]
        assert len(es) < PER
        if pos + len(es) + 1 > PER:                  # (+ 1: the stop after it)
            banks.append(bytes(cur))
            cur, pos = bytearray(0x4000), 0
        o = slot(pos)
        bk = bank0 + 1 + len(banks) & 255            # (the bank's low byte; 0: no bucket)
        assert bk
        d[4 * i:4 * i + 3] = bytes([bk, o & 255, 0x40 + (o >> 8)])
        for e in es:
            assert len(e) == ENTRY and e[0] == i & 255 and e[3]
            o = slot(pos)
            cur[o:o + ENTRY] = e
            pos += 1
        cur[slot(pos)] = (i & 255) ^ 0xFF            # the stop (the next bucket's first entry goes over it)
    banks.append(bytes(cur))
    return bytes(d), banks


if __name__ == '__main__':
    import collections
    import sys
    sys.path.insert(0, __file__.rsplit('/', 1)[0])
    from rom import Rom
    import build
    import sonic
    rom = Rom()
    cb, n = build.cached('coll', rom, lambda: sonic.collection_banks(rom))
    ok = set(cb[0][2 * i] | cb[0][2 * i + 1] << 8 for i in range(n))
    t = table(rom, lambda s: s in ok)
    ne = sum(len(v) for v in t.values())
    print('%d places, %d entries (%d KB); the most cases at one place: %d' % (
        len(t), ne, ne * ENTRY // 1024, max(len(v) for v in t.values())))
    h = collections.Counter((p & 0x3FF) for p in t)
    print('by the low 10 bits: %d buckets used, the fullest %d places' % (len(h), max(h.values())))
    d, bk = pack(t, 100)
    print('%d banks and the directory' % len(bk))
