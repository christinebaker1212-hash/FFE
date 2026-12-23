"""Checks of a finished build:  python3 -I tools/rt4/verify.py 1|2 SOURCE.bin BUILT.bin [PATCH.bps]
Sectors (sync, address, EDC, ECC), file system, archives, patch round trip, no Japanese left in a text store, widths."""
import os,sys,struct,hashlib,json,re,io,contextlib
import numpy as np
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import disc,ecc,font,strings,build1,build2,bpsbig,lzss,npk,pck,layout,text1,sample1
FAIL=[]
def check(ok,what,info=''):
    print('%s  %s%s'%('ok  ' if ok else 'FAIL',what,' - '+str(info) if info else ''))
    if not ok: FAIL.append(what)
# --- sectors -------------------------------------------------------------------------------------------------------
F=np.array(ecc._f,np.uint8); B=np.array(ecc._b,np.uint8); T=np.array(ecc._e,np.uint32)
def edc(a):
    e=np.zeros(len(a),np.uint32)
    for c in a.T: e=(e>>8)^T[(e^c)&255]
    return e
def pq(s,major,minor,mult,inc):
    size=major*minor; out=np.zeros((len(s),2*major),np.uint8)
    for m in range(major):
        i=(m>>1)*mult+(m&1); a=np.zeros(len(s),np.uint8); b=a.copy()
        for _ in range(minor):
            t=s[:,i]; i+=inc
            if i>=size: i-=size
            a=F[a^t]; b=b^t
        a=B[F[a]^b]; out[:,m]=a; out[:,major+m]=a^b
    return out
