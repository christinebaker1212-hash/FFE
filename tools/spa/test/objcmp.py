"""Both games held at a place of a level, then the same input: every object of the level list and the player compared.
    python3 tools/spa/test/objcmp.py LEVEL X Y "SCRIPT" [--pic OUT.png EVERY] [--rom ROM] [--tr TT@X] [--hd]
The two are stepped by the level clock; PATH lines: each object's path at its best time shift."""
import sys
import os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from orig import *
a=sys.argv; lv,X,Y=int(a[1]),int(a[2]),int(a[3]); keys=script(a[4])
pic=a[a.index('--pic')+1] if '--pic' in a else None; ev=int(a[a.index('--pic')+2]) if pic else 0
rom=a[a.index('--rom')+1] if '--rom' in a else ROOT+'/build/spa.gbc'
o=Orig(lv,120); p=Port(rom,lv,120); e=p.e; R=p.R
PX,PY=None,None
WAY=int(os.environ.get('OBJCMP_WAY','0'))     # the way to the place: 0 both axes at once, 1 Y first, 2 X first
def hold():
    global PX,PY
    if PX is None:
        q=o.mem(0x6708,0x50); PX,PY=val(q,0x12,2),val(q,0x16,2)
    if WAY!=1 or PY==Y: PX+=max(-12,min(12,X-PX))
    if WAY!=2 or PX==X: PY+=max(-12,min(12,Y-PY))
    hold1(PX,PY)
def hold1(X,Y):
    h='%02X%02X'%(X&255,X>>8); hy='%02X%02X'%(Y&255,Y>>8)
    def om(ad,hx): i=ad-0x4000; o.e.P(i>>12,0xD000+(i&0xFFF),hx)
    for off,v in ((0x11,'00'),(0x12,h),(0x15,'00'),(0x16,hy),(0x18,'000000000000'),(0x3A,hy),(0x3E,'7800')):
        om(0x6708+off,v); e.P(0,0xC400+off,v)
    if o.mem(0x67AE)[0] or e.r(R['death'],1)[0]:     # killed on the way (DeathMode): again by another way
        if WAY==2: sys.exit('killed on every way')
        os.environ['OBJCMP_WAY']=str(WAY+1); os.execv(sys.executable,[sys.executable]+sys.argv)
OB=[(0x12,2),(0x16,2),(0x14,1),(0x1A,2),(0x1C,2)]+[(i,1) for i in (0x10,0x3E,0x3F,0x40,0x41,0x42,0x43,0x44,0x45,0x46,0x47,0x48,0x49,0x4A)]
def oobj():
    d={}; ad=int.from_bytes(o.mem(0x4020,2),'little'); seen=set()
    while ad not in seen and 0x4026<=ad<0x7000 and len(seen)<80:
        seen.add(ad); ob=o.mem(ad,0x50); l=int.from_bytes(ob[0x2A:0x2D],'little')
        if l>=0x200000 and l not in d: d[l]=ob
        ad=int.from_bytes(ob[6:8],'little')
    return d
def pobj():
    d={}; b=e.R(4,0xD100,28*0x80)
    for i in range(28):
        t=b[i*0x80:i*0x80+0x80]
        if t[0]|t[1]:
            l=int.from_bytes(t[0x2A:0x2D],'little')
            if l>=0x200000 and l not in d: d[l]=t
    return d
def ostep(k):
    # one LevelTime step of the original (it drops steps when loaded), then the port to the same time
    t=o.time()
    for _ in range(12):
        A=o.step(k)
        if o.time()!=t: return A
    return A
def pstep(k):
    # frame by frame, the keys held, until the port's level time is the original's
    for _ in range(40):
        if p.time()>=o.time(): break
        e.f(1,k or '-')
    p.t=e.r(R['fc_tick'],1)[0]; p.k=e.r(R['pre_f'],1)[0]
    return e.r(0xC400,0x50)
