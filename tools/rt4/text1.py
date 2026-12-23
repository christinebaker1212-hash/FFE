"""Insert the disc 1 program text (script/rt4/{exe,ovl1..6}.json).
A translation stays at its address when it fits the original string's bytes; otherwise it moves to space freed by other
moved strings of the same module, then to the resident pool behind the engine. All references are repointed."""
import os,sys,json,struct,bisect
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import strings,font
SCR=os.path.join(H,'..','..','script','rt4')
# strings that double as work buffers: (module, address) -> bytes that must stay writable there
CAP={('5',0x801b503c):48,('5',0x801b4fdc):40,('5',0x801b4ff3):40,('5',0x801b8018):32,('5',0x801b802c):32,('5',0x801b73c0):40,('5',0x801b73e0):40,
     ('disc2',0x8001ae90):20}
# inline copies replaced by a strcpy patch, so the length no longer matters
FREE={('disc2',0x80019e98),('1',0x80170484),('6',0x801861ec),('6',0x801861f8),('6',0x80186204),('6',0x80186210),('6',0x8018621c)}
# arrays of work buffers that move as a whole: module -> [(first address, stride, count, new stride)]
ARRAY={'6':[(0x801a82dc,21,8,32)]}
def enc(s):
    b=strings.unshow(s).encode('cp932'); assert 0 not in b; return b
def rows(name): return json.load(open(os.path.join(SCR,name+'.json'),encoding='utf-8'))
def plain(b):
    """decoded string for width measuring"""
    return b.decode('cp932')
class Space:
    def __init__(s,L):
        s.L=[]
        for a,e in sorted(L):
            if s.L and s.L[-1][1]==a: s.L[-1][1]=e
            else: s.L.append([a,e])
    def take(s,n,ok=lambda a:True):
        best=None
        for r in s.L:
            if r[1]-r[0]>=n and ok(r[0]) and (best is None or r[1]-r[0]<best[1]-best[0]): best=r
        if best is None: return None
        a=best[0]; best[0]+=n; return a
def hi(a): return (a+0x8000)>>16
def apply(d,M,tab,pool,report=False):
    import build1
    ext=bytearray(); share={}; tot=0; where={}         # (module, new address) -> Japanese
    def resident(b,cap):
        if not cap and b in share: return share[b]
        a=pool+len(ext); ext.extend(b+b'\0'+bytes(max(0,cap-len(b)-1)))
        if not cap: share[b]=a
        return a
    for k,m in M.items():
        name=k if k in('exe','disc2') else 'ovl'+k; base=m.base; dd=bytes(m.d[m.off:]); R=strings.refs(dd,base)
        lui={}                                     # lui address -> targets built from it
        for t,L in R.items():
            for x in L:
                if x[0]=='hilo': lui.setdefault(x[1],set()).add(t)
        J=[]
        for r in rows(name):
            a=int(r['id'],16); ja=enc(r['ja']); en=enc(r['en'] or r['ja']); assert m.get(a,len(ja)+1)==ja+b'\0',(name,r['id'])
            J.append((a,ja,en,r))
        move=[]; free=[]; arr={}; orig={a:ja.decode('cp932') for a,ja,en,r in J}; where.update({(k,a):t for a,t in orig.items()})
        for a0,st,cnt,ns in ARRAY.get(k,[]):
            q=pool+len(ext); ext.extend(bytes(ns*cnt)); free.append((a0,a0+st*cnt))
            for i in range(cnt): arr[a0+i*st]=q+i*ns
        def point(L,a,q):
            for x in L:
                if x[0]=='ptr': assert m.u32(x[1])==a,(name,hex(a),hex(x[1]),hex(m.u32(x[1])),en); m.put(x[1],struct.pack('<I',q))
                else:
                    u,w=m.u32(x[1]),m.u32(x[2]); assert w&0xffff==a&0xffff and u>>26==15 and u&0xffff in(hi(a),hi(q)),(name,hex(a),x)
                    m.put(x[1],struct.pack('<I',u&0xffff0000|hi(q))); m.put(x[2],struct.pack('<I',w&0xffff0000|q&0xffff))
        for a,ja,en,r in J:
            if a in arr: q=arr[a]-pool; ext[q:q+len(en)]=en; point(R[a],a,arr[a]); continue
            for site,t in r.get('site',{}).items():       # other English for one use of the same Japanese
                L=[x for x in R[a] if x[0]=='hilo' and '%08x'%x[2]==site]; assert len(L)==1 and len(lui[L[0][1]])==1,(name,site)
                move.append((a,enc(t),0,L)); R[a]=[x for x in R[a] if x is not L[0]]
            room=min(r['slot'],(len(ja)+4)&~3) if a%4==0 else len(ja)+1
            cap=CAP.get((k,a),0); L=R.get(a,[])
            n=r.get('copy') if (k,a) not in FREE else 0
            if n: assert len(en)<n,(name,r['id'],en,n); m.put(a,en.ljust(n,b'\0')); continue
            if len(en)<room and cap<=room: m.put(a,en.ljust(room,b'\0')); 
            else:
                assert L,(name,r['id'],'does not fit and has no reference',en,room)
                move.append((a,en,cap,L)); free.append((a,a+room))
            if len(en)<room and room-len(en)-1>=8 and cap<=room: free.append((a+len(en)+1,a+room))
        sp=Space(free); done={}
        # strings reached from code whose lui also serves other addresses first: they must keep the same high half
        def fixed(e):
            return any(x[0]=='hilo' and len(lui[x[1]])>1 for x in e[3])
        for a,en,cap,L in sorted(move,key=lambda e:(not fixed(e),not any(x[0]=='hilo' for x in e[3]),-len(e[1]))):
            n=max(len(en)+1,cap); fx=fixed((a,en,cap,L)); ok=(lambda q:hi(q)==hi(a)) if fx else (lambda q:True)
            if not cap and en in done and ok(done[en]): q=done[en]
            else:
                q=sp.take(n,ok)
                if q is not None: m.put(q,en.ljust(n,b'\0'))
                else:
                    assert not fx,(name,hex(a),'no room under the same high half'); q=resident(en,cap)
                if not cap: done[en]=q
            point(L,a,q); where[k,q]=orig[a]
            tot+=1
        # anything moved leaves zeros behind unless reused
        for s,e in sp.L:
            if e>s: m.put(s,bytes(e-s))
        print('%s: %d strings, %d moved, %d bytes left, pool %d'%(name,len(J),len(move),sum(e-s for s,e in sp.L),len(ext)))
    if 'disc2' in M: return bytes(ext)
    # menus: every window wide enough for its English
    import layout
    P=build1.Mod('pool',pool,ext); cols={}; LOG=[]
    def measure(b):
        try: t=b.decode('cp932')
        except UnicodeDecodeError: return None
        return max(font.width(x) for x in t.split('\n'))
    for k,m in M.items():
        mods=[m,P,M['exe'] if k!='exe' else M['6']]+([M['3']] if k in('exe','5','6') else [])             # windows of the executable show items of overlay 6
        layout.fit(layout.View(*mods),m,measure,lambda t,k=k:where.get((k if k!='exe' else '6',t)) or where.get(('exe',t)),LOG.append,cols if k in('exe','6') else {})
    for l in LOG: print(l)
    return bytes(P.d)
if __name__=='__main__':
    import build1
    d,M,tab=build1.load(sys.argv[1]); apply(d,M,tab,0x8016b000)
