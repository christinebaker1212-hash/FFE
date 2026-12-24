"""Every object of a level looked at while it is active: its animation script (+1E) must be a whole script of the owner's ROM
(anitab.py reads it). Finds a wrong bank or address in our code, whose object then simply does not show.
    python3 tools/spa/test/scrchk.py ROM LEVEL"""
import os
import sys
sys.path[:0] = [os.path.dirname(os.path.abspath(__file__)), os.path.join(os.path.dirname(os.path.abspath(__file__)), '..')]
from emu import *
import rom as RM, anitab
from collections import Counter
rom,lv=sys.argv[1],int(sys.argv[2]); R=ram(rom); r=RM.Rom(os.path.join(ROOT, 'roms', 'spa.ngc')); T=anitab.Tab(r,lambda s:True)
t=r.ptr(0x19F796+4*lv); P=set()
for off in {r.u16(t+2+2*k) for k in range(r.b[t]*r.b[t+1])}-{0}:
    q=t+2+off
    for j in range(r.b[q+1]): P.add((r.u16(q+4+10*j)//112*112+56,r.u16(q+6+10*j)//96*96+48))
P=sorted(P); bad=Counter(); seen=set()
def start():
    global e
    e=Emu(rom); e.start(R,lv); e.f(200)
start(); x=y=None
def put(X,Y):
    h,hy='%02X%02X'%(X&255,X>>8),'%02X%02X'%(Y&255,Y>>8)
    for off,v in ((0x11,'00'),(0x12,h),(0x15,'00'),(0x16,hy),(0x18,'000000000000'),(0x3A,hy),(0x3E,'7800')): e.P(0,0xC400+off,v)
def pos():
    q=e.r(0xC412,6); return q[0]|q[1]<<8,q[4]|q[5]<<8
x,y=pos(); i=0
while i<len(P):
    X,Y=P[i]; i+=1; dead=False
    for k in range(600):
        x+=max(-24,min(24,X-x)); y+=max(-24,min(24,Y-y)); put(x,y); e.f(2)
        if e.r(R['death'],1)[0]: dead=True; break
        if (x,y)==(X,Y) and k%8==7:
            d=0
            for j in range(12): put(x,y); e.f(2)
            break
    for k in range(28):
        ob=e.R(4,0xD100+128*k,0x30)
        if ob[0]|ob[1]:
            p=ob[0x1E]|ob[0x1F]<<8|ob[0x20]<<16; st=ob[0]|ob[1]<<8
            seen.add(p)
            if p and not (0x390000<=p<0x3F0000 and T.script(p)): bad[hex(p),hex(ob[2]<<16|st)]+=1; 
            if p and bad.get((hex(p),hex(ob[2]<<16|st)))==1: print(lv,'bad',hex(p),'state',ob[:3].hex(),'at',ob[0x12]|ob[0x13]<<8,ob[0x16]|ob[0x17]<<8,flush=True)
    if dead: e.q(); start(); x,y=pos()
print(lv,'places',len(P),'scripts',len(seen),'bad',len(bad),flush=True)