for i in range(60):
    if o.time()<p.time(): o.step('')
    elif o.time()>p.time(): p.step('')
    else: break
g=o.mem(GTIMER,2); e.P(0,R['g_timer'],g.hex())
if lv in (9,10,11): e.P(0,R['ctr_a'],o.mem(0x6930,4).hex())      # (the zone's two counters)
hold(); cam=None; same=0
for i in range(600):
    ostep(''); pstep('')
    if '--hd' in a:
        q,r=o.mem(0x6708,0x50),e.r(0xC400,0x50)
        st=(q[0x0B]&2,r[0x0B]&2,q[0x49],r[0x49],q[0:4].hex(),r[0:4].hex(),e.r(R['death'],1)[0])
        if st!=globals().get('ST'): print('HD',i,PX,PY,'orig',val(q,18,2),val(q,22,2),'port',val(r,18,2),val(r,22,2),*st)
        ST=st
    hold()
    c=o.mem(CAMERA,4); same=same+1 if c==cam and PX==X and PY==Y else 0; cam=c
    if same>12: break
for i in range(400):
    a1,b1=o.time(),p.time()+e.r(R['pre_f'],1)[0]*0
    if a1==b1: break
    if a1<b1: o.step('')
    else: p.step('')
    hold()
print('times',o.time(),p.time())
print('settled',i,'cam',val(cam,0,2),val(cam,2,2),'port',val(e.r(R['scam_x'],2),0,2),val(e.r(R['scam_y'],2),0,2))
import os; PID=os.getpid(); TO=[]; TP=[]; om0=lambda v:(o.e.P(0x2,0xD000+0x708+0x3E,v),e.P(0,0xC400+0x3E,v)); om0('0100'); o.e.P(0x2,0xD000+0x7A8,'32'); e.P(0,R['rings'],'32'); PA=[]; PB=[]; nb=0; n=0; last={}; frames=[]
for k in keys:
    A=ostep(k); B=pstep(k); n+=1; d=[]; PA.append(bytes(A[:20])+bytes([A[20]&0xC0])+bytes(A[21:])); PB.append(bytes(B[:20])+bytes([B[20]&0xC0])+bytes(B[21:]))
    for f,of,c in FIELDS:
        va,vb=(int.from_bytes(x[of:of+c],'little')&MASK.get(f,-1) for x in (A,B))
        if va!=vb: d.append('%s %X/%X'%(f,va,vb))
    if d and nb<30: nb+=1; print(n,'PLAYER',' '.join(d))
    x,y=oobj(),pobj(); TO.append(x); TP.append(y)
    for l in sorted(set(x)|set(y)):
        if l not in x or l not in y: s='only '+('orig' if l in x else 'port')
        else:
            s=' '.join('%02X %s/%s'%(of,x[l][of:of+c][::-1].hex(),y[l][of:of+c][::-1].hex()) for of,c in OB if x[l][of:of+c]!=y[l][of:of+c] and not(of>=0x3E and y[l][of]==0) and not(of in(0x10,0x1A,0x1C) and y[l][of:of+c]==bytes(c)))
        if s!=last.get(l,''):
            v=x.get(l) or y.get(l); t=e.r  # type from the entry
            b=ROMB[l-0x200000] if 'ROMB' in globals() else open(NGC,'rb').read()[l-0x200000]
            if len(frames)<10**6 and nb<200: print(n,'OBJ %02X @%d,%d'%(b,val(v,0x12,2),val(v,0x16,2)),s or 'ok')
        last[l]=s
    if pic and n%ev==0:
        S=''+ROOT+'/build/'
        o.e.shot(S+'q1%d.png'%PID); e.shot(S+'q2%d.png'%PID)
        from PIL import Image
        frames.append([Image.open(S+'q%d%d.png'%(j,PID)).convert('RGB') for j in (1,2)])
