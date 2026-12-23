"""Put translations/pokemon/t*.txt into script/pokemon/text.json and check them.

  python3 tools/pm/apply.py [-v]

Line format: `id=English`.  Shorthand (stored expanded in the JSON):
  |  new page      /  forced new line      <P> <R>  player, rival names
  $1..$9 {RAM} {RAM2}..   %1.. {NUM}..   &1.. {BCD}..
  @Hitokage  Pokémon name     [Iai Slash]  move name  (looked up per build)
Commands that only make sound or wait ({SFX..} {BUTTON} {PAUSE} ...) may be left out of a line;
the missing ones are put back at the start or end, where the Japanese has them.
"""
import sys,os,re,json,glob,collections
H=os.path.dirname(os.path.abspath(__file__)); R=os.path.join(H,'../..')
NAMES=json.load(open(os.path.join(R,'script/pokemon/names.json')))
SP={a:b for a,b in NAMES['pokemon']}; MV={a:b for a,b in NAMES['moves']}
SPE=sorted(set(SP.values())|{'Nidoran'},key=len,reverse=True); MVE=set(MV.values())
SPRE=re.compile('@('+'|'.join(map(re.escape,SPE))+')')
LOC={}
for k in('pokemon','moves'):
    for (ja,a),(_,b) in zip(NAMES[k],NAMES[k+'_localized']): LOC[(k,a)]=b
LOC[('pokemon','Nidoran')]='Nidoran'
def names(s,loc):
    """resolve @Pokemon and [Move] for one build"""
    s=SPRE.sub(lambda m: LOC[('pokemon',m[1])] if loc else m[1],s)
    return re.sub(r'\[([^\]]+)\]',lambda m: LOC.get(('moves',m[1]),'BADNAME '+m[1]) if loc else m[1],s)
TOK=re.compile(r'\{[A-Z0-9]+\}|<[A-Z]+>')
ALLOWED=re.compile(r"^[A-Za-z0-9é .,!?'\"\-:;()/%&+*♂♀¥×|\\_~^\n]*$")
W={'<PLAYER>':7,'<RIVAL>':7,'<PLAYERKUN>':7,'<USER>':17,'<TARGET>':17,'<ENEMY>':17,'<MOM>':7,'<RED>':7,'<GREEN>':7}
def width(w):
    n=0
    for m in re.finditer(r'(\{[A-Z0-9]+\}|<[A-Z]+>)|(.)',w):
        t=m[1]
        n+=1 if not t else W.get(t, 11 if t.startswith(('{RAM','{BUF')) else 3 if t.startswith('{NUM') else 5 if t.startswith('{BCD') else 0)
    return n
def wrap(par,w=18):
    """lines of one page (the run-time wrap does the same with the real name lengths)"""
    out=[]
    for seg in re.split(r'[/\\^]',par):
        cur=0;line=''
        for word in seg.split(' '):
            for part in re.findall(r'[^-]*-+(?=[A-Za-z])|[^-]+$|[^-]*-+$|[^-]+-+(?=[^A-Za-z])|.+',word) or ['']:
                pass
            x=width(word)
            if line and cur+1+x>w: out.append(line); line=word; cur=x
            else: line+=(' ' if line else '')+word; cur=cur+(1 if cur else 0)+x if line!=word else x
        out.append(line)
    return out
def norm(s):
    s=s.replace('<P>','<PLAYER>').replace('<R>','<RIVAL>')
    f=lambda n: lambda m: '{'+n+('' if m[1]=='1' else m[1])+'}'
    s=re.sub(r'\$([1-9])',f('RAM'),s); s=re.sub(r'%([1-9])',f('NUM'),s); return re.sub(r'&([1-9])',f('BCD'),s)
