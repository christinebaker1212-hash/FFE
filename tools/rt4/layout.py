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
    return f is not None and (f&0x1f)<=0x13 and f>>24<=1 and (f>>5&0x7fff or f&0x1f==0x10 or f<0x20)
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
def cells(v,q):
    """yield (item, slot, ptr word, target, indirect, x, room px) with room = px before something else begins"""
    right=q.w*12+q.pad+2                       # inner width + padding
    for p in q.head:
        for s,pw,t,ind,x,mx in item_texts(v,p): yield p,s,pw,t,ind,q.pad+x,q.w*12+2-x,mx
    c=r=0
    for k,p in enumerate(q.items):
        f=v.w(p)>>5; col=k//q.rows%q.cols if len(q.items)>q.rows and q.cols>1 else (k//q.rows if q.cols>1 else 0)
        x0=q.ix*12+col*q.cw*12; e1=q.w*12+2-x0 if col==q.cols-1 or q.cols==1 else q.cw*12-2
        lead=(12 if f&4 else 0)+(12 if f&2 else 0)+(12 if f&0x20 else 0)
        two=f&(8|0x10|0x40|0x100)
        for s,pw,t,ind,x,mx in item_texts(v,p):
            if s==1: yield p,s,pw,t,ind,x0+lead+x,(q.cw*12-3 if two else e1)-lead-x,mx
            else: yield p,s,pw,t,ind,x0+q.cw*12+x,q.w*12+2-x0-q.cw*12-x if q.cols==1 or col==q.cols-1 else 99,mx
