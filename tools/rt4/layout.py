"""Menu windows of disc 1 (static data in the executable and overlays): finds every window, its items, and the
room each text has in pixels. layout.windows(M, texts) ; run as script for a dump."""
import struct
def s32(v): return v-(1<<32) if v>>31 else v
class View:
    """word access across the executable and one overlay"""
    def __init__(s,*mods): s.m=mods
    def mod(s,a):
        for m in s.m:
            if m.has(a): return m
    def w(s,a):
        m=s.mod(a)
        if m is None or a&3 or not m.has(a+3): return None
        return m.u32(a)
    def b(s,a): return s.mod(a).d[s.mod(a).o(a)]
    def text(s,a):
        m=s.mod(a)
        if m is None: return None
        o=m.o(a); e=m.d.find(b'\0',o); 
        return bytes(m.d[o:e]) if 0<=e-o<600 else None
def isitem(v,a):
    f=v.w(a)
    if f is None or f&0x1f>0x13: return False          # bits 5-20 flags, 21-31 number of the help text
    if not f>>5&1: return bool(f>>5&0xffff or f&0x1f==0x10 or f<0x20)
    t=v.w(a+4); return t==0 or t is not None and v.mod(t) is not None
def getlist(v,a):
    out=[]
    while len(out)<400:
        p=v.w(a)
        if p is None: return None
        if p==0: return out
        if not isitem(v,p): return None
        out.append(p); a+=4
    return None
class Win: pass
def window(v,a):
    w=[v.w(a+i*4) for i in range(15)]
    if None in w or not w[0]: return None
    it=getlist(v,w[0]); hd=getlist(v,w[1]) if w[1] else []
    if not it or hd is None: return None
    q=Win(); q.a=a; q.items=it; q.head=hd; q.x=struct.unpack('<h',struct.pack('<H',w[2]&0xffff))[0]; q.y=struct.unpack('<h',struct.pack('<H',w[2]>>16))[0]
    q.al=w[3]&255; q.pad=w[3]>>8&255; q.pady=w[3]>>16&255; q.gap=w[3]>>24
    g=w[4]; q.w=g&31; q.h=g>>5&31; q.ix=g>>10&31; q.iy=g>>15&31; q.cols=g>>20&31; q.rows=g>>25&31
    g=w[5]; q.cw=g&31; q.rh=g>>5&31; q.curw=w[6]>>6&31; q.curh=w[6]>>11&31; q.scroll=w[8]>>19&1
    if not(0<q.w<=26 and q.cols and q.rows and q.pad<30 and q.gap<20 and q.h): return None
    if not(-1<=q.x<320 and -1<=q.y<240): return None
    return q
def item_texts(v,p):
    """[(slot, address of the text pointer word, string pointer or None, indirect flag, x offset px, max codes)]"""
    f=v.w(p); out=[]
    for bit,o in((1,4),(8,16)):
        if f>>5&bit:
            t,g=v.w(p+o),v.w(p+o+4)
            if t is None or g is None: continue
            ind=g>>16&3; x=s32(g)>>28
            out.append((1 if bit==1 else 2,p+o,t,ind,x*12,g>>19&0xff))
    return out
def find(v,m):
    """all windows whose structure lies in module m"""
    out=[]; n=(len(m.d)-m.off)//4
    for i in range(n-15):
        q=window(v,m.base+i*4)
        if q: out.append(q)
    return out
def follow(v,p,f):
    """does something come after the item's text in the next column? (a number inside a gap of the text does not count)"""
    r=f&(8|0x10|0x40|0x100)
    if r==0x40 and f&1:
        b=v.text(v.w(p+4)) if v.mod(v.w(p+4)) else None
        try:
            if b and '\u3000' in b.decode('cp932').lstrip('\u3000'): return 0
        except UnicodeDecodeError: pass
    return r
def square(v,p): return 12 if v.w(p)&0x8001f==0x11 else 0      # the game puts a square before these headings
def cells(v,q):
    """yield (item, slot, ptr word, target, indirect, x, room px) with room = px before something else begins"""
    right=q.w*12+q.pad+2                       # inner width + padding
    for p in q.head:
        sq=square(v,p)
        for s,pw,t,ind,x,mx in item_texts(v,p): yield p,s,pw,t,ind,q.pad+x+(sq if s==1 else 0),q.w*12-(sq if s==1 else -2)-x,mx
    c=r=0
    for k,p in enumerate(q.items):
        f=v.w(p)>>5; col=k//q.rows%q.cols if len(q.items)>q.rows and q.cols>1 else (k//q.rows if q.cols>1 else 0)
        x0=q.ix*12+col*q.cw*12; e1=q.w*12+2-x0 if col==q.cols-1 or q.cols==1 else q.cw*12-2
        lead=square(v,p)+(12 if f&4 else 0)+(12 if f&2 else 0)+(12 if f&0x20 else 0)
        two=follow(v,p,f)
        for s,pw,t,ind,x,mx in item_texts(v,p):
            if s==1: yield p,s,pw,t,ind,x0+lead+x,(q.cw*12-3+(min(0,s32(v.w(p+20))>>28)*12 if f&8 and v.w(p+20) else 0) if two else e1)-lead-x,mx
            else: yield p,s,pw,t,ind,x0+q.cw*12+x,q.w*12+2-x0-q.cw*12-x if q.cols==1 or col==q.cols-1 else 99,mx

