import json,glob,re,collections
S=json.load(open('script/ff9/system.json')); sp=json.load(open('script/ff9/speakers.json'))
strip=lambda s:re.sub(r'\{[^}]*\}','',s)
D={}
rows=S if isinstance(S,list) else S['rows']
for r in rows:
    g=r['id'].split(':')[0]
    if g in('names','card','item','keyitem','abil','support','cmd','btlsummon'):
        k=strip(r['ja']).strip(' 　\n'); 
        if len(k)>=3 and r['en']: D.setdefault(k,set()).add(strip(r['en']).strip())
for k,v in sp.items():
    if len(k)>=3: D.setdefault(k,set()).add(v)
keys=sorted(D,key=len,reverse=True)
rx=re.compile('|'.join(map(re.escape,keys)))
bad=collections.defaultdict(list)
for f in sorted(glob.glob('script/ff9/field/*.json'))+['script/ff9/battle.json','script/ff9/system.json']:
    for r in json.load(open(f)):
        if not r['en']: continue
        e=re.sub(r'[\s/]+',' ',strip(r['en'])).lower()
        for m in set(rx.findall(strip(r['ja']).replace('\n',''))):
            if not any(strip(x).lower() in e for x in D[m]): bad[m].append((f[-10:-5]+':'+r['id'],strip(r['ja']).replace('\n','/')[:60],e[:110]))
for m,l in sorted(bad.items(),key=lambda t:-len(t[1])):
    print('##',m,D[m],len(l))
    for x in l[:3]: print('   ',*x)
