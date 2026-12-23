"""Pictures of disc 2 with Japanese lettering, redrawn in English.
 DATA.NPK 3   title logo キャラクターツクール, ten pieces that drop in one after the other -> CHARACTER MAKER
              (C H AR AC TE R / M A KE R; the same bounce animation, ANM_TTL.APK gets the new cut-outs)
 DATA.NPK 5   blurred title picture behind the main menu, with the same logo
 DATA.NPK 33  pose names of the copy screen, two columns of 112 dots (4 unused between them)
  DATA.NPK 34  background of the test screen (box behind the pose list a little wider)"""
import os,sys,struct,math
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import npk,font
TABLE=0x800a29b0          # {offset, packed size, size} of every DATA.NPK member, first at index 3
# ---- logo: letters are unions of boxes, circles and bars, 38 dots high
def box(x0,y0,x1,y1): return lambda x,y: _box(x-(x0+x1)/2,y-(y0+y1)/2,(x1-x0)/2,(y1-y0)/2)
def _box(x,y,w,h):
    a,b=abs(x)-w,abs(y)-h
    return math.hypot(a,b) if a>0 and b>0 else max(a,b)
def disc(cx,cy,r): return lambda x,y: math.hypot(x-cx,y-cy)-r
def bar(x0,y0,x1,y1,t):
    L=math.hypot(x1-x0,y1-y0); c,s=(x1-x0)/L,(y1-y0)/L; mx,my=(x0+x1)/2,(y0+y1)/2
    return lambda x,y: _box((x-mx)*c+(y-my)*s,(y-my)*c-(x-mx)*s,L/2,t/2)
def cut(f,w): g=box(0,0,w,38); return lambda x,y: max(f(x,y),g(x,y))
V=5.7
GL={'C':(16,[box(0,4.5,V,33.5),box(4.5,0,16,6.2),box(4.5,31.8,16,38),disc(4.5,4.5,4.5),disc(4.5,33.5,4.5)]),
'H':(16.4,[box(0,0,V,38),box(16.4-V,0,16.4,38),box(2,15.5,14,22)]),
'A':(16.6,[box(0,4.5,V,38),box(16.6-V,4.5,16.6,38),box(4.5,0,12.1,6.2),box(2,20,14,26),disc(4.5,4.5,4.5),disc(12.1,4.5,4.5)]),
'R':(16.6,[box(0,0,V,38),box(2,0,12.1,6),box(2,17,12.1,23),box(16.6-V,4.5,16.6,18.5),disc(12.1,4.5,4.5),disc(12.1,18.5,4.5),cut(bar(9.2,19,14.6,42,V+.6),18)]),
'T':(16.4,[box(0,0,16.4,6.5),box(8.2-V/2,0,8.2+V/2,38)]),
'E':(14.6,[box(0,0,V,38),box(2,0,14.6,6.5),box(2,15.7,13,22),box(2,31.5,14.6,38)]),
'M':(20,[box(0,0,V-.4,38),box(20-V+.4,0,20,38),cut(bar(1,-2,10,24,V),20),cut(bar(19,-2,10,24,V),20)]),
'K':(16.8,[box(0,0,V,38),cut(bar(3,24,16,-3,V+.4),17),cut(bar(6,14,15,42,V+.4),17.4)])}
GAP,SPACE,SHEAR=3.9,8,3.2
PIECES=['C','H','AR','AC','TE','R',' M','A','KE','R']; X0=9
def place():
    """[(piece, letters with x inside the logo)], logo x of dot 0 of the first letter = X0"""
    x=0; o=[]
    for p in PIECES:
        L=[]
        for c in p:
            if c==' ': x+=SPACE; continue
            L.append((c,x)); x+=GL[c][0]+GAP
        o.append(L)
    return o
def shade(L,X,Y):
    """distance to the lettering at logo dot (X,Y), Y=0 top of letters; sheared around the middle"""
    X=X+(Y-19)*SHEAR/38
    return min(f(X-x,Y) for c,x in L for f in GL[c][1])
RAMP=None
def rgb(v): return (v&31,v>>5&31,v>>10&31)
def color(d,Y,ramp):
    """colour of a dot at distance d: gradient, then a blue rim that darkens outwards; None = clear"""
    f=ramp[max(0,min(37,int(Y)))]
    rim=(0x49aa,0x4147,0x3106,0x28c4)
    if d>3.6: return None
    e=max(0,d); k=min(3,e); i=min(2,int(k)); a,b=rgb(rim[i]),rgb(rim[i+1]); t=k-i
    o=tuple(a[j]+(b[j]-a[j])*t for j in range(3))
    c=min(1,max(0,.5-d))
    return tuple(f[j]*c+o[j]*(1-c) for j in range(3))
