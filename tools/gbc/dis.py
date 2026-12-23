"""LR35902 disassembler.  python3 dis.py ROM BANK:ADDR [LINES]   (hex)"""
import sys
R = ['b', 'c', 'd', 'e', 'h', 'l', '(hl)', 'a']; RP = ['bc', 'de', 'hl', 'sp']; RP2 = ['bc', 'de', 'hl', 'af']
CC = ['nz', 'z', 'nc', 'c']; AL = ['add', 'adc', 'sub', 'sbc', 'and', 'xor', 'or', 'cp']
ROT = ['rlc', 'rrc', 'rl', 'rr', 'sla', 'sra', 'swap', 'srl']
IO = {0x00: 'P1', 0x01: 'SB', 0x02: 'SC', 0x04: 'DIV', 0x05: 'TIMA', 0x06: 'TMA', 0x07: 'TAC', 0x0F: 'IF', 0x40: 'LCDC', 0x41: 'STAT', 0x42: 'SCY',
      0x43: 'SCX', 0x44: 'LY', 0x45: 'LYC', 0x46: 'DMA', 0x47: 'BGP', 0x4A: 'WY', 0x4B: 'WX', 0x4D: 'KEY1', 0x4F: 'VBK', 0x51: 'HDMA1', 0x52: 'HDMA2',
      0x53: 'HDMA3', 0x54: 'HDMA4', 0x55: 'HDMA5', 0x56: 'RP', 0x68: 'BCPS', 0x69: 'BCPD', 0x6A: 'OCPS', 0x6B: 'OCPD', 0x70: 'SVBK', 0xFF: 'IE'}
def io(n): return IO.get(n, '%02x' % n)
def one(d, o, pc):
    """-> (length, text, target or None, ends)"""
    b = d[o]; x, y, z = b >> 6, b >> 3 & 7, b & 7; p, q = y >> 1, y & 1
    n = d[o + 1] if o + 1 < len(d) else 0; nn = n | (d[o + 2] if o + 2 < len(d) else 0) << 8
    rel = (pc + 2 + (n ^ 0x80) - 0x80) & 0xFFFF
    if b == 0xCB:
        x, y, z = n >> 6, n >> 3 & 7, n & 7
        return 2, (ROT[y] + ' ' + R[z]) if x == 0 else '%s %d,%s' % (['', 'bit', 'res', 'set'][x], y, R[z]), None, 0
    if x == 0:
        if z == 0:
            if y == 0: return 1, 'nop', None, 0
            if y == 1: return 3, 'ld ($%04x),sp' % nn, None, 0
            if y == 2: return 2, 'stop', None, 0
            if y == 3: return 2, 'jr $%04x' % rel, rel, 1
            return 2, 'jr %s,$%04x' % (CC[y - 4], rel), rel, 0
        if z == 1: return (3, 'ld %s,$%04x' % (RP[p], nn), None, 0) if not q else (1, 'add hl,' + RP[p], None, 0)
        if z == 2: return 1, ('ld (%s),a' if not q else 'ld a,(%s)') % ['bc', 'de', 'hl+', 'hl-'][p], None, 0
        if z == 3: return 1, ('inc ' if not q else 'dec ') + RP[p], None, 0
        if z == 4: return 1, 'inc ' + R[y], None, 0
        if z == 5: return 1, 'dec ' + R[y], None, 0
        if z == 6: return 2, 'ld %s,$%02x' % (R[y], n), None, 0
        return 1, ['rlca', 'rrca', 'rla', 'rra', 'daa', 'cpl', 'scf', 'ccf'][y], None, 0
    if x == 1: return (1, 'halt', None, 0) if b == 0x76 else (1, 'ld %s,%s' % (R[y], R[z]), None, 0)
    if x == 2: return 1, '%s %s' % (AL[y], R[z]), None, 0
    if z == 0:
        if y < 4: return 1, 'ret ' + CC[y], None, 0
        return [(2, 'ldh (<%s),a' % io(n), None, 0), (2, 'add sp,$%02x' % n, None, 0), (2, 'ldh a,(<%s)' % io(n), None, 0), (2, 'ld hl,sp+$%02x' % n, None, 0)][y - 4]
    if z == 1:
        if not q: return 1, 'pop ' + RP2[p], None, 0
        return [(1, 'ret', None, 1), (1, 'reti', None, 1), (1, 'jp hl', None, 1), (1, 'ld sp,hl', None, 0)][p]
    if z == 2:
        if y < 4: return 3, 'jp %s,$%04x' % (CC[y], nn), nn, 0
        return [(1, 'ld ($ff00+c),a', None, 0), (3, 'ld ($%04x),a' % nn, None, 0), (1, 'ld a,($ff00+c)', None, 0), (3, 'ld a,($%04x)' % nn, None, 0)][y - 4]
    if z == 3:
        if y == 0: return 3, 'jp $%04x' % nn, nn, 1
        if y == 6: return 1, 'di', None, 0
        if y == 7: return 1, 'ei', None, 0
    if z == 4 and y < 4: return 3, 'call %s,$%04x' % (CC[y], nn), nn, 0
    if z == 5:
        if not q: return 1, 'push ' + RP2[p], None, 0
        if p == 0: return 3, 'call $%04x' % nn, nn, 0
    if z == 6: return 2, '%s $%02x' % (AL[y], n), None, 0
    if z == 7: return 1, 'rst $%02x' % (y * 8), y * 8, 0
    return 1, 'db $%02x' % b, None, 0
def off(bank, a): return a if a < 0x4000 else bank * 0x4000 + (a & 0x3FFF)
def dis(d, bank, a, n):
    out = []
    for _ in range(n):
        o = off(bank, a)
        if o >= len(d): break
        l, t, tg, e = one(d, o, a)
        out.append('%02x:%04x  %-9s %s' % (bank, a, d[o:o + l].hex(), t)); a += l
        if e: out.append('')
        if a >= 0x8000: break
    return '\n'.join(out)
if __name__ == '__main__':
    d = open(sys.argv[1], 'rb').read(); b, a = sys.argv[2].split(':')
    print(dis(d, int(b, 16), int(a, 16), int(sys.argv[3]) if len(sys.argv) > 3 else 60))
