"""BPS patches for whole CD images (tools/bps.py is far too slow for 250 MB).

  python3 tools/rt4/bpsbig.py make SOURCE.bin TARGET.bin OUT.bps
  python3 tools/rt4/bpsbig.py apply SOURCE.bin PATCH.bps OUT.bin

Unchanged data is SourceRead. Inside a changed sector, data that exists anywhere in the program part of
the source (the relocated EXE above all) is SourceCopy, runs of one byte are TargetCopy, and only the rest
is stored, so the patch carries the new data and not the original game's.
"""
import sys,zlib,struct
SEC=2352
def num(n):
    o=bytearray()
    while 1:
        x=n&127; n>>=7
        if not n: o.append(x|128); return bytes(o)
        o.append(x); n-=1
def rnum(p,i):
    d=0; s=1
    while 1:
        x=p[i]; i+=1; d+=(x&127)*s
        if x&128: return d,i
        s<<=7; d+=s
def same(a,i,b,j,n):
    """length of the common run of a[i:] and b[j:], at most n"""
    k=0; step=4096
    while k<n:
        m=min(step,n-k)
        if a[i+k:i+k+m]==b[j+k:j+k+m]: k+=m; step=min(step*2,1<<20); continue
        if m<=16:
            while a[i+k]==b[j+k]: k+=1
            return k
        step=m//2
    return n
K=16
def make(src,tgt,window=range(16,2000)):
    idx={}
    for l in window:                                  # program sectors of the source, 4-byte steps in user data
        o=l*SEC+24
        if o+2048>len(src): break
        for p in range(o,o+2048-K+1,4):
            k=src[p:p+K]
            if k.count(k[0])!=K: idx.setdefault(k,p)
    out=bytearray(b'BPS1')+num(len(src))+num(len(tgt))+num(0); lit=bytearray(); stat=[0,0,0,0]; srel=trel=0
    def flush():
        if lit: out.extend(num((len(lit)-1)<<2|1)); out.extend(lit); stat[1]+=len(lit); lit.clear()
    i=0; n=len(tgt)
    while i<n:
        r=same(src,i,tgt,i,min(n,len(src))-i) if i<len(src) else 0
        if r>=8 or i+r==n: flush(); out.extend(num((r-1)<<2)); stat[0]+=r; i+=r; continue
        b=tgt[i]; e=i+1; lim=min(n,i+4096)
        while e<lim and tgt[e]==b: e+=1
        if e-i>=12:
            lit.append(b); flush(); L=e-i-1; d=i-trel; out.extend(num((L-1)<<2|3)); out.extend(num(abs(d)<<1|(d<0))); trel=i+L; stat[3]+=L; i=e; continue
        p=idx.get(tgt[i:i+K])
        if p is not None:
            L=same(src,p,tgt,i,min(n-i,len(src)-p)); flush(); d=p-srel
            out.extend(num((L-1)<<2|2)); out.extend(num(abs(d)<<1|(d<0))); srel=p+L; stat[2]+=L; i+=L; continue
        lit.append(b); i+=1
    flush()
    for c in(zlib.crc32(src),zlib.crc32(tgt)): out.extend(struct.pack('<I',c))
    out.extend(struct.pack('<I',zlib.crc32(out))); return bytes(out),stat
def apply(src,p):
    if p[:4]!=b'BPS1' or zlib.crc32(p[:-4])!=struct.unpack('<I',p[-4:])[0]: raise SystemExit('damaged patch')
    if zlib.crc32(src)!=struct.unpack('<I',p[-12:-8])[0]: raise SystemExit('this patch is for another source image')
    ss,i=rnum(p,4); ts,i=rnum(p,i); m,i=rnum(p,i); i+=m; out=bytearray(); sr=tr=0
    while i<len(p)-12:
        v,i=rnum(p,i); a=v&3; L=(v>>2)+1
        if a==0: o=len(out); out+=src[o:o+L]
        elif a==1: out+=p[i:i+L]; i+=L
        else:
            d,i=rnum(p,i); d=-(d>>1) if d&1 else d>>1
            if a==2: sr+=d; out+=src[sr:sr+L]; sr+=L
            else:
                tr+=d
                while L: q=out[tr:tr+L]; out+=q; tr+=len(q); L-=len(q)
    if len(out)!=ts or zlib.crc32(out)!=struct.unpack('<I',p[-8:-4])[0]: raise SystemExit('output does not match')
    return bytes(out)
if __name__=='__main__':
    if len(sys.argv)!=5 or sys.argv[1] not in('make','apply'): raise SystemExit(__doc__)
    a=open(sys.argv[2],'rb').read(); b=open(sys.argv[3],'rb').read()
    if sys.argv[1]=='make':
        r,s=make(a,b); assert apply(a,r)==b; print('%d bytes: %d unchanged, %d stored, %d copied, %d runs'%(len(r),*s))
    else: r=apply(a,b)
    open(sys.argv[4],'wb').write(r)