ROMB=open(NGC,'rb').read()
print('---- paths: type @start, best shift, steps compared, steps differing, first difference')
F=[(0x12,2),(0x16,2),(0x14,1),(0x1A,2),(0x1C,2)]
TR=a[a.index('--tr')+1] if '--tr' in a else None   # --tr TT@X: that object's records side by side
for l in sorted(set().union(*TO,*TP)):
    if TR and '%02X@%d'%(ROMB[l-0x200000],int.from_bytes(ROMB[l-0x200000+2:l-0x200000+4],'little'))==TR:
        for i in range(len(TO)):
            print('T',i+1,*['%d,%d %02X v %s,%s | %s %s'%(val(q,18,2),val(q,22,2),q[0x14],val(q,26,2),val(q,28,2),q[0:4].hex(),q[0x3E:0x4B].hex()) if q else '-' for q in (TO[i].get(l),TP[i].get(l))],sep='   ')
    a1=[t.get(l) for t in TO]; b1=[t.get(l) for t in TP]; best=None
    for sh in sorted(range(-100,101),key=abs):
        pr=[(i,a1[i],b1[i+sh]) for i in range(len(a1)) if 0<=i+sh<len(b1) and a1[i] and b1[i+sh]]
        if len(pr)<min(30,len(a1)//2): continue
        bad=[]
        for i,u,v in pr:
            g=[]
            for j in (0,-1,1,-2,2):
                if not(0<=i+sh+j<len(b1) and b1[i+sh+j]): continue
                v=b1[i+sh+j]
                d=[(of,u[of:of+c][::-1].hex(),v[of:of+c][::-1].hex()) for of,c in F if u[of:of+c]!=v[of:of+c] and not(of in(0x1A,0x1C) and v[of:of+c]==bytes(c))]
                g.append(d)
                if not d: break
            if d: bad.append((i+1,g[0]))
        k=len(bad)/len(pr)
        if best is None or k<best[0]-1e-9: best=(k,sh,len(pr),len(bad),bad[:1])
    b=ROMB[l-0x200000]; ex=int.from_bytes(ROMB[l-0x200000+2:l-0x200000+4],'little'),int.from_bytes(ROMB[l-0x200000+4:l-0x200000+6],'little')
    print('PATH %02X.%d @%d,%d'%(b,ROMB[l-0x200000+1],*ex),('n/a orig %d port %d'%(sum(map(bool,a1)),sum(map(bool,b1)))) if best is None else 'shift %d, %d steps, %d differ %s'%best[1:])
def ppath():                                    # the player's path at its best shift
    f=[(0x12,2),(0x16,2),(0x1A,2),(0x1C,2),(0x14,1),(0x49,1)]; best=None
    for sh in sorted(range(-6,7),key=abs):
        bad=[]; m=0
        for i,u in enumerate(PA):
            if not 0<=i+sh<len(PB): continue
            m+=1
            if not any(0<=i+sh+j<len(PB) and all(u[x:x+c]==PB[i+sh+j][x:x+c] for x,c in f) for j in (0,-1,1,-2,2)):
                v=PB[i+sh]; bad.append((i+1,' '.join('%02X %s/%s'%(x,u[x:x+c][::-1].hex(),v[x:x+c][::-1].hex()) for x,c in f if u[x:x+c]!=v[x:x+c])))
        if best is None or len(bad)<best[2]: best=(sh,m,len(bad),bad[:2])
    print('PLAYERPATH shift %d, %d steps, %d differ %s'%best)
ppath()
print('end times',o.time(),p.time(),'steps',n,'viol',e.v(),'lag',e.r(R['lag_n'],1)[0]-p.lag0)
if pic:
    from PIL import Image
    W=min(len(frames),6); H=(len(frames)+5)//6
    im=Image.new('RGB',(W*325,H*600),'grey')
    for i,(q,r) in enumerate(frames): im.paste(q,((i%6)*325,(i//6)*600)); im.paste(r,((i%6)*325,(i//6)*600+305))
    im.save(pic)
o.e.q(); e.q()
