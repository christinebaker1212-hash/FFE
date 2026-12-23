"""List consecutive 50-terminated strings: dump.py GAME HEXOFFSET COUNT  (or w5 for fixed 5-byte names)"""
import sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from textlib import *
R=os.environ.get('ROMS','/tmp/claude-0/s/688017639676/scratchpad/rom')
def rom(g): return open(os.path.join(R,GAMES[g]),'rb').read()
def show(d,o,C,end=None):
    s=''
    while d[o]!=0x50 and (end is None or o<end):
        b=d[o]; s+=C.get(b) or D.get(b) or '<%02x>'%b; o+=1
    return s,o+1
def names(g,o,n):
    d=rom(g);C=codes(g);l=[]
    for i in range(n):
        s,o2=show(d,o,C); l.append((o,s)); o=o2
    return l
def fixed(g,o,n,w):
    d=rom(g);C=codes(g); return [(o+i*w,show(d,o+i*w,C,o+i*w+w)[0]) for i in range(n)]
if __name__=='__main__':
    g,o,n=sys.argv[1],int(sys.argv[2],16),int(sys.argv[3])
    l=fixed(g,o,n,int(sys.argv[4])) if len(sys.argv)>4 else names(g,o,n)
    print('%x: '%o+' '.join('%d.%s'%(i+1,s) for i,(a,s) in enumerate(l))+' :%x'%l[-1][0])