ENDS=re.compile(r'(<DONE>|<PROMPT>|<DEX>|\{ASM\})$')
def silent(t): return t.startswith('{') and not t.startswith(('{RAM','{NUM','{BCD','{BUF','{DAY'))
def complete(ja,en):
    """add the end marker and the silent commands of the Japanese"""
    m=ENDS.search(ja); end=m[1] if m else ''; body=ja[:m.start()] if m else ja
    have=[t for t in TOK.findall(en) if silent(t)]
    lead=re.match(r'\{(BUF|DAY)\}(?!$)',body)          # byte in front of the text that looks like a command: kept as it is
    if lead and lead[0] not in en: en=lead[0]+en
    pre='';post=''
    for m in TOK.finditer(body):
        if silent(m[0]) and m[0] not in have:
            before=TOK.sub('',body[:m.start()]).strip('　/|\\')
            before2=[t for t in TOK.findall(body[:m.start()]) if not silent(t)]
            if not before and not before2: pre+=m[0]
            elif not TOK.sub('',body[m.end():]).strip('　') : post+=m[0]
            else: return None,'token %s is in the middle: place it by hand'%m[0]
    return pre+en+post+end,None
def check(ja,en):
    P=[]
    a=collections.Counter(t for t in TOK.findall(ja)); b=collections.Counter(t for t in TOK.findall(en))
    vis=lambda c:{t for t in c if not silent(t)}
    if vis(a)!=vis(b): P.append('tokens -%s +%s'%(sorted(vis(a)-vis(b)),sorted(vis(b)-vis(a))))
    if {t:n for t,n in a.items() if silent(t)}!={t:n for t,n in b.items() if silent(t)}: P.append('commands')
    e=names(en,False)
    rest=SPRE.sub('',en)
    if '@' in rest: P.append('unknown Pokémon '+rest[rest.index('@'):][:20])
    for m in re.findall(r'\[([^\]]+)\]',en):
        if m not in MVE: P.append('unknown move '+m)
    plain=TOK.sub('',e)
    if not ALLOWED.match(plain): P.append('chars %r'%sorted(set(re.sub(r"[A-Za-z0-9é .,!?'\"\-:;()/%&+*♂♀¥×|\\^]",'',plain))))
    return P
def capacity(ja,en):
    """pages whose English needs more rows than the Japanese page shows"""
    out=[]
    jp=ENDS.sub('',ja).split('|'); ep=ENDS.sub('',en).split('|')
    if len(jp)!=len(ep): out.append('pages %d for %d'%(len(ep),len(jp)))
    for j,e in zip(jp,ep):
        rows=1+j.count('/')+j.count('\\')+j.count('^')
        for loc in(False,True):
            n=len(wrap(names(e,loc)))
            if n>max(4,2*rows,4+2*e.count('\\')): out.append('%d rows for %d: %s'%(n,max(4,2*rows),e[:40])); break
    return out
if __name__=='__main__':
    p=os.path.join(R,'script/pokemon/text.json'); rows=json.load(open(p)); by={r['id']:r for r in rows}
    T={};bad=0;cap=0
    for f in sorted(glob.glob(os.path.join(R,'translations/pokemon/t*.txt'))):
        for n,l in enumerate(open(f).read().split('\n')):
            if not l or l[0]=='#': continue
            k,v=l.split('=',1); k=int(k)
            if k in T: print('twice',k)
            T[k]=v; r=by[k]; en,err=complete(r['ja'],norm(v))
            P=[err] if err else check(r['ja'],en)
            if P: bad+=1; print(k,'; '.join(P),'|',r['ja'][:80])
            else: r['en']=en
            for q in capacity(r['ja'],norm(v)):
                cap+=1
                if '-v' in sys.argv: print('CAP',k,q)
    with open(p,'w') as f: f.write('[\n'+',\n'.join(json.dumps(r,ensure_ascii=False) for r in rows)+'\n]\n')
    J=sum(len(re.sub('[　/|\\\\]','',ENDS.sub('',by[k]['ja']))) for k in T); E=sum(len(names(T[k],False)) for k in T)
    print(len(T),'translated of',len(rows),'| problems',bad,'| capacity notes',cap,'| letters per kana %.2f'%(E/max(J,1)))
