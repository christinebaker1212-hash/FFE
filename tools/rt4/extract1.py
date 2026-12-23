"""Extract disc 1 program text to script/rt4/*.json: python3 -I tools/rt4/extract1.py SOURCE.bin
Existing translations are kept while their Japanese is unchanged."""
import os,sys,json
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
import strings,build1
OUT=os.path.join(H,'..','..','script','rt4')
# unreferenced Japanese strings that are real text (the other hits are code or picture bytes)
LOOSE={0x801704d4,0x8019b91c,0x801abd59,0x801abd72,0x801abd8b,0x801abdbd,0x801abdd6,0x801abdef}
TABLES=range(0x80012800,0x800128f0)        # look-up keys of the map title letters, not text
# not text: the kana -> kanji dictionary and key tables of the on-screen keyboard (they work on typed Japanese and stay
# usable), code bytes that happen to decode as Shift-JIS, and the symbol set the cipher effect garbles with
SKIP={'5':[(0x80189d4c,0x80189d4d)],'3':[(0x8016f400,0x80176774)],'1':[(0x80170a34,0x80170a35),(0x80172c88,0x80172c89),(0x8019addc,0x8019addd),(0x80195b38,0x80195b39)]}
def save(name,rows):
    p=os.path.join(OUT,name+'.json'); old={}
    if os.path.exists(p): old={(r['id'],r['ja']):r for r in json.load(open(p))}
    for r in rows:
        q=old.get((r['id'],r['ja']))
        if q:
            for k,v in q.items():
                if k not in r or k=='en': r[k]=v
    with open(p,'w') as f: f.write('[\n'+',\n'.join(' '+json.dumps(r,ensure_ascii=False) for r in rows)+'\n]\n')
    print(name,len(rows),sum(1 for r in rows if r.get('en')))
def rows(m,lo=None,hi=None):
    out=[]
    d=bytes(m.d[m.off:])
    for a,s,slot,R in strings.scan(d,m.base,lo or m.base,hi or m.base+len(d)):
        if not R and a not in LOOSE or m.name=='exe' and a in TABLES or any(x<=a<y for x,y in SKIP.get(m.name,())): continue
        ja=strings.show(s.decode('cp932')); assert strings.unshow(ja).encode('cp932')==s,(m.name,hex(a),s)
        r={'id':'%08x'%a,'ja':ja,'en':'','slot':slot}
        k={('ptr' if x[0]=='ptr' else 'code' if x[3] in(8,9) else 'load') for x in R}
        r['ref']=','.join(sorted(k)) or 'none'
        n=max([strings.inline_copy(d,m.base,x[2]) for x in R if x[0]=='hilo' and x[3] in(8,9)],default=0)
        if n==len(s)+1: r['copy']=n                     # copied inline: the translation must fit n bytes including the final 0
        out.append(r)
    return out
if __name__=='__main__':
    d,M,tab=build1.load(sys.argv[1])
    for k,m in M.items(): save('exe' if k=='exe' else 'ovl'+k,rows(m,hi=0x80013eb4 if k=='exe' else None))
