"""Encyclopedia entries of the seven games -> script/pokemon/dex.json

  python3 tools/pm/extract_dex.py ROMDIR

An entry is: category 50, height (1 byte), weight (2 bytes), text up to 5F or 50.  They are found by
reading entry after entry from the ones the pointer tables name.  Two kinds of rows: `cat` and `dex`;
translations whose `ja` is unchanged are kept.
"""
import sys,os,json
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import textlib as T
R=os.path.join(os.path.dirname(os.path.abspath(__file__)),'../..'); OUT=os.path.join(R,'script/pokemon/dex.json')
def entry(d,o,g):
    C=T.codes(g); a=T.chars(d,o,C)
    if not a or a[1]!=0x50 or not 1<=a[3]<=8 or a[2]-o>9 or any(c in a[0] for c in '\\/|<^!?'): return None
    b=T.chars(d,a[2]+3,C)
    if not b or b[1] not in(0x50,0x5f) or b[3]<20 or b[0].count('/')!=2 or len(b[0])>75: return None
    return a[0],b[0].replace('<DEX>',''),a[2]+3,b[2]
def entries(d,g):
    out={}
    o=0
    while o<len(d)-20:
        e=entry(d,o,g)
        if e: out[o]=e; o=e[3]
        else: o+=1
    return out
if __name__=='__main__':
    old={}
    TX={r['ja'][:-5]:r['en'][:-5] for r in json.load(open(os.path.join(R,'script/pokemon/text.json'))) if r['ja'].endswith('<DEX>') and r['en']}
    if os.path.exists(OUT): old={(r['kind'],r['ja']):r for r in json.load(open(OUT))}
    rows={}
    for g in T.GAMES:
        d=open(os.path.join(sys.argv[1],T.GAMES[g]),'rb').read(); E=entries(d,g)
        L=sorted(E); runs=[]
        for o in L:
            if runs and runs[-1][1]==o: runs[-1][1]=E[o][3]; runs[-1][2]+=1
            else: runs.append([o,E[o][3],1])
        print(g,len(E),[(hex(a),n) for a,b,n in runs])
        good=[(a,b) for a,b,n in runs if n>50]      # single hits elsewhere are other text
        for o in L:
            if not any(a<=o<b for a,b in good): continue
            c,t,to,_=E[o]
            for k,s,p in(('cat',c,o),('dex',t,to)):
                r=rows.setdefault((k,s),dict(id=0,kind=k,ja=s,en='',where={})); r['where'].setdefault(g,[]).append('%x'%p)
    n=max([r['id'] for r in old.values()],default=0)
    for k,r in rows.items():
        if k in old: r['id']=old[k]['id']; r['en']=old[k]['en']
    for r in rows.values():
        if not r['en'] and r['kind']=='dex': r['en']=TX.get(r['ja'],'')       # found with the command streams
        if not r['id']: n+=1; r['id']=n
    rows=sorted(rows.values(),key=lambda r:r['id'])
    with open(OUT,'w') as f: f.write('[\n'+',\n'.join(json.dumps(r,ensure_ascii=False) for r in rows)+'\n]\n')
    print(len(rows),'rows',sum(r['kind']=='cat' for r in rows),'categories')
