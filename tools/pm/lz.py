"""Compression of the graphics of Generation 2.  Commands: 3 bits kind, 5 bits length-1 (kind 7: long form, 3+10 bits), FF ends.
0 bytes, 1 one byte repeated, 2 two bytes repeated, 3 zeros, 4 copy, 5 copy with mirrored bits, 6 copy backwards."""
REV=[int('{:08b}'.format(i)[::-1],2) for i in range(256)]
def unpack(d,o,limit=0x3000):
    """-> data, end offset; raises ValueError for what is not compressed data"""
    out=bytearray()
    while True:
        c=d[o]; o+=1
        if c==0xff: return bytes(out),o
        k=c>>5; n=(c&31)+1
        if k==7: k=c>>2&7; n=((c&3)<<8|d[o])+1; o+=1
        if k==7: raise ValueError
        if k==0: out+=d[o:o+n]; o+=n
        elif k==1: out+=bytes([d[o]])*n; o+=1
        elif k==2: out+=(bytes(d[o:o+2])*n)[:n]; o+=2
        elif k==3: out+=bytes(n)
        else:
            if d[o]&0x80: p=len(out)-(d[o]&0x7f)-1; o+=1
            else: p=d[o]<<8|d[o+1]; o+=2
            if p<0 or p>=len(out): raise ValueError
            for i in range(n):
                q=p-i if k==6 else p+i
                if not 0<=q<len(out): raise ValueError
                out.append(REV[out[q]] if k==5 else out[q])
        if len(out)>limit: raise ValueError
def pack(b):
    """dynamic programming over the commands"""
    n=len(b); INF=1<<30; cost=[INF]*(n+1); step=[None]*(n+1); cost[n]=0; m=bytes(REV[x] for x in b)
    idx={}
    for i in range(n-1): idx.setdefault(b[i:i+2],[]).append(i)
    for i in range(n-1,-1,-1):
        def tryit(L,size,st):
            if L<=0: return
            c=size+(1 if L>32 else 0)+cost[i+L]
            if c<cost[i]: cost[i]=c; step[i]=(L,)+st
        for L in range(1,min(n-i,256)+1): tryit(L,1+L,(0,))
        L=1
        while i+L<n and b[i+L]==b[i] and L<1024: L+=1
        for l in {L,min(L,32)}: tryit(l,2,(1,))
        if b[i]==0:
            for l in {L,min(L,32)}: tryit(l,1,(3,))
        L=2
        while i+L<n and b[i+L]==b[i+L-2] and L<1024: L+=1
        if i+2<=n:
            for l in {min(L,n-i),min(L,32,n-i)}: tryit(l,3,(2,))
        for k,src in((4,b),(5,m)):
            for p in idx.get(src[i:i+2],[]):
                if p>=i: break
                L=2
                while i+L<n and p+L<i+L and b[p+L]==src[i+L] and L<1024: L+=1
                off=2 if i-p<=128 else 3
                for l in {L,min(L,32)}: tryit(l,off,(k,p))
        r=b[i:i+2][::-1]
        for p in idx.get(r,[]):
            p+=1
            if p>=i: break
            L=2
            while i+L<n and p-L>=0 and b[p-L]==b[i+L] and L<1024: L+=1
            off=2 if i-p<=128 else 3
            for l in {L,min(L,32)}: tryit(l,off,(6,p))
    out=bytearray(); i=0
    while i<n:
        L,k,*r=step[i]
        if L>32: out+=bytes([0xe0|k<<2|(L-1)>>8,(L-1)&255])
        else: out.append(k<<5|L-1)
        if k==0: out+=b[i:i+L]
        elif k==1: out.append(b[i])
        elif k==2: out+=b[i:i+2]
        elif k>=4:
            p=r[0]
            if i-p<=128: out.append(0x80|i-p-1)
            else: out+=bytes([p>>8,p&255])
        i+=L
    out.append(0xff); assert unpack(out,0,1<<20)[0]==bytes(b); return bytes(out)
