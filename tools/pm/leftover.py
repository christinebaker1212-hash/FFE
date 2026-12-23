"""Japanese that is still in a built ROM.
  leftover.py GAME ORIGINAL BUILT [-a]
Looks for every run of kana in the original image that still has the same bytes in the built one and
reads like Japanese (letter pairs known from the script).  Prints what is left; -a prints doubtful runs too."""
import sys,os,re,json,math,collections
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import textlib as T
def model():
    c=collections.Counter(); n=collections.Counter()
    R=os.path.join(H,'../../script/pokemon/')
    L=[r['ja'] for r in json.load(open(R+'text.json')) if r['en']]+[r['ja'] for r in json.load(open(R+'menus.json'))]*3
    def walk(v):
        if isinstance(v,str): L.append(v)
        elif v: [walk(x) for x in (v.values() if isinstance(v,dict) else v if isinstance(v,list) else ())]
    walk(json.load(open(R+'names.json')))
    for s in L:
        s=re.sub(r'<[^>]*>|\{[^}]*\}|[/|\\]','^',s); s='^'+s+'^'
        for a,b in zip(s,s[1:]): c[a,b]+=1; n[a]+=1
    return lambda s: sum(math.log((c[a,b]+.05)/(n[a]+4)) for a,b in zip('^'+s,s+'^'))/(len(s)+1)
def scan(game,src,new,dead=lambda o:False):
    C=T.codes(game); sc=model(); out=[]; o=0; N=len(src)
    A=dict(T.D); A.update(C); ok={c:t for c,t in A.items() if t and len(t)<=4 and not t.startswith('<')}; ok[0x4e]='/'; ok[0x4f]='/'; ok[0x51]='|'; ok[0x55]='/'
    while o<N:
        if src[o] not in ok: o+=1; continue
        e=o
        while e<N and src[e] in ok: e+=1
        if e<N and src[e] in(0x50,0x57,0x58,0x5f) and e-o>=2 and src[o:e]==new[o:e]:
            s=''.join(ok[x] for x in src[o:e]); k=re.sub(r'[/|\\]','^',s)
            kana=sum('ぁ'<=x<='ー' for x in s)
            if kana>=2: out.append((sc(k),o,s,src[e]))
        o=e+1
    return out
if __name__=='__main__':
    g,a,b=sys.argv[1:4]; src=open(a,'rb').read(); new=open(b,'rb').read(); lim=-9 if "-a" in sys.argv else -5.3
    for q,o,s,t in scan(g,src,new):
        if q>lim: print('%05x %02x:%04x %.1f %s'%(o,o>>14,(o&0x3fff)|(0x4000 if o>>14 else 0),q,s[:90]))
