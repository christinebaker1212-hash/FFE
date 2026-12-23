"""Pair the English name lists with the Japanese tables of the ROMs, check them, and write
script/pokemon/names.json (used by the build) and docs/glossary-pokemon.md.
  python3 tools/pm/glossary.py"""
import sys,os,json
H=os.path.dirname(os.path.abspath(__file__)); R=os.path.join(H,'../..')
sys.path[:0]=[H,os.path.join(R,'translations/pokemon')]
from dump import *; import names as N, names_localized as L
R=os.path.join(H,'../..')
kv=lambda s:[tuple(p.split('=',1)) for p in s.split('|')]
T={}
sp=[s for _,s in fixed('gold',0x53a09,251,5)]
assert len(N.POKEMON)==251,len(N.POKEMON)
T['pokemon']=list(zip(sp,N.POKEMON))+[('けつばん','Missing No.')]
mv=[s for _,s in __import__('dump').names('gold',0x4163e,251)]
assert len(N.MOVES)==251,len(N.MOVES)
assert len(L.POKEMON)==251 and len(L.MOVES)==251,(len(L.POKEMON),len(L.MOVES))
T['moves']=[(a.strip('　'),b) for a,b in zip(mv,N.MOVES)]
it=[s for _,s in __import__('dump').names('red',0x433f,100)]
assert len(N.ITEMS1)==100,len(N.ITEMS1)
d=dict(zip(it,N.ITEMS1)); d.update(kv(N.ITEMS2)); T['items']=list(d.items())
for g,o in (('gold',0x7293),('crystal',0x70fa)):
    for _,s in __import__('dump').names(g,o,256):
        if s not in d and 'マシン' not in s and '<' not in s: print('no English for item',g,s)
cl=[s for _,s in __import__('dump').names('red',0x39d1c,47)]
assert len(N.CLASSES1)==47,len(N.CLASSES1)
T['classes']=list(dict(zip(cl,N.CLASSES1)).items())
T['types']=kv(N.TYPES); T['places']=kv(N.PLACES); T['people']=kv(N.PEOPLE)
for k in T:
    for a,b in T[k]:
        if len(b)>18: print('long:',k,a,b,len(b))
json.dump(T,open(os.path.join(R,'script/pokemon/names.json'),'w'),ensure_ascii=False,indent=0)
T['pokemon_localized']=list(zip(sp,L.POKEMON))+[('けつばん','Missing No.')]
T['moves_localized']=[(a.strip('　'),b) for a,b in zip(mv,L.MOVES)]
json.dump(T,open(os.path.join(R,'script/pokemon/names.json'),'w'),ensure_ascii=False,indent=0)
head=open(os.path.join(R,'translations/pokemon/glossary_head.md')).read()
out=head
TITLE=dict(pokemon='Pokémon',moves='Moves (わざ)',items='Items (どうぐ)',classes='Trainer classes',types='Types',places='Places',people='People and organisations')
for k in TITLE:
    if k in('pokemon','moves'):
        out+='\n## %s\n| Japanese | From the Japanese | Localized |\n|---|---|---|\n'%TITLE[k]
        out+=''.join('| %s | %s | %s |\n'%(a,b,c) for (a,b),(_,c) in zip(T[k],T[k+'_localized']))
    else: out+='\n## %s\n'%TITLE[k]+'; '.join('%s = %s'%(a,b.replace('@','')) for a,b in T[k])+'\n'
open(os.path.join(R,'docs/glossary-pokemon.md'),'w').write(out)
