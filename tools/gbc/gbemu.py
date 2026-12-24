"""Python driver for the headless Game Boy Color (tools/gbc/shim.c).
   GBEMU=<dir made by build_emu.sh>"""
import ctypes as ct, os
D = os.environ.get('GBEMU') or os.path.join(os.path.dirname(__file__), '../../build/gbemu')
L = ct.CDLL(os.path.join(D, 'libgbemu.so'))
P = ct.c_void_p
for n, r, a in (('em_new', P, [ct.c_char_p, ct.c_int, ct.c_char_p, ct.c_int, ct.c_int]), ('em_free', None, [P]),
    ('em_link', None, [P, P]), ('em_bp', None, [P, P, ct.c_int, ct.c_int]), ('em_cov', None, [P, ct.c_int]), ('em_covp', P, [P]),
    ('em_audit', None, [P, ct.c_int]), ('em_nau', ct.c_int, [P]), ('em_au', P, [P]), ('em_splow', ct.c_int, [P]), ('em_seed', None, [ct.c_uint64]),
    ('em_watch', None, [P] + [ct.c_int] * 5), ('em_nhits', ct.c_int, [P]), ('em_hits', P, [P]), ('em_nw', ct.c_int, [P]),
    ('em_wlog', P, [P]), ('em_clear', None, [P]), ('em_keys', None, [P, ct.c_int]), ('em_run', ct.c_int, [P, ct.c_int]),
    ('em_run2', None, [P, P, ct.c_int]), ('em_px', P, [P]), ('em_mem', P, [P, ct.c_int, P, P]), ('em_read', ct.c_int, [P, ct.c_int]),
    ('em_regs', P, [P]), ('em_ssize', ct.c_int, [P]), ('em_save', None, [P, P]), ('em_load', ct.c_int, [P, ct.c_char_p, ct.c_int]), ('em_reset', None, [P])):
    f = getattr(L, n); f.restype = r; f.argtypes = a
KEY = dict(right=1, left=2, up=4, down=8, a=16, b=32, select=64, start=128)
def mask(k): return sum(KEY[x] for x in k.split('+')) if k else 0
CGB_E, AGB = 0x205, 0x207
class GB:
    def __init__(s, rom, model=CGB_E):
        s.rom = rom if isinstance(rom, bytes) else open(rom, 'rb').read()
        s.boot = open(os.path.join(D, 'cgb_boot.bin'), 'rb').read()
        s.h = L.em_new(s.boot, len(s.boot), s.rom, len(s.rom), model); s.links = None
    def run(s, n=1, k=''):
        L.em_keys(s.h, mask(k)); return L.em_run(s.h, n)
    def press(s, k, hold=4, after=8): s.run(hold, k); s.run(after)
    def mem(s, kind):
        sz = ct.c_size_t(); bk = ct.c_uint16(); p = L.em_mem(s.h, kind, ct.byref(sz), ct.byref(bk))
        return (ct.c_uint8 * sz.value).from_address(p)
    @property
    def wram(s): return s.mem(1)          # 8 banks of 0x1000
    @property
    def vram(s): return s.mem(3)
    @property
    def sram(s): return s.mem(2)
    @property
    def hram(s): return s.mem(4)
    @property
    def oam(s): return s.mem(7)
    def rd(s, a): return L.em_read(s.h, a)
    def w(s, a, bank=None): # offset in wram of a (C000-DFFF)
        return a - 0xC000 if a < 0xD000 else (bank or 1) * 0x1000 + a - 0xD000
    def regs(s):
        r = (ct.c_uint16 * 6).from_address(L.em_regs(s.h)); return dict(zip(('af', 'bc', 'de', 'hl', 'sp', 'pc'), r))
    def setregs(s, **k):
        r = (ct.c_uint16 * 6).from_address(L.em_regs(s.h))
        for n, v in k.items(): r[('af', 'bc', 'de', 'hl', 'sp', 'pc').index(n)] = v
    def bp(s, l, stop=False):
        a = (ct.c_uint32 * max(1, len(l)))(*[b << 16 | x for b, x in l]); L.em_bp(s.h, a, len(l), stop)
    def hits(s):
        n = L.em_nhits(s.h); a = (ct.c_uint32 * (8 * n)).from_address(L.em_hits(s.h)) if n else []
        return [tuple(a[i * 8:i * 8 + 8]) for i in range(n)]
    def watch(s, w=(0, 0), r=(0, 0), rbank=-1): L.em_watch(s.h, w[0], w[1], r[0], r[1], rbank)
    def wlog(s):
        n = L.em_nw(s.h); a = (ct.c_uint32 * (3 * n)).from_address(L.em_wlog(s.h)) if n else []
        return [tuple(a[i * 3:i * 3 + 3]) for i in range(n)]
    def clear(s): L.em_clear(s.h)
    AU = ('', 'VRAM write while drawing', 'VRAM read while drawing', 'OAM write while drawing', 'palette write while drawing', 'LCD off outside VBlank',
          'save RAM while locked', 'ROM bank out of range', 'DMA too long for VBlank', 'invalid opcode', 'code run outside ROM/RAM', 'access to FEA0-FEFF',
          'stack outside RAM', 'write to echo RAM', 'write to 6000-7FFF')
    def audit(s, on=1): L.em_audit(s.h, on)
    def audited(s):
        """-> [(kind, bank, address of the code, example, count)], lowest stack pointer"""
        n = L.em_nau(s.h); a = (ct.c_uint32 * (4 * n)).from_address(L.em_au(s.h)) if n else []
        return [(s.AU[a[i * 4]], a[i * 4 + 1] >> 16, a[i * 4 + 1] & 0xFFFF, a[i * 4 + 2], a[i * 4 + 3]) for i in range(n)], L.em_splow(s.h)
    def cov(s, on): L.em_cov(s.h, on)
    def covmap(s): return bytes((ct.c_uint8 * 0x200000).from_address(L.em_covp(s.h)))
    def save(s):
        b = (ct.c_uint8 * L.em_ssize(s.h))(); L.em_save(s.h, b); return bytes(b)
    def load(s, b): assert L.em_load(s.h, b, len(b)) == 0
    def img(s, scale=1):
        from PIL import Image
        i = Image.frombytes('RGBA', (160, 144), bytes((ct.c_uint32 * (160 * 144)).from_address(L.em_px(s.h)))).convert('RGB')
        return i.resize((160 * scale, 144 * scale), 0) if scale > 1 else i
def link(a, b): L.em_link(a.h, b.h)
def run2(a, b, n=1, ka='', kb=''):
    L.em_keys(a.h, mask(ka)); L.em_keys(b.h, mask(kb)); L.em_run2(a.h, b.h, n)
def sheet(imgs, cols, path, scale=2):
    from PIL import Image
    w, h = imgs[0].size; rows = (len(imgs) + cols - 1) // cols
    o = Image.new('RGB', (cols * (w + 4), rows * (h + 4)), (255, 0, 255))
    for i, m in enumerate(imgs): o.paste(m, ((i % cols) * (w + 4), (i // cols) * (h + 4)))
    o.resize((o.width * scale, o.height * scale), 0).save(path)
