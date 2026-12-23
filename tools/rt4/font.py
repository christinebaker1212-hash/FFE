"""Latin font: font.txt -> 11x11 cells (2 bytes x 11 rows) and advance widths for 0x20-0x7e."""
import os
SPACE=4
def load(name='font.txt'):
    G={}; c=None
    for l in open(os.path.join(os.path.dirname(__file__),name)).read().split('\n')[1:]:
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
def build2():
    """condensed letters (font2.txt), same cell layout; advance 0 = not drawn, use the normal letter"""
    G=load('font2.txt'); cells=bytearray(22); adv=[3]
    for o in range(0x21,0x7f):
        g=G.get(chr(o)); rows=[0]*11 if g is None else [0]+[sum(1<<(15-i) for i,x in enumerate(r) if x=='#') for r in g]
        for v in rows: cells+=bytes([v>>8,v&255])
        adv.append(len(g[0])+1 if g else 0)
    return bytes(cells),adv
_A=None
def width(s):
    """pixel width of a one-line string as the patched engine draws it (\\t + 3 hex = colour)"""
    global _A
    if _A is None: _A=build()[1]
    n=i=cells=run=0; start=True
    while i<len(s):
        c=s[i]
        if c=='\t': i+=4; continue
        if c=='\x08': i+=2; continue
        i+=1
        if c==' ': n+=_A[0]; cells+=1; run+=1; continue
        if run>1 or run and start: n=max(n,cells*6)         # runs of spaces keep columns aligned (pos_snap in engine.c)
        run=0; start=False; h=0x20<=ord(c)<0x7f; n+=_A[ord(c)-0x20] if h else 12; cells+=1 if h else 2
    return n
if __name__=='__main__':
    import sys
    G=load()
    for l in sys.argv[1:]:
        for r in range(10): print('.'.join(G[c][r] if c!=' ' else '...' for c in l).replace('.',' '))
        print(width(l),len(l))
