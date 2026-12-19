import sys, os
sys.path.insert(0, os.path.dirname(__file__))
from iso import Disc
d = Disc(sys.argv[1]); out = sys.argv[2]
for p, lba, size, e in d.walk():
    if '/MOVIE/' in p: continue
    dst = os.path.join(out, p.lstrip('/').split(';')[0])
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    open(dst, 'wb').write(d.read_file(lba, size))
