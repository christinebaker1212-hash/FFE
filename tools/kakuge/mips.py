"""Small MIPS helpers for the Kakuge Yarou EXE: reference finding and patching."""
import struct

BASE = 0x80010000
GP = 0x80069D80
HDR = 0x800

LOADSTORE = {0x20, 0x21, 0x23, 0x24, 0x25, 0x22, 0x26, 0x28, 0x29, 0x2b}  # lb lh lw lbu lhu lwl lwr sb sh sw


def words(d):
    n = len(d) // 4
    return list(struct.unpack('<%dI' % n, d[:n * 4]))


def writes_reg(w):
    """Register written by instruction w (None if none/unknown)."""
    op = w >> 26
    if w == 0:
        return None
    if op == 0:
        fn = w & 63
        if fn in (8, 0x0c, 0x0d, 0x18, 0x19, 0x1a, 0x1b, 0x11, 0x13):  # jr syscall break mult div mthi mtlo
            return None
        return (w >> 11) & 31
    if op in (2, 4, 5, 6, 7, 1):  # j beq bne blez bgtz regimm
        return None
    if op == 3:
        return 31
    if op in (0x28, 0x29, 0x2b, 0x2a, 0x2e, 0x3a):  # stores
        return None
    if op in (0x10, 0x12):  # cop0/cop2 moves: mfc writes rt
        rs = (w >> 21) & 31
        return (w >> 16) & 31 if rs in (0, 2) else None
    return (w >> 16) & 31


def find_code_refs(W, lo_addr, hi_addr, max_back=400):
    """Return list of (insn_index, target, kind) for instructions that form an
    address in [lo_addr, hi_addr) via lui+addiu/ori/load/store, or via $gp."""
    out = []
    for i, w in enumerate(W):
        op = w >> 26
        if op not in (0x09, 0x0d) and op not in LOADSTORE:
            continue
        rs = (w >> 21) & 31
        imm = w & 0xffff
        simm = imm - 0x10000 if imm & 0x8000 else imm
        if rs == 28:
            t = (GP + simm) & 0xffffffff
            if lo_addr <= t < hi_addr:
                out.append((i, t, 'gp'))
            continue
        if rs == 0:
            continue
        # walk back to the instruction that last wrote rs
        for k in range(i - 1, max(-1, i - max_back), -1):
            wk = W[k]
            if writes_reg(wk) == rs:
                if wk >> 26 == 0x0f:
                    hi = (wk & 0xffff) << 16
                    t = (hi + (imm if op == 0x0d else simm)) & 0xffffffff
                    if lo_addr <= t < hi_addr:
                        out.append((i, t, 'lui@%d' % k))
                break
    return out


def find_data_refs(W, lo_addr, hi_addr):
    return [(i, w) for i, w in enumerate(W) if lo_addr <= w < hi_addr]
