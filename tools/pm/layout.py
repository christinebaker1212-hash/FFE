"""Apply a list of code changes written for one game (the reference) to it and its sister games."""
import re,os,asm,sig
def syntax(i):
    """disassembly notation (hexadecimal without prefix) -> assembler"""
    i=i.strip()
    if re.match(r'db( [0-9a-f]{2})+$',i): return 'db '+','.join('$'+x for x in i.split()[1:])
    if re.match(r'(add|sbc|adc) hl,(bc|de|hl|sp)$',i) or i.startswith(('db ','dw ','.')) or i.endswith(':'): return i
    i=re.sub(r'\[([0-9a-f]{4})\]',r'[$\1]',i)
    i=re.sub(r'(?<=,)([0-9a-f]{4}|[0-9a-f]{2})$',r'$\1',i)
    i=re.sub(r'^(call|jp|jr|sub|and|xor|or|cp|add|adc|sbc) ([0-9a-f]{4}|[0-9a-f]{2})$',lambda m:m[1]+' $'+m[2],i)
    i=re.sub(r'^(sub|and|xor|or|cp) (\$[0-9a-f]{2})$',r'\1 a,\2',i)
    return i
class Layout:
    def __init__(s,build,path):
        s.b=build; s.map={}; s.warn=[]; s.err=[]
        s.helps={}; s.items=[]; cur=None
        for n,l in enumerate(open(path),1):
            l=l.split('#')[0].rstrip()
            if cur is not None:
                if l.strip()=='end': cur=None
                elif l.strip(): cur.append(l)
                continue
            if not l.strip(): continue
            m=re.match(r'\{([\w,]+)\} (?=help)',l)
            if m: l=l[m.end():]
            t=l.split(); own_asm=None
            if t[1]=='asm' and t[0][0]=='{': own_asm=build.game in t[0][1:-1].split(','); t=t[1:]
            if m and build.game not in m[1].split(','): cur=[]; continue
            if len(t)==4 and t[1]=='map':          # {game} map ADDRESS ITS_ADDRESS: when the code does not show it
                if build.game in t[0][1:-1].split(','): s.map[int(t[2],16)]=int(t[3],16)
                continue
            if t[0]=='help': cur=[]; s.helps[t[2]]=(int(t[1],16),cur); s.own=getattr(s,'own',set())|({t[2]} if m and m[1]=='crystal' else set())      # {crystal} help: its own addresses
            elif t[0]=='asm':          # {crystal} asm: its own addresses
                cur=[]
                if own_asm is not False: s.items.append((n,'ownasm' if own_asm else 'asm',t[1],t[2],cur))
            elif t[0]=='pos' or t[0][0]=='{' and t[1]=='pos':          # {games} pos BANK:ADDRESS ROW COLUMN [row column before]: place of the string drawn by the call there
                g=t[0][1:-1].split(',') if t[0][0]=='{' else ['gold','silver']; t=t[t.index('pos'):]
                if build.game in g: s.place_string(n,t[1],int(t[2]),int(t[3]))
            elif t[0]=='tmpl': s.b.window(*[int(v,16) for v in t[1:]])
            elif t[0]=='raw' and len(t)>5 and s.b.game not in t[5].split(','): pass
            elif t[0]=='raw': s.items.append((n,'raw',t[1],t[2],t[4]))
            else:
                m=re.match(r'(?:\{([\w,]+)\} )?(\S+) (.*?) => (.*)$',l); assert m,(n,l)
                if m[1] and build.game not in m[1].split(','): continue
                s.items.append((n,'own' if m[1] and 'red' not in m[1].split(',') else 'code',m[2],m[3],m[4]))
    def place_string(s,n,a,row,col):
        b,x=(int(v,16) for v in a.split(':')); B=s.b; scr=0xc4a0 if B.game=='crystal' else 0xc3a0; o=b*0x4000+x-0x4000 if b else x
        for i in range(o-3,o-24,-1):
            v=B.src[i+1]|B.src[i+2]<<8
            if B.src[i] in(0x21,) and scr<=v<scr+360: break
        else: assert 0,('pos: no place',n,a)
        v=scr+20*row+col; B.put(i+1,bytes([v&255,v>>8]),'pos %d'%n)
    def place(s,a,n=24):
        b,x=(int(v,16) for v in a.split(':')); return b,x
    def ins(s,text,pc,defs):
        """list of (bytes, operand address or None)"""
        out=[]
        for i in text.split(';'):
            c,_=asm.assemble(syntax(i),pc,defs); op=c[0]
            out.append((bytes(c),len(c)==3 and op!=0xcb)); pc+=len(c)
        return out
    def variant(s,text):
        """`ld b,x ; ld c,y` written as one instruction"""
        return re.sub(r'ld b,([0-9a-f]{2}) ; ld c,([0-9a-f]{2})',r'ld bc,\1\2',text)
    def search(s,text,b,x,dummy):
        """the instructions anywhere in the ROM, screen addresses and numbers as they are written"""
        p=b''
        for (c,wide),i in zip(s.ins(text,x,dummy),text.split(';')):
            v=c[1]|c[2]<<8 if wide else 0
            if wide and not(0xc3a0<=v<0xc508) and not re.match(r'\s*ld bc',i): p+=re.escape(c[:1])+b'..'
            else: p+=re.escape(c)
        r=[m.start() for m in re.finditer(b'(?s)(?='+p+b')',s.b.src) if (m.start()<0x4000)==(b==0)]
        k=[q for q in r if q>>14==b]
        return k if len(k)==1 else r
    def run(s):
        """changes in place; returns helper sources to be placed"""
        B=s.b; todo=[]
        for it in s.items:
            n,kind,a=it[:3]; b,x=s.place(a)
            try:
                if kind=='raw':
                    old=bytes.fromhex(it[3]); r=[i for i in range(len(B.src)) if B.src.startswith(old,i)] if B.game not in('red','gold') else [b*0x4000+(x&0x3fff) if b else x]
                    r=[i for i in r if i//0x4000==b or len(r)==1]; assert len(r)==1,('raw',len(r)); B.put(r[0],bytes.fromhex(it[4]),'layout %d'%n,old); continue
                dummy={k:0x4000 for k in s.helps}
                if kind=='ownasm':
                    o=b*0x4000-0x4000+x; todo.append((n,o,'\n'.join(syntax(l) for l in it[4]),s.place(it[3])[1]-x)); s.raw=getattr(s,'raw',set())|{n}; continue
                if kind=='asm':
                    b2,y=s.place(it[3]); room=y-x
                    try: o=B.find(b,x,24)
                    except AssertionError:
                        r=[m.start()+b*0x4000 for m in re.finditer(re.escape(B.ref[b*0x4000+x-0x4000:][:room]),B.src[b*0x4000:b*0x4000+0x4000])] if b else []      # a table that is there in the same bank
                        if len(r)!=1: raise
                        o=r[0]
                    todo.append((n,o,'\n'.join(syntax(l) for l in it[4]),room)); continue
                oldt,newt=it[3:5]; old=s.ins(oldt,x,dummy); size=sum(len(c) for c,_ in old)
                if kind=='own':      # written for this game alone
                    o=x if b==0 else b*0x4000-0x4000+x; new=b''.join(c for c,_ in old); assert B.src[o:o+size]==new,'%s, not %s'%(B.src[o:o+size].hex(),new.hex())
                    todo.append((n,o,(newt,x,None,size),None)); continue
                try: o=B.locate(b,x,size)
                except AssertionError as e:
                    for f in(str,s.variant):
                        oldt,newt=f(it[3]),f(it[4]); old=s.ins(oldt,x,dummy); size=sum(len(c) for c,_ in old)
                        r=s.search(oldt,b,x,dummy)
                        if len(r)==1: break
                    assert len(r)==1,'%s ; %s'%(e,[hex(q) for q in r[:9]]); o=r[0]
                p=o; mp={}
                for c,wide in old:
                    t=B.src[p:p+len(c)]
                    if s.b.game=='crystal' and wide and 0xc3a0<=(c[1]|c[2]<<8)<0xc508: c=bytes([c[0],c[1],c[2]+1])
                    if t!=c:
                        v=c[1]|c[2]<<8 if wide else 0; w=t[1]|t[2]<<8 if wide else 0
                        assert wide and t[0]==c[0] and not 0xc3a0<=v<0xc508,'%s: found %s at %x, not %s'%(oldt,t.hex(),p,c.hex())
                        if s.map.setdefault(v,w)!=w: s.warn.append('line %d: %04x is %04x and %04x'%(n,v,s.map[v],w))
                        mp[v]=w
                    elif wide:
                        v=c[1]|c[2]<<8; s.map.setdefault(v,v); mp[v]=v
                    p+=len(c)
                todo.append((n,o,(newt,x,mp,size),None))
            except AssertionError as e: s.err.append('layout line %d: %s'%(n,e))
        s.todo=todo
        assert not s.err,'\n'.join(s.err)
    def operand(s,v,mp={}):
        if 0xc3a0<=v<0xc508 and s.b.game=='crystal': return v+0x100
        if 0xc3a0<=v<0xc508 or v<0x100 or v>=0xff80 or 0x8000<=v<0xa000: return v
        if v in mp: return mp[v]
        if v in s.map: return s.map[v]
        if s.b.game in('red','gold'): return v
        k=None
        if 0x4000<=v<0x8000 and s.b.game!='red':       # a routine of the same bank: by its own code
            r=[]
            for n in(24,16,12):
                r=sig.find(s.b.ref,s.b.src,s.bank,v,n); r=[x for x in r if x>>14==s.bank]
                if r: break
            if len(r)==1: k=0x4000+r[0]%0x4000
        if k is None: k=s.b.operand(v)
        if k is None:            # nothing in the ROM points there: a place within a routine of the same bank
            for n in(24,16,12,9):
                try: o=s.b.locate(s.bank if v>=0x4000 else 0,v,n); k=0x4000+o%0x4000 if v>=0x4000 else o; break
                except AssertionError: pass
            else: raise AssertionError('no address for %02x:%04x'%(s.bank,v))
        s.map[v]=k; return k
    def fix(s,src,mp={}):
        src=re.sub(r'\[(\w+):(\w+)\]',lambda m:'%d'%(0x4000+s.b.locate(int(m[1],16),int(m[2],16),20)%0x4000 if int(m[1],16) else s.b.locate(0,int(m[2],16),20)),src)
        def one(l):
            if re.match(r'\s*(ld|call|jp)\b',l) and not re.match(r'\s*ld bc,\$(?:[01]|c107|c807)',l): return re.sub(r'\$([0-9a-f]{4})',lambda m:'$%04x'%s.operand(int(m[1],16),mp),l)
            return l
        return '\n'.join(one(l) for l in src.split('\n'))
    def finish(s):
        B=s.b; defs=dict(B.defs)
        src={}; blocks=[]
        for k,(b,lines) in s.helps.items():
            t='\n'.join(re.sub(r'\[(\w+):(\w+)\]',lambda m:'['+m[1]+'~'+m[2]+']',l) if 0 else l for l in lines)
            src[k]='\n'.join(l if '[' in l and re.search(r'\[\w+:\w+\]',l) else syntax(l) for l in lines)
        for n,o,what,room in s.todo:          # new versions of whole routines: what is left over is free
            if room is not None:
                s.bank=o>>14
                f=lambda D,n=n,o=o,what=what: asm.assemble(what if n in getattr(s,'raw',()) else s.fix(what),o if o<0x4000 else 0x4000+o%0x4000,D)[0]
                c=f(dict(defs,**{j:0x4000 for j in src})); assert len(c)<=room,(n,len(c),room)
                B.put(o,bytes(room),'layout %d'%n); B.free(o+len(c),room-len(c)); blocks.append((o,f,len(c),n))
        used=' '.join(str(t[2]) for t in s.todo)+' '.join(src.values())
        for k in src:
            if not re.search(r'\b%s\b'%k,used): continue
            b=s.bank=s.helps[k][0]; t=src[k] if k in s.own else s.fix(src[k]); c,_=asm.assemble(t,0x4000,dict(defs,**{j:0x4000 for j in src}))
            o=B.alloc(b,len(c)); a=o if b==0 else 0x4000+o%0x4000; defs[k]=a; src[k]=(t,a,o,len(c))
        for k,v in src.items():
            if isinstance(v,tuple): c,_=asm.assemble(v[0],v[1],defs); assert len(c)==v[3]; B.put(v[2],c,'helper '+k)
        for o,f,k,n in blocks: s.bank=o>>14; c=f(defs); assert len(c)==k; B.d[o:o+k]=c
        for n,o,what,room in s.todo:
            if room is not None: continue
            text,x,mp,size=what; s.bank=o>>14; out=b''; pc=x
            for i in text.split(';'):
                t=syntax(i)
                if t.split()[0]!='jr' and mp is not None: t=s.fix(t,mp)
                c,_=asm.assemble(t,pc,defs); out+=bytes(c); pc+=len(c)
            assert len(out)==size,'layout line %d: %d bytes for %d'%(n,len(out),size)
            B.put(o,out,'layout %d'%n)
        s.defs=defs
