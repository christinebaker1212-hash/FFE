"""Rebuilds the tables of docs/glossary-ff9.md from the script; the text above "## Speakers" is written by hand."""
import json,os,re,sys
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__))); os.chdir(os.path.dirname(os.path.abspath(__file__))+"/../..")
import tables
R={}
for r in json.load(open('script/ff9/system.json')):
    g,i=r['id'].split(':'); R.setdefault(g,[]).append((r['ja'],r['en']))
sp=json.load(open('script/ff9/speakers.json'))
c=lambda s:re.sub(r'\{[^}]*\}','',s).replace('\n',' ').replace('|','/').strip()
o=[open('docs/glossary-ff9.md').read().split('\n## Speakers')[0].rstrip()+'\n']
def tab(t,rows):
    seen=set(); o.append('\n### %s\n| Japanese | English |\n|---|---|'%t)
    for a,b in rows:
        a,b=c(a),c(b)
        if a and b and (a,b) not in seen: seen.add((a,b)); o.append('| %s | %s |'%(a,b))
o.append('\n## Speakers and people (`script/ff9/speakers.json`)\nEvery name that appears as a speaker line.\n')
tab('Speakers',sp.items())
o.append('\n## Items, abilities, cards and key items (`script/ff9/system.json`)')
for g,t in (('names','Party'),('item','Items and equipment'),('keyitem','Key items'),('abil','Action abilities'),('support','Support abilities'),('cmd','Battle commands'),('card','Cards'),('btlsummon','Summoned beasts'),('choco','Chocograph names'),('config','Config'),('menu','Main menu')): tab(t,R[g])
B=json.load(open('script/ff9/battle.json'))
tab('Enemies and enemy skills (`script/ff9/battle.json`)',sorted({(r['ja'],r['en']) for r in B if len(c(r['ja']))<=16 and '\n' not in r['ja'] and '!' not in r['ja'] and '「' not in r['ja'] and '…' not in r['ja'] and r['en']}))
o.append('\n## Words inserted into messages (`script/ff9/src/tables.txt`)')
for js,es in tables.TAB.items(): tab({41:'Moogles',61:'Places on the world map (pop-ups)',3:'Others',4:'Frogs',5:'Story of the Heroes'}.get(len(js),'?'),zip(js,es))
o.append('\n## Places and labels')
for f,t in (('places','Places (LOCATION box, save files, memory card)'),('labels','Small labels')):
    tab(t,[tuple(l.split(' = ',1)) for l in open('script/ff9/src/%s.txt'%f,encoding='utf-8').read().split('\n') if ' = ' in l and l[0]!='#'])
open('docs/glossary-ff9.md','w').write('\n'.join(o)+'\n')