# hand-set windows: (module, address) -> changed fields
WIN={
 # keyboard grids
 ('3',0x80180c94):dict(only=18),('3',0x80180f90):dict(skip=1),
 # tab rows of the map editors: five entries in three columns of two
 ('5',0x801b6334):dict(cols=3,rows=2,h=3,cw=8,w=25),('5',0x801b69a8):dict(cols=2,rows=2,h=3,cw=9,w=25),('5',0x801b6e80):dict(cw=16,w=18),('5',0x801b661c):dict(cols=3,rows=2,h=3,cw=8,w=25),
 
 # battle background beside its label
 ('5',0x801b6c7c):dict(cw=12,w=25,x=4,ok=1,x2={0x801b6c00:-6}),
 # elements and weak elements side by side
 ('1',0x80199c38):dict(cw=6,w=13,ok=1),
 # permission list: the game swaps its heading for "Special Move Permission"
 ('1',0x8019a3fc):dict(cw=11,w=12,curw=11,ok=1),
 # event pages: clear of the picture preview on the left
 ('5',0x801b7fa0):dict(cw=9,w=20,x=64,ok=1),('5',0x801b7fdc):dict(cw=9,w=20,x=64,ok=1),('5',0x801b80e8):dict(cw=9,w=20,x=64,ok=1),('5',0x801b8230):dict(cw=7,w=20,x=64,ok=1),
 ('5',0x801b8624):dict(cw=6,w=14,ok=1),('5',0x801b6008):dict(cw=8,w=11,ok=1),('5',0x801ba80c):dict(cw=13,w=15,ok=1),
 # "set to" stands before ON / OFF
 ('5',0x801ba070):dict(cw=8,w=23,ok=1,x1={0x801ba000:3},x2={0x801ba000:-7}),
 # values that are filled in at run time
 ('6',0x801a7e3c):dict(cw=13,w=20,ok=1),('6',0x801a983c):dict(cw=9,w=13,ok=1),('6',0x801a6e24):dict(cw=7,w=15,ok=1,x1={0x801a6c40+0x24*i:4 for i in range(8)}),
 ('3',0x80181838):dict(cw=12,w=24,ok=1),('exe',0x800379bc):dict(cw=10,w=17,ok=1),
 # effect position: names on two lines
 ('6',0x801a3448):dict(cw=5,w=25,rh=2,h=7),
}
def setw(v,a,x):
    m=v.mod(a); m.put(a,struct.pack('<I',x))
def choices(v,t,starts):
    """strings of the table of settings that starts at pointer word t (the item shows one of them)"""
    out=[]
    for i in range(160):
        if i and t+i*4 in starts: break
        a=v.w(t+i*4); b=v.text(a) if a and v.mod(a) else None
        if not b or len(b)>40 or b[0]<0x20 or b'\n' in b: break
        try: x=b.decode('cp932')
        except UnicodeDecodeError: break
        if i and x[0]=='\u25a0': break
        out.append(b)
    return out
