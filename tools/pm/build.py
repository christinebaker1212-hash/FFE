"""Build the English version of one of the seven games.

  python3 tools/pm/build.py GAME ja|loc ROMDIR OUTDIR

ja = names translated from the Japanese, loc = localized Pokémon and move names.
The source ROM is read only; the result is written to OUTDIR/GAME-ja.gb(c).
"""
import sys,os,re,json,collections,hashlib
H=os.path.dirname(os.path.abspath(__file__)); R=os.path.join(H,'../..'); sys.path.insert(0,H)
import textlib as T, asm, enc, sig, apply as A
SHA={'red':'ef74c79cded14204ac79e77f4964d9cb25003120','green':'4b97cd44aa3f0dd290bfe7b3ac17b7bd8270897b','blue':'0da501e3e5c51ab8fef55b092dcdd7e6b050e424',
 'yellow':'a40298a8123613ee60cd7aab204d788b8425976e','gold':'a222402235d484ee8e39f3f31bae57cf13daf585','silver':'a11d5ddc26eb826086593f82370b15d16404d33e','crystal':'95127b901bbce2407daf43cce9f45d4c27ef635d'}
PM=lambda *p: os.path.join(R,'script/pokemon',*p)
NAMES=json.load(open(PM('names.json')))
# codes PlaceString hands to the engine
cT,cU,cV,cNOP,cW=0x20,0x21,0x22,0x23,0x25
KIND={'pokemon':0,'moves':1,'items':2,'classes':3,'places':4,'people':5,'types':6,'words':7}
CMD=dict(NL=1,PARA=2,CONT=3,RAM=4,NUM=5,BCD=6,NATIVE=7,PLAYER=8,RIVAL=9,USERC=10,USER=11,TARGETC=12,TARGET=13,AN=14,NBSP=15)
def glyphs():
    """condensed letters: letter -> 8 rows, in two widths"""
    import lettering as L
    M=L.fontfile('medium.txt'); M[' ']=[[False]*3]*8; N=dict(M); N.update({k:v for k,v in L.NARROW.items() if k in M}); return M,N
