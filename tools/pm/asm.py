"""Small SM83 assembler for the engine code (the inverse of gbdis.py).

  code,labels = assemble(source, org, defs)
Syntax: `label:`, `; comment`, instructions as gbdis.py prints them (`cp $50` = `cp a,$50`),
`db`, `dw`, `ds n`, expressions with labels, names in `defs`, + - * / & | ( ) < > (low/high byte).
"""
import re,os,sys
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import gbdis as dis
def _table():
    T={}
    for cb in(0,1):
        for b in range(256):
            if cb: d=[0xcb,b,0,0]
            else:
                if b==0xcb: continue
                d=[b,0x34,0x12,0]
            n,t=dis.one(d,0,0x100)
            if t.startswith('db '): continue
            if cb: T[t]=(bytes(d[:2]),0); continue
            if t.startswith('jr '): k=re.sub(r'\$[0-9a-f]{4}','%r',t); T[k]=(bytes([b]),'r')
            elif t.startswith('rst'): T[t]=(bytes([b]),0)
            elif n==2:
                k=t.replace('$ff34','%h').replace('$34','%n'); T[k]=(bytes([b]),'h' if '%h' in k else 'n')
                if t=='stop': T['stop']=(b'\x10\x00',0)
            elif n==3: T[t.replace('$1234','%w')]=(bytes([b]),'w')
            else: T[t]=(bytes([b]),0)
    return T
T=_table()
PAT=[]
for k,(c,m) in T.items():
    if m: PAT.append((re.compile('^'+re.escape(k).replace('%r','%').replace('%h','%').replace('%n','%').replace('%w','%').replace('%','(.+)')+'$'),c,m))
CC={'c','nc','z','nz'}
def norm(s):
    s=re.sub(r'\s+',' ',s.strip()); s=re.sub(r'\s*,\s*',',',s); s=re.sub(r'\[ *','[',s); s=re.sub(r' *\]',']',s)
    m=re.match(r'^(add|adc|sub|sbc|and|xor|or|cp) ([^,]+)$',s)
    if m: s='%s a,%s'%(m[1],m[2])
    m=re.match(r'^(rr|rl|rrc|rlc) a$',s)
    return s.replace('[hli]','[hl+]').replace('[hld]','[hl-]').replace('jp [hl]','jp hl')
def ev(e,L,pc):
    e=e.replace('$$',str(pc))
    e=re.sub(r'\$([0-9a-fA-F]+)',lambda m:str(int(m[1],16)),e); e=re.sub(r'%([01]+)\b',lambda m:str(int(m[1],2)),e)
    e=re.sub(r"'(.)'",lambda m:str(ord(m[1])),e)
    hi=lo=False
    if e[0]=='<': lo=True; e=e[1:]
    elif e[0]=='>': hi=True; e=e[1:]
    v=eval(e.replace('/','//'),{'__builtins__':{}},L)
    return v&255 if lo else v>>8&255 if hi else v
def encode(s,L,pc,final):
    s=norm(s)
    if s in T and not T[s][1]: return T[s][0]
    cand=[]
    for p,c,m in PAT:
        g=p.match(s)
        if g:
            x=g[1]
            if m!='h' and ('[' in x or ']' in x): continue
            if re.match(r'^(a|b|c|d|e|h|l|af|bc|de|hl|sp|nz|z|nc|hl\+|hl-|nz,.*|z,.*|nc,.*|c,.*)$',x): continue
            if x.startswith('sp+'): continue
            cand.append((c,m,x))
    if not cand: raise SyntaxError('cannot assemble: '+s)
    if len(cand)>1:
        kinds={m for _,m,_ in cand}
        if s.startswith('ldh'): cand=[q for q in cand if q[1]=='h']
        elif s.startswith('ld'): cand=[q for q in cand if q[1]=='w'] or cand
    c,m,x=cand[0]
    if not final and m in 'nh': return c+b'\0'
    if not final: return c+(b'\0' if m=='r' else b'\0\0')
    v=ev(x,L,pc)
    if m=='r':
        r=v-(pc+2)
        if not -128<=r<=127: raise ValueError('jr out of range: %s (%d)'%(s,r))
        return c+bytes([r&255])
    if m=='h':
        if not(0xff00<=v<=0xffff or 0<=v<256): raise ValueError(s)
        return c+bytes([v&255])
    if m=='n':
        if not -128<=v<=255: raise ValueError('byte range: '+s)
        return c+bytes([v&255])
    return c+bytes([v&255,v>>8&255])
def assemble(src,org,defs=()):
    L=dict(defs); lines=[]; scope=''
    for n,l in enumerate(src.split('\n'),1):
        l=re.sub(r";.*$",'',l).rstrip()
        while True:
            m=re.match(r'^\s*(\.?[A-Za-z_]\w*):',l)
            if not m: break
            nm=m[1]
            if nm[0]=='.': nm=scope+'__'+nm[1:]
            else: scope=nm
            lines.append((n,'label',nm,scope)); l=l[m.end():]
        for p in l.split(' : '):
            if p.strip():
                p=re.sub(r'(?<![\w.])\.([A-Za-z_]\w*)',lambda m:scope+'__'+m[1],p.strip())
                m=re.match(r'^(\w+)\s*=\s*(.+)$',p)
                if m and m[1] not in('ld','db','dw'): lines.append((n,'def',(m[1],m[2]),scope))
                else: lines.append((n,'op',p,scope))
    for final in(0,0,1):
        pc=org; out=bytearray()
        for n,k,v,sc in lines:
            try:
                if k=='label':
                    L[v]=pc
                elif k=='def': L[v[0]]=ev(v[1],L,pc)
                else:
                    if v.startswith('db ') or v.startswith('dw '):
                        c=b''
                        for x in v[3:].split(','):
                            q=ev(x.strip(),L,pc) if final else 0
                            c+=bytes([q&255]) if v[1]=='b' else bytes([q&255,q>>8&255])
                    elif v.startswith('ds '): c=bytes(ev(v[3:],L,pc))
                    else: c=encode(v,L,pc,final)
                    out+=c; pc+=len(c)
            except NameError as e:
                if final: raise NameError('line %d: %s'%(n,e))
                if k=='op': raise
            except Exception as e: raise type(e)('line %d: %s: %s'%(n,v,e))
    return bytes(out),{k:v for k,v in L.items()}
if __name__=='__main__':
    # self test: every opcode disassembles and assembles back
    bad=0
    for cb in(0,1):
        for b in range(256):
            d=bytes([0xcb,b,0,0]) if cb else bytes([b,0x34,0x12,0])
            if not cb and b==0xcb: continue
            n,t=dis.one(d,0,0x100)
            if t.startswith('db '): continue
            c,_=assemble(t,0x100)
            if c!=d[:n] and t!='stop': bad+=1; print(t,c.hex(),d[:n].hex())
    print('assembler self test:',bad,'errors')
