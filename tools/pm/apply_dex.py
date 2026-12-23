"""Put translations/pokemon/d*.txt (id=English) and dcat.txt (Japanese=English) into script/pokemon/dex.json."""
import sys,os,json,glob,re
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import apply as A
ROWS=8
def rows_needed(en): return max(len(A.wrap(A.names(en,l))) for l in(0,1))
if __name__=='__main__':
    p=os.path.join(A.R,'script/pokemon/dex.json'); R=json.load(open(p)); by={r['id']:r for r in R}
    cat=dict(l.split('=',1) for l in open(os.path.join(A.R,'translations/pokemon/dcat.txt')).read().split('\n') if l)
    for f in sorted(glob.glob(os.path.join(A.R,'translations/pokemon/d[0-9]*.txt'))):
        for l in open(f).read().split('\n'):
            if l: k,v=l.split('=',1); by[int(k)]['en']=v
    import collections; C=collections.Counter(); bad=0
    for r in R:
        if r['kind']=='cat': r['en']=cat.get(r['ja'],'')
        if not r['en']: bad+=1; print('missing',r['id'],r['ja']); continue
        for m in A.check(r['ja'],r['en']): bad+=1; print(r['id'],m)
        if r['kind']=='cat': 
            if len(r['en'])>18: print('long',r['en'])
        else:
            n=rows_needed(r['en']); C[n]+=1
            if '-v' in sys.argv and n>6: print(n,r['id'],r['en'])
    open(p,'w').write('[\n'+',\n'.join(json.dumps(r,ensure_ascii=False) for r in R)+'\n]\n')
    print(len(R),'rows, problems',bad,'| rows needed',sorted(C.items()))