def nearest(pal,use):
    memo={}
    def g(c):
        k=tuple(round(v*2) for v in c)
        if k not in memo: memo[k]=min(use,key=lambda i:sum((a-b)**2*w for a,b,w in zip(rgb(pal[i]),c,(3,5,2))))
        return memo[k]
    return g
W=232
def logo(d):
    """-> new texture, cut-outs [(x on screen, u, v, width)] for the ten pieces"""
    d=bytearray(d); pal=struct.unpack_from('<256H',d,20); at=lambda x,y: 8+524+12+y*W+x
    col=[rgb(pal[d[at(18,y)]]) for y in range(3,38)]; ramp=[col[min(34,y*35//38)] for y in range(38)]
    used={d[at(x,y)] for y in range(96) for x in range(W)}-{255}; near=nearest(pal,sorted(used))
    tm=[bytes(d[at(120,y):at(152,y)]) for y in range(48,64)]
    for y in range(96): d[at(0,y):at(0,y)+W]=b'\xff'*W
    for y in range(16): d[at(120,48+y):at(152,48+y)]=tm[y]
    cuts=[]; u,v=0,0; seen={}
    for L in place():
        x0=math.floor(L[0][1]-SHEAR/2-4); x1=math.ceil(L[-1][1]+GL[L[-1][0]][0]+SHEAR/2+4); w=x1-x0; key=''.join(c for c,x in L)
        if key=='R' and key in seen: cuts.append((X0+x0+seen[key][3],)+seen[key][:3]); continue
        if u+w>W or (v==0 and key=='M'): u,v=0,48
        assert v==0 or u+w<=120,(key,u,w)
        for y in range(48):
            for x in range(w):
                c=color(shade(L,x0+x+.5,y-4+.5),y-4,ramp)
                if c: d[at(u+x,v+y)]=near(c)
        seen[key]=(u,v,w,0); cuts.append((X0+x0,u,v,w)); u+=w
    return bytes(d),cuts
def anim(a,cuts):
    """ANM_TTL.APK animations 0-9: three frames each (plain, squeezed, more squeezed) -> new cut-outs"""
    a=bytearray(a)
    for i,(x,u,v,w) in enumerate(cuts):
        o,l=struct.unpack_from('<II',a,i*8); assert l==0xf0; dx=struct.unpack_from('<h',a,o+0x5c)[0]       # the last piece has a path shifted by 16
        for k in range(3):
            r=o+0x60+0x30*k; assert a[r:r+4]==b'\1\0\0\0'; w+=w&1
            struct.pack_into('<hh',a,r+4,x-dx,(0x14,0x16,0x19)[k]); struct.pack_into('<HH',a,r+0x14,w,48)
            a[r+0x1a]=u; a[r+0x1b]=v; struct.pack_into('<HH',a,r+0x24,w//2,24)
    return bytes(a)
# the pieces of the Japanese logo: x, y on screen, u, v, w, h
OLD=[(10,20,0,0,40,48),(44,28,40,8,40,40),(70,20,80,0,40,48),(100,20,120,0,40,48),(132,20,160,0,40,48),(163,37,200,0,32,16),(189,20,0,48,40,48),(221,20,40,48,40,48),(252,37,200,0,32,16),(271,20,80,48,40,48)]
def tim8(d): return struct.unpack_from('<256H',d,20),8+524+12
def blurred(d,title,old,new,cuts):
    """the menu background is the title picture with the logo, blurred (Gaussian, 3 dots): put in the difference"""
    d=bytearray(d); pal,o=tim8(d); tp,to=tim8(title); lp,lo=tim8(old); R=90
    diff={}
    def paint(tex,pieces,sign):
        img={}
        for x,y,u,v,w,h in pieces:
            for j in range(h):
                for i in range(w):
                    if 0<=x+i<320 and u+i<W:
                        c=tex[lo+(v+j)*W+u+i]
                        if c!=255: img[x+i,y+j]=c
        for (x,y),c in img.items():
            a=rgb(lp[c]); b=rgb(tp[title[to+y*320+x]]); e=diff.setdefault((x,y),[0,0,0])
            for k in range(3): e[k]+=sign*(a[k]-b[k])
    paint(old,OLD,-1); paint(new,[(x,20,u,v,w,48) for x,u,v,w in cuts],1)
    g=[math.exp(-i*i/18) for i in range(-9,10)]; t=sum(g); g=[v/t for v in g]
    use=sorted(set(d[o:o+320*240])); near=nearest(pal,use)
    H1=[[(0,0,0)]*320 for _ in range(R)]
    for y in range(R):
        row=[diff.get((x,y),(0,0,0)) for x in range(-9,329)]
        if any(any(c) for c in row):
            for x in range(320): H1[y][x]=tuple(sum(g[i]*row[x+i][k] for i in range(19)) for k in range(3))
    for y in range(R):
        ys=[(g[i],H1[y+i-9]) for i in range(19) if 0<=y+i-9<R]
        for x in range(320):
            e=[sum(q*r[x][k] for q,r in ys) for k in range(3)]
            if max(map(abs,e))>.35:
                c=rgb(pal[d[o+y*320+x]]); d[o+y*320+x]=near(tuple(min(31,max(0,c[k]+e[k])) for k in range(3)))
    return bytes(d)
ARMS=('Fist','Sword','Claw','Bow','Spear','Light Firearms','Heavy Firearms')
LEFT=['%s Arm Attack/%s'%(s,a) for a in ARMS for s in('Right','Left')]
RIGHT=['Victory','Death','Damage','Normal Defense','Magic Use','Breathing','Attack Standby','Magic Chanting','Walk/Up','Walk/Down','Walk/Right','Walk/Left']
def poses(d):
    d=bytearray(d); o=8+12+32+12; f1,f2=font.build(),font.build2()
    P=[[2]*W for _ in range(224)]
    for col,L in((0,LEFT),(116,RIGHT)):
        for r,t in enumerate(L):
            cells,adv=f1; w=sum(adv[ord(c)-32] for c in t)-1
            if w>110:
                cells,adv=f2; adv=list(adv); w=sum(adv[ord(c)-32] for c in t)-1
                if w>110: adv[0]=2; adv[ord('/')-32]=3; w=sum(adv[ord(c)-32] for c in t)-1      # tighter gaps, 2-dot slash
            assert w<=110 and all(adv[ord(c)-32] for c in t),(t,w); x=col+max(1,56-w//2)
            for c in t:
                k=ord(c)-32
                for y in range(11):
                    b=cells[k*22+y*2]<<8|cells[k*22+y*2+1]
                    if adv[k]==3 and c=='/': b=0 if not b else 1<<(14 if y<5 else 15)
                    for i in range(16):
                        if b>>(15-i)&1: P[r*16+3+y][x+i]=0
                x+=adv[k]
    for y in range(224):
        for x in range(W):
            if P[y][x]==2 and any(0<=y+j<224 and 0<=x+i<W and P[y+j][x+i]==0 for j in(-1,0,1) for i in(-1,0,1)): P[y][x]=1
    for y in range(224):
        for x in range(0,W,2): d[o+y*116+x//2]=P[y][x]|P[y][x+1]<<4
    return bytes(d)
def testbox(d):
    """background of the test screen: the black box behind the pose list gets 3 more columns"""
    d=bytearray(d); o=8+524+12; n=0
    for y in range(240):
        if d[o+y*320+129]==255 and d[o+y*320+22]==255 and 20<y<220: d[o+y*320+130:o+y*320+133]=b'\xff'*3; n+=1
    assert n>180,n; return bytes(d)
def apply(d,m,F):
    """replace members in place; a member keeps its first sector, the table gets the new packed size"""
    lba,size=F['/DATA.NPK;1']; ent=lambda i: [m.u32(TABLE+i*12+k) for k in(0,4,8)]; N=[ent(i+3) for i in range(43)]
    get=lambda i: npk.decompress(d.read(lba+N[i][0]//2048,N[i][1]+1024))[0]
    old=get(3); new,cuts=logo(old); R={3:new,5:blurred(get(5),get(2),old,new,cuts),33:poses(get(33)),34:testbox(get(34))}
    end=lambda i: min([e[0] for e in N if e[0]>N[i][0]]+[size]); raw=lambda i: d.read(lba+N[i][0]//2048,N[i][1])
    for grp in((3,4,5),(33,),(34,)):                    # 5 grows a little, so 4 and 5 start a sector earlier
        pack=[npk.compress(R[i]) if i in R else raw(i) for i in grp]; p=N[grp[0]][0]
        for i,c in zip(grp,pack):
            assert len(c)<=end(i)-N[i][0] or len(grp)>1; assert npk.decompress(c+bytes(1024))[0]==(R[i] if i in R else get(i)) and p+len(c)<=end(grp[-1])
        for i,c in zip(grp,pack):
            print('NPK %d: %d -> %d bytes'%(i,N[i][1],len(c))); d.write(lba+p//2048,c+bytes(-len(c)%2048))
            m.put(TABLE+(i+3)*12,struct.pack('<II',p,len(c))); p+=len(c)+2047&~2047
        assert p<=end(grp[-1])
    l,s=F['/ANM_TTL.APK;1']; d.write(l,anim(d.read(l,s),cuts))
