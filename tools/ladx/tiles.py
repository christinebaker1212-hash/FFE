"""Render 2bpp tiles from the ROM (or a RAM/VRAM dump) to a labelled PNG.
usage: tiles.py FILE BANK:ADDR COUNT OUT.png [per_row] [scale] [8x16]"""
import sys
from PIL import Image, ImageDraw
PAL=[(255,255,255),(170,170,170),(90,90,90),(0,0,0)]
def tile(d,o):
    im=Image.new('RGB',(8,8))
    for y in range(8):
        a,b=(d[o+2*y],d[o+2*y+1]) if o+2*y+1<len(d) else (0,0)
        for x in range(8): im.putpixel((x,y),PAL[(a>>(7-x)&1)|(b>>(7-x)&1)<<1])
    return im
def sheet(d,o,n,w=16,s=3,label=True):
    m=22 if label else 0; h=(n+w-1)//w
    im=Image.new('RGB',(m+w*(8*s+2),h*(8*s+2)+(12 if label else 0)),(200,220,255)); dr=ImageDraw.Draw(im)
    for i in range(n):
        x,y=i%w,i//w
        im.paste(tile(d,o+16*i).resize((8*s,8*s),0),(m+x*(8*s+2),(12 if label else 0)+y*(8*s+2)))
    if label:
        for y in range(h): dr.text((0,12+y*(8*s+2)),'%03X'%(y*w),fill=(255,0,0))
        for x in range(w): dr.text((m+x*(8*s+2)+4,0),'%X'%(x%16),fill=(255,0,0))
    return im
if __name__=='__main__':
    d=open(sys.argv[1],'rb').read(); b,a=(int(x,16) for x in sys.argv[2].split(':'))
    o=a if a<0x4000 else b*0x4000+a-0x4000
    sheet(d,o,int(sys.argv[3],0),int(sys.argv[5]) if len(sys.argv)>5 else 16,int(sys.argv[6]) if len(sys.argv)>6 else 3).save(sys.argv[4])
