"""List jal callers of given functions in an EXE (or raw overlay with base)."""
import struct, sys
sys.path.insert(0, __import__('os').path.dirname(__file__))
from mips import load_exe
path = sys.argv[1]
if len(sys.argv) > 3:
    base = int(sys.argv[3], 16); code = open(path, 'rb').read()
else:
    base, code = load_exe(path)
for t in sys.argv[2].split(','):
    t = int(t, 16)
    w = 0x0c000000 | ((t >> 2) & 0x3ffffff)
    n = len(code)//4
    ws = struct.unpack('<%dI' % n, code[:n*4])
    print(hex(t), [hex(base+4*i) for i, x in enumerate(ws) if x == w])