def sectors(d):
    """(bad sync or address, bad EDC, bad ECC, form 2 without EDC) as sector numbers"""
    n=len(d)//2352; A=np.frombuffer(d,np.uint8,n*2352).reshape(n,2352); hd=[];ed=[];ec=[];no=0
    sync=np.array([0]+[255]*10+[0],np.uint8)
    for o in range(0,n,4096):
        s=A[o:o+4096]; k=np.arange(o,o+len(s))+150; bcd=lambda v:(v//10*16+v%10).astype(np.uint8)
        want=np.stack([bcd(k//4500),bcd(k//75%60),bcd(k%75),np.full(len(k),2,np.uint8)],1)
        bad=(s[:,:12]!=sync).any(1)|(s[:,12:16]!=want).any(1)|(s[:,16:20]!=s[:,20:24]).any(1); hd+=list(np.nonzero(bad)[0]+o)
        f2=(s[:,18]&0x20)!=0; x=s[f2]; w=np.nonzero(f2)[0]+o
        if len(x):
            st=x[:,2348:2352].copy().view('<u4')[:,0]; z=st==0; no+=int(z.sum()); ed+=list(w[(edc(x[:,16:2348])!=st)&~z])
        x=s[~f2]; w=np.nonzero(~f2)[0]+o
        if len(x):
            st=x[:,2072:2076].copy().view('<u4')[:,0]; ed+=list(w[edc(x[:,16:2072])!=st])
            y=x[:,12:].copy(); y[:,:4]=0
            p=pq(y[:,:2064],86,24,2,86); q=pq(y[:,:2236],52,43,86,88)
            ec+=list(w[(p!=x[:,2076:2248]).any(1)|(q!=x[:,2248:2352]).any(1)])
    return n,hd,ed,ec,no
# --- text ----------------------------------------------------------------------------------------------------------
from extract1 import LOOSE         # texts that nothing points to directly; other unreferenced hits are code bytes
KANA=re.compile('[\u3041-\u3096\u30a1-\u30fa\u30fc\u4e00-\u9fff\u3005]')
def rows(n): return json.load(open(os.path.join(text1.SCR,n+'.json'),encoding='utf-8'))
KANAGLYPH={'{G:f088}','{G:f08d}','{G:f08e}','{G:f08f}'}       # glyphs of the game's own that are letters: a rare kanji, narrow kana
def tokens(t): return sorted(x for x in re.findall(r'\{(?:G|C|O):[^}]*\}|\{BEL\}',t) if x not in KANAGLYPH)
def width(t): return max(font.width(l) for l in strings.unshow(t).split('\n'))
def left(m,lo,hi,skip):
    """strings with kana or kanji that are still referenced, outside the tables that are not text"""
    out=[]
    for a,s,slot,R in strings.scan(bytes(m.d[m.off:]),m.base,lo,hi):
        t=s.decode('cp932')
        if KANA.search(t) and (R or a in LOOSE) and not any(x<=a<y for x,y in skip): out.append(('%x'%a,t[:24],bool(R)))
    return out
def script_rules(names):
    n=0; empty=[]; tok=[]; ja=[]; ch=[]
    for f in names:
        for r in rows(f):
            n+=1; e=r['en']
            if not e: empty.append(r['id'])
            if tokens(r['ja'])!=tokens(e): tok.append((f,r['id'],r['ja'],e))
            if KANA.search(e): ja.append((f,r['id'],e))
            if re.search('[\u2018\u2019\u201c\u201d\u2026]',e): ch.append((f,r['id'],e))
    check(not empty,'%d strings, every one translated'%n,empty[:5]); check(not ja,'no kana or kanji in an English string',ja[:5])
    check(not tok,'control codes and button signs equal in Japanese and English',tok[:5]); check(not ch,'straight ASCII quotes',ch[:5])
def main(n,src,out,patch=None):
    S=open(src,'rb').read(); O=open(out,'rb').read()
    want={'1':build1,'2':build2}[n].SRC_SHA
    check(hashlib.sha1(S).hexdigest()==want,'source image SHA-1 '+want); check(len(S)==len(O),'same image size',len(O)); print('      built image SHA-1 '+hashlib.sha1(O).hexdigest())
    k,hd,ed,ec,no=sectors(O); k0,hd0,ed0,ec0,no0=sectors(S)
    check(not hd,'%d sectors: sync, address, subheader'%k,hd[:5]); check(not ed,'EDC of every sector',ed[:5]); check(not ec,'ECC of every form 1 sector',ec[:5])
    print('      form 2 sectors without EDC: %d (source %d); source image has %d bad sectors'%(no,no0,len(hd0+ed0+ec0)))
    s=disc.Disc(src); d=disc.Disc(out); f0={f[0]:f for f in s.walk()}; f1={f[0]:f for f in d.walk()}
    check(list(f0)==list(f1),'%d files and folders, same names'%len(f1))
    ext=sorted((f[1],f[1]+(f[2]+2047)//2048,p) for p,f in f1.items() if not f[3]&2); check(all(a[1]<=b[0] for a,b in zip(ext,ext[1:])) and ext[-1][1]<=k,'extents inside the image, none overlap')
    exe='/SLPS_028.61;1' if n=='1' else '/SLPS_028.62;1'; cnf=d.read(*f1['/SYSTEM.CNF;1'][1:3]).decode(); check(exe.strip('/').split(';')[0] in cnf,'SYSTEM.CNF starts '+exe.strip('/'))
    x=d.read(*f1[exe][1:3]); pc,gp,ta,ts=struct.unpack_from('<4I',x,0x10); check(x[:8]==b'PS-X EXE' and len(x)==ts+0x800 and ta<=pc<ta+ts and ts%2048==0,'executable header: load %x size %x entry %x'%(ta,ts,pc))
    data=lambda D,f: b''.join(bytes(D.d[(f[1]+i)*2352+16:(f[1]+i)*2352+2352]) for i in range((f[2]+2047)//2048))
    dif=[p for p in f0 if not f0[p][3]&2 and p!=exe and 'DUMMY' not in p and data(s,f0[p])!=data(d,f1[p])]
    print('      changed files: '+', '.join([exe]+dif))
    if patch:
        P=open(patch,'rb').read(); check(bpsbig.apply(S,P)==O,'patch applied to the source gives the built image, %d bytes'%len(P))
    if n=='1': disc1(s,d,x,dif)
    else: disc2(s,d,x,dif,f1)
    print('%d failed'%len(FAIL)); return len(FAIL)
def disc1(s,d,x,dif):
    check(dif==['/CDDATA.PCK;1'],'only the program and CDDATA.PCK changed')
    exe=build1.Mod('exe',0x80010100,x,0x800); tab=pck.table(x); src,M0,tab0=build1.load(s.path); f=[q for q in d.walk() if q[0]=='/CDDATA.PCK;1'][0]
    check(tab==tab0 and all(a*2048+z<=f[2] for a,z in tab[:-1]) and tab[-1][0]*2048==f[2],'%d archive members, all inside the archive, end mark at its end'%(len(tab)-1))
    ch=[i for i,(a,z) in enumerate(tab[:-1]) if d.read(300+a,z)!=s.read(300+a,z)]; print('      changed members: %s'%ch)
    M={'exe':exe}
    for k,b in build1.OVL.items(): a,z=tab[int(k)]; M[k]=build1.Mod(k,b,d.read(300+a,z))
    names=['exe']+['ovl%s'%k for k in build1.OVL]; script_rules(names+['scenario','system'])
    import extract1
    for k,m in M.items():
        sk=list(extract1.SKIP.get(k,()))+([(0x80012800,0x800128f0)] if k=='exe' else [])
        lo,hi=(0x80010100,0x80013eb4) if k=='exe' else (m.base,m.base+len(m.d)); L=left(m,lo,hi,sk); check(not L,'no Japanese left in '+('executable' if k=='exe' else 'overlay '+k),L[:8])
    for c,i in sample1.CARDS.items():
        a,z=tab[i]; img=d.read(300+a,z); u=lzss.unpack(img); R={(r['id'].split('/')[0],r['id'].split('/')[1],r['id'].split('/')[2]):r for r in rows(c)}; bad=[]; ja=[]; got=0
        for r in sample1.rows(c,u):
            got+=1; e=R[tuple(r['id'].split('/'))]['en']
            if r['ja']!=e and r['ja'][:1]!='\x01': bad.append((r['id'],r['ja'],e))
        for t,i2,b in sample1.records(u):
            for q in re.finditer(rb'(?:[\x81-\x9f\xe0-\xea][\x40-\x7e\x80-\xfc]){3,}',bytes(b)):
                w=q[0].decode('cp932','replace')
                if len(KANA.findall(w))>=3 and '\ufffd' not in w: ja.append((t,hex(i2),w))
        check(got==len(R) and not bad,'sample %s: %d texts as in the script, checksum valid'%(c,got),bad[:4]); check(not ja,'sample %s: no Japanese left'%c,ja[:6])
    msg=[]
    for r in rows('scenario'):
        if 'text' in r:
            for l in r['en'].split('\n'):
                if len(strings.unshow(l).encode('cp932'))>31 and width(l)>31*6: msg.append((r['id'],l))
    check(not msg,'message lines fit the 31 columns of the message window',msg[:4])
    b=[(r['id'],r['en']) for r in rows('ovl4') if '%' not in r['en'] and width(r['en'])>288]; check(not b,'battle texts within 288 pixels',b)
    # menu windows: the build again up to the texts, then every text against the room of its window
    with contextlib.redirect_stdout(io.StringIO()):
        import asm; cells,adv=font.build(); src,N,t=build1.load(s.path); asm.TITLE_MET=build1.title_met(src,t); pool=asm.engine(build1.BLOB,cells,adv)[1]['pool']; P=build1.Mod('pool',pool,text1.apply(src,N,t,pool))
    tight=[]; n=0
    for k,m in N.items():
        v=layout.View(*([m,P,N['exe'] if k!='exe' else N['6']]+([N['3']] if k in('exe','5','6') else [])))
        for q in layout.find(v,m):
            n+=1
            if q.x>=0 and q.x+q.w*12+2*q.pad>320: tight.append((k,hex(q.a),'right edge'))
            if layout.WIN.get((k,q.a),{}).get('ok') or 'skip' in layout.WIN.get((k,q.a),{}) or 'only' in layout.WIN.get((k,q.a),{}): continue
            for p,sl,pw,a,ind,X,room,mx in layout.cells(v,q):
                a=v.w(a) if ind and a and v.mod(a) else a if not ind else None; b=v.text(a) if a and v.mod(a) else None
                try: w=max(font.width(z) for z in b.decode('cp932').split('\n')) if b else 0
                except UnicodeDecodeError: continue
                if w and w>room: tight.append((k,hex(q.a),b.decode('cp932'),w,room))
    check(not tight,'%d menu windows: every fixed text inside its window and column'%n,tight[:8])
def disc2(s,d,x,dif,f1):
    check(dif==['/ANM_TTL.APK;1','/DATA.NPK;1'],'only the program, DATA.NPK and the title logo (ANM_TTL.APK) changed')
    m=build1.Mod('exe',build2.BASE,x,0x800); script_rules(['disc2'])
    import extract2; L=left(m,*extract2.TEXT,extract2.SKIP); check(not L,'no Japanese left in the executable',L[:12])
    f=f1['/DATA.NPK;1']; A=d.read(f[1],f[2]); B0=s.read(f[1],f[2]); n=0; bad=[]; ch=[]
    for i,(o,z) in enumerate(members2(x,f[2])):
        try: a,b=npk.decompress(A,o),npk.decompress(B0,o); n+=1
        except Exception as e: bad.append((i,e)); continue
        if len(a)!=len(b): bad.append((i,len(a),len(b)))
        if a!=b: ch.append(i)
    check(not bad,'%d pictures of DATA.NPK unpack to their old size'%n,bad[:5]); print('      changed pictures: %s'%ch)
    w=[(r['id'],r['en'],width(r['en']),r['px']) for r in rows('disc2') if 'px' in r and (width(r['en'])>r['px'] or r['en'].count('\n')+1>r.get('lines',99))]
    check(not w,'help texts within their width and number of lines',w[:5])
def members2(x,size):
    out=[]
    import images2
    for i in range(43): out.append(struct.unpack_from('<II',x,images2.TABLE-build2.BASE+0x800+12*(i+3)))
    return out
if __name__=='__main__': sys.exit(1 if main(*sys.argv[1:]) else 0)
