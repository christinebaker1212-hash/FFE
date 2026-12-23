"""Find Shift-JIS strings in PS1 code modules together with every code/data reference to them."""
import re,struct
def refs(d,base):
    """target -> [(kind, addr...)]: ptr = data word; hilo = lui addr, low addr, low opcode"""
    R={}; n=len(d)//4; W=struct.unpack_from('<%dI'%n,d); end=base+len(d); hi={}; pend={}
    for i,w in enumerate(W):
        pc=base+i*4
        for r,v in pend.pop(pc,{}).items():      # value loaded in the delay slot of a branch to here
            hi.setdefault(r,v)
        if base<=w<end: R.setdefault(w,[]).append(('ptr',pc))
        op=w>>26; rs=w>>21&31; rt=w>>16&31; im=w&0xffff; si=im-65536 if im&0x8000 else im
        if op==15:
            hi[rt]=(im<<16,pc)
            if i:
                b=W[i-1]; bo=b>>26
                if bo in(1,4,5,6,7): t=pc+((b&0xffff)-((b&0x8000)<<1))*4; pend.setdefault(t,{})[rt]=hi[rt]
                elif bo==2: pend.setdefault(pc&0xf0000000|(b&0x3ffffff)<<2,{})[rt]=hi[rt]
            continue
        if op in(8,9) or 32<=op<=43:
            if rs in hi and pc-hi[rs][1]<=400:
                v=(hi[rs][0]+si)&0xffffffff
                if base<=v<end: R.setdefault(v,[]).append(('hilo',hi[rs][1],pc,op))
            if op in(8,9,32,33,34,35,36,37) and rt in hi: hi.pop(rt)
        elif op==0:
            rd=w>>11&31
            if rd in hi and rd: hi.pop(rd)
        elif op in(10,11,12,13,14) and rt in hi: hi.pop(rt)
    return R
def inline_copy(d,base,pc):
    """the string address is complete in a register at pc: bytes read directly through it (inline struct copy), 0 if none"""
    w=struct.unpack_from('<I',d,pc-base)[0]; r={w>>16&31}; n=0
    for i in range(1,80):
        o=pc-base+i*4
        if o+4>len(d): break
        w=struct.unpack_from('<I',d,o)[0]; op=w>>26; rs=w>>21&31; rt=w>>16&31; im=w&0xffff; im-=65536*(im>>15)
        if op in(32,33,34,35,36,37,38) and rs in r:
            if im>=0: n=max(n,im+{32:1,36:1,33:2,37:2,35:4,34:1,38:4}[op])
        if op==3 or op==2: 
            r-={4,5,6,7,2,3,8,9,10,11,12,13,14,15,24,25} if op==3 else r
        if op==0 and w&63 in(8,9): break
        if op in(8,9,10,11,12,13,14,15,32,33,34,35,36,37,38): r.discard(rt)
        elif op==0 and w>>11&31: r.discard(w>>11&31)
        if not r: break
    return n
def dec(b):
    try: t=b.decode('cp932')
    except Exception: return None
    if not all(c in '\n\t\b\a\u3000' or c.isprintable() or '\ue03f'<=c<='\ue04e' for c in re.sub('~o[\x01-\x06\x0e-\x1f]','',t)) or re.search('[\uff61-\uff9f]',t): return None
    try: return t if t.encode('cp932')==b else None
    except Exception: return None
def scan(d,base,lo,hi):
    """every string in [lo,hi): referenced ones, and unreferenced Japanese ones. -> [(addr, bytes, slot, refs)]"""
    R=refs(d,base); out={}
    def slot(a,n):
        o=a-base+n; e=o
        while e<len(d) and d[e]==0: e+=1
        return e-(a-base)
    for a in sorted(R):
        o=a-base
        if not lo<=a<hi or d[o]==0: continue
        if not any(k[0]=='ptr' or k[3] in(8,9,32,33,35,36,37,34,38) for k in R[a]): continue
        z=d.find(b'\0',o); s=d[o:z]; t=dec(s)
        if t is None or not re.search('[^\x00-\x7f\uff61-\uff9f]',t): continue
        out[a]=(s,slot(a,len(s)),R[a])
    cov=sorted((a,a+len(v[0])) for a,v in out.items())
    import bisect
    st=[x[0] for x in cov]
    def covered(a):
        i=bisect.bisect_right(st,a)-1; return i>=0 and cov[i][0]<=a<cov[i][1]
    for m in re.finditer(rb'(?:[\x20-\x7e\t\n\x08]|[\x81-\x84\x88-\x9f\xe0-\xea][\x40-\x7e\x80-\xfc])+(?=\0)',bytes(d[lo-base:hi-base])):
        a=lo+m.start(); s=m.group(); 
        if covered(a) or a%4 and d[a-base-1]!=0: continue
        t=dec(s)
        if t is None or len(re.findall('[\u3000-\u30ff\u4e00-\u9fff\uff01-\uff5e]',t))<2: continue
        if a not in out: out[a]=(s,slot(a,len(s)),[])
    return [(a,)+out[a] for a in sorted(out)]
GAIJI=re.compile('[\ue03f-\ue04e]')                       # the game's own glyphs, codes F080-F08F
def show(t): return re.sub('~o([\x01-\x06\x0e-\x1f])',lambda m:'{O:%02x}'%ord(m[1]),_show(t))    # {O:nn} = disc 2 button field nn
def _show(t): return re.sub('\t(...)',r'{C:\1}',GAIJI.sub(lambda m:'{G:%s}'%m[0].encode('cp932').hex(),t)).replace('\x08','{L}').replace('\a','{BEL}')
def unshow(t): return _unshow(re.sub(r'\{O:(..)\}',lambda m:'~o'+chr(int(m[1],16)),t))
def _unshow(t): return re.sub(r'\{C:(...)\}','\t\\1',re.sub(r'\{G:(....)\}',lambda m:bytes.fromhex(m[1]).decode('cp932'),t)).replace('{L}','\x08').replace('{BEL}','\a')
