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
cT,cU,cV,cNOP,cW,cNAT=0x20,0x21,0x22,0x23,0x25,0x26
ROOM=[40,56,72,88,88,40,32,99]          # columns of pixels for the names of each kind
KIND={'pokemon':0,'moves':1,'items':2,'classes':3,'places':4,'people':5,'types':6,'words':7}
CMD=dict(NL=1,PARA=2,CONT=3,RAM=4,NUM=5,BCD=6,NATIVE=7,PLAYER=8,RIVAL=9,USERC=10,USER=11,TARGETC=12,TARGET=13,AN=14,NBSP=15)
class Build:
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
    def words(s,t,first=True,last=True):
        """plain text -> codes; leading and double spaces become hard spaces"""
        t=A.names(t,s.loc); out=b''
        for i,seg in enumerate(re.split(r'( {2,}|^ | $)',t)):
            if i%2 and (len(seg)>1 or (first if i==1 and out==b'' else last)): out+=bytes([CMD['NBSP']])*len(seg)
            elif seg: out+=s.coder.text(seg)
        return out
    def menuwords(s,p):
        P=re.split(r'(`|\{\d+\}|\{[js]\})',A.names(p,s.loc).replace('_',' ').replace('÷','/')); return b''.join(b'\0\5' if x=='`' else b'\0\7' if x=='{j}' else s.coder.text(' ') if x=='{s}' else bytes([0,6,int(x[1:-1])]) if x[:1]=='{' else (s.coder.text(' ')+s.words(x[1:],False,k==len(P)-1 or P[k+1]!='`')) if k and P[k-1]=='{j}' and x[0]==' ' else s.words(x,k==0 or P[k-1]!='`' and P[k-1]!='{j}',k==len(P)-1 or P[k+1]!='`') for k,x in enumerate(P) if x)        # ` = one column of pixels closer (condensed letters)
    def menu(s,t):
        """a text for a list or window: / = next line (two rows down), ~ = next row"""
        out=b''
        for p in re.split(r'([/~])',t):
            if p=='/': out+=b'\x01'
            elif p=='~': out+=b'\0\0'
            elif p: out+=s.menuwords(p)
        return out+b'\x50'
    @staticmethod
    def rowwidth(t):
        """columns of pixels of one row; hard spaces are whole columns of the screen"""
        x=0
        for i,seg in enumerate(re.split(r'( {2,}|^ | $)',t)):
            if i%2: x=(x+7)//8*8+8*len(seg)
            else: x+=sum(enc.width(c) if c!='`' else -1 for c in seg)
        return x-(t[-1:]!=' ')
    def plainrows(s,t):
        t=re.sub(r'<[A-Z]+>','AAAAA',A.names(t,s.loc)).replace('_',' ').replace('{j}','').replace('{s}',' ')
        return [x.replace('÷','/') for x in re.split('[/~]',t)]
    @staticmethod
    def wrap(t,px=144):
        """rows of a text that has px columns of pixels; / = a new row"""
        out=[]
        for seg in t.split('/'):
            l=''; x=0
            for w in re.findall(r'[^ -]+-?|-| +',seg):
                k=sum(map(enc.width,w))
                if w[0]!=' ' and l.strip() and x+k-1>px: out.append(l.rstrip()); l=''; x=0
                if w[0]==' ' and not l: continue
                l+=w; x+=k
            out.append(l.rstrip())
        return out
    def check(s,t,cells):
        """every row of a string has to fit its columns; {n} goes on at column n"""
        for x in s.plainrows(t):
            q=re.split(r'\{(\d+)\}',x); c=[0]+[int(v) for v in q[1::2]]+[cells]
            for i,a in enumerate(q[::2]):
                w=s.rowwidth(a); assert w<=8*(c[i+1]-c[i])-(i<len(q)//2),(t,a,'has %d columns of pixels, room for %d'%(w,8*(c[i+1]-c[i])))
    def rows(s,ja):
        """translations/pokemon/menufit.txt: Japanese -> (columns, other wording)"""
        if not hasattr(s,'fits'):
            s.fits={}
            for l in open(os.path.join(R,'translations/pokemon/menufit.txt'),encoding='utf-8'):
                l=l.rstrip('\n')
                if not l or l[0]=='#': continue
                a,b=l.split('\t',1); b,_,en=b.partition('='); g=b.split()
                if g[1:] and s.game not in g[1:]: continue
                s.fits[a]=(int(g[0]),en or None)
        return s.fits.get(ja)
    def squeeze(s,t,room):
        """` between letters that stay apart when they are one column of pixels closer, until the text fits"""
        def ok(a,b,near):
            p,q=enc.NARROW[a],enc.NARROW[b]; n=len(p[0])
            for y in range(8):
                for z in range(y-near,y+near+1):
                    if 0<=z<8 and any(p[z]) and any(q[y]) and n-max(i for i,v in enumerate(p[z]) if v)+q[y].index(True)<2: return False
            return True
        for near in(1,0):             # letters that touch corner to corner only if it is needed
            i=1
            while i<len(t) and s.rowwidth(t)>room:
                if '`' not in t[i-1:i+1] and (t[i-1]==' ' or t[i]==' ' and near==0 or t[i]!=' ' and t[i-1]!=' ' and ok(t[i-1],t[i],near)): t=t[:i]+'`'+t[i:]; i+=1
                i+=1
        for q in('at','ts','Ma','su'):    # Madatsubomi: letters that may touch at a single point
            if s.rowwidth(t)>room: t=t.replace(q,q[0]+'`'+q[1],1)
        return t
    def lines(s,page):
        """rows that a page of the text box needs with the longest names"""
        t=re.sub(r'\{NUM9?\d*\}|\{BCD\d*\}','00000',A.names(page,s.loc)); t=re.sub(r'<(PLAYER|PLAYERKUN|RIVAL|MOM|RED|GREEN)>','MMMMM',t)
        t=re.sub(r'<(USER|TARGET|ENEMY)>','The enemy Fushigidane',t); t=re.sub(r'\{(RAM|BUF|DAY)\w*\}','Fushigidane',t); t=re.sub(r'\{\w*\}|<\w+>','',t).replace('\\',' ')
        n=0
        for seg in re.split(r'[/^]',t):
            x=0; n+=1
            for w in re.findall(r'[^ -]+-?|-',seg):
                k=sum(map(enc.width,w))
                if x and x+k-1>(144 if n%2 or s.gen==2 else 136): n+=1; x=0
                x+=k+enc.width(' ')
        return n
    def stream_blob(s,en,args,ram=None,box=True,ja=''):
        """English of a stream (with tokens) -> codes for the engine"""
        out=bytearray(); pos=0
        en=en.replace('{LOW}','')
        if en[:1]==' ' and en[1:2]!=' ': out+=s.coder.text(' '); en=en[1:]      # goes on behind another text: may break there
        # four close rows only where the Japanese page has fewer waits than a page of two rows would need
        P=en.split('|'); J=ja.split('|'); J=[x.count('\\') for x in J] if len(J)==len(P) else [0]*len(P)
        rows4=[b'\0\4' if box and s.lines(p)>2+max(p.count('\\'),n) else b'' for p,n in zip(P,J)]; out+=rows4.pop(0)
        toks=re.split(r'(\{[A-Z0-9]+\}|<[A-Z]+>|[|/\\^])',en); start=True
        for k,t in enumerate(toks):
            if not t: continue
            if t=='|': out.append(2); out+=rows4.pop(0); start=True; continue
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
            blob=s.stream_blob(body,st['args'],ja=st['ja'])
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
        """an entry of a name list; the longest names are set closer, so that they fit the columns the game has for them"""
        t=A.names(n,s.loc); t=s.squeeze(t,48 if t=='Waterfall Climb' else ROOM[k]); w=s.rowwidth(t)          # (a move for the submenu of the party)
        if w>ROOM[k]: s.log.append('name of %d columns of pixels, room for %d: %s'%(w,ROOM[k],t))
        return s.menuwords(t)+b'\x50'
    def nametoken(s,kind,i,size=5):
        """what a name list of the game holds instead of the letters"""
        c=0x10+KIND[kind]
        return bytes([c+8,i^255]) if i==0x50 else bytes([c,i])
    def strings(s): return []
    def fontoff(s):
        s.fontsrc(); return s.fonto
    # signs that are one tile: what they look like in the Japanese games, and in our letters
    SIGNS={'00005c5252525c00':[('ID',0)],'000090d7f5b59700':[('No',0)],'000000185818581e':[(':L',1)],'3e222e2828380000':[('P',0),('P',4)],'00fcc6c6c6fcc000':[('P',0),('P',4)],'00fcc6c6c6fcc0c0':[('P',0),('P',4)],
           '0000007e5b5b5b00':[('m',1)],'0060666c786c6600':[('kg',1)],'00007ccccc7c0cf8':[]}
    def signtab(s):
        import lettering as L; T=[]
        for k,v in s.SIGNS.items():
            a=bytes.fromhex(k); r=[0]*8
            for t,x in v:
                for c in t:
                    for y,q in enumerate(enc.NARROW[c]): r[y]|=sum(b<<7-x-i for i,b in enumerate(q) if b)
                    x+=enc.width(c)
            assert max(r)<256; T.append((a,bytes(r)))
        return T
    def signin(s,d):
        """replace them in tiles of two planes that are alike"""
        d=bytearray(d)
        for a,b in s.signtab():
            for inv in(0,255):
                p=bytes(v^inv for v in a for _ in(0,1)); q=bytes(v^inv for v in b for _ in(0,1))
                for m in re.finditer(re.escape(p),bytes(d)): d[m.start():m.start()+16]=q; s.signed+=1
        return bytes(d)
    signed=0
    def signs(s):
        n=bytearray(s.signin(s.src))
        for a,b in s.signtab():
          if a[3:]==bytes.fromhex('185818581e') or a==bytes.fromhex('00fcc6c6c6fcc0c0'):
            for m in re.finditer(re.escape(a),s.src): n[m.start():m.start()+8]=b; s.signed+=1          # (one plane)
        for i in range(0,len(n)):
            if n[i]!=s.src[i]: s.d[i]=n[i]
        s.log.append('%d tiles with signs'%s.signed)
    def numorig(s):
        n=s.defs['PRINTNUM']; assert s.src[n:n+3]==b'\xc5\xaf\xe0'; return ' push bc\n xor a\n ldh [$%02x],a\n jp %d\n'%(s.src[n+3],n+4)
    def numbers(s):
        """the two routines that print numbers: the result is drawn again in our letters"""
        n,b=s.defs['PRINTNUM'],s.defs['PRINTBCD']; assert s.src[b:b+3]==b'\x41\xcb\xb9',(hex(n),hex(b))
        k=dict(W=s.W,ENGINEBANK=s.first); h=lambda src: s.helper(0,src,'numbers',**k)[0]          # (bank 0 has only small gaps)
        k['Save']=h(' ld [W+42],a\n ld a,l\n ld [W+40],a\n ld a,h\n ld [W+41],a\n ret\n')
        k['Again']=h(' push af\n push bc\n push de\n push hl\n ldh a,[hBANK]\n push af\n ld a,ENGINEBANK\n call SetBank\n call $4003\n pop af\n call SetBank\n pop hl\n pop de\n pop bc\n pop af\n ret\n')
        k['NumOrig']=h(s.numorig()); k['BcdOrig']=h(' ld b,c\n res 7,c\n jp %d\n'%(b+3))
        L={x:h(' ld a,%s\n call Save\n call %s\n jp Again\n'%(r,o)) for x,r,o in(('NumWrap','b','NumOrig'),('BcdWrap','c\n res 7,a','BcdOrig'))}
        s.defs.update(NUMPOS=s.W+40,NUMPOS1=s.W+41,NUMFLAG=s.W+42,NumAgain=k['Again'],NumOrig=k['NumOrig'])
        s.put(n,bytes([0xc3,L['NumWrap']&255,L['NumWrap']>>8,0]),'print number'); s.put(b,bytes([0xc3,L['BcdWrap']&255,L['BcdWrap']>>8]),'print money')
    def layout(s):
        """write the texts and the engine into the new banks"""
        nshort=len(s.texts); alltexts=s.texts+s.short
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
        D=dict(s.defs,W=s.W,ENGINEBANK=eng,NAMEBANK=names,INDEXBANK=idx,INDEX=0x4000,SHORTBASE=nshort,cT=cT,cU=cU,cV=cV,cW=cW,cSNL=0x24,cHYPHEN=enc.CODE['-'],
               cA=0x80,cE=0x84,cI=0x88,cO=0x8e,cUU=0x94)
        D.update(LENTAB=0x4f00,EXPLO=0x5000,EXPHI=0x5100,NAMETABS=0x5500,FONT=0x7800,cNAT=cNAT,cNOP=cNOP,FONTADR=sig.adr(s.fontoff()),FONTBANK=s.fontoff()>>14,SPACE=enc.width(' '))
        words=s.engine_strings(); w=b''; ws={}
        code,L=asm.assemble(src,0x4000,dict(D,**{k:0 for k in words},EXTSTR=0,OLDWORDS=0)); s.labels=L; words=s.engine_strings()
        o=0x4000+len(code)
        for k,t in words.items(): ws[k]=o+len(w); w+=(t if isinstance(t,bytes) else s.words(t)+b'\x50')
        ext=b''.join(bytes([ws[k]&255,ws[k]>>8]) for k in s.extstr); EXT=o+len(w)
        old=b''.join(bytes([c,ws[k]&255,ws[k]>>8]) for c,k in s.oldwords.items())+b'\0'
        D.update(ws,EXTSTR=EXT,OLDWORDS=EXT+len(ext))
        code,L=asm.assemble(src,0x4000,D); full=code+w+ext+old
        assert len(full)<=0xf00,len(full)
        tabs=s.coder.tables(0x4f00); assert 0x4f00+len(tabs)<=0x5500,hex(len(tabs))
        nt,nd=s.name_tables(0x5500); assert 0x5500+len(nt)<=0x7800 and len(nd)<=0x4000,(hex(len(nt)),hex(len(nd)))
        s.put(eng*0x4000,full,'engine'); s.put(eng*0x4000+0xf00,tabs,'tables'); s.put(eng*0x4000+0x1500,nt,'names'); s.put(names*0x4000,nd,'names'); s.put(eng*0x4000+0x3800,enc.narrowfont(),'letters')
        s.log.append('engine %d bytes, tables %d, names %d+%d, %d texts, last bank %02x of %02x'%(len(full),len(tabs),len(nt),len(nd),len(alltexts),bank,s.size//0x4000-1))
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