class Build:
    GLYPHS=glyphs()
    SKIP={657}        # an encyclopedia entry (handled with the others)
    def __init__(s,game,loc,romdir):
        s.game=game; s.loc=loc; s.gen=1 if game in('red','green','blue','yellow') else 2
        s.src=open(os.path.join(romdir,T.GAMES[game]),'rb').read()
        assert hashlib.sha1(s.src).hexdigest()==SHA[game],'not the expected ROM: '+game
        s.ref=open(os.path.join(romdir,T.GAMES['red' if s.gen==1 else 'gold']),'rb').read()
        s.d=bytearray(s.src); s.owner={}; s.log=[]
        s.coder=enc.Coder(enc.load()); s.texts=[]; s.tid={}; s.short=[]; s.pool={}; s.opm={}; s.enat={}
    # ---- places ----
    def find(s,b,a,n=24,loose=False,bank=None,pick=None):
        """offset of the code that is at bank b, address a in the reference game"""
        if s.game in('red','gold'): return sig.off(b,a)
        r=sig.find(s.ref,s.src,b,a,n,loose,bank)
        if pick is not None: return r[pick]
        assert len(r)==1,'%x:%04x: %d places in %s'%(b,a,len(r),s.game)
        return r[0]
    def adr(s,b,a,n=24,**k): return sig.adr(s.find(b,a,n,**k))
    def put(s,o,b,why='',old=None):
        if old is not None: assert s.src[o:o+len(old)]==old,'%x: %s, not %s (%s)'%(o,s.src[o:o+len(old)].hex(),old.hex(),why)
        for i in range(o,o+len(b)):
            assert i not in s.owner,'%x is written twice: %s / %s'%(i,s.owner[i],why)
            s.owner[i]=why
        s.d[o:o+len(b)]=b
    def free(s,o,n):
        """bytes that nothing uses any more: room for helper routines of the same bank"""
        if n>=6: s.pool.setdefault(o>>14,[]).append([o,n])
    def alloc(s,bank,n):
        L=sorted((x for x in s.pool.get(bank,[]) if x[1]>=n),key=lambda x:x[1]); assert L,'no room for %d bytes in bank %x: %s'%(n,bank,s.pool.get(bank))
        x=L[0]; o=x[0]; x[0]+=n; x[1]-=n
        for i in range(o,o+n): del s.owner[i]
        return o
    def locate(s,b,a,size=0):
        """like find, with as much context as is needed to make the place unique"""
        if s.game in('red','gold'): return sig.off(b,a)
        k=(b,a)
        if k in s.opm: return s.opm[k]
        last=None
        for n in [max(size,8)]+[x for x in(12,16,20,24,32,40,56) if x>max(size,8)]:
            r=sig.find(s.ref,s.src,b,a,n); last=r if r else last
            if len(r)==1: s.opm[k]=r[0]; s.__dict__.setdefault('shift',{})[b]=r[0]-sig.off(b,a); return r[0]
            if not r: break
        # several places: the one in the same order behind the last place found
        same=[x for x in last or [] if x>>14==b]
        if len(same)==1: s.opm[k]=same[0]; return same[0]
        q=sig.off(b,a)+s.__dict__.get('shift',{}).get(b,1<<30)
        if q in (last or []): s.opm[k]=q; return q
        raise AssertionError('%x:%04x: %s'%(b,a,[hex(x) for x in last or []]))
    def operand(s,v,bank=None):
        """address of a variable or routine of the reference game in this one, from the code that uses it"""
        if v in s.opm: return s.opm[v]
        votes=collections.Counter(); pat=bytes([v&255,v>>8]); i=s.ref.find(pat)
        while i>0 and sum(votes.values())<12:
            if s.ref[i-1] in(0xfa,0xea,0x21,0x11,0x01,0xcd,0xc3):
                for n in(16,24):
                    p=sig.pattern(s.ref,i-1,n); r=[m.start() for m in re.finditer(b'(?s)(?='+p+b')',s.src)]
                    if len(r)==1: votes[s.w16(r[0]+1)]+=1; break
                    if not r: break
            i=s.ref.find(pat,i+1)
        if not votes: return None
        s.opm[v]=votes.most_common(1)[0][0]; return s.opm[v]
    def w16(s,o): return s.src[o]|s.src[o+1]<<8
    def code(s,o,src,room=None,**defs):
        c,L=asm.assemble(src,sig.adr(o),dict(s.defs,**defs))
        assert room is None or len(c)<=room,'%x: %d bytes for %d'%(o,len(c),room)
        s.put(o,c,'code'); return L
    def helper(s,bank,src,why='helper',**defs):
        """a new routine or table in the padding of a bank -> its address and labels"""
        D=dict(s.defs,**defs); n=len(asm.assemble(src,0x4000,D)[0]); o=s.alloc(bank,n); a=sig.adr(o); c,L=asm.assemble(src,a,D); s.put(o,c,why); return a,L
    def stream(s,en,args={},end=0x57):
        """a text stream of the game that prints an English text"""
        return b'\0'+s.ref2(s.stream_blob(en,args),cT)+bytes([end])
    def streams_at(s,bank,L):
        """equal sized streams in a row -> address of the first"""
        b=b''.join(x.ljust(6,b'\x57') for x in L); o=s.alloc(bank,len(b)); s.put(o,b,'streams'); return sig.adr(o)
    # ---- texts ----
    def text(s,blob):
        """number of a text"""
        if blob not in s.tid:
            while len(s.texts)&255==0x50: s.texts.append(b'\x50')      # an index of 50 would end a string that is copied
            s.tid[blob]=len(s.texts); s.texts.append(blob)
        return s.tid[blob]
    def ref2(s,blob,code):
        n=s.text(blob); return bytes([code,n&255,n>>8])
    def shortref(s,blob,code=cV):
        if len(s.short)==0x50: s.short.append(b'\x50')          # an index of 50 would end a string that is copied
        if blob not in s.short: s.short.append(blob); assert len(s.short)<=256
        return bytes([code,s.short.index(blob)])
    def words(s,t):
        """plain text -> codes; leading and double spaces become hard spaces"""
        t=A.names(t,s.loc); out=b''
        for i,seg in enumerate(re.split(r'( {2,}|^ | $)',t)):
            if i%2: out+=bytes([CMD['NBSP']])*len(seg)
            elif seg: out+=s.coder.text(seg)
        return out
    def menuwords(s,p):
        p=A.names(p,s.loc).replace('_',' ').replace('÷','/'); return b''.join(b'\0\5' if x=='`' else bytes([0,6,int(x[1:-1])]) if x[:1]=='{' else s.words(x) for x in re.split(r'(`|\{\d+\})',p) if x)        # ` = one column of pixels closer (condensed letters)
    def menu(s,t,fit=True):
        """a text for a list or window: / = next line (two rows down), ~ = next row"""
        out=b'' if fit is False else s.fit(t) if fit is True else s.fit(t,*fit)
        for p in re.split(r'([/~])',t):
            if p=='/': out+=b'\x01'
            elif p=='~': out+=b'\0\0'
            elif p: out+=s.menuwords(p)
        return out+b'\x50'
    def rowwidth(s,t,font):
        """columns of pixels of one row in condensed letters; hard spaces are whole columns of the screen"""
        x=0
        for i,seg in enumerate(re.split(r'( {2,}|^ | $)',t)):
            if i%2: x=(x+7)//8*8+8*len(seg)
            else: x+=sum(len(font[c][0])+1 if c!='`' else -1 for c in seg)
        return x-(t[-1:]!=' ')
    def plainrows(s,t):
        t=re.sub(r'<[A-Z]+>','AAAAA',A.names(t,s.loc)).replace('_',' ')
        return [x.replace('÷','/') for x in re.split('[/~]',t)]
    def fit(s,t,cells=None,force=False):
        """how wide the widest row is: letters, and columns of pixels in condensed letters (the engine compares both with the window);
        with `cells` columns of the screen known here: condensed letters if it needs them, `force`: always"""
        R=s.plainrows(t); P=[]              # parts of rows: (text, columns); {n} goes on at column n
        for x in R:
            q=re.split(r'\{(\d+)\}',x); c=[0]+[int(v) for v in q[1::2]]+[cells or 0]
            assert len(q)==1 or cells,t
            P+=[(a,c[i+1]-c[i],i<len(q)//2) for i,a in enumerate(q[::2])]
        if any(c not in s.GLYPHS[0] and c!='`' for x,_,_ in P for c in x): assert not cells,t; return b''
        n=lambda x: len(x.replace('`',''))
        W=[[s.rowwidth(x,F) for x,_,_ in P] for F in s.GLYPHS]
        if cells:
            for (x,c,more),w in zip(P,W[1]): assert w<=8*c-more,(t,x,'has %d columns of pixels, room for %d'%(w,8*c))
            if not force and all(n(x)+more<=c for x,c,more in P): return b''
            return bytes([0,4,99,1 if all(w<=8*c-2*more for (x,c,more),w in zip(P,W[0])) else 255])
        m=min(max(W[0]),255); l=max(n(x) for x,_,_ in P)
        if force: return bytes([0,4,99,m])
        return b'' if l<4 else bytes([0,4,min(l,98),m])
    def squeeze(s,t,room):
        """` between letters that stay apart when they are one column of pixels closer, until the text fits"""
        def ok(a,b,near):
            for F in s.GLYPHS:
                p,q=F[a],F[b]; n=len(p[0])
                for y in range(8):
                    for z in range(y-near,y+near+1):
                        if 0<=z<8 and any(p[z]) and any(q[y]) and n-max(i for i,v in enumerate(p[z]) if v)+q[y].index(True)<2: return False
            return True
        for near in(1,0):             # letters that touch corner to corner only if it is needed
            i=1
            while i<len(t) and s.rowwidth(t,s.GLYPHS[1])>room:
                if '`' not in t[i-1:i+1] and (t[i-1]==' ' or t[i]==' ' and near==0 or t[i]!=' ' and t[i-1]!=' ' and ok(t[i-1],t[i],near)): t=t[:i]+'`'+t[i:]; i+=1
                i+=1
        return t
    def rows(s,ja):
        """translations/pokemon/menufit.txt: Japanese -> (columns, always condensed, other wording)"""
        if not hasattr(s,'fits'):
            s.fits={}
            for l in open(os.path.join(R,'translations/pokemon/menufit.txt'),encoding='utf-8'):
                l=l.rstrip('\n')
                if not l or l[0]=='#': continue
                a,b=l.split('\t',1); b,_,en=b.partition('='); m=re.match(r'(\d*)(!?)( .*)?$',b.strip()); g=(m[3] or '').split()
                if g and s.game not in g: continue
                s.fits[a]=(int(m[1] or 0),bool(m[2]),en or None)
        return s.fits.get(ja)
    def condensed(s):
        """the letters 7f-ff in both widths: eight rows each, the width in the lowest bits of the first"""
        out=b''
        for F in s.GLYPHS:
            for c in range(0x7f,0x100):
                g=F.get(enc.CHAR.get(c),[[False]*2]*8); assert len(g)==8 and len(g[0])<=5
                b=[sum(v<<7-x for x,v in enumerate(r)) for r in g]; b[0]|=len(g[0])+1; out+=bytes(b)
        assert len(out)==2064; return out
    def stream_blob(s,en,args,ram=None):
        """English of a stream (with tokens) -> codes for the engine"""
        out=bytearray(); pos=0
        en=en.replace('{LOW}','')
        if en[:1]==' ' and en[1:2]!=' ': out+=s.coder.text(' '); en=en[1:]      # goes on behind another text: may break there
        toks=re.split(r'(\{[A-Z0-9]+\}|<[A-Z]+>|[|/\\^])',en); start=True
        for k,t in enumerate(toks):
            if not t: continue
            if t=='|': out.append(2); start=True; continue
            if t=='/': out.append(1); start=True; continue
            if t=='\\':          # wait for a button; within a sentence the line goes on where it is
                b=re.sub(r'\{(?!RAM|NUM|BCD|BUF|DAY)[A-Z0-9]+\}','',''.join(x for x in toks[:k] if x)).rstrip(' ")')
                if b[-1:] in '.!?:|/\\' or toks[k+1:k+2] and toks[k+1][:1]==' ' or not ''.join(toks[k+1:]).strip(): out.append(3)
                else: out+=b'\0\3'+s.coder.text(' ')
                start=False; continue
            if t=='^': out+=b'\0\1'; continue
            if t[0]=='<':
                n=t[1:-1]
                if n in('USER','TARGET'): out.append(CMD[n+('C' if s.sentence(toks,k) else '')])
                elif n in CMD: out.append(CMD[n])
                else: out+=s.ext(n)
                start=False; continue
            if t[0]=='{':
                n=re.match(r'\{(SFX[0-9A-F]{2}|[A-Z]+)',t)[1]
                if n in('RAM','NUM','BCD'): out.append(CMD[n]); out+=bytes.fromhex(args[t[1:-1]]); start=False
                elif n in('BUF','DAY'): out+=s.ext(n,args.get(t[1:-1])); start=False
                else:
                    c=next(c for c,v in T.cmds(s.game).items() if v[0]==n)
                    raw=bytes([c])+bytes.fromhex(args.get(t[1:-1],''))+b'\x50'
                    out+=bytes([7,len(raw)])+raw
                continue
            nxt=toks[k+1] if k+1<len(toks) else ''
            m=re.search(r'(?:^|(?<=[ "]))([aA]) $',t)
            if m and (nxt[:4] in('{RAM','{BUF')):
                out+=s.wordsin(t[:m.start()],start); out+=bytes([CMD['AN']]) if m[1]=='a' else b'\0\x02'
            else: out+=s.wordsin(t,start)
            start=False
        return bytes(out)+b'\x50'
    def wordsin(s,t,start):
        """like words, but single spaces beside an inserted name are ordinary ones"""
        if t==' ' and not start: return s.coder.text(' ')
        a=b=b''
        if not start and t[:1]==' ' and t[1:2]!=' ': a=s.coder.text(' '); t=t[1:]
        if len(t)>1 and t[-1]==' ' and t[-2]!=' ': b=s.coder.text(' '); t=t[:-1]
        return a+s.words(t)+b
    def sentence(s,toks,k):
        b=''.join(x for x in toks[:k] if x and x[0] not in '{').rstrip(' "')
        return not b or b[-1] in '.!?|:'
    def ext(s,n,arg=None): raise KeyError(n)
    # ---- streams ----
    def edge(s,o):
        """commands in front of the first text that stay as they are -> (offset of the text, tokens)"""
        M=T.cmds(s.game); z=o; cnt={}; toks=[]
        while s.src[z] in M and M[s.src[z]][0] not in('RAM','NUM','BCD','MOVE','BOX'):
            n,l=M[s.src[z]]; cnt[n]=cnt.get(n,0)+1; toks.append('{'+n+(str(cnt[n]) if cnt[n]>1 else '')+'}'); z+=1+l
        return z,toks
    def streams(s):
        rows=json.load(open(PM('text.json'))); ivs=[]
        for r in rows:
            if not r['en'] or r['ja'].endswith('<DEX>') or r['id'] in s.SKIP: continue
            for h in r['where'].get(s.game,[]):
                o=int(h,16); st=T.stream(s.src,o,s.game); assert st and st['ja']==r['ja'],(r['id'],h)
                ivs.append((o,o+st['len'],r['id'],st,r['en']))
        ivs.sort(); E=0
        for k,(o,e,i,st,en) in enumerate(ivs):
            if k+1<len(ivs) and o<ivs[k+1][0]<e and ivs[k+1][1]==e: e=ivs[k+1][0]     # the game also enters this text in the middle
            if o<E: s.log.append('overlap: row %d at %x'%(i,o)); continue
            E=e
            z,toks=s.edge(o) if i not in s.LEADS else (o,[]); lead=''.join(toks)
            if s.src[z]!=0 or not en.startswith(lead):
                # the first text command is not directly behind them, or the English moves them
                z=o; lead=''
            en,z=s.leading(i,en,z,st['args'],lead) if s.gen==2 else (en,z)
            body=en[len(lead):]; m=A.ENDS.search(body); end=m[1] if m else ''; body=body[:m.start()] if m else body
            if s.gen==2 and i in s.LOWER: body='/'+body
            blob=s.stream_blob(body,st['args'])
            ref=b'\0'+s.ref2(blob,cT); room=e-z
            if end in('<DONE>','<PROMPT>'):
                if room<5: ref=b'\0'+s.shortref(blob,cW)
                b=ref+bytes([0x57 if end=='<DONE>' else 0x58])
            elif end=='{ASM}':
                b=ref+b'\x50'; p=room-len(b)
                if p==1 or p==-1: b=b'\0'+s.shortref(blob,cW)+b'\x50'; p=room-len(b)
                if p%2 and p>=3: b+=bytes([0,cNOP,0x50]); p-=3
                assert p>=0 and p%2==0,('no room',i,hex(o),room)
                b+=b'\0\x50'*(p//2)
            else: b=ref+b'\x50\x50'
            if len(b)>room: s.log.append('SHORT: row %d at %x: %d bytes: %s'%(i,o,room,en[:40])); continue
            s.put(z,b+bytes(room-len(b)),'row %d'%i); s.free(z+len(b),room-len(b))
    # texts whose first words stand in a command before them: what stands there, and the English with them
    LEADS={3020:('003fca4f50','<ENEMY> is about to send out {RAM}.|<PLAYER>, will you change Pokémon, too?<DONE>'),7042:('003fca4f5001....','<ENEMY> sent out {RAM9}!<DONE>'),
           3068:('005aca4f5001....','<USER> learned {RAM9}!<PROMPT>'),6386:('0052ca5005','<PLAYER> got on the {RAM}!<PROMPT>')}
    def leading(s,i,en,z,args,lead):
        if i in s.LEADS:
            p,t=s.LEADS[i]; n=len(p)//2; q=s.src[z-n:z]
            if re.fullmatch(p,q.hex()):
                if n==8: args['RAM9']=q[6:].hex()
                return t,z-n
        elif en[:1]==' ' and not lead and s.src[z]==0:
            q=s.src[z-5:z]
            if q[2]==1 and q[1] in(0x57,0x58) and 0xc0<=q[4]<0xe0: args['RAM9']=q[3:].hex(); return '{RAM9}'+en,z-3
            if q[1]==9 and q[0] in(0x57,0x58) and 0xc0<=q[3]<0xe0: args['NUM9']=q[2:].hex(); return '{NUM9}'+en,z-4
        return en,z
    # ---- the engine ----
    def name_tables(s,org):
        """lists of names: a table of tables, the tables and the names"""
        L=s.name_lists(); tab=bytearray(16); data=bytearray(); memo={}
        ptr={}; o=0x4000; assert org+16+sum(2*len(x) for x in L)<=0x8000
        pt=bytearray()
        for k,x in enumerate(L):
            a=org+16+len(pt); tab[2*k:2*k+2]=bytes([a&255,a>>8])
            for n in x:
                if n not in memo: memo[n]=o+len(data); data+=s.menu(n) if '~' in n else s.name(n,k)
                a2=memo[n]; pt+=bytes([a2&255,a2>>8])
        return bytes(tab+pt),bytes(data)
    def name(s,n,k):
        """an entry of a name list; the longest names of moves are set closer, so that they fit seven columns"""
        t=A.names(n,s.loc)
        if k==KIND['moves']:
            t=s.squeeze(t,56); w=s.rowwidth(t,s.GLYPHS[1])
            if w>56: s.log.append('move name of %d columns of pixels: %s'%(w,t))
        f=s.fit(t)
        if k in(0,1,2) and t: m=s.rowwidth(t.replace('_',' ').replace('÷','/'),s.GLYPHS[0]); f=bytes([0,4,0x80|len(t.replace('`','')),m])
        return f+s.menuwords(t)+b'\x50'
    def nametoken(s,kind,i,size=5):
        """what a name list of the game holds instead of the letters"""
        c=0x10+KIND[kind]
        return bytes([c+8,i^255]) if i==0x50 else bytes([c,i])
    def strings(s): return []
    def layout(s):
        """write the texts and the engine into the new banks"""
        fonts=s.text(s.condensed()); nshort=len(s.texts); alltexts=s.texts+s.short
        first=s.first; eng=first; idx=first+1; names=first+2+(len(alltexts)>0x1400); tb=names+1; assert len(alltexts)<=0x2800
        need=(tb+sum(map(len,alltexts))//0x3f00+2)*0x4000; size=0x8000
        while size<need: size*=2
        if size>len(s.d): s.d+=bytes(size-len(s.d))
        s.size=len(s.d); index=bytearray(); bank=tb; pos=0
        for t in alltexts:
            if pos+len(t)>0x4000: bank+=1; pos=0
            o=bank*0x4000+pos; s.put(o,t,'text'); index+=bytes([(0x4000+pos)&255,(0x4000+pos)>>8,bank]); pos+=len(t)
        s.put(idx*0x4000,index[:0x3c00],'index'); s.put((idx+1)*0x4000,index[0x3c00:],'index'); s.last=bank
        src=open(os.path.join(H,'engine.asm')).read()+s.engine_extra()
        D=dict(s.defs,ENGINEBANK=eng,NAMEBANK=names,INDEXBANK=idx,INDEX=0x4000,SHORTBASE=nshort,cT=cT,cU=cU,cV=cV,cW=cW,cSNL=0x24,cHYPHEN=enc.CODE['-'],
               cA=0x80,cE=0x84,cI=0x88,cO=0x8e,cUU=0x94)
        D.update(LENTAB=0x4a00,EXPLO=0x4b00,EXPHI=0x4c00,NAMETABS=0x5000,POOL=0xc1,POOLN=33,FONTS=fonts)
        words=s.engine_strings(); w=b''; ws={}
        code,L=asm.assemble(src,0x4000,dict(D,**{k:0 for k in words},EXTSTR=0,OLDWORDS=0)); s.labels=L; words=s.engine_strings()
        o=0x4000+len(code)
        for k,t in words.items(): ws[k]=o+len(w); w+=(t if isinstance(t,bytes) else s.words(t)+b'\x50')
        ext=b''.join(bytes([ws[k]&255,ws[k]>>8]) for k in s.extstr); EXT=o+len(w)
        old=b''.join(bytes([c,ws[k]&255,ws[k]>>8]) for c,k in s.oldwords.items())+b'\0'
        D.update(ws,EXTSTR=EXT,OLDWORDS=EXT+len(ext))
        code,L=asm.assemble(src,0x4000,D); full=code+w+ext+old
        assert len(full)<=0xa00,len(full)
        tabs=s.coder.tables(0x4a00); assert 0x4a00+len(tabs)<=0x5000,hex(len(tabs))
        nt,nd=s.name_tables(0x5000); assert 0x5000+len(nt)<=0x8000 and len(nd)<=0x4000,(hex(len(nt)),hex(len(nd)))
        s.put(eng*0x4000,full,'engine'); s.put(eng*0x4000+0xa00,tabs,'tables'); s.put(eng*0x4000+0x1000,nt,'names'); s.put(names*0x4000,nd,'names')
        s.log.append('engine %d bytes, tables %d, names %d, %d texts, last bank %02x of %02x'%(len(full),len(tabs),len(nt)+len(nd),len(alltexts),bank,s.size//0x4000-1))
    def header(s):
        n=0; k=len(s.d)
        while 0x8000<<n<k: n+=1
        s.d[0x148]=n; s.d[0x147]=s.cart
        s.d[0x14d]=(-sum(s.d[0x134:0x14d])-25)&255
        s.d[0x14e]=s.d[0x14f]=0; c=sum(s.d)&0xffff; s.d[0x14e]=c>>8; s.d[0x14f]=c&255
    def run(s):
        s.setup(); s.streams(); s.patches(); s.layout(); s.header(); return bytes(s.d)
def make(game,loc,romdir):
    if game in('red','green','blue','yellow'): import gen1; return gen1.Gen1(game,loc,romdir)
    import gen2; return gen2.Gen2(game,loc,romdir)
if __name__=='__main__':
    game,v,romdir,out=sys.argv[1:5]; b=make(game,v=='loc',romdir); d=b.run()
    os.makedirs(out,exist_ok=True); p=os.path.join(out,'%s-%s.%s'%(game,v,T.GAMES[game].split('.')[1])); open(p,'wb').write(d)
    json.dump({'%x'%k:v for k,v in sorted(getattr(b,'enat',{}).items())},open(os.path.join(out,'%s-%s.strings.json'%(game,v)),'w'),ensure_ascii=False,indent=0)
    print('\n'.join(b.log)); print(p,len(d),hashlib.sha1(d).hexdigest())
