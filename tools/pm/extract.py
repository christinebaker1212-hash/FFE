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
def codeish(b):
    """leading commands that are really the end of the code in front of a text"""
    return b'\xc3\x58' in b or all(x>=0xb for x in b)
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
        # code in front of a text can look like commands (jp $0F58 = C3 58 0F, then 00): when the
        # first 00 itself is referenced, the text starts there
        z=o
        while d[z] not in(0,0x50) and z<end: z+=cmdlen(d,z,g)
        if z<end and d[z]==0 and codeish(d[o:z]) and A(z) in refs[b] and stream(d,z,g)['kana']>=1: c=z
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
    for g,f in GAMES.items():           # texts that code also enters in the middle (ld hl,xxxx): the rest is a text of its own
        d=open(os.path.join(sys.argv[1],f),'rb').read(); refs=set()
        for i in range(len(d)-2):
            if d[i]==0x21: refs.add((i>>14,d[i+1]|d[i+2]<<8))
        for o,v in sorted(A[g].items()):
            if v['ja'] not in rows: continue
            for x in range(o+1,o+v['len']-1):
                if d[x-1]==0x50 and d[x]==0 and (x>>14,x&0x3fff|(0x4000 if x>>14 else 0)) in refs and x not in A[g]:
                    m=stream(d,x,g); r=rows.setdefault(m['ja'],dict(id=0,ja=m['ja'],en='',where={}))
                    if '%x'%x not in r['where'].setdefault(g,[]): r['where'][g].append('%x'%x)
    U=[0x3b35d,0x3b44a,0x3b5d3,0x3b8ef,0x3badd,0x3bcad,0x3bf9c]; UNREF={'gold':U,'silver':U,'crystal':[0x80730,0x809bb,0x80cd7,0x81079,0x81095,0x176808,0x80ab0,0x80ac6,0x81384,0x174a96,0x174ef9]}
    for g,L in UNREF.items():           # complete texts that nothing in the game points to
        d=open(os.path.join(sys.argv[1],GAMES[g]),'rb').read()
        for x in L:
            m=stream(d,x,g); r=rows.setdefault(m['ja'],dict(id=0,ja=m['ja'],en='',where={})); w=r['where'].setdefault(g,[])
            if '%x'%x not in w: w.append('%x'%x)
    nid=max([r['id'] for r in old.values()],default=0)
    used=set()
    for ja,r in rows.items():
        c=[old[p+ja] for p in('','{BCD}{SFX0F}','{SFX0F}','{BCD}','{SFX11}','{SFX0B}','{SFX14}','{SFX10}','{DOTS}','{SFX0F}{DOTS}','{RAM}{BCD}{SFX0F}')
           if p+ja in old and (not p or p+ja not in rows) and old[p+ja]['id'] not in used]
        if c: old[ja]=min(c,key=lambda q:q['id'])
        if ja in old: r['id']=old[ja]['id']; r['en']=old[ja]['en']; used.add(r['id'])
        else: nid+=1; r['id']=nid
    rows=sorted(rows.values(),key=lambda r:r['id'])
    os.makedirs(os.path.dirname(OUT),exist_ok=True)
    with open(OUT,'w') as f: f.write('[\n'+',\n'.join(json.dumps(r,ensure_ascii=False) for r in rows)+'\n]\n')
    print(len(rows),'rows',sum(len(r['ja']) for r in rows),'characters')
    for g in A: print(g,sum(g in r['where'] for r in rows))
