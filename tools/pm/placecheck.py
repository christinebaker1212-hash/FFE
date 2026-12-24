"""Are all windows the size and at the place of the Japanese ones?
  placecheck.py ORIGINAL_DIR BUILT_DIR
Generation 2: the headers of all menus and windows. All games: every call of the routine that draws a frame, with
the sizes and the position loaded in front of it, and every such call that was moved or replaced."""
import sys,os,re
F={'red':'aka.gb','green':'midori.gb','blue':'ao.gb','yellow':'pikachu.gb','gold':'kin.gbc','silver':'gin.gbc','crystal':'crystal.gbc'}
def adr(i): return '%02x:%04x'%(i>>14,i%0x4000+(0x4000 if i>>14 else 0))
def main(orig,built):
    bad=0
    for g,f in F.items():
        a=open(os.path.join(orig,f),'rb').read(); e=f.split('.')[1]
        # the routine: draws the corner 79, the edge 7a, the corner 7b
        r=next(m.start() for m in re.finditer(rb'(?s)\xc5?\xe5\x3e\x79\x22|\xc5\xe5\x3e\x79\x22',a[:0x4000]))
        cand=[r,r+1] if a[r]==0xc5 else [r]
        if e=='gbc':                   # the routine that draws the frame and its colours, and calls the one above
            m=re.search(rb'(?s)\xc5\xe5\xcd'+re.escape(bytes([r&255,r>>8]))+rb'|\xc5\xe5\xcd'+re.escape(bytes([r+1&255,r>>8])),a[:0x4000]); cand.append(m.start())
        for v in('ja','loc'):
            b=open(os.path.join(built,'%s-%s.%s'%(g,v,e)),'rb').read(); n=c=h=0
            if e=='gbc':
                for i in range(0x1ffff0 if g=='crystal' else 0xffff0):
                    fl,y0,x0,y1,x1=a[i:i+5]
                    if fl in(0x40,0x48) and y0<y1<=17 and x0<x1<=19 and (0x40<=a[i+6]<0x80 or i<0x4000):
                        h+=1
                        if a[i:i+5]!=b[i:i+5]: bad+=1; print(g,v,'menu',adr(i),a[i:i+5].hex(' '),'->',b[i:i+5].hex(' '))
            for t in cand:
                for m in re.finditer(rb'[\xcd\xc3]'+re.escape(bytes([t&255,t>>8])),a):
                    i=m.start(); n+=1; p=a[i-7:i+3]; q=b[i-7:i+3]
                    if p!=q: c+=1; print(g,v,'frame',adr(i),p.hex(' '),'->',q.hex(' '))
            print('%s %s: %d menu headers, %d frames, %d of them different'%(g,v,h,n,c))
    return bad
if __name__=='__main__': sys.exit(1 if main(*sys.argv[1:3]) else 0)