def fit(v,m,measure,ja,log=None,cols=None):
    """widen the windows of module m so every text fits. measure(bytes)->px; ja(addr of pointer word)->original text or None"""
    if cols is None: cols={}
    W=find(v,m); starts={t for q in W for p in q.items+q.head for _,_,t,ind,_,_ in item_texts(v,p) if ind}
    for q in W:
        O=WIN.get((m.name,q.a),{})
        if O.get('skip'): continue
        if 'only' in O: setw(v,q.a+16,v.w(q.a+16)&~31|O['only']); continue
        q0=(q.w,q.cw,q.x); d1=0; T=[]
        over=lambda: [(k,p,s,w-room) for k,p,s,w,room in ((k,p,s,width(v,t,ind),room) for k,(p,s,pw,t,ind,x,room,mx) in enumerate(cells(v,q))) if w and w>room]
        def width(v,t,ind):
            if ind and v.mod(t) and v.w(t) and v.w(t)>>24==0x80: return max([measure(b) for b in choices(v,t,starts)] or [0])
            a=(v.w(t) if v.mod(t) else None) if ind else t
            b=v.text(a) if a else None
            return measure(b) if b else 0
        last=lambda p: q.cols==1 or (q.items.index(p)//q.rows%q.cols if len(q.items)>q.rows else 0)==q.cols-1
        lim=(316-2*q.pad)//12
        if 'rh' in O: q.rh=O['rh']; q.curh=O['rh']; q.h=O['h']
        if 'cols' in O: q.cols,q.rows,q.h=O['cols'],O['rows'],O['h']
        for a,n in O.get('x1',{}).items(): setw(v,a+8,v.w(a+8)&0xfffffff|(n&15)<<28)
        for a,n in O.get('x2',{}).items(): setw(v,a+20,v.w(a+20)&0xfffffff|(n&15)<<28)
        if 'cw' in O: d1=O['cw']-q.cw; q.cw=O['cw']
        else:
            for k,p,s,n in over():               # texts followed by something else in their row
                if s==1 and p in q.items and (follow(v,p,v.w(p)>>5) or not last(p)): d1=max(d1,-(-n//12))
            q.cw+=d1
        if 'w' in O: q.w=O['w']
        else:
            q.w=max(q.w,min(lim,q.ix+q.cw+1)) if d1 and q.cols==1 and any(follow(v,p,v.w(p)>>5) for p in q.items) else q.w
            if d1 and q.cols==1: q.w=min(lim,q.w+(q0[0]-q0[1]-(q.w-q.cw) if q.w-q.cw<q0[0]-q0[1] else 0))
            while q.w<lim and over(): q.w+=1
        while q.cols>1 and q.w>q0[0] and 'cw' not in O and q.cw>4:      # close the gap between columns before growing wider
            k=(q.w,q.cw); q.cw-=1; q.w=q0[0]
            while q.w<k[0] and over(): q.w+=1
            if over() or q.w==k[0]: q.w,q.cw=k; break
        d1=q.cw-q0[1]
        bad=over()
        if bad and log and not O.get('ok'): log('window %x: %d px too narrow at %d cells, column %d: %s'%(q.a,max(x[3] for x in bad),q.w,q.cw,['%x'%x[1] for x in bad][:4]))
        if (q.w,q.cw)!=q0[:2] or O:
            g=v.w(q.a+16); setw(v,q.a+16,g&0xc0000000|q.w|q.h<<5|q.ix<<10|q.iy<<15|q.cols<<20|q.rows<<25)
            g=v.w(q.a+20); setw(v,q.a+20,g&~0x3ff|q.cw|q.rh<<5)
            g=v.w(q.a+24); c=O.get('curw',min(31,q.curw+(d1 if q.cols>1 else q.w-q0[0])) if q.curw else 0); setw(v,q.a+24,g&~(0x3ff<<6)|c<<6|q.curh<<11)
            if q.x>=0 and q.x+q.w*12+2*q.pad>316: q.x=max(2,316-q.w*12-2*q.pad)
            q.x=O.get('x',q.x); g=v.w(q.a+8); setw(v,q.a+8,g&~0xffff|q.x&0xffff)
            if log: log('window %x: x %d -> %d, width %d -> %d, column %d -> %d'%(q.a,q0[2],q.x,q0[0],q.w,q0[1],q.cw))
        for p in q.items: cols[p]=d1
    # texts that change while the window is open have a fixed share of the code pool (field * 2 codes since the engine
    # change); English help lines and event commands need up to 47 codes where the Japanese needed 12 to 24
    seen=set()
    for q in W:
        for p in q.items+q.head:
            for sl,pw,t,ind,x,mx in item_texts(v,p):
                if ind&1 and 12<=mx<25 and pw not in seen: seen.add(pw); setw(v,pw+4,v.w(pw+4)&~(0xff<<19)|25<<19)
    # numbers written into a gap of the text keep their place in the gap
    for i in range((len(m.d)-m.off)//4-9):
        p=m.base+i*4; t=v.w(p+4); j=ja(t)
        if j is None or not isitem(v,p) or gap(j) is None: continue
        f=v.w(p)>>5; b=v.text(t)
        if not f&0x40 or not f&1: continue
        o=0x1c if f&0x120==0x120 else 0x14; n=v.w(p+o)
        en=b.decode('cp932'); g0=gap(j); g1=en.find('\u3000')
        if g1<0:
            if log: log('no gap: item %x %s | %s'%(p,j,en))
            continue
        off=((n<<11)&0xffffffff)>>22; off-=1024*(off>>9)
        new=off+measure(en[:g1].encode('cp932'))-measure(j[:g0].encode('cp932'))-cols.get(p,0)*12
        assert -512<=new<512; setw(v,p+o,n&~(0x3ff<<11)|(new&0x3ff)<<11)
        if log: log('number of item %x "%s": offset %d -> %d%s'%(p,en,off,new,'' if p in cols else ' (no fixed window)'))
def gap(s):
    """index of a full-width space gap with text on both sides"""
    import re
    x=re.search('(?<=[^\u3000])\u3000+(?=[^\u3000])',s); return x.start() if x else None
