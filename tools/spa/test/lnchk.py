"""The rings' lent palette (objcc.s ln_get / ln_tick) over a random run: every loaded object palette keeps the colours
of its id, the loan is given back, no object is left on a palette no longer lent.
    python3 tools/spa/test/lnchk.py ROM LEVEL FRAMES"""
import sys
from emu import Emu, ram
rom=sys.argv[1]; lv=int(sys.argv[2]); N=int(sys.argv[3])    # (rings given again and again: hits scatter some)
R=ram(rom); e=Emu(rom); e.start(R,lv)
known={}; bad=0; loans=0; back=0; prev=0; badrefs=0; cntbad=0
import random; rnd=random.Random(lv)
f=0
while f<N:
    if e.r(R['rings'],1)[0]<5: e.P(0,R['rings'],'0A00')
    k=rnd.choice(['r','r','r','ra','ra','l','la','-'])
    for i in range(rnd.randint(3,14)):
        e.f(3,k); f+=3
        on=e.r(R['ln_on'],1)[0]; ids=e.r(R['pal_ids'],12); buf=e.r(R['pal_buf'],32)
        if on and not prev: loans+=1
        if prev and not on: back+=1
        prev=on
        for c in range(4):
            i_=ids[3*c]|ids[3*c+1]<<8; col=bytes(buf[8*c+2:8*c+8])
            if ids[3*c+2]==0 and i_ in (0,0xFFFF): continue
            if on==c+4:
                want=known.get(0x1B)
                if want and col!=want: bad+=1; print(f,'loan slot colours',c,col.hex(),want.hex())
                continue
            w=known.setdefault(i_,col)
            if w!=col: bad+=1; print(f,'slot',c,'id %x'%i_,col.hex(),w.hex()); known[i_]=col
        refs=[0]*4
        for n in range(28):
            b=e.R(4,0xD100+0x80*n,0x29)
            if b[0]|b[1]==0: continue
            for q in b[0x27:0x29]:
                if q&0x40 and q!=0xFF and (q&0x3F)!=on: badrefs+=1; print(f,'ref %02x on %d obj %d'%(q,on,n))
print('level',lv,'loans',loans,'back',back,'bad',bad,'badrefs',badrefs)
e.q()
