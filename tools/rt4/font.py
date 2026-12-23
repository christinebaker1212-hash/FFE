"""Latin font: font.txt -> 11x11 cells (2 bytes x 11 rows) and advance widths for 0x20-0x7e."""
import os
SPACE=4
def load():
    G={}; c=None
    for l in open(os.path.join(os.path.dirname(__file__),'font.txt')).read().split('\n')[1:]:
        if l.startswith('= '): c=l[2]; G[c]=[]
        elif l: G[c].append(l)
    return G
def build():
    G=load(); cells=bytearray(22); adv=[SPACE]
    for o in range(0x21,0x7f):
        g=G[chr(o)]; rows=[0]+[sum(1<<(15-i) for i,x in enumerate(r) if x=='#') for r in g]
        for v in rows: cells+=bytes([v>>8,v&255])
        w=len(g[0])+1
        if chr(o).isdigit(): w=6
        adv.append(w)
    return bytes(cells),adv
_A=None
def width(s):
    """pixel width of a one-line string as the patched engine draws it (\\t + 3 hex = colour)"""
    global _A
    if _A is None: _A=build()[1]
    n=i=0
    while i<len(s):
        c=s[i]
        if c=='\t': i+=4; continue
        if c=='\x08': i+=2; continue
        o=ord(c); n+=_A[o-0x20] if 0x20<=o<0x7f else 12; i+=1
    return n
if __name__=='__main__':
    import sys
    G=load()
    for l in sys.argv[1:]:
        for r in range(10): print('.'.join(G[c][r] if c!=' ' else '...' for c in l).replace('.',' '))
        print(width(l),len(l))
