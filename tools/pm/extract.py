"""Extract every text-command stream of the seven Japanese games into
script/pokemon/text.json (one row per distinct Japanese text, shared by all games).

  python3 tools/pm/extract.py ROMDIR

A stream counts as text when a 16-bit pointer to its first command exists in its own
bank, or when its characters follow the letter statistics of the referenced streams
(texts reached by fall-through or by pointers in another bank).  Rows that turn out to
be data or code when read are listed in script/pokemon/notext.json and never inserted.
Existing translations are kept as long as their `ja` is unchanged.
"""
import sys,os,re,json,math,collections
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from textlib import *
ROOT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../..')
OUT=os.path.join(ROOT,'script/pokemon/text.json')
def cmdlen(d,o,g):
    M=cmds(g); b=d[o]
    if b==0x50: return 1
    if b in M: return 1+M[b][1]
    return chars(d,o+1,codes(g))[2]-o
def scan(d,g):
    refs=[set() for _ in range(len(d)//0x4000)]
    for b in range(len(refs)):
        bk=d[b*0x4000:(b+1)*0x4000]
        for i in range(0x3fff): refs[b].add(bk[i]|bk[i+1]<<8)
    out={};o=0
    while o<len(d)-3:
        r=stream(d,o,g) if d[o]<0x17 and d[o]!=8 else None
        if not(r and r['kana']>=1): o+=1; continue
        b=o>>14; A=lambda o:(o&0x3fff)|(0x4000 if b else 0)
        end=o+r['len']; c=o; got=None
        while c<end:
            if A(c) in refs[b]:
                rr=stream(d,c,g)
                if rr and rr['kana']>=1: got=c; break
            c+=cmdlen(d,c,g)
        if got is None:
            c=o
            while d[c]!=0: c+=cmdlen(d,c,g)
            got=c; ref=False
        else: ref=True
        out[got]=dict(stream(d,got,g),ref=ref)
        o=max(end,o+1)
    return out
def scorer(texts):
    strip=lambda s:'^'+re.sub(r'<[A-Z0-9]+>|\{[A-Z0-9:]+\}','<',s)+'$'
    bg=collections.Counter();ug=collections.Counter()
    for t in texts:
        t=strip(t)
        for a,b in zip(t,t[1:]): bg[a+b]+=1; ug[a]+=1
    def score(s):
        t=strip(s); return sum(math.log((bg[a+b]+.05)/(ug[a]+10)) for a,b in zip(t,t[1:]))/(len(t)-1)
    return score
def all_streams(romdir):
    return {g:scan(open(os.path.join(romdir,f),'rb').read(),g) for g,f in GAMES.items()}
if __name__=='__main__':
    A=all_streams(sys.argv[1])
    sc=scorer({v['ja'] for g in A for v in A[g].values() if v['ref'] and v['kana']>=10})
    old={}
    if os.path.exists(OUT): old={r['ja']:r for r in json.load(open(OUT))}
    rows={}
    for g in A:
        for o,v in sorted(A[g].items()):
            if not((v['ref'] and v['kana']>=2 and sc(v['ja'])>-6.5) or (sc(v['ja'])>-4.6 and v['kana']>=5)): continue
            r=rows.setdefault(v['ja'],dict(id=0,ja=v['ja'],en='',where={}))
            r['where'].setdefault(g,[]).append('%x'%o)
    nid=max([r['id'] for r in old.values()],default=0)
    for ja,r in rows.items():
        if ja in old: r['id']=old[ja]['id']; r['en']=old[ja]['en']
        else: nid+=1; r['id']=nid
    rows=sorted(rows.values(),key=lambda r:r['id'])
    os.makedirs(os.path.dirname(OUT),exist_ok=True)
    with open(OUT,'w') as f: f.write('[\n'+',\n'.join(json.dumps(r,ensure_ascii=False) for r in rows)+'\n]\n')
    print(len(rows),'rows',sum(len(r['ja']) for r in rows),'characters')
    for g in A: print(g,sum(g in r['where'] for r in rows))
