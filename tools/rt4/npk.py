"""Disc 2 DATA.NPK / *.LPK: 1024-byte chunks: u32 chunks left (counts down to 1), u16 chunk size
including this header (0xffff = stored), u16 unpacked size, LZSS data (4 KB window, 3-18 byte matches,
window kept across chunks).  Members of DATA.NPK start on sector boundaries."""
import struct
def decompress(d,p=0):
    out=bytearray()
    while 1:
        left,s,n=struct.unpack_from('<IHH',d,p)
        if s==0xffff: out+=d[p+8:p+8+n]
        else:
            i=p+8; end=p+s; f=0
            while i<end:
                if not f&0x100: f=d[i]|0xff00; i+=1; 
                if i>=end: break
                if f&1: out.append(d[i]); i+=1
                else:
                    a,b=d[i],d[i+1]; i+=2; q=len(out)+0xfee; r=(q&~0xfff)+(a|(b&0xf0)<<4)
                    if r>=q: r-=0x1000
                    r-=0xfee
                    for k in range(3+(b&15)): out.append(out[r+k] if r+k>=0 else 0)
                f>>=1
        p+=1024
        if left<=1: return bytes(out),p
