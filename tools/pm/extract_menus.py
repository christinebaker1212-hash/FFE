"""Find the menu and system words of translations/pokemon/m*.txt in the ROMs.

  python3 tools/pm/extract_menus.py ROMDIR     -> script/pokemon/menus.json

A word is taken where the ROM holds exactly these letters followed by 50 and something in the same
bank points to it.  The rows keep the Japanese, the English and the places in every game."""
import sys,os,re,json
H=os.path.dirname(os.path.abspath(__file__)); R=os.path.join(H,'../..'); sys.path.insert(0,H)
import textlib as T
from charmap import D
def encoder(game):
    C=dict(D); C.update(T.codes(game)); C.setdefault(0xed,"▶"); inv={}
    for c,t in C.items():
        if t and c not in(0x4b,): inv.setdefault(t,[]).append(c)
    return inv
def regex(ja,inv):
    out=b'';i=0
    multi=sorted([t for t in inv if len(t)>1 and not t.startswith('<')],key=len,reverse=True)
    while i<len(ja):
        m=next((t for t in multi if ja.startswith(t,i)),None)
        one=lambda ch: b'['+b''.join(re.escape(bytes([c])) for c in inv[ch])+b']'
        if m: out+=b'(?:['+b''.join(re.escape(bytes([c])) for c in inv[m])+b']|'+b''.join(one(ch) for ch in m)+b')'; i+=len(m)
        else:
            if ja[i] not in inv: return None
            out+=one(ja[i]); i+=1
    return re.compile(b'(?s)(?='+out+b'\x50)')
def rows():
    for f in sorted(os.listdir(os.path.join(R,'translations/pokemon'))):
        if not re.match(r'm\d\.txt$',f): continue
        gen=1 if f=='m1.txt' else 2
        for l in open(os.path.join(R,'translations/pokemon',f)):
            l=l.rstrip('\n')
            if not l or l[0]=='#': continue
            ja,en=l.split('=',1); m=re.match(r'^(.*?)(?:@(\w+))?$',ja)
            yield gen,m[1],int(m[2],16) if m[2] else None,en
def one(job):
    """places of every row in one game"""
    g,path=job; d=open(path,'rb').read(); inv=encoder(g); cov=set(); ptr={}; g1=g in('red','green','blue','yellow'); out=[]
    for r in json.load(open(os.path.join(R,'script/pokemon/text.json'))):
        if r['en'] and not r['ja'].endswith('<DEX>'): cov|={int(h,16) for h in r['where'].get(g,[])}
    for b in range(len(d)//0x4000):
        k=d[b*0x4000:b*0x4000+0x4000]; ptr[b]={k[i]|k[i+1]<<8 for i in range(len(k)-1)}
    for gen,ja,bank,en in rows():
        L=[]
        if g1!=(gen==1): out.append(L); continue
        rx=regex(ja,inv); n=len(ja.strip('　'))
        for m in rx.finditer(d) if rx else ():
            o=m.start(); b=o>>14
            if bank is not None and b!=bank and not (bank>0x100): continue
            a=o if b==0 else 0x4000|o&0x3fff
            # pointed to, or (Gold and later) an entry of a list of words
            if (a in ptr[b] or gen==2 and (n>2 or d[o-1]==0x50 and (n>1 or bank is not None))) and (o-1 not in cov or d[o-1]!=0): L.append('%x'%o)
        out.append(L)
    return out
def main(romdir):
    from multiprocessing import Pool
    J=[(g,os.path.join(romdir,f)) for g,f in T.GAMES.items()]
    with Pool() as p: W=dict(zip(T.GAMES,p.map(one,J,1)))
    out=[]
    for i,(gen,ja,bank,en) in enumerate(rows()):
        w={g:W[g][i] for g in W if W[g][i]}
        if not w: print('NOT FOUND:',ja)
        out.append(dict(id=len(out),ja=ja,**({'bank':bank} if bank is not None else {}),en=en,where=w))
    json.dump(out,open(os.path.join(R,'script/pokemon/menus.json'),'w'),ensure_ascii=False,indent=0)
    return out
if __name__=='__main__':
    for r in main(sys.argv[1]): print(r['ja'][:24],{g:w for g,w in r['where'].items()} if '-v' in sys.argv else {g[0]:len(w) for g,w in r['where'].items()})
