"""English lettering for the graphics that have words in them: a canvas of pixels (values 0-3) made of tiles."""
import os
H=os.path.dirname(os.path.abspath(__file__)); G=os.path.join(H,'../../translations/pokemon/gfx/')
def fontfile(name):
    F={}
    for l in open(G+name,encoding='utf-8'):
        t=l.split()
        if len(t)==9 and len(t[0])==1: F[t[0]]=[[c=='#' for c in r] for r in t[1:]]; assert len({len(r) for r in t[1:]})==1,l
    return F
NARROW=fontfile('narrow.txt')
NARROW[' ']=[[False]*2]*8; NARROW['_']=[[False]]*8          # _ = a thin space
def trimmed(font,code,sp=3):
    """the letters of the text font without the empty columns beside them: letter -> 8 rows"""
    out={' ':[[False]*sp]*8}
    for c,i in code.items():
        if not 0x80<=i<=0xff or c==' ': continue
        r=[[bool(font[8*(i-0x80)+y]>>7-x&1) for x in range(8)] for y in range(8)]; k=[x for x in range(8) if any(q[x] for q in r)]
        if k: out[c]=[q[k[0]:k[-1]+1] for q in r]
    return out
CAPS={}
for l in open(G+'caps.txt'): t=l.split(); CAPS[t[0]]=t[1:]; assert len(t)==13 and len({len(r) for r in t[1:]})==1,l
def caps(t):
    """large capitals, 12 rows, as rows of true/false"""
    return [[c=='#' for c in '.'.join('...' if x==' ' else CAPS[x][y] for x in t)] for y in range(12)]
def width(t,font=NARROW,gap=1): return sum(len(font[c][0])+gap for c in t)-gap
class Canvas:
    def __init__(s,w,h,v=0): s.w,s.h=w*8,h*8; s.p=[[v]*s.w for _ in range(s.h)]
    @classmethod
    def tiles(cls,data,cols,order=None):
        """2bpp tiles, `order`: numbers of the tiles row by row (None = empty)"""
        n=len(data)//16; order=list(range(n)) if order is None else order; s=cls(cols,(len(order)+cols-1)//cols)
        for i,k in enumerate(order):
            if k is None: continue
            for y in range(8):
                a,b=data[16*k+2*y],data[16*k+2*y+1]
                for x in range(8): s.p[i//cols*8+y][i%cols*8+x]=(a>>7-x&1)|(b>>7-x&1)<<1
        return s
    def box(s,x,y,w,h,v):
        for j in range(y,y+h):
            for i in range(x,x+w): s.p[j][i]=v
    def text(s,x,y,t,v,font=NARROW,gap=1,room=None,center=False,clip=False):
        w=width(t,font,gap); assert room is None or w<=room,(t,w,room)
        if center: x+=(room-w)//2
        for c in t:
            g=font[c]; assert clip or not any(any(r) for r in g[s.h-y:]),(t,c,'is too low')
            for j in range(min(8,s.h-y)):
                for i,k in enumerate(g[j]):
                    if k and x+i<s.w: s.p[y+j][x+i]=v
            x+=len(g[0])+gap
        return x
    def data(s,order=None):
        out=b''; cols=s.w//8
        for k in (range(cols*(s.h//8)) if order is None else order):
            for y in range(8):
                r=s.p[k//cols*8+y][k%cols*8:k%cols*8+8]; out+=bytes([sum((v&1)<<7-i for i,v in enumerate(r)),sum((v>>1)<<7-i for i,v in enumerate(r))])
        return out
def preview(cs,path,z=6):
    from PIL import Image
    im=Image.new('L',(max(c.w for c in cs)*z,sum(c.h*z+6 for c in cs)),200); y=0
    for c in cs:
        for j in range(c.h):
            for i in range(c.w): im.paste((255,170,85,0)[c.p[j][i]],[i*z,y+j*z,i*z+z,y+j*z+z])
        y+=c.h*z+6
    im.save(path)
