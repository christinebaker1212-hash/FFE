"""Render tiles of a ROM to a PNG sheet:  gfx.py ROM OFFSET(hex) COUNT BPP OUT.png [COLUMNS] [FIRSTCODE]"""
import sys
from PIL import Image,ImageDraw
def tile(d,o,bpp):
    r=[]
    for y in range(8):
        a,b=(d[o+y],d[o+y]) if bpp==1 else (d[o+2*y],d[o+2*y+1])
        r.append([(a>>7-x&1)|(b>>7-x&1)<<1 for x in range(8)])
    return r
def sheet(d,o,n,bpp,cols=16,first=0,z=3):
    rows=(n+cols-1)//cols; im=Image.new('L',(cols*9*z+30,rows*9*z),200); dr=ImageDraw.Draw(im)
    for i in range(n):
        t=tile(d,o+i*8*bpp,bpp); X=30+(i%cols)*9*z; Y=(i//cols)*9*z
        for y in range(8):
            for x in range(8): im.paste((255,170,85,0)[t[y][x]],(X+x*z,Y+y*z,X+x*z+z,Y+y*z+z))
    for r in range(rows): dr.text((2,r*9*z+4),'%02x'%(first+r*cols),fill=0)
    return im
if __name__=='__main__':
    a=sys.argv; d=open(a[1],'rb').read()
    sheet(d,int(a[2],16),int(a[3]),int(a[4]),int(a[6]) if len(a)>6 else 16,int(a[7],16) if len(a)>7 else 0).save(a[5])
