"""Patches written in C: compiled for the R3000 (the assembler keeps the load-delay slots), every section placed
into free space of the program.  Needs mipsel-linux-gnu-gcc."""
import subprocess, tempfile, os, re, struct
import deadcode

T = 'mipsel-linux-gnu-'
FLAGS = '-march=r3000 -mabi=32 -mfp32 -msoft-float -Os -G0 -mno-abicalls -fno-pic -ffreestanding -fno-builtin -fno-toplevel-reorder ' \
        '-ffunction-sections -fdata-sections -fno-stack-protector -fno-zero-initialized-in-bss -Wall -Werror'.split()


class Exe:
    """a PS-X EXE being patched, with an allocator over its dead functions"""
    def __init__(s, data, name=''):
        s.d = bytearray(data); s.name = name; s.base, s.size = struct.unpack_from('<II', data, 24)
        s.free = sorted([a, n] for a, n in deadcode.scan(data)); s.total = sum(n for _, n in s.free)
        for a, n in s.free: s.d[s.off(a):s.off(a) + n] = (b'\xff\xff\0\x10' + bytes(4)) * (n // 8) + bytes(n % 8)      # endless loop: a wrong guess hangs at its own address
    def off(s, va):
        assert s.base <= va < s.base + s.size, hex(va); return va - s.base + 0x800
    def word(s, va): return struct.unpack_from('<I', s.d, s.off(va))[0]
    def half(s, va): return struct.unpack_from('<H', s.d, s.off(va))[0]
    def put(s, va, b, old=None):
        o = s.off(va)
        if old is not None: assert bytes(s.d[o:o + len(old)]) == old, (s.name, hex(va), s.d[o:o + len(old)].hex())
        s.d[o:o + len(b)] = b
    def poke(s, va, new, old):
        """replace one instruction or word"""
        assert s.word(va) == old, (s.name, hex(va), hex(s.word(va))); s.put(va, struct.pack('<I', new))
    def alloc(s, n, align=4):
        best = None
        for f in s.free:
            a = (f[0] + align - 1) & -align
            if a + n <= f[0] + f[1] and (best is None or f[1] < best[1]): best = f
        assert best, '%s: no free chunk of %d bytes (%d left)' % (s.name, n, sum(f[1] for f in s.free))
        a = (best[0] + align - 1) & -align; end = (a + n + 3) & -4; best[1] = best[0] + best[1] - end; best[0] = end; return a
    def left(s): return sum(f[1] for f in s.free)
    def release(s, a, n):
        """hand over space that the patch no longer needs (old strings, old tables)"""
        e = (a + n) & -4; a = (a + 3) & -4
        if e > a: s.free.append([a, e - a])
    def call(s, va, target, old=None):
        """point the jal at va to target"""
        w = s.word(va); assert w >> 26 == 3 and (old is None or w == 0x0c000000 | (old >> 2 & 0x3ffffff)), (hex(va), hex(w))
        s.put(va, struct.pack('<I', 0x0c000000 | (target >> 2 & 0x3ffffff)))
    def divert(s, va, target):
        """every call of the function at va goes to target; returns the address that still runs the old function"""
        a, b = s.word(va), s.word(va + 4)
        for w in (a, b): assert w >> 26 not in (1, 2, 3, 4, 5, 6, 7) and not (w >> 26 == 0 and w & 63 in (8, 9)), hex(w)
        t = s.alloc(16); s.put(t, struct.pack('<4I', a, b, 0x08000000 | (va + 8 >> 2 & 0x3ffffff), 0))
        s.put(va, struct.pack('<2I', 0x08000000 | (target >> 2 & 0x3ffffff), 0)); return t

    def symbol(s, name):
        """LoadImage, MoveImage: the library function that names itself in an error message"""
        a = s.d.find(name.encode() + b'\0') - 0x800 + s.base; hi = a + 0x8000 >> 16; lo = a & 0xffff; W = struct.unpack('<%dI' % (len(s.d) - 0x800 >> 2), s.d[0x800:len(s.d) & ~3])
        k = next(k for k in range(len(W) - 6) if W[k] >> 26 == 15 and W[k] & 0xffff == hi and any(W[k + j] >> 26 == 9 and W[k + j] & 0xffff == lo for j in range(1, 5)))
        while W[k] >> 15 != 0x27bd << 1 | 1: k -= 1
        return s.base + 4 * k

    def compile(s, src, syms={}, defs={}):
        """compile and place; returns {symbol: address}.  syms: addresses the source may use as externs"""
        with tempfile.TemporaryDirectory() as d:
            o = d + '/p.o'; run = lambda *a: subprocess.run(a, check=True, capture_output=True, text=True).stdout
            try: run(T + 'gcc', *FLAGS, *('-D%s=%s' % kv for kv in defs.items()), '-c', src, '-o', o)
            except subprocess.CalledProcessError as e: raise SystemExit(e.stderr)
            secs = []
            for m in re.finditer(r'^\s*\d+\s+(\.\S+)\s+([0-9a-f]{8})\s.*?2\*\*(\d+)\s*\n\s*(.*)$', run(T + 'objdump', '-h', o), re.M):
                if 'ALLOC' in m[4] and int(m[2], 16) and not m[1].startswith(('.MIPS', '.reginfo', '.pdr', '.note')): secs.append((m[1], int(m[2], 16), 1 << int(m[3])))
            assert not [x for x in secs if x[0].startswith('.bss')], 'initialise every variable'
            at = [(n, s.alloc(z, max(4, al)), z) for n, z, al in sorted(secs, key=lambda x: -x[1])]
            with open(d + '/l.ld', 'w') as f:
                f.write(''.join('%s = 0x%x;\n' % kv for kv in syms.items()) + 'SECTIONS {\n' + ''.join(' .s%d 0x%x : { %s(%s) }\n' % (i, a, '*', n) for i, (n, a, z) in enumerate(at)) + ' /DISCARD/ : { *(*) }\n}\n')
            try: run(T + 'ld', '-T', d + '/l.ld', '-o', d + '/p.elf', o, '--no-warn-mismatch')
            except subprocess.CalledProcessError as e: raise SystemExit(e.stderr)
            for i, (n, a, z) in enumerate(at):
                run(T + 'objcopy', '-O', 'binary', '-j', '.s%d' % i, d + '/p.elf', d + '/b'); b = open(d + '/b', 'rb').read(); assert len(b) == z, (n, len(b), z); s.put(a, b)
            R = {}
            for l in run(T + 'nm', d + '/p.elf').split('\n'):
                p = l.split()
                if len(p) == 3 and p[2] not in syms: R[p[2]] = int(p[0], 16)
            return R


def load_delay(exe, lo, hi):
    """addresses in [lo, hi) where a loaded register is read in the delay slot of its load"""
    bad = []
    for a in range(lo, hi - 4, 4):
        w, v = exe.word(a), exe.word(a + 4)
        if w >> 26 not in (32, 33, 34, 35, 36, 37, 38) or not w >> 16 & 31: continue
        rt = w >> 16 & 31; op = v >> 26; rs, r2 = v >> 21 & 31, v >> 16 & 31
        use = {rs, r2} if op == 0 or op in (4, 5) or 40 <= op <= 46 else set() if op in (2, 3, 15) else {rs}
        if op in (34, 38): use = {rs}
        if rt in use: bad.append(a)
    return bad
