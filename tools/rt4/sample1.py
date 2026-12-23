"""Sample game of disc 1: text of the scenario (member 90) and system (member 91) records.
  python3 -I tools/rt4/sample1.py SOURCE.bin   writes script/rt4/scenario.json and system.json (translations are kept)
Rows: id = <type>/<record id>/<offset>; "slot" = size of a fixed field with its NUL, "text" = variable text with its length word."""
import os,sys,struct,json,re
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import lzss
SCRIPT=os.path.join(H,'..','..','script','rt4')
CARDS={'scenario':90,'system':91}
def records(d):
    out=[]; p=0
    while p<len(d):
        w,i=struct.unpack_from('<II',d,p)
        if w==0xffffffff: break                              # unused rest of the memory
        n=(w>>8)*2; assert n>=8 and p+n<=len(d); out.append([w&255,i,bytearray(d[p+8:p+n])]); p+=n
    return out
def fields(card,t,i,b):
    """[(offset, size)] of fixed fields, [(offset of the length word, offset of the text)] of variable text"""
    if card=='scenario':
        if t==0: return ([(0,17)],None) if i==1 else ([],None)
        n=i&0xff
        if t!=1 or not n: return [],None
        if n==1: return ([(0,17)] if i&0xf00==0 else []),None        # name of the event / settings of a page
        c=b[0]
        return {1:([],(10,12)),4:([],(2,4)),5:([],(4,6)),0x58:([],(32,35)),2:([(6,17)],None),3:([(1,17)],None),9:([(2,33),(35,33)],None),
                0x0d:([(7+33*k,33) for k in range(5)],None),0x10:([(7+33*k,33) for k in range(5)],None),0x11:([(6,65)],None)}.get(c,([],None))
    if not i: return [],None
    return {1:[(0,38),(38,42)],2:[(0,17),(17,100),(117,100),(217,17)]+[(234+9*k,9) for k in range(31)]+[(513+15*k,15) for k in range(22)],
            11:[(0,17)]+[(28,17)]*(0x1d<=i<=0x28),12:[(0,17)],13:[(0,17),(17,33)],14:[(0,17)],15:[(0,17)],16:[(0,17)],17:[(0,17)],18:[(0,17)]}.get(t,[]),None
JA=re.compile('[^\\x00-\\x7f]')
def cstr(b,o,n): return bytes(b[o:o+n]).split(b'\0')[0]
def rows(card,d):
    for t,i,b in records(d):
        fx,tx=fields(card,t,i,b)
        for o,n in fx:
            s=cstr(b,o,n).decode('cp932')
            if s: yield dict(id='%d/%x/%d'%(t,i,o),ja=s,slot=n)
        if tx:
            n=struct.unpack_from('<H',b,tx[0])[0]; s=cstr(b,tx[1],n); assert len(s)+1==n,(hex(i),len(s),n)
            if s: yield dict(id='%d/%x/%d'%(t,i,tx[1]),ja=s.decode('cp932'),text=n)
def load(card):
    p=os.path.join(SCRIPT,card+'.json'); return json.load(open(p)) if os.path.exists(p) else []
def dump(card,R):
    with open(os.path.join(SCRIPT,card+'.json'),'w') as f: f.write('[\n'+',\n'.join(' '+json.dumps(r,ensure_ascii=False) for r in R)+'\n]\n')
def extract(card,d):
    old={r['id']:r for r in load(card)}; out=[]
    for r in rows(card,d):
        o=old.get(r['id']); en=o['en'] if o and o['ja']==r['ja'] else ''
        out.append(dict(id=r['id'],ja=r['ja'],en=en,**{k:r[k] for k in('slot','text') if k in r}))
    dump(card,out); return out
def insert(card,d,terms):
    """records with the English text. terms: long default word -> stored form"""
    T={r['id']:r for r in load(card)}; out=bytearray(); seen=set()
    for t,i,b in records(d):
        fx,tx=fields(card,t,i,b)
        for o,n in fx:
            k='%d/%x/%d'%(t,i,o); s=cstr(b,o,n)
            if s:
                r=T[k]; seen.add(k); assert r['ja']==s.decode('cp932'),k
                e=r['en'].encode('cp932'); e=terms.get(r['en'],e) if len(e)>=n else e; assert e and len(e)<n,(k,r['en'],n)
            else: e=b''
            if s or JA.search(bytes(b[o:o+n]).decode('cp932','replace')): b[o:o+n]=e+bytes(n-len(e))
        if tx:
            k='%d/%x/%d'%(t,i,tx[1]); n=struct.unpack_from('<H',b,tx[0])[0]; s=cstr(b,tx[1],n)
            if s:
                r=T[k]; seen.add(k); assert r['ja']==s.decode('cp932'),k
                e=r['en'].encode('cp932')+b'\0'; assert len(e)>1,k; b=b[:tx[1]]+e; struct.pack_into('<H',b,tx[0],len(e)); b+=bytes(-(len(b)+2)%4+2)
        assert len(b)%4==0; out+=struct.pack('<II',t|(len(b)+8)//2<<8,i)+b
    assert seen==set(T),set(T)-seen
    return bytes(out)
TITLE={'scenario':(b'RPG Maker 4 Scenario 1',b'Rap.sys',b' 33hr 27min'),'system':(b'RPG Maker 4 System 1',b"Rappin'",b' 54hr 5min')}
def card(c,img,terms):
    """the card image with English text, also in its own title, project name and author"""
    r=bytearray(lzss.repack(img,insert(c,lzss.unpack(img),terms))); a,n,t=TITLE[c]
    h=a.ljust(32)+n.ljust(16)+t; r[4:0x44]=h+bytes(0x40-len(h))
    r[0x100:0x111]=n+bytes(17-len(n)); r[0x113:0x123]=b'kedwin'+bytes(10)
    return bytes(r)
if __name__=='__main__':
    import build1
    d,M,tab=build1.load(sys.argv[1])
    for c,m in CARDS.items():
        s,z=tab[m]; raw=lzss.unpack(d.read(build1.PCK_LBA+s,z)); R=extract(c,raw); print(c,len(R),'texts,',sum(1 for r in R if r['en']),'translated')
