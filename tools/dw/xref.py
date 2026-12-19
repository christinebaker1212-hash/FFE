"""Find lui/addiu (or ori/lw/sw...) references to an address in MIPS code, plus raw pointers."""
import struct, sys
def xrefs(code, base, target):
    hi = (target + 0x8000) >> 16 & 0xffff
    lo = target & 0xffff
    res = []
    n = len(code) // 4
    words = struct.unpack('<%dI' % n, code[:n*4])
    for i, w in enumerate(words):
        op = w >> 26
        if op in (0x09, 0x23, 0x21, 0x25, 0x20, 0x24, 0x2b, 0x29, 0x28, 0x0d, 0x22, 0x26, 0x2a, 0x2e, 0x32, 0x3a) and (w & 0xffff) == lo:
            # look back for lui with hi
            rs = (w >> 21) & 31
            for j in range(max(0, i-40), i):
                wj = words[j]
                if wj >> 26 == 0x0f and (wj >> 16) & 31 == rs and (wj & 0xffff) == hi:
                    res.append(('code', base + 4*i))
                    break
        if w == target:
            res.append(('ptr', base + 4*i))
    return res
if __name__ == '__main__':
    sys.path.insert(0, __import__('os').path.dirname(__file__))
    from mips import load_exe
    path = sys.argv[1]
    if len(sys.argv) > 3:
        base = int(sys.argv[3], 16); code = open(path,'rb').read()
    else:
        base, code = load_exe(path)
    for t in sys.argv[2].split(','):
        for k, a in xrefs(code, base, int(t, 16)):
            print(t, k, hex(a))
