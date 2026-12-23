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
def compress(d):
    """same chunk format; greedy with one-byte lazy matching"""
    n=len(d); H={}; chunks=[]; i=0
    def add(j):
        if j+3<=n: H.setdefault(d[j:j+3],[]).append(j)
    def find(j):
        best=(0,0)
        for q in reversed(H.get(d[j:j+3],())[-400:]):
            if j-q>0xfee-18: break
            k=3
            while k<18 and j+k<n and d[q+k]==d[j+k]: k+=1
            if k>best[0]:
                best=(k,q)
                if k==18: break
        return best
    while i<n:
        out=bytearray(); start=i; bit=8; fp=0
        while i<n:
            L,q=find(i)
            if L and L<18 and i+1<n:
                add(i); L2,_=find(i+1); H[d[i:i+3]].pop()
                if L2>L: L=0
            need=(1 if bit==8 else 0)+(2 if L else 1)
            if len(out)+need>1016: break
            if bit==8: fp=len(out); out.append(0); bit=0
            if L:
                r=(q+0xfee)&0xfff; out+=bytes([r&255,(r>>8)<<4|L-3])
                for k in range(L): add(i+k)
                i+=L
            else: out[fp]|=1<<bit; out.append(d[i]); add(i); i+=1
            bit+=1
        chunks.append((bytes(out),i-start))
    r=bytearray()
    for k,(o,u) in enumerate(chunks):
        c=struct.pack('<IHH',len(chunks)-k,len(o)+8,u)+o; r+=c if k==len(chunks)-1 else c.ljust(1024,b'\0')
    return bytes(r)
