"""Find the place that corresponds to a known piece of code in another version of the game.
The instructions of the reference version are matched with their 16-bit operands left open."""
import re,sys,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import gbdis as dis
def pattern(d,o,n,loose=False):
    p=b'';e=o+n
    while o<e:
        l,t=dis.one(d,o,0x100); b=d[o]
        if l==3: p+=re.escape(d[o:o+1])+b'..'
        elif l==2 and loose and b!=0xcb: p+=re.escape(d[o:o+1])+b'.'
        else: p+=re.escape(d[o:o+l])
        o+=l
    return p
def off(b,a): return a if a<0x4000 else b*0x4000+a-0x4000
def adr(o): return o if o<0x4000 else (o&0x3fff)|0x4000
def find(ref,d,b,a,n=24,loose=False,bank=None):
    """offsets in d matching the code at bank b, address a of ref"""
    p=pattern(ref,off(b,a),n,loose); r=[m.start() for m in re.finditer(b'(?s)(?='+p+b')',d)]
    if a<0x4000: r=[x for x in r if x<0x4000]
    if bank is not None: r=[x for x in r if x>>14==bank]
    return r
if __name__=='__main__':
    R=sys.argv[1]; ref=open(os.path.join(R,'aka.gb'),'rb').read()
    for a in sys.argv[2:]:
        p=a.split(':'); b=int(p[0],16);x=int(p[1],16);n=int(p[2],16) if len(p)>2 else 24
        print(a,*['%s=%s'%(g,','.join('%x:%04x'%(q>>14,adr(q)) for q in find(ref,open(os.path.join(R,g+'.gb'),'rb').read(),b,x,n))) for g in('aka','midori','ao','pikachu')])
